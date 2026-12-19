extends RefCounted
class_name MuseumExhibitBuilder
## Builds the real exhibit displays at the venue anchors from a Gate 2 bundle.
##
## This is still a greybox presentation: images stand in a framed picture on a
## stone plinth, models sit on a plinth, and every display gets a small 3D
## specimen label. Nothing hangs on a wall any more (2026-11-29): the framed
## picture is a freestanding display whose canvas stays at PRINT_CANVAS_Z. The
## anchor transforms and the room architecture are never modified.

const Assets = preload("res://scripts/exhibit_assets.gd")
const GeometryKit = preload("res://scripts/geometry_kit.gd")
const RemoteBundle = preload("res://scripts/remote_bundle.gd")
const SIGNAGE_FONT: FontVariation = preload("res://ui/font_signage.tres")
const INTERACT_LAYER := 1 << 2
const WORLD_LAYER := 1

## Canvas Quad contract: gallery_venue.gd and modern_venue.gd re-dress displays
## after the bundle build and use the Quad offset ("image_plane.position.z <
## -0.15") to tell wall art from freestanding prints, then hide every direct
## child named frame*/picture_light*/specimen_plaque*/specimen_label*. Since
## 2026-11-29 nothing is wall-mounted any more: every picture is a freestanding
## pedestal display and keeps its canvas at PRINT_CANVAS_Z, so those venues keep
## treating it as a freestanding print. WALL_CANVAS_Z is only kept as the legacy
## reference (and for reading old bundles during debugging).
const WALL_CANVAS_Z := -0.205
const PRINT_CANVAS_Z := -0.085

## Displays that fall back onto a wall anchor need to stand off the wall: the
## wall marker sits exactly on the wall inner surface, so a plinth built at the
## marker origin is half embedded in the wall mesh. Bundles exported after the
## wall-standoff fix carry an explicit position override; this offset is the
## client-side safety net for older bundles (and matches
## export_godot_bundle.py WALL_DISPLAY_STANDOFF). It now applies to every
## display kind, because images are pedestals too.
const WALL_MODEL_STANDOFF := 0.78

var bundle_dir: String
var materials: Dictionary
var errors: Array[String] = []
var warnings: Array[String] = []
var built: Array[Dictionary] = []
## Displays whose pedestal exists but whose GLB has not arrived yet (Web builds
## download bundle media over HTTP after the hall is already standing). main.gd
## drains this list as bytes land; see attach_deferred_model().
var deferred_models: Array[Dictionary] = []

var _museum: Node3D
var _textures: Dictionary = {}
var _detail: GeometryKit


func _init(bundle_directory: String, material_library: Dictionary) -> void:
	bundle_dir = bundle_directory
	materials = material_library
	# Detail-only kit instance: only chamfered/detail primitives are used here,
	# so the root/collision arguments stay null. All display geometry is parented
	# explicitly, never through architecture_root.
	_detail = GeometryKit.new(null, null, materials)


func build(
	museum: Node3D,
	placements: Array,
	exhibits_by_id: Dictionary
) -> Node3D:
	_museum = museum
	var root := Node3D.new()
	root.name = "BoundExhibits"
	museum.add_child(root)
	museum.hide_all_placeholders()

	for placement in placements:
		if not placement is Dictionary:
			continue
		var anchor_id := String(placement.get("anchor_id", ""))
		var exhibit_id := String(placement.get("exhibit_id", ""))
		var exhibit: Dictionary = exhibits_by_id.get(exhibit_id, {})
		if exhibit.is_empty():
			errors.append("展览中的展品缺少数据：%s" % exhibit_id)
			continue
		var marker := _get_marker(anchor_id)
		if marker == null:
			errors.append("找不到锚点：%s" % anchor_id)
			continue
		var display := _build_display(root, marker, exhibit, placement)
		if display == null:
			errors.append("无法建立展品展示：%s" % exhibit_id)
			continue
		built.append({
			"exhibit_id": exhibit_id,
			"anchor_id": anchor_id,
			"display": display,
			"kind": String(placement.get("display", "placeholder")),
		})
	return root


func get_built() -> Array[Dictionary]:
	return built


func _get_marker(anchor_id: String) -> Marker3D:
	if _museum == null:
		return null
	var anchors := _museum.get_node_or_null("Anchors")
	if anchors == null:
		return null
	return anchors.get_node_or_null(anchor_id) as Marker3D


func _build_display(root: Node3D, marker: Marker3D, exhibit: Dictionary, placement: Dictionary) -> Node3D:
	var requested_kind := String(placement.get("display", "placeholder"))
	var group := Node3D.new()
	group.name = "Display_" + String(exhibit.get("id", "unknown"))
	group.position = marker.position
	group.rotation = marker.rotation
	# Optional placement transform overrides (slot budget relief or a saved
	# layout). When a position override exists the marker only supplies the
	# display kind; a yaw-only override keeps the marker position.
	if bool(placement.get("has_position_override", false)):
		var raw_position: Array = placement.get("position", [])
		group.position = Vector3(float(raw_position[0]), float(raw_position[1]), float(raw_position[2]))
	if bool(placement.get("has_yaw_override", false)):
		group.rotation.y = deg_to_rad(float(placement.get("rotation_y_deg", 0.0)))
	elif not bool(placement.get("has_position_override", false)):
		# The central-floor anchor is authored facing the rear of the hall, while
		# visitors approach from the foyer. Turn this single freestanding display
		# toward the main approach; the anchor/marker contract itself is unchanged.
		if String(marker.name) == "central_floor_01":
			group.rotation.y = wrapf(group.rotation.y + PI, -PI, PI)
	group.set_meta("exhibit_id", String(exhibit.get("id", "")))
	group.set_meta("anchor_id", String(marker.name))
	group.set_meta("exhibit_title", String(exhibit.get("title", "")))
	group.add_to_group("exhibit_displays")
	root.add_child(group)

	var title := String(exhibit.get("title", "未命名展品"))
	var category := String(exhibit.get("category", "其他"))
	var kind := String(marker.get_meta("kind", "plinth"))
	var model_path := _first_media_path(exhibit, "models")
	var image_path := _first_media_path(exhibit, "images")
	var wants_model := requested_kind == "model"
	var has_model := wants_model and not model_path.is_empty() and model_path.ends_with(".glb")
	var has_image := not image_path.is_empty()
	group.set_meta("requested_display", requested_kind)

	# 所有展品（模型 / 图片 / 占位）现在都是落地台座。旧展览包或没有策展
	# 位置的包会把台座放在墙锚点上，先沿墙面法线推进房间，避免半截埋进墙里。
	# 有 position 覆盖的包自带离墙距离，不再重复推。
	if kind == "wall" and not bool(placement.get("has_position_override", false)):
		group.position = group.position - marker.global_transform.basis.z * WALL_MODEL_STANDOFF

	if has_model:
		var model_ready := _build_model_display(group, exhibit, title, category, kind, model_path, image_path)
		if bool(group.get_meta("model_pending", false)):
			# 台座已建好、GLB 还在下载（Web）：这是正常中间态，不是缺失。
			group.set_meta("display_state", "model_pending")
		elif model_ready:
			group.set_meta("display_state", "model")
		else:
			group.set_meta("display_state", "placeholder")
			group.add_to_group("exhibit_placeholders")
	elif wants_model:
		# The bundle expected a GLB but it is missing or unreadable. Keep the
		# exhibit visible and clearly marked rather than silently showing only
		# its cover image.
		_build_placeholder_display(group, exhibit, title, category, kind, "模型缺失")
		group.set_meta("display_state", "placeholder")
		group.add_to_group("exhibit_placeholders")
	elif has_image:
		_build_image_display(group, exhibit, title, category, kind, image_path)
		group.set_meta("display_state", "image")
	else:
		_build_placeholder_display(group, exhibit, title, category, kind, "素材缺失")
		group.set_meta("display_state", "placeholder")
		group.add_to_group("exhibit_placeholders")
	return group


func _build_image_display(
	group: Node3D,
	exhibit: Dictionary,
	title: String,
	category: String,
	_anchor_kind: String,
	image_path: String
) -> void:
	## 2026-11-29：图片展品不再挂墙。全馆统一成「独立台座 + 台上立框」，
	## 与模型展台同一套落地逻辑；墙面只留给章节导言牌与前言墙。
	var texture := _load_texture(image_path)
	_build_plinth_art(group, texture, exhibit, title, category)


## 独立台座上的画框：石脚 + 胡桃木台身 + 浅石台面，画框坐在台面铜托上，
## 背后有背板撑住，展签贴在台身正面。
func _build_plinth_art(
	group: Node3D,
	texture: Texture2D,
	exhibit: Dictionary,
	title: String,
	category: String
) -> void:
	var aspect := 1.0
	if texture != null:
		aspect = float(texture.get_width()) / float(maxi(1, texture.get_height()))
	# 画芯 0.94 m 宽：2026-12-05 第二轮收窄（1.24→1.10→0.94），台面
	# 1.20 m、底座 1.26 m。台座外接圆约 0.68 m，配 2.2 m 排位间距，
	# 展厅件数上去也不会压到相邻台座或墙裙。
	var plane_size := Assets.fit_plane_size(aspect, 0.94, 0.84)
	var base_w := maxf(1.10, plane_size.x + 0.26)
	var base_d := 0.60
	var cap_top := 0.91
	var frame_bar := 0.05
	var frame_depth := 0.05
	var shoe_h := 0.04
	var mat_margin := 0.06
	var mat_size := plane_size + Vector2(mat_margin, mat_margin) * 2.0
	_box(group, "image_foot", Vector3(0, 0.055, 0),
		Vector3(base_w + 0.06, 0.11, base_d + 0.06), "stone_dark", true)
	_box(group, "image_base", Vector3(0, 0.545, 0),
		Vector3(base_w, 0.87, base_d), "walnut")
	_box(group, "image_base_top", Vector3(0, cap_top - 0.03, 0),
		Vector3(base_w + 0.06, 0.06, base_d + 0.06), "limestone_light")
	# 台面铜托：画框“摆”在这条托上，不是插进台面。
	_box(group, "image_frame_shoe", Vector3(0, cap_top + shoe_h * 0.5, -0.04),
		Vector3(mat_size.x + 0.10, shoe_h, 0.18), "brass_dark")
	var art_center_y := cap_top + shoe_h + frame_bar + plane_size.y * 0.5
	var frame_top := art_center_y + plane_size.y * 0.5 + frame_bar
	# 画布仍在 PRINT_CANVAS_Z：gallery/modern 用 z < -0.15 判“挂墙画”，
	# 这个位置会被它们判为独立画（与改造前的地面画一致）。
	var frame_front := PRINT_CANVAS_Z - 0.012
	var frame_center_z := frame_front + frame_depth * 0.5
	# 卡纸（passe-partout）：画芯外留一圈米色卡纸，画框才像装裱过的画，
	# 而不是一块贴在框里的屏幕。卡纸比画布深 6 mm，避让 z-fight。
	_box(group, "image_mat", Vector3(0, art_center_y, PRINT_CANVAS_Z + 0.006),
		Vector3(mat_size.x, mat_size.y, 0.004), "paper")
	var outer := mat_size + Vector2(frame_bar, frame_bar) * 2.0 - Vector2(0.010, 0.010)
	for side: float in [-1.0, 1.0]:
		_detail.chamfer_box(group, "frame_rail",
			Vector3(0.0, art_center_y + side * (outer.y * 0.5 - frame_bar * 0.5), frame_center_z),
			Vector3(outer.x, frame_bar, frame_depth), "walnut", 0.008, false, Vector3.ZERO, false)
		_detail.chamfer_box(group, "frame_stile",
			Vector3(side * (outer.x * 0.5 - frame_bar * 0.5), art_center_y, frame_center_z),
			Vector3(frame_bar, mat_size.y - 0.010, frame_depth), "walnut", 0.008, false, Vector3.ZERO, false)
	# 背板撑住画框，避免看起来是一张悬空的纸。
	_box(group, "image_back", Vector3(0, art_center_y, frame_center_z + frame_depth * 0.5 + 0.017),
		Vector3(mat_size.x + 0.06, mat_size.y + 0.06, 0.034), "special_wall")
	_add_canvas(group, texture, plane_size, Vector3(0.0, art_center_y, PRINT_CANVAS_Z), exhibit)
	_add_static_collision(group, Vector3(0, (frame_top + 0.12) * 0.5, 0),
		Vector3(base_w + 0.08, frame_top + 0.12, base_d + 0.10))
	_add_plaque(group, Vector3(0.0, 0.60, -(base_d * 0.5) - 0.006), title, category,
		minf(base_w - 0.14, 1.10), 0.36, _chapter_eyebrow(exhibit))
	_add_interaction(group, Vector3(0.0, 1.30, -0.06),
		Vector3(base_w + 0.34, frame_top + 0.18, 0.82), exhibit)

func _build_model_display(
	group: Node3D,
	exhibit: Dictionary,
	title: String,
	category: String,
	anchor_kind: String,
	model_path: String,
	cover_image_path: String
) -> bool:
	# One display style per themed venue, exactly like the retired web hall
	# presets: the anchor kind only says which slot the exhibit was assigned, not
	# whether the exhibit gets a glass case. Mixed open plinths / glass cases in
	# one hall read as an accident, so the venue-level art choice decides for
	# every exhibit. Legacy venues without the venue flag keep the anchor rule.
	var vitrine := _venue_display_vitrine(anchor_kind)
	var chinese_style := _is_chinese_venue()
	var campus_artifact := _venue_display_style() == "campus_artifact"
	if chinese_style:
		_build_chinese_model_pedestal(group)
	elif campus_artifact:
		_build_campus_model_pedestal(group)
	else:
		# Compact walnut and limestone stand used by the white-box venues.
		_box(group, "model_base", Vector3(0, 0.43, 0), Vector3(0.90, 0.86, 0.90), "walnut", true)
		_box(group, "model_foot", Vector3(0, 0.06, 0), Vector3(0.98, 0.12, 0.98), "stone_dark")
		_box(group, "model_cap", Vector3(0, 0.88, 0), Vector3(0.95, 0.06, 0.95), "limestone_light")
		_add_static_collision(group, Vector3(0, 0.81, 0), Vector3(1.00, 1.58, 1.00))
	var top_y := 0.86 if chinese_style else (0.99 if campus_artifact else 0.91)
	var target_height := 0.70 if campus_artifact else (0.78 if vitrine else (0.98 if chinese_style else 1.06))
	var max_span := 0.72 if campus_artifact else (0.74 if vitrine else (0.98 if chinese_style else 0.92))

	var loaded_model: Dictionary = Assets.load_glb(model_path)
	var model_scene: Node3D = loaded_model.get("scene", null)
	var model_error := String(loaded_model.get("error", ""))
	var asset_id := _model_asset_id(exhibit)
	var front_yaw_deg := Assets.model_orientation_yaw_deg(asset_id)
	if bool(loaded_model.get("deferred", false)):
		# Web：GLB 还没下载完。台座、展签、交互区照常建好，把模型登记进
		# deferred_models，字节到了再由 attach_deferred_model() 补上去。
		group.set_meta("model_pending", true)
		deferred_models.append({
			"group": group,
			"path": model_path,
			"top_y": top_y,
			"target_height": target_height,
			"max_span": max_span,
			"asset_id": asset_id,
			"front_yaw_deg": front_yaw_deg,
			"title": title,
		})
	elif model_scene != null:
		Assets.cap_textures_for_web(model_scene)
		var normaliser := Assets.attach_model(group, model_scene, top_y, target_height, max_span, asset_id)
		if normaliser != null:
			# The orientation audit points every corrected model front at +Z; the
			# in-world display faces its plaque on local -Z, so add a half turn.
			# Assets without an entry keep yaw 0 (no invented orientation).
			normaliser.rotation.y = deg_to_rad(front_yaw_deg + 180.0)
		else:
			model_error = "模型没有可渲染网格"
	var pending: bool = bool(group.get_meta("model_pending", false))
	var loaded_ok := pending or (model_scene != null and model_error == "")
	if not pending and not loaded_ok:
		warnings.append("模型展品 %s 使用占位：%s" % [title, model_error])
		_add_missing_model_placeholder(group, top_y)
		# Keep the cover image available in the panel but show a clear 3D
		# placeholder in the room rather than pretending the GLB loaded.

	if vitrine:
		if campus_artifact:
			var case_bottom := top_y + 0.025
			var case_top := 2.30
			var case_height := case_top - case_bottom
			var case_mid := (case_top + case_bottom) * 0.5
			# Four thin low-iron glass leaves replace the old solid acrylic-looking
			# box. Bronze uprights and top rails remain crisp without obscuring the
			# model or its reflected room light.
			_detail.detail_box(group, "vitrine_front_glass", Vector3(0, case_mid, -0.476), Vector3(0.92, case_height - 0.04, 0.012), "display_glass")
			_detail.detail_box(group, "vitrine_back_glass", Vector3(0, case_mid, 0.476), Vector3(0.92, case_height - 0.04, 0.012), "display_glass")
			_detail.detail_box(group, "vitrine_left_glass", Vector3(-0.476, case_mid, 0), Vector3(0.012, case_height - 0.04, 0.92), "display_glass")
			_detail.detail_box(group, "vitrine_right_glass", Vector3(0.476, case_mid, 0), Vector3(0.012, case_height - 0.04, 0.92), "display_glass")
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_detail.chamfer_box(group, "vitrine_post", Vector3(sx * 0.46, case_mid, sz * 0.46), Vector3(0.028, case_height, 0.028), "brushed_brass", 0.004, false, Vector3.ZERO, false)
			for sz in [-1.0, 1.0]:
				_detail.detail_box(group, "vitrine_top_rail", Vector3(0, case_top, sz * 0.48), Vector3(1.01, 0.035, 0.045), "brass_dark")
			for sx in [-1.0, 1.0]:
				_detail.detail_box(group, "vitrine_side_rail", Vector3(sx * 0.48, case_top, 0), Vector3(0.045, 0.035, 0.92), "brass_dark")
			_detail.detail_box(group, "vitrine_top_glass", Vector3(0, case_top + 0.022, 0), Vector3(0.94, 0.008, 0.94), "display_glass")
			_add_static_collision(group, Vector3(0, 1.18, 0), Vector3(1.13, 2.34, 1.13))
		else:
			var glass := _box(group, "vitrine_glass", Vector3(0, 1.72, 0), Vector3(0.92, 1.64, 0.92), "display_glass", false, false)
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_box(group, "vitrine_post", Vector3(sx * 0.46, 1.72, sz * 0.46), Vector3(0.035, 1.64, 0.035), "brass_dark")
			_box(group, "vitrine_top", Vector3(0, 2.55, 0), Vector3(1.0, 0.06, 1.0), "brass_dark")
			_add_static_collision(group, Vector3(0, 1.70, 0), Vector3(1.06, 2.50, 1.06))
	elif campus_artifact:
		_add_static_collision(group, Vector3(0, 0.52, 0), Vector3(1.13, 1.04, 1.13))
	# Venue-level display style decides glass or open plinth for every exhibit in
	# the hall; the anchor kind is only the placement slot. Keep the conservation
	# light on loaded models either way.
	if loaded_ok:
		_add_model_conservation_light(group)

	_add_plaque(group, Vector3(0, 0.66, -0.56), title, category, 1.10, 0.36, _chapter_eyebrow(exhibit))
	_add_interaction(group, Vector3(0, 1.32, 0), Vector3(1.66, 2.6, 1.66), exhibit)
	if not cover_image_path.is_empty():
		group.set_meta("cover_image", cover_image_path)
	return loaded_ok


## 补上一个「延后装载」的模型：main.gd 的流式装载器在字节到位后调用。
## entry 就是 _build_model_display 里登记进 deferred_models 的那一条。
func attach_deferred_model(entry: Dictionary) -> bool:
	var group: Node3D = entry.get("group", null)
	if group == null or not is_instance_valid(group):
		return false
	if not bool(group.get_meta("model_pending", false)):
		# 已经处理过（或展馆被重新装载），不重复加模型。
		return false
	var title := String(entry.get("title", "展品"))
	var loaded := Assets.load_glb(String(entry.get("path", "")))
	var scene: Node3D = loaded.get("scene", null)
	if scene == null:
		# 字节到了但解析不出来：这时才允许退回明确的占位。
		warnings.append("模型展品 %s 使用占位：%s" % [title, String(loaded.get("error", ""))])
		_add_missing_model_placeholder(group, float(entry.get("top_y", 0.91)))
		group.remove_meta("model_pending")
		group.set_meta("display_state", "placeholder")
		group.add_to_group("exhibit_placeholders")
		return false
	var asset_id := String(entry.get("asset_id", ""))
	var capped := Assets.cap_textures_for_web(scene)
	print("[Model] %s max_texture=%d capped=%d limit=%d" % [
		title, Assets.max_model_texture_size(scene), capped, Assets.WEB_MODEL_TEXTURE_LIMIT,
	])
	var normaliser := Assets.attach_model(
		group,
		scene,
		float(entry.get("top_y", 0.91)),
		float(entry.get("target_height", 1.06)),
		float(entry.get("max_span", 0.92)),
		asset_id
	)
	if normaliser == null:
		warnings.append("模型展品 %s 没有可渲染网格" % title)
		_add_missing_model_placeholder(group, float(entry.get("top_y", 0.91)))
		group.remove_meta("model_pending")
		group.set_meta("display_state", "placeholder")
		group.add_to_group("exhibit_placeholders")
		return false
	normaliser.rotation.y = deg_to_rad(float(entry.get("front_yaw_deg", 0.0)) + 180.0)
	_add_model_conservation_light(group)
	group.remove_meta("model_pending")
	group.set_meta("display_state", "model")
	return true


func _add_model_conservation_light(group: Node3D) -> void:
	## 每件模型展品的重点照明：放在这里，延后补模型时也要补同一盏灯。
	##
	## Web/Compatibility 上不建：25 件展品就是 25 盏额外灯，而 GL 前向渲染对每个
	## 片段遍历受影响的灯，这一层的代价远大于它带来的 0.42 亮度；Web 的补光由
	## compat_web_lighting 的房间补光统一承担。
	if String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
		return
	if group.get_node_or_null("model_conservation_light") != null:
		return
	var model_light := OmniLight3D.new()
	model_light.name = "model_conservation_light"
	model_light.position = Vector3(0, 1.95, -0.64)
	model_light.light_color = Color(1.0, 0.86, 0.68)
	model_light.light_energy = 0.42
	model_light.omni_range = 2.2
	model_light.omni_attenuation = 1.5
	model_light.shadow_enabled = false
	model_light.add_to_group("gate3_accent_light")
	group.add_child(model_light)


func _build_placeholder_display(
	group: Node3D,
	exhibit: Dictionary,
	title: String,
	category: String,
	_anchor_kind: String,
	reason: String
) -> void:
	# 占位也用落地台座：墙面不再承担任何展品，缺素材时不会又冒出一块挂墙板。
	var missing_text := "%s\nNO MEDIA" % reason
	_box(group, "missing_base", Vector3(0, 0.45, 0), Vector3(0.90, 0.86, 0.90), "stone_dark", true)
	var missing_block := _box(group, "missing_block", Vector3(0, 1.20, 0), Vector3(0.46, 0.46, 0.40), "accent_rust", false)
	missing_block.rotation.y = 0.3
	_label_on_canvas(group, missing_text, Vector3(0, 1.28, -0.23), 34, 0.0017, Color(0.95, 0.9, 0.8, 1.0))
	_add_plaque(group, Vector3(0, 0.66, -0.52), title, category, 1.10, 0.36, _chapter_eyebrow(exhibit))
	_add_interaction(group, Vector3(0, 1.28, 0), Vector3(1.55, 2.2, 1.55), exhibit)
	warnings.append("展品%s，已建立明确占位：%s" % [reason, title])


func _add_canvas(
	parent: Node3D,
	texture: Texture2D,
	size: Vector2,
	position: Vector3,
	exhibit: Dictionary
) -> void:
	var plane := MeshInstance3D.new()
	plane.name = "image_plane"
	var quad := QuadMesh.new()
	quad.size = size
	plane.mesh = quad
	plane.position = position
	plane.rotation.y = PI
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if texture != null:
		plane.material_override = Assets.image_material(texture)
	else:
		var fallback := _material("canvas")
		plane.material_override = fallback
	parent.add_child(plane)
	if texture == null:
		_label_on_canvas(parent, "图片缺失\nIMAGE UNAVAILABLE", position + Vector3(0, 0, -0.015), 40, 0.0021, Color(0.33, 0.29, 0.24, 1.0))
		warnings.append("图片展品 %s 的图片不可读取" % String(exhibit.get("title", "")))


func _add_missing_model_placeholder(parent: Node3D, top_y: float) -> void:
	var block := _box(parent, "missing_model", Vector3(0, top_y + 0.36, 0), Vector3(0.56, 0.58, 0.48), "canvas_light", false)
	block.rotation.y = 0.35
	block.set_meta("missing_placeholder", true)
	_label_on_canvas(parent, "模型缺失\nMODEL UNAVAILABLE", Vector3(0, top_y + 0.36, -0.28), 34, 0.0018, Color(0.28, 0.24, 0.2, 1.0))


## 展签眉标：让观众知道这件东西在故事线的哪一章、第几件。
## 没有策展方案的旧展览包返回空串，展签退回原来的两行。
func _chapter_eyebrow(exhibit: Dictionary) -> String:
	var chapter: Dictionary = exhibit.get("_chapter", {})
	var chapter_index := int(chapter.get("index", 0))
	var chapter_order := int(chapter.get("order", 0))
	if chapter_index <= 0 or chapter_order <= 0:
		return ""
	return "第 %d 厅 · %02d" % [chapter_index, chapter_order]


func _add_plaque(
	parent: Node3D,
	position: Vector3,
	title: String,
	category: String,
	width: float,
	height: float,
	eyebrow: String = ""
) -> void:
	var plaque_depth := 0.035
	var palette := _chinese_display_palette() if _is_chinese_venue() else {}
	var plaque_material := String(palette.get("plaque", "walnut"))
	var metal_material := String(palette.get("metal", "brass"))
	_box(parent, "specimen_plaque", position, Vector3(width, height, plaque_depth), plaque_material)
	_box(parent, "specimen_plaque_edge", position + Vector3(0, -height * 0.5, -0.002), Vector3(width + 0.04, 0.022, 0.045), metal_material)
	var short_title := _truncate(title, 18)
	var label_text := "%s\n%s  ·  点击查看" % [short_title, _truncate(category, 8)]
	if not eyebrow.is_empty():
		label_text = "%s\n%s\n%s  ·  点击查看" % [eyebrow, short_title, _truncate(category, 8)]
	var label := Label3D.new()
	label.name = "specimen_label"
	label.text = label_text
	label.font = SIGNAGE_FONT
	label.font_size = 34
	label.pixel_size = 0.0015
	label.modulate = Color(1.0, 0.965, 0.86, 1.0)
	label.outline_modulate = Color(0.025, 0.02, 0.014, 1.0)
	label.outline_size = 7
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Sit 4 mm in front of the computed plaque face instead of a hard-coded
	# 52 mm stand-off: from oblique angles the text now reads as printed on the
	# plate rather than floating in front of it.
	label.position = position + Vector3(0, 0.014, -(plaque_depth * 0.5 + 0.004))
	label.rotation.y = PI
	label.double_sided = false
	label.shaded = false
	label.no_depth_test = false
	parent.add_child(label)


func _label_on_canvas(
	parent: Node3D,
	text: String,
	position: Vector3,
	font_size: int,
	pixel_size: float,
	color: Color
) -> void:
	var label := Label3D.new()
	label.name = "placeholder_canvas_label"
	label.text = text
	label.font = SIGNAGE_FONT
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_modulate = Color(0.92, 0.87, 0.76, 0.4)
	label.outline_size = 2
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.rotation.y = PI
	label.position = position
	label.double_sided = false
	parent.add_child(label)


func _add_interaction(parent: Node3D, center: Vector3, size: Vector3, exhibit: Dictionary) -> void:
	var area := Area3D.new()
	area.name = "ExhibitInteraction"
	area.collision_layer = INTERACT_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("exhibit_id", String(exhibit.get("id", "")))
	area.set_meta("exhibit_title", String(exhibit.get("title", "")))
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	area.add_child(shape_node)
	area.position = center
	parent.add_child(area)


func _add_static_collision(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "ExhibitCollision"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	shape_node.position = center
	body.add_child(shape_node)
	parent.add_child(body)


func _box(
	parent: Node3D,
	name_prefix: String,
	position: Vector3,
	size: Vector3,
	material_key: String,
	collision: bool = false,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = name_prefix
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = _material(material_key)
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	if collision:
		_add_static_collision(parent, position, size)
	return instance


func _material(key: String) -> Material:
	var material: Material = materials.get(key)
	if material != null:
		return material
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = Color(0.52, 0.48, 0.42)
	fallback.roughness = 0.72
	return fallback


func _is_chinese_venue() -> bool:
	return _museum != null and _museum.has_method("get_venue_id") \
		and String(_museum.call("get_venue_id")) == "chinese"


func _chinese_display_palette() -> Dictionary:
	var spec: Dictionary = _museum.get("venue") if _museum != null and _museum.get("venue") is Dictionary else {}
	var display: Dictionary = spec.get("display", {})
	return {
		"body": String(display.get("pedestal_material", "dark_timber")),
		"foot": String(display.get("pedestal_foot_material", "stone_base")),
		"cap": String(display.get("pedestal_cap_material", "stone_trim")),
		"plaque": String(display.get("plaque_material", "dark_timber")),
		"metal": String(display.get("metal_detail_material", "brass_dark")),
	}


func _build_chinese_model_pedestal(group: Node3D) -> void:
	# A carved stone foot, matte rosewood body and a pale stone cap give all
	# 25 artifacts one quiet, period-appropriate display language. The two fine
	# bronze reveals are flush inlays, not floating plastic trim.
	var palette := _chinese_display_palette()
	var foot := String(palette.get("foot", "stone_base"))
	var body := String(palette.get("body", "dark_timber"))
	var cap := String(palette.get("cap", "stone_trim"))
	var metal := String(palette.get("metal", "brass_dark"))
	_detail.chamfer_box(group, "chinese_pedestal_foot", Vector3(0.0, 0.075, 0.0),
		Vector3(1.22, 0.15, 1.22), foot, 0.028, false, Vector3.ZERO, true)
	_detail.chamfer_box(group, "chinese_pedestal_body", Vector3(0.0, 0.425, 0.0),
		Vector3(1.04, 0.55, 1.04), body, 0.036, false, Vector3.ZERO, true)
	_detail.chamfer_box(group, "chinese_pedestal_cap", Vector3(0.0, 0.735, 0.0),
		Vector3(1.16, 0.07, 1.16), cap, 0.018, false, Vector3.ZERO, true)
	_detail.detail_box(group, "chinese_pedestal_bronze_reveal", Vector3(0.0, 0.20, -0.526),
		Vector3(0.80, 0.016, 0.014), metal)
	_detail.detail_box(group, "chinese_pedestal_bronze_reveal", Vector3(0.0, 0.66, -0.526),
		Vector3(0.80, 0.016, 0.014), metal)
	_add_static_collision(group, Vector3(0.0, 0.83, 0.0), Vector3(1.24, 1.62, 1.24))


func _build_campus_model_pedestal(group: Node3D) -> void:
	# Campus exhibition objects sit on a compact satin-red oak plinth with a
	# limestone shoe and flush bronze lines, leaving a broad clear path between
	# neighboring cases.
	_detail.chamfer_box(group, "campus_pedestal_foot", Vector3(0.0, 0.07, 0.0),
		Vector3(1.08, 0.14, 1.08), "stone_base", 0.018, false, Vector3.ZERO, true)
	_detail.chamfer_box(group, "campus_pedestal_body", Vector3(0.0, 0.48, 0.0),
		Vector3(1.00, 0.68, 1.00), "red_lacquer", 0.026, false, Vector3.ZERO, true)
	_detail.detail_box(group, "campus_pedestal_reveal", Vector3(0.0, 0.23, -0.506),
		Vector3(0.82, 0.018, 0.016), "brushed_brass")
	_detail.detail_box(group, "campus_pedestal_reveal", Vector3(0.0, 0.78, -0.506),
		Vector3(0.82, 0.018, 0.016), "brushed_brass")
	_detail.chamfer_box(group, "campus_pedestal_cap", Vector3(0.0, 0.87, 0.0),
		Vector3(1.06, 0.08, 1.06), "plinth_white", 0.012, false, Vector3.ZERO, true)


func _load_texture(path: String) -> ImageTexture:
	## 走共享纹理缓存：启动预载已并行解码同一批图片，这里直接取。
	var texture := Assets.load_shared_texture(path)
	_textures[path] = texture
	return texture


func _first_media_path(exhibit: Dictionary, media_group: String) -> String:
	## Existence goes through MuseumExhibitAssets.exists(): the Web build serves
	## the bundle over HTTP, where FileAccess.file_exists() answers false for
	## every file — that alone turned the whole hall into 模型缺失 / 素材缺失.
	##
	## A remote path is "there" as soon as the manifest lists it, not when its
	## bytes happen to be cached: the streamer drops each GLB's source buffer
	## after parsing it (RemoteBundle.drop), and a bundle reload must not read
	## that as "the model is missing" — it only means "fetch it again".
	var media: Dictionary = exhibit.get("media", {})
	var entries: Array = media.get(media_group, [])
	for entry in entries:
		if not entry is Dictionary:
			continue
		var file := String(entry.get("file", ""))
		if file.is_empty():
			continue
		var path := Assets.safe_join(bundle_dir, file)
		if path.is_empty():
			continue
		if RemoteBundle.is_remote(path):
			return path
		if FileAccess.file_exists(path):
			return path
	return ""


func _model_asset_id(exhibit: Dictionary) -> String:
	## The orientation table is keyed by media asset id, not by file name.
	var direct := String(exhibit.get("model_asset_id", ""))
	if not direct.is_empty():
		return direct
	var media: Dictionary = exhibit.get("media", {})
	for entry in media.get("models", []):
		if not entry is Dictionary:
			continue
		var asset_id := String((entry as Dictionary).get("asset_id", ""))
		if not asset_id.is_empty():
			return asset_id
	return ""


func _venue_display_vitrine(anchor_kind: String) -> bool:
	## Venue-level display style (one treatment per themed hall, not per anchor).
	## Venues that do not declare the flag (e.g. the Gate 3 museum baseline) keep
	## the legacy anchor-kind rule so their existing look does not change.
	if _museum != null and _museum.has_method("get_display_vitrine"):
		return bool(_museum.get_display_vitrine())
	return anchor_kind == "vitrine"


func _venue_display_style() -> String:
	if _museum != null and _museum.has_method("get_display_style"):
		return String(_museum.get_display_style())
	return "standard"


func _truncate(text: String, limit: int) -> String:
	var clean := text.replace("\n", " ").strip_edges()
	if clean.length() <= limit:
		return clean
	return clean.left(maxi(1, limit - 1)) + "…"
