extends Control
class_name MuseumExhibitPanel
## CanvasLayer exhibit label. Replicates the old web label page media behaviour
## (image / 3D switch, multi-image browsing, orbit-style model viewing) while
## keeping the two public text fields of the Godot contract: 概览 and 介绍.
##
## Media rules:
##   * images are the default view whenever the exhibit has a readable image,
##     because the in-world pedestal already shows the 3D model itself;
##   * the 3D tab only appears when the bundle actually ships a readable GLB;
##   * the model preview is static (no auto-rotation) and can be orbit-dragged
##     360° with the mouse, zoomed with the wheel and reset with 复位;
##   * a failed GLB falls back to the image view (never a blank media slot);
##   * media source badges (用户上传 / 联网配图 · 非实物 / AI 生成 / AI 3D 推断)
##     stay visible, matching the web label page and the project's marking rules.

signal closed
signal narrator_requested

const Assets = preload("res://scripts/exhibit_assets.gd")
const Orientation = preload("res://scripts/model_orientation.gd")
const RemoteBundle = preload("res://scripts/remote_bundle.gd")
const DRAG_RADIANS_PER_PIXEL := 0.01
const PITCH_LIMIT := 0.9
const ZOOM_MIN := 0.6
const ZOOM_MAX := 1.5


class LoadingSpinner extends Control:
	## 圆形旋转加载圈：按钮旁显示，透明底，只画一段圆弧并持续旋转。
	var _angle := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(16, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _process(delta: float) -> void:
		if not visible:
			return
		_angle = fmod(_angle + delta * 5.6, TAU)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 1.8
		draw_arc(center, radius, _angle, _angle + PI * 1.45, 20, Color(0.96, 0.80, 0.48, 1.0), 2.2, true)

@onready var _dim: ColorRect = $Dim
@onready var _center: CenterContainer = $Center
@onready var _card: PanelContainer = %Card
@onready var _narrator_button: Button = %NarratorButton
@onready var _media_panel: PanelContainer = %MediaPanel
@onready var _title_label: Label = %Title
@onready var _category_label: Label = %Category
@onready var _meta_label: Label = %Meta
@onready var _overview_label: Label = %OverviewBody
@onready var _introduction_label: Label = %IntroductionBody
@onready var _close_button: Button = %CloseButton
@onready var _image_preview: TextureRect = %ImagePreview
@onready var _model_preview: SubViewportContainer = %ModelPreview
@onready var _media_placeholder: CenterContainer = %MediaPlaceholder
@onready var _media_badge: Label = %MediaBadge
@onready var _media_badge2: Label = %MediaBadge2
@onready var _media_caption: Label = %MediaCaption
@onready var _subviewport: SubViewport = %ModelViewport
@onready var _model_pivot: Node3D = %ModelPivot
@onready var _camera: Camera3D = %Camera3D
@onready var _drag_catcher: Control = %DragCatcher
@onready var _prev_button: Button = %PrevButton
@onready var _next_button: Button = %NextButton
@onready var _thumb_strip: HBoxContainer = %ThumbStrip
@onready var _image_counter: Label = %ImageCounter
@onready var _image_tab: Button = %ImageTab
@onready var _model_tab: Button = %ModelTab
@onready var _reset_button: Button = %ResetButton

var _exhibit: Dictionary = {}
var _bundle_dir := ""
var _current_id := ""
var _media_kind := ""
var _media_load_error := ""
var _model_load_error := ""
var _image_paths: Array[String] = []
var _image_meta: Array[Dictionary] = []
var _image_textures: Dictionary = {}
var _image_index := 0
var _model_path := ""
var _model_asset_id := ""
var _model_meta: Dictionary = {}
var _model_ready := false
## Web：模型字节按需重取的进行标记（展签「3D」页第一次打开时）。
var _model_fetching := false
## 异步加载 3D 预览：按钮显示“正在加载中…”+旋转圈，避免点击后主线程卡住。
var _model_loading := false
var _model_load_token := 0
var _model_spinner: Control = null
var _model_adjust: Node3D = null
var _model_orientation_deg := 0.0
var _model_yaw := 0.0
var _model_pitch := 0.0
var _model_zoom := 1.0
var _dragging := false
var _preview_stage_built := false
var _camera_base := Vector3(0.0, 0.82, 3.7)
var _index := 0
var _total := 0
var _tab_idle_style: StyleBoxFlat = null
var _tab_hover_style: StyleBoxFlat = null
var _tab_active_style: StyleBoxFlat = null
var _tab_active_hover_style: StyleBoxFlat = null


func _ready() -> void:
	visible = false
	_close_button.pressed.connect(close_panel)
	_narrator_button.pressed.connect(func() -> void: narrator_requested.emit())
	_prev_button.pressed.connect(_step_image.bind(-1))
	_next_button.pressed.connect(_step_image.bind(1))
	_image_tab.pressed.connect(_on_image_tab_pressed)
	_model_tab.pressed.connect(_on_model_tab_pressed)
	_model_spinner = LoadingSpinner.new()
	_model_spinner.visible = false
	var footer_row: HBoxContainer = _model_tab.get_parent()
	footer_row.add_child(_model_spinner)
	footer_row.move_child(_model_spinner, _model_tab.get_index())
	_reset_button.pressed.connect(reset_model_view)
	_drag_catcher.gui_input.connect(_on_drag_input)
	_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera_base = _camera.position
	_image_preview.hide()
	_model_preview.hide()
	_media_placeholder.hide()
	_media_badge.hide()
	_media_badge2.hide()
	_prev_button.hide()
	_next_button.hide()
	_thumb_strip.hide()
	_image_counter.hide()
	_reset_button.hide()
	_build_preview_stage()
	get_viewport().size_changed.connect(_fit_card)
	_fit_card()


func _fit_card() -> void:
	## Keep the panel fully visible at 1280×720 as well as 1920×1080.
	var viewport_size := get_viewport_rect().size
	var card_size := Vector2(
		minf(1380.0, viewport_size.x - 80.0),
		minf(780.0, viewport_size.y - 60.0)
	)
	card_size.x = maxf(card_size.x, 900.0)
	card_size.y = maxf(card_size.y, 560.0)
	_card.custom_minimum_size = card_size
	_media_panel.custom_minimum_size = Vector2(minf(720.0, card_size.x * 0.56), 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _media_kind != "image" or _image_paths.size() <= 1:
		return
	if event.is_action_pressed("ui_left"):
		_step_image(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_step_image(1)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Public contract used by Main, the HUD and the export verifier.
# ---------------------------------------------------------------------------


func open_exhibit(exhibit: Dictionary, bundle_dir: String, index: int, total: int) -> void:
	_exhibit = exhibit
	_bundle_dir = bundle_dir
	_current_id = String(exhibit.get("id", ""))
	_index = index
	_total = total
	_clear_media()
	_title_label.text = String(exhibit.get("title", "未命名展品"))
	_category_label.text = String(exhibit.get("category", "其他"))
	var meta := "第 %d / %d 件" % [index + 1, total]
	var chapter: Dictionary = exhibit.get("_chapter", {})
	var chapter_index := int(chapter.get("index", 0))
	var chapter_order := int(chapter.get("order", 0))
	if chapter_index > 0 and chapter_order > 0:
		meta += "   ·   第 %d 厅 · %02d" % [chapter_index, chapter_order]
	_meta_label.text = meta
	_overview_label.text = _text_or_default(String(exhibit.get("label", {}).get("overview", "")), "暂无概览")
	_introduction_label.text = _text_or_default(String(exhibit.get("label", {}).get("introduction", "")), "暂无介绍")
	_dim.color.a = 0.74
	_collect_media()
	_apply_initial_mode()
	visible = true
	_close_button.grab_focus()
	# Force a layout pass before the media viewport is shown.
	await get_tree().process_frame


func close_panel() -> void:
	if not visible:
		return
	visible = false
	_clear_media()
	closed.emit()


func set_side_inset(inset: float) -> void:
	## 讲解员侧栏打开时，把展签整体让到左侧可用区域，两者同时可读。
	## 1600×900 下卡片会从 1380 收到约 1124，图片栏同步收窄；1920 下不触发收窄。
	var width := size.x
	if width <= 1.0:
		width = 1600.0
	var safe_inset := clampf(inset, 0.0, maxf(width - 980.0, 0.0))
	if safe_inset <= 0.0:
		_center.offset_right = 0.0
		_card.custom_minimum_size.x = 1380.0
		_media_panel.custom_minimum_size.x = 720.0
		return
	var available := maxf(width - safe_inset, 960.0)
	_center.offset_right = -safe_inset
	var card_width := clampf(available - 48.0, 960.0, 1380.0)
	_card.custom_minimum_size.x = card_width
	_media_panel.custom_minimum_size.x = clampf(card_width * 0.52, 520.0, 720.0)


func get_media_kind() -> String:
	return _media_kind


func get_media_modes() -> Array[String]:
	## Every media view this exhibit can show, in tab order.
	var modes: Array[String] = []
	if not _image_paths.is_empty():
		modes.append("image")
	if _can_show_model():
		modes.append("model")
	return modes


func get_media_load_error() -> String:
	return _media_load_error


func get_media_caption() -> String:
	return _media_caption.text


func get_media_badges() -> Array[String]:
	var badges: Array[String] = []
	if not _media_badge.text.strip_edges().is_empty():
		badges.append(_media_badge.text)
	if not _media_badge2.text.strip_edges().is_empty():
		badges.append(_media_badge2.text)
	return badges


func get_image_count() -> int:
	return _image_paths.size()


func get_image_index() -> int:
	return _image_index


func get_model_rotation() -> Vector2:
	return Vector2(_model_yaw, _model_pitch)


func get_model_zoom() -> float:
	return _model_zoom


func get_model_orientation_deg() -> float:
	return _model_orientation_deg


func is_model_ready() -> bool:
	return _model_ready


func get_current_exhibit_id() -> String:
	return _current_id


func get_title_text() -> String:
	return _title_label.text


func get_category_text() -> String:
	return _category_label.text


func get_overview_text() -> String:
	return _overview_label.text


func get_introduction_text() -> String:
	return _introduction_label.text


func set_media_mode(mode: String) -> bool:
	## Switch to "image" or "model"; returns false when that view is unavailable.
	if mode == "image":
		return _show_image_mode()
	if mode == "model":
		return _show_model_mode()
	return false


func set_image_index(index: int) -> bool:
	if _image_paths.is_empty():
		return false
	var next := wrapi(index, 0, _image_paths.size())
	if not _show_image(next):
		return false
	return _media_kind == "image"


func rotate_model(delta_yaw: float, delta_pitch: float) -> void:
	## Manual orbit input; also used by the automated export verifier.
	if not _model_ready:
		return
	_model_yaw = wrapf(_model_yaw + delta_yaw, -PI, PI)
	_model_pitch = clampf(_model_pitch + delta_pitch, -PITCH_LIMIT, PITCH_LIMIT)
	_apply_model_transform()


func reset_model_view() -> void:
	if not _model_ready:
		return
	_model_yaw = 0.0
	_model_pitch = 0.0
	_model_zoom = 1.0
	_apply_model_transform()


# ---------------------------------------------------------------------------
# Media collection / mode switching.
# ---------------------------------------------------------------------------


func _collect_media() -> void:
	var media: Dictionary = _exhibit.get("media", {})
	for entry in media.get("images", []):
		if not entry is Dictionary:
			continue
		var relative := String((entry as Dictionary).get("file", ""))
		var path := Assets.safe_join(_bundle_dir, relative)
		if path.is_empty() or not Assets.exists(path):
			continue
		_image_paths.append(path)
		_image_meta.append(entry as Dictionary)
	for entry in media.get("models", []):
		if not entry is Dictionary:
			continue
		var relative := String((entry as Dictionary).get("file", ""))
		if not relative.to_lower().ends_with(".glb"):
			continue
		var path := Assets.safe_join(_bundle_dir, relative)
		if path.is_empty():
			continue
		# Web：模型字节可能是按需的（进馆后已释放），以清单为准，不按缓存判存在。
		if not Assets.exists(path) and not RemoteBundle.is_remote(path):
			continue
		_model_path = path
		_model_meta = entry as Dictionary
		_model_asset_id = String(_model_meta.get("asset_id", ""))
		if _model_asset_id.is_empty():
			_model_asset_id = String(_exhibit.get("model_asset_id", ""))
		break


func _apply_initial_mode() -> void:
	# Image first: the pedestal in the venue already shows the model, so the
	# label page opens on the source photo, exactly like the retired web label.
	if not _image_paths.is_empty():
		if _show_image_mode():
			return
	if _can_show_model():
		if _show_model_mode():
			return
	_show_placeholder("该展品没有可读取的图片或模型。\n展签文字仍然可用。")


func _show_image_mode() -> bool:
	if _image_paths.is_empty():
		return false
	if not _show_image(_image_index):
		_media_load_error = "图片无法读取"
		if _can_show_model() and _show_model_mode():
			return true
		_show_placeholder("图片文件存在但无法读取。\n请重新导出展览包。")
		return false
	return true


func _show_model_mode() -> bool:
	if not _can_show_model():
		return false
	if not _ensure_model_loaded():
		if not _image_paths.is_empty() and _show_image(_image_index):
			return true
		_show_placeholder("3D 模型无法读取。\n展签文字仍然可用。")
		return false
	_media_kind = "model"
	_image_preview.hide()
	_model_preview.show()
	_media_placeholder.hide()
	_update_media_state()
	return true


func _show_image(index: int) -> bool:
	if index < 0 or index >= _image_paths.size():
		return false
	var texture := _load_image_texture(_image_paths[index])
	if texture == null:
		return false
	_image_index = index
	_image_preview.texture = texture
	_media_kind = "image"
	_image_preview.show()
	_model_preview.hide()
	_media_placeholder.hide()
	_update_media_state()
	return true


func _show_placeholder(text: String) -> void:
	_media_kind = "placeholder"
	_image_preview.hide()
	_model_preview.hide()
	_media_placeholder.show()
	var label := _media_placeholder.get_node_or_null("Box/Message") as Label
	if label != null:
		label.text = text
	_update_media_state()
	_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _update_media_state() -> void:
	var image_mode := _media_kind == "image"
	var model_mode := _media_kind == "model" and _model_ready
	var multi_image := image_mode and _image_paths.size() > 1
	_prev_button.visible = multi_image
	_next_button.visible = multi_image
	_image_counter.visible = multi_image
	_thumb_strip.visible = multi_image
	_reset_button.visible = model_mode
	_drag_catcher.mouse_filter = Control.MOUSE_FILTER_STOP if model_mode else Control.MOUSE_FILTER_IGNORE
	_drag_catcher.mouse_default_cursor_shape = Control.CURSOR_DRAG if model_mode else Control.CURSOR_ARROW
	_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if model_mode else SubViewport.UPDATE_DISABLED
	if image_mode:
		_image_counter.text = "%d / %d" % [_image_index + 1, _image_paths.size()]
		_media_caption.text = "图片预览"
		if multi_image:
			_media_caption.text = "图片预览 · 第 %d / %d 张 · ← → 翻页" % [_image_index + 1, _image_paths.size()]
	elif model_mode:
		_media_caption.text = "静止展示 · 按住左键拖动旋转 · 滚轮缩放"
	elif _model_loading:
		_media_caption.text = "正在加载 3D 模型…"
	elif _media_kind == "placeholder":
		_media_caption.text = "素材缺失"
	else:
		_media_caption.text = "素材预览"
	_rebuild_thumbs()
	_update_mode_buttons()
	_update_badges()
	if _media_kind == "model":
		_apply_model_transform()


func _update_mode_buttons() -> void:
	var has_image := not _image_paths.is_empty()
	var has_model := _can_show_model()
	var both := has_image and has_model
	_image_tab.visible = both
	_model_tab.visible = both
	_style_mode_tab(_image_tab, _media_kind == "image")
	_style_mode_tab(_model_tab, _media_kind == "model" or _model_loading)
	if _model_spinner != null:
		_model_spinner.visible = _model_loading
		_model_spinner.queue_redraw()
	_model_tab.text = "正在加载中…" if _model_loading else "3D 模型"
	_model_tab.custom_minimum_size.x = 128.0 if _model_loading else 96.0


func _style_mode_tab(button: Button, active: bool) -> void:
	## 选中页签 = 金色实底，未选中页签 = 金边空心。两者都一眼可点；
	## 旧做法（整体压暗 modulate）会被用户误当成不可用的灰色按钮。
	button.modulate = Color(1, 1, 1, 1)
	# 实心明亮按钮：选中=亮金实底，未选中=明亮米金实底深色字。
	# 旧的深色半透明页签被用户当成不可点/禁用，两个页签都必须一眼可点。
	if _tab_idle_style == null:
		_tab_idle_style = _make_tab_style(Color(0.86, 0.78, 0.64, 1.0), Color(1.0, 0.93, 0.80, 0.9))
		_tab_hover_style = _make_tab_style(Color(0.96, 0.89, 0.75, 1.0), Color(1.0, 0.97, 0.88, 1.0))
		_tab_active_style = _make_tab_style(Color(0.96, 0.76, 0.38, 1.0), Color(1.0, 0.94, 0.78, 0.95))
		_tab_active_hover_style = _make_tab_style(Color(1.0, 0.83, 0.46, 1.0), Color(1.0, 0.97, 0.86, 1.0))
	if active:
		button.add_theme_stylebox_override("normal", _tab_active_style)
		button.add_theme_stylebox_override("hover", _tab_active_hover_style)
		button.add_theme_stylebox_override("pressed", _tab_active_hover_style)
		button.add_theme_stylebox_override("focus", _tab_active_style)
		button.add_theme_color_override("font_color", Color(0.11, 0.075, 0.035, 1))
		button.add_theme_color_override("font_hover_color", Color(0.055, 0.04, 0.02, 1))
		button.add_theme_color_override("font_pressed_color", Color(0.055, 0.04, 0.02, 1))
	else:
		button.add_theme_stylebox_override("normal", _tab_idle_style)
		button.add_theme_stylebox_override("hover", _tab_hover_style)
		button.add_theme_stylebox_override("pressed", _tab_hover_style)
		button.add_theme_stylebox_override("focus", _tab_idle_style)
		button.add_theme_color_override("font_color", Color(0.16, 0.11, 0.06, 1))
		button.add_theme_color_override("font_hover_color", Color(0.08, 0.05, 0.03, 1))
		button.add_theme_color_override("font_pressed_color", Color(0.08, 0.05, 0.03, 1))


func _make_tab_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(1)
	style.border_color = border
	style.set_corner_radius_all(3)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _update_badges() -> void:
	var first := ""
	var second := ""
	if _media_kind == "image":
		first = "图片素材"
		var meta: Dictionary = {}
		if _image_index >= 0 and _image_index < _image_meta.size():
			meta = _image_meta[_image_index]
		var source := String(meta.get("source_type", ""))
		if source == "web_image_search":
			second = "联网配图 · 非实物"
		elif source == "concept_placeholder":
			second = "概念占位图"
		elif bool(meta.get("is_ai_generated", false)):
			second = "AI 生成"
		elif source == "user_upload":
			second = "用户上传"
		elif not source.is_empty():
			second = source
	elif _media_kind == "model" or _model_loading:
		first = "3D 模型 · GLB"
		if bool(_model_meta.get("is_ai_reconstruction", false)):
			second = "AI 3D 推断"
	_media_badge.text = first
	_media_badge2.text = second
	_media_badge.visible = not first.is_empty()
	_media_badge2.visible = not second.is_empty()


func _on_image_tab_pressed() -> void:
	_cancel_model_loading()
	set_media_mode("image")


func _on_model_tab_pressed() -> void:
	_start_model_mode_async()


func _cancel_model_loading() -> void:
	if not _model_loading and not _model_fetching:
		return
	_model_load_token += 1
	_model_loading = false
	_model_fetching = false


func _show_model_loading_view() -> void:
	_media_kind = "loading"
	_image_preview.hide()
	_model_preview.hide()
	_media_placeholder.show()
	var message := _media_placeholder.get_node_or_null("Box/Message") as Label
	if message != null:
		message.text = "正在加载 3D 模型…"
	_update_media_state()


func _start_model_mode_async() -> void:
	if _model_loading:
		return
	if not _can_show_model():
		return
	if _model_ready or _media_kind == "model":
		_show_model_mode()
		return
	_model_loading = true
	_model_load_token += 1
	var token := _model_load_token
	_show_model_loading_view()
	_update_mode_buttons()
	var ok := await _load_model_preview_async(token)
	if not is_inside_tree() or token != _model_load_token:
		return
	_model_loading = false
	if ok:
		_show_model_mode()
		return
	_update_mode_buttons()
	if not _image_paths.is_empty() and _show_image(_image_index):
		return
	_show_placeholder("3D 模型无法读取。\n展签文字仍然可用。")


func _load_model_preview_async(token: int) -> bool:
	if _model_path.is_empty():
		return false
	if RemoteBundle.is_remote(_model_path) and not RemoteBundle.has_bytes(_model_path):
		var fetched := await RemoteBundle.ensure_bytes(_model_path)
		if not is_inside_tree() or token != _model_load_token:
			return false
		if not fetched:
			_model_load_error_cleanup("模型下载失败")
			return false
	# Parse the GLB on the worker pool, then generate the scene on the main
	# thread after yielding one frame so the spinner is already on screen.
	Assets.request_glb(_model_path)
	await Assets.await_glb_ready(_model_path)
	if not is_inside_tree() or token != _model_load_token:
		return false
	await get_tree().process_frame
	if not is_inside_tree() or token != _model_load_token:
		return false
	var loaded: Dictionary = Assets.load_glb(_model_path)
	var scene: Node3D = loaded.get("scene", null)
	var error := String(loaded.get("error", ""))
	if scene == null:
		_model_load_error_cleanup(error if not error.is_empty() else "GLB 加载失败")
		return false
	return _build_model_preview(scene)


func _step_image(delta: int) -> void:
	if _media_kind != "image" or _image_paths.size() <= 1:
		return
	var next := wrapi(_image_index + delta, 0, _image_paths.size())
	_show_image(next)


func _rebuild_thumbs() -> void:
	for child in _thumb_strip.get_children():
		child.free()
	if _media_kind != "image" or _image_paths.size() <= 1:
		return
	var limit := mini(_image_paths.size(), 8)
	for index in range(limit):
		var texture := _load_image_texture(_image_paths[index])
		if texture == null:
			continue
		var button := Button.new()
		button.custom_minimum_size = Vector2(44, 44)
		button.icon = texture
		button.expand_icon = true
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = "第 %d 张" % (index + 1)
		button.modulate = Color(1, 1, 1, 1) if index == _image_index else Color(1, 1, 1, 0.55)
		button.pressed.connect(_set_image_index_from_thumb.bind(index))
		_thumb_strip.add_child(button)


func _set_image_index_from_thumb(index: int) -> void:
	set_image_index(index)


# ---------------------------------------------------------------------------
# 3D preview: static model, manual orbit, wheel zoom, reset.
# ---------------------------------------------------------------------------


func _can_show_model() -> bool:
	return not _model_path.is_empty() and _model_load_error.is_empty()


func _ensure_model_loaded() -> bool:
	if _model_ready:
		return true
	if _model_path.is_empty():
		return false
	if RemoteBundle.is_remote(_model_path) and not RemoteBundle.has_bytes(_model_path):
		# Web：进馆时模型字节解析完就释放了，展签里再要模型得先异步重取；
		# 按钮点击走 _start_model_mode_async()，这里只报告“尚未就绪”。
		return false
	var loaded: Dictionary = Assets.load_glb(_model_path)
	var scene: Node3D = loaded.get("scene", null)
	var error := String(loaded.get("error", ""))
	if scene == null:
		_model_load_error_cleanup(error if not error.is_empty() else "GLB 加载失败")
		return false
	return _build_model_preview(scene)


func _build_model_preview(scene: Node3D) -> bool:
	_model_adjust = Node3D.new()
	_model_adjust.name = "ModelAdjust"
	_model_pivot.add_child(_model_adjust)
	_model_orientation_deg = Orientation.yaw_deg(_model_asset_id)
	_model_adjust.rotation.y = deg_to_rad(_model_orientation_deg)
	var normaliser := Assets.attach_model(_model_adjust, scene, 0.0, 1.35, 1.28, _model_asset_id)
	if normaliser == null:
		_model_load_error_cleanup("GLB 没有可显示网格")
		return false
	_model_ready = true
	_model_yaw = 0.0
	_model_pitch = 0.0
	_model_zoom = 1.0
	_apply_model_transform()
	return true


func _model_load_error_cleanup(reason: String) -> void:
	_model_load_error = reason if not reason.is_empty() else "GLB 加载失败"
	_media_load_error = _model_load_error
	for child in _model_pivot.get_children():
		child.free()
	_model_adjust = null


func _apply_model_transform() -> void:
	_model_pivot.rotation = Vector3(_model_pitch, _model_yaw, 0.0)
	_camera.position = Vector3(0.0, _camera_base.y, _camera_base.z * _model_zoom)


func _on_drag_input(event: InputEvent) -> void:
	if _media_kind != "model" or not _model_ready:
		return
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mouse_button.pressed
			accept_event()
		elif mouse_button.pressed and mouse_button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := -0.08 if mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08
			_model_zoom = clampf(_model_zoom + step, ZOOM_MIN, ZOOM_MAX)
			_apply_model_transform()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		# 抓取式手感：按住模型的部位往哪拖，模型就往哪转。
		# 往下拖 = 顶部朝观众倒过来（往前），往右拖 = 正面转向右侧。
		rotate_model(motion.relative.x * DRAG_RADIANS_PER_PIXEL, motion.relative.y * DRAG_RADIANS_PER_PIXEL)
		accept_event()


# ---------------------------------------------------------------------------
# Helpers.
# ---------------------------------------------------------------------------


func _load_image_texture(path: String) -> Texture2D:
	if _image_textures.has(path):
		return _image_textures[path] as Texture2D
	# 共享纹理缓存：与台面画布 / 清单封面同一份 GPU 纹理，重复打开
	# 同一件展品的展签不再重复解码。
	var texture := Assets.load_shared_texture(path)
	_image_textures[path] = texture
	return texture


func _clear_media() -> void:
	_image_paths.clear()
	_image_meta.clear()
	_image_textures.clear()
	_image_index = 0
	_model_path = ""
	_model_asset_id = ""
	_model_meta = {}
	_model_ready = false
	_model_loading = false
	_model_fetching = false
	_model_load_token += 1
	if _model_spinner != null:
		_model_spinner.visible = false
	_model_tab.text = "3D 模型"
	_model_tab.custom_minimum_size.x = 96.0
	_model_load_error = ""
	_media_load_error = ""
	_model_orientation_deg = 0.0
	_model_yaw = 0.0
	_model_pitch = 0.0
	_model_zoom = 1.0
	_dragging = false
	_media_kind = ""
	_image_preview.texture = null
	_image_preview.hide()
	_model_preview.hide()
	_media_placeholder.hide()
	_media_badge.hide()
	_media_badge2.hide()
	_prev_button.hide()
	_next_button.hide()
	_thumb_strip.hide()
	_image_counter.hide()
	_reset_button.hide()
	_drag_catcher.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in _thumb_strip.get_children():
		child.free()
	for child in _model_pivot.get_children():
		child.free()
	_model_adjust = null
	_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _text_or_default(value: String, fallback: String) -> String:
	var clean := value.strip_edges()
	if clean.is_empty():
		return fallback
	return clean


func _build_preview_stage() -> void:
	if _preview_stage_built:
		return
	_preview_stage_built = true
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.022, 0.02, 0.017)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.68, 0.62)
	environment.ambient_light_energy = 1.0
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.18
	environment.ssao_enabled = true
	environment.ssao_radius = 0.5
	environment.ssao_intensity = 0.6
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_subviewport.add_child(world_environment)
	# No preview stage: the model floats on the dark background by design,
	# matching the web model viewer (no pedestal disc under the exhibit).