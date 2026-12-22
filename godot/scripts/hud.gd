extends Control
class_name MuseumHUD
## Chinese visitor HUD for the Gate 3 museum visitor.
##
## The HUD owns presentation only. Player capture, room state and performance
## samples are pushed in by Main so that the UI stays testable without input.

const StoryOverlay = preload("res://scripts/story_overlay.gd")

signal start_requested
signal edit_requested
signal reset_layout_requested
signal story_exhibit_pick_toggled(exhibit_id: String, picked: bool)

@onready var start_overlay: ColorRect = %StartOverlay
@onready var enter_button: Button = %EnterButton
@onready var crosshair: Control = %Crosshair
@onready var release_hint: Control = %ReleaseHint
@onready var room_title: Label = %RoomTitle
@onready var room_english: Label = %RoomEnglish
@onready var anchor_meta: Label = %AnchorMeta
@onready var anchor_active: Label = %AnchorActive
@onready var perf_panel: PanelContainer = %PerfPanel
@onready var perf_data: Label = %PerfData
@onready var meta_line1: Label = %Line1
@onready var meta_line2: Label = %Line2
@onready var meta_line3: Label = %Line3
@onready var exhibition_info: Label = %ExhibitionInfo
@onready var gate_tag: Label = %GateTag
@onready var utility_hints: Label = %UtilityHints
@onready var interaction_hint: Label = %InteractionHint
@onready var interact_prompt: Control = %InteractPrompt
@onready var interact_text: Label = %InteractText
@onready var venue_title: Label = $TopBar/TopRow/Identity/Title
@onready var venue_sub: Label = $TopBar/TopRow/Identity/Sub
@onready var venue_kicker: Label = $TopBar/TopRow/Identity/Kicker
@onready var start_venue_title: Label = $StartOverlay/StartCenter/StartCard/Title
@onready var start_venue_english: Label = $StartOverlay/StartCenter/StartCard/English
@onready var start_description: Label = $StartOverlay/StartCenter/StartCard/Description
@onready var start_card: VBoxContainer = $StartOverlay/StartCenter/StartCard
@onready var start_kicker: Label = $StartOverlay/StartCenter/StartCard/Kicker

var started := false
var _edit_button: Button
var _edit_hint: Label
var _reset_button: Button
var _edit_mode := false
var _last_room_title := ""
var _last_room_english := ""
var _room_tween: Tween
var _overlay_tween: Tween
var _story: Control
var _story_thesis := ""
var _story_title := ""
var _thesis_layout_queued := false


func _ready() -> void:
	crosshair.visible = false
	release_hint.visible = false
	perf_panel.visible = false
	anchor_active.visible = false
	# 右上角的小字状态行（展品数/锚点数/画质/动画提示）不再展示，只留编辑按钮。
	for line in [meta_line1, meta_line2, meta_line3]:
		if line != null:
			line.visible = false
	enter_button.grab_focus()
	_build_edit_controls()
	_build_story_overlay()


func _edit_button_style(bg_alpha: float, border_alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.741, 0.561, 0.322, bg_alpha)
	style.border_color = Color(1.0, 0.925, 0.808, border_alpha)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


func _build_edit_controls() -> void:
	# Edit-mode controls are built in code so the .tscn stays untouched: a
	# "编辑展台" button in the top bar plus a bottom hint bar shown only
	# while editing is active.
	var top_row: HBoxContainer = $TopBar/TopRow
	var edit_button := Button.new()
	edit_button.name = "EditStandsButton"
	edit_button.text = "编辑展台"
	edit_button.tooltip_text = "进入展台编辑模式（F）"
	edit_button.focus_mode = Control.FOCUS_NONE
	edit_button.custom_minimum_size = Vector2(0.0, 28.0)
	edit_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	edit_button.add_theme_font_size_override("font_size", 12)
	edit_button.add_theme_stylebox_override("normal", _edit_button_style(0.46, 0.30))
	edit_button.add_theme_stylebox_override("hover", _edit_button_style(0.72, 0.65))
	edit_button.add_theme_stylebox_override("pressed", _edit_button_style(0.88, 0.80))
	edit_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	edit_button.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 0.86))
	edit_button.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.90, 0.96))
	edit_button.add_theme_color_override("font_pressed_color", Color(1.0, 0.97, 0.90, 0.96))
	edit_button.pressed.connect(func() -> void: edit_requested.emit())
	_edit_button = edit_button
	top_row.add_child(edit_button)
	top_row.move_child(edit_button, top_row.get_child_count() - 1)

	var hint := Label.new()
	hint.name = "EditHint"
	hint.text = ""
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.92, 0.87, 0.74))
	hint.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.03, 0.9))
	hint.add_theme_constant_override("outline_size", 6)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -92.0
	hint.offset_bottom = -58.0
	hint.visible = false
	add_child(hint)
	_edit_hint = hint

	var reset_button := Button.new()
	reset_button.name = "ResetLayoutButton"
	reset_button.text = "恢复默认布局"
	reset_button.tooltip_text = "撤销全部展台移动，恢复策展默认排布"
	reset_button.add_theme_font_size_override("font_size", 13)
	reset_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	reset_button.offset_top = -50.0
	reset_button.offset_bottom = -20.0
	reset_button.offset_left = -60.0
	reset_button.offset_right = 60.0
	reset_button.visible = false
	reset_button.pressed.connect(func() -> void: reset_layout_requested.emit())
	add_child(reset_button)
	_reset_button = reset_button


func _build_story_overlay() -> void:
	_story = StoryOverlay.new()
	_story.name = "StoryOverlay"
	add_child(_story)
	_story.exhibit_pick_toggled.connect(
		func(exhibit_id: String, picked: bool) -> void:
			story_exhibit_pick_toggled.emit(exhibit_id, picked)
	)
	# 叙事层要在开场遮罩之下：遮罩仍然盖住整屏。
	if start_overlay != null:
		move_child(_story, start_overlay.get_index())


func set_story(story: Dictionary, fallback_title: String = "") -> void:
	if _story == null:
		return
	_story_title = String(story.get("title", ""))
	_story_thesis = String(story.get("thesis", ""))
	_story.set_story(story, fallback_title)
	_apply_story_identity()
	# 有叙事层时房名并进章节卡，独立的顶部横幅撤掉，避免两块黑框叠在一起。
	if _story.has_story():
		$RoomBanner.visible = false


func _apply_story_identity() -> void:
	## 顶栏左上角原先是场馆名（博物馆纪实 / MUSEUM OF MEMORY），
	## 参观者读不到“这次展览讲什么”。有策展方案时整块换成展览主题与命题。
	if _story_title.strip_edges().is_empty():
		return
	_apply_start_theme(_story_title, _story_thesis)
	# 「本次展览 · 策展主题」小字整行去掉：标题本身就说明了这块是什么。
	# 直接把节点摘掉而不是 visible=false——隐藏首子节点后顶栏 VBox 的布局
	# 缓存不再刷新（Sub 出现过 0×0 矩形不渲染）。
	# 必须先 remove_child 再 queue_free：只 queue_free 会拖到帧末，VBox 这一帧
	# 仍按三行排，命题就按旧位置摆好了，之后再没人纠正（会偏低一行）。
	if is_instance_valid(venue_kicker) and (venue_kicker.visible or not venue_kicker.text.is_empty()):
		var kicker_parent := venue_kicker.get_parent() as Node
		if kicker_parent != null:
			kicker_parent.remove_child(venue_kicker)
		venue_kicker.queue_free()
	# 顶栏压在浅色墙面上：铜色小字不加描边几乎看不清，一并提亮。
	venue_title.add_theme_font_size_override("font_size", 28 if _story_title.length() <= 14 else 21)
	# 顶栏压在 3D 场景上：墙面一亮，浅色小字就糊了，给标题与命题补描边。
	venue_title.add_theme_color_override("font_outline_color", Color(0.05, 0.045, 0.035, 0.85))
	venue_title.add_theme_constant_override("outline_size", 7)
	venue_sub.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74, 1.0))
	venue_sub.add_theme_color_override("font_outline_color", Color(0.05, 0.045, 0.035, 0.9))
	# 11px 正文配 5px 描边会把笔画糊成一块，3px 在深色顶棚前已经够压边。
	venue_sub.add_theme_constant_override("outline_size", 3)
	venue_title.text = _story_title
	# 不要再设 custom_maximum_size = Vector2(680, 0)：Godot 4.7 里 -1 才表示
	# “不限制”，y=0 会被当成最大高度 0，Sub 的高度被钳成 0，整行小字不绘制。
	venue_sub.custom_maximum_size = Vector2(-1.0, -1.0)
	if _story_thesis.strip_edges().is_empty():
		venue_sub.autowrap_mode = TextServer.AUTOWRAP_OFF
		venue_sub.text = "主题与展线由 AI 策展规划生成"
	else:
		# 命题完整常显（提示词已约束 AI 不超过 60 字）；万一超长，
		# 限宽 680px 自动换行 + 100 字封顶加省略号，顶栏最多两行。
		venue_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		venue_sub.text = _shorten(_story_thesis, 100)
	_layout_thesis_label()
	# set_story 早于顶栏容器排序：此刻 Title 还是 0×0。顶栏每次重排（kicker
	# 摘除、字号变化、窗口变化）都把命题重新贴到标题下方。
	var top_bar := $TopBar as Container
	if top_bar != null and not top_bar.sort_children.is_connected(_layout_thesis_label):
		top_bar.sort_children.connect(_layout_thesis_label)
	if not venue_title.resized.is_connected(_layout_thesis_label):
		venue_title.resized.connect(_layout_thesis_label)
	_queue_thesis_layout()


## 开场遮罩只留本次展览主题与命题：去掉场馆名、英文馆名、建筑描述和
## “当前展览：”之类的说明文字。标题过长时自动降字号并折行。
func _apply_start_theme(title: String, thesis: String) -> void:
	var clean_title := title.strip_edges()
	if clean_title.is_empty():
		return
	var clean_thesis := thesis.strip_edges().replace("\n", " ")
	start_kicker.visible = false
	start_venue_english.visible = false
	exhibition_info.visible = false
	start_card.custom_minimum_size = Vector2(820, 0)
	start_venue_title.text = clean_title
	var font_size := 72
	if clean_title.length() > 12:
		font_size = 56 if clean_title.length() <= 18 else (46 if clean_title.length() <= 26 else 38)
		start_venue_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		start_venue_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	start_venue_title.add_theme_font_size_override("font_size", font_size)
	start_description.text = clean_thesis
	start_description.visible = not clean_thesis.is_empty()
	start_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_description.add_theme_font_size_override("font_size", 15)


func _queue_thesis_layout() -> void:
	if _thesis_layout_queued:
		return
	_thesis_layout_queued = true
	_deferred_thesis_layout.call_deferred()


func _deferred_thesis_layout() -> void:
	_thesis_layout_queued = false
	_layout_thesis_label()


func _layout_thesis_label() -> void:
	# 顶栏的 MarginContainer/VBox 会接管子节点布局：VBox 给自动换行标签算出
	# 0 高矩形，MarginContainer 又会覆盖手动 size。把 Sub 摘出所有容器、
	# 直接挂在 HUD 根节点（纯 Control，无排序）下手动摆位，一劳永逸。
	if not is_instance_valid(venue_sub) or venue_sub.text.strip_edges().is_empty():
		return
	if venue_sub.get_parent() != self:
		var old_parent := venue_sub.get_parent() as Node
		if old_parent != null:
			old_parent.remove_child(venue_sub)
		add_child(venue_sub)
		# 放在 TopBar 之上、开场遮罩之下（遮罩索引更靠后）。
		move_child(venue_sub, $TopBar.get_index() + 1)
	var title_height := 0.0
	var anchor := Vector2.ZERO
	if is_instance_valid(venue_title):
		title_height = venue_title.get_minimum_size().y
		if venue_title.size.y > 0.0:
			title_height = venue_title.size.y
		# 不能加 is_visible_in_tree 判断：F1 隐藏界面时顶栏若重排（窗口变化），
		# 会退到兜底坐标；再按 F1 恢复可见时就没有信号来纠正了。
		anchor = venue_title.global_position - global_position
	if anchor == Vector2.ZERO:
		# 容器还没排序：先按顶栏左边距/上边距兜底，下一帧信号会再摆正。
		anchor = Vector2(44.0, 30.0)
	venue_sub.position = anchor + Vector2(0.0, title_height + 2.0)
	# 单行放得下就单行（按实际文字宽度），放不下折到 680px 宽；高度按折行结果取。
	# 窄窗口时再收一收，别让命题顶出屏幕右边。
	var max_width := minf(680.0, maxf(size.x - 88.0, 160.0))
	var width := clampf(_label_text_width(), 40.0, max_width)
	venue_sub.size = Vector2(width, _label_wrapped_height(width))


func _label_wrapped_height(width: float) -> float:
	# 用 TextServer 按最终宽度先算折行高度：sub 的 size 刚赋过，Label 内部
	# 还来不及 reshape，get_minimum_size() 此时只反映折行前的一行高度。
	var font := venue_sub.get_theme_font("font")
	var font_size := venue_sub.get_theme_font_size("font_size")
	if font_size <= 0:
		font_size = 11
	var height := 0.0
	if font != null:
		height = font.get_multiline_string_size(
			venue_sub.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size
		).y
	if height <= 0.0:
		height = venue_sub.get_minimum_size().y
	# 描边溢出字形外沿，留 4px 余量，避免最后一行被行数裁掉。
	return maxf(height + 4.0, font_size * 1.6)


func _label_text_width() -> float:
	var font := venue_sub.get_theme_font("font")
	if font == null:
		return 680.0
	var font_size := venue_sub.get_theme_font_size("font_size")
	if font_size <= 0:
		font_size = 13
	return font.get_string_size(venue_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func _shorten(text: String, limit: int) -> String:
	var clean := text.strip_edges().replace("\n", " ")
	if clean.length() <= limit:
		return clean
	return clean.substr(0, limit) + "…"


func set_story_map(venue: Dictionary) -> void:
	if _story != null:
		_story.set_map(venue)


func set_story_catalog(catalog: Array) -> void:
	if _story != null:
		_story.set_catalog(catalog)


func story_set_exhibit_target(position: Vector3, label: String) -> void:
	if _story != null:
		_story.set_exhibit_target(position, label)


func story_clear_exhibit_target() -> void:
	if _story != null:
		_story.clear_exhibit_target()


func story_begin_visit() -> void:
	if _story != null:
		_story.begin_visit()


func story_dismiss_card() -> void:
	if _story != null:
		_story.dismiss_card()


func story_mark_room_viewed(room_id: String) -> void:
	if _story != null:
		_story.mark_room_viewed(room_id)


func story_card_showing() -> bool:
	return _story != null and _story.is_card_showing()


func set_story_room(room_id: String, room_name: String) -> void:
	if _story == null:
		return
	_story.set_room(room_id, room_name)
	if _story.has_story():
		# 章节卡里已经写了“第 N 厅 · 房间名”，横幅不再重复。
		$RoomBanner.visible = false
		return
	# 无 story 的老展览包：横幅仍写章节号，卡片收起后也看得出“这是第几厅”。
	var header: Dictionary = _story.chapter_header(room_id)
	if not header.is_empty():
		var index := int(header.get("index", 0))
		var total := int(header.get("total", 0))
		var room_en := String(header.get("room_en", ""))
		var sub := ""
		if not room_en.is_empty():
			sub = room_en.to_upper()
		if total > 0:
			if sub.is_empty():
				sub = "第 %d / %d 厅" % [index, total]
			else:
				sub = "第 %d / %d 厅   ·   %s" % [index, total, sub]
		_set_room_text("第 %d 厅 · %s" % [index, room_name], sub, false)


func set_story_navigation(room_id: String, player_position: Vector3, forward: Vector3) -> void:
	if _story != null:
		_story.set_navigation(room_id, player_position, forward)


func has_story() -> bool:
	return _story != null and _story.has_story()


func _on_enter_button_pressed() -> void:
	start_requested.emit()
	enter_button.release_focus()


func begin_visit() -> void:
	if started:
		return
	started = true
	# Hide the overlay immediately: while it is fading it still swallows mouse
	# events, which made the first moments after entering feel like a dead mouse.
	if _overlay_tween != null and _overlay_tween.is_valid():
		_overlay_tween.kill()
	start_overlay.modulate.a = 0.0
	start_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_overlay.hide()
	crosshair.visible = false
	_set_room_text("入口门厅", "ENTRANCE FOYER", true)
	story_begin_visit()


func set_venue_identity(display_name: String, english_name: String, description: String = "") -> void:
	# 顶栏一旦换成策展主题（set_story），场馆名只留在开场卡里，不再覆盖。
	# 开场卡已切到本次展览主题后，场馆名/馆英文名/场馆描述都不再写回。
	var keep_theme := not _story_title.strip_edges().is_empty()
	if not display_name.strip_edges().is_empty():
		if not keep_theme:
			venue_title.text = display_name
			start_venue_title.text = display_name
	if not english_name.strip_edges().is_empty():
		if not keep_theme:
			venue_sub.text = english_name.to_upper() + "   ·   GATE 4 本地展览"
			start_venue_english.text = english_name.to_upper()
	if not description.strip_edges().is_empty() and not keep_theme:
		start_description.text = description


func set_bundle_info(
	title: String,
	exhibit_count: int,
	anchor_count: int,
	venue_name: String,
	bundle_label: String,
	warnings: Array,
	error_message: String = ""
) -> void:
	if error_message.is_empty():
		var warning_suffix := ""
		if not warnings.is_empty():
			warning_suffix = "  ·  %d 条素材提示" % warnings.size()
		var display_title := title if _story_title.strip_edges().is_empty() else _story_title
		_apply_start_theme(display_title, _story_thesis)
		if _story_thesis.strip_edges().is_empty():
			exhibition_info.text = "当前展览：%s\n%d 件展品  ·  %s%s" % [
				display_title, exhibit_count, venue_name, warning_suffix
			]
		else:
			exhibition_info.text = "当前展览：%s\n%s" % [display_title, _story_thesis]
		exhibition_info.add_theme_color_override("font_color", Color(0.88, 0.79, 0.63, 1.0))
		meta_line1.text = "%d 件展品  ·  %d 个展陈锚点" % [exhibit_count, anchor_count]
		meta_line2.text = "本地展览包  ·  讲解员走本机服务"
		gate_tag.text = "GATE 4  ·  本地展览包  ·  %s" % bundle_label
	else:
		exhibition_info.text = "展览包未加载：%s" % error_message
		exhibition_info.add_theme_color_override("font_color", Color(1.0, 0.64, 0.52, 1.0))
		meta_line1.text = "未加载展览  ·  %d 个锚点" % anchor_count
		meta_line2.text = "灰盒游览  ·  本地模式"
		gate_tag.text = "GATE 4  ·  展览包错误  ·  %s" % bundle_label


func set_gate3_mode(quality_label: String, audio_muted: bool, lightmap: bool) -> void:
	var lightmap_text := "LightmapGI" if lightmap else "HDRI+动态"
	meta_line3.text = "画质 %s  ·  音频 %s  ·  %s  ·  F2 / M" % [
		quality_label, "关" if audio_muted else "开", lightmap_text
	]


func set_pointer_state(captured: bool, fallback: bool, panel_open: bool, pending: bool = false) -> void:
	if not started:
		return
	# Only show the centre crosshair while the pointer is really captured.
	# In fallback mode the system cursor is visible instead; showing both at once
	# made the visitor think the crosshair and mouse were "split" and dead.
	crosshair.visible = captured and not panel_open
	release_hint.visible = started and not captured and not fallback and not pending and not panel_open
	interact_prompt.visible = false
	if panel_open:
		interaction_hint.text = ""
		interact_prompt.hide()
		return
	if fallback:
		interaction_hint.text = "指针锁定不可用：按住左键拖动视角；E 查看展签"
	else:
		interaction_hint.text = ""


func set_interact_prompt(title: String, action: String = "查看展签") -> void:
	if title.strip_edges().is_empty() or not started or release_hint.visible:
		interact_prompt.hide()
		return
	interact_text.text = "点击 / E %s  ·  %s" % [action, title]
	interact_prompt.show()


func set_panel_visible(is_visible: bool) -> void:
	interact_prompt.visible = not is_visible and interact_prompt.visible
	if is_visible:
		interact_prompt.hide()


func set_released(released: bool) -> void:
	release_hint.visible = started and released


func set_room(title: String, english: String) -> void:
	if title == _last_room_title and english == _last_room_english:
		return
	_set_room_text(title, english, false)


func _set_room_text(title: String, english: String, instant: bool) -> void:
	_last_room_title = title
	_last_room_english = english
	room_title.text = title
	room_english.text = english.to_upper()
	var banner: Control = $RoomBanner
	if instant:
		banner.modulate.a = 1.0
		return
	if _room_tween != null and _room_tween.is_valid():
		_room_tween.kill()
	banner.modulate.a = 0.18
	_room_tween = create_tween()
	_room_tween.tween_property(banner, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_performance_visible(is_visible: bool) -> void:
	perf_panel.visible = is_visible


func is_performance_visible() -> bool:
	return perf_panel.visible


func update_performance(data: Dictionary) -> void:
	var fps: float = data.get("fps", 0.0)
	var draw_calls: int = data.get("draw_calls", 0)
	var primitives: int = data.get("primitives", 0)
	var room: String = data.get("room", "—")
	perf_data.text = "FPS       %d\nDRAW      %d\nTRI       %s\nROOM      %s" % [
		roundi(fps),
		draw_calls,
		_thousands(primitives),
		room,
	]


func set_anchor_meta(total: int) -> void:
	anchor_meta.text = "锚点 %d  ·  F3 显示定位  ·  F4 性能" % total


func set_anchor_debug(active: bool) -> void:
	anchor_active.visible = active


func set_edit_mode(active: bool) -> void:
	_edit_mode = active
	if _edit_button != null:
		_edit_button.text = "退出编辑" if active else "编辑展台"
	if _edit_hint != null:
		_edit_hint.visible = active
		if active:
			_edit_hint.text = "编辑模式：准星对准展台点击抓取 · 滚轮旋转朝向 · WASD 走动 · 展台须放在地面上 · 左键放下 · Esc 退出"
	if _reset_button != null:
		_reset_button.visible = active


func set_edit_hint(text: String) -> void:
	if _edit_hint == null or not _edit_mode:
		return
	_edit_hint.text = text


func is_edit_mode() -> bool:
	return _edit_mode


func set_help_visible(is_visible: bool) -> void:
	$TopBar.visible = is_visible
	# 命题小字已摘出 TopBar 手动摆位，显隐要跟着一起切。
	if is_instance_valid(venue_sub):
		venue_sub.visible = is_visible
	$ControlsCard.visible = is_visible
	$RoomBanner.visible = is_visible and not has_story()
	if not is_visible:
		perf_panel.visible = false
		interact_prompt.visible = false
	if _story != null:
		if is_visible:
			_story.show_all()
		else:
			_story.hide_all()


func hide_start_overlay_for_capture() -> void:
	if _overlay_tween != null and _overlay_tween.is_valid():
		_overlay_tween.kill()
	start_overlay.hide()
	crosshair.hide()
	release_hint.hide()
	perf_panel.hide()
	interact_prompt.hide()
	interaction_hint.text = ""
	if _story != null:
		_story.hide_all()


func _thousands(value: int) -> String:
	var raw := str(value)
	var out := ""
	var count := 0
	for index in range(raw.length() - 1, -1, -1):
		out = raw[index] + out
		count += 1
		if count % 3 == 0 and index > 0:
			out = " " + out
	return out
