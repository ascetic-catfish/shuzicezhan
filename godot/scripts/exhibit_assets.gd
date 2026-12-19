extends RefCounted
class_name MuseumExhibitAssets
## Loading and normalisation helpers shared by the in-world exhibits and the
## CanvasLayer label preview. Bundle media lives outside res://, so images and
## GLBs are loaded directly from disk with Godot's runtime APIs.

const MAX_IMAGE_PIXELS := 40_000_000
## Web 版模型贴图上限。展览包里的 GLB 由图生 3D 导出，内嵌贴图实测 46 张是
## 4096²（25 件展品合计 ~3.1 GB RGBA）：桌面显卡扛得住，浏览器标签页扛不住，
## 会在流式装载到一半时直接崩掉。台面上的展品最大边只有 0.92 m，观众最近也就
## 看到 1 m 左右，1024² 在这个观看尺度上无损。
const WEB_MODEL_TEXTURE_LIMIT := 2048
const _TEXTURE_PARAMS: Array[int] = [
	BaseMaterial3D.TEXTURE_ALBEDO,
	BaseMaterial3D.TEXTURE_NORMAL,
	BaseMaterial3D.TEXTURE_METALLIC,
	BaseMaterial3D.TEXTURE_ROUGHNESS,
	BaseMaterial3D.TEXTURE_EMISSION,
]
const ModelOrientation = preload("res://scripts/model_orientation.gd")
const RemoteBundle = preload("res://scripts/remote_bundle.gd")

## 并行预载缓存（2026-12-07 性能优化）：
## - 启动装载时图片解码与 GLB 解析全部丢进 WorkerThreadPool 并行跑
##   （30 个 GLB 串行解析要 ~30s，是“进馆卡顿”的大头）；
## - 图片统一走共享纹理缓存：台面画布、展签面板、清单封面共用同一份
##   GPU 纹理，进厅弹清单不再重复解码整张大图；
## - GLB 只缓存“解析结果”（GLTFState / 错误码），取走即清——generate_scene
##   在主线程生成节点，同一 state 只消费一次，面板预览回落到同步解析；
## - 所有静态缓存在退出时由 release_exit_cache() 清空：GDScript 静态变量
##   默认会活到渲染服务器关闭之后，导致导出模板退出挂起 15s+ 并堆损坏
##   崩溃（泄漏 1 Mesh + 1 Material + 1 Shader 即此来源）。
static var _media_mutex := Mutex.new()
static var _image_cache: Dictionary = {}    # path -> Image（null = 解码失败）
static var _image_pending: Dictionary = {}  # path -> WorkerThreadPool 任务 id
static var _texture_cache: Dictionary = {}  # path -> ImageTexture（共享 GPU 纹理）
static var _glb_cache: Dictionary = {}      # path -> GLTFState（int = 解析错误码）
static var _glb_pending: Dictionary = {}    # path -> WorkerThreadPool 任务 id

## Up-axis handling (2026-11-25): orientation lives IN THE FILES now.
## tools/fix_glb_up_axis.py baked the render-verified rotation into a root
## wrapper node of every mview2glb museum-scan GLB and stamped
## `asset.extras.up_axis_fixed`, so those files are honestly Y-up. The loader
## no longer guesses: it only reads that file-provided marker (load_glb) and
## attach_model treats marked files as already-correct, which suppresses the
## bounds heuristic below (it cannot tell a correct squat bowl from a flat
## Z-up file and would stand the bowl back on its rim). No rotation table,
## no producer mapping — future uploads are fixed with the same script before
## import, not at load time.


static func safe_join(base_dir: String, relative_path: String) -> String:
	## Resolve a bundle-relative path and refuse traversal outside the bundle.
	## Web builds address the same files through /bundles/<id>/ URLs.
	if RemoteBundle.is_remote(base_dir):
		var rel := relative_path.replace("\\", "/").strip_edges()
		if rel.is_empty() or rel.begins_with("/") or rel.contains(".."):
			return ""
		return base_dir.trim_suffix("/") + "/" + rel
	var base := base_dir.replace("\\", "/").trim_suffix("/")
	var relative := relative_path.replace("\\", "/").strip_edges()
	if relative.is_empty() or relative.is_absolute_path() or relative.contains(".."):
		return ""
	var resolved := (base + "/" + relative).simplify_path()
	if not resolved.begins_with(base + "/"):
		return ""
	return resolved


static func exists(path: String) -> bool:
	## One existence predicate for both transports. Desktop bundles are files on
	## disk; the Web build serves the same files over HTTP, where
	## FileAccess.file_exists() is always false. Every "is this media usable"
	## decision must go through here, otherwise the Web hall silently degrades to
	## the 模型缺失 / 素材缺失 placeholders.
	if path.is_empty():
		return false
	if RemoteBundle.is_remote(path):
		return RemoteBundle.has_bytes(path)
	return FileAccess.file_exists(path)


static func load_image_texture(path: String) -> ImageTexture:
	## 兼容旧入口：每次调用生成一份新 GPU 纹理（不进共享缓存）。
	var image := _fetch_image(path)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)


static func load_shared_texture(path: String) -> ImageTexture:
	## 共享纹理入口：同一文件全场只有一份 GPU 纹理。
	## 台面画布 / 展签面板 / 清单封面都走这里；未预载的文件按需同步解码。
	if _texture_cache.has(path):
		return _texture_cache[path]
	var image := _fetch_image(path)
	var texture := ImageTexture.create_from_image(image) if image != null else null
	_texture_cache[path] = texture
	return texture


static func _fetch_image(path: String) -> Image:
	## 取一张解码好的 Image：优先收并行预载的结果，没有就同步解码。
	if _image_pending.has(path):
		var task: int = _image_pending[path]
		_image_pending.erase(path)
		WorkerThreadPool.wait_for_task_completion(task)
	if _image_cache.has(path):
		return _image_cache[path] as Image
	var image := _decode_image(path)
	_image_cache[path] = image
	return image


static func _decode_image(path: String) -> Image:
	if path.is_empty():
		return null
	if RemoteBundle.is_remote(path):
		var remote_buffer := RemoteBundle.cached_bytes(path)
		if remote_buffer.is_empty():
			return null
		var remote_image := Image.new()
		var remote_error := OK
		if path.to_lower().ends_with(".png"):
			remote_error = remote_image.load_png_from_buffer(remote_buffer)
		else:
			remote_error = remote_image.load_jpg_from_buffer(remote_buffer)
		if remote_error != OK or remote_image.is_empty():
			return null
		remote_image.generate_mipmaps()
		return remote_image
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	var error := image.load(path)
	if error != OK or image.is_empty():
		return null
	if image.get_width() <= 0 or image.get_height() <= 0:
		return null
	if image.get_width() * image.get_height() > MAX_IMAGE_PIXELS:
		return null
	image.generate_mipmaps()
	return image


static func preload_image(path: String) -> void:
	## 后台预载一张图片（解码 + mipmap 在工作线程，GPU 上传留在主线程）。
	if path.is_empty() or _image_cache.has(path) or _image_pending.has(path):
		return
	if RemoteBundle.is_remote(path):
		# The bytes are already in memory; decoding 25 JPEGs is fast enough on
		# the main thread and WorkerThreadPool tasks cannot await the fetcher.
		_image_cache[path] = _decode_image(path)
		return
	if not FileAccess.file_exists(path):
		_image_cache[path] = null
		return
	_image_pending[path] = WorkerThreadPool.add_task(func() -> void:
		var image := _decode_image(path)
		_media_mutex.lock()
		_image_cache[path] = image
		_media_mutex.unlock()
	)


static func request_glb(path: String) -> void:
	## 后台预解析一个 GLB（只做 append_from_*；generate_scene 留在主线程）。
	## 缓存 {document, state} 配对：generate_scene 必须用解析时同一个
	## GLTFDocument 实例，换实例会生成空场景（实测验证过）。
	##
	## 远程（Web）GLB 只要字节已经下载好，走同一条后台解析路径：GLB 解析是
	## 5–25 MB 文件的大头，放在主线程会让浏览器整帧卡死。
	if path.is_empty() or _glb_cache.has(path) or _glb_pending.has(path):
		return
	if RemoteBundle.is_remote(path):
		if not RemoteBundle.has_bytes(path):
			# Nothing to parse yet: the streamer fetches first, then calls again.
			return
		# Capture the buffer now: worker threads must not read the shared
		# dictionary while the main thread is filling it.
		var buffer := RemoteBundle.cached_bytes(path)
		_glb_pending[path] = WorkerThreadPool.add_task(func() -> void:
			var document := GLTFDocument.new()
			var state := GLTFState.new()
			var error := document.append_from_buffer(buffer, "", state)
			var result: Variant = {"document": document, "state": state} if error == OK else error
			_media_mutex.lock()
			_glb_cache[path] = result
			_media_mutex.unlock()
		)
		return
	if not FileAccess.file_exists(path):
		_glb_cache[path] = ERR_FILE_NOT_FOUND
		return
	_glb_pending[path] = WorkerThreadPool.add_task(func() -> void:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var error := document.append_from_file(path, state)
		var result: Variant = {"document": document, "state": state} if error == OK else error
		_media_mutex.lock()
		_glb_cache[path] = result
		_media_mutex.unlock()
	)


static func is_glb_pending(path: String) -> bool:
	return _glb_pending.has(path)


static func await_glb_ready(path: String) -> void:
	## Yield frames until a queued background parse finishes, instead of blocking
	## the main thread inside wait_for_task_completion(). The parsed
	## {document, state} pair stays in _glb_cache for load_glb() to consume, so
	## the single-consumption contract is unchanged.
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not _glb_pending.has(path):
		return
	var task: int = _glb_pending[path]
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_glb_pending.erase(path)


static func preload_bundle_media(exhibits: Array, bundle_dir: String) -> void:
	## 装载展览包时一次性把全部图片与 GLB 丢进后台线程：场馆场景构建的
	## 这段时间正好给它们跑并行解析。失败仍由 load_glb / _fetch_image 的
	## 同步路径兜底，行为与串行版本完全一致。
	##
	## Web（远程包）不预解码任何图片：26 件展品的 50 张 JPEG 解到 RGBA 是
	## 数百 MB，而展馆里没有一件展品用这些图（全是 display=="model"，图只
	## 在展签面板和动线抽屉里出现，都是按需打开的）。预解码过一次就等于把
	## 这份内存永久留给浏览器，正是"进去就卡"的一大来源。GLB 更不在这里
	## 预取：model 由 main.gd 的流式装载器逐件下载 + 后台解析。
	if RemoteBundle.is_remote(bundle_dir):
		return
	for exhibit in exhibits:
		if not exhibit is Dictionary:
			continue
		var media: Dictionary = (exhibit as Dictionary).get("media", {})
		for entry in (media.get("images", []) as Array):
			if not entry is Dictionary:
				continue
			preload_image(safe_join(bundle_dir, String((entry as Dictionary).get("file", ""))))
		for entry in (media.get("models", []) as Array):
			if not entry is Dictionary:
				continue
			var file := String((entry as Dictionary).get("file", ""))
			if not file.to_lower().ends_with(".glb"):
				continue
			request_glb(safe_join(bundle_dir, file))


static func image_material(texture: Texture2D) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = Color.WHITE
	material.roughness = 0.9
	material.metallic = 0.0
	material.metallic_specular = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.texture_repeat = false
	material.cull_mode = BaseMaterial3D.CULL_BACK
	# Gate 7: artwork is shaded again. The Gate 6 unshaded workaround stopped the
	# picture spots clipping the print to white, but it also made every artwork
	# read as a pasted-on lightbox. Diffuse response with specular disabled keeps
	# the print colour readable while the room light and shadow still fall on it.
	return material


static func fit_plane_size(aspect: float, max_width: float, max_height: float) -> Vector2:
	if aspect <= 0.0:
		aspect = 1.0
	var width := max_width
	var height := width / aspect
	if height > max_height:
		height = max_height
		width = height * aspect
	return Vector2(width, height)


static func model_orientation_yaw_deg(asset_id: String) -> float:
	## Human-verified front-facing correction; 0 when the asset has no entry.
	## See scripts/model_orientation.gd for the contract and evidence.
	return ModelOrientation.yaw_deg(asset_id)


static func load_glb(path: String) -> Dictionary:
	## Returns {"scene": Node3D, "error": String}. The caller owns the scene.
	## 已由 request_glb() 后台预解析的文件在这里直接收结果（解析是 GLB 装载
	## 的大头，~30s/30 个）；没预载过的文件保持原同步路径。
	##
	## 远程（Web）GLB 还没下载时返回 deferred=true 而不是报错：调用方据此先
	## 把台座建好，等字节到了再补模型（见 MuseumExhibitBuilder.attach_deferred_model）。
	var remote := RemoteBundle.is_remote(path)
	if remote:
		if RemoteBundle.defer_parse:
			return {"scene": null, "error": "模型延迟加载", "deferred": true}
		if not RemoteBundle.has_bytes(path):
			return {"scene": null, "error": "模型资源未下载", "deferred": true}
	elif path.is_empty() or not FileAccess.file_exists(path):
		return {"scene": null, "error": "模型文件不存在"}
	var cached: Variant = null
	if _glb_pending.has(path):
		var task: int = _glb_pending[path]
		_glb_pending.erase(path)
		WorkerThreadPool.wait_for_task_completion(task)
		cached = _glb_cache.get(path)
	elif _glb_cache.has(path):
		cached = _glb_cache[path]
	if cached != null:
		_glb_cache.erase(path)  # 一次消费：scene 由调用方持有，面板预览走同步解析
		if cached is Dictionary:
			var document: GLTFDocument = cached["document"]
			var state: GLTFState = cached["state"]
			var scene: Node3D = document.generate_scene(state)
			if scene == null:
				return {"scene": null, "error": "GLB 未能生成场景"}
			_tag_up_axis_fixed(scene, state)
			_strip_embedded_helpers(scene)
			return {"scene": scene, "error": ""}
		return {"scene": null, "error": "GLB 解析失败（错误码 %d）" % int(cached)}
	var doc := GLTFDocument.new()
	var sync_state := GLTFState.new()
	var error := OK
	if remote:
		error = doc.append_from_buffer(RemoteBundle.cached_bytes(path), "", sync_state)
	else:
		error = doc.append_from_file(path, sync_state)
	if error != OK:
		return {"scene": null, "error": "GLB 解析失败（错误码 %d）" % error}
	var scene := doc.generate_scene(sync_state)
	if scene == null:
		return {"scene": null, "error": "GLB 未能生成场景"}
	_tag_up_axis_fixed(scene, sync_state)
	_strip_embedded_helpers(scene)
	return {"scene": scene, "error": ""}


static func release_exit_cache() -> void:
	## 退出时清空全部静态缓存：静态变量默认活到渲染服务器关闭之后，
	## 会让导出模板在退出时挂起十几秒并堆损坏崩溃。
	_image_cache.clear()
	_image_pending.clear()
	_texture_cache.clear()
	_glb_cache.clear()
	_glb_pending.clear()


static func max_model_texture_size(root: Node3D) -> int:
	## 诊断用：模型里最大的贴图边长（用来核对 cap_textures_for_web 是否真的命中）。
	if root == null:
		return 0
	var largest := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_surface_override_material(surface)
			if material == null:
				material = mesh_instance.mesh.surface_get_material(surface)
			var base := material as BaseMaterial3D
			if base == null:
				continue
			for param in _TEXTURE_PARAMS:
				var texture := base.get_texture(param)
				if texture == null:
					continue
				largest = maxi(largest, maxi(texture.get_width(), texture.get_height()))
	return largest


static func cap_textures_for_web(root: Node3D, limit: int = WEB_MODEL_TEXTURE_LIMIT) -> int:
	## Web 专用：把模型内嵌贴图压到 limit 以内，返回被缩减的贴图张数。
	## 桌面构建不走这里（显存够用，且缩图是有损的）。
	if root == null or not (OS.has_feature("web") or String(RenderingServer.get_current_rendering_method()) == "gl_compatibility"):
		return 0
	var reduced := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_surface_override_material(surface)
			if material == null:
				material = mesh_instance.mesh.surface_get_material(surface)
			var base := material as BaseMaterial3D
			if base == null:
				continue
			for param in _TEXTURE_PARAMS:
				var texture := base.get_texture(param)
				if texture == null:
					continue
				var width := texture.get_width()
				var height := texture.get_height()
				if width <= limit and height <= limit:
					continue
				var image := texture.get_image()
				if image == null or image.is_empty():
					continue
				var target_w := mini(width, limit)
				var target_h := mini(height, limit)
				image.resize(target_w, target_h, Image.INTERPOLATE_BILINEAR)
				image.generate_mipmaps()
				base.set_texture(param, ImageTexture.create_from_image(image))
				reduced += 1
	return reduced


static func _tag_up_axis_fixed(root: Node3D, state: GLTFState) -> void:
	## The file itself declares its up-axis already fixed
	## (`asset.extras.up_axis_fixed`, written by tools/fix_glb_up_axis.py).
	## The marker only arms the "already corrected" flag in attach_model;
	## no rotation is applied here or there.
	var json: Variant = state.json
	if json == null or not json is Dictionary:
		return
	var asset: Variant = (json as Dictionary).get("asset", {})
	if not asset is Dictionary:
		return
	var extras: Variant = (asset as Dictionary).get("extras", {})
	if extras is Dictionary and not (extras as Dictionary).is_empty():
		if (extras as Dictionary).has("up_axis_fixed"):
			root.set_meta("up_axis_fixed", true)


static func _strip_embedded_helpers(root: Node) -> void:
	## Do not let model-embedded lights/cameras fight the museum lighting.
	var remove: Array[Node] = []
	for node in root.find_children("*", "", true, false):
		if node is Camera3D or node is Light3D:
			remove.append(node)
	for node in remove:
		if is_instance_valid(node) and node.get_parent() != null:
			node.get_parent().remove_child(node)
			node.free()


static func attach_model(
	parent: Node3D,
	model: Node3D,
	top_y: float,
	target_height: float,
	max_span: float,
	asset_id: String = ""
) -> Node3D:
	## Add a GLB scene under parent and centre it on a display at `top_y`.
	## Returns the normalising Node3D or null if there is no drawable geometry.
	## Orientation is carried by the files themselves (asset.extras
	## .up_axis_fixed, baked by tools/fix_glb_up_axis.py); marked files skip
	## every rotation below. `asset_id` is unused for orientation and only
	## kept for call-path compatibility.
	var normaliser := Node3D.new()
	normaliser.name = "ModelNormaliser"
	parent.add_child(normaliser)
	normaliser.add_child(model)
	_ensure_normals(model)
	_prepare_vertex_colour_materials(model)
	var up_axis_corrected: bool = model.has_meta("up_axis_fixed")
	var bounds: Variant = _mesh_bounds_relative_to(model, normaliser)
	if bounds == null:
		normaliser.free()
		return null
	var raw_size: Vector3 = bounds.size
	# Some offline-authored GLBs are exported Z-up even though glTF declares
	# Y-up. Those read as *flat*: Z carries the height while Y is only the
	# remaining thickness, so Y is also the smallest axis. Demanding that keeps
	# deep-but-upright models on their feet — a plush whose nose-to-tail span is
	# longer than its height (0.59 x 0.69 x 1.19, z/y = 1.72) would otherwise be
	# stood on its tail by the ratio test alone. Files marked up_axis_fixed
	# (baked by tools/fix_glb_up_axis.py) skip this fallback entirely: they are
	# already correct, and the heuristic (which cannot tell a squat-but-right
	# vessel from a genuinely flat model) must not run on them.
	if not up_axis_corrected and raw_size.z > raw_size.y * 1.25 and raw_size.z > raw_size.x * 0.9 and raw_size.y <= raw_size.x:
		model.rotation.x -= PI * 0.5
		bounds = _mesh_bounds_relative_to(model, normaliser)
		if bounds == null:
			normaliser.free()
			return null
	var size: Vector3 = bounds.size
	if size.y <= 0.0001:
		normaliser.free()
		return null
	var footprint := maxf(size.x, size.z)
	var scale_factor := target_height / size.y
	if footprint > 0.0001:
		scale_factor = minf(scale_factor, max_span / footprint)
	scale_factor = clampf(scale_factor, 0.0001, 100.0)
	var center: Vector3 = bounds.get_center()
	normaliser.scale = Vector3.ONE * scale_factor
	normaliser.position = Vector3(
		-center.x * scale_factor,
		top_y - bounds.position.y * scale_factor,
		-center.z * scale_factor
	)
	_set_shadows(model)
	return normaliser


static func _mesh_bounds_relative_to(root: Node3D, ancestor: Node3D) -> Variant:
	var bounds := AABB()
	var has_bounds := false
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var relative := _transform_relative_to(mesh_instance, ancestor)
		var box: AABB = relative * mesh_instance.get_aabb()
		if not has_bounds:
			bounds = box
			has_bounds = true
		else:
			bounds = bounds.merge(box)
	if not has_bounds:
		return null
	return bounds


static func _transform_relative_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var transform := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != ancestor:
		if current is Node3D:
			transform = (current as Node3D).transform * transform
		current = current.get_parent()
	return transform


static func _ensure_normals(root: Node3D) -> void:
	## trimesh / 图生 3D 导出 ship POSITION + COLOR_0 only: no NORMAL and an
	## inverted triangle winding. Godot does not synthesise normals on runtime
	## import, so those meshes were lit by one degenerate normal and went black
	## as soon as the model turned away from the accent spot. Rebuild only the
	## surfaces that lack normals; the flag also makes them two-sided, which
	## covers the reversed winding without touching well-formed assets.
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		var mesh := mesh_instance.mesh
		if mesh == null:
			continue
		var needs_normals := false
		for surface in range(mesh.get_surface_count()):
			if _surface_needs_normals(mesh, surface):
				needs_normals = true
				break
		if not needs_normals:
			continue
		var rebuilt := ArrayMesh.new()
		for surface in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			if _surface_needs_normals(mesh, surface):
				var tool := SurfaceTool.new()
				tool.create_from_arrays(arrays, Mesh.PRIMITIVE_TRIANGLES)
				tool.generate_normals()
				var generated := tool.commit()
				arrays = generated.surface_get_arrays(0)
			rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mesh.surface_get_material(surface))
		mesh_instance.mesh = rebuilt
		mesh_instance.set_meta("bundle_generated_normals", true)


static func _surface_needs_normals(mesh: Mesh, surface: int) -> bool:
	var arrays := mesh.surface_get_arrays(surface)
	if arrays.size() <= Mesh.ARRAY_VERTEX or arrays[Mesh.ARRAY_VERTEX] == null:
		return false
	return arrays.size() <= Mesh.ARRAY_NORMAL or arrays[Mesh.ARRAY_NORMAL] == null


static func _prepare_vertex_colour_materials(root: Node3D) -> void:
	## trimesh and similar generators commonly emit COLOR_0 with no material.
	## Godot's default material ignores those colours, which would turn a
	## brown teddy into a white blob. Enable vertex colours per surface.
	## Surfaces rebuilt by _ensure_normals() are also shaded two-sided.
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		var mesh := mesh_instance.mesh
		if mesh == null:
			continue
		var two_sided: bool = mesh_instance.has_meta("bundle_generated_normals")
		for surface in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			var has_colour: bool = arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null
			if not has_colour and not two_sided:
				continue
			var source := mesh_instance.get_surface_override_material(surface)
			if source == null:
				source = mesh.surface_get_material(surface)
			var material: StandardMaterial3D
			if source is StandardMaterial3D:
				material = (source as StandardMaterial3D).duplicate()
			else:
				material = StandardMaterial3D.new()
				material.roughness = 0.72
				material.metallic = 0.0
			material.vertex_color_use_as_albedo = has_colour
			# COLOR_0 is linear per glTF, but simplified offline exporters such
			# as trimesh write display-referred sRGB bytes into it. Treating
			# those values as sRGB avoids a washed-out white plush. The mild
			# albedo tint compensates for the museum's bright accent lighting so
			# surface colour and facets remain visible instead of clipping.
			material.vertex_color_is_srgb = true
			if has_colour:
				material.albedo_color = Color(0.48, 0.44, 0.39)
			if two_sided:
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh_instance.set_surface_override_material(surface, material)


static func _set_shadows(root: Node3D) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mesh_instance.set_meta("bundle_asset_mesh", true)
