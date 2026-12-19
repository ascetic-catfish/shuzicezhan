extends Control
class_name MuseumStoryMinimap
## 左上角简略小地图：画出展厅平面、观众当前位置与朝向、引导目标厅。
##
## 两套光点各管一件事：
## - 绿点：凡是有展品的厅，厅中心一颗绿点表示"还没看过"；本厅任意展品打开
##   过一次，绿点即消失。全部看完后地图上不再有绿点。
## - 金点：只指"按顺序第一个还没看过的厅"的门口（entry 点），在该厅看过
##   展品后才跳到下一厅门口；观众位置到金点画一条流动的金色虚线。
## 数据来自场馆 room bounds + story chapters，不依赖具体场馆；换场馆只要有
## 房间矩形就能用。只画观众所在楼层，另一层留淡影并用 1F/2F 标出。

const SIGN_FONT: FontVariation = preload("res://ui/font_signage.tres")

const BG := Color(0.128, 0.108, 0.082, 0.84)
const BORDER := Color(0.80, 0.65, 0.44, 0.45)
const TEXT := Color(0.945, 0.906, 0.820, 1.0)
const MUTED := Color(0.72, 0.66, 0.56, 1.0)
const BRASS := Color(0.88, 0.70, 0.44, 1.0)
const ROOM_FILL := Color(0.74, 0.66, 0.52, 0.16)
const ROOM_LINE := Color(0.74, 0.66, 0.52, 0.38)
const ROOM_TARGET_FILL := Color(0.88, 0.68, 0.40, 0.22)
const ROOM_TARGET_LINE := Color(0.95, 0.78, 0.50, 0.95)
const ROOM_HERE_FILL := Color(0.78, 0.70, 0.56, 0.24)
const OTHER_FILL := Color(0.50, 0.46, 0.40, 0.04)
const OTHER_LINE := Color(0.55, 0.50, 0.44, 0.14)
const GREEN := Color(0.36, 0.86, 0.46, 1.0)
const GREEN_DIM := Color(0.36, 0.86, 0.46, 0.30)
const GOLD := Color(0.98, 0.80, 0.42, 1.0)
const GOLD_LINE := Color(0.95, 0.78, 0.45, 0.85)
# 展品框选导航：红点 + 红色虚线，与金色厅门导航共存，各指各的目标。
const RED := Color(0.94, 0.30, 0.26, 1.0)
const RED_LINE := Color(0.94, 0.33, 0.28, 0.85)

const HEADER_H := 27.0
const FOOTER_H := 27.0
const PAD := 12.0

var _rooms: Array[Dictionary] = []
var _chapter_order: Dictionary = {}
var _chapter_has_exhibits: Dictionary = {}
var _viewed: Dictionary = {}
var _has_map := false
var _world := Rect2()
var _origin := Vector2.ZERO
var _scale := 1.0
var _map_rect := Rect2()

var _player := Vector3.ZERO
var _forward := Vector3(0.0, 0.0, -1.0)
var _room_id := ""
var _next_room := ""
var _next_name := ""
var _next_point := Vector3.ZERO
var _next_distance := 0.0
var _next_other_floor := false
var _next_is_current := false
var _floor := 0

var _exhibit_point := Vector3.ZERO
var _exhibit_label := ""
var _has_exhibit := false


func set_venue(venue: Dictionary) -> void:
	_rooms.clear()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for raw in venue.get("rooms", []):
		if not raw is Dictionary:
			continue
		var room: Dictionary = raw
		var bounds: Array = room.get("bounds", [])
		if bounds.size() != 4:
			continue
		var x1 := minf(float(bounds[0]), float(bounds[2]))
		var x2 := maxf(float(bounds[0]), float(bounds[2]))
		var z1 := minf(float(bounds[1]), float(bounds[3]))
		var z2 := maxf(float(bounds[1]), float(bounds[3]))
		_rooms.append({
			"id": String(room.get("id", "")),
			"name": String(room.get("name", "")),
			"role": String(room.get("role", "gallery")),
			"floor": 1 if float(room.get("floor_y", 0.0)) >= 3.3 else 0,
			"rect": Rect2(x1, z1, x2 - x1, z2 - z1),
		})
		low.x = minf(low.x, x1)
		low.y = minf(low.y, z1)
		high.x = maxf(high.x, x2)
		high.y = maxf(high.y, z2)
	if _rooms.is_empty():
		_has_map = false
		return
	_world = Rect2(low, high - low)
	_has_map = true
	queue_redraw()


func set_chapters(chapters: Array) -> void:
	_chapter_order.clear()
	_chapter_has_exhibits.clear()
	for index in chapters.size():
		var chapter: Dictionary = chapters[index]
		if chapter is Dictionary:
			var room_id := String(chapter.get("room_id", ""))
			_chapter_order[room_id] = index + 1
			_chapter_has_exhibits[room_id] = int(chapter.get("exhibit_count", 0)) > 0
	queue_redraw()


## 观众打开某厅任一展品后由 story_overlay 转发：该厅绿点消失。
func mark_room_viewed(room_id: String) -> void:
	if room_id.is_empty() or _viewed.has(room_id):
		return
	_viewed[room_id] = true
	if visible:
		queue_redraw()


## 清单里框选了一件展品：地图上落一枚红点并从观众位置引红色虚线。
func set_exhibit_marker(point: Vector3, label: String) -> void:
	_exhibit_point = point
	_exhibit_label = label
	_has_exhibit = true
	if visible:
		queue_redraw()


## 取消框选或到站：红点与红色虚线一起消失，金色导航不受影响。
func clear_exhibit_marker() -> void:
	if not _has_exhibit:
		return
	_has_exhibit = false
	if visible:
		queue_redraw()


## 新展览或重新开始参观：清空全部进度光点。
func reset_progress() -> void:
	_viewed.clear()
	if visible:
		queue_redraw()


func set_state(
	player_position: Vector3,
	forward: Vector3,
	room_id: String,
	next_room: String,
	next_name: String,
	next_point: Vector3,
	next_distance: float,
	next_other_floor: bool,
	next_is_current: bool = false
) -> void:
	_player = player_position
	_forward = forward
	_room_id = room_id
	_next_room = next_room
	_next_name = next_name
	_next_point = next_point
	_next_distance = next_distance
	_next_other_floor = next_other_floor
	_next_is_current = next_is_current
	_floor = 1 if player_position.y >= 3.3 else 0
	if visible:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG, true)
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), BORDER, false, 1.0)
	if not _has_map:
		return
	_map_rect = Rect2(PAD, HEADER_H, size.x - PAD * 2.0, size.y - HEADER_H - FOOTER_H)
	_scale = minf(_map_rect.size.x / maxf(_world.size.x, 0.1), _map_rect.size.y / maxf(_world.size.y, 0.1))
	var content := Vector2(_world.size.x * _scale, _world.size.y * _scale)
	_origin = _map_rect.position + (_map_rect.size - content) * 0.5

	_draw_header()
	# 另一层先画淡影，本层压在后面，层次一眼能分开。
	for pass_floor in [1 - _floor, _floor]:
		var active: bool = pass_floor == _floor
		for room in _rooms:
			if int(room.get("floor", 0)) != pass_floor:
				continue
			_draw_room(room, active)
		_draw_green_dots(pass_floor, active)
	_draw_target()
	_draw_exhibit_target()
	_draw_player()
	_draw_footer()


func _draw_header() -> void:
	draw_string(
		SIGN_FONT, Vector2(PAD, 18), "展 厅 位 置",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED
	)
	# 右端 40 px（局部 170–210）留给 story_overlay 的"收起"按钮，楼层号左移让位。
	draw_string(
		SIGN_FONT, Vector2(size.x - PAD - 28.0 - 50.0, 18), "%dF" % (_floor + 1),
		HORIZONTAL_ALIGNMENT_RIGHT, 28, 11, BRASS
	)


func _draw_room(room: Dictionary, active_floor: bool) -> void:
	var rect_world: Rect2 = room.get("rect", Rect2())
	var top_left := _to_map(rect_world.position)
	var rect := Rect2(top_left, rect_world.size * _scale)
	var id := String(room.get("id", ""))
	var is_target := not _next_room.is_empty() and id == _next_room
	var is_here := id == _room_id
	if not active_floor:
		draw_rect(rect, OTHER_FILL, true)
		draw_rect(rect, OTHER_LINE, false, 1.0)
		if is_target and not _next_is_current:
			# 目标厅在另一层：阴影层上也描一圈黄铜边，配合页脚“上/下二层”。
			draw_rect(rect, Color(0.95, 0.78, 0.50, 0.45), false, 1.4)
		return
	var fill := ROOM_TARGET_FILL if is_target else (ROOM_HERE_FILL if is_here else ROOM_FILL)
	var line := ROOM_TARGET_LINE if is_target else ROOM_LINE
	var line_w := 1.6 if is_target else 1.0
	draw_rect(rect, fill, true)
	draw_rect(rect, line, false, line_w)
	if rect.size.x < 26.0 or rect.size.y < 12.0:
		return
	var label := _short_name(String(room.get("name", "")))
	if _chapter_order.has(id):
		label = "%d·%s" % [int(_chapter_order[id]), label]
	var color := BRASS if is_target else (Color(0.86, 0.81, 0.72, 1.0) if is_here else MUTED)
	var label_y := rect.get_center().y + 3.5
	if is_here or (_chapter_has_exhibits.get(id, false) and not _viewed.has(id)):
		# 观众点或未看绿点压在厅名上，厅名挪到房间上沿。
		label_y = rect.position.y + 12.5
	draw_string(
		SIGN_FONT, Vector2(rect.position.x, label_y), label,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 10, color
	)


## 未看厅的绿点：有展品的厅中心一颗，看过即灭。另一层画淡影提醒还有未看厅。
func _draw_green_dots(floor_index: int, active_floor: bool) -> void:
	for room in _rooms:
		var id := String(room.get("id", ""))
		if int(room.get("floor", 0)) != floor_index:
			continue
		if not _chapter_order.has(id) or not bool(_chapter_has_exhibits.get(id, false)):
			continue
		if _viewed.has(id):
			continue
		var rect_world: Rect2 = room.get("rect", Rect2())
		var center := _to_map(rect_world.get_center())
		var tint := GREEN if active_floor else GREEN_DIM
		draw_circle(center, 4.4, Color(0.03, 0.09, 0.05, 0.80))
		draw_circle(center, 2.6, tint)
		if active_floor:
			var pulse := 4.2 + sin(Time.get_ticks_msec() * 0.003) * 1.0
			draw_arc(center, pulse, 0.0, TAU, 24, Color(0.36, 0.86, 0.46, 0.35), 1.0)


func _draw_target() -> void:
	if _next_room.is_empty() or _next_other_floor:
		# 目标在另一层时不落点，只在页脚说明“上/下二层”。
		return
	var spot := _to_map(Vector2(_next_point.x, _next_point.z))
	var pulse := 5.5 + sin(Time.get_ticks_msec() * 0.004) * 1.4
	draw_arc(spot, pulse + 2.0, 0.0, TAU, 28, Color(0.95, 0.80, 0.50, 0.50), 1.4)
	draw_circle(spot, 5.0, Color(0.05, 0.045, 0.035, 0.85))
	draw_circle(spot, 3.0, GOLD)
	var from := _to_map(Vector2(_player.x, _player.z))
	if from.distance_to(spot) > 16.0:
		# 金色虚线：朝金点方向流动，指路不挡图。
		_draw_dashed_line(from, spot, GOLD_LINE, 1.6, 6.0, 4.0)


## 展品框选导航：红色脉冲点标出展品位置，观众到它画一条红色虚线；
## 与金色厅门导航同时绘制，虚线节奏错开，互不遮挡。
func _draw_exhibit_target() -> void:
	if not _has_exhibit:
		return
	var spot := _to_map(Vector2(_exhibit_point.x, _exhibit_point.z))
	var pulse := 6.0 + sin(Time.get_ticks_msec() * 0.005) * 1.4
	draw_arc(spot, pulse + 2.0, 0.0, TAU, 28, Color(0.94, 0.33, 0.28, 0.45), 1.2)
	draw_circle(spot, 5.0, Color(0.07, 0.02, 0.02, 0.88))
	draw_circle(spot, 2.8, RED)
	if not _exhibit_label.is_empty():
		var label_y := spot.y + 18.0
		draw_string(
			SIGN_FONT, Vector2(spot.x - 40.0, label_y), _shorten(_exhibit_label, 8),
			HORIZONTAL_ALIGNMENT_CENTER, 80.0, 9, Color(0.96, 0.52, 0.46, 0.95)
		)
	var from := _to_map(Vector2(_player.x, _player.z))
	if from.distance_to(spot) > 16.0:
		_draw_dashed_line(from, spot, RED_LINE, 1.3, 5.0, 4.0)


func _draw_dashed_line(from: Vector2, to: Vector2, color: Color, width: float, dash: float, gap: float) -> void:
	var total := from.distance_to(to)
	if total <= 0.0:
		return
	var dir := (to - from) / total
	var period := dash + gap
	var offset := fmod(Time.get_ticks_msec() * 0.02, period)
	var walked := -period + offset
	while walked < total:
		var seg_start := maxf(walked, 0.0)
		var seg_end := minf(walked + dash, total)
		if seg_end > seg_start:
			draw_line(from + dir * seg_start, from + dir * seg_end, color, width)
		walked += period


func _draw_player() -> void:
	var spot := _to_map(Vector2(_player.x, _player.z))
	draw_circle(spot, 5.5, Color(0.05, 0.045, 0.035, 0.85))
	draw_circle(spot, 3.0, Color(0.97, 0.90, 0.72, 1.0))
	var dir := Vector2(_forward.x, _forward.z)
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(
		PackedVector2Array([
			spot + dir * 9.5,
			spot + dir * 1.0 + side * 3.6,
			spot + dir * 1.0 - side * 3.6,
		]),
		Color(0.97, 0.86, 0.62, 0.95)
	)


func _draw_footer() -> void:
	var baseline := size.y - 10.0
	var text := ""
	var color := MUTED
	if _next_room.is_empty():
		text = "本展最后一厅  ·  可自由回看"
	elif _next_is_current:
		text = "本厅 · %s · 先看本厅展品" % _shorten(_next_name, 7)
		color = BRASS
	elif _next_other_floor:
		text = "下一站 · %s  ·  需上二层" % _shorten(_next_name, 7)
		color = BRASS
	else:
		text = "下一站 · %s · %d m" % [_shorten(_next_name, 7), maxi(0, roundi(_next_distance))]
		color = BRASS
	draw_string(
		SIGN_FONT, Vector2(PAD, baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, 10, color
	)


static func _shorten(text: String, limit: int) -> String:
	if text.length() <= limit:
		return text
	return text.substr(0, limit) + "…"


func _to_map(point: Vector2) -> Vector2:
	return _origin + (point - _world.position) * _scale


static func _short_name(name: String) -> String:
	var short := name.replace("入口", "").replace("展厅", "").replace("大厅", "厅")
	if short.length() <= 1 and name.length() >= 2:
		short = name.substr(0, 2)
	return short if not short.is_empty() else name
