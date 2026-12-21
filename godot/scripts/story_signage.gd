extends Node3D
class_name MuseumStorySignage
## 展厅里的策展叙事装置：门厅前言墙 + 每厅入口的章节导言板。
##
## 只读 bundle 的 story 段：门厅放整场命题与章节目录，每个主题厅放一块
## 「第 N 厅 / 主题名 / 一句判断」的导言板。牌面一律端正挂在墙上（贴着墙面、
## 水平、朝厅内），位置由 venue.json 的固定挂点决定：
##   * 门厅前言墙读 rooms[].signage_anchor；
##   * 每厅章节牌读 rooms[].chapter_anchor。
## 挂点坐标必须落在墙体内表面向厅内退 PANEL_DEPTH/2 + WALL_GAP 处。
## 每个厅还可用 chapter_style / signage_style 声明自己的牌面设计（形制、
## 边框、配色、装饰件、尺寸），由本脚本程序化生成——同一馆内每厅形制与
## 配色都不重复。牌面所有装饰件均与牌体/墙面相接，不悬空。

const SIGNAGE_FONT: FontVariation = preload("res://ui/font_signage.tres")
const Materials = preload("res://scripts/materials.gd")

const PANEL_DEPTH := 0.06
const WALL_GAP := 0.012
const WALL_FACE_OFFSET := 0.18
const CORNER_MARGIN := 0.45
const DOOR_HALF_WIDTH := 1.5
const WORLD_LAYER := 1
const TEXT_COLOR := Color(0.965, 0.933, 0.855, 1.0)
const MUTED_COLOR := Color(0.788, 0.706, 0.565, 1.0)
const THESIS_COLOR := Color(0.878, 0.831, 0.745, 1.0)

var _materials: Dictionary = {}
var _panel_material_cache: Dictionary = {}
var _panels: Array[Dictionary] = []


func build(
	museum: Node3D,
	venue: Dictionary,
	story: Dictionary,
	occupied: Array,
	fallback_title: String = ""
) -> void:
	_panels.clear()
	_panel_material_cache.clear()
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
	var style: Dictionary = _style_of(foyer, "signage_style")
	var width := float(style.get("width", 2.9))
	var height := float(style.get("height", 2.35))
	var bottom := float(style.get("bottom", 1.05))
	var anchor_raw: Variant = foyer.get("signage_anchor", {})
	if anchor_raw is Dictionary:
		var anchor: Dictionary = anchor_raw
		if anchor.has("bottom"):
			bottom = float(anchor.get("bottom", bottom))
		if anchor.has("width"):
			width = maxf(1.6, float(anchor.get("width", width)))
		if anchor.has("height"):
			height = maxf(0.8, float(anchor.get("height", height)))
	# 不同馆的门厅净高差得远：博物馆 6.6 m，艺术画廊的压低玄关只有 3.0 m。
	# 板高按净高整块等比缩，字距与字号跟着同比例走，否则板会顶穿天花。
	var fit := 1.0
	var ceiling := float(foyer.get("ceiling_y", 0.0))
	if ceiling > 0.0:
		var avail := ceiling - 0.15
		if avail < bottom + height:
			fit = clampf(avail / (bottom + height), 0.55, 1.0)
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
		style,
		true,
		bool(spot.get("legs", false))
	)
	var palette := _palette(style)
	var center := bottom + height * 0.5
	if width / height >= 1.9:
		_fill_wide_foyer_panel(node, center, title, thesis, chapters, width, height, fit, palette)
	else:
		_fill_portrait_foyer_panel(node, center, title, thesis, chapters, width, height, fit, palette)
	_panels.append({"position": node.position, "room_id": String(foyer.get("id", ""))})


## 竖版前言墙（默认 2.9 × 2.35 m）：眉题 / 标题 / 分隔线 / 命题 / 章节目录 / 页脚
func _fill_portrait_foyer_panel(
	node: Node3D, center: float, title: String, thesis: String, chapters: Array,
	width: float, height: float, fit: float, palette: Dictionary
) -> void:
	var font_size := func(base: int) -> int:
		return maxi(11, int(round(float(base) * fit)))
	_label(node, "本 次 展 览   ·   T H E   E X H I B I T I O N", center + 0.94 * fit, font_size.call(20), 0.0019 * fit, palette["muted"])
	_label(node, _wrap(title, 13), center + 0.60 * fit, font_size.call(50), 0.0032 * fit, palette["text"])
	_rule(node, center + 0.29 * fit, width * 0.42, 0.0, palette["accent_mat"] as Material)
	_label(node, _wrap(thesis, 20), center - 0.02 * fit, font_size.call(28), 0.0026 * fit, palette["thesis"])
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
	var columns := 3 + max_name + max_room
	var em := float(list_font) * list_pixel
	var block := float(columns) * em
	var limit := width * 0.82
	if block > limit and block > 0.0:
		list_pixel *= limit / block
		em = float(list_font) * list_pixel
		block = limit
	var list := _label(node, "\n".join(lines), center - 0.40 * fit, list_font, list_pixel, palette["text"])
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
		palette["muted"]
	)


## 横幅前言墙（宽高比 ≥ 1.9，如中式馆 4.2 × 1.44 m）：左栏眉题 / 标题 / 分隔线 /
## 命题，右栏章节目录 + 页脚，中间一道细铜线分隔。
func _fill_wide_foyer_panel(
	node: Node3D, center: float, title: String, thesis: String, chapters: Array,
	width: float, height: float, fit: float, palette: Dictionary
) -> void:
	var k := clampf(height / 1.44, 0.6, 1.25) * fit
	var margin := 0.24 * k
	var inner_left := -width * 0.5 + margin
	var inner_right := width * 0.5 - margin
	var usable := inner_right - inner_left
	var left_w := usable * 0.60
	var col_gap := 0.34 * k
	var right_w := usable - left_w - col_gap
	var left_cx := inner_right - left_w * 0.5
	var right_cx := inner_left + right_w * 0.5
	var divider_x := inner_right - left_w - col_gap * 0.5
	var face_z := -PANEL_DEPTH * 0.5 - 0.004
	var fs_small := maxi(11, int(round(18.0 * k)))
	var eyebrow := _label(node, "本 次 展 览   ·   T H E   E X H I B I T I O N",
		center + 0.47 * k, fs_small, 0.0021 * k, palette["muted"])
	eyebrow.position.x = left_cx
	var title_font := maxi(22, int(round(52.0 * k)))
	var title_pixel := 0.0030 * k
	var title_span := float(title.length()) * float(title_font) * title_pixel
	var title_limit := left_w * 0.97
	if title_span > title_limit and title_span > 0.0:
		title_pixel *= title_limit / title_span
	var title_label := _label(node, title, center + 0.20 * k, title_font, title_pixel, palette["text"])
	title_label.position.x = left_cx
	_rule(node, center - 0.09 * k, minf(left_w * 0.52, 1.25 * k), left_cx, palette["accent_mat"] as Material)
	var thesis_label := _label(node, _wrap(thesis, 22), center - 0.37 * k,
		maxi(14, int(round(25.0 * k))), 0.0022 * k, palette["thesis"])
	thesis_label.position.x = left_cx
	_box(node, Vector3(0.012, height * 0.72, 0.008), Vector3(divider_x, center, face_z), palette["frame_mat"] as Material, "sign_divider")
	var list_heading := _label(node, "章 节 目 录   ·   C H A P T E R S",
		center + 0.47 * k, maxi(10, int(round(16.0 * k))), 0.0020 * k, palette["muted"])
	list_heading.position.x = right_cx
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
	var many := chapters.size() > 6
	var list_font := maxi(14, int(round((22.0 if many else 27.0) * k)))
	var list_pixel := (0.0019 if many else 0.0024) * k
	var columns := 3 + max_name + max_room
	var em := float(list_font) * list_pixel
	var block := float(columns) * em
	var limit := right_w * 0.97
	if block > limit and block > 0.0:
		list_pixel *= limit / block
		em = float(list_font) * list_pixel
		block = limit
	var list := _label(node, "\n".join(lines), center + 0.305 * k, list_font, list_pixel, palette["text"])
	list.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	list.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	list.position.x = right_cx + block * 0.5
	_rule(node, center - 0.19 * k, right_w * 0.46, right_cx, palette["accent_mat"] as Material)
	var total := 0
	for chapter in chapters:
		if chapter is Dictionary:
			total += int(chapter.get("exhibit_count", 0))
	var footer := _label(
		node,
		"%d 个展厅  ·  %d 件展品  ·  按编号顺序参观" % [chapters.size(), total],
		center - 0.39 * k,
		fs_small,
		0.0021 * k,
		palette["muted"]
	)
	footer.position.x = right_cx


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
	var style: Dictionary = _style_of(room, "chapter_style")
	var width := float(style.get("width", 1.9))
	var height := float(style.get("height", 1.3))
	var bottom := float(style.get("bottom", 1.02))
	var spot := _wall_spot(venue, room, width, occupied, "chapter")
	if spot.is_empty():
		push_warning("章节牌找不到可挂的墙面：%s" % chapter.get("room_id", ""))
		return
	if spot.has("width") and float(spot.get("width", 0.0)) > 0.0:
		width = float(spot.get("width", width))
	if spot.has("height") and float(spot.get("height", 0.0)) > 0.0:
		height = float(spot.get("height", height))
	if spot.has("bottom") and float(spot.get("bottom", 0.0)) > 0.0:
		bottom = float(spot.get("bottom", bottom))
	var ceiling := float(room.get("ceiling_y", 0.0))
	if ceiling > 0.0:
		bottom = minf(bottom, maxf(0.5, ceiling - 0.15 - height))
	var node := _make_wall_panel(
		"ChapterPanel_%02d" % int(chapter.get("index", 0)),
		Vector3(float(spot["x"]), float(room.get("floor_y", 0.0)), float(spot["z"])),
		float(spot["yaw"]),
		width,
		height,
		bottom,
		style,
		true,
		bool(spot.get("legs", false))
	)
	var palette := _palette(style)
	var center := bottom + height * 0.5
	var k := clampf(minf(width / 1.9, height / 1.3) * 1.08, 0.80, 1.20)
	var eyebrow := _label(node, "第 %d 厅  /  共 %d 厅" % [int(chapter.get("index", 1)), chapter_total],
		center + height * 0.36, maxi(15, int(round(26.0 * k))), 0.0026 * k, palette["muted"])
	eyebrow.name = "sign_eyebrow"
	var title_text := String(chapter.get("name", ""))
	var title_font := maxi(20, int(round(40.0 * k)))
	var title_pixel := 0.0029 * k
	var wrapped := _wrap(title_text, 15 if width < 1.75 else 17)
	var longest := 1
	for line in wrapped.split("\n"):
		longest = maxi(longest, String(line).length())
	var span := float(longest) * float(title_font) * title_pixel
	if span > width * 0.86 and span > 0.0:
		title_pixel *= width * 0.86 / span
	var title_label := _label(node, wrapped, center + height * 0.15, title_font, title_pixel, palette["text"])
	title_label.name = "sign_title"
	_rule(node, center - height * 0.01, width * 0.42, 0.0, palette["accent_mat"] as Material)
	var thesis := _label(node, _wrap(String(chapter.get("thesis", "")), 24), center - height * 0.19,
		maxi(13, int(round(22.0 * k))), 0.0024 * k, palette["thesis"])
	thesis.name = "sign_thesis"
	var footer_text := "本厅 %d 件展品  ·  展签编号 %d-01 起" % [
		int(chapter.get("exhibit_count", 0)), int(chapter.get("index", 1))
	]
	var foot := _label(node, footer_text, center - height * 0.40, maxi(11, int(round(17.0 * k))), 0.0019 * k, palette["muted"])
	foot.name = "sign_footer"
	_panels.append({"position": node.position, "room_id": String(chapter.get("room_id", ""))})


# ---------------------------------------------------------------------------
# 挂墙落点
# ---------------------------------------------------------------------------


func _wall_spot(
	venue: Dictionary,
	room: Dictionary,
	width: float,
	occupied: Array,
	want: String = "foyer"
) -> Dictionary:
	var anchor_key := "signage_anchor" if want != "chapter" else "chapter_anchor"
	var anchor_raw: Variant = room.get(anchor_key)
	if not (anchor_raw is Dictionary):
		push_warning("房间 %s 缺少固定挂点 %s，牌面跳过。" % [room.get("id", ""), anchor_key])
		return {}
	var anchor: Dictionary = anchor_raw
	if not anchor.has("x") or not anchor.has("z"):
		push_warning("房间 %s 的 %s 缺少 x/z，牌面跳过。" % [room.get("id", ""), anchor_key])
		return {}
	return {
		"x": float(anchor.get("x", 0.0)),
		"z": float(anchor.get("z", 0.0)),
		"yaw": float(anchor.get("yaw", 0.0)),
		"legs": bool(anchor.get("legs", false)),
		"bottom": float(anchor.get("bottom", 0.0)),
		"width": float(anchor.get("width", 0.0)),
		"height": float(anchor.get("height", 0.0)),
	}


# ---------------------------------------------------------------------------
# 牌面风格与装饰
# ---------------------------------------------------------------------------


static func _style_of(room: Dictionary, key: String) -> Dictionary:
	var raw: Variant = room.get(key)
	if raw is Dictionary:
		return raw
	return {}


func _palette(style: Dictionary) -> Dictionary:
	var accent_hex := String(style.get("accent", "#c9a45c"))
	var accent_mat := _material(accent_hex, 0.45, 0.35, false)
	var bg_raw := String(style.get("bg", "display_wall"))
	var bg_color := Color.from_string(bg_raw, Color(0.22, 0.20, 0.18)) if bg_raw.begins_with("#") else Color(0.22, 0.20, 0.18)
	return {
		"text": _ensure_contrast(_color(style.get("text"), TEXT_COLOR), bg_color),
		"muted": _ensure_contrast(_color(style.get("muted"), MUTED_COLOR), bg_color),
		"thesis": _ensure_contrast(_color(style.get("thesis"), THESIS_COLOR), bg_color),
		"accent_mat": accent_mat,
		"frame_mat": _material(String(style.get("frame", "brass_dark")), 0.45, 0.55, false),
		"bg_mat": _material(bg_raw, 0.82, 0.05, false),
	}


func _ensure_contrast(fg: Color, bg: Color) -> Color:
	## 浅底牌面用深墨字，深底牌面用亮字；避免同色系牌底吃掉文字。
	var bg_l := 0.2126 * bg.r + 0.7152 * bg.g + 0.0722 * bg.b
	var out := fg
	if bg_l > 0.48:
		var max_l: float = 0.30 if bg_l < 0.7 else 0.22
		var fg_l: float = 0.2126 * fg.r + 0.7152 * fg.g + 0.0722 * fg.b
		if fg_l > max_l:
			var scale: float = max_l / maxf(fg_l, 0.001)
			out = Color(fg.r * scale, fg.g * scale, fg.b * scale, 1.0)
	else:
		var fg_l2: float = 0.2126 * fg.r + 0.7152 * fg.g + 0.0722 * fg.b
		if fg_l2 < 0.52:
			out = fg.lightened(0.52 - fg_l2)
	return out


func _color(raw: Variant, fallback: Color) -> Color:
	if raw is String and not String(raw).is_empty():
		return Color.from_string(String(raw), fallback)
	return fallback


func _material(key: String, roughness: float = 0.7, metallic: float = 0.0, emissive: bool = false) -> Material:
	if key.is_empty():
		key = "brass_dark"
	var cache_key := "%s|%.2f|%.2f|%s" % [key, roughness, metallic, str(emissive)]
	if _panel_material_cache.has(cache_key):
		return _panel_material_cache[cache_key]
	var result: Material = null
	if key.begins_with("#"):
		var material := StandardMaterial3D.new()
		var color := Color.from_string(key, Color(0.7, 0.7, 0.7))
		material.albedo_color = color
		material.roughness = roughness
		material.metallic = metallic
		if emissive:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = 2.2
		result = material
	else:
		var existing: Variant = _materials.get(key)
		if existing is Material:
			result = existing
		else:
			var fallback := StandardMaterial3D.new()
			fallback.albedo_color = Color(0.32, 0.29, 0.25)
			fallback.roughness = 0.8
			result = fallback
	_panel_material_cache[cache_key] = result
	return result


func _make_wall_panel(
	node_name: String,
	position: Vector3,
	yaw_degrees: float,
	width: float,
	height: float,
	bottom: float,
	style: Dictionary,
	collision: bool,
	stand_alone: bool = false
) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = position
	node.rotation_degrees = Vector3(0.0, yaw_degrees, 0.0)
	add_child(node)
	var depth := clampf(float(style.get("depth", PANEL_DEPTH)), 0.04, 0.12)
	var palette := _palette(style)
	var bg_mat: Material = palette["bg_mat"]
	var center := bottom + height * 0.5
	# 牌体
	_box(node, Vector3(width, height, depth), Vector3(0, center, 0), bg_mat, "sign_body")
	# 牌面装饰
	_decorate_panel(node, style, palette, width, height, bottom, depth, center)
	if stand_alone:
		for side: float in [-1.0, 1.0]:
			_box(node, Vector3(0.06, bottom, 0.06), Vector3(side * width * 0.42, bottom * 0.5, 0), palette["frame_mat"], "sign_post")
			_box(node, Vector3(0.14, 0.02, 0.14), Vector3(side * width * 0.42, 0.05, 0), palette["frame_mat"] as Material, "sign_post_shoe")
		_box(node, Vector3(width + 0.22, 0.06, 0.34), Vector3(0, 0.03, 0), palette["frame_mat"] as Material, "sign_plinth")
	if collision:
		var body := StaticBody3D.new()
		body.name = "SignageCollision"
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(width, height, depth + 0.02)
		shape.shape = box_shape
		shape.position = Vector3(0, center, 0)
		body.add_child(shape)
		node.add_child(body)
	return node


func _decorate_panel(
	node: Node3D, style: Dictionary, palette: Dictionary,
	width: float, height: float, bottom: float, depth: float, center: float
) -> void:
	var frame_mat: Material = palette["frame_mat"]
	var accent_mat: Material = palette["accent_mat"]
	var bg_mat: Material = palette["bg_mat"]
	var accent_hex := String(style.get("accent", ""))
	var glow_mat := _material(accent_hex, 0.35, 0.2, true)
	var frame_style := String(style.get("frame_style", "full"))
	var top := bottom + height
	var front := -depth * 0.5 - 0.006
	# ---- 边框 ----
	match frame_style:
		"full", "thick":
			var t := 0.075 if frame_style == "thick" else 0.048
			_frame_rect(node, width, height, center, depth, t, frame_mat, 0.0)
			if frame_style == "thick":
				_frame_rect(node, width - t * 2.0, height - t * 2.0, center, depth, 0.016, accent_mat, front + 0.002)
		"double":
			_frame_rect(node, width, height, center, depth, 0.036, frame_mat, 0.0)
			_frame_rect(node, width - 0.15, height - 0.15, center, depth, 0.014, accent_mat, front + 0.002)
		"rails":
			_box(node, Vector3(width + 0.07, 0.05, depth + 0.02), Vector3(0, top - 0.025, 0), frame_mat, "sign_rail_top")
			_box(node, Vector3(width + 0.07, 0.05, depth + 0.02), Vector3(0, bottom + 0.025, 0), frame_mat, "sign_rail_bottom")
		"arch":
			_frame_rect(node, width, height, center, depth, 0.05, frame_mat, 0.0)
			# 半圆拱顶：外圈框料 + 内圈底色，贴在牌体顶部并压进墙里
			_arch_disc(node, Vector3(0, top, 0.004), width * 0.5 + 0.055, depth * 0.70, frame_mat)
			_arch_disc(node, Vector3(0, top, -0.006), width * 0.5, depth * 0.72, bg_mat)
		_:
			pass
	# ---- 侧边强调条 ----
	var side := String(style.get("accent_side", "none"))
	if side == "left" or side == "left_right":
		_box(node, Vector3(0.036, height * 0.70, 0.012), Vector3(-width * 0.5 + 0.085, center, front), accent_mat, "sign_accent")
	if side == "right" or side == "left_right":
		_box(node, Vector3(0.036, height * 0.70, 0.012), Vector3(width * 0.5 - 0.085, center, front), accent_mat, "sign_accent")
	if side == "top":
		_box(node, Vector3(width * 0.42, 0.028, 0.012), Vector3(0, top - 0.14, front), accent_mat, "sign_accent")
	if side == "bottom":
		_box(node, Vector3(width * 0.42, 0.028, 0.012), Vector3(0, bottom + 0.12, front), accent_mat, "sign_accent")
	# ---- 装饰件 ----
	var ornament := String(style.get("ornament", ""))
	match ornament:
		"rosettes":
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					_disc(node, Vector3(sx * (width * 0.5 - 0.10), center + sy * (height * 0.5 - 0.10), front - 0.004), 0.036, 0.022, accent_mat)
		"pilasters":
			for sx: float in [-1.0, 1.0]:
				_box(node, Vector3(0.055, height + 0.05, 0.022), Vector3(sx * (width * 0.5 - 0.022), center, front), frame_mat, "sign_pilaster")
				_box(node, Vector3(0.085, 0.045, 0.03), Vector3(sx * (width * 0.5 - 0.03), top - 0.02, front), accent_mat, "sign_capital")
				_box(node, Vector3(0.085, 0.045, 0.03), Vector3(sx * (width * 0.5 - 0.03), bottom + 0.02, front), accent_mat, "sign_capital")
		"bars":
			for index in 3:
				var bar_h := 0.42 - float(index) * 0.11
				_box(node, Vector3(0.028, bar_h, 0.012), Vector3(width * 0.5 - 0.11 - float(index) * 0.055, center + 0.02 * float(index), front), accent_mat, "sign_bar")
		"slats":
			for index in 4:
				_box(node, Vector3(width * 0.24, 0.026, 0.014), Vector3(-width * 0.5 + 0.20, center + 0.24 - float(index) * 0.085, front), accent_mat, "sign_slat")
		"crown":
			_box(node, Vector3(0.36, 0.085, depth + 0.02), Vector3(0, top + 0.02, 0), accent_mat, "sign_crown")
			_disc(node, Vector3(0, top + 0.075, front), 0.045, 0.022, accent_mat)
		"standoffs":
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					_disc(node, Vector3(sx * (width * 0.5 - 0.09), center + sy * (height * 0.5 - 0.09), front - 0.004), 0.027, 0.026, frame_mat)
		"tiles":
			var tile_colors := [accent_mat, _material("#d98a4e", 0.5, 0.1, false), _material("#3f8f8c", 0.5, 0.1, false)]
			for index in 3:
				_box(node, Vector3(0.15, 0.15, 0.014), Vector3(width * 0.5 - 0.155, center + 0.26 - float(index) * 0.26, front), tile_colors[index], "sign_tile")
		"sconces":
			for sx: float in [-1.0, 1.0]:
				_disc(node, Vector3(sx * (width * 0.5 - 0.17), top - 0.16, front - 0.004), 0.062, 0.024, accent_mat)
				_disc(node, Vector3(sx * (width * 0.5 - 0.17), top - 0.16, front - 0.012), 0.030, 0.02, glow_mat)
		"pergola":
			_box(node, Vector3(width * 0.9, 0.03, depth + 0.02), Vector3(0, top + 0.075, 0), frame_mat, "sign_pergola_beam")
			for index in 7:
				var px := -width * 0.39 + float(index) * (width * 0.78 / 6.0)
				_box(node, Vector3(0.034, 0.085, 0.045), Vector3(px, top + 0.045, 0), frame_mat, "sign_pergola_slat")
		"pins":
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					_disc(node, Vector3(sx * (width * 0.5 - 0.075), center + sy * (height * 0.5 - 0.075), front - 0.002), 0.018, 0.02, accent_mat)
		"ticks":
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					var tx := sx * (width * 0.5 - 0.085)
					var ty := center + sy * (height * 0.5 - 0.085)
					_box(node, Vector3(0.10, 0.016, 0.012), Vector3(tx, ty, front), accent_mat, "sign_tick")
					_box(node, Vector3(0.016, 0.10, 0.012), Vector3(tx, ty, front), accent_mat, "sign_tick")
		"led":
			_box(node, Vector3(width * 0.90, 0.018, 0.016), Vector3(0, top - 0.06, front - 0.002), glow_mat, "sign_led_top")
			_box(node, Vector3(width * 0.90, 0.018, 0.016), Vector3(0, bottom + 0.06, front - 0.002), glow_mat, "sign_led_bottom")
			for sx: float in [-1.0, 1.0]:
				_box(node, Vector3(0.024, height * 0.84, 0.016), Vector3(sx * (width * 0.5 - 0.05), center, front - 0.002), glow_mat, "sign_led_side")
		"roller":
			for yy: float in [top + 0.035, bottom - 0.035]:
				_rod_x(node, Vector3(0, yy, 0), width + 0.10, 0.040, frame_mat)
				for sx: float in [-1.0, 1.0]:
					_disc(node, Vector3(sx * (width * 0.5 + 0.055), yy, 0), 0.048, 0.064, accent_mat)
		"seal":
			_disc(node, Vector3(width * 0.5 - 0.15, top - 0.17, front - 0.004), 0.055, 0.02, accent_mat)
			_box(node, Vector3(0.11, 0.11, 0.016), Vector3(width * 0.5 - 0.15, top - 0.17, front - 0.008), _material("#9c2c20", 0.6, 0.0, false), "sign_seal")
		"plaque_ears":
			for sx: float in [-1.0, 1.0]:
				_box(node, Vector3(0.16, 0.10, depth + 0.03), Vector3(sx * (width * 0.5 - 0.015), top + 0.03, 0), frame_mat, "sign_ear")
				_box(node, Vector3(0.10, 0.075, depth + 0.03), Vector3(sx * (width * 0.5 - 0.015), bottom - 0.02, 0), frame_mat, "sign_ear")
		"moon":
			_arch_disc(node, Vector3(0, top + 0.01, 0.004), 0.26, depth * 0.8, accent_mat)
			_arch_disc(node, Vector3(0, top + 0.01, -0.006), 0.19, depth * 0.82, bg_mat)
		"books":
			for index in 11:
				var bh := 0.055 + 0.03 * float((index * 7) % 3)
				var bx := -width * 0.42 + float(index) * (width * 0.84 / 10.0)
				_box(node, Vector3(0.05, bh, 0.035), Vector3(bx, top + bh * 0.5, 0), frame_mat if index % 2 == 0 else accent_mat, "sign_book")
		"tabs":
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					_box(node, Vector3(0.075, 0.075, depth + 0.018), Vector3(sx * (width * 0.5 - 0.035), center + sy * (height * 0.5 - 0.035), 0), accent_mat, "sign_tab")
		_:
			pass
	# 顶部集成灯带（贴在牌体正面顶部，不悬空）
	if frame_style != "none":
		_box(node, Vector3(width * 0.62, 0.012, 0.012), Vector3(0, top - 0.012 if frame_style != "rails" else top - 0.045, front - 0.003), _material("#fff1d6", 0.4, 0.0, true), "sign_wash")


func _frame_rect(node: Node3D, width: float, height: float, center: float, depth: float, thickness: float, material: Material, z_offset: float) -> void:
	var t := thickness
	_box(node, Vector3(width + t * 1.4, t, depth + 0.02), Vector3(0, center + height * 0.5 - t * 0.25, z_offset), material, "sign_frame_h")
	_box(node, Vector3(width + t * 1.4, t, depth + 0.02), Vector3(0, center - height * 0.5 + t * 0.25, z_offset), material, "sign_frame_h")
	_box(node, Vector3(t, height + t * 1.4, depth + 0.02), Vector3(-width * 0.5 + t * 0.25, center, z_offset), material, "sign_frame_v")
	_box(node, Vector3(t, height + t * 1.4, depth + 0.02), Vector3(width * 0.5 - t * 0.25, center, z_offset), material, "sign_frame_v")


func _arch_disc(node: Node3D, position: Vector3, radius: float, depth: float, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = "sign_arch"
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = 32
	mesh.rings = 1
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = Vector3(90, 0, 0)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(instance)


func _disc(node: Node3D, position: Vector3, radius: float, depth: float, material: Material) -> void:
	_arch_disc(node, position, radius, depth, material)


func _rod_x(node: Node3D, position: Vector3, length: float, radius: float, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = "sign_rod"
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	mesh.rings = 1
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = Vector3(0, 0, 90)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(instance)


func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material, label_name: String = "story_box") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = label_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _rule(parent: Node3D, y: float, width: float, x: float = 0.0, material: Material = null) -> void:
	var mat: Material = material
	if mat == null:
		var existing: Variant = _materials.get("brass", null)
		mat = existing if existing is Material else _material("brass")
	_box(parent, Vector3(width, 0.012, 0.008), Vector3(x, y, -PANEL_DEPTH * 0.5 - 0.004), mat, "sign_rule")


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
