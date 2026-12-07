extends Node3D
class_name MuseumStorySignage
## 展厅里的策展叙事装置：门厅前言墙 + 每厅入口的章节导言板。
##
## 只读 bundle 的 story 段：门厅放整场命题与章节目录，每个主题厅入口放一块
## 「第 N 厅 / 主题名 / 一句判断」的导言板。牌面一律端正挂在墙上（贴着墙面、
## 水平、朝厅内），位置从场馆的 room.entry 推：入口所在墙不挂，选离入口最近
## 的侧墙，避开所有门洞与展台正前方。换场馆只要有 entry 就能用。

const SIGNAGE_FONT: FontVariation = preload("res://ui/font_signage.tres")
const Materials = preload("res://scripts/materials.gd")

const PANEL_DEPTH := 0.06
const WALL_GAP := 0.012          # 板背与墙面的缝，避免和墙体重合出闪面
const WALL_FACE_OFFSET := 0.18   # 房间 bounds 到粉刷墙面：墙裙/踢脚占掉 18 cm
                                 #（场馆墙锚点也都落在离 bounds 0.18 m 处）
const CORNER_MARGIN := 0.45      # 板边到墙角的距离
const DOOR_HALF_WIDTH := 1.5     # 门洞按 3 m 宽计（含门套）
const WORLD_LAYER := 1
const TEXT_COLOR := Color(0.965, 0.933, 0.855, 1.0)
const MUTED_COLOR := Color(0.788, 0.706, 0.565, 1.0)
const THESIS_COLOR := Color(0.878, 0.831, 0.745, 1.0)

var _materials: Dictionary = {}
var _panels: Array[Dictionary] = []


func build(
	museum: Node3D,
	venue: Dictionary,
	story: Dictionary,
	occupied: Array,
	fallback_title: String = ""
) -> void:
	_panels.clear()
	_materials = Materials.get_library()
	if museum != null and museum.has_method("get_materials"):
		var library: Variant = museum.get_materials()
		if library is Dictionary and not (library as Dictionary).is_empty():
			_materials = library
	var chapters: Array = story.get("chapters", [])
	if chapters.is_empty():
		return
	var thesis := String(story.get("thesis", ""))
	var title := String(story.get("title", ""))
	if title.strip_edges().is_empty():
		title = fallback_title
	_build_foyer_wall(venue, title, thesis, chapters, occupied)
	for chapter in chapters:
		if chapter is Dictionary:
			_build_chapter_panel(venue, chapter, chapters.size(), occupied)


# ---------------------------------------------------------------------------
# 门厅：整场命题 + 章节目录
# ---------------------------------------------------------------------------


func _build_foyer_wall(
	venue: Dictionary,
	title: String,
	thesis: String,
	chapters: Array,
	occupied: Array
) -> void:
	var foyer := _room_by_role(venue, "foyer")
	if foyer.is_empty():
		return
	var floor_y := float(foyer.get("floor_y", 0.0))
	# 门厅东墙两盏壁灯之间只有 3.3 m 净空：前言墙做 2.9 m 宽正好挂在中间，
	# 灯不压板、板不压门洞。
	var width := 2.9
	var height := 2.35
	var bottom := 1.05
	# 门厅前言墙可以按场馆数据抬高：山门这类门厅前有展台，牌面下沿要高于
	# 台座顶面（1.1 m），否则观众从入口看过去下半截会被台座切掉。
	var anchor_raw: Variant = foyer.get("signage_anchor", {})
	if anchor_raw is Dictionary and (anchor_raw as Dictionary).has("bottom"):
		bottom = float((anchor_raw as Dictionary).get("bottom", bottom))
	# 不同馆的门厅净高差得远：博物馆 6.6 m，艺术画廊的压低玄关只有 3.0 m。
	# 板高按净高整块等比缩，字距与字号跟着同比例走，否则板会顶穿天花。
	var fit := 1.0
	var ceiling := float(foyer.get("ceiling_y", 0.0))
	if ceiling > 0.0:
		var avail := ceiling - 0.15
		if avail < bottom + height:
			fit = clampf(avail / (bottom + height), 0.55, 1.0)
			# 板与文字同比例缩，视觉密度才保持一致；只压高度会让板又宽又空。
			width *= fit
			height *= fit
			bottom *= fit
	var spot := _wall_spot(venue, foyer, width, occupied)
	if spot.is_empty():
		push_warning("前言墙找不到可挂的墙面：%s" % foyer.get("id", ""))
		return
	var node := _make_wall_panel(
		"FoyerThesisWall",
		Vector3(float(spot["x"]), floor_y, float(spot["z"])),
		float(spot["yaw"]),
		width,
		height,
		bottom,
		true,
		bool(spot.get("legs", false))
	)
	var center := bottom + height * 0.5
	# 板缩了，字距与字号必须同比例收，否则文字会溢出板面。
	var font_size := func(base: int) -> int:
		return maxi(11, int(round(float(base) * fit)))
	_label(node, "本 次 展 览   ·   T H E   E X H I B I T I O N", center + 0.94 * fit, font_size.call(20), 0.0019 * fit, MUTED_COLOR)
	_label(node, _wrap(title, 13), center + 0.60 * fit, font_size.call(50), 0.0032 * fit, TEXT_COLOR)
	_rule(node, center + 0.29 * fit, width * 0.42)
	_label(node, _wrap(thesis, 20), center - 0.02 * fit, font_size.call(28), 0.0026 * fit, THESIS_COLOR)
	var max_name := 0
	var max_room := 0
	for chapter in chapters:
		if chapter is Dictionary:
			max_name = maxi(max_name, String(chapter.get("name", "")).length())
			max_room = maxi(max_room, String(chapter.get("room_name", "")).length())
	var lines: Array[String] = []
	for index in chapters.size():
		var chapter: Dictionary = chapters[index]
		var name := String(chapter.get("name", ""))
		var room := String(chapter.get("room_name", ""))
		var pad := "　".repeat(maxi(0, max_name - name.length()))
		lines.append("%02d　%s%s　%s" % [
			int(chapter.get("index", index + 1)),
			name,
			pad,
			room,
		])
	var list_font: int = int(font_size.call(25 if chapters.size() <= 6 else 20))
	var list_pixel := (0.0025 if chapters.size() <= 6 else 0.0020) * fit
	# 目录按三列排（编号 / 主题 / 展厅）：左对齐 + 自己算块宽再居中，
	# 避免逐行居中导致长行往左跑、短行往右跑。
	var columns := 3 + max_name + max_room
	var em := float(list_font) * list_pixel
	var block := float(columns) * em
	var limit := width * 0.82
	if block > limit and block > 0.0:
		list_pixel *= limit / block
		em = float(list_font) * list_pixel
		block = limit
	var list := _label(node, "\n".join(lines), center - 0.40 * fit, list_font, list_pixel, TEXT_COLOR)
	list.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	list.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	list.position.x = block * 0.5
	var total := 0
	for chapter in chapters:
		if chapter is Dictionary:
			total += int(chapter.get("exhibit_count", 0))
	_label(
		node,
		"%d 个展厅  ·  %d 件展品  ·  按编号顺序参观" % [chapters.size(), total],
		center - 0.98 * fit,
		font_size.call(20),
		0.0021 * fit,
		MUTED_COLOR
	)
	_panels.append({"position": node.position, "room_id": String(foyer.get("id", ""))})


# ---------------------------------------------------------------------------
# 每厅：章节导言板
# ---------------------------------------------------------------------------


func _build_chapter_panel(
	venue: Dictionary,
	chapter: Dictionary,
	chapter_total: int,
	occupied: Array
) -> void:
	var room := _room_by_id(venue, String(chapter.get("room_id", "")))
	if room.is_empty():
		return
	# 门厅不再一律跳过：科技馆的环形门厅本身就是第 2 厅，前言墙占一段弧墙，
	# 本章节牌会沿弧墙找另一段空位（`_circle_wall_spot` 会避开已挂的牌）。
	# 纯门厅不会进入 chapters，因此 museum 一类不受影响。
	var width := 1.9
	var height := 1.3
	var bottom := 1.02
	var spot := _wall_spot(venue, room, width, occupied, "chapter")
	if spot.is_empty():
		push_warning("章节牌找不到可挂的墙面：%s" % chapter.get("room_id", ""))
		return
	# 章节牌可以按场馆数据抬高：展厅里台座顶面约 1.1 m，牌面下沿低于台座时
	# 从厅心看过去会被台座切掉下半截。抬高后仍然贴墙，只是高于展台。
	if spot.has("bottom") and float(spot.get("bottom", 0.0)) > 0.0:
		bottom = float(spot.get("bottom", bottom))
	var ceiling := float(room.get("ceiling_y", 0.0))
	if ceiling > 0.0:
		bottom = minf(bottom, maxf(1.02, ceiling - 0.15 - height))
	var node := _make_wall_panel(
		"ChapterPanel_%02d" % int(chapter.get("index", 0)),
		Vector3(float(spot["x"]), float(room.get("floor_y", 0.0)), float(spot["z"])),
		float(spot["yaw"]),
		width,
		height,
		bottom,
		true,
		bool(spot.get("legs", false))
	)
	var center := bottom + height * 0.5
	_label(node, "第 %d 厅  /  共 %d 厅" % [int(chapter.get("index", 1)), chapter_total], center + 0.5, 26, 0.0026, MUTED_COLOR)
	_label(node, _wrap(String(chapter.get("name", "")), 15), center + 0.2, 36, 0.0029, TEXT_COLOR)
	_rule(node, center - 0.03, width * 0.5)
	var thesis := _label(node, _wrap(String(chapter.get("thesis", "")), 24), center - 0.2, 22, 0.0024, THESIS_COLOR)
	thesis.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label(
		node,
		"本厅 %d 件展品  ·  展签编号 %d-01 起" % [int(chapter.get("exhibit_count", 0)), int(chapter.get("index", 1))],
		center - 0.56,
		19,
		0.0022,
		MUTED_COLOR
	)
	_panels.append({"position": node.position, "room_id": String(chapter.get("room_id", ""))})


# ---------------------------------------------------------------------------
# 挂墙落点：入口侧墙 → 沿墙搜一条空位
# ---------------------------------------------------------------------------


func _circle_wall_spot(room: Dictionary, width: float, occupied: Array) -> Dictionary:
	## 圆形厅（环形门厅、沉浸厅）没有四面直墙：把前言墙贴到弧墙内表面，
	## 从入口方向开始向两侧找角度，避开三处门洞与已摆展台。
	var circle: Dictionary = room.get("circle", {})
	var cx := float(circle.get("center_x", 0.0))
	var cz := float(circle.get("center_z", 0.0))
	var r_out := float(circle.get("radius_out", 0.0))
	if r_out <= 0.0:
		return {}
	var entry: Dictionary = room.get("entry", {})
	var point_raw: Array = entry.get("point", [])
	var entry_angle := 0.0
	if point_raw.size() == 3:
		entry_angle = atan2(float(point_raw[2]) - cz, float(point_raw[0]) - cx)
	# 门洞弧（弧度），与 venue.json 的 door_arcs 同口径
	var arcs: Array = []
	for arc in room.get("door_arcs", []):
		if arc is Dictionary:
			var center := deg_to_rad(float(arc.get("angle_deg", 0.0)))
			var half := deg_to_rad(float(arc.get("half_deg", 10.0)))
			arcs.append({"low": center - half, "high": center + half})
	var radius := r_out - 0.22
	# 从入口对面开始，左右交替试探；每 12° 一个候选
	var offsets: Array = [PI]
	for step in range(1, 16):
		offsets.append(PI + float(step) * deg_to_rad(12.0))
		offsets.append(PI - float(step) * deg_to_rad(12.0))
	for offset in offsets:
		var angle: float = entry_angle + float(offset)
		var blocked := false
		for arc in arcs:
			var size: float = float(arc["high"]) - float(arc["low"])
			if size <= 0.0:
				continue
			var delta: float = fposmod(angle - float(arc["low"]), TAU)
			if delta <= size + deg_to_rad(8.0):
				blocked = true
				break
		if blocked:
			continue
		var x := cx + cos(angle) * radius
		var z := cz + sin(angle) * radius
		var clash := false
		for item in occupied:
			var spot := Vector2.ZERO
			if item is Vector3:
				spot = Vector2((item as Vector3).x, (item as Vector3).z)
			elif item is Dictionary:
				spot = Vector2(float((item as Dictionary).get("x", 0.0)), float((item as Dictionary).get("z", 0.0)))
			else:
				continue
			if spot.distance_to(Vector2(x, z)) < width * 0.5 + 0.6:
				clash = true
				break
		if clash:
			continue
		if not _clear_of_panels(Vector2(x, z), String(room.get("id", ""))):
			continue
		# 板面朝圆心：局部 -Z 指向房间中心
		var yaw := rad_to_deg(atan2(-(cx - x), -(cz - z)))
		return {"x": x, "z": z, "yaw": yaw, "nx": 0.0, "nz": 0.0}
	return {}


func _wall_spot(
	venue: Dictionary,
	room: Dictionary,
	width: float,
	occupied: Array,
	want: String = "foyer"
) -> Dictionary:
	# 兼作门厅的展厅（现代馆中庭）：前言墙与本章节牌不能抢同一块墙，
	# 用 chapter_anchor 把章节牌引到另一段墙面。
	var anchor_key := "signage_anchor"
	if want == "chapter" and room.has("chapter_anchor"):
		anchor_key = "chapter_anchor"
	if room.has(anchor_key):
		# 场馆直接指定挂点：室外广场这类四周都是展台、没有一面"空墙"的房间，
		# 沿墙搜索永远被 `_exhibit_blocks` 判掉，交给数据钉死。
		var anchor: Dictionary = room.get(anchor_key, {})
		if anchor.has("x") and anchor.has("z"):
			return {
				"x": float(anchor.get("x", 0.0)),
				"z": float(anchor.get("z", 0.0)),
				"yaw": float(anchor.get("yaw", 0.0)),
				"nx": 0.0,
				"nz": 0.0,
				"legs": bool(anchor.get("legs", false)),
				"bottom": float(anchor.get("bottom", 0.0)),
			}
	if room.has("circle"):
		return _circle_wall_spot(room, width, occupied)
	var bounds := _bounds(room)
	if bounds.is_empty():
		return {}
	var entry: Dictionary = room.get("entry", {})
	var point_raw: Array = entry.get("point", [])
	var inward_raw: Array = entry.get("inward", [])
	if point_raw.size() != 3 or inward_raw.size() != 2:
		return {}
	var entry_point := Vector2(float(point_raw[0]), float(point_raw[2]))
	var inward := Vector2(float(inward_raw[0]), float(inward_raw[1])).normalized()
	var right := Vector2(-inward.y, inward.x)
	var entry_wall := _wall_of_point(entry_point, bounds)
	var doors := _door_zones(venue, bounds)
	var walls := _wall_list(bounds)
	var room_id := String(room.get("id", ""))
	var blockers := _wall_blockers(venue, room, doors)
	var spot := _search_wall(walls, entry_wall, false, entry_point, right, blockers, width, occupied, room_id)
	if spot.is_empty():
		# 极端小房间：允许挂到入口那面墙，仍然贴墙不落地。
		spot = _search_wall(walls, entry_wall, true, entry_point, right, blockers, width, occupied, room_id)
	if spot.is_empty():
		return {}
	# 落点从房间 bounds 推到粉刷墙面外：板背贴墙裙面，不埋进墙体。
	var push := WALL_FACE_OFFSET + PANEL_DEPTH * 0.5 + WALL_GAP
	spot["x"] = float(spot["x"]) + float(spot.get("nx", 0.0)) * push
	spot["z"] = float(spot["z"]) + float(spot.get("nz", 0.0)) * push
	return spot


func _search_wall(
	walls: Array,
	entry_wall: String,
	allow_entry: bool,
	entry_point: Vector2,
	right: Vector2,
	blockers: Array,
	width: float,
	occupied: Array,
	room_id: String
) -> Dictionary:
	var best := {}
	var best_score := INF
	var half := width * 0.5
	# 第一遍要求牌面前方没有展台，第二遍放宽（只保证不压门洞），
	# 保证任何房间都能挂出一块，而不是退回房间中央乱摆。
	for relax in 2:
		for wall in walls:
			var side := String(wall["side"])
			if not allow_entry and side == entry_wall:
				continue
			var low := float(wall["low"]) + half + CORNER_MARGIN
			var high := float(wall["high"]) - half - CORNER_MARGIN
			if high <= low:
				continue
			var wall_center := (float(wall["low"]) + float(wall["high"])) * 0.5
			var steps := maxi(1, int((high - low) / 0.4))
			var candidates: Array[float] = []
			for index in steps + 1:
				candidates.append(low + (high - low) * float(index) / float(steps))
			# 两个障碍物之间的中点单独试一次：壁灯这类小构件之间的空档
			# 未必落在 0.4 m 的采样格上，取中点才能正好居中。
			var gaps := _gap_midpoints(blockers, side, float(wall["low"]), float(wall["high"]))
			for value in gaps:
				candidates.append(clampf(value, low, high))
			for along in candidates:
				if _blocked_by(blockers, side, along, half):
					continue
				var x := along if String(wall["axis"]) == "x" else float(wall["fixed"])
				var z := float(wall["fixed"]) if String(wall["axis"]) == "x" else along
				var spot := Vector2(x, z)
				if relax == 0 and _exhibit_blocks(spot, wall["normal"], occupied):
					continue
				if not _clear_of_panels(spot, room_id):
					continue
				var score := spot.distance_to(entry_point) + absf(along - wall_center) * 0.25
				# 墙在观众的哪一侧，要看墙的“室外法线”（-normal），不是朝内的法线：
				# 西墙朝室内的法线指向东，但西墙在观众左手边。
				var facing: Vector2 = wall["normal"]
				var side_dir := -facing
				if side_dir.dot(right) > 0.5:
					score -= 0.9   # 章节牌：观众右手边优先
				elif side_dir.dot(right) < -0.5:
					score += 0.6
				else:
					score += 2.0   # 入口正对面/入口墙最后考虑
				if score < best_score:
					best_score = score
					best = {
						"x": x,
						"z": z,
						"yaw": float(wall["yaw"]),
						"nx": facing.x,
						"nz": facing.y,
					}
		if not best.is_empty():
			return best
	return best


func _wall_list(bounds: Dictionary) -> Array:
	var x_low := float(bounds["x_low"])
	var x_high := float(bounds["x_high"])
	var z_low := float(bounds["z_low"])
	var z_high := float(bounds["z_high"])
	return [
		{"side": "south", "axis": "x", "fixed": z_high, "low": x_low, "high": x_high,
			"normal": Vector2(0, -1), "yaw": 0.0},
		{"side": "north", "axis": "x", "fixed": z_low, "low": x_low, "high": x_high,
			"normal": Vector2(0, 1), "yaw": 180.0},
		{"side": "east", "axis": "z", "fixed": x_high, "low": z_low, "high": z_high,
			"normal": Vector2(-1, 0), "yaw": 90.0},
		{"side": "west", "axis": "z", "fixed": x_low, "low": z_low, "high": z_high,
			"normal": Vector2(1, 0), "yaw": -90.0},
	]


func _door_zones(venue: Dictionary, bounds: Dictionary) -> Array:
	## 门洞没有单独建模，用「每个房间的 entry 点」反推：entry 落在哪面墙上，
	## 那面墙就有一个门；这些点对所有贴合的房间都成立（门是共用的）。
	var zones: Array = []
	for other in venue.get("rooms", []):
		if not other is Dictionary:
			continue
		var entry: Dictionary = other.get("entry", {})
		var raw: Array = entry.get("point", [])
		if raw.size() != 3:
			continue
		var point := Vector2(float(raw[0]), float(raw[2]))
		var side := _wall_of_point(point, bounds)
		if side.is_empty():
			continue
		zones.append({
			"side": side,
			"along": point.x if side == "south" or side == "north" else point.y,
		})
	return zones


func _blocked_by(blockers: Array, side: String, along: float, half: float) -> bool:
	## 门洞与壁灯都按「中心 + 半宽 + 一点余量」让位，保证牌面不压构件。
	for blocker in blockers:
		if String(blocker.get("side", "")) != side:
			continue
		var clearance := half + float(blocker.get("half", 0.0)) + float(blocker.get("pad", 0.0))
		if absf(float(blocker.get("along", 0.0)) - along) < clearance:
			return true
	return false


func _gap_midpoints(blockers: Array, side: String, wall_low: float, wall_high: float) -> Array[float]:
	var stops: Array[float] = [wall_low, wall_high]
	for blocker in blockers:
		if String(blocker.get("side", "")) != side:
			continue
		stops.append(float(blocker.get("along", 0.0)))
	stops.sort()
	var out: Array[float] = []
	for index in stops.size() - 1:
		out.append((stops[index] + stops[index + 1]) * 0.5)
	return out


func _wall_blockers(venue: Dictionary, room: Dictionary, doors: Array) -> Array:
	## 门洞 + venue.json 里登记的墙面构件（壁灯、消火栓……）。
	var blockers: Array = []
	for door in doors:
		blockers.append({
			"side": door.get("side", ""),
			"along": door.get("along", 0.0),
			"half": DOOR_HALF_WIDTH,
			"pad": 0.25,
		})
	var room_id := String(room.get("id", ""))
	for item in venue.get("wall_obstacles", []):
		if not item is Dictionary:
			continue
		if String(item.get("room", "")) != room_id:
			continue
		blockers.append({
			"side": String(item.get("side", "")),
			"along": float(item.get("along", 0.0)),
			"half": float(item.get("half", 0.12)),
			"pad": 0.02,
		})
	return blockers


func _exhibit_blocks(spot: Vector2, normal: Vector2, occupied: Array) -> bool:
	## 牌面正前方 2.4 m 内若有展台，牌会被挡——换一个沿墙位置。
	for item in occupied:
		var point := Vector2.ZERO
		if item is Vector3:
			point = Vector2(item.x, item.z)
		elif item is Array and (item as Array).size() >= 2:
			point = Vector2(float(item[0]), float(item[1]))
		else:
			continue
		var offset := point - spot
		if offset.length() > 2.4:
			continue
		if offset.dot(normal) < 0.2:
			continue
		# 牌面比落点再向室内推 0.22 m（贴墙裙），展台间距按推完的位置算。
		if offset.length() < 2.35:
			return true
	return false


func _clear_of_panels(spot: Vector2, room_id: String) -> bool:
	for panel in _panels:
		if String(panel.get("room_id", "")) != room_id:
			continue
		var other: Vector3 = panel.get("position", Vector3.ZERO)
		if spot.distance_to(Vector2(other.x, other.z)) < 3.2:
			return false
	return true


func _wall_of_point(point: Vector2, bounds: Dictionary) -> String:
	var x_low := float(bounds["x_low"])
	var x_high := float(bounds["x_high"])
	var z_low := float(bounds["z_low"])
	var z_high := float(bounds["z_high"])
	var best := ""
	var best_distance := 0.9
	if point.x >= x_low - 0.9 and point.x <= x_high + 0.9:
		var dz_high := absf(point.y - z_high)
		if dz_high < best_distance:
			best_distance = dz_high
			best = "south"
		var dz_low := absf(point.y - z_low)
		if dz_low < best_distance:
			best_distance = dz_low
			best = "north"
	if point.y >= z_low - 0.9 and point.y <= z_high + 0.9:
		var dx_high := absf(point.x - x_high)
		if dx_high < best_distance:
			best_distance = dx_high
			best = "east"
		var dx_low := absf(point.x - x_low)
		if dx_low < best_distance:
			best_distance = dx_low
			best = "west"
	return best


func _bounds(room: Dictionary) -> Dictionary:
	var raw: Array = room.get("bounds", [])
	if raw.size() != 4:
		return {}
	return {
		"x_low": minf(float(raw[0]), float(raw[2])),
		"x_high": maxf(float(raw[0]), float(raw[2])),
		"z_low": minf(float(raw[1]), float(raw[3])),
		"z_high": maxf(float(raw[1]), float(raw[3])),
	}


# ---------------------------------------------------------------------------
# 通用几何
# ---------------------------------------------------------------------------


func _make_wall_panel(
	node_name: String,
	position: Vector3,
	yaw_degrees: float,
	width: float,
	height: float,
	bottom: float,
	collision: bool,
	stand_alone: bool = false
) -> Node3D:
	## 挂墙板：背面贴墙（留 12 mm 缝），无地支腿，上下各一道铜压条。
	## stand_alone：室外广场这类没有墙的空间，板子自带两根铜柱和石质基座，
	## 立在铺装上，不靠墙也不悬空。
	var node := Node3D.new()
	node.name = node_name
	node.position = position
	node.rotation_degrees = Vector3(0.0, yaw_degrees, 0.0)
	add_child(node)
	var center := bottom + height * 0.5
	_box(node, Vector3(width, height, PANEL_DEPTH), Vector3(0, center, 0), "display_wall")
	_box(node, Vector3(width + 0.05, 0.03, PANEL_DEPTH + 0.03), Vector3(0, bottom - 0.015, 0), "brass_dark")
	_box(node, Vector3(width + 0.05, 0.03, PANEL_DEPTH + 0.03), Vector3(0, bottom + height + 0.015, 0), "brass_dark")
	# 顶部洗墙灯条：墙面背光时牌面也读得清。
	_box(node, Vector3(width * 0.86, 0.012, 0.05), Vector3(0, bottom + height + 0.06, -0.07), "emissive_soft")
	if stand_alone:
		for side: float in [-1.0, 1.0]:
			_box(node, Vector3(0.06, bottom, 0.06), Vector3(side * width * 0.42, bottom * 0.5, 0), "brass_dark")
			_box(node, Vector3(0.14, 0.02, 0.14), Vector3(side * width * 0.42, 0.05, 0), "brass_dark")
		_box(node, Vector3(width + 0.22, 0.06, 0.34), Vector3(0, 0.03, 0), "stone_dark")
	if collision:
		var body := StaticBody3D.new()
		body.name = "SignageCollision"
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(width, height, PANEL_DEPTH + 0.02)
		shape.shape = box_shape
		shape.position = Vector3(0, center, 0)
		body.add_child(shape)
		node.add_child(body)
	return node


func _box(parent: Node3D, size: Vector3, position: Vector3, material_key: String) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = "story_box"
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = _materials.get(material_key, _materials.get("display_wall"))
	instance.position = position
	parent.add_child(instance)
	return instance


func _rule(parent: Node3D, y: float, width: float) -> void:
	_box(parent, Vector3(width, 0.012, 0.008), Vector3(0, y, -PANEL_DEPTH * 0.5 - 0.004), "brass")


func _label(
	parent: Node3D,
	text: String,
	y: float,
	font_size: int,
	pixel_size: float,
	color: Color
) -> Label3D:
	var label := Label3D.new()
	label.name = "story_label"
	label.text = text
	label.font = SIGNAGE_FONT
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	# 牌面本身就是深色的，亮字不需要深描边：18–26px 的小字在远处，描边会把
	# 笔画吃掉，整行变成一团暗灰（实测峰值亮度只剩 40/255）。干脆不描边。
	label.outline_size = 0
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector3(0, y, -PANEL_DEPTH * 0.5 - 0.014)
	label.rotation.y = PI
	label.double_sided = false
	label.shaded = false
	label.no_depth_test = false
	label.render_priority = 2
	parent.add_child(label)
	return label


static func _wrap(text: String, max_chars: int) -> String:
	if text.is_empty() or max_chars <= 0:
		return text
	var lines: Array[String] = []
	for paragraph in text.split("\n"):
		var current := ""
		for index in paragraph.length():
			current += paragraph.substr(index, 1)
			if current.length() >= max_chars:
				lines.append(current)
				current = ""
		if not current.is_empty():
			lines.append(current)
	return "\n".join(lines)


static func _room_by_role(venue: Dictionary, role: String) -> Dictionary:
	for room in venue.get("rooms", []):
		if room is Dictionary and String((room as Dictionary).get("role", "")) == role:
			return room
	return {}


static func _room_by_id(venue: Dictionary, room_id: String) -> Dictionary:
	for room in venue.get("rooms", []):
		if room is Dictionary and String((room as Dictionary).get("id", "")) == room_id:
			return room
	return {}
