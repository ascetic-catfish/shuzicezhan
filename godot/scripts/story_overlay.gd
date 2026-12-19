extends Control
class_name MuseumStoryOverlay
## 参观时的策展叙事层：顶部章节卡、右侧章节瀑布、左上展厅小地图、抽屉式展品清单。
##
## 数据全部来自 bundle 的 story 段 + venue rooms。没有 story 的旧展览包整层不显示，
## 界面回到原来的样子，不会出现空壳卡片。
##
## 右侧动线栏（2026-12-03 第二版）：
## - 加长为贯穿右侧的瀑布流卡片列，卡片左右交错 + 铜色细线，观感更像展线。
## - 每张卡片右侧一枚「清单」小按钮：观众**到达**该展厅后解锁；点击弹出
##   抽屉式展品清单（封面图 + 名字），鼠标移开自动收回。
## - 每次到达新展厅，按钮解锁的同时抽屉自动弹出几秒，然后折叠。
## - 点击清单条目即框选展品：小地图出现红点 + 红色虚线（与金色导航共存，
##   互不冲突）；观众走到该展品旁或再次点击取消，红点导航消失。

const Minimap = preload("res://scripts/story_minimap.gd")
const Assets = preload("res://scripts/exhibit_assets.gd")

signal exhibit_pick_toggled(exhibit_id: String, picked: bool)

const TEXT_COLOR := Color(0.965, 0.933, 0.875, 1.0)
const MUTED := Color(0.702, 0.647, 0.553, 1.0)
const BRASS := Color(0.831, 0.651, 0.396, 1.0)
const RAIL_NAME_MAX := 12
const ITEM_NAME_MAX := 20
const PICK_ARRIVE_DISTANCE := 2.2
const DRAWER_AUTO_SECONDS := 4.6

var _chapters: Array = []
var _venue: Dictionary = {}
var _viewed_rooms: Dictionary = {}
var _arrived_rooms: Dictionary = {}
var _catalog: Dictionary = {}
var _cover_cache: Dictionary = {}
var _title := ""
var _thesis := ""
var _foyer_id := "entrance_foyer"
var _current_room := ""
var _current_chapter := -1
var _guide_chapter := -1
var _last_chapter := -1

var _card: PanelContainer
var _card_index: Label
var _card_title: Label
var _card_thesis: Label
var _card_meta: Label
var _card_box: VBoxContainer
var _card_tween: Tween
var _card_timer := 0.0
var _card_showing := false

var _rail_panel: PanelContainer
var _rail_box: VBoxContainer
var _rail_scroll: ScrollContainer
var _rail_list: VBoxContainer
var _rail_items: Array[Dictionary] = []

var _drawer: PanelContainer
var _drawer_room_head: Label
var _drawer_room_sub: Label
var _drawer_list: VBoxContainer
var _drawer_room := ""
var _drawer_open := false
var _drawer_auto := 0.0
var _drawer_tween: Tween
var _drawer_rest_left := -664.0
var _drawer_rest_right := -318.0
var _drawer_tucked_left := -624.0
var _drawer_tucked_right := -278.0
var _pick_buttons: Dictionary = {}

var _pick_id := ""
var _pick_point := Vector3.ZERO
var _pick_y := 0.0
var _has_pick := false
var _player_position := Vector3.ZERO

var _minimap: Control
## 折叠功能（2026-12-18）：小地图与右侧动线栏都可以收起来。
## 收起后原位置留一枚小按钮（"展开"），再点一次恢复；状态跨展厅切换保留。
var _map_toggle: Button
var _map_collapsed := false
var _rail_tab: Button
var _rail_collapsed := false
## show_all() / hide_all() 的整体显隐（编辑模式、开始遮罩等会整体收掉两块面板），
## 与折叠状态分开记，避免互相覆盖。
var _panels_visible := false

const MAP_POS := Vector2(28, 116)
const MAP_SIZE := Vector2(220, 238)
const MAP_TOGGLE_SIZE := Vector2(40, 20)
const MAP_TAB_SIZE := Vector2(128, 30)
const RAIL_TOP := 148.0
const RAIL_TAB_SIZE := Vector2(138, 36)


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_card()
	_build_rail()
	_build_drawer()
	_build_minimap()


# ---------------------------------------------------------------------------
# 对外接口
# ---------------------------------------------------------------------------


func set_story(story: Dictionary, fallback_title: String = "") -> void:
	_chapters = story.get("chapters", [])
	_title = String(story.get("title", ""))
	if _title.strip_edges().is_empty():
		_title = fallback_title
	_thesis = String(story.get("thesis", ""))
	visible = not _chapters.is_empty()
	_viewed_rooms.clear()
	_arrived_rooms.clear()
	_catalog.clear()
	_cover_cache.clear()
	_guide_chapter = -1
	_silent_clear_pick()
	_collapse_drawer(true)
	_drawer_room = ""
	_panels_visible = visible
	_rebuild_rail()
	if _minimap != null:
		_minimap.set_chapters(_chapters)
		_minimap.reset_progress()
		if _minimap.has_method("clear_exhibit_marker"):
			_minimap.clear_exhibit_marker()
	_apply_map_visibility()
	_apply_rail_visibility()
	if not _chapters.is_empty():
		_last_chapter = -1
		_current_room = ""


## 主场景在展览装载后推入目录：room_id -> [{id, title, image}]。
func set_catalog(catalog: Array) -> void:
	_catalog.clear()
	for block in catalog:
		if not block is Dictionary:
			continue
		var room_id := String((block as Dictionary).get("room_id", ""))
		if room_id.is_empty():
			continue
		_catalog[room_id] = (block as Dictionary).get("items", [])


func set_map(venue: Dictionary) -> void:
	_venue = venue
	if _minimap != null:
		_minimap.set_venue(venue)


func chapter_header(room_id: String) -> Dictionary:
	var chapter := _chapter_for_room(room_id)
	if chapter.is_empty():
		return {}
	return {
		"index": int(chapter.get("index", 0)),
		"total": _chapters.size(),
		"name": String(chapter.get("name", "")),
		"room_en": String(chapter.get("room_name_en", "")),
	}


func has_story() -> bool:
	return not _chapters.is_empty()


func begin_visit() -> void:
	if not has_story():
		return
	visible = true
	_viewed_rooms.clear()
	_arrived_rooms.clear()
	_guide_chapter = -1
	_current_room = ""
	_last_chapter = -1
	_silent_clear_pick()
	_collapse_drawer(true)
	_drawer_room = ""
	if _minimap != null and _minimap.has_method("clear_exhibit_marker"):
		_minimap.clear_exhibit_marker()
		_minimap.reset_progress()
	_highlight_rail()
	_show_overture()


func set_room(room_id: String, room_name: String) -> void:
	if not has_story():
		return
	if room_id == _current_room:
		return
	_current_room = room_id
	var chapter := _chapter_for_room(room_id)
	if chapter.is_empty():
		if room_id == _foyer_id:
			_show_overture()
		else:
			# 回廊、大楼梯这些过渡空间不打断叙事：收起卡片，保留上一章上下文，
			# 小地图仍然指着“下一厅”。
			_hide_card()
		return
	_current_chapter = int(chapter.get("index", 1)) - 1
	_show_chapter(_current_chapter, room_name)
	# 到达新展厅：解锁本厅「清单」按钮，并让抽屉自动弹出几秒再折叠。
	var chapter_room := String(chapter.get("room_id", ""))
	var first_arrival := not chapter_room.is_empty() and not _arrived_rooms.has(chapter_room)
	if first_arrival:
		_arrived_rooms[chapter_room] = true
	_highlight_rail()
	if first_arrival:
		_open_drawer(chapter_room, DRAWER_AUTO_SECONDS)


func set_navigation(room_id: String, player_position: Vector3, forward: Vector3) -> void:
	_player_position = player_position
	if not has_story() or _minimap == null:
		return
	# 参观进度驱动：金点与虚线始终指按顺序第一个还没看过的厅的门口，与观众
	# 所在位置无关；在该厅打开任一展品后才前进到下一个未看的厅门口。
	var target := _first_unviewed_chapter(0)
	var target_is_current := false
	if target.is_empty():
		# 全部看完：不再指厅，页脚进入“可自由回看”。
		if _guide_chapter != -1:
			_guide_chapter = -1
			_highlight_rail()
		_minimap.set_state(player_position, forward, room_id, "", "", Vector3.ZERO, 0.0, false, false)
		return
	target_is_current = String(target.get("room_id", "")) == room_id
	var guide := int(target.get("index", 0)) - 1
	if guide != _guide_chapter:
		# 光点前进时立刻刷新动线高亮，两者保持同一目标。
		_guide_chapter = guide
		_highlight_rail()
	var target_point := _target_point(target)
	if target_point == Vector3.ZERO:
		_minimap.set_state(player_position, forward, room_id, "", "", Vector3.ZERO, 0.0, false, false)
		return
	var flat := Vector2(target_point.x - player_position.x, target_point.z - player_position.z)
	_minimap.set_state(
		player_position,
		forward,
		room_id,
		String(target.get("room_id", "")),
		String(target.get("name", "")),
		target_point,
		flat.length(),
		absf(target_point.y - player_position.y) > 1.5,
		target_is_current
	)


## 章节目标点：金色光点停在展厅门口（entry 点），动线沿"观众 → 本厅门口"
## 画虚线；该厅展品打开过一次后，光点与虚线一起跳到下一厅门口。
## 没有 entry 数据的旧展览包退回厅的几何中心。
func _target_point(chapter: Dictionary) -> Vector3:
	var entry: Dictionary = chapter.get("entry", {})
	var point: Array = entry.get("point", [])
	if point.size() == 3:
		return Vector3(float(point[0]), float(point[1]), float(point[2]))
	var center := _room_center(String(chapter.get("room_id", "")))
	if center != Vector3.ZERO:
		return center
	return Vector3.ZERO


func _first_unviewed_chapter(from_index: int) -> Dictionary:
	for index in range(from_index, _chapters.size()):
		var chapter: Dictionary = _chapters[index]
		if chapter is Dictionary and not _viewed_rooms.has(String(chapter.get("room_id", ""))):
			return chapter
	return {}


func _room_center(room_id: String) -> Vector3:
	for raw in _venue.get("rooms", []):
		if not raw is Dictionary:
			continue
		var room: Dictionary = raw
		if String(room.get("id", "")) != room_id:
			continue
		var bounds: Array = room.get("bounds", [])
		if bounds.size() != 4:
			return Vector3.ZERO
		var cx := (float(bounds[0]) + float(bounds[2])) * 0.5
		var cz := (float(bounds[1]) + float(bounds[3])) * 0.5
		return Vector3(cx, float(room.get("floor_y", 0.0)), cz)
	return Vector3.ZERO


## 玩家打开本厅展品后由 main 调用：标记该厅已看，导航光点随后移向下一厅。
func mark_room_viewed(room_id: String) -> void:
	if room_id.is_empty():
		return
	_viewed_rooms[room_id] = true
	if _minimap != null:
		_minimap.mark_room_viewed(room_id)


# ---------------------------------------------------------------------------
# 展品框选（清单 → 小地图红点导航）
# ---------------------------------------------------------------------------


## main 在观众框选展品后回推展品的世界坐标（主场景才知道展台实际位置）。
func set_exhibit_target(point: Vector3, label: String) -> void:
	_pick_point = point
	_pick_y = point.y
	if _minimap != null:
		_minimap.set_exhibit_marker(point, label)


func clear_exhibit_target() -> void:
	_clear_pick()


func _silent_clear_pick() -> void:
	_pick_id = ""
	_has_pick = false
	for id in _pick_buttons:
		var button: Button = _pick_buttons[id]
		if is_instance_valid(button):
			button.set_pressed_no_signal(false)
	_pick_buttons.clear()


func _clear_pick() -> void:
	if _pick_id.is_empty() and not _has_pick:
		return
	var cancelled := _pick_id
	_silent_clear_pick()
	if _minimap != null and _minimap.has_method("clear_exhibit_marker"):
		_minimap.clear_exhibit_marker()
	if not cancelled.is_empty():
		exhibit_pick_toggled.emit(cancelled, false)


## 到站判定：观众走近被框选的展品（同层、平面距离足够近）即自动取消导航。
func _update_pick_arrival() -> void:
	if not _has_pick:
		return
	if absf(_player_position.y - _pick_y) > 1.6:
		return
	var flat := Vector2(_player_position.x - _pick_point.x, _player_position.z - _pick_point.z)
	if flat.length() <= PICK_ARRIVE_DISTANCE:
		_clear_pick()


func _on_pick_toggled(down: bool, exhibit_id: String) -> void:
	if down:
		for other_id in _pick_buttons:
			if other_id == exhibit_id:
				continue
			var other: Button = _pick_buttons[other_id]
			if is_instance_valid(other) and other.button_pressed:
				other.set_pressed_no_signal(false)
		_pick_id = exhibit_id
		_has_pick = true
		exhibit_pick_toggled.emit(exhibit_id, true)
	elif _pick_id == exhibit_id:
		_clear_pick()


func dismiss_card() -> void:
	_card_showing = false
	_hide_card()


func is_card_showing() -> bool:
	return _card_showing


func hide_all() -> void:
	_hide_card()
	_set_panels_visible(false)
	_collapse_drawer(true)


func show_all() -> void:
	if not has_story():
		return
	_set_panels_visible(true)


func is_map_collapsed() -> bool:
	return _map_collapsed


func is_rail_collapsed() -> bool:
	return _rail_collapsed


func toggle_map_collapsed() -> void:
	_map_collapsed = not _map_collapsed
	_apply_map_visibility()


func toggle_rail_collapsed() -> void:
	_rail_collapsed = not _rail_collapsed
	if _rail_collapsed:
		_collapse_drawer(true)
	_apply_rail_visibility()


func _process(delta: float) -> void:
	if not _card_showing:
		pass
	else:
		_card_timer -= delta
		if _card_timer <= 0.0:
			_card_showing = false
			_hide_card()
	_update_drawer_frame(delta)
	_update_pick_arrival()


# ---------------------------------------------------------------------------
# 顶部章节卡（展厅名 + 主题 + 判断合成一块）
# ---------------------------------------------------------------------------


func _build_card() -> void:
	# 章节卡固定钉在顶部（不再垂直居中）：抽屉展开时从屏幕中部滑出，
	# 两者上下让开，不再叠在一起。
	var top_box := VBoxContainer.new()
	top_box.name = "ChapterCardCenter"
	top_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_box.offset_top = 84.0
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_box)

	_card = PanelContainer.new()
	_card.name = "ChapterCard"
	_card.custom_minimum_size = Vector2(660, 0)
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", _panel_style(0.88))
	top_box.add_child(_card)

	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", 5)
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_box)

	_card_index = _make_label("", 12, BRASS)
	_card_index.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_box.add_child(_card_index)

	_card_title = _make_label("", 32, TEXT_COLOR)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_box.add_child(_card_title)

	_card_thesis = _make_label("", 15, Color(0.925, 0.886, 0.804, 1.0))
	_card_thesis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_thesis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_box.add_child(_card_thesis)

	_card_meta = _make_label("", 11, MUTED)
	_card_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_box.add_child(_card_meta)

	_card.visible = false
	_card.modulate.a = 0.0


func _show_overture() -> void:
	if _chapters.is_empty():
		return
	var total := 0
	for chapter in _chapters:
		if chapter is Dictionary:
			total += int(chapter.get("exhibit_count", 0))
	_card_index.text = "序   ·   入口门厅"
	_card_title.text = _title if not _title.is_empty() else "本次展览"
	_card_thesis.text = _thesis
	_card_meta.text = "%d 个展厅  ·  %d 件展品  ·  右手边是前言墙，看清路线再进厅" % [_chapters.size(), total]
	_current_chapter = -1
	_highlight_rail()
	_reveal_card(6.0)


func _show_chapter(index: int, room_name: String) -> void:
	if index < 0 or index >= _chapters.size():
		return
	var chapter: Dictionary = _chapters[index]
	var name := room_name
	if name.strip_edges().is_empty():
		name = String(chapter.get("room_name", ""))
	_card_index.text = "第 %d 厅   ·   %s" % [int(chapter.get("index", index + 1)), name]
	_card_title.text = String(chapter.get("name", ""))
	_card_thesis.text = String(chapter.get("thesis", ""))
	var meta := "共 %d 厅  ·  本厅 %d 件" % [_chapters.size(), int(chapter.get("exhibit_count", 0))]
	var next_name := String(chapter.get("next_name", ""))
	if not next_name.is_empty():
		meta += "  ·  看完往「%s」" % next_name
	elif not String(chapter.get("next_room_name", "")).is_empty():
		meta += "  ·  本展最后一厅"
	_card_meta.text = meta
	_reveal_card(5.4)


func _reveal_card(seconds: float) -> void:
	_card.visible = true
	_card_showing = true
	_card_timer = seconds
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	_card.modulate.a = 0.0
	_card_tween = create_tween()
	_card_tween.tween_property(_card, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _hide_card() -> void:
	if _card == null or not _card.visible:
		return
	_card_showing = false
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	_card_tween = create_tween()
	_card_tween.tween_property(_card, "modulate:a", 0.0, 0.3)
	_card_tween.tween_callback(_card.hide)


# ---------------------------------------------------------------------------
# 右侧章节瀑布（加长版：贯穿右缘的交错卡片列）
# ---------------------------------------------------------------------------


func _build_rail() -> void:
	_rail_panel = PanelContainer.new()
	_rail_panel.name = "StoryRail"
	_rail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail_panel.anchor_left = 1.0
	_rail_panel.anchor_right = 1.0
	_rail_panel.anchor_top = 0.0
	_rail_panel.anchor_bottom = 1.0
	_rail_panel.offset_left = -300.0
	_rail_panel.offset_right = -30.0
	_rail_panel.offset_top = 148.0
	_rail_panel.offset_bottom = -122.0
	_rail_panel.visible = false
	var style := _panel_style(0.80)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	_rail_panel.add_theme_stylebox_override("panel", style)
	add_child(_rail_panel)

	_rail_box = VBoxContainer.new()
	_rail_box.add_theme_constant_override("separation", 8)
	_rail_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail_panel.add_child(_rail_box)

	# 收起后的"展开"小标签：贴在右缘原顶边位置，点一下整栏回来。
	_rail_tab = Button.new()
	_rail_tab.name = "StoryRailTab"
	_rail_tab.focus_mode = Control.FOCUS_NONE
	_rail_tab.anchor_left = 1.0
	_rail_tab.anchor_right = 1.0
	_rail_tab.anchor_top = 0.0
	_rail_tab.anchor_bottom = 0.0
	_rail_tab.offset_left = -30.0 - RAIL_TAB_SIZE.x
	_rail_tab.offset_right = -30.0
	_rail_tab.offset_top = RAIL_TOP
	_rail_tab.offset_bottom = RAIL_TOP + RAIL_TAB_SIZE.y
	_rail_tab.text = "展 览 动 线  ·  展开"
	_rail_tab.tooltip_text = "展开展览动线栏"
	_rail_tab.add_theme_font_size_override("font_size", 11)
	_style_list_button(_rail_tab)
	_rail_tab.pressed.connect(toggle_rail_collapsed)
	_rail_tab.visible = false
	add_child(_rail_tab)


func _rebuild_rail() -> void:
	if _rail_box == null:
		return
	for child in _rail_box.get_children():
		child.queue_free()
	_rail_items.clear()
	if _chapters.is_empty():
		_apply_rail_visibility()
		return

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail_box.add_child(head_row)
	var head_text := VBoxContainer.new()
	head_text.add_theme_constant_override("separation", 2)
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(head_text)
	var title := _make_label("展 览 动 线   ·   %d 厅" % _chapters.size(), 12, BRASS)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head_text.add_child(title)
	var hint := _make_label("到达展厅解锁清单 · 点击条目可在地图定位", 10, Color(0.74, 0.67, 0.56, 1.0))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head_text.add_child(hint)
	# 折叠按钮：收掉整条动线栏，右缘只留"展 览 动 线 · 展开"小标签。
	var collapse := Button.new()
	collapse.name = "RailCollapseButton"
	collapse.text = "收起"
	collapse.focus_mode = Control.FOCUS_NONE
	collapse.custom_minimum_size = Vector2(42, 22)
	collapse.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	collapse.tooltip_text = "收起展览动线栏"
	collapse.add_theme_font_size_override("font_size", 10)
	_style_list_button(collapse)
	collapse.pressed.connect(toggle_rail_collapsed)
	head_row.add_child(collapse)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.72, 0.58, 0.40, 0.30)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail_box.add_child(rule)

	_rail_scroll = ScrollContainer.new()
	_rail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_rail_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_rail_box.add_child(_rail_scroll)

	_rail_list = VBoxContainer.new()
	_rail_list.add_theme_constant_override("separation", 9)
	_rail_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rail_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_rail_scroll.add_child(_rail_list)

	for index in _chapters.size():
		var chapter: Dictionary = _chapters[index]
		var room_id := String(chapter.get("room_id", ""))

		# 瀑布流：卡片左右交错，形成有节奏的下行展线。
		var stagger := MarginContainer.new()
		stagger.add_theme_constant_override("margin_left", 14 if index % 2 == 1 else 0)
		stagger.mouse_filter = Control.MOUSE_FILTER_PASS
		_rail_list.add_child(stagger)

		var card := PanelContainer.new()
		card.name = "ChapterCard%d" % index
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_theme_stylebox_override("panel", _card_style(false, false))
		stagger.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_child(row)

		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(2, 0)
		bar.color = Color(0.42, 0.38, 0.32, 0.75)
		bar.size_flags_vertical = Control.SIZE_FILL
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)

		var text_box := VBoxContainer.new()
		text_box.add_theme_constant_override("separation", 1)
		text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text_box)

		var head := _make_label("第 %d 厅  ·  %s" % [int(chapter.get("index", index + 1)), String(chapter.get("room_name", ""))], 10, Color(0.62, 0.57, 0.48, 1.0))
		head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text_box.add_child(head)

		var name_label := _make_label(_shorten(String(chapter.get("name", ""))), 15, MUTED)
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text_box.add_child(name_label)

		var unlocked := _arrived_rooms.has(room_id)
		var list_button := Button.new()
		list_button.text = "清单"
		list_button.custom_minimum_size = Vector2(50, 28)
		list_button.focus_mode = Control.FOCUS_NONE
		list_button.add_theme_font_size_override("font_size", 12)
		list_button.disabled = not unlocked
		list_button.tooltip_text = "查看本厅展品清单" if unlocked else "到达本厅后解锁"
		list_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_list_button(list_button)
		list_button.pressed.connect(_on_list_button.bind(room_id))
		row.add_child(list_button)

		_rail_items.append({
			"card": card,
			"bar": bar,
			"name": name_label,
			"head": head,
			"button": list_button,
			"room_id": room_id,
		})
	_apply_rail_visibility()
	_highlight_rail()


func _card_style(active: bool, past: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.185, 0.156, 0.118, 0.84) if active else Color(0.155, 0.132, 0.10, 0.78)
	style.set_corner_radius_all(5)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	if active:
		style.border_color = Color(0.88, 0.71, 0.46, 0.92)
		style.set_border_width_all(1)
	elif past:
		style.border_color = Color(0.78, 0.63, 0.44, 0.52)
		style.set_border_width_all(1)
	else:
		style.border_color = Color(0.62, 0.55, 0.44, 0.42)
		style.set_border_width_all(1)
	return style


func _style_list_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.16, 0.14, 0.11, 0.85)
	normal.set_corner_radius_all(4)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.72, 0.58, 0.40, 0.40)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.24, 0.20, 0.15, 0.95)
	hover.border_color = Color(0.83, 0.65, 0.40, 0.70)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.34, 0.26, 0.16, 0.95)
	pressed.border_color = Color(0.88, 0.70, 0.44, 0.95)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.10, 0.09, 0.075, 0.7)
	disabled.border_color = Color(0.45, 0.41, 0.35, 0.25)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", BRASS)
	button.add_theme_color_override("font_hover_color", Color(0.95, 0.80, 0.52, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.97, 0.86, 0.60, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.52, 0.48, 0.42, 0.55))


func _on_list_button(room_id: String) -> void:
	if _drawer_open and _drawer_room == room_id:
		_collapse_drawer()
	else:
		_open_drawer(room_id, 0.0)


func _highlight_rail() -> void:
	# 与小地图同一套信号：亮的是引导目标章，看过的章做“已看”淡金标记。
	for index in _rail_items.size():
		var item: Dictionary = _rail_items[index]
		var active := index == _guide_chapter
		var room_key := String(item.get("room_id", ""))
		var past := not room_key.is_empty() and _viewed_rooms.has(room_key)
		var name_label: Label = item["name"]
		name_label.add_theme_color_override("font_color", BRASS if active else (Color(0.70, 0.66, 0.57, 1.0) if past else MUTED))
		var head: Label = item["head"]
		head.add_theme_color_override("font_color", BRASS if active else Color(0.60, 0.55, 0.47, 1.0))
		var bar: ColorRect = item["bar"]
		bar.color = BRASS if active else (Color(0.55, 0.49, 0.40, 0.9) if past else Color(0.42, 0.38, 0.32, 0.75))
		var card: PanelContainer = item["card"]
		card.add_theme_stylebox_override("panel", _card_style(active, past))
		var button: Button = item["button"]
		var unlocked := _arrived_rooms.has(room_key)
		button.disabled = not unlocked
		button.tooltip_text = "查看本厅展品清单" if unlocked else "到达本厅后解锁"


# ---------------------------------------------------------------------------
# 抽屉式展品清单（每厅一枚，从动线栏后滑出）
# ---------------------------------------------------------------------------


func _build_drawer() -> void:
	_drawer = PanelContainer.new()
	_drawer.name = "RoomDrawer"
	_drawer.anchor_left = 1.0
	_drawer.anchor_right = 1.0
	_drawer.anchor_top = 0.5
	_drawer.anchor_bottom = 0.5
	_drawer.offset_left = _drawer_tucked_left
	_drawer.offset_right = _drawer_tucked_right
	_drawer.offset_top = -252.0
	_drawer.offset_bottom = 252.0
	_drawer.visible = false
	_drawer.modulate.a = 0.0
	var style := _panel_style(0.88)
	style.set_corner_radius_all(6)
	_drawer.add_theme_stylebox_override("panel", style)
	add_child(_drawer)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	_drawer.add_child(box)

	_drawer_room_head = _make_label("", 14, TEXT_COLOR)
	_drawer_room_head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_drawer_room_head)
	_drawer_room_sub = _make_label("", 10, Color(0.76, 0.69, 0.58, 1.0))
	_drawer_room_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_drawer_room_sub)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.72, 0.58, 0.40, 0.28)
	box.add_child(rule)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_drawer_list = VBoxContainer.new()
	_drawer_list.add_theme_constant_override("separation", 6)
	_drawer_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_drawer_list)


func _open_drawer(room_id: String, auto_seconds: float) -> void:
	if _drawer == null or not has_story():
		return
	if _drawer_open and _drawer_room == room_id:
		_drawer_auto = auto_seconds
		return
	_fill_drawer(room_id)
	if _drawer_list.get_child_count() == 0:
		# 没有可列的展品就不弹出空抽屉。
		return
	# 抽屉高度随清单长度自适应：一屏放得下就不留空腔，超出一屏滚动；
	# 上限压住屏幕中部，展开时不顶到顶部章节卡。
	var visible_rows := minf(_drawer_list.get_child_count(), 6)
	var viewport_height := get_viewport_rect().size.y
	var max_height := maxf(minf(500.0, viewport_height - 320.0), 240.0)
	var content_height := clampf(96.0 + visible_rows * 72.0, 240.0, max_height)
	_drawer.offset_top = -content_height * 0.5
	_drawer.offset_bottom = content_height * 0.5
	_drawer_room = room_id
	_drawer_open = true
	_drawer_auto = auto_seconds
	if _drawer_tween != null and _drawer_tween.is_valid():
		_drawer_tween.kill()
	_drawer.offset_left = _drawer_tucked_left
	_drawer.offset_right = _drawer_tucked_right
	_drawer.modulate.a = 0.0
	_drawer.visible = true
	_drawer_tween = create_tween().set_parallel(true)
	_drawer_tween.tween_property(_drawer, "offset_left", _drawer_rest_left, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_drawer_tween.tween_property(_drawer, "offset_right", _drawer_rest_right, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_drawer_tween.tween_property(_drawer, "modulate:a", 1.0, 0.24)


func _collapse_drawer(instant: bool = false) -> void:
	if _drawer == null or not _drawer.visible:
		_drawer_open = false
		_drawer_auto = 0.0
		return
	_drawer_open = false
	_drawer_auto = 0.0
	if _drawer_tween != null and _drawer_tween.is_valid():
		_drawer_tween.kill()
	if instant:
		_drawer.visible = false
		_drawer.modulate.a = 0.0
		return
	_drawer_tween = create_tween().set_parallel(true)
	_drawer_tween.tween_property(_drawer, "offset_left", _drawer_tucked_left, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drawer_tween.tween_property(_drawer, "offset_right", _drawer_tucked_right, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drawer_tween.tween_property(_drawer, "modulate:a", 0.0, 0.22)
	_drawer_tween.chain().tween_callback(_drawer.hide)


func _fill_drawer(room_id: String) -> void:
	for child in _drawer_list.get_children():
		child.queue_free()
	_pick_buttons.clear()
	var chapter := _chapter_for_room(room_id)
	if chapter.is_empty():
		_drawer_room_head.text = ""
		_drawer_room_sub.text = ""
		return
	var chapter_index := int(chapter.get("index", 0))
	_drawer_room_head.text = "第 %d 厅  ·  %s" % [chapter_index, _shorten(String(chapter.get("name", "")))]
	var items: Array = _catalog.get(room_id, [])
	_drawer_room_sub.text = "%d 件展品  ·  点击条目在地图定位  ·  移开鼠标收起" % items.size()
	for item in items:
		if not item is Dictionary:
			continue
		var data: Dictionary = item
		var exhibit_id := String(data.get("id", ""))
		if exhibit_id.is_empty():
			continue
		_drawer_list.add_child(_make_drawer_item(exhibit_id, String(data.get("title", "未命名展品")), String(data.get("image", ""))))


func _make_drawer_item(exhibit_id: String, title: String, image_path: String) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(0, 62)
	button.focus_mode = Control.FOCUS_NONE
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.175, 0.148, 0.112, 0.84)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(6.0)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.24, 0.20, 0.15, 0.90)
	hover.border_color = Color(0.88, 0.71, 0.46, 0.62)
	hover.set_border_width_all(1)
	var pressed_style := normal.duplicate()
	pressed_style.bg_color = Color(0.28, 0.21, 0.14, 0.92)
	pressed_style.border_color = Color(0.95, 0.35, 0.30, 0.9)
	pressed_style.set_border_width_all(1)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("pressed_hovered", pressed_style)
	button.toggled.connect(_on_pick_toggled.bind(exhibit_id))
	_pick_buttons[exhibit_id] = button

	var layout := MarginContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("margin_left", 6)
	layout.add_theme_constant_override("margin_right", 6)
	layout.add_theme_constant_override("margin_top", 6)
	layout.add_theme_constant_override("margin_bottom", 6)
	button.add_child(layout)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(row)

	var texture: Texture2D = _load_cover(image_path)
	if texture != null:
		var thumb := TextureRect.new()
		thumb.texture = texture
		thumb.custom_minimum_size = Vector2(78, 48)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.clip_contents = true
		thumb.size_flags_vertical = Control.SIZE_FILL
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(thumb)
	else:
		var fallback := ColorRect.new()
		fallback.custom_minimum_size = Vector2(78, 48)
		fallback.color = Color(0.16, 0.145, 0.12, 0.9)
		fallback.size_flags_vertical = Control.SIZE_FILL
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(fallback)

	var label := Label.new()
	label.text = title
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.90, 0.86, 0.78, 1.0))
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_FILL
	row.add_child(label)
	return button


func _load_cover(image_path: String) -> Texture2D:
	## 封面与台面画布共用同一份共享纹理：启动装载时已并行解码，
	## 进厅自动弹清单不再同步解码整张大图（旧实现一次弹 4~8 张
	## 2560×1440 的解码，会卡顿数百毫秒到数秒）。
	if image_path.is_empty():
		return null
	return Assets.load_shared_texture(image_path)


func _update_drawer_frame(delta: float) -> void:
	if not _drawer_open or _drawer == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var mouse_valid := mouse.x > 0.0 or mouse.y > 0.0
	var inside := _drawer.get_global_rect().has_point(mouse)
	if not inside and _rail_panel != null:
		inside = _rail_panel.get_global_rect().has_point(mouse)
	if _drawer_auto > 0.0:
		# 到厅自动弹出：数秒后自动折叠；观众把鼠标放上来就先不收。
		if inside and mouse_valid:
			return
		_drawer_auto -= delta
		if _drawer_auto <= 0.0:
			_collapse_drawer()
	elif mouse_valid and not inside:
		# 点击弹出的抽屉：鼠标移开即收回。
		_collapse_drawer()


# ---------------------------------------------------------------------------
# 左上角小地图
# ---------------------------------------------------------------------------


func _build_minimap() -> void:
	_minimap = Minimap.new()
	_minimap.name = "StoryMinimap"
	_minimap.position = MAP_POS
	_minimap.size = MAP_SIZE
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.visible = false
	add_child(_minimap)

	# 小地图折叠按钮：展开时压在小地图标题栏右端（"1F" 右侧），收起后变成
	# 一枚"展厅位置 · 展开"小标签留在原位。
	_map_toggle = Button.new()
	_map_toggle.name = "StoryMinimapToggle"
	_map_toggle.focus_mode = Control.FOCUS_NONE
	_map_toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_list_button(_map_toggle)
	_map_toggle.pressed.connect(toggle_map_collapsed)
	_map_toggle.visible = false
	add_child(_map_toggle)
	_layout_map_toggle()


func _layout_map_toggle() -> void:
	if _map_toggle == null:
		return
	if _map_collapsed:
		_map_toggle.text = "展厅位置 · 展开"
		_map_toggle.tooltip_text = "展开小地图"
		_map_toggle.add_theme_font_size_override("font_size", 11)
		_map_toggle.position = MAP_POS
		_map_toggle.size = MAP_TAB_SIZE
	else:
		_map_toggle.text = "收起"
		_map_toggle.tooltip_text = "收起小地图"
		_map_toggle.add_theme_font_size_override("font_size", 10)
		_map_toggle.position = MAP_POS + Vector2(MAP_SIZE.x - 10.0 - MAP_TOGGLE_SIZE.x, 4.0)
		_map_toggle.size = MAP_TOGGLE_SIZE


func _set_panels_visible(flag: bool) -> void:
	_panels_visible = flag
	_apply_map_visibility()
	_apply_rail_visibility()


func _apply_map_visibility() -> void:
	var show_map := _panels_visible and has_story()
	if _minimap != null:
		_minimap.visible = show_map and not _map_collapsed
	if _map_toggle != null:
		_map_toggle.visible = show_map
		_layout_map_toggle()


func _apply_rail_visibility() -> void:
	var show_rail := _panels_visible and has_story()
	if _rail_panel != null:
		_rail_panel.visible = show_rail and not _rail_collapsed
	if _rail_tab != null:
		_rail_tab.visible = show_rail and _rail_collapsed


# ---------------------------------------------------------------------------
# 小工具
# ---------------------------------------------------------------------------


func _panel_style(alpha: float) -> StyleBoxFlat:
	# 暖褐底 + 半透明：面板叠在场景上不再是一片死黑，铜色描边保持展馆气质。
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.128, 0.108, 0.082, alpha)
	style.border_color = Color(0.80, 0.65, 0.44, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _chapter_for_room(room_id: String) -> Dictionary:
	for chapter in _chapters:
		if chapter is Dictionary and String(chapter.get("room_id", "")) == room_id:
			return chapter
	return {}


static func _shorten(text: String) -> String:
	if text.length() <= RAIL_NAME_MAX:
		return text
	return text.substr(0, RAIL_NAME_MAX) + "…"
