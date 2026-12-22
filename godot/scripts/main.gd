extends Node3D
class_name MuseumMain
## Application shell for the Gate 3 museum visit.
##
## Main owns the HDRI environment, quality presets, runtime venue loading,
## bundle-to-anchor placement, exhibit interaction, audio and HUD wiring. The
## venue scene comes from the bundle's venue.json; artwork polish lives in the
## scene/material layer and never changes the exhibit anchor contract.

const ENVIRONMENT_BACKGROUND := Color(0.018, 0.016, 0.014)
const HDRI_PATH := "res://assets/gate3/hdri/kloppenheim_06_puresky_2k.hdr"
const AMBIENT_BASE_ENERGY := 0.9
const ROOM_POLL_INTERVAL := 0.18
const INTERACT_POLL_INTERVAL := 0.12
const INTERACT_DISTANCE := 4.4
const NARRATOR_INSET := 428.0

const BundleLoader = preload("res://scripts/bundle_loader.gd")
const StorySignage = preload("res://scripts/story_signage.gd")
const ExhibitEditModeScript = preload("res://scripts/exhibit_edit_mode.gd")
const ExhibitLayoutStoreScript = preload("res://scripts/exhibit_layout_store.gd")
const MaterialsScript = preload("res://scripts/materials.gd")
const AssetLibraryScript = preload("res://scripts/asset_library.gd")
const ModelOrientationScript = preload("res://scripts/model_orientation.gd")
const RemoteBundle = preload("res://scripts/remote_bundle.gd")
const ExhibitAssetsScript = preload("res://scripts/exhibit_assets.gd")
const LENS_SHADER_PATH := "res://shaders/lens.gdshader"

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var bounce_fill: DirectionalLight3D = $BounceFill
@onready var museum_root: Node3D = $MuseumRoot
@onready var player: MuseumPlayer = $Player
@onready var museum_audio: MuseumAudio = $MuseumAudio
@onready var hud: MuseumHUD = $UI/HUD
@onready var exhibit_panel: MuseumExhibitPanel = $PanelLayer/ExhibitPanel
@onready var narrator: MuseumNarratorPanel = $PanelLayer/NarratorPanel

## Untyped on purpose: the active venue is either MuseumVenue or a themed
## VenueBase, and both satisfy the same duck-typed runtime contract.
var museum = null
var bundle_loader: MuseumBundleLoader
var bundle_path := ""
var load_error := ""
var automation := false
## Web builds get no command line, so the venue (and later the exhibition pack)
## is selected through the page URL: index.html?venue=gallery
var _venue_override := ""

const VENUE_SCENES := {
	"museum": "res://Museum.tscn",
	"gallery": "res://venues/gallery/GalleryVenue.tscn",
	"modern": "res://venues/modern/ModernVenue.tscn",
	"tech": "res://venues/tech/TechVenue.tscn",
	"chinese": "res://venues/chinese/ChineseVenue.tscn",
	"campus": "res://venues/campus/CampusVenue.tscn",
}
## Per-venue resource packs built by scripts/build_web_packs.py. The Web page
## ships only the base pack; the selected venue's pack is downloaded on demand
## and mounted with ProjectSettings.load_resource_pack().
const VENUE_PACK_DIR := "packs"

var _loading_layer: CanvasLayer
var _loading_label: Label
var _pack_http: HTTPRequest

var _exhibit_root: Node3D
var _exhibit_by_id: Dictionary = {}
var _exhibit_order: Array[String] = []
var _placement_by_exhibit: Dictionary = {}
var _panel_open := false
var _active_exhibit_id := ""
var _hovered_exhibit_id := ""
var _hovered_elevator_stop := -1
var _hover_poll := 0.0
var _help_visible := true
var _room_poll := 0.0
var _nav_poll := 0.0
var _last_room := ""
var _last_room_id := ""
var _story_signage: Node3D
var _story_card_armed := false
var _story_card_was_showing := false
var _story_card_pos := Vector3.ZERO
var _first_frame_seen := false
var _scene_ready_usec := 0
var _first_frame_usec := 0
var _startup_loaded := false
var _load_count := 0
var _quality_level := "high"
var _quality_report: Dictionary = {}
var _venue_ambient_base := AMBIENT_BASE_ENERGY
var _base_hdri_path := HDRI_PATH
var _venue_profile: Dictionary = {}
var _lens_material: ShaderMaterial
var _lens_time := 0.0
var edit_mode: MuseumExhibitEditMode
var _layout_store: ExhibitLayoutStore
var _saved_layout: Dictionary = {}
var _default_transforms: Dictionary = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Godot 4.7.2 官方导出模板的退出析构有引擎层缺陷：渲染服务器
		# GeometryInstance 缓存清理挂起 15~35s，随后 glslang 工作线程
		# setlocale 双重释放触发 0xC0000374 堆损坏崩溃（同一场景在编辑器
		# 二进制下 0.7s 干净退出，可证与本项目内容无关）。观众视角这就是
		# “关闭展馆卡顿很长时间”。本应用退出时没有任何待落盘状态
		# （布局编辑即时保存到 user://），所以关闭窗口时直接终止进程，
		# 跳过有缺陷的析构；get_tree().quit() 路径（自动化测试）不受影响。
		OS.kill(OS.get_process_id())
		return
	if what == NOTIFICATION_EXIT_TREE:
		# quit() 路径仍走正常析构：退出时显式清空各处静态资源缓存
		# （图片/纹理/GLB/材质/场景）。GDScript 静态变量默认活到渲染
		# 服务器关闭之后，会把 RID 泄漏给引擎的退出检查。
		MuseumExhibitAssets.release_exit_cache()
		MaterialsScript.release_exit_cache()
		AssetLibraryScript.release_exit_cache()
		ModelOrientationScript.release_exit_cache()


func _ready() -> void:
	_scene_ready_usec = Time.get_ticks_usec()
	automation = "--gate-test" in OS.get_cmdline_user_args() \
		or "--gate2-test" in OS.get_cmdline_user_args() \
		or "--gate3-test" in OS.get_cmdline_user_args() \
		or "--benchmark" in OS.get_cmdline_user_args() \
		or "--benchmark-gate3" in OS.get_cmdline_user_args() \
		or "--capture-gate1" in OS.get_cmdline_user_args() \
		or "--capture-gate2" in OS.get_cmdline_user_args() \
		or "--capture-gate3" in OS.get_cmdline_user_args()
	_quality_level = _requested_quality_level()
	_venue_override = _requested_venue_id()
	# Mount the venue pack before the environment is built: the selected HDRI
	# and the hero asset textures live in that pack, not in the base bundle.
	if not _venue_override.is_empty():
		await _mount_venue_pack(_venue_override)
	_setup_environment()
	_setup_sun()
	_setup_lens()
	hud.start_requested.connect(_on_start_requested)
	player.mouse_capture_changed.connect(_on_mouse_capture_changed)
	player.pointer_fallback_changed.connect(_on_pointer_fallback_changed)
	player.primary_clicked.connect(_on_primary_clicked)
	player.fell_from_height.connect(_on_player_fell)
	# 正式参观（非自动化/巡检）时，走出入口大门=立即退出展馆；工具与测试保持传回入口。
	player.exit_on_leave_bounds = not automation
	player.venue_exit_requested.connect(_on_venue_exit_requested)
	exhibit_panel.closed.connect(_on_exhibit_panel_closed)
	exhibit_panel.narrator_requested.connect(_on_narrator_requested)
	narrator.opened.connect(_on_narrator_opened)
	narrator.closed.connect(_on_narrator_closed)
	edit_mode = ExhibitEditModeScript.new() as MuseumExhibitEditMode
	edit_mode.name = "ExhibitEditMode"
	edit_mode.setup(self)
	edit_mode.layout_changed.connect(_on_layout_changed)
	add_child(edit_mode)
	_layout_store = ExhibitLayoutStoreScript.new() as ExhibitLayoutStore
	hud.edit_requested.connect(toggle_edit_mode)
	hud.reset_layout_requested.connect(reset_layout)
	hud.story_exhibit_pick_toggled.connect(_on_story_exhibit_pick)

	var skip_bundle := "--no-bundle" in OS.get_cmdline_user_args()
	var requested := "" if skip_bundle else _requested_bundle_path()
	if not skip_bundle:
		var remote_url := _requested_bundle_url()
		if not remote_url.is_empty():
			requested = await _prepare_remote_bundle(remote_url)
	if requested.is_empty() and not skip_bundle:
		requested = MuseumBundleLoader.find_latest_bundle()
	if not requested.is_empty():
		var loaded := load_bundle(requested)
		if not loaded:
			_load_fallback_venue(load_error)
	elif skip_bundle:
		_load_fallback_venue("Gate 1 灰盒模式（--no-bundle）：未加载展览包。")
	else:
		_load_fallback_venue("未指定展览包。可通过 --bundle=<path> 或导出目录指定。")

	_after_initial_load()
	_install_web_exit_link()
	_maybe_start_export_verification()


func _maybe_start_export_verification() -> void:
	## Gate 11 test hook (~12 lines): Godot 4.7.2 release export templates ignore
	## --script, so the exported client starts the verification tool itself when
	## (and only when) the CI wrapper passes --verify-export=<report>. Normal
	## product runs never pass this flag and are unaffected.
	var report_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--verify-export="):
			report_path = arg.trim_prefix("--verify-export=")
	if report_path.is_empty():
		return
	var verifier_script := load("res://tools/gate11_verify.gd") as Script
	if verifier_script == null:
		push_error("[Gate11] verifier missing: res://tools/gate11_verify.gd")
		get_tree().quit(3)
		return
	var verifier := verifier_script.new() as Node
	if verifier == null:
		get_tree().quit(3)
		return
	verifier.name = "Gate11Verifier"
	add_child(verifier)
	verifier.call("run", self, report_path)


func _process(delta: float) -> void:
	_lens_time += delta
	if _pack_http != null and _loading_label != null:
		var got := _pack_http.get_downloaded_bytes()
		var total := _pack_http.get_body_size()
		if total > 0:
			_loading_label.text = "正在加载场馆资源 %d / %d MB（%d%%）" % [
				got / 1048576,
				total / 1048576,
				int(float(got) / float(total) * 100.0),
			]
		elif got > 0:
			_loading_label.text = "正在加载场馆资源 %d MB" % (got / 1048576)
	if _lens_material != null:
		_lens_material.set_shader_parameter("time", _lens_time)
	if not _first_frame_seen:
		_first_frame_seen = true
		_first_frame_usec = Time.get_ticks_usec()
		_startup_loaded = true
		print("[Gate3] first_frame_ms=%.2f" % (float(_first_frame_usec) / 1000.0))
	if museum == null:
		return
	_room_poll += delta
	if _room_poll >= ROOM_POLL_INTERVAL:
		_room_poll = 0.0
		var info: Dictionary = museum.get_room_info(player.global_position)
		var room_name: String = info.get("name", "博物馆")
		var room_id: String = info.get("id", "")
		museum_audio.set_room(room_id)
		if room_name != _last_room:
			_last_room = room_name
			hud.set_room(room_name, info.get("english", "MUSEUM"))
		if room_id != _last_room_id:
			_last_room_id = room_id
			hud.set_story_room(room_id, room_name)
			# 走进新的一厅：把这一厅（半径内）还没补的模型补上。
			_start_model_stream()
		_update_exhibit_visibility()
		_perf_log_timer += delta
		if _perf_log_timer >= 2.0:
			_perf_log_timer = 0.0
			print("[Perf] fps=%d draws=%d prims=%d stream=%d" % [
				Engine.get_frames_per_second(),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
				_streamed_groups.size(),
			])
		if hud.is_performance_visible():
			hud.update_performance({
				"fps": Engine.get_frames_per_second(),
				"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				"room": room_name,
			})
	# 小地图要跟着走，每个渲染帧都推一次；房间识别仍按轮询节流。
	if not _last_room_id.is_empty():
		_update_story_navigation(_last_room_id)
	_update_hover_prompt(delta)
	_update_story_card_dismiss()


func _update_exhibit_visibility() -> void:
	## 只渲染附近的展品：25 件文物合计 368 万个三角形，全开时兼容渲染器根本
	## 追不上。隐藏的展品仍保留在内存里，走近立即显示，不需要重新下载。
	if _streamed_groups.is_empty() or player == null:
		return
	var origin := player.global_position
	for raw in _streamed_groups:
		var group = raw
		if group == null or not is_instance_valid(group):
			continue
		var node := group as Node3D
		var distance := node.global_position.distance_to(origin)
		if node.visible:
			if distance > EXHIBIT_HIDE_RADIUS:
				node.visible = false
		elif distance <= EXHIBIT_SHOW_RADIUS:
			node.visible = true
	# 灯同样按距离 + 迟滞开关：89 盏灯在 GLES3 下对每个受影响的网格都要算
	# 一遍，超过 58 m 的灯对当前视野没有贡献，关掉能直接省下逐帧光照。
	if museum != null:
		var lighting_root: Node = museum.get_node_or_null("Lighting")
		if lighting_root != null:
			for raw_light in lighting_root.get_children():
				var light_node := raw_light as Light3D
				if light_node == null:
					continue
				var light_distance := light_node.global_position.distance_to(origin)
				if light_node.visible:
					if light_distance > LIGHT_HIDE_RADIUS:
						light_node.visible = false
				elif light_distance <= LIGHT_SHOW_RADIUS:
					light_node.visible = true


## 章节卡只在“刚进厅、还没走动”时停留；观众一向里走就淡出，免得挡住前言墙和展品。
func _update_story_card_dismiss() -> void:
	if player == null or hud == null or not hud.has_story():
		return
	var showing := hud.story_card_showing()
	if showing and not _story_card_was_showing:
		_story_card_armed = true
		_story_card_pos = player.global_position
	elif showing and _story_card_armed:
		var delta_pos := player.global_position - _story_card_pos
		if Vector2(delta_pos.x, delta_pos.z).length() >= 2.2:
			_story_card_armed = false
			hud.story_dismiss_card()
	_story_card_was_showing = hud.story_card_showing()


func _build_story_signage(loader, venue_node: Node3D, layout_venue: Dictionary = {}) -> void:
	if _story_signage != null and is_instance_valid(_story_signage):
		_story_signage.queue_free()
	_story_signage = null
	if loader == null or not loader.has_story() or venue_node == null:
		return
	var occupied: Array = []
	for item in loader.placements:
		if not item is Dictionary:
			continue
		var raw: Variant = (item as Dictionary).get("position", null)
		if raw is Array and (raw as Array).size() == 3:
			var point: Array = raw
			occupied.append(Vector3(float(point[0]), float(point[1]), float(point[2])))
	var signage := StorySignage.new()
	signage.name = "StorySignage"
	venue_node.add_child(signage)
	var active_venue: Dictionary = layout_venue if not layout_venue.is_empty() else loader.venue
	signage.build(venue_node, active_venue, loader.story, occupied, loader.get_title())
	_story_signage = signage


func _update_story_navigation(room_id: String) -> void:
	var forward := Vector3.ZERO
	if player != null:
		forward = -player.global_transform.basis.z
	hud.set_story_navigation(room_id, player.global_position, forward)


## 按章节整理展品目录（id / 标题 / 首图路径），供右侧动线栏的抽屉清单使用。
## 封面纹理在抽屉第一次打开时才加载，装载展览时不付这笔开销。
func _build_story_catalog() -> Array:
	var catalog: Array = []
	if bundle_loader == null:
		return catalog
	for chapter in bundle_loader.get_chapters():
		if not chapter is Dictionary:
			continue
		var room_id := String((chapter as Dictionary).get("room_id", ""))
		if room_id.is_empty():
			continue
		var items: Array = []
		for raw_id in (chapter as Dictionary).get("exhibit_ids", []):
			var exhibit_id := String(raw_id)
			var exhibit: Dictionary = _exhibit_by_id.get(exhibit_id, {})
			if exhibit.is_empty():
				continue
			var image_path := ""
			var media: Dictionary = exhibit.get("media", {})
			var images: Array = media.get("images", [])
			if not images.is_empty() and images[0] is Dictionary:
				var file := String((images[0] as Dictionary).get("file", ""))
				image_path = MuseumExhibitAssets.safe_join(bundle_loader.bundle_dir, file)
			items.append({
				"id": exhibit_id,
				"title": String(exhibit.get("title", "未命名展品")),
				"image": image_path,
			})
		catalog.append({"room_id": room_id, "items": items})
	return catalog


const EXHIBIT_TARGET_MISSING := Vector3(1e9, 1e9, 1e9)


func _on_story_exhibit_pick(exhibit_id: String, picked: bool) -> void:
	if not picked:
		hud.story_clear_exhibit_target()
		return
	var point := _exhibit_target_position(exhibit_id)
	if point == EXHIBIT_TARGET_MISSING:
		return
	var exhibit: Dictionary = _exhibit_by_id.get(exhibit_id, {})
	hud.story_set_exhibit_target(point, String(exhibit.get("title", "展品")))


## 展品的世界坐标：优先取实际展台节点（跟随用户布局编辑），回落锚点位置。
func _exhibit_target_position(exhibit_id: String) -> Vector3:
	var group := _find_display_group(exhibit_id)
	if group != null:
		return group.global_position
	var placement: Dictionary = _placement_by_exhibit.get(exhibit_id, {})
	var anchor_id := String(placement.get("anchor_id", ""))
	if not anchor_id.is_empty():
		return get_anchor_transform(anchor_id).origin
	return EXHIBIT_TARGET_MISSING


func _text_entry_active() -> bool:
	## 讲解员侧栏打开、或任意文本输入控件持有焦点时，键盘输入属于文本，
	## 不能落进下面的全局单键快捷键（G 编辑展台 / F 讲解员 / E 交互 / R 复位…）。
	if narrator != null and narrator.is_open():
		return true
	var viewport := get_viewport()
	if viewport == null:
		return false
	var focus := viewport.gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


func _unhandled_input(event: InputEvent) -> void:
	if _text_entry_active():
		# 文本输入期间只保留 Esc 关闭讲解员/展签，其余按键全部让给输入框。
		if event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel"):
			if narrator.is_open():
				close_narrator()
				get_viewport().set_input_as_handled()
			elif _panel_open:
				close_exhibit_panel()
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("edit_stands"):
		toggle_edit_mode()
		get_viewport().set_input_as_handled()
		return
	if edit_mode != null and edit_mode.is_active:
		# The edit controller owns clicks/Esc while active; only the toggle
		# shortcut above (and the HUD button) reaches past it.
		if event.is_action_pressed("narrator") or event.is_action_pressed("interact") \
				or event.is_action_pressed("release_mouse"):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("narrator"):
		if player.started or automation:
			toggle_narrator()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel"):
		if narrator.is_open():
			close_narrator()
			get_viewport().set_input_as_handled()
			return
		if _panel_open:
			close_exhibit_panel()
			get_viewport().set_input_as_handled()
			return
	if _panel_open:
		return
	if event.is_action_pressed("interact"):
		if player.started and (_try_use_elevator_in_view() or _try_open_exhibit_in_view()):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("toggle_anchors"):
		if museum != null:
			museum.set_anchor_debug_visible(not museum.is_anchor_debug_visible())
			hud.set_anchor_debug(museum.is_anchor_debug_visible())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_performance"):
		if _help_visible:
			hud.set_performance_visible(not hud.is_performance_visible())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("reset_position"):
		if museum != null:
			player.reset_to_spawn()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_help"):
		if player.started and not _panel_open:
			_help_visible = not _help_visible
			hud.set_help_visible(_help_visible)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_quality"):
		toggle_quality()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_audio"):
		toggle_audio()
		get_viewport().set_input_as_handled()


func load_bundle(path: String) -> bool:
	## Load a bundle into the active app. Replaces the venue instance and exits
	## any open label. Called both at startup and by the two-bundle verifier.
	##
	## 建馆阶段先拦住模型解析：台座先建，首帧立刻出来，模型交给
	## _stream_models 在首帧之后并发补上。
	RemoteBundle.defer_parse = true
	if path.strip_edges().is_empty():
		load_error = "展览包路径为空"
		return false
	var next = BundleLoader.open_bundle(path)
	if not next.ok():
		load_error = "展览包无效：" + "；".join(next.errors)
		print("[Gate2] bundle_error=%s" % load_error)
		return false

	if _panel_open:
		exhibit_panel.close_panel()
	if narrator.is_open():
		narrator.close_panel()
	var previous_museum = museum
	var new_museum := next.instantiate_venue(museum_root)
	if new_museum == null:
		load_error = "场馆加载失败：" + "；".join(next.errors)
		print("[Gate2] bundle_error=%s" % load_error)
		return false
	var new_exhibit_root := next.build_exhibits(new_museum)
	if new_exhibit_root == null or not next.errors.is_empty():
		load_error = "展品装载失败：" + "；".join(next.errors)
		print("[Gate2] bundle_error=%s" % load_error)
		if is_instance_valid(new_museum):
			new_museum.free()
		return false

	# Commit only after the new venue and every display were built.
	bundle_loader = next
	bundle_path = next.bundle_path
	load_error = ""
	_exhibit_root = new_exhibit_root
	# 展品在自己构建时就把模型解析好了（模型字节在加载阶段已预取），所以这里
	# 直接把展示组登记进按距离控制的可见性列表，否则 25 件模型永远全渲染。
	_streamed_groups.clear()
	if _exhibit_root != null:
		for child in _exhibit_root.get_children():
			if child is Node3D:
				_streamed_groups.append(child)
	print("[Bundle] visibility groups=%d" % _streamed_groups.size())
	museum = new_museum
	_exhibit_by_id.clear()
	_exhibit_order.clear()
	_placement_by_exhibit.clear()
	for exhibit in next.exhibits:
		var exhibit_id := String(exhibit.get("id", ""))
		_exhibit_by_id[exhibit_id] = exhibit
		_exhibit_order.append(exhibit_id)
	for placement in next.placements:
		_placement_by_exhibit[String(placement.get("exhibit_id", ""))] = placement
	if edit_mode != null and edit_mode.is_active:
		edit_mode.deactivate()
	# Layout-driven presentation (story signage, chapter route, minimap) follows
	# the venue that was just built from res://venues/<id>/venue.json. Bundles
	# carry a historical venue snapshot; an older bundle keeps its exhibitions
	# and explicit placement positions while the redesigned hall supplies rooms,
	# chapter anchors and the tour map.
	var layout_venue: Dictionary = next.venue
	var active_spec: Variant = new_museum.get("venue")
	if active_spec is Dictionary and not (active_spec as Dictionary).is_empty():
		layout_venue = active_spec
	_build_story_signage(next, new_museum, layout_venue)
	hud.set_story(next.story, next.get_title())
	hud.set_story_map(layout_venue)
	hud.set_story_catalog(_build_story_catalog())
	_configure_venue_context(new_museum)
	_record_default_transforms()
	_apply_saved_layout()
	if is_instance_valid(previous_museum):
		previous_museum.free()

	_load_count += 1
	player.reset_to_spawn()
	_hovered_exhibit_id = ""
	_active_exhibit_id = ""
	_panel_open = false
	hud.set_panel_visible(false)
	hud.set_anchor_meta(museum.get_anchor_count())
	hud.set_bundle_info(
		next.get_title(),
		next.exhibits.size(),
		museum.get_anchor_count(),
		next.get_venue_name(),
		"bundle " + String(next.manifest.get("bundle_id", "")).left(8),
		next.warnings,
		""
	)
	hud.set_interact_prompt("")
	var room: Dictionary = museum.get_room_info(player.global_position)
	_last_room = String(room.get("name", "入口门厅"))
	_last_room_id = ""
	hud.set_room(_last_room, String(room.get("english", "ENTRANCE FOYER")))
	museum_audio.setup(player, museum)
	_apply_quality()
	_configure_narrator()
	refocus_if_started()
	var summary := next.summary()
	print("[Gate3] bundle_loaded id=%s title=%s exhibits=%d placements=%d images=%d models=%d audio=%d warnings=%d path=%s" % [
		next.manifest.get("bundle_id", ""),
		next.get_title(),
		next.exhibits.size(),
		next.placements.size(),
		summary["media_counts"]["images"],
		summary["media_counts"]["models"],
		summary["media_counts"]["audio"],
		next.warnings.size(),
		next.bundle_path,
	])
	# Web：模型是延后流式装载的，大厅先出画面再逐件补。
	_start_model_stream()
	return true


func _load_fallback_venue(error_message: String) -> void:
	if museum != null:
		load_error = error_message
		return
	load_error = error_message
	bundle_loader = null
	bundle_path = ""
	_exhibit_by_id.clear()
	_exhibit_order.clear()
	_placement_by_exhibit.clear()
	var packed := load(String(VENUE_SCENES.get(_venue_override, VENUE_SCENES["museum"]))) as PackedScene
	if packed == null:
		packed = load("res://Museum.tscn") as PackedScene
	if packed == null:
		load_error = "无法加载内置场馆场景"
		return
	# Both MuseumVenue (res://Museum.tscn) and the themed VenueBase scenes are
	# valid here; both expose the same runtime contract, so no single concrete
	# type may be assumed.
	var instance := packed.instantiate()
	museum = instance
	if museum == null:
		load_error = "场馆场景实例化失败"
		return
	museum_root.add_child(museum)
	_configure_venue_context(museum)
	player.reset_to_spawn()
	hud.set_anchor_meta(museum.get_anchor_count())
	hud.set_bundle_info(
		"博物馆纪实 · 灰盒",
		0,
		museum.get_anchor_count(),
		"博物馆纪实",
		"未加载 bundle",
		[],
		error_message
	)
	var room: Dictionary = museum.get_room_info(player.global_position)
	_last_room = String(room.get("name", "入口门厅"))
	hud.set_room(_last_room, String(room.get("english", "ENTRANCE FOYER")))
	museum_audio.setup(player, museum)
	print("[Gate3] fallback_venue error=%s anchors=%d" % [error_message, museum.get_anchor_count()])


func _after_initial_load() -> void:
	if automation:
		_prepare_automated_visit()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if museum != null:
		museum_audio.setup(player, museum)
		_apply_quality()
		print("[Gate3] scene_ready_ms=%.2f venue_anchors=%d exhibits=%d tour_length_m=%.2f build_ms=%.2f quality=%s" % [
			float(_scene_ready_usec) / 1000.0,
			museum.get_anchor_count(),
			_exhibit_order.size(),
			museum.get_tour_length(),
			museum.get_build_time_ms(),
			_quality_level,
		])


func _requested_venue_id() -> String:
	## Web builds have no command line, so the venue comes from the page URL:
	##   index.html?venue=gallery
	## The desktop client keeps using --venue=<id> for capture runs.
	var raw := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--venue="):
			raw = arg.trim_prefix("--venue=")
			break
	if raw.is_empty() and OS.has_feature("web"):
		var query := String(JavaScriptBridge.eval("window.location.search || ''", true))
		var marker := query.find("venue=")
		if marker >= 0:
			raw = query.substr(marker + 6)
			var amp := raw.find("&")
			if amp >= 0:
				raw = raw.substr(0, amp)
	var venue := raw.strip_edges().to_lower()
	if venue.is_empty() or not VENUE_SCENES.has(venue):
		return ""
	return venue


func _prepare_loading_layer() -> void:
	if _loading_layer != null:
		return
	_loading_layer = CanvasLayer.new()
	_loading_layer.name = "VenuePackLoading"
	_loading_layer.layer = 120
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.035, 0.033, 0.031, 0.96)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_layer.add_child(backdrop)
	_loading_label = Label.new()
	_loading_label.position = Vector2(540, 430)
	_loading_label.size = Vector2(520, 120)
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 22)
	_loading_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
	_loading_label.text = "正在加载场馆资源…"
	_loading_layer.add_child(_loading_label)
	add_child(_loading_layer)


func _hide_loading_layer() -> void:
	if _loading_layer == null:
		return
	_loading_layer.queue_free()
	_loading_layer = null
	_loading_label = null


func _mount_venue_pack(venue_id: String) -> bool:
	## Desktop: mount res://packs/<pack>.pck when it exists (build_web_packs.py
	## writes them next to the Web build).
	##
	## Web: every venue ships as its own Godot build (build/web/<venue>/), so the
	## selected venue's textures are already inside that build's index.pck. The
	## runtime download path below is kept for a future single-build deployment
	## but is not used by the per-venue builds.
	var pack_name := "venue_%s.pck" % venue_id
	if OS.has_feature("web"):
		return true
	var local := "res://%s/%s" % [VENUE_PACK_DIR, pack_name]
	if FileAccess.file_exists(local):
		return ProjectSettings.load_resource_pack(local, true)
	return false


func _download_pack(pack_name: String, target: String) -> bool:
	_prepare_loading_layer()
	var base_url := ""
	if OS.has_feature("web"):
		base_url = String(JavaScriptBridge.eval("window.location.href.replace(/[^/]*$/, '')", true))
	if base_url.is_empty():
		base_url = "./"
	var url := base_url + VENUE_PACK_DIR + "/" + pack_name
	_pack_http = HTTPRequest.new()
	# Web's HTTPClient only supports the async path; enabling threads makes it
	# try to switch to blocking mode, which fails there.
	_pack_http.use_threads = false
	_pack_http.timeout = 300.0
	_pack_http.download_file = target
	add_child(_pack_http)
	print("[Pack] downloading %s -> %s" % [url, target])
	var err := _pack_http.request(url)
	if err != OK:
		print("[Pack] request failed err=%d" % err)
		_hide_loading_layer()
		return false
	var result: Array = await _pack_http.request_completed
	var code := int(result[1])
	print("[Pack] http=%d target_exists=%s" % [code, FileAccess.file_exists(target)])
	_pack_http.queue_free()
	_pack_http = null
	_hide_loading_layer()
	if code != 200 or not FileAccess.file_exists(target):
		return false
	return true


func _requested_bundle_url() -> String:
	## Web builds read the bundle address from the page URL:
	##   ?bundle=/bundles/<exhibition_id>
	## (a trailing /exhibition.json is optional).
	if not OS.has_feature("web"):
		return ""
	var query := String(JavaScriptBridge.eval("window.location.search || ''", true))
	var marker := query.find("bundle=")
	if marker < 0:
		return ""
	var raw := query.substr(marker + 7)
	var amp := raw.find("&")
	if amp >= 0:
		raw = raw.substr(0, amp)
	var decoded := raw.uri_decode().strip_edges()
	# A path-absolute bundle address ("/bundles/<id>") must become an absolute
	# URL before it reaches HTTPRequest.
	if decoded.begins_with("/"):
		var origin := String(JavaScriptBridge.eval("window.location.origin || ''", true))
		if not origin.is_empty():
			decoded = origin + decoded
	return decoded


func _prepare_remote_bundle(url: String) -> String:
	## Fetch the two manifests and the light media (images, audio), then return
	## the manifest URL that load_bundle() can consume through the RemoteBundle
	## caches.
	##
	## Models are NOT fetched here any more. A 25-exhibit bundle carries ~265 MB
	## of GLBs; downloading them before the hall exists kept the visitor on a
	## black loading screen for minutes and then blew the browser heap. They are
	## streamed in after the first frame by _stream_models(), parsed in parallel
	## and released as soon as the scene exists.
	## Each exhibition reload starts from an empty transport cache: nothing from
	## the previous bundle is addressable any more, and leaving 265 MB of GLB
	## buffers alive behind a venue switch is what kept the tab swapping.
	RemoteBundle.clear()
	var manifest_url := url.trim_suffix("/")
	if not manifest_url.ends_with(".json"):
		manifest_url += "/exhibition.json"
	_prepare_loading_layer()
	_loading_label.text = "正在读取展览清单…"
	var manifest := await RemoteBundle.fetch_json(manifest_url)
	if manifest.is_empty():
		print("[Bundle] manifest fetch failed: %s (%s)" % [manifest_url, RemoteBundle.last_error])
		_hide_loading_layer()
		return ""
	var base_url := manifest_url.rsplit("/", true, 1)[0]
	var venue_rel := String((manifest.get("venue", {}) as Dictionary).get("manifest", "venue.json"))
	var venue_url := base_url + "/" + venue_rel
	if (await RemoteBundle.fetch_json(venue_url)).is_empty():
		print("[Bundle] venue fetch failed: %s (%s)" % [venue_url, RemoteBundle.last_error])
		_hide_loading_layer()
		return ""
	var light_media: Array[String] = []
	var model_count := 0
	_deferred_model_urls.clear()
	for raw in manifest.get("exhibits", []):
		if not raw is Dictionary:
			continue
		var block: Dictionary = (raw as Dictionary).get("media", {})
		for group in ["images", "audio"]:
			for entry in (block.get(group, []) as Array):
				if not entry is Dictionary:
					continue
				var file := String((entry as Dictionary).get("file", ""))
				if file.is_empty():
					continue
				light_media.append(ExhibitAssetsScript.safe_join(base_url, file))
		for entry in (block.get("models", []) as Array):
			if not entry is Dictionary:
				continue
			var model_file := String((entry as Dictionary).get("file", ""))
			if model_file.is_empty():
				continue
			_deferred_model_urls.append(ExhibitAssetsScript.safe_join(base_url, model_file))
			model_count += 1
	print("[Bundle] remote base=%s light_media=%d models_deferred=%d" % [base_url, light_media.size(), model_count])
	_loading_label.text = "正在下载展览图片 0/%d…" % light_media.size()
	var ok := await RemoteBundle.prefetch(light_media, func(done: int, total: int, _url: String) -> void:
		if _loading_label != null:
			_loading_label.text = "正在下载展览图片 %d/%d…" % [done, total]
	)
	print("[Bundle] remote light media ready=%d/%d" % [ok, light_media.size()])
	# 展品模型在加载阶段一次性拉取。减面 + 贴图 1536 之后 25 件合计约 43 MB，
	# 一次性下完再进场，观众看到的是"进门即有模型"，而不是台座空等十几秒。
	if not _deferred_model_urls.is_empty():
		_loading_label.text = "正在下载展品模型 0/%d…" % _deferred_model_urls.size()
		var model_ok := await RemoteBundle.prefetch(
			_deferred_model_urls,
			func(done: int, total: int, _url: String) -> void:
				if _loading_label != null:
					_loading_label.text = "正在下载展品模型 %d/%d…" % [done, total]
		)
		print("[Bundle] remote models ready=%d/%d" % [model_ok, _deferred_model_urls.size()])
	_hide_loading_layer()
	if ok == 0 and not light_media.is_empty():
		return ""
	return manifest_url


## Progressive model streaming (Web).
##
## A 25-exhibit bundle ships ~265 MB of GLB. Waiting for that before the hall is
## even instantiated is what made "进入展馆" look frozen, and parsing all 25 on
## the main thread afterwards made it look hung. So the pedestals are built with
## no model at all (MuseumExhibitBuilder.deferred_models), the first frame paints
## immediately, and this streamer then downloads + parses + attaches one model at
## a time. Each GLB's source bytes are released as soon as its scene exists.
var _model_stream_token := 0
## 加载阶段就预取的展品模型地址（顺序与 manifest 一致），进场后直接解析。
var _deferred_model_urls: Array[String] = []


func _start_model_stream() -> void:
	if bundle_loader == null or bundle_loader.exhibit_builder == null:
		return
	if _stream_active:
		return
	var builder = bundle_loader.exhibit_builder
	if builder.deferred_models.is_empty():
		return
	_stream_active = true
	_model_stream_token += 1
	# 从这里开始允许真正解析（建馆阶段被 defer_parse 拦住）。
	RemoteBundle.defer_parse = false
	var entries: Array = builder.deferred_models.duplicate()
	builder.deferred_models.clear()
	# 离出生点近的台座先补：观众一进厅，本厅的展品就是齐的。
	var origin: Vector3 = player.global_position if player != null else Vector3.ZERO
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var group_a = a.get("group", null)
		var group_b = b.get("group", null)
		var dist_a := INF
		var dist_b := INF
		if group_a != null and is_instance_valid(group_a):
			dist_a = (group_a as Node3D).global_position.distance_squared_to(origin)
		if group_b != null and is_instance_valid(group_b):
			dist_b = (group_b as Node3D).global_position.distance_squared_to(origin)
		return dist_a < dist_b
	)
	# 只补观众附近的展品：其余留在队列里，等走到那一厅再补。25 件全塞进
	# 场景会同时占用上千 MB 显存，并让每帧多处理两百多万个三角形。
	var near: Array = []
	var far: Array = []
	for entry in entries:
		if not entry is Dictionary:
			continue
		var group = (entry as Dictionary).get("group", null)
		var distance := 0.0
		if group != null and is_instance_valid(group):
			distance = (group as Node3D).global_position.distance_to(origin)
		if distance <= MODEL_STREAM_RADIUS:
			near.append(entry)
		else:
			far.append(entry)
	for entry in far:
		builder.deferred_models.append(entry)
	if near.is_empty():
		_stream_active = false
		return
	print("[Stream] near=%d deferred=%d radius=%.0f" % [near.size(), far.size(), MODEL_STREAM_RADIUS])
	_stream_models(near, _model_stream_token, builder)


## 4 = 并发下载窗口。浏览器对同一主机的连接上限是 6，但每件模型解析完还要
## 在主线程上传纹理，窗口开太大只会把内存峰值堆高。
const MODEL_STREAM_WINDOW := 12
## 只补这个半径内的展品（米）。museum 一厅约 12–20 m，34 m 覆盖本厅与相邻
## 门洞；更远的展品留在 builder.deferred_models，等观众走过去再补。
const MODEL_STREAM_RADIUS := 34.0
## 超过这个距离的展品隐藏（不渲染）。纹理与显存保留，只跳过绘制。
## 18 m 大致等于"本厅 + 门洞对面"：入口门厅能看到中央大厅的楼梯口，但看不
## 到东西两翼；21 件同时绘制是 300 万个三角形，6–8 件大约 80 万。
## 展品显示/隐藏半径（迟滞）：进入 30 m 显示，走出 42 m 才隐藏。两个阈值
## 之间的死区消除边界抖动 —— 之前单阈值 9 m，观众站定微微转身就会让展台和
## 它的补光在"亮/灭"之间来回跳。
const EXHIBIT_SHOW_RADIUS := 16.0
const EXHIBIT_HIDE_RADIUS := 25.0
## 灯光同样带迟滞，且范围更大：一盏灯的光斑能照到 20 m 外的墙。
const LIGHT_SHOW_RADIUS := 34.0
const LIGHT_HIDE_RADIUS := 46.0

var _streamed_groups: Array = []
## A streamer run is in flight. Room changes fire _start_model_stream() again;
## without this guard a second run bumps the token, cancels the first one and
## silently drops the models it had not reached yet.
var _stream_active := false
## 两秒一次的性能采样，便于在浏览器控制台核对帧率与绘制量。
var _perf_log_timer := 0.0


func _stream_models(entries: Array, token: int, builder) -> void:
	var total := entries.size()
	var attached := 0
	var failed := 0
	var tree := get_tree()
	var started_usec := Time.get_ticks_usec()
	print("[Stream] models queued=%d window=%d" % [total, MODEL_STREAM_WINDOW])
	var index := 0
	while index < total:
		if tree == null or not is_inside_tree() or token != _model_stream_token:
			print("[Stream] cancelled after %d/%d" % [attached + failed, total])
			return
		var slice: Array = entries.slice(index, mini(index + MODEL_STREAM_WINDOW, total))
		var next_index := index + MODEL_STREAM_WINDOW
		# Fetch the whole slice concurrently first: the per-model `ensure_bytes`
		# below then hits the cache. Sequential fetches made a 21-model bundle
		# take 154 s; six in flight brings it under a minute.
		var slice_urls: Array[String] = []
		for raw in slice:
			if raw is Dictionary:
				var candidate := String((raw as Dictionary).get("path", ""))
				if not candidate.is_empty():
					slice_urls.append(candidate)
		if not slice_urls.is_empty():
			await RemoteBundle.prefetch(slice_urls, Callable(), MODEL_STREAM_WINDOW)
		# 这一窗口的解析任务先全部提交给 WorkerThreadPool，再逐个收结果：
		# 单件解析约 200 ms，6 件并发约 400 ms，而不是排队 1.2 s。
		for entry in slice:
			if not entry is Dictionary:
				continue
			var pre_url := String((entry as Dictionary).get("path", ""))
			if not pre_url.is_empty():
				# 无条件提交：request_glb 自己会跳过已缓存的，这样整窗模型在
				# WorkerThreadPool 里并行解析，主线程只等结果。
				ExhibitAssetsScript.request_glb(pre_url)
		for entry in slice:
			if tree == null or not is_inside_tree() or token != _model_stream_token:
				return
			if not entry is Dictionary:
				continue
			var group = (entry as Dictionary).get("group", null)
			if group == null or not is_instance_valid(group):
				continue
			var url := String((entry as Dictionary).get("path", ""))
			if url.is_empty():
				continue
			var model_usec := Time.get_ticks_usec()
			if not RemoteBundle.has_bytes(url) and not (await RemoteBundle.ensure_bytes(url)):
				failed += 1
				print("[Stream] fetch failed %s (%s)" % [url, RemoteBundle.last_error])
				continue
			var fetch_done_usec := Time.get_ticks_usec()
			print("[Stream] fetched %s bytes=%d fetch=%dms" % [
				url.get_file(), RemoteBundle.cached_bytes(url).size(), (fetch_done_usec - model_usec) / 1000,
			])
			# 解析丢进 WorkerThreadPool：单个 GLB 5–25 MB，主线程解析就是一整帧卡死。
			ExhibitAssetsScript.request_glb(url)
			print("[Stream] parse queued %s pending=%s" % [url.get_file(), str(ExhibitAssetsScript.is_glb_pending(url))])
			await ExhibitAssetsScript.await_glb_ready(url)
			if tree == null or not is_inside_tree() or token != _model_stream_token:
				return
			var parsed_usec := Time.get_ticks_usec()
			print("[Stream] parsed %s parse=%dms" % [url.get_file(), (parsed_usec - fetch_done_usec) / 1000])
			var ok: bool = builder.attach_deferred_model(entry)
			var attach_usec := Time.get_ticks_usec()
			if ok:
				attached += 1
			else:
				failed += 1
			RemoteBundle.drop(url)
			print("[Stream] %d/%d %s fetch=%dms parse=%dms attach=%dms" % [
				attached + failed,
				total,
				"ok" if ok else "FAIL",
				(fetch_done_usec - model_usec) / 1000,
				(parsed_usec - fetch_done_usec) / 1000,
				(attach_usec - parsed_usec) / 1000,
			])
			await tree.process_frame
		index = next_index
	print("[Stream] models attached=%d failed=%d total_ms=%d" % [
		attached,
		failed,
		(Time.get_ticks_usec() - started_usec) / 1000,
	])
	_stream_active = false


func _query_param(param_name: String) -> String:
	## Web builds take their knobs from the page query string.
	if not OS.has_feature("web"):
		return ""
	var query := String(JavaScriptBridge.eval("window.location.search || ''", true))
	var marker := query.find(param_name + "=")
	if marker < 0:
		return ""
	var raw := query.substr(marker + param_name.length() + 1)
	var amp := raw.find("&")
	if amp >= 0:
		raw = raw.substr(0, amp)
	return raw.uri_decode().strip_edges()


func _install_web_exit_link() -> void:
	## The tour opens as its own top-level page (cross-origin isolation needs
	## that), so it carries a plain DOM link back to the exhibition page.
	if not OS.has_feature("web"):
		return
	var back := _query_param("return")
	if back.is_empty():
		return
	var script := (
		"(function(){var a=document.createElement('a');a.href="
		+ JSON.stringify(back)
		+ ";a.textContent='← 退出参观';"
		+ "a.style.cssText='position:fixed;top:14px;left:16px;z-index:2147483647;"
		+ "padding:8px 14px;border-radius:999px;background:rgba(10,9,7,.62);"
		+ "color:#f3ecdd;font:13px/1.2 -apple-system,BlinkMacSystemFont,Segoe UI,sans-serif;"
		+ "text-decoration:none;backdrop-filter:blur(8px);"
		+ "border:1px solid rgba(255,255,255,.16)';document.body.appendChild(a);})()"
	)
	JavaScriptBridge.eval(script, true)


func _requested_bundle_path() -> String:
	var args := OS.get_cmdline_user_args()
	for index in range(args.size()):
		var arg := args[index]
		if arg.begins_with("--bundle="):
			return arg.trim_prefix("--bundle=")
		if arg == "--bundle" and index + 1 < args.size():
			return args[index + 1]
	var environment_path := OS.get_environment("GODOT_BUNDLE")
	if not environment_path.is_empty():
		return environment_path
	return ""


func _requested_quality_level() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			var requested := Gate3Quality.normalize(arg.trim_prefix("--quality="))
			if not requested.is_empty():
				return requested
	# Web 版没有命令行，档位从页面 URL 来：index.html?quality=low
	var from_url := Gate3Quality.normalize(_query_param("quality"))
	if not from_url.is_empty():
		return from_url
	return Gate3Quality.auto_level()


func set_quality_level(level: String) -> void:
	var normalized := Gate3Quality.normalize(level)
	if normalized.is_empty():
		return
	_quality_level = normalized
	_apply_quality()
	if player.started and not automation and not _panel_open:
		player.set_ui_locked(false)


func toggle_quality() -> void:
	set_quality_level(Gate3Quality.next_level(_quality_level))


func get_quality_level() -> String:
	return _quality_level


func get_quality_report() -> Dictionary:
	return _quality_report.duplicate(true)


func toggle_audio() -> void:
	if museum_audio == null:
		return
	museum_audio.toggle_mute()
	_update_mode_hud()


func is_audio_muted() -> bool:
	return museum_audio != null and museum_audio.is_muted()


func _apply_quality() -> void:
	if world_environment == null or world_environment.environment == null:
		return
	_quality_report = Gate3Quality.apply(
		_quality_level,
		get_viewport(),
		world_environment.environment,
		sun,
		museum,
		_venue_ambient_base,
		_venue_profile
	)
	_update_mode_hud()
	print("[Gate3] quality=%s render_scale=%.2f lights=%d/%d shadows=%d lightmap=%s" % [
		_quality_report.get("quality", _quality_level),
		_quality_report.get("render_scale", 1.0),
		_quality_report.get("lights_visible", 0),
		_quality_report.get("lights_total", 0),
		_quality_report.get("shadow_lights", 0),
		str(_quality_report.get("lightmap_available", false)),
	])


func _update_mode_hud() -> void:
	if hud == null:
		return
	hud.set_gate3_mode(
		Gate3Quality.label_for(_quality_level),
		is_audio_muted(),
		bool(_quality_report.get("lightmap_available", false))
	)


func _on_start_requested() -> void:
	if automation:
		return
	hud.begin_visit()
	player.start_visit(true)
	if museum_audio != null:
		museum_audio.start_ambience()
	_sync_pointer_state()
	if museum != null:
		var room: Dictionary = museum.get_room_info(player.global_position)
		hud.set_room(String(room.get("name", "入口门厅")), String(room.get("english", "ENTRANCE FOYER")))
		_last_room_id = String(room.get("id", "entrance_foyer"))
		hud.set_story_room(_last_room_id, String(room.get("name", "入口门厅")))
		museum_audio.set_room(_last_room_id)


func _on_mouse_capture_changed(_captured: bool) -> void:
	_sync_pointer_state()
	if not _captured():
		hud.set_interact_prompt("")


func _on_pointer_fallback_changed(_active: bool) -> void:
	_sync_pointer_state()


func _on_primary_clicked() -> void:
	if edit_mode != null and edit_mode.is_active:
		# The center crosshair grabs/drops displays in edit mode.
		edit_mode.handle_primary_click()
		return
	if _panel_open or narrator.is_open() or not player.started:
		return
	if not _try_use_elevator_in_view():
		_try_open_exhibit_in_view()


func _on_player_fell(from_y: float) -> void:
	print("[Gate2] fall_guard_reset from_y=%.2f" % from_y)


func _on_venue_exit_requested() -> void:
	## 走出大门立即退出：Web 版回到展览页（与左上角"退出参观"同一去向），
	## 桌面版直接结束进程（与关闭窗口同一路径，绕开导出模板的析构缺陷）。
	print("[Gate2] venue_exit_at_door")
	if OS.has_feature("web"):
		_exit_web_to_return_url()
	else:
		OS.kill(OS.get_process_id())


func _exit_web_to_return_url() -> void:
	var back := _query_param("return")
	var script := "history.back()"
	if not back.is_empty():
		script = "window.location.href = " + JSON.stringify(back)
	JavaScriptBridge.eval(script, true)


func _on_exhibit_panel_closed() -> void:
	_panel_open = false
	_active_exhibit_id = ""
	_hovered_exhibit_id = ""
	hud.set_panel_visible(false)
	hud.set_interact_prompt("")
	if player.started and not narrator.is_open():
		player.set_ui_locked(false)
	_sync_pointer_state()


func _sync_pointer_state() -> void:
	if hud == null or player == null:
		return
	if edit_mode != null and edit_mode.is_active:
		# Edit mode keeps the captured look: crosshair visible, no hints.
		hud.set_pointer_state(player.is_mouse_captured(), false, false)
		return
	var blocked: bool = _panel_open or narrator.is_open()
	hud.set_pointer_state(player.is_mouse_captured(), player.is_pointer_fallback_active(), blocked, player.is_pointer_pending())


func sync_pointer_state() -> void:
	_sync_pointer_state()


func toggle_edit_mode() -> void:
	if edit_mode == null:
		return
	if edit_mode.is_active:
		edit_mode.deactivate()
		_sync_pointer_state()
		return
	if bundle_loader == null:
		hud.set_interact_prompt("")
		return
	if narrator.is_open():
		close_narrator()
	if _panel_open:
		close_exhibit_panel()
	edit_mode.activate()
	_sync_pointer_state()


func _layout_context() -> Dictionary:
	## Stand positions are hall-local coordinates, so a saved layout must be
	## tied to the venue it was arranged in. Re-publishing the exhibition into
	## another hall invalidates it.
	if bundle_loader == null:
		return {}
	var venue_block: Dictionary = bundle_loader.manifest.get("venue", {})
	var venue_id := String(venue_block.get("id", ""))
	if venue_id.is_empty():
		return {}
	# A hall can keep the same id while its rooms and anchor grid are rebuilt.
	# Revision changes discard old hall-local edits instead of laying them over
	# the newly curated default arrangement.
	return {
		"venue_id": venue_id,
		"layout_revision": int(venue_block.get("layout_revision", 1)),
	}


func _on_layout_changed(exhibit_id: String, position: Vector3, yaw_degrees: float) -> void:
	## Persist one stand move. Layouts are keyed by exhibition id and live in
	## user://; the bundle itself is never touched.
	if bundle_loader == null:
		return
	var exhibition: Dictionary = bundle_loader.manifest.get("exhibition", {})
	var exhibition_id := String(exhibition.get("id", ""))
	if exhibition_id.is_empty():
		return
	_saved_layout[exhibit_id] = {
		"position": [position.x, position.y, position.z],
		"rotation_y_deg": yaw_degrees,
	}
	_layout_store.save_layout(exhibition_id, _saved_layout, _layout_context())


func reset_layout() -> void:
	if bundle_loader == null:
		return
	var exhibition: Dictionary = bundle_loader.manifest.get("exhibition", {})
	var exhibition_id := String(exhibition.get("id", ""))
	_layout_store.clear_layout(exhibition_id)
	_saved_layout.clear()
	_restore_default_transforms()
	if edit_mode != null and edit_mode.is_active:
		hud.set_edit_hint("已恢复策展默认布局")


func _restore_default_transforms() -> void:
	if _exhibit_root == null:
		return
	for exhibit_id in _default_transforms:
		var group := _find_display_group(exhibit_id)
		if group == null:
			continue
		var transform: Transform3D = _default_transforms[exhibit_id]
		group.global_transform = transform


func _find_display_group(exhibit_id: String) -> Node3D:
	if _exhibit_root == null:
		return null
	for child in _exhibit_root.get_children():
		if child is Node3D and String((child as Node3D).get_meta("exhibit_id", "")) == exhibit_id:
			return child as Node3D
	return null


func _record_default_transforms() -> void:
	_default_transforms.clear()
	if _exhibit_root == null:
		return
	for child in _exhibit_root.get_children():
		if child is Node3D and (child as Node3D).is_in_group("exhibit_displays"):
			_default_transforms[String((child as Node3D).get_meta("exhibit_id", ""))] = \
				(child as Node3D).global_transform


func _apply_saved_layout() -> void:
	if _exhibit_root == null or bundle_loader == null:
		return
	var exhibition: Dictionary = bundle_loader.manifest.get("exhibition", {})
	var exhibition_id := String(exhibition.get("id", ""))
	if exhibition_id.is_empty():
		return
	var payload := _layout_store.load_payload(exhibition_id)
	var saved: Dictionary = {}
	var saved_context: Dictionary = {}
	if not payload.is_empty():
		var raw_placements: Variant = payload.get("placements", {})
		if raw_placements is Dictionary:
			saved = raw_placements.duplicate(true)
		var raw_context: Variant = payload.get("context", {})
		if raw_context is Dictionary:
			saved_context = raw_context
	if not saved.is_empty() and saved_context != _layout_context():
		# The stored layout was arranged in another hall (or predates context
		# tracking). Positions are hall-local, so applying them would keep the
		# old hall's arrangement; drop the file and fall back to the new hall's
		# default curated layout.
		_layout_store.clear_layout(exhibition_id)
		saved = {}
		print("[Gate3] layout_discarded exhibition=%s reason=venue_changed" % exhibition_id)
	_saved_layout = saved
	var applied := 0
	for exhibit_id in _saved_layout:
		var entry: Dictionary = _saved_layout[exhibit_id]
		var group := _find_display_group(exhibit_id)
		if group == null:
			continue
		var raw_position: Variant = entry.get("position", null)
		if raw_position is Array and (raw_position as Array).size() == 3:
			var values: Array = raw_position
			group.global_position = Vector3(float(values[0]), float(values[1]), float(values[2]))
			applied += 1
		if entry.has("rotation_y_deg"):
			group.rotation.y = deg_to_rad(float(entry["rotation_y_deg"]))
	if applied > 0:
		print("[Gate3] layout_applied exhibition=%s stands=%d" % [exhibition_id, applied])


func _captured() -> bool:
	return player != null and player.is_mouse_captured()


func refocus_if_started() -> void:
	if player.started and not automation and not _panel_open and not narrator.is_open():
		player.set_ui_locked(false)


func _update_hover_prompt(delta: float) -> void:
	if edit_mode != null and edit_mode.is_active:
		if not _hovered_exhibit_id.is_empty() or _hovered_elevator_stop >= 0:
			_hovered_exhibit_id = ""
			_hovered_elevator_stop = -1
			hud.set_interact_prompt("")
		return
	if not player.started or _panel_open or narrator.is_open() or not _help_visible or not player.is_pointer_active():
		if not _hovered_exhibit_id.is_empty() or _hovered_elevator_stop >= 0:
			_hovered_exhibit_id = ""
			_hovered_elevator_stop = -1
			hud.set_interact_prompt("")
		return
	_hover_poll += delta
	if _hover_poll < INTERACT_POLL_INTERVAL:
		return
	_hover_poll = 0.0
	var exhibit_id := find_exhibit_in_view()
	var elevator_stop := -1 if not exhibit_id.is_empty() else _elevator_stop_in_view()
	if exhibit_id == _hovered_exhibit_id and elevator_stop == _hovered_elevator_stop:
		return
	_hovered_exhibit_id = exhibit_id
	_hovered_elevator_stop = elevator_stop
	if exhibit_id.is_empty():
		if elevator_stop >= 0:
			if _elevator_is_station_button_in_view():
				hud.set_interact_prompt("乘梯前往第 %d 层" % (elevator_stop + 1), "乘坐")
			else:
				hud.set_interact_prompt("电梯舱内按钮 · %d 层" % (elevator_stop + 1), "前往")
		else:
			hud.set_interact_prompt("")
	else:
		var exhibit: Dictionary = _exhibit_by_id.get(exhibit_id, {})
		hud.set_interact_prompt(String(exhibit.get("title", "展品")))


func find_exhibit_in_view() -> String:
	if museum == null or player == null:
		return ""
	var camera := player.camera
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * INTERACT_DISTANCE
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 << 2)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	var collider: Object = hit.get("collider")
	if collider == null or not collider.has_meta("exhibit_id"):
		return ""
	return String(collider.get_meta("exhibit_id"))


func try_open_exhibit_in_view() -> bool:
	## Used by the E key, pointer clicks and the automated acceptance test.
	var exhibit_id := find_exhibit_in_view()
	if exhibit_id.is_empty():
		return false
	return open_exhibit_by_id(exhibit_id)


func _try_open_exhibit_in_view() -> bool:
	return try_open_exhibit_in_view()


func _try_use_elevator_in_view() -> bool:
	var hit := _interaction_hit_in_view()
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if collider == null or not collider.has_meta("elevator_controller"):
		return false
	var controller: Object = collider.get_meta("elevator_controller")
	if controller == null:
		return false
	if bool(collider.get_meta("elevator_platform", false)) and controller.has_method("ride_from_platform"):
		controller.call("ride_from_platform", player)
		return true
	if not collider.has_meta("elevator_stop") or not controller.has_method("travel_to_stop"):
		return false
	var stop := int(collider.get_meta("elevator_stop"))
	if bool(collider.get_meta("elevator_ride", false)) and controller.has_method("ride_to_stop"):
		controller.call("ride_to_stop", stop, player)
	else:
		controller.call("travel_to_stop", stop, player)
	return true


func _elevator_stop_in_view() -> int:
	var hit := _interaction_hit_in_view()
	if hit.is_empty():
		return -1
	var collider: Object = hit.get("collider")
	if collider == null:
		return -1
	if bool(collider.get_meta("elevator_platform", false)):
		return 1 if player.global_position.y < 2.2 else 0
	if not collider.has_meta("elevator_stop"):
		return -1
	return int(collider.get_meta("elevator_stop"))


func _elevator_is_station_button_in_view() -> bool:
	var hit := _interaction_hit_in_view()
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	return collider != null and (
		bool(collider.get_meta("elevator_ride", false))
		or bool(collider.get_meta("elevator_platform", false))
	)


func _interaction_hit_in_view() -> Dictionary:
	if player == null:
		return {}
	var from := player.camera.global_position
	var to := from - player.camera.global_transform.basis.z * INTERACT_DISTANCE
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 << 2)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	return player.get_world_3d().direct_space_state.intersect_ray(query)


func open_exhibit_by_id(exhibit_id: String) -> bool:
	if museum == null or _panel_open:
		return false
	var exhibit: Dictionary = _exhibit_by_id.get(exhibit_id, {})
	if exhibit.is_empty():
		return false
	var index := _exhibit_order.find(exhibit_id)
	if index < 0:
		return false
	_panel_open = true
	_active_exhibit_id = exhibit_id
	_hovered_exhibit_id = ""
	player.set_ui_locked(true)
	hud.set_interact_prompt("")
	hud.set_pointer_state(false, player.is_pointer_fallback_active(), true)
	if narrator.is_open():
		narrator.set_exhibit(exhibit, index, _exhibit_order.size())
		exhibit_panel.set_side_inset(NARRATOR_INSET)
	exhibit_panel.open_exhibit(exhibit, bundle_loader.bundle_dir, index, _exhibit_order.size())
	# 看过本厅至少一件展品：小地图光点从“本厅”切换到下一个还没看的厅。
	var chapter: Dictionary = bundle_loader.chapter_for_exhibit(exhibit_id)
	if not chapter.is_empty():
		hud.story_mark_room_viewed(String(chapter.get("room_id", "")))
	return true


func close_exhibit_panel() -> void:
	if exhibit_panel.visible:
		exhibit_panel.close_panel()


func toggle_narrator() -> void:
	if narrator.is_open():
		close_narrator()
	else:
		open_narrator()


func open_narrator() -> void:
	if museum == null or bundle_loader == null:
		return
	# 已经聊着某件展品时，重新拉出侧栏不要把它重置成“整场”。
	if not _active_exhibit_id.is_empty():
		var exhibit: Dictionary = _exhibit_by_id.get(_active_exhibit_id, {})
		var index := _exhibit_order.find(_active_exhibit_id)
		narrator.set_exhibit(exhibit, index, _exhibit_order.size())
	narrator.open_panel()


func close_narrator() -> void:
	narrator.close_panel()


func is_narrator_open() -> bool:
	return narrator.is_open()


func _on_narrator_requested() -> void:
	open_narrator()


func _on_narrator_opened() -> void:
	if player.started:
		player.set_ui_locked(true)
	hud.set_panel_visible(true)
	hud.set_interact_prompt("")
	_sync_narrator_inset()
	_sync_pointer_state()


func _on_narrator_closed() -> void:
	_sync_narrator_inset()
	if not _panel_open:
		hud.set_panel_visible(false)
		if player.started:
			player.set_ui_locked(false)
	_sync_pointer_state()


func _sync_narrator_inset() -> void:
	exhibit_panel.set_side_inset(NARRATOR_INSET if narrator.is_open() else 0.0)


func _narrator_api_base() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--api-base="):
			return arg.trim_prefix("--api-base=").strip_edges()
	var from_env := OS.get_environment("DCP_API_BASE").strip_edges()
	if not from_env.is_empty():
		return from_env
	if OS.has_feature("web"):
		# Web builds talk to their own origin: the static host proxies /api to
		# the FastAPI backend, so no CORS or absolute host is needed.
		var query := String(JavaScriptBridge.eval("window.location.search || ''", true))
		var marker := query.find("api=")
		if marker >= 0:
			var raw := query.substr(marker + 4)
			var amp := raw.find("&")
			if amp >= 0:
				raw = raw.substr(0, amp)
			var explicit := raw.uri_decode().strip_edges()
			if not explicit.is_empty():
				return explicit
		var origin := String(JavaScriptBridge.eval("window.location.origin || ''", true))
		if not origin.is_empty():
			return origin
	return "http://127.0.0.1:8000"


func _configure_narrator() -> void:
	if bundle_loader == null:
		return
	var exhibition: Dictionary = bundle_loader.manifest.get("exhibition", {})
	narrator.reset()
	narrator.configure(
		_narrator_api_base(),
		String(exhibition.get("id", "")),
		String(exhibition.get("title", "这场展览")),
		bundle_loader.exhibits.size()
	)
	if not _active_exhibit_id.is_empty():
		var exhibit: Dictionary = _exhibit_by_id.get(_active_exhibit_id, {})
		narrator.set_exhibit(exhibit, _exhibit_order.find(_active_exhibit_id), _exhibit_order.size())


func is_label_open() -> bool:
	return _panel_open


func get_active_exhibit_id() -> String:
	return _active_exhibit_id


func get_panel_media_kind() -> String:
	return exhibit_panel.get_media_kind()


func get_loaded_bundle_summary() -> Dictionary:
	if bundle_loader == null:
		return {
			"loaded": false,
			"error": load_error,
			"exhibit_count": 0,
			"exhibit_ids": [],
			"bundle_path": "",
			"label_panel_open": _panel_open,
		}
	var summary := bundle_loader.summary()
	summary["loaded"] = true
	summary["load_error"] = load_error
	summary["exhibit_ids"] = _exhibit_order.duplicate()
	summary["label_panel_open"] = _panel_open
	summary["display_count"] = _count_displays()
	summary["label_3d_count"] = _count_label_3d()
	return summary


func get_exhibit_record(exhibit_id: String) -> Dictionary:
	return (_exhibit_by_id.get(exhibit_id, {}) as Dictionary).duplicate(true)


func get_placement_for_exhibit(exhibit_id: String) -> Dictionary:
	return (_placement_by_exhibit.get(exhibit_id, {}) as Dictionary).duplicate(true)


func get_anchor_transform(anchor_id: String) -> Transform3D:
	if museum == null:
		return Transform3D()
	var marker := museum.get_node_or_null("Anchors/" + anchor_id) as Marker3D
	if marker == null:
		return Transform3D()
	return marker.global_transform


func get_load_count() -> int:
	return _load_count


func _count_displays() -> int:
	if museum == null:
		return 0
	var root = museum.get_node_or_null("BoundExhibits")
	if root == null:
		return 0
	return root.get_child_count()


func _count_label_3d() -> int:
	if museum == null:
		return 0
	var root = museum.get_node_or_null("BoundExhibits")
	if root == null:
		return 0
	return root.find_children("*", "Label3D", true, false).size()


func _prepare_automated_visit() -> void:
	player.set_automation_mode(true)
	player.started = true
	hud.hide_start_overlay_for_capture()
	hud.hide()
	hud.started = true
	if _panel_open:
		exhibit_panel.close_panel()


func prepare_for_capture(show_hud: bool = false) -> void:
	player.set_automation_mode(true)
	player.started = true
	_last_room_id = ""
	hud.hide_start_overlay_for_capture()
	if not show_hud:
		hud.hide()
	else:
		hud.visible = true
		hud.crosshair.hide()
		hud.release_hint.hide()
		hud.perf_panel.hide()


func set_capture_camera(world_position: Vector3, yaw_degrees: float, pitch_degrees: float) -> void:
	player.teleport_for_capture(world_position, yaw_degrees, pitch_degrees)


func disable_vsync_for_measurement() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0


func get_startup_metrics() -> Dictionary:
	if museum == null:
		return {
			"scene_ready_ms": float(_scene_ready_usec) / 1000.0,
			"first_frame_ms": float(_first_frame_usec) / 1000.0 if _startup_loaded else -1.0,
			"bundle_loaded": false,
			"load_error": load_error,
		}
	return {
		"scene_ready_ms": float(_scene_ready_usec) / 1000.0,
		"first_frame_ms": float(_first_frame_usec) / 1000.0 if _startup_loaded else -1.0,
		"build_ms": museum.get_build_time_ms(),
		"museum_triangles": museum.get_mesh_metrics().get("triangles", 0),
		"mesh_instances": museum.get_mesh_metrics().get("mesh_instances", 0),
		"collision_shapes": museum.get_mesh_metrics().get("collision_shapes", 0),
		"anchors": museum.get_anchor_count(),
		"tour_length_m": museum.get_tour_length(),
		"bundle_loaded": bundle_loader != null,
		"bundle_id": bundle_loader.manifest.get("bundle_id", "") if bundle_loader != null else "",
		"exhibit_count": _exhibit_order.size(),
		"exhibit_displays": _count_displays(),
		"label_3d_count": _count_label_3d(),
		"lights": museum.get_mesh_metrics().get("lights", 0),
		"quality": _quality_level,
		"quality_report": _quality_report.duplicate(true),
		"lightmap": museum.get_lightmap_info(),
		"hdri": _base_hdri_path,
		"sky_shader": String(_venue_profile.get("sky_shader", "")),
		"audio_muted": is_audio_muted(),
		"load_error": load_error,
	}


func get_runtime_metrics() -> Dictionary:
	return {
		"fps": Engine.get_frames_per_second(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"video_memory_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0),
		"viewport": get_viewport().get_visible_rect().size,
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"quality": _quality_level,
		"render_scale": _quality_report.get("render_scale", 1.0),
		"lights_visible": _quality_report.get("lights_visible", 0),
		"shadow_lights": _quality_report.get("shadow_lights", 0),
		"lightmap_available": _quality_report.get("lightmap_available", false),
		"lightmap_applied": _quality_report.get("lightmap_available", false),
		"ssil": _quality_report.get("ssil", false),
		"ssr": _quality_report.get("ssr", false),
		"sdfgi": _quality_report.get("sdfgi", false),
		"ambient_energy": _quality_report.get("ambient_energy", 0.0),
		"lens": _lens_material != null,
		"lightmap_users": museum.get_lightmap_info().get("users", 0) if museum != null else 0,
		"audio_muted": is_audio_muted(),
	}


func _setup_environment() -> void:
	var environment := Environment.new()
	var sky := Sky.new()
	var hdri := _load_hdri_texture(_base_hdri_path)
	if hdri != null:
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = hdri
		panorama.energy_multiplier = 0.9
		sky.sky_material = panorama
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		environment.background_mode = Environment.BG_SKY
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		environment.ambient_light_sky_contribution = 1.0
	else:
		var fallback := ProceduralSkyMaterial.new()
		fallback.sky_top_color = Color(0.10, 0.15, 0.24)
		fallback.sky_horizon_color = Color(0.55, 0.42, 0.31)
		fallback.ground_bottom_color = Color(0.035, 0.03, 0.025)
		fallback.ground_horizon_color = Color(0.14, 0.11, 0.085)
		sky.sky_material = fallback
		environment.background_mode = Environment.BG_SKY
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.54, 0.58, 0.68)
		environment.ambient_light_sky_contribution = 0.0
	environment.sky = sky
	environment.background_energy_multiplier = 0.62
	environment.ambient_light_energy = AMBIENT_BASE_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.99
	environment.tonemap_white = 4.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.15
	environment.ssao_intensity = 2.0
	environment.ssao_power = 1.5
	environment.ssao_detail = 0.65
	environment.ssao_horizon = 0.06
	environment.ssao_sharpness = 0.98
	environment.ssao_light_affect = 0.14
	environment.ssao_ao_channel_affect = 0.0
	environment.ssil_enabled = true
	environment.ssil_radius = 2.8
	environment.ssil_intensity = 1.8
	environment.ssil_sharpness = 0.98
	environment.ssil_normal_rejection = 1.0
	environment.ssr_enabled = true
	environment.ssr_max_steps = 56
	environment.ssr_fade_in = 0.15
	environment.ssr_fade_out = 3.0
	environment.ssr_depth_tolerance = 0.3
	environment.sdfgi_enabled = false
	environment.volumetric_fog_enabled = false
	environment.glow_enabled = true
	# Gate 8: keep the restrained Gate 7 glow budget (intensity 0.18, bloom 0.006,
	# HDR threshold 1.35) — it is already the low value this pass wants, so the
	# white facade light-boxes are handled at the emissive-material source instead
	# (materials.gd) rather than by darkening the whole frame.
	environment.glow_intensity = 0.18
	environment.glow_strength = 1.0
	environment.glow_bloom = 0.006
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.glow_hdr_threshold = 1.35
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = Color(0.26, 0.22, 0.18)
	environment.fog_light_energy = 0.22
	environment.fog_density = 0.0007
	environment.fog_aerial_perspective = 0.14
	environment.fog_sky_affect = 0.06
	environment.fog_sun_scatter = 0.16
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 0.95
	world_environment.environment = environment
	RenderingServer.set_default_clear_color(ENVIRONMENT_BACKGROUND)


func _configure_venue_context(venue_root: Node3D) -> void:
	if venue_root == null:
		return
	if venue_root.has_method("get_spawn_transform"):
		var spawn: Transform3D = venue_root.get_spawn_transform()
		player.set_spawn(spawn.origin, spawn.basis.get_euler().y)
	if venue_root.has_method("get_safe_bounds"):
		var bounds: Rect2 = venue_root.get_safe_bounds()
		if bounds.size.x > 0.0 and bounds.size.y > 0.0:
			player.set_safe_bounds(bounds)
	if venue_root.has_method("get_exit_gate"):
		player.set_exit_gate(venue_root.get_exit_gate())
	elif bundle_loader != null and not bundle_loader.venue.is_empty():
		# 老灰盒场馆（museum_builder）没有 get_exit_gate：从 bundle 的 venue
		# 数据（房间字段已对齐当前 res://venues 规格）回落解析门厅正门。
		player.set_exit_gate(_exit_gate_from_venue_data(bundle_loader.venue))
	_venue_profile = venue_root.get_environment_profile() if venue_root.has_method("get_environment_profile") else {}
	_apply_venue_environment(_venue_profile)
	if hud != null and venue_root.has_method("get_venue_name"):
		hud.set_venue_identity(
			String(venue_root.get_venue_name()),
			String(venue_root.get_venue_name_en()) if venue_root.has_method("get_venue_name_en") else "",
			String(venue_root.venue.get("description", "")) if venue_root.get("venue") is Dictionary else ""
		)


func _exit_gate_from_venue_data(venue_data: Dictionary) -> Dictionary:
	## 从 venue 数据解析"出馆门线"（门厅正门 entry）：老灰盒场馆的兜底路径。
	## 返回 {origin: Vector3, outward: Vector3}，解析失败返回空。
	for room in venue_data.get("rooms", []):
		if not room is Dictionary or String(room.get("role", "")) != "foyer":
			continue
		var entry: Dictionary = room.get("entry", {})
		if entry.is_empty():
			continue
		var point_raw: Variant = entry.get("point", [])
		var inward_raw: Variant = entry.get("inward", [])
		if not point_raw is Array or point_raw.size() < 3 or not inward_raw is Array or inward_raw.size() < 2:
			continue
		var origin := Vector3(float(point_raw[0]), float(point_raw[1]), float(point_raw[2]))
		var inward := Vector3.ZERO
		if inward_raw.size() >= 3:
			inward = Vector3(float(inward_raw[0]), float(inward_raw[1]), float(inward_raw[2]))
		else:
			inward = Vector3(float(inward_raw[0]), 0.0, float(inward_raw[1]))
		inward.y = 0.0
		if inward.length_squared() < 0.0001:
			continue
		return {"origin": origin, "outward": -inward.normalized()}
	return {}


func _apply_venue_environment(profile: Dictionary) -> void:
	var environment := world_environment.environment
	if environment == null:
		return
	_venue_ambient_base = float(profile.get("ambient", AMBIENT_BASE_ENERGY))
	_base_hdri_path = String(profile.get("hdri", HDRI_PATH))
	var hdri := _load_hdri_texture(_base_hdri_path)
	var sky_shader_path := String(profile.get("sky_shader", ""))
	if not sky_shader_path.is_empty() and ResourceLoader.exists(sky_shader_path):
		var shader := load(sky_shader_path) as Shader
		if shader != null:
			var sky_material := ShaderMaterial.new()
			sky_material.shader = shader
			sky_material.set_shader_parameter("zenith_color", _color(profile.get("sky_zenith", [0.006, 0.012, 0.040])))
			sky_material.set_shader_parameter("horizon_color", _color(profile.get("sky_horizon", [0.018, 0.030, 0.075])))
			sky_material.set_shader_parameter("nebula_color", _color(profile.get("nebula_color", [0.025, 0.055, 0.12])))
			sky_material.set_shader_parameter("star_density", float(profile.get("star_density", 0.9965)))
			sky_material.set_shader_parameter("star_brightness", float(profile.get("star_brightness", 1.55)))
			sky_material.set_shader_parameter("nebula_strength", float(profile.get("nebula_strength", 0.34)))
			environment.sky.sky_material = sky_material
			environment.background_mode = Environment.BG_SKY
			environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			environment.ambient_light_sky_contribution = 0.0
			hdri = null
	if hdri != null:
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = hdri
		panorama.energy_multiplier = float(profile.get("sky_energy", 0.9))
		environment.sky.sky_material = panorama
		environment.background_mode = Environment.BG_SKY
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		environment.ambient_light_sky_contribution = 1.0
	environment.background_energy_multiplier = float(profile.get("background", 0.62))
	environment.ambient_light_color = _color(profile.get("ambient_color", [1.0, 1.0, 1.0]))
	environment.tonemap_exposure = float(profile.get("exposure", 0.99))
	# Optional venue-level calibration. Only profiles that explicitly opt in with
	# "apply_grade": true use these keys; the other venues keep the shared Gate 3
	# defaults even if their historical snapshots carry unused grade_* values.
	if bool(profile.get("apply_grade", false)):
		environment.adjustment_brightness = float(profile.get("grade_brightness", environment.adjustment_brightness))
		environment.adjustment_contrast = float(profile.get("grade_contrast", environment.adjustment_contrast))
		environment.adjustment_saturation = float(profile.get("grade_saturation", environment.adjustment_saturation))
		if profile.has("fog_density"):
			environment.fog_density = float(profile["fog_density"])
	var sun_rotation: Array = profile.get("sun_rotation", [-20.0, 32.0])
	if sun_rotation.size() >= 2:
		sun.rotation_degrees = Vector3(float(sun_rotation[0]), float(sun_rotation[1]), float(profile.get("sun_roll", 0.0)))
	sun.light_color = _color(profile.get("sun_color", [1.0, 0.82, 0.64]))
	sun.light_energy = float(profile.get("sun_energy", 1.45))
	if profile.has("fog_color"):
		environment.fog_light_color = _color(profile["fog_color"])
	if profile.has("fog_light"):
		environment.fog_light_energy = float(profile["fog_light"])


func _color(raw: Variant) -> Color:
	if raw is Array and (raw as Array).size() >= 3:
		return Color(float(raw[0]), float(raw[1]), float(raw[2]))
	return Color.WHITE


func _load_hdri_texture(path: String = "") -> Texture2D:
	var resolved := path if not path.is_empty() else _base_hdri_path
	if ResourceLoader.exists(resolved):
		return load(resolved) as Texture2D
	return null


func _setup_sun() -> void:
	# Late low sun through the south glazing and courtyard. The HDRI supplies
	# the sky/ambient; this directional light supplies readable shadows and
	# warm light pools on the stone.
	sun.rotation_degrees = Vector3(-20.0, 32.0, 0.0)
	sun.light_color = Color(1.0, 0.82, 0.64)
	sun.light_energy = 1.45
	sun.light_angular_distance = 0.42
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	bounce_fill.rotation_degrees = Vector3(-18.0, -142.0, 0.0)
	bounce_fill.light_color = Color(0.48, 0.60, 0.80)
	bounce_fill.light_energy = 0.30
	bounce_fill.shadow_enabled = false


func _setup_lens() -> void:
	## Subtle photographic lens pass: vignette, fine grain and a trace of edge
	## dispersion on top of the 3D frame, below the HUD layers. This is a
	## post-process, not a substitute for lighting or material work.
	if "--no-lens" in OS.get_cmdline_user_args():
		print("[Gate7] lens=disabled")
		return
	if not ResourceLoader.exists(LENS_SHADER_PATH):
		print("[Gate7] lens=missing shader")
		return
	var shader := load(LENS_SHADER_PATH) as Shader
	if shader == null:
		print("[Gate7] lens=load failed")
		return
	var layer := CanvasLayer.new()
	layer.name = "LensLayer"
	layer.layer = 0
	add_child(layer)
	var rect := ColorRect.new()
	rect.name = "Lens"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_material = ShaderMaterial.new()
	_lens_material.shader = shader
	# Gate 8: the lens pass owns its own look, so pin the values here instead of
	# inheriting the shader defaults. Vignette 0.32 -> 0.25 (-22%) removes the
	# heavy dark frame on the Chinese venue; grain and edge dispersion are kept
	# exactly as Gate 7 to keep the dithering and the photographic read.
	_lens_material.set_shader_parameter("vignette_strength", 0.10)
	_lens_material.set_shader_parameter("vignette_softness", 0.55)
	_lens_material.set_shader_parameter("grain_strength", 0.006)
	_lens_material.set_shader_parameter("chromatic_aberration", 0.0006)
	rect.material = _lens_material
	layer.add_child(rect)
	print("[Gate7] lens=enabled")
