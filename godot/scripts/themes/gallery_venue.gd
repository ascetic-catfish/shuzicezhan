extends "res://scripts/venue_base.gd"
## 艺术画廊 · 白盒与内院
##
## 平面是一组沿 -Z 推进、尺度与天花高度各不相同的白盒展厅：
## 入口前庭 -> 低门厅 -> 白盒一（释放）-> 白盒二（压缩、方形光池）->
## 高厅（条缝天光 + 西侧高窗）-> 偏东的雕塑内院（天窗格栅 + 石台）->
## 沿内院东墙的木楼梯 -> 夹层阅读廊（天窗光带，可俯瞰内院）。
##
## 结构与博物馆长廊、中华院落、现代白盒都不同：没有对称长轴，没有屋顶
## 符号，内院是偏轴的，二层只有一条悬浮的阅读廊。全部几何用 venue_build_kit
## 组合，锚点、rooms、tour、环境 profile 来自 venue.json，由 venue_base 管理。

const WALL := "gallery_white"
const CEIL := "white_paint"
const CONCRETE := "gallery_concrete"
const FLOOR := "gallery_floor"
const OAK := "oak"
const OAK_LIGHT := "oak_light"
const METAL := "dark_steel"
const GLASS := "glass"
const OCHRE := "accent_ochre"
const BLUE := "accent_blue"
const PLINTH := "plinth_white"
const SOFT := "emissive_soft"
const STONE := "stone_court"
const TERRACE := "terrazzo"
const LIMESTONE := "limestone"
const BARK := "bark"
const LEAF := "foliage"
const LEAF_LIGHT := "foliage_light"
const PAPER := "paper"

# Gate 7 shared detail palette (resolved through the material library, so a key
# that is not there yet degrades to the theme's own plaster).
const STONE_TRIM := "stone_trim"
const STONE_BASE := "stone_base"
const DARK_STEEL := "dark_steel"
const BRASS := "brushed_brass"
const WHITE_PAINT := "white_paint"
const WARM_PAINT := "warm_paint"
const FELT := "acoustic_felt"
const CASE_GLASS := "display_glass"
const LENS := "lens_warm"
const DIFFUSER := "diffuser"
const SLAT := "acoustic_slat"
const WALNUT := "walnut"
const JOINT := "dark_concrete"

const H_VEST := 3.0
const H_A := 4.4
const H_B := 3.2
const H_C := 6.4
const H_COURT := 7.4
const H_MEZZ := 3.9
const H_MEZZ_ROOF := 7.2

const T_FLOOR := 0.3
const T_WALL := 0.3
const T_CEIL := 0.16
const T_MEZZ := 0.32

# 设计轴位置（内表面）
const SEQ1_W := -6.5
const SEQ1_E := 6.5
const SEQ1_S := 8.5
const SEQ1_N := 2.5
const SEQ2_W := -5.0
const SEQ2_E := 5.0
const SEQ2_N := -3.0
const TALL_W := -8.0
const TALL_E := 8.0
const TALL_N := -12.0
const COURT_W := 8.0
const COURT_E := 20.0
const COURT_S := -3.0
const MEZZ_N := -15.6
const MEZZ_S := -10.4

# Gate 5 整改：楼梯整体从东墙拉出 0.24 m 的暗缝，起步北移 1.4 m，
# 让楼梯口不再贴住内院南墙。
const STAIR_WEST := 18.2
const STAIR_WIDTH := 1.4
const STAIR_START_Z := -4.6
const STAIR_RUN := 5.8
const STAIR_STEPS := 21
const STAIR_RISE := 3.9


func _init() -> void:
	venue_id = "gallery"


func _ready() -> void:
	super._ready()
	# 共享 ExhibitBuilder 按锚点朝向摆放展品；白盒二的 vitrine 锚点朝向
	# 北墙（-Z），而观众从南侧进入，看到的是展品背板。这里在展品构建后
	# 把这一件独立展台转向入口（只改本馆的实例，不改共享 Builder 与锚点）。
	call_deferred("_face_reception_display")
	# 画框/展签/画灯在共享展品建好之后统一改造（共享 Builder 的厚木框体系
	# 不变，只替换本馆实例前后的观感）。
	call_deferred("_dress_wall_art")


func _face_reception_display() -> void:
	var bound := get_node_or_null("BoundExhibits")
	if bound == null:
		return
	for child in bound.get_children():
		if child is Node3D and String(child.get_meta("anchor_id", "")) == "seq2_vitrine":
			var node := child as Node3D
			node.rotation.y = wrapf(node.rotation.y + PI, -PI, PI)


func _theme_materials(library: Dictionary) -> void:
	# Gate 8: white-box material tuning. Every entry below is a duplicate owned by
	# this venue (Materials.with_tint returns a copy); the shared library used by
	# the other venues is not modified.
	# * Wall: the 1.2 m / 16 %-darkened joint read as a thin black crack on the
	#   white plaster. A wider 12 mm joint at 7 % darkening with an almost flat
	#   normal groove reads as a soft panel shadow instead of a fissure.
	# * Floor: slightly lighter and rougher, so the shaded foreground of the
	#   entrance and the mezzanine reading gallery no longer goes near-black.
	library[WALL] = Materials.with_tint(library["gallery_white"], Color(0.90, 0.888, 0.862), 0.92)
	library[FLOOR] = Materials.with_tint(library["gallery_floor"], Color(0.665, 0.655, 0.635), 0.52)
	_panel_joints(library[WALL], 1.5, 2.0, 0.012, 0.07, 0.08, 0.04, 0.16, 0.05)
	_panel_joints(library[FLOOR], 1.2, 1.0, 0.008, 0.08, 0.10, 0.04, 0.18, 0.07)


func _panel_joints(
	material: Material,
	panel_size: float,
	wall_aspect: float,
	seam: float,
	darken: float,
	panel_normal: float,
	panel_roughness: float,
	grime: float,
	macro_variation: float
) -> void:
	# Venue-local shader tuning only: the shader uniforms are the same contract
	# the shared material library writes, so duplicated materials can be softened
	# without touching materials.gd.
	if not material is ShaderMaterial:
		return
	var shader_material := material as ShaderMaterial
	shader_material.set_shader_parameter("panel_size", panel_size)
	shader_material.set_shader_parameter("panel_wall_aspect", wall_aspect)
	shader_material.set_shader_parameter("panel_seam", seam)
	shader_material.set_shader_parameter("panel_darken", darken)
	shader_material.set_shader_parameter("panel_normal", panel_normal)
	shader_material.set_shader_parameter("panel_roughness", panel_roughness)
	shader_material.set_shader_parameter("grime_amount", grime)
	shader_material.set_shader_parameter("macro_variation", macro_variation)


# ---------------------------------------------------------------------------
# Gate 7 细部工具：细金属洞口收边、细画框+凹槽+小展签、可见轨道灯、
# 细长分层树、石质花池、阅读家具与发光台灯。
# ---------------------------------------------------------------------------


## 材质解析：缺失 key 时回退到本馆石膏，不返回 null。
func _material(material_key: String, fallback: String = WALL) -> Material:
	var resolved: Material = materials.get(material_key, null)
	if resolved != null:
		return resolved
	return materials.get(fallback, materials.get("plaster"))


## 无倒角薄板（阴影缝、灯片、画框内衬、地面金属条）。
func _detail(
	node_name: String,
	position: Vector3,
	size: Vector3,
	material_key: String,
	yaw_deg: float = 0.0,
	parent: Node3D = null
) -> MeshInstance3D:
	return kit.detail_box(parent if parent != null else architecture, node_name, position, size,
		material_key, Vector3(0.0, deg_to_rad(yaw_deg), 0.0), false, false)


## 倒角细节块：家具、花池、展墙、收边条。
func _chamfer(
	node_name: String,
	position: Vector3,
	size: Vector3,
	material_key: String,
	chamfer: float = 0.008,
	yaw_deg: float = 0.0,
	parent: Node3D = null,
	cast_shadow: bool = true
) -> MeshInstance3D:
	return kit.chamfer_box(parent if parent != null else architecture, node_name, position, size,
		material_key, chamfer, false, Vector3(0.0, deg_to_rad(yaw_deg), 0.0), cast_shadow)


## 圆管构件（扶手/树杈）。
func _tube_between(
	node_name: String,
	from: Vector3,
	to: Vector3,
	radius: float,
	material_key: String,
	parent: Node3D = null
) -> MeshInstance3D:
	var delta := to - from
	var length := delta.length()
	if length < 0.02:
		return null
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 1
	instance.mesh = mesh
	instance.material_override = _material(material_key, METAL)
	instance.transform = Transform3D(
		Basis.looking_at(delta, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), (from + to) * 0.5)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else theme_props).add_child(instance)
	return instance


## 洞口细金属收边：两侧墙各 22 mm 边、20 mm 回口。替代旧版 5 cm 黑门套。
func _opening_lining(
	node_name: String,
	center_bottom: Vector3,
	width: float,
	height: float,
	wall_thickness: float,
	yaw_degrees: float
) -> void:
	var group := Node3D.new()
	group.name = node_name
	group.position = center_bottom
	group.rotation.y = deg_to_rad(yaw_degrees)
	architecture.add_child(group)
	var edge := 0.022
	var depth := maxf(wall_thickness, 0.06) + 0.016
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "lining_jamb",
			Vector3(side * (width * 0.5 + edge * 0.5), height * 0.5, 0.0),
			Vector3(edge, height, depth), DARK_STEEL, 0.004, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "lining_head", Vector3(0.0, height + edge * 0.5, 0.0),
		Vector3(width + edge * 2.0, edge, depth), DARK_STEEL, 0.004, false, Vector3.ZERO, false)


## 按 wall_with_openings 的 run/offset 契约解析洞口，再套细收边。
func _line_opening(
	node_name: String,
	start: Vector3,
	end: Vector3,
	offset: float,
	width: float,
	bottom: float,
	top: float,
	wall_thickness: float
) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.01:
		return
	var direction := horizontal / length
	var yaw := rad_to_deg(atan2(-direction.z, direction.x))
	var center := start + direction * (offset + width * 0.5) + Vector3(0.0, bottom, 0.0)
	_opening_lining(node_name, center, width, top - bottom, wall_thickness, yaw)


## 可见轨道灯头：灯头朝向与实际 spot 目标一致。
func _aimed_track_head(node_name: String, position: Vector3, target: Vector3) -> void:
	var direction := target - position
	if direction.length() < 0.05:
		direction = Vector3.DOWN
	direction = direction.normalized()
	var head: Node3D = kit.light_fixture(theme_props, node_name, position, "track_spot", DARK_STEEL, LENS, 0.0, 1.0)
	head.transform = Transform3D(
		Basis.looking_at(direction, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), position)


## 细长分层树：树干、三层细枝和稀疏叶卡。共享 tree() 的圆球树冠在入口花池里
## 像棒棒糖，这里用分层树冠替换。
func _slender_tree(node_name: String, base: Vector3, height: float, spread: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var first_child := theme_props.get_child_count()
	var trunk_height := height * 0.56
	kit.detail_cylinder(theme_props, node_name + "_trunk", base + Vector3(0.0, trunk_height * 0.5, 0.0),
		0.042, 0.095, trunk_height, BARK, Vector3.ZERO, true, 10)
	for index in range(3):
		var angle := TAU * float(index) / 3.0 + rng.randf_range(-0.4, 0.4)
		_tube_between(node_name + "_root",
			base + Vector3(cos(angle) * 0.10, 0.05, sin(angle) * 0.10),
			base + Vector3(cos(angle) * 0.23, 0.22, sin(angle) * 0.23), 0.030, BARK)
	var cluster_centers: Array[Vector3] = []
	var tiers: Array[Dictionary] = [
		{"y": 0.58, "radius": 1.0, "count": 4, "lift": 0.10},
		{"y": 0.75, "radius": 0.78, "count": 4, "lift": 0.12},
		{"y": 0.90, "radius": 0.42, "count": 3, "lift": 0.07},
	]
	for tier in tiers:
		var tier_y := float(tier["y"])
		var tier_radius := float(tier["radius"])
		var tier_count := int(tier["count"])
		for index in range(tier_count):
			var angle := TAU * float(index) / float(tier_count) + rng.randf_range(-0.45, 0.45) + tier_y * 3.1
			var reach := spread * tier_radius * (0.72 + rng.randf_range(-0.10, 0.12))
			var tip := base + Vector3(cos(angle) * reach,
				height * (tier_y + float(tier["lift"]) + rng.randf_range(-0.03, 0.03)),
				sin(angle) * reach)
			var fork := base + Vector3(cos(angle) * reach * 0.18, height * (tier_y - 0.16), sin(angle) * reach * 0.18)
			_tube_between(node_name + "_branch", fork, tip, 0.021, BARK)
			cluster_centers.append(tip)
	var dark_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	for index in range(190):
		var center := cluster_centers[index % cluster_centers.size()]
		var local := Vector3(rng.randf_range(-0.36, 0.36), rng.randf_range(-0.26, 0.28), rng.randf_range(-0.36, 0.36))
		var scale := rng.randf_range(0.62, 1.12)
		var basis := Basis.from_euler(Vector3(
			rng.randf_range(-1.2, 1.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.9, 0.9)
		)).scaled(Vector3(scale, scale, scale))
		var transform := Transform3D(basis, center + local)
		if rng.randf() < 0.38:
			light_transforms.append(transform)
		else:
			dark_transforms.append(transform)
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.20, 0.28)
	if not dark_transforms.is_empty():
		_prop_multimesh(node_name + "_leaves", leaf_mesh, "leaf_card", dark_transforms)
	if not light_transforms.is_empty():
		_prop_multimesh(node_name + "_leaves_light", leaf_mesh, "leaf_card_light", light_transforms)
	# Gate 9 hero 替换：authored 低模树（tree_lowpoly_01，2.58 m 高、pivot 在树干
	# 根部中心）按原树高整体缩放替换自绘分层树；本函数刚创建的程序化树节点全部
	# 隐藏而非删除（可见性 false 让静态合批跳过它们，回滚只需改回 true）。
	var hero := add_hero_asset("tree_lowpoly_01", base, 0.0, {"name": "hero_tree_lowpoly"})
	if hero != null:
		var hero_scale := height / 2.58
		hero.scale = Vector3(hero_scale, hero_scale, hero_scale)
		for index in range(first_child, theme_props.get_child_count()):
			var child := theme_props.get_child(index)
			if child is Node3D:
				(child as Node3D).visible = false


## 石质方形花池：倒角池体、石压顶、土壤与稀疏植栽。
func _rect_planter(
	node_name: String,
	base: Vector3,
	size: Vector2,
	seed: int,
	pot_material: String = CONCRETE,
	cap_material: String = LIMESTONE
) -> void:
	var height := 0.46
	_chamfer(node_name + "_plinth", base + Vector3(0.0, 0.02, 0.0),
		Vector3(size.x - 0.10, 0.04, size.y - 0.10), STONE_BASE, 0.008)
	_chamfer(node_name + "_body", base + Vector3(0.0, height * 0.5 + 0.03, 0.0),
		Vector3(size.x, height - 0.06, size.y), pot_material, 0.012)
	var rim_w := 0.09
	for face: float in [-1.0, 1.0]:
		_chamfer(node_name + "_rim", base + Vector3(face * (size.x * 0.5 - rim_w * 0.5 + 0.03), height + 0.02, 0.0),
			Vector3(rim_w, 0.05, size.y + 0.06), cap_material, 0.006)
		_chamfer(node_name + "_rim", base + Vector3(0.0, height + 0.02, face * (size.y * 0.5 - rim_w * 0.5 + 0.03)),
			Vector3(size.x - rim_w * 2.0 + 0.06, 0.05, rim_w), cap_material, 0.006)
	_detail(node_name + "_soil", base + Vector3(0.0, height - 0.015, 0.0),
		Vector3(size.x - 0.20, 0.02, size.y - 0.20), "soil")
	for face: float in [-1.0, 1.0]:
		_detail(node_name + "_led", base + Vector3(0.0, height - 0.008, face * (size.y * 0.5 - 0.005)),
			Vector3(size.x - 0.08, 0.012, 0.012), SOFT)
		_detail(node_name + "_led", base + Vector3(face * (size.x * 0.5 - 0.005), height - 0.008, 0.0),
			Vector3(0.012, 0.012, size.y - 0.08), SOFT)
	var tuft_count := 4 if size.x * size.y > 1.4 else 3
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for index in range(tuft_count):
		var angle := TAU * float(index) / float(tuft_count) + rng.randf_range(-0.35, 0.35)
		var radius := minf(size.x, size.y) * 0.28
		kit.shrub(node_name + "_tuft",
			base + Vector3(cos(angle) * radius, height + 0.03, sin(angle) * radius),
			minf(size.x, size.y) * 0.26, 0.42 + rng.randf_range(0.0, 0.16), 44,
			"leaf_card" if index % 2 == 0 else "leaf_card_light", seed + index * 7)


## 小展签：石牌 + 黄铜压边 + 展品名，位于画面右下，不再压画。
func _detail_plate(parent: Node3D, x: float, y: float, z: float, title: String) -> void:
	_chamfer("art_label_plate", Vector3(x, y, z), Vector3(0.44, 0.16, 0.022), STONE_TRIM, 0.004, 0.0, parent, false)
	_detail("art_label_edge", Vector3(x, y - 0.085, z - 0.002), Vector3(0.46, 0.012, 0.026), BRASS, 0.0, parent)
	if title.is_empty():
		return
	var label: Label3D = kit.label(parent, "art_label_text",
		title.left(14) if title.length() > 14 else title,
		FONT, Vector3(x, y + 0.012, z - 0.016), 180.0, 30, 0.0016,
		Color(0.16, 0.15, 0.135), Color(0.0, 0.0, 0.0, 0.0), 0)
	label.no_depth_test = false


## 画框改造：隐藏共享 Builder 的厚胡桃木框/宽木展签，换成 45 mm 细框 +
## 10 mm 凹槽 + 白色安装盒 + 小展签 + 细画灯。只改本馆展品实例。
## Gate 9 阶段 2：本馆**不替换** frame_art_01 —— 这段细框+凹槽+白卡纸+展签+画灯
## 是 Gate 8 定制画面判据；authored 画框为 1.0×1.4 m 通用比例，替换会改变画框/
## 画面比例与判据，按任务约定跳过（详见 Gate 9 阶段 2 汇报）。
func _dress_wall_art() -> void:
	var bound := get_node_or_null("BoundExhibits")
	if bound == null:
		return
	for display in bound.get_children():
		if not display is Node3D:
			continue
		var anchor_id := String(display.get_meta("anchor_id", ""))
		if anchor_id.is_empty():
			continue
		var plane := display.get_node_or_null("image_plane") as MeshInstance3D
		if plane == null or not plane.mesh is QuadMesh:
			continue
		var art_size := (plane.mesh as QuadMesh).size
		# 共享 Builder：wall 画在局部 z=-0.205，独立画在 z=-0.085。
		var wall_mounted := plane.position.z < -0.15
		var art_center: Vector3 = plane.position
		var title := String(display.get_meta("exhibit_title", ""))
		var room := ""
		var marker := get_node_or_null("Anchors/" + anchor_id)
		if marker != null:
			room = String(marker.get_meta("room", ""))
		for child in display.get_children():
			var child_name := String(child.name).to_lower()
			if child is MeshInstance3D:
				if child_name.begins_with("frame") or child_name.begins_with("picture_light") \
						or child_name.begins_with("specimen_plaque"):
					child.visible = false
			elif child is Label3D and child_name.begins_with("specimen_label"):
				child.visible = false
		var group := Node3D.new()
		group.name = "ArtDressing"
		display.add_child(group)
		# 深/浅两色按展厅：白盒一、二用浅橡木细框；高厅/内院/夹层用深钢。
		var light_rooms := ["vestibule", "seq1", "seq2"]
		var frame_material := OAK if room in light_rooms else DARK_STEEL
		var frame_z := -0.195 if wall_mounted else -0.095
		var frame_depth := 0.04
		var frame_back := frame_z + frame_depth * 0.5
		var mount_back := 0.045 if wall_mounted else 0.03
		var mount_front := frame_back + 0.010
		_chamfer("art_mount_box", Vector3(0.0, art_center.y, (mount_back + mount_front) * 0.5),
			Vector3(art_size.x + 0.16, art_size.y + 0.16, absf(mount_back - mount_front)),
			WALL, 0.006, 0.0, group, false)
		kit.frame(group, "art_frame", Vector3(0.0, art_center.y, frame_z),
			art_size + Vector2(0.09, 0.09), frame_depth, 0.045, frame_material, 0.0, "")
		var plate_y: float = art_center.y - art_size.y * 0.5 - 0.20
		var plate_x: float = art_size.x * 0.5 - 0.25
		_detail_plate(group, plate_x, plate_y, frame_z - 0.01, title)
		# 细画灯：深钢灯体 + 暖光灯片 + 两侧小支臂。
		var light_y: float = art_center.y + art_size.y * 0.5 + 0.115
		var light_width: float = minf(art_size.x * 0.72, 1.25)
		_chamfer("art_light_bar", Vector3(0.0, light_y, frame_z - 0.05),
			Vector3(light_width, 0.036, 0.072), DARK_STEEL, 0.006, 0.0, group, false)
		_detail("art_light_lens", Vector3(0.0, light_y - 0.025, frame_z - 0.05),
			Vector3(light_width - 0.05, 0.010, 0.048), SOFT, 0.0, group)
		for side: float in [-1.0, 1.0]:
			_detail("art_light_arm", Vector3(side * light_width * 0.42, light_y + 0.06, frame_z + 0.02),
				Vector3(0.026, 0.026, 0.16), DARK_STEEL, 0.0, group)


func _build_theme() -> void:
	_build_ground()
	_build_entry()
	_build_grand_gallery()
	_build_tall_room()
	_build_courtyard()
	_build_wing_gallery()
	_build_mezzanine()
	_build_displays()


# ---------------------------------------------------------------------------
# 地面 / 入口
# ---------------------------------------------------------------------------


func _build_ground() -> void:
	# 场地与铺装。场地面比室内低 16 cm，入口以一块浅石台阶过渡。
	kit.floor_rect("site_ground", Rect2(-26.0, -20.0, 52.0, 44.0), -0.16, 0.3, STONE, false)
	kit.floor_rect("forecourt_floor", Rect2(-14.0, 12.0, 28.0, 11.0), 0.0, T_FLOOR, STONE)
	kit.box(architecture, "forecourt_inset", Vector3(0.0, 0.007, 17.0), Vector3(18.8, 0.01, 8.0), TERRACE, false)
	# 室内楼板（全部带碰撞）
	kit.floor_rect("vestibule_floor", Rect2(SEQ1_W, SEQ1_S, SEQ1_E - SEQ1_W, 3.5), 0.0, T_FLOOR, FLOOR)
	# 白盒一/二并成一座连续主展厅，地坪与铺装逻辑也随空间一起重构。
	kit.floor_rect("grand_gallery_floor", Rect2(-10.0, -3.0, 20.0, 11.5), 0.0, T_FLOOR, FLOOR)
	kit.floor_rect("tall_floor", Rect2(TALL_W, TALL_N, TALL_E - TALL_W, SEQ2_N - TALL_N), 0.0, T_FLOOR, FLOOR)
	kit.floor_rect("court_floor", Rect2(COURT_W, TALL_N, COURT_E - COURT_W, COURT_S - TALL_N), 0.0, T_FLOOR, TERRACE)
	# 室内外台阶与门槛。Gate 8：门槛与门套由红褐色橡木改为浅灰石材，白盒序列
	# 里不再出现与白墙冲突的深暖色门洞边框；门槛底面离楼板 4 mm，避免共面闪烁。
	kit.box(architecture, "entry_step", Vector3(0.0, 0.03, 12.55), Vector3(3.4, 0.06, 1.1), TERRACE, false)
	kit.box(architecture, "vest_threshold", Vector3(0.0, 0.016, 12.02), Vector3(2.9, 0.024, 0.42), STONE_TRIM, false)
	kit.box(architecture, "gallery_threshold", Vector3(0.0, 0.016, 8.5), Vector3(7.8, 0.024, 0.4), STONE_TRIM, false)
	kit.box(architecture, "tall_threshold", Vector3(0.0, 0.016, -3.0), Vector3(3.6, 0.024, 0.45), STONE_TRIM, false)
	kit.box(architecture, "court_threshold", Vector3(8.0, 0.016, -8.5), Vector3(0.45, 0.024, 4.0), STONE_TRIM, false)
	# 黄铜门槛压条：把不同石材/木地板交接收边，也提供近景细节。
	for spec: Array in [
		[Vector3(0.0, 0.031, 8.5), Vector3(7.82, 0.01, 0.03)],
		[Vector3(0.0, 0.031, -3.0), Vector3(3.62, 0.01, 0.03)],
	]:
		kit.box(architecture, "threshold_brass", spec[0], spec[1], "brass_dark", false)
	# 水磨石地面分格：浅石收边 + 4 m 级黄铜分隔条。原来整片水磨石只有材质的
	# 1.2 m 网格，近景缺少真正的金属分格线。
	kit.floor_inset(architecture, "tall_floor_border", Rect2(-7.85, -11.85, 15.7, 8.7), 0.0, 0.10, 0.012, STONE_TRIM)
	kit.floor_inset(architecture, "grand_gallery_floor_border", Rect2(-9.8, -2.8, 19.6, 11.1), 0.0, 0.12, 0.014, STONE_TRIM)
	kit.floor_inset(architecture, "court_floor_border", Rect2(COURT_W + 0.2, TALL_N + 0.2, COURT_E - COURT_W - 0.4, COURT_S - TALL_N - 0.4), 0.0, 0.12, 0.014, LIMESTONE)
	for x: float in [-4.0, 0.0, 4.0]:
		kit.detail_box(architecture, "tall_floor_brass", Vector3(x, 0.004, -7.5),
			Vector3(0.016, 0.008, 8.4), BRASS, Vector3.ZERO, false, false)
	for z: float in [-9.5, -5.5]:
		kit.detail_box(architecture, "court_floor_brass", Vector3(14.0, 0.004, z),
			Vector3(11.6, 0.008, 0.016), BRASS, Vector3.ZERO, false, false)
	kit.detail_box(architecture, "forecourt_brass", Vector3(0.0, 0.004, 17.0),
		Vector3(18.8, 0.008, 0.016), BRASS, Vector3.ZERO, false, false)


func _build_entry() -> void:
	# 入口立面：5 m 白墙，中央 2.8 m 门洞，两侧竖向侧窗。门洞用 22 mm 深钢
	# 收边 + 石材门套（共享 door_frame），不再有 5 cm 厚的黑色门套板。
	# Gate 9 阶段 2：本馆**不替换**入口门套/门槛 —— 入口是 2.8 m 转角全景门洞
	# （两侧竖窗 + 共享 door_frame 石材门套一体生成），authored casing_door_01
	# 为 0.9×2.1 m 住宅尺度、door_double_wood_01 为 1.8×2.4 m 双开扇；任何贴合
	# 都需要 2.3–4.5 倍非等比拉伸或在门洞内加“假门”，属任务明令避免的伪结构，
	# 故保留现有门套/门槛并在汇报中说明。
	kit.wall_with_openings(
		"facade", Vector3(SEQ1_W, 0.0, 12.0), Vector3(SEQ1_E, 0.0, 12.0), 5.0, 0.5, WALL, [
			{"offset": 3.6, "width": 0.7, "bottom": 0.35, "top": 2.55},
			{"offset": 5.1, "width": 2.8, "bottom": 0.0, "top": 2.9},
			{"offset": 8.7, "width": 0.7, "bottom": 0.35, "top": 2.55},
		], true, "white_paint", "stone_trim"
	)
	# 细金属洞口收边 + 玻璃；侧窗只保留窗套与 6 cm 深钢窗框，不再有黑盒子。
	_line_opening("facade_door_lining", Vector3(SEQ1_W, 0.0, 12.0), Vector3(SEQ1_E, 0.0, 12.0), 5.1, 2.8, 0.0, 2.9, 0.5)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "sidelight_glass", Vector3(side * 2.55, 1.45, 12.0), Vector3(0.66, 2.2, 0.05), GLASS, false)
		for edge: float in [-1.0, 1.0]:
			kit.detail_box(architecture, "sidelight_frame",
				Vector3(side * 2.55 + edge * 0.325, 1.45, 12.0), Vector3(0.035, 2.26, 0.075),
				DARK_STEEL, Vector3.ZERO, false, false)
		for y: float in [0.34, 2.56]:
			kit.detail_box(architecture, "sidelight_frame",
				Vector3(side * 2.55, y, 12.0), Vector3(0.68, 0.032, 0.075),
				DARK_STEEL, Vector3.ZERO, false, false)
		# Gate 8：单块 2.2 m 高的侧窗补一道中竖挺与中横档，入口侧窗有真实框料
		# 细节，不再是一整片玻璃。
		kit.detail_box(architecture, "sidelight_mullion",
			Vector3(side * 2.55, 1.45, 12.0), Vector3(0.028, 2.26, 0.075),
			DARK_STEEL, Vector3.ZERO, false, false)
		kit.detail_box(architecture, "sidelight_transom",
			Vector3(side * 2.55, 1.45, 12.0), Vector3(0.68, 0.028, 0.075),
			DARK_STEEL, Vector3.ZERO, false, false)
	# 立面上的水平凹缝、顶部压顶、入口雨棚线与门侧灯槽。
	kit.chamfer_box(architecture, "facade_reveal", Vector3(0.0, 4.35, 12.255),
		Vector3(11.6, 0.05, 0.05), STONE_TRIM, 0.008, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "facade_coping", Vector3(0.0, 5.06, 12.0),
		Vector3(13.2, 0.14, 0.78), WALL, 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "facade_canopy", Vector3(0.0, 3.06, 12.42),
		Vector3(4.1, 0.10, 0.55), CONCRETE, 0.010, false, Vector3.ZERO, false)
	kit.detail_box(architecture, "facade_canopy_light", Vector3(0.0, 3.005, 12.42),
		Vector3(3.2, 0.018, 0.06), DIFFUSER, Vector3.ZERO, false, false)
	kit.chamfer_box(architecture, "facade_canopy_nose", Vector3(0.0, 3.035, 12.70),
		Vector3(4.16, 0.055, 0.035), LIMESTONE, 0.008, false, Vector3.ZERO, false)
	# 入口两侧的实体廊墙收住街景视线；以内嵌青铜构架与香槟石压顶形成前庭序列。
	for side: float in [-1.0, 1.0]:
		kit.wall_z("forecourt_wall", side * 13.4, 12.0, 22.8, 0.0, 2.65, 0.3, CONCRETE, true)
		kit.chamfer_box(architecture, "forecourt_wall_cap", Vector3(side * 13.4, 2.69, 17.4),
			Vector3(0.44, 0.08, 10.8), LIMESTONE, 0.010, false, Vector3.ZERO, false)
		for z: float in [13.0, 15.2, 17.4, 19.6, 21.8]:
			kit.chamfer_box(architecture, "forecourt_bronze_fin", Vector3(side * 13.19, 2.15, z),
				Vector3(0.10, 3.65, 0.075), BRASS, 0.012, false, Vector3.ZERO, false)
			kit.detail_box(architecture, "forecourt_fin_shadow", Vector3(side * 13.15, 2.15, z + 0.10),
				Vector3(0.025, 3.2, 0.018), JOINT, Vector3.ZERO, false, false)
		# 墙前长花池与层叠植栽，和入口长凳共同围出可停留的到达空间。
		_rect_planter("forecourt_long_planter", Vector3(side * 10.5, 0.0, 17.4), Vector2(1.0, 8.0), 430 + int(side + 1.0))
		for z: float in [14.2, 17.4, 20.6]:
			_slender_tree("forecourt_tree", Vector3(side * 10.5, 0.46, z), 3.2, 0.72, 900 + int(z * 10.0) + int(side * 2.0))
	# 后方保持开放：以草坡、松林剪影和两层远山形成由近到远的室外背景。
	kit.floor_rect("distant_garden_ground", Rect2(-180.0, 22.8, 360.0, 250.0), -0.18, 0.22, LEAF, false)
	_build_distant_landscape()
	# 门厅：低顶（3.0 m），宽 13 m，天花中央一条 55 cm 的条形天窗。
	kit.wall_z("vest_wall_west", SEQ1_W, SEQ1_S, 12.0, 0.0, 5.0, T_WALL, WALL, true)
	kit.wall_z("vest_wall_east", SEQ1_E, SEQ1_S, 12.0, 0.0, 5.0, T_WALL, WALL, true)
	# 门厅朝向主展厅完全敞开；取消原 5 m 窄门洞，让入口一眼看到挑高展厅。
	kit.ceiling_rect("vest_ceiling_s", Rect2(SEQ1_W, 10.55, 13.0, 1.45), 3.0, T_CEIL, CEIL)
	kit.ceiling_rect("vest_ceiling_n", Rect2(SEQ1_W, SEQ1_S, 13.0, 1.5), 3.0, T_CEIL, CEIL)
	kit.ceiling_rect("vest_ceiling_w", Rect2(SEQ1_W, 10.0, 1.9, 0.55), 3.0, T_CEIL, CEIL)
	kit.ceiling_rect("vest_ceiling_e", Rect2(4.6, 10.0, 1.9, 0.55), 3.0, T_CEIL, CEIL)
	kit.skylight("vest_skylight", Vector3(0.0, 3.02, 10.275), Vector2(9.2, 0.55), GLASS, METAL, 6)
	_skylight_curb("vest_skylight_curb", Vector3(0.0, 3.02, 10.275), Vector2(9.2, 0.55), 3.0, -0.09)
	_ceiling_cove("vest_cove", Vector2(9.2, 0.55), Vector3(0.0, 2.985, 10.275))
	# 门厅内侧的两条短轨道与可见灯头：给低顶一条清晰的人工光层次。
	for x: float in [-4.6, 4.6]:
		kit.beam_between("vest_track", Vector3(x, 2.94, 8.75), Vector3(x, 2.94, 11.85), 0.038, METAL, false, 0.042)
		for z: float in [9.2, 10.4, 11.5]:
			_track_fixture(Vector3(x, 2.88, z), Vector3(x * 0.62, 1.35, z))
	# 门厅墙面的竖向分缝交给材质 shader 的板缝；这里只保留一处深色
	# 竖缝作为接待台背景，白墙保持干净。Gate 8：竖缝原来悬在墙面前 2 cm，
	# 现在按门厅墙完成面（±6.35）对齐，贴在墙面上。
	for x: float in [SEQ1_W + 0.156, SEQ1_E - 0.156]:
		kit.detail_box(architecture, "vest_seam", Vector3(x, 1.25, 9.0), Vector3(0.018, 2.45, 0.018), JOINT, Vector3.ZERO, false, false)
	# 门厅墙裙凹缝与天花阴影缝（14 mm 细缝，替代旧版 12 cm 黑色金属带）。
	_reveal_z("vest_dado_w", SEQ1_W, 8.5, 11.85, 1.0)
	_reveal_z("vest_dado_e", SEQ1_E, 8.5, 11.85, -1.0)
	_reveal_x("vest_dado_s", 12.0, -6.35, -2.95, -1.0, 0.12, 0.0, 0.0, 0.5)
	_reveal_x("vest_dado_s", 12.0, -2.15, -1.45, -1.0, 0.12, 0.0, 0.0, 0.5)
	_reveal_x("vest_dado_s", 12.0, 1.45, 2.15, -1.0, 0.12, 0.0, 0.0, 0.5)
	_reveal_x("vest_dado_s", 12.0, 2.95, 6.35, -1.0, 0.12, 0.0, 0.0, 0.5)
	_reveal_z("vest_top_w", SEQ1_W, 8.55, 11.95, 1.0, 0.06, 3.0)
	_reveal_z("vest_top_e", SEQ1_E, 8.55, 11.95, -1.0, 0.06, 3.0)
	# 雨棚/门厅上方的可见筒灯，把入口的暖光接到人眼高度。
	for x: float in [-4.2, -1.4, 1.4, 4.2]:
		kit.light_fixture(theme_props, "vest_downlight", Vector3(x, 2.985, 9.4), "downlight", DARK_STEEL, LENS, 0.0, 1.0)


# ---------------------------------------------------------------------------
# 入口远景：开放的山水层次与松林剪影
# ---------------------------------------------------------------------------


func _build_distant_landscape() -> void:
	var near_material := StandardMaterial3D.new()
	near_material.albedo_color = Color(0.20, 0.30, 0.27)
	near_material.roughness = 1.0
	var far_material := StandardMaterial3D.new()
	far_material.albedo_color = Color(0.26, 0.35, 0.39)
	far_material.roughness = 1.0
	var far_light_material := StandardMaterial3D.new()
	far_light_material.albedo_color = Color(0.34, 0.42, 0.45)
	far_light_material.roughness = 1.0
	# 三道连续的折面山脊比孤立的山峰更自然，也能让入口轴保持有层次的远望。
	_distant_ridge(58.0, 18.0, [Vector2(-190, 0), Vector2(-160, 14), Vector2(-134, 7), Vector2(-110, 30), Vector2(-82, 13), Vector2(-54, 25), Vector2(-25, 9), Vector2(0, 24), Vector2(24, 8), Vector2(52, 31), Vector2(78, 13), Vector2(106, 28), Vector2(136, 8), Vector2(162, 20), Vector2(190, 0)], near_material)
	_distant_ridge(105.0, 22.0, [Vector2(-210, 0), Vector2(-175, 27), Vector2(-144, 16), Vector2(-112, 43), Vector2(-78, 20), Vector2(-43, 38), Vector2(-12, 14), Vector2(22, 46), Vector2(55, 22), Vector2(88, 42), Vector2(122, 18), Vector2(158, 36), Vector2(188, 12), Vector2(210, 0)], far_material)
	_distant_ridge(162.0, 26.0, [Vector2(-220, 0), Vector2(-190, 37), Vector2(-160, 22), Vector2(-126, 54), Vector2(-89, 25), Vector2(-52, 47), Vector2(-18, 19), Vector2(18, 58), Vector2(54, 31), Vector2(92, 63), Vector2(128, 28), Vector2(164, 52), Vector2(196, 24), Vector2(220, 0)], far_light_material)
	# 两侧成簇的松林剪影，中心谷口保持通透，庭院边缘到远山之间有尺度过渡。
	var pine_positions: Array[Vector3] = []
	for x: float in [-35.0, -30.0, -25.0, -20.0, -15.0, -10.0, 10.0, 15.0, 20.0, 25.0, 30.0, 35.0]:
		pine_positions.append(Vector3(x, 0.0, 28.0 + fmod(absf(x) * 1.7, 9.0)))
	for x: float in [-78.0, -69.0, -60.0, -51.0, -42.0, -33.0, -24.0, 24.0, 33.0, 42.0, 51.0, 60.0, 69.0, 78.0]:
		pine_positions.append(Vector3(x, 0.0, 61.0 + fmod(absf(x) * 0.8, 15.0)))
	for index in range(pine_positions.size()):
		var base: Vector3 = pine_positions[index]
		var height := 4.0 + fmod(float(index) * 1.73, 4.8)
		_distant_pine(base, height, 1.25 + height * 0.16, index % 3 == 0)


func _distant_ridge(center_z: float, depth: float, profile: Array[Vector2], material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(profile.size() - 1):
		var left: Vector2 = profile[index]
		var right: Vector2 = profile[index + 1]
		var front_left := Vector3(left.x, -0.18, center_z)
		var front_peak_left := Vector3(left.x, left.y, center_z)
		var front_peak_right := Vector3(right.x, right.y, center_z)
		var front_right := Vector3(right.x, -0.18, center_z)
		var back_left := front_left + Vector3(0.0, 0.0, depth)
		var back_peak_left := front_peak_left + Vector3(0.0, 0.0, depth)
		var back_peak_right := front_peak_right + Vector3(0.0, 0.0, depth)
		var back_right := front_right + Vector3(0.0, 0.0, depth)
		# 前后两面与脊线斜面组成浅体量，天空不会透过折面消失。
		for vertex: Vector3 in [front_left, front_peak_right, front_right, front_left, front_peak_left, front_peak_right,
			back_left, back_right, back_peak_right, back_left, back_peak_right, back_peak_left,
			front_peak_left, back_peak_left, back_peak_right, front_peak_left, back_peak_right, front_peak_right]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var ridge := MeshInstance3D.new()
	ridge.name = "distant_mountain_ridge"
	ridge.mesh = surface.commit()
	ridge.material_override = material
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(ridge)


func _distant_pine(base: Vector3, height: float, radius: float, lighter: bool) -> void:
	var trunk := MeshInstance3D.new()
	trunk.name = "distant_pine_trunk"
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.14
	trunk_mesh.bottom_radius = 0.20
	trunk_mesh.height = height * 0.42
	trunk_mesh.radial_segments = 7
	trunk.mesh = trunk_mesh
	trunk.position = base + Vector3(0.0, height * 0.21, 0.0)
	trunk.material_override = _material(BARK, OAK)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(trunk)
	var crown := MeshInstance3D.new()
	crown.name = "distant_pine_crown"
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.02
	crown_mesh.bottom_radius = radius
	crown_mesh.height = height * 0.82
	crown_mesh.radial_segments = 8
	crown.mesh = crown_mesh
	crown.position = base + Vector3(0.0, height * 0.58, 0.0)
	var foliage := StandardMaterial3D.new()
	foliage.albedo_color = Color(0.34, 0.43, 0.32) if lighter else Color(0.15, 0.25, 0.21)
	foliage.roughness = 1.0
	crown.material_override = foliage
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(crown)


# ---------------------------------------------------------------------------
# 主展厅：连续 20 x 11.5 m 挑高空间，环幕展墙 + 漂浮天窗格栅
# ---------------------------------------------------------------------------


func _build_grand_gallery() -> void:
	const HALL_H := 7.6
	# 一整座展厅的两面长墙取代白盒一、白盒二各自的封闭小房间。
	kit.wall_with_openings("grand_gallery_west", Vector3(-10.0, 0.0, -3.0), Vector3(-10.0, 0.0, 8.5),
		HALL_H, 0.32, WALL, [{"offset": 4.2, "width": 2.6, "bottom": 2.8, "top": 5.4}], true, "white_paint", "stone_trim")
	kit.wall_with_openings("grand_gallery_east", Vector3(10.0, 0.0, 8.5), Vector3(10.0, 0.0, -3.0),
		HALL_H, 0.32, CONCRETE, [{"offset": 4.0, "width": 3.2, "bottom": 2.5, "top": 5.8}], true, "stone_base", "stone_trim")
	# 入口上方不封墙，展厅保持通透；顶棚由两翼厚檐与中央光廊组成。
	kit.ceiling_rect("grand_gallery_ceiling_w", Rect2(-10.0, -3.0, 7.8, 11.5), HALL_H, 0.22, CEIL)
	kit.ceiling_rect("grand_gallery_ceiling_e", Rect2(2.2, -3.0, 7.8, 11.5), HALL_H, 0.22, CEIL)
	kit.ceiling_rect("grand_gallery_ceiling_n", Rect2(-2.2, -3.0, 4.4, 2.1), HALL_H, 0.22, CEIL)
	kit.ceiling_rect("grand_gallery_ceiling_s", Rect2(-2.2, 6.6, 4.4, 1.9), HALL_H, 0.22, CEIL)
	kit.skylight("grand_gallery_skylight", Vector3(0.0, HALL_H + 0.03, 2.35), Vector2(4.4, 7.5), GLASS, METAL, 4)
	_skylight_curb("grand_gallery_skylight_curb", Vector3(0.0, HALL_H + 0.03, 2.35), Vector2(4.4, 7.5), HALL_H, -0.12)
	_ceiling_cove("grand_gallery_cove", Vector2(4.4, 7.5), Vector3(0.0, HALL_H - 0.02, 2.35))
	# 胡桃木与深钢交错的可见顶棚肋片，拉出横向尺度并显出天窗深度。
	for x: float in [-8.7, -7.0, -5.3, -3.6, 3.6, 5.3, 7.0, 8.7]:
		kit.beam_between("grand_gallery_ceiling_rib", Vector3(x, 7.42, -2.55), Vector3(x, 7.42, 8.05),
			0.11, OAK if int(absf(x) * 10.0) % 2 == 0 else DARK_STEEL, false, 0.13)
	for z: float in [-0.85, 0.25, 1.35, 2.45, 3.55, 4.65, 5.75]:
		kit.chamfer_box(architecture, "gallery_skylight_crossbeam", Vector3(0.0, 7.48, z),
			Vector3(4.48, 0.075, 0.075), BRASS, 0.008, false, Vector3.ZERO, false)
	# 入口一侧的朱砂色展墙与另一侧的铜色展屏，把主题从白盒陈列转为材质展场。
	kit.chamfer_box(architecture, "gallery_cinnabar_wall", Vector3(-9.78, 3.1, 0.15),
		Vector3(0.12, 4.9, 6.6), "accent_rust", 0.025, false, Vector3.ZERO, false)
	for z: float in [-2.7, -1.5, -0.3, 0.9, 2.1, 3.3]:
		kit.detail_box(architecture, "gallery_cinnabar_groove", Vector3(-9.70, 3.1, z),
			Vector3(0.035, 4.62, 0.045), BRASS, Vector3.ZERO, false, false)
	kit.chamfer_box(architecture, "gallery_bronze_screen_header", Vector3(9.78, 5.0, 1.1),
		Vector3(0.16, 0.24, 8.1), BRASS, 0.025, false, Vector3.ZERO, false)
	# 26 根弧形竖肋围出可穿行的器物剧场，观众绕行时反复看到主厅和天窗。
	for index in range(26):
		var angle := deg_to_rad(-116.0 + 232.0 * float(index) / 25.0)
		var radius := 4.15
		var position := Vector3(sin(angle) * radius, 2.05, 2.15 + cos(angle) * radius)
		var yaw := rad_to_deg(angle) + 90.0
		var slat_height := 3.25 + 0.45 * cos(angle * 1.6)
		_chamfer("gallery_crescent_slat", position, Vector3(0.095, slat_height, 0.16),
			"patina_bronze" if index % 4 != 0 else OAK_LIGHT, 0.018, yaw)
	# 地面以同心弧线指向主装置，作为章节点之间的导向，不再靠短门洞分房。
	for radius: float in [1.45, 1.72, 4.25, 4.50]:
		for index in range(48):
			var angle := deg_to_rad(-128.0 + 256.0 * float(index) / 47.0)
			var point := Vector3(sin(angle) * radius, 0.024, 2.15 + cos(angle) * radius)
			_detail("gallery_floor_arc", point, Vector3(0.016, 0.012, 0.16), BRASS, -rad_to_deg(angle))
	# 一组悬浮铜环占据挑高中心，形成入馆第一眼的立体焦点。
	for spec: Array in [[1.45, 4.9, Vector3(90.0, 0.0, 0.0)], [1.9, 5.6, Vector3(0.0, 0.0, 0.0)], [1.15, 6.3, Vector3(90.0, 28.0, 0.0)]]:
		var loop := MeshInstance3D.new()
		loop.name = "gallery_suspended_ring"
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = float(spec[0]) - 0.055
		ring_mesh.outer_radius = float(spec[0])
		ring_mesh.rings = 56
		ring_mesh.ring_segments = 12
		loop.mesh = ring_mesh
		loop.material_override = _material(BRASS)
		loop.position = Vector3(0.0, float(spec[1]), 2.15)
		loop.rotation_degrees = spec[2]
		loop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		theme_props.add_child(loop)
	# 墙脚与顶口使用暖石/深钢收边，让长墙在近景仍有构造层次。
	_reveal_z("grand_gallery_dado_w", -10.0, -2.9, 8.4, 1.0, 0.12, 0.0, 0.0, 0.35)
	_reveal_z("grand_gallery_dado_e", 10.0, -2.9, 8.4, -1.0, 0.12, 0.0, 0.0, 0.35)
	_reveal_z("grand_gallery_top_w", -10.0, -2.9, 8.4, 1.0, 0.08, HALL_H)
	_reveal_z("grand_gallery_top_e", 10.0, -2.9, 8.4, -1.0, 0.08, HALL_H)
	add_omni("grand_gallery_fill", Vector3(0.0, 6.4, 1.7), 3.4, 17.0, Color(1.0, 0.91, 0.77), true)
	add_omni("grand_gallery_cinnabar_fill", Vector3(-7.3, 4.1, 0.0), 1.35, 8.5, Color(1.0, 0.68, 0.48), false)
	add_spot("grand_gallery_skylight_shaft", Vector3(0.0, 7.2, 2.35), Vector3(0.6, 1.1, 2.35), 2.7, 9.0, 35.0, Color(0.93, 0.96, 1.0), false, true)


func _build_seq1() -> void:
	kit.wall_with_openings(
		"seq1_west_wall", Vector3(SEQ1_W, 0.0, SEQ1_N), Vector3(SEQ1_W, 0.0, SEQ1_S),
		H_A, T_WALL, WALL, [{"offset": 1.1, "width": 4.0, "bottom": 3.3, "top": 4.05}],
		true, "white_paint", "white_paint"
	)
	kit.wall_z("seq1_east_wall", SEQ1_E, SEQ1_N, SEQ1_S, 0.0, H_A, T_WALL, WALL, true)
	kit.wall_with_openings(
		"seq1_north_wall", Vector3(SEQ1_W, 0.0, SEQ1_N), Vector3(SEQ1_E, 0.0, SEQ1_N),
		H_A, T_WALL, WALL, [{"offset": 6.8, "width": 2.6, "bottom": 0.0, "top": 2.5}],
		true, "white_paint", "stone_trim"
	)
	_line_opening("seq1_north_lining", Vector3(SEQ1_W, 0.0, SEQ1_N), Vector3(SEQ1_E, 0.0, SEQ1_N), 6.8, 2.6, 0.0, 2.5, T_WALL)
	kit.ceiling_rect("seq1_ceiling", Rect2(SEQ1_W, SEQ1_N, 13.0, 6.0), H_A, T_CEIL, CEIL)
	# 高侧窗：玻璃 + 竖梃 + 石窗台，从这里进天光，墙上留一条亮带
	kit.box(architecture, "seq1_high_glass", Vector3(SEQ1_W, 3.675, 5.6), Vector3(0.05, 0.72, 4.0), GLASS, false)
	kit.chamfer_box(architecture, "seq1_high_sill", Vector3(SEQ1_W + 0.04, 3.31, 5.6),
		Vector3(0.5, 0.06, 4.1), LIMESTONE, 0.008, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "seq1_high_head", Vector3(SEQ1_W + 0.04, 4.04, 5.6),
		Vector3(0.5, 0.06, 4.1), DARK_STEEL, 0.008, false, Vector3.ZERO, false)
	for z: float in [4.2, 5.0, 5.8, 6.6]:
		kit.box(architecture, "seq1_high_mullion", Vector3(SEQ1_W + 0.02, 3.675, z), Vector3(0.08, 0.78, 0.045), DARK_STEEL, false)
	# 墙裙与天花阴影缝（细缝）+ 1.2 m 板缝交给材质 shader。
	_reveal_z("seq1_dado_w", SEQ1_W, 2.5, 8.5, 1.0)
	_reveal_z("seq1_dado_e", SEQ1_E, 2.5, 8.5, -1.0)
	_reveal_x("seq1_dado_n", SEQ1_N, -6.5, 0.3, 1.0)
	_reveal_x("seq1_dado_n", SEQ1_N, 2.9, 6.5, 1.0)
	_reveal_x("seq1_dado_s", SEQ1_S, -6.5, -2.5, -1.0)
	_reveal_x("seq1_dado_s", SEQ1_S, 2.5, 6.5, -1.0)
	_reveal_z("seq1_top_w", SEQ1_W, 2.55, 8.45, 1.0, 0.06, H_A)
	_reveal_z("seq1_top_e", SEQ1_E, 2.55, 8.45, -1.0, 0.06, H_A)
	_reveal_x("seq1_top_n", SEQ1_N, -6.45, 6.45, 1.0, 0.06, H_A)
	_reveal_x("seq1_top_s", SEQ1_S, -6.45, 6.45, -1.0, 0.06, H_A)
	# 天花轨道：与 shader 板缝方向对齐，灯头可见。
	kit.beam_between("seq1_track_w", Vector3(-2.4, H_A - 0.08, 3.0), Vector3(-2.4, H_A - 0.08, 8.0), 0.038, METAL, false, 0.042)
	kit.beam_between("seq1_track_e", Vector3(2.6, H_A - 0.08, 3.0), Vector3(2.6, H_A - 0.08, 8.0), 0.038, METAL, false, 0.042)
	for z: float in [3.9, 5.6, 7.3]:
		_track_fixture(Vector3(-2.4, H_A - 0.14, z), Vector3(SEQ1_W + 0.4, 1.9, z))
		_track_fixture(Vector3(2.6, H_A - 0.14, z), Vector3(SEQ1_E - 0.4, 1.9, z))


# ---------------------------------------------------------------------------
# 白盒二：10 x 5.5 m，3.2 m 低顶，方形天窗光池 + 深蓝展墙
# ---------------------------------------------------------------------------


func _build_seq2() -> void:
	kit.wall_z("seq2_west_wall", SEQ2_W, SEQ2_N, SEQ1_N, 0.0, H_B, T_WALL, WALL, true)
	kit.wall_z("seq2_east_wall", SEQ2_E, SEQ2_N, SEQ1_N, 0.0, H_B, T_WALL, WALL, true)
	# 南墙与白盒一共用、北墙与高厅共用，分别由 _build_seq1 / _build_tall_room 建造。
	kit.ceiling_rect("seq2_ceiling_w", Rect2(-5.0, -3.0, 3.9, 5.5), H_B, T_CEIL, CEIL)
	kit.ceiling_rect("seq2_ceiling_e", Rect2(1.1, -3.0, 3.9, 5.5), H_B, T_CEIL, CEIL)
	kit.ceiling_rect("seq2_ceiling_n", Rect2(-1.1, -3.0, 2.2, 1.65), H_B, T_CEIL, CEIL)
	kit.ceiling_rect("seq2_ceiling_s", Rect2(-1.1, 0.85, 2.2, 1.65), H_B, T_CEIL, CEIL)
	kit.skylight("seq2_skylight", Vector3(0.0, H_B + 0.02, -0.25), Vector2(2.2, 2.2), GLASS, METAL, 4)
	_skylight_curb("seq2_skylight_curb", Vector3(0.0, H_B + 0.02, -0.25), Vector2(2.2, 2.2), H_B, -0.09)
	_ceiling_cove("seq2_cove", Vector2(2.2, 2.2), Vector3(0.0, H_B - 0.015, -0.25))
	# 深蓝展墙：白盒二唯一的颜色，给低空间一个焦点。墙板前留 4 cm 缝，
	# 底部以浅石基座收边，避免大块纯色直接落地；顶部加一条 12 mm 灯槽洗墙。
	kit.chamfer_box(architecture, "seq2_blue_wall", Vector3(SEQ2_E - 0.16, 1.35, -0.25),
		Vector3(0.06, 2.6, 4.6), BLUE, 0.010, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "seq2_blue_base", Vector3(SEQ2_E - 0.17, 0.08, -0.25),
		Vector3(0.14, 0.16, 4.7), LIMESTONE, 0.008, false, Vector3.ZERO, false)
	for z: float in [-2.3, 1.8]:
		kit.detail_box(architecture, "seq2_blue_reveal", Vector3(SEQ2_E - 0.20, 1.38, z),
			Vector3(0.018, 2.52, 0.018), JOINT, Vector3.ZERO, false, false)
	kit.detail_box(architecture, "seq2_blue_top", Vector3(SEQ2_E - 0.19, 2.66, -0.25),
		Vector3(0.10, 0.045, 4.66), BRASS, Vector3.ZERO, false, false)
	kit.detail_box(architecture, "seq2_blue_light", Vector3(SEQ2_E - 0.21, 2.62, -0.25),
		Vector3(0.015, 0.018, 4.4), SOFT, Vector3.ZERO, false, false)
	# 墙裙 / 阴影缝
	_reveal_z("seq2_dado_w", SEQ2_W, -3.0, 2.5, 1.0)
	_reveal_z("seq2_dado_e", SEQ2_E, -3.0, 2.5, -1.0)
	_reveal_x("seq2_dado_s", SEQ1_N, -5.0, 0.3, -1.0)
	_reveal_x("seq2_dado_s", SEQ1_N, 2.9, 5.0, -1.0)
	_reveal_x("seq2_dado_n", SEQ2_N, -5.0, -1.8, 1.0)
	_reveal_x("seq2_dado_n", SEQ2_N, 1.8, 5.0, 1.0)
	_reveal_z("seq2_top_w", SEQ2_W, -2.95, 2.45, 1.0, 0.05, H_B)
	_reveal_z("seq2_top_e", SEQ2_E, -2.95, 2.45, -1.0, 0.05, H_B)
	# 低顶下的细轨道，把光池与深蓝墙收边
	kit.beam_between("seq2_track", Vector3(-2.8, H_B - 0.08, -1.9), Vector3(2.8, H_B - 0.08, -1.9), 0.038, METAL, false, 0.042)
	for x: float in [-1.9, 0.0, 1.9]:
		_track_fixture(Vector3(x, H_B - 0.14, -1.9), Vector3(x, 0.0, 1.6))


# ---------------------------------------------------------------------------
# 高厅：16 x 9 m，6.4 m 高，西侧 5 m 高窗 + 中央 7 m 长条天窗
# ---------------------------------------------------------------------------


func _build_tall_room() -> void:
	kit.wall_with_openings(
		"tall_west_wall", Vector3(TALL_W, 0.0, TALL_N), Vector3(TALL_W, 0.0, SEQ2_N),
		H_C, T_WALL, WALL, [{"offset": 1.8, "width": 5.0, "bottom": 3.6, "top": 5.9}]
	)
	kit.wall_x("tall_north_wall", TALL_N, TALL_W, TALL_E, 0.0, H_C, T_WALL, WALL, true)
	kit.wall_with_openings(
		"tall_south_wall", Vector3(TALL_W, 0.0, SEQ2_N), Vector3(TALL_E, 0.0, SEQ2_N),
		H_C, T_WALL, WALL, [{"offset": 6.2, "width": 3.6, "bottom": 0.0, "top": 2.8}]
	)
	# 高厅东墙同时也是内院西墙：7.4 m 高混凝土墙，开 4 m 偏轴门洞。
	kit.wall_with_openings(
		"court_west_wall", Vector3(TALL_E, 0.0, TALL_N), Vector3(TALL_E, 0.0, COURT_S),
		H_COURT, 0.4, CONCRETE, [{"offset": 1.5, "width": 4.0, "bottom": 0.0, "top": 4.2}],
		true, "stone_base", "stone_trim"
	)
	# 旧版用 0.5 m 深的黑色金属条包门洞，近景是两道黑墙。改成 22 mm 深钢
	# 收边 + 石质门套；两侧饰条在 Gate 8 由橡木改为浅灰石材，与白盒配色一致。
	_line_opening("court_portal_lining", Vector3(TALL_E, 0.0, TALL_N), Vector3(TALL_E, 0.0, COURT_S), 1.5, 4.0, 0.0, 4.2, 0.4)
	for z: float in [-10.5, -6.5]:
		kit.detail_box(architecture, "court_portal_jamb", Vector3(TALL_E - 0.205, 2.1, z),
			Vector3(0.014, 4.24, 0.06), STONE_TRIM, Vector3.ZERO, false, false)
	# 西侧高窗玻璃与竖梃
	kit.box(architecture, "tall_high_glass", Vector3(TALL_W, 4.75, -7.7), Vector3(0.05, 2.3, 5.0), GLASS, false)
	kit.chamfer_box(architecture, "tall_high_sill", Vector3(TALL_W + 0.05, 3.62, -7.7),
		Vector3(0.55, 0.08, 5.1), LIMESTONE, 0.010, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "tall_high_head", Vector3(TALL_W + 0.05, 5.88, -7.7),
		Vector3(0.55, 0.08, 5.1), DARK_STEEL, 0.010, false, Vector3.ZERO, false)
	for z: float in [-9.8, -8.5, -7.2, -5.9]:
		kit.box(architecture, "tall_high_mullion", Vector3(TALL_W + 0.03, 4.75, z), Vector3(0.07, 2.34, 0.045), DARK_STEEL, false)
	# 6.4 m 天花板，中间一条 1.4 x 7 m 的条形天窗
	kit.ceiling_rect("tall_ceiling_w", Rect2(-8.0, -12.0, 7.3, 9.0), H_C, T_CEIL, CEIL)
	kit.ceiling_rect("tall_ceiling_e", Rect2(0.7, -12.0, 7.3, 9.0), H_C, T_CEIL, CEIL)
	kit.ceiling_rect("tall_ceiling_n", Rect2(-0.7, -12.0, 1.4, 1.0), H_C, T_CEIL, CEIL)
	kit.ceiling_rect("tall_ceiling_s", Rect2(-0.7, -4.0, 1.4, 1.0), H_C, T_CEIL, CEIL)
	kit.skylight("tall_skylight", Vector3(0.0, H_C + 0.02, -7.5), Vector2(1.4, 7.0), GLASS, METAL, 2)
	_skylight_curb("tall_skylight_curb", Vector3(0.0, H_C + 0.02, -7.5), Vector2(1.4, 7.0), H_C, -0.10)
	_ceiling_cove("tall_cove", Vector2(1.4, 7.0), Vector3(0.0, H_C - 0.015, -7.5))
	for z: float in [-10.2, -8.9, -7.6, -6.3, -5.0]:
		kit.box(architecture, "tall_skylight_crossbar", Vector3(0.0, H_C + 0.065, z), Vector3(1.5, 0.05, 0.06), DARK_STEEL, false)
	# 东侧混凝土墙（内院西墙）的竖向模板缝与黄铜滴水线，
	# 让 7 m 高的大墙在高窗和门洞之间仍有构造细节。
	for z: float in [-11.4, -5.6, -3.8]:
		kit.detail_box(architecture, "tall_east_seam", Vector3(TALL_E - 0.203, 3.2, z),
			Vector3(0.014, 5.9, 0.018), JOINT, Vector3.ZERO, false, false)
	kit.detail_box(architecture, "tall_east_drip", Vector3(TALL_E - 0.206, 5.95, -7.5),
		Vector3(0.02, 0.045, 8.6), BRASS, Vector3.ZERO, false, false)
	# 墙裙、天花阴影缝（细缝）
	_reveal_z("tall_dado_w", TALL_W, -11.95, -3.05, 1.0)
	_reveal_z("tall_dado_e", TALL_E, -11.95, -10.55, -1.0, 0.12, 0.0, 0.0, 0.4)
	_reveal_z("tall_dado_e", TALL_E, -6.45, -3.05, -1.0, 0.12, 0.0, 0.0, 0.4)
	_reveal_x("tall_dado_n", TALL_N, -7.95, 7.95, 1.0)
	_reveal_x("tall_dado_s", SEQ2_N, -7.95, -1.8, -1.0)
	_reveal_x("tall_dado_s", SEQ2_N, 1.8, 7.95, -1.0)
	_reveal_z("tall_top_w", TALL_W, -11.95, -3.05, 1.0, 0.06, H_C)
	_reveal_x("tall_top_n", TALL_N, -7.95, 7.95, 1.0, 0.06, H_C)
	_reveal_x("tall_top_s", SEQ2_N, -7.95, 7.95, -1.0, 0.06, H_C)
	# 天花轨道与灯具（与 shader 板缝方向对齐）
	kit.beam_between("tall_track_w", Vector3(-4.6, H_C - 0.09, -4.0), Vector3(-4.6, H_C - 0.09, -11.0), 0.038, METAL, false, 0.042)
	kit.beam_between("tall_track_e", Vector3(4.6, H_C - 0.09, -4.0), Vector3(4.6, H_C - 0.09, -11.0), 0.038, METAL, false, 0.042)
	for z: float in [-4.8, -7.5, -10.2]:
		_track_fixture(Vector3(-4.6, H_C - 0.15, z), Vector3(TALL_W + 0.6, 2.2, z))
		_track_fixture(Vector3(4.6, H_C - 0.15, z), Vector3(2.0, 0.6, -7.5))
	# 天窗光带下的地面收边
	kit.box(architecture, "tall_floor_inlay", Vector3(0.0, 0.014, -7.5), Vector3(2.6, 0.02, 7.2), LIMESTONE, false)
	# 高厅转为“器物剧场”：墨青主壁、金属月相浮雕和围绕中央展位的圆形台阶。
	kit.chamfer_box(architecture, "artifact_theatre_backdrop", Vector3(0.0, 3.12, TALL_N + 0.26),
		Vector3(11.6, 5.2, 0.14), "accent_blue", 0.035, false, Vector3.ZERO, false)
	for x: float in [-5.25, 5.25]:
		kit.chamfer_box(architecture, "artifact_theatre_pilaster", Vector3(x, 3.1, TALL_N + 0.36),
			Vector3(0.14, 5.4, 0.24), BRASS, 0.015, false, Vector3.ZERO, false)
	for radius: float in [1.35, 1.75, 2.15]:
		var wall_ring := MeshInstance3D.new()
		wall_ring.name = "artifact_theatre_halo"
		var halo_mesh := TorusMesh.new()
		halo_mesh.inner_radius = radius - 0.035
		halo_mesh.outer_radius = radius
		halo_mesh.rings = 48
		halo_mesh.ring_segments = 10
		wall_ring.mesh = halo_mesh
		wall_ring.material_override = _material(BRASS)
		wall_ring.position = Vector3(0.0, 3.0, TALL_N + 0.42)
		wall_ring.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		theme_props.add_child(wall_ring)
	# 低矮层台把高厅中心的展品抬进天窗光带，而观众仍可从四侧接近。
	for spec: Array in [[2.85, 0.08, 0.10, STONE_BASE], [2.55, 0.18, 0.08, LIMESTONE], [2.25, 0.26, 0.05, BRASS]]:
		var tier := MeshInstance3D.new()
		tier.name = "artifact_theatre_tier"
		var tier_mesh := CylinderMesh.new()
		tier_mesh.top_radius = float(spec[0])
		tier_mesh.bottom_radius = float(spec[0])
		tier_mesh.height = float(spec[2])
		tier_mesh.radial_segments = 64
		tier.mesh = tier_mesh
		tier.material_override = _material(str(spec[3]))
		tier.position = Vector3(0.0, float(spec[1]) + float(spec[2]) * 0.5, -7.5)
		theme_props.add_child(tier)


# ---------------------------------------------------------------------------
# 偏轴雕塑内院：12 x 9 m，7.4 m 混凝土墙，格栅天窗 + 高侧窗 + 石台
# ---------------------------------------------------------------------------


func _build_courtyard() -> void:
	# 南墙：下部实墙挂展，上部 8 m 水平高侧窗
	kit.wall_with_openings(
		"court_south_wall", Vector3(COURT_W, 0.0, COURT_S), Vector3(COURT_E, 0.0, COURT_S),
		H_COURT, 0.4, CONCRETE, [{"offset": 2.0, "width": 8.0, "bottom": 5.0, "top": 6.5}]
	)
	kit.box(architecture, "court_south_glass", Vector3(14.0, 5.75, COURT_S), Vector3(8.0, 1.5, 0.05), GLASS, false)
	for x: float in [10.0, 12.0, 14.0, 16.0, 18.0]:
		kit.box(architecture, "court_south_mullion", Vector3(x, 5.75, COURT_S), Vector3(0.07, 1.56, 0.14), METAL, false)
	kit.box(architecture, "court_south_head", Vector3(14.0, 6.53, COURT_S), Vector3(8.1, 0.1, 0.44), METAL, false)
	kit.box(architecture, "court_south_sill", Vector3(14.0, 4.96, COURT_S), Vector3(8.1, 0.1, 0.44), LIMESTONE, false)
	# 北侧：夹层楼板下 3.58 m 实墙，形成内院的取景底景
	kit.wall_x("court_north_wall", TALL_N, COURT_W, COURT_E, 0.0, 3.58, T_WALL, CONCRETE, true)
	kit.chamfer_box(architecture, "court_north_cap", Vector3(14.0, 3.52, TALL_N),
		Vector3(12.2, 0.04, 0.42), STONE_TRIM, 0.008, false, Vector3.ZERO, false)
	# 天窗格栅：玻璃 + 主框 + 双向格栅。格栅压条整体抬到玻璃面以上，
	# 吊杆收到玻璃以下，修掉框/玻璃互穿的闪烁。Gate 8：玻璃面从 -60 mm 抬到
	# -20 mm，与 140 mm 石压顶翻边对齐，收边框不再悬在玻璃上方。
	kit.skylight("court_skylight", Vector3(14.0, H_COURT - 0.02, -7.5), Vector2(11.6, 8.6), GLASS, METAL, 6)
	_skylight_curb("court_skylight_curb", Vector3(14.0, H_COURT - 0.06, -7.5), Vector2(11.6, 8.6), H_COURT, 0.14)
	for z: float in [-10.6, -9.3, -8.0, -6.7, -5.4, -4.1]:
		kit.box(architecture, "court_skylight_crossbar", Vector3(14.0, H_COURT + 0.015, z), Vector3(11.46, 0.06, 0.06), DARK_STEEL, false)
	# 深色遮阳格栅：宽间距，让光仍成条落下，同时把天窗从一块亮玻璃变成
	# 有构造的顶棚（内院天光最容易整面过曝）。
	_skylight_grille("court_skylight_grille", Vector3(14.0, H_COURT - 0.20, -7.5), Vector2(11.3, 8.3), 0.62)
	# 周边墙裙凹缝（细缝）
	_reveal_x("court_dado_s", COURT_S, 8.2, 19.8, -1.0, 0.12, 0.0, 0.0, 0.4)
	_reveal_z("court_dado_e", COURT_E, -11.95, -3.2, -1.0, 0.12, 0.0, 0.0, 0.4)
	_reveal_x("court_dado_n", TALL_N, 8.2, 19.8, 1.0, 0.12)
	# 夹层出挑：fascia 与灯槽在楼梯洞口两侧断开，不再横穿梯段。
	kit.chamfer_box(architecture, "mezz_fascia", Vector3(12.95, 3.73, MEZZ_S - 0.02),
		Vector3(9.9, 0.34, 0.12), WHITE_PAINT, 0.010, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "mezz_fascia_landing", Vector3(19.73, 3.73, MEZZ_S - 0.02),
		Vector3(0.46, 0.34, 0.12), WHITE_PAINT, 0.010, false, Vector3.ZERO, false)
	kit.detail_box(architecture, "mezz_soffit_light", Vector3(12.8, 3.552, MEZZ_S - 0.9),
		Vector3(9.6, 0.028, 0.10), SOFT, Vector3.ZERO, false, false)
	kit.box(architecture, "mezz_soffit", Vector3(14.0, 3.565, -11.22), Vector3(11.7, 0.02, 1.58), WHITE_PAINT, false)
	# 楼梯口地面收边与东墙脚的暗缝灯槽（解决楼梯下死黑，同时解释 0.24 m 墙缝）。
	kit.box(architecture, "court_stair_landing", Vector3(18.9, 0.011, -4.0), Vector3(2.15, 0.018, 1.3), LIMESTONE, false)
	kit.detail_box(architecture, "stair_wall_reveal_light", Vector3(19.775, 0.06, -7.5),
		Vector3(0.028, 0.05, 5.7), SOFT, Vector3.ZERO, false, false)
	# 夹层下壁龛：0.45 m 深的混凝土凹龛 + 顶部暖光灯槽，圆环雕塑落在石台上。
	kit.chamfer_box(architecture, "niche_back", Vector3(9.72, 1.72, TALL_N + 0.10),
		Vector3(2.9, 3.44, 0.06), CONCRETE, 0.012, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "niche_jamb", Vector3(9.72 + side * 1.44, 1.72, TALL_N + 0.31),
			Vector3(0.12, 3.44, 0.46), CONCRETE, 0.010, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "niche_head", Vector3(9.72, 3.43, TALL_N + 0.31),
		Vector3(3.0, 0.10, 0.48), CONCRETE, 0.010, false, Vector3.ZERO, false)
	kit.detail_box(architecture, "niche_light", Vector3(9.72, 3.36, TALL_N + 0.34),
		Vector3(2.72, 0.025, 0.06), SOFT, Vector3.ZERO, false, false)
	kit.chamfer_box(architecture, "niche_sill", Vector3(9.72, 0.12, TALL_N + 0.30),
		Vector3(3.0, 0.24, 0.46), LIMESTONE, 0.010, false, Vector3.ZERO, false)
	# 雕塑庭院加入浅水镜面、踏石与疏朗树阵，形成从高厅向外展翼的停留空间。
	kit.box(architecture, "courtyard_reflecting_pool_bed", Vector3(14.1, 0.07, -10.45), Vector3(5.2, 0.14, 1.65), STONE_BASE, false)
	kit.box(architecture, "courtyard_reflecting_water", Vector3(14.1, 0.145, -10.45), Vector3(4.86, 0.018, 1.31), "water", false, Vector3.ZERO, false)
	for x: float in [11.65, 16.55]:
		kit.chamfer_box(architecture, "courtyard_pool_edge", Vector3(x, 0.16, -10.45), Vector3(0.10, 0.14, 1.64), LIMESTONE, 0.02, false, Vector3.ZERO, false)
	for x: float in [9.2, 18.6]:
		_slender_tree("courtyard_pine", Vector3(x, 0.0, -4.7), 5.8, 1.25, int(x * 31.0))
		_rect_planter("courtyard_tree_bed", Vector3(x, 0.0, -4.7), Vector2(1.7, 1.7), int(x * 67.0), CONCRETE, LIMESTONE)


## 东侧展翼：把偏轴内院扩展成可真正布展的第二个空间，保留天窗序列，
## 以石灰石长墙、凹龛和较低的木顶形成与主高厅不同的观看尺度。
func _build_wing_gallery() -> void:
	kit.floor_rect("wing_gallery_floor", Rect2(20.0, -12.0, 10.0, 9.0), 0.0, T_FLOOR, TERRACE)
	# 与内院共用的西墙在中段开出宽门洞；高位横窗仍可把天光送入内院。
	kit.wall_with_openings(
		"court_east_wall", Vector3(COURT_E, 0.0, TALL_N), Vector3(COURT_E, 0.0, COURT_S),
		H_COURT, 0.4, CONCRETE, [
			{"offset": 3.5, "width": 3.0, "bottom": 4.6, "top": 6.6},
			{"offset": 2.0, "width": 4.4, "bottom": 0.0, "top": 3.55},
		], true, "stone_base", "stone_trim"
	)
	kit.box(architecture, "court_east_glass", Vector3(COURT_E, 5.6, -7.0), Vector3(0.05, 2.0, 3.0), GLASS, false)
	for z: float in [-8.3, -7.0, -5.7]:
		kit.box(architecture, "court_east_mullion", Vector3(COURT_E, 5.6, z), Vector3(0.14, 2.06, 0.07), METAL, false)
	_line_opening("wing_gallery_portal", Vector3(COURT_E, 0.0, TALL_N), Vector3(COURT_E, 0.0, COURT_S), 2.0, 4.4, 0.0, 3.55, 0.4)
	# 翼厅外墙与宽深檐，空间从白盒转为暖石展廊。
	kit.wall_z("wing_gallery_east_wall", 30.0, -12.0, -3.0, 0.0, 5.2, 0.32, LIMESTONE, true)
	kit.wall_x("wing_gallery_north_wall", -12.0, 20.0, 30.0, 0.0, 5.2, 0.32, WALL, true)
	kit.wall_x("wing_gallery_south_wall", -3.0, 20.0, 30.0, 0.0, 5.2, 0.32, WALL, true)
	kit.ceiling_rect("wing_gallery_ceiling_w", Rect2(20.0, -12.0, 3.8, 9.0), 5.2, T_CEIL, CEIL)
	kit.ceiling_rect("wing_gallery_ceiling_e", Rect2(27.4, -12.0, 2.6, 9.0), 5.2, T_CEIL, CEIL)
	kit.ceiling_rect("wing_gallery_ceiling_n", Rect2(23.8, -12.0, 3.6, 1.4), 5.2, T_CEIL, CEIL)
	kit.ceiling_rect("wing_gallery_ceiling_s", Rect2(23.8, -4.4, 3.6, 1.4), 5.2, T_CEIL, CEIL)
	kit.skylight("wing_gallery_skylight", Vector3(25.6, 5.22, -8.2), Vector2(3.6, 6.2), GLASS, METAL, 4)
	_skylight_curb("wing_gallery_skylight_curb", Vector3(25.6, 5.22, -8.2), Vector2(3.6, 6.2), 5.2, -0.10)
	_ceiling_cove("wing_gallery_cove", Vector2(3.6, 6.2), Vector3(25.6, 5.185, -8.2))
	_skylight_grille("wing_gallery_grille", Vector3(25.6, 5.04, -8.2), Vector2(3.35, 5.9), 0.68)
	# 长墙上的节奏性石肋与暖色龛灯，给展品建立尺度和背景。
	for x: float in [21.0, 23.2, 27.8, 29.0]:
		kit.chamfer_box(architecture, "wing_gallery_pilaster", Vector3(x, 2.56, -11.79),
			Vector3(0.12, 4.8, 0.16), STONE_TRIM, 0.012, false, Vector3.ZERO, false)
	for x: float in [21.0, 29.0]:
		kit.chamfer_box(architecture, "wing_gallery_recess", Vector3(x, 2.15, -3.18),
			Vector3(1.5, 3.7, 0.08), BLUE, 0.018, false, Vector3.ZERO, false)
		kit.detail_box(architecture, "wing_gallery_recess_light", Vector3(x, 4.05, -3.22),
			Vector3(1.38, 0.025, 0.08), SOFT, Vector3.ZERO, false, false)
	kit.beam_between("wing_gallery_track", Vector3(21.0, 5.08, -6.0), Vector3(29.0, 5.08, -6.0), 0.04, METAL, false, 0.045)
	for x: float in [22.0, 24.5, 27.0, 29.0]:
		_track_fixture(Vector3(x, 4.96, -6.0), Vector3(x, 1.65, -3.7))
	kit.floor_inset(architecture, "wing_gallery_floor_border", Rect2(20.15, -11.85, 9.7, 8.7), 0.0, 0.10, 0.012, LIMESTONE)
	for x: float in [22.5, 25.0, 27.5]:
		kit.detail_box(architecture, "wing_gallery_floor_brass", Vector3(x, 0.004, -7.5),
			Vector3(0.014, 0.008, 8.4), BRASS, Vector3.ZERO, false, false)


# ---------------------------------------------------------------------------
# 夹层阅读廊：8 x 5.2 m 楼板，木楼梯，玻璃栏板，屋顶天窗光带
# ---------------------------------------------------------------------------


func _build_mezzanine() -> void:
	kit.floor_rect("mezz_floor", Rect2(COURT_W, MEZZ_N, COURT_E - COURT_W, MEZZ_S - MEZZ_N), H_MEZZ, T_MEZZ, FLOOR)
	# 北侧后勤体量的外墙（围合楼下不可达空间，同时作为夹层北墙）
	kit.wall_x("mezz_north_wall", MEZZ_N, COURT_W, COURT_E, 0.0, H_MEZZ_ROOF + 0.2, T_WALL, CONCRETE, true)
	kit.wall_z("mezz_west_wall", COURT_W, MEZZ_N, TALL_N, 0.0, H_MEZZ_ROOF + 0.2, T_WALL, CONCRETE, true)
	kit.wall_z("mezz_east_wall", COURT_E, MEZZ_N, TALL_N, 0.0, H_MEZZ_ROOF + 0.2, T_WALL, CONCRETE, true)
	# 屋顶：7.2 m 下弦，一条 7.2 x 1.2 m 的天窗光带，正好落在阅读桌上
	kit.ceiling_rect("mezz_roof_s", Rect2(8.0, -13.7, 12.0, 1.7), H_MEZZ_ROOF, 0.2, CEIL)
	kit.ceiling_rect("mezz_roof_n", Rect2(8.0, MEZZ_N, 12.0, 0.7), H_MEZZ_ROOF, 0.2, CEIL)
	kit.ceiling_rect("mezz_roof_w", Rect2(8.0, -14.9, 1.2, 1.2), H_MEZZ_ROOF, 0.2, CEIL)
	kit.ceiling_rect("mezz_roof_e", Rect2(16.4, -14.9, 3.6, 1.2), H_MEZZ_ROOF, 0.2, CEIL)
	kit.skylight("mezz_skylight", Vector3(12.8, H_MEZZ_ROOF + 0.02, -14.3), Vector2(7.2, 1.2), GLASS, METAL, 6)
	_skylight_curb("mezz_skylight_curb", Vector3(12.8, H_MEZZ_ROOF + 0.02, -14.3), Vector2(7.2, 1.2), H_MEZZ_ROOF, -0.09)
	_ceiling_cove("mezz_cove", Vector2(7.2, 1.2), Vector3(12.8, H_MEZZ_ROOF - 0.015, -14.3))
	_skylight_grille("mezz_skylight_grille", Vector3(12.8, H_MEZZ_ROOF - 0.16, -14.3), Vector2(6.9, 1.05), 0.5)
	# 夹层北墙与东墙的墙裙（离地 3.9 m）
	_reveal_x("mezz_dado_n", MEZZ_N, 8.2, 19.8, 1.0, 0.12, 0.12, H_MEZZ)
	_reveal_z("mezz_dado_e", COURT_E, MEZZ_N, TALL_N, -1.0, 0.12, 0.12, H_MEZZ)
	_reveal_x("mezz_top_n", MEZZ_N, 8.2, 19.8, 1.0, 0.06, H_MEZZ_ROOF, 0.0, T_WALL)
	_reveal_z("mezz_top_e", COURT_E, MEZZ_N, TALL_N, -1.0, 0.06, H_MEZZ_ROOF, 0.0, T_WALL)
	# 木楼梯：从内院东侧上到夹层南缘。整体离东墙 0.24 m，起步离南墙 1.4 m。
	_build_stair()
	# 楼板边梁 + 石质栏板基座。玻璃/栏杆不再直接立在楼板断面上，
	# 修掉“栏板悬空 + 楼板黑缝”。
	kit.box(architecture, "mezz_edge_curb", Vector3(13.05, H_MEZZ + 0.055, MEZZ_S - 0.055), Vector3(9.8, 0.11, 0.16), LIMESTONE, false)
	kit.box(architecture, "mezz_edge_curb_landing", Vector3(19.7, H_MEZZ + 0.055, MEZZ_S - 0.055), Vector3(0.34, 0.11, 0.16), LIMESTONE, false)
	kit.box(architecture, "mezz_edge_shadow", Vector3(13.05, H_MEZZ - 0.035, MEZZ_S - 0.13), Vector3(9.8, 0.05, 0.03), METAL, false)
	# 玻璃栏板：内院上空一侧，楼梯口断开（17.95 至 19.55 为梯口）。
	_glass_railing("mezz_rail", Vector3(8.2, H_MEZZ + 0.11, MEZZ_S - 0.055), Vector3(17.95, H_MEZZ + 0.11, MEZZ_S - 0.055))
	kit.box(architecture, "mezz_newel_w", Vector3(18.06, H_MEZZ + 0.56, MEZZ_S - 0.055), Vector3(0.10, 1.12, 0.10), METAL, false)
	kit.box(architecture, "mezz_newel_e", Vector3(19.62, H_MEZZ + 0.56, MEZZ_S - 0.055), Vector3(0.10, 1.12, 0.10), METAL, false)
	kit.box(architecture, "mezz_newel_base", Vector3(18.06, H_MEZZ + 0.03, MEZZ_S - 0.055), Vector3(0.2, 0.06, 0.2), "brass_dark", false)
	# 夹层南缘的高差挡台（楼梯口东侧 0.24 m 窄边），避免从墙缝踏空。
	kit.box(architecture, "mezz_edge_parapet", Vector3(19.71, H_MEZZ + 0.24, MEZZ_S - 0.055), Vector3(0.30, 0.48, 0.16), LIMESTONE, false)
	# 夹层天花板轨道
	kit.beam_between("mezz_track", Vector3(9.4, H_MEZZ_ROOF - 0.09, -13.2), Vector3(18.6, H_MEZZ_ROOF - 0.09, -13.2), 0.05, METAL, false, 0.05)
	for x: float in [10.4, 13.0, 15.6, 18.2]:
		_track_fixture(Vector3(x, H_MEZZ_ROOF - 0.15, -13.2), Vector3(x, H_MEZZ, -14.0))
	# 阅读区地毯与压边：浅灰声学毛毡，把两张桌子和书架收进一个柔软的地面区域。
	kit.box(architecture, "mezz_rug", Vector3(13.3, H_MEZZ + 0.012, -13.9), Vector3(8.4, 0.024, 2.7), FELT, false)
	for z: float in [-15.26, -12.54]:
		kit.detail_box(architecture, "mezz_rug_edge", Vector3(13.3, H_MEZZ + 0.013, z),
			Vector3(8.44, 0.026, 0.04), OAK_LIGHT, Vector3.ZERO, false, false)
	# 地毯下再垫一层深色衬边，近景不会出现"地毯直接漂在地板上"的假边。
	kit.box(architecture, "mezz_rug_underlay", Vector3(13.3, H_MEZZ + 0.004, -13.9), Vector3(8.6, 0.008, 2.9), JOINT, false)


# ---------------------------------------------------------------------------
# 楼梯：白漆实心踏步 + 橡木踏面 + 双侧钢梁 + 单侧细杆栏板 + 靠墙扶手
# ---------------------------------------------------------------------------


func _build_stair() -> void:
	var tread := STAIR_RUN / float(STAIR_STEPS)
	var riser := STAIR_RISE / float(STAIR_STEPS)
	var center_x := STAIR_WEST + STAIR_WIDTH * 0.5
	# 实心白漆梯段（封闭踏步，楼梯下不再是黑缝/空腹）。
	for index in range(STAIR_STEPS):
		var top := riser * float(index + 1)
		var z_south := STAIR_START_Z - tread * float(index)
		var z_center := z_south - tread * 0.5
		kit.box(
			architecture, "stair_riser",
			Vector3(center_x, (top - 0.02) * 0.5, z_center),
			Vector3(STAIR_WIDTH, maxf(0.06, top - 0.02), tread), WALL, false
		)
		kit.box(
			architecture, "stair_tread",
			Vector3(center_x, top - 0.025, z_center + 0.014),
			Vector3(STAIR_WIDTH - 0.02, 0.05, tread + 0.05), OAK, false
		)
	# 与可视踏步完全贴合的隐形坡道碰撞。
	var slope := atan2(STAIR_RISE, STAIR_RUN)
	var ramp_length := sqrt(STAIR_RUN * STAIR_RUN + STAIR_RISE * STAIR_RISE)
	var surface_mid := Vector3(center_x, STAIR_RISE * 0.5, STAIR_START_Z - STAIR_RUN * 0.5)
	var ramp_basis := Basis(Vector3.RIGHT, slope)
	kit.add_collision_transform(surface_mid - ramp_basis * Vector3.UP * 0.18, ramp_basis, Vector3(STAIR_WIDTH, 0.36, ramp_length), "mezz_stair_ramp")
	# 两侧钢梁：楼梯与东墙之间留出可见的 0.24 m 暗缝。
	for x: float in [STAIR_WEST + 0.035, STAIR_WEST + STAIR_WIDTH - 0.035]:
		kit.beam_between(
			"stair_stringer", Vector3(x, -0.13, STAIR_START_Z),
			Vector3(x, STAIR_RISE - 0.13, STAIR_START_Z - STAIR_RUN),
			0.07, METAL, false, 0.26
		)
	# 单侧栏板：立柱落在梯梁上，扶手与踏步斜线平行；不再有插进墙里的柱子。
	var rail_x := STAIR_WEST + 0.09
	for step_index: int in [0, 5, 10, 15, 20]:
		var t := float(step_index) / float(STAIR_STEPS)
		var nose_y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		kit.box(architecture, "stair_rail_post", Vector3(rail_x, nose_y + 0.5, z), Vector3(0.055, 1.0, 0.055), METAL, false)
	for index in range(11):
		var t := 0.05 + 0.09 * float(index)
		var nose_y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		kit.box(architecture, "stair_baluster", Vector3(rail_x, nose_y + 0.55, z), Vector3(0.018, 0.86, 0.018), METAL, false)
	kit.beam_between(
		"stair_rail_top", Vector3(rail_x, 1.0, STAIR_START_Z),
		Vector3(rail_x, STAIR_RISE + 1.0, STAIR_START_Z - STAIR_RUN),
		0.05, METAL, false, 0.075
	)
	kit.beam_between(
		"stair_rail_mid", Vector3(rail_x, 0.55, STAIR_START_Z),
		Vector3(rail_x, STAIR_RISE + 0.55, STAIR_START_Z - STAIR_RUN),
		0.026, METAL, false, 0.026
	)
	# 长条的可见 LED 容易在斜视线里形成过曝光斑；楼梯夜光改由下面两盏
	# 低强度补光 + 东墙脚灯槽完成，不在扶手上加自发光条。
	# 靠墙一侧的连续扶手 + 支架（离墙 8 cm，不再埋进墙体）。
	var wall_rail_x := COURT_E - 0.08
	for index in range(5):
		var t := 0.10 + 0.20 * float(index)
		var nose_y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		kit.box(architecture, "stair_wall_bracket", Vector3(COURT_E - 0.035, nose_y + 0.88, z), Vector3(0.09, 0.035, 0.035), METAL, false)
	kit.beam_between(
		"stair_wall_rail", Vector3(wall_rail_x, 0.92, STAIR_START_Z),
		Vector3(wall_rail_x, STAIR_RISE + 0.92, STAIR_START_Z - STAIR_RUN),
		0.045, METAL, false, 0.045
	)
	# 起步柱与顶部收头，都是有明确受力点的构件。
	kit.box(architecture, "stair_newel_base", Vector3(STAIR_WEST + 0.10, 0.03, STAIR_START_Z - 0.02), Vector3(0.2, 0.06, 0.2), "brass_dark", false)
	kit.box(architecture, "stair_newel", Vector3(STAIR_WEST + 0.10, 0.52, STAIR_START_Z - 0.02), Vector3(0.095, 1.04, 0.095), METAL, false)
	kit.box(architecture, "stair_top_newel", Vector3(STAIR_WEST + 0.10, H_MEZZ + 0.51, STAIR_START_Z - STAIR_RUN), Vector3(0.095, 1.02, 0.095), METAL, false)
	# 楼梯口收边：顶部金属压条 + 底部防滑石台，避免踏步直接切进楼板/地面。
	kit.box(architecture, "stair_top_trim", Vector3(center_x, H_MEZZ + 0.008, STAIR_START_Z - STAIR_RUN + 0.10), Vector3(STAIR_WIDTH, 0.016, 0.22), METAL, false)
	kit.box(architecture, "stair_bottom_nosing", Vector3(center_x, 0.012, STAIR_START_Z + 0.04), Vector3(STAIR_WIDTH + 0.1, 0.024, 0.16), OAK_LIGHT, false)
	# 楼梯侧向防坠碰撞：沿坡线 6 段竖向挡板。
	for index in range(6):
		var t := (float(index) + 0.5) / 6.0
		var y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		kit.add_collision_transform(Vector3(STAIR_WEST + 0.05, y + 0.55, z), Basis(), Vector3(0.08, 1.1, STAIR_RUN / 6.0 + 0.08), "stair_rail_collision")


# ---------------------------------------------------------------------------
# 天窗压顶 / 灯槽 / 展板支撑
# ---------------------------------------------------------------------------


func _skylight_curb(node_name: String, center: Vector3, size: Vector2, base_y: float, height: float, material_key: String = WALL) -> void:
	# 正高度：墙顶上的天窗翻边（内院）；负高度：室内吊顶下的天窗暗框。
	# Gate 8：按 kit.skylight 的玻璃/框料实际外沿（size/2 + 35 mm）对齐收边，
	# 四条边改成不重叠的连续环（长边通长、短边接在长边内侧），翻边顶部补一圈
	# 浅石压顶。原来四段互相叠压、内沿与框料差 5 mm，看上去像悬空不对称。
	var up := height >= 0.0
	var curb_h := maxf(absf(height), 0.04)
	var band := 0.09
	var frame_edge := 0.035
	if up:
		var half_x := size.x * 0.5 + frame_edge
		var half_z := size.y * 0.5 + frame_edge
		var curb_y := base_y + curb_h * 0.5
		# 长边（沿 X）通长，短边（沿 Z）只填两长边之间：四条边恰好对接。
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_x", Vector3(center.x, curb_y, center.z + side * (half_z + band * 0.5)),
				Vector3(size.x + frame_edge * 2.0 + band * 2.0, curb_h, band), material_key, false)
			kit.box(architecture, node_name + "_z", Vector3(center.x + side * (half_x + band * 0.5), curb_y, center.z),
				Vector3(band, curb_h, size.y + frame_edge * 2.0), material_key, false)
		# 浅石压顶：内沿外扩 15 mm、外沿内收，顶部收边成为一条完整石线脚。
		var cap_y := base_y + curb_h + 0.015
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_cap_x", Vector3(center.x, cap_y, center.z + side * (half_z + band * 0.5)),
				Vector3(size.x + frame_edge * 2.0 + band * 2.0 + 0.03, 0.03, band + 0.03), LIMESTONE, false)
			kit.box(architecture, node_name + "_cap_z", Vector3(center.x + side * (half_x + band * 0.5), cap_y, center.z),
				Vector3(band + 0.03, 0.03, size.y + frame_edge * 2.0), LIMESTONE, false)
	else:
		# 室内吊顶下的天窗暗框：外沿正好压在吊顶洞口边（size/2），内沿留 90 mm
		# 翻边，四个角是直角接缝，不互相叠压。框顶与吊顶完成面齐平。
		var curb_y := base_y - curb_h * 0.5
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_x", Vector3(center.x, curb_y, center.z + side * (size.y * 0.5 - band * 0.5)),
				Vector3(size.x - band * 2.0, curb_h, band), material_key, false)
			kit.box(architecture, node_name + "_z", Vector3(center.x + side * (size.x * 0.5 - band * 0.5), curb_y, center.z),
				Vector3(band, curb_h, size.y), material_key, false)


func _ceiling_cove(node_name: String, size: Vector2, center: Vector3) -> void:
	# 贴着天窗洞口四周的暗藏灯带，修补低顶/高顶的纯黑边。
	var y := center.y
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, node_name + "_long", Vector3(center.x, y, center.z + side * (size.y * 0.5 + 0.10)), Vector3(size.x + 0.18, 0.022, 0.045), SOFT, false, Vector3.ZERO, false)
		kit.box(architecture, node_name + "_short", Vector3(center.x + side * (size.x * 0.5 + 0.10), y, center.z), Vector3(0.045, 0.022, size.y + 0.18), SOFT, false, Vector3.ZERO, false)


## 天窗下的深色遮阳格栅：沿 X 的长条格栅按 Z 间距批量实例化。
## 宽间距保证光仍成条落下，同时给顶棚构造层次、压掉内院的整面过曝。
func _skylight_grille(node_name: String, center: Vector3, size: Vector2, spacing: float) -> void:
	var count := maxi(2, int(floor(size.y / maxf(spacing, 0.15))) + 1)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, 0.045, 0.055)
	var transforms: Array[Transform3D] = []
	for index in range(count):
		var z := center.z - size.y * 0.5 + size.y * float(index) / float(count - 1)
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(center.x, center.y, z)))
	_prop_multimesh(node_name, mesh, DARK_STEEL, transforms)
	# 两道纵向主梁，把格栅读成结构而不是漂浮的黑条。
	for side: float in [-1.0, 1.0]:
		kit.beam_between(node_name + "_beam", Vector3(center.x + side * (size.x * 0.5 - 0.4), center.y + 0.02, center.z - size.y * 0.5),
			Vector3(center.x + side * (size.x * 0.5 - 0.4), center.y + 0.02, center.z + size.y * 0.5),
			0.06, DARK_STEEL, false, 0.08)


func _build_exhibit_supports() -> void:
	# Gate 7：墙面展品的画框/安装盒/小展签/画灯改在 _dress_wall_art() 里按
	# 真实画面尺寸统一改造（共享 Builder 建完展品后再补），此处保留为空实现。
	pass


# ---------------------------------------------------------------------------
# 灯具 / 光
# ---------------------------------------------------------------------------


func _build_lighting() -> void:
	# 明亮、均匀的阴天天光是底子；重点光负责“不是全馆平光”。
	# Gate 5：fill 提高 25–40%，并用少量关键补光（门厅/内院/楼梯）补暗部；
	# 场馆灯只比 Gate 4 增加 4 盏，避免用灯海换亮度。
	add_omni("vest_fill", Vector3(0.0, 2.62, 10.2), 2.6, 9.0, Color(0.94, 0.96, 1.0), true)
	add_omni("forecourt_fill_west", Vector3(-9.8, 3.2, 17.4), 1.1, 8.0, Color(1.0, 0.82, 0.62), false)
	add_omni("forecourt_fill_east", Vector3(9.8, 3.2, 17.4), 1.1, 8.0, Color(1.0, 0.82, 0.62), false)
	# Gate 8：入口门厅与夹层阅读廊的前景地面在阴影里接近死黑，各补一盏低强度
	# 暖色柔光（不带阴影），把近景地面从纯黑里拉出来。
	add_omni("vest_floor_fill", Vector3(0.0, 1.25, 10.4), 1.0, 6.5, Color(1.0, 0.94, 0.86), false)
	add_omni("mezz_floor_fill", Vector3(13.0, H_MEZZ + 0.85, -12.4), 0.9, 6.0, Color(1.0, 0.93, 0.85), false)
	add_omni("seq1_fill", Vector3(0.0, 5.7, 5.4), 3.8, 15.0, Color(0.95, 0.97, 1.0), true)
	add_omni("seq1_fill_west", Vector3(-4.4, 5.4, 5.2), 2.2, 9.0, Color(0.90, 0.94, 1.0), false)
	add_omni("seq2_fill", Vector3(0.0, 5.0, -0.3), 2.5, 9.0, Color(0.94, 0.97, 1.0), true)
	add_omni("tall_fill", Vector3(0.0, 4.7, -7.4), 3.6, 18.0, Color(0.93, 0.96, 1.0), true)
	add_omni("tall_fill_west", Vector3(-5.6, 4.9, -8.6), 2.4, 11.0, Color(0.88, 0.93, 1.0), false)
	add_omni("court_fill", Vector3(13.8, 5.8, -7.4), 4.2, 18.0, Color(0.92, 0.96, 1.0), true)
	add_omni("wing_gallery_fill", Vector3(25.5, 4.0, -7.5), 2.5, 11.0, Color(1.0, 0.93, 0.83), true)
	add_omni("wing_gallery_wall_fill", Vector3(28.7, 3.0, -6.5), 1.2, 7.5, Color(1.0, 0.84, 0.65), false)
	add_omni("court_niche_fill", Vector3(14.0, 2.9, -11.2), 2.2, 7.0, Color(1.0, 0.93, 0.82), true)
	add_omni("court_low", Vector3(13.6, 2.1, -7.1), 1.8, 9.0, Color(1.0, 0.94, 0.85), false)
	add_omni("stair_fill", Vector3(18.9, 1.95, -7.2), 1.4, 7.0, Color(1.0, 0.93, 0.82), false)
	add_omni("mezz_fill", Vector3(13.0, 5.9, -14.0), 3.3, 12.0, Color(1.0, 0.95, 0.88), true)
	add_omni("mezz_fill_front", Vector3(14.0, 5.9, -11.0), 2.2, 10.0, Color(0.94, 0.97, 1.0), false)
	# 天窗与高侧窗：一条冷光轴，至少让三个空间有明确的光源方向。内院天光
	# 降了 30%：旧值 4.2 的洗墙 spot 把内院整面墙打到过曝。
	add_spot("tall_skylight_shaft", Vector3(0.0, 6.2, -7.5), Vector3(0.35, 0.0, -7.5), 5.0, 9.5, 30.0, Color(0.90, 0.95, 1.0), true, true)
	add_spot("tall_window_sheen", Vector3(-7.5, 5.0, -7.6), Vector3(-1.6, 2.2, -7.6), 2.0, 12.0, 44.0, Color(0.88, 0.93, 1.0), false, true)
	add_spot("court_skylight_shaft", Vector3(13.6, 7.1, -7.6), Vector3(14.05, 0.0, -7.6), 2.8, 10.5, 34.0, Color(0.90, 0.95, 1.0), true, true)
	add_spot("wing_skylight_shaft", Vector3(25.6, 5.0, -8.2), Vector3(26.0, 0.0, -8.2), 2.0, 8.5, 32.0, Color(0.92, 0.96, 1.0), false, true)
	add_spot("court_east_sheen", Vector3(19.5, 5.8, -7.0), Vector3(12.0, 2.0, -7.0), 1.3, 11.0, 40.0, Color(0.88, 0.93, 1.0), false, true)
	add_spot("mezz_skylight_shaft", Vector3(12.8, 7.0, -14.3), Vector3(13.15, H_MEZZ, -14.3), 2.6, 6.5, 46.0, Color(1.0, 0.96, 0.90), false, true)
	add_spot("vest_slot_shaft", Vector3(0.0, 2.92, 10.28), Vector3(0.2, 0.0, 10.28), 2.0, 6.0, 40.0, Color(0.90, 0.95, 1.0), false, true)
	# 立面标牌灯 + 夹层下壁龛洗墙：两盏可见灯头，补足夜间/阴天重点光。
	add_spot("facade_sign_wash", Vector3(0.0, 4.02, 12.62), Vector3(0.0, 3.52, 12.28), 2.2, 5.0, 48.0, Color(1.0, 0.92, 0.78), false, true)
	kit.chamfer_box(theme_props, "facade_sign_light_bar", Vector3(0.0, 4.06, 12.55), Vector3(1.05, 0.06, 0.09), DARK_STEEL, 0.006, false, Vector3.ZERO, false)
	kit.detail_box(theme_props, "facade_sign_light_lens", Vector3(0.0, 4.028, 12.55), Vector3(0.92, 0.014, 0.06), SOFT, Vector3.ZERO, false, false)
	for side: float in [-1.0, 1.0]:
		kit.detail_box(theme_props, "facade_sign_light_arm", Vector3(side * 0.42, 4.06, 12.40), Vector3(0.03, 0.03, 0.34), DARK_STEEL, Vector3.ZERO, false, false)
	add_spot("court_niche_wash", Vector3(12.7, 3.38, -11.35), Vector3(10.0, 1.55, -11.72), 2.0, 4.6, 52.0, Color(1.0, 0.90, 0.76), false, true)
	_track_fixture_geometry(Vector3(12.7, 3.38, -11.35), Vector3(10.0, 1.55, -11.72))
	# 每个展位一盏轨道重点光；墙面锚点加一条可见轨道 + 灯头，光斑落在画面
	# 中心（2.17 m）而不是墙上；其余锚点打下展台。
	var ceilings := {
		"seq1": 7.6,
		"seq2": 7.6,
		"tall_room": H_C,
		"courtyard": H_COURT,
		"mezzanine": H_MEZZ_ROOF,
	}
	for marker: Marker3D in anchors:
		var room := String(marker.get_meta("room", ""))
		var kind := String(marker.get_meta("kind", "plinth"))
		var ceiling_y := float(ceilings.get(room, H_A))
		var base := marker.global_position
		if kind == "wall":
			var forward := -marker.global_transform.basis.z
			var right := marker.global_transform.basis.x
			var head := base + Vector3(0.0, ceiling_y - 0.34, 0.0) + forward * 1.05
			var art_center := base + Vector3(0.0, 2.17, 0.0) + forward * 0.12
			# 沿墙的短轨道：轨道条本身也是可见构造。
			kit.beam_between("art_track", base + Vector3(0.0, ceiling_y - 0.30, 0.0) + forward * 1.02 - right * 1.1,
				base + Vector3(0.0, ceiling_y - 0.30, 0.0) + forward * 1.02 + right * 1.1,
				0.036, METAL, false, 0.042)
			add_spot("anchor_spot", head, art_center, 2.4, 7.0, 26.0, Color(1.0, 0.94, 0.84), false, true)
			_aimed_track_head("anchor_head", head, art_center)
			continue
		var target := base + Vector3(0.16, 0.9, 0.12)
		var light_position := Vector3(base.x, ceiling_y - 0.34, base.z)
		add_spot("anchor_spot", light_position, target, 1.8, 8.0, 34.0, Color(1.0, 0.92, 0.80), false, true)
		_track_fixture_geometry(light_position, target)


# ---------------------------------------------------------------------------
# 家具 / 树木 / 展台等细部
# ---------------------------------------------------------------------------


func _build_props() -> void:
	# Gate 9 阶段 2 hero 替换（见 _bench / _slender_tree）：长凳统一挂
	# authored bench_walnut_01（旧程序化长凳隐藏），入口花池的 2 棵树统一挂
	# tree_lowpoly_01（旧自绘树隐藏）。锚点/房间/动线/碰撞均未改动。
	# 展厅装饰削减：门厅/白盒一/白盒二/高厅/内院只留展台、展墙与灯具，厅内
	# 不再放长凳、树池绿化与地面盆栽；坐具与绿植只出现在入口前庭（approach，
	# z≈15）与夹层阅读廊（mezzanine，y=H_MEZZ）两处非展厅空间。
	# 入口前庭：门两侧的长凳与方形花池
	_bench(Vector3(-8.5, 0.0, 18.0), -90.0, OAK, METAL, false)
	_bench(Vector3(8.5, 0.0, 18.0), 90.0, OAK, METAL, false)
	for side: float in [-1.0, 1.0]:
		_planter_box(Vector3(side * 4.35, 0.0, 13.5))
	# 门厅保持净空：前言墙/章节牌有固定挂点，不再在 3.5 m 进深的玄关里放接待台与长凳。
	# 白盒一 / 高厅 / 内院：视觉焦点交给 _build_displays 的石台与青铜环。厅内原有
	# 的西墙长凳、高厅两条长凳、内院两条长凳、内院树池整组（树池/树/灌木/观赏草/
	# 埋地灯）与地面两盆盆栽已删除，腾出的地面只留铺装收边与通行带。
	# 夹层阅读廊：两张阅读桌 + 西墙书架 + 靠栏长凳 + 盆栽 + 发光台灯
	_reading_table(Vector3(11.3, H_MEZZ, -14.4))
	_reading_table(Vector3(14.9, H_MEZZ, -14.4))
	for pos: Vector3 in [Vector3(9.9, H_MEZZ, -14.4), Vector3(12.7, H_MEZZ, -14.4), Vector3(13.5, H_MEZZ, -14.4), Vector3(16.3, H_MEZZ, -14.4)]:
		_stool(pos)
	_bookshelf(Vector3(8.4, H_MEZZ, -13.8), 3.2, 90.0)
	_bench(Vector3(15.2, H_MEZZ, MEZZ_S - 0.85), 180.0, OAK, METAL, false)
	# 长凳/绿植间距 ≥1.2 m：夹层靠栏长凳在 15.2，盆栽移到 18.0，避免“长在凳子上”。
	_plant(Vector3(9.0, H_MEZZ, MEZZ_S - 0.7), 1.0)
	_plant(Vector3(18.0, H_MEZZ, MEZZ_S - 0.55), 0.9)


# ---------------------------------------------------------------------------
# 展陈层次：独立展墙 + 壁龛 + 石台（高厅与内院，不新增锚点）
# ---------------------------------------------------------------------------


func _build_displays() -> void:
	# 高厅：独立石台 + 青铜立件，放在东侧偏北、避开 02 取景轴与门洞视线。
	var tall_center := Vector3(4.6, 0.0, -10.6)
	_chamfer("tall_podium", tall_center + Vector3(0.0, 0.46, 0.0), Vector3(0.72, 0.92, 0.72), LIMESTONE, 0.010)
	_chamfer("tall_podium_foot", tall_center + Vector3(0.0, 0.04, 0.0), Vector3(0.84, 0.08, 0.84), STONE_BASE, 0.006)
	_chamfer("tall_podium_blade", tall_center + Vector3(0.0, 1.24, 0.0), Vector3(0.16, 0.62, 0.34), "patina_bronze", 0.012)
	var ring := MeshInstance3D.new()
	ring.name = "tall_podium_ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.10
	torus.outer_radius = 0.20
	torus.rings = 28
	torus.ring_segments = 10
	ring.mesh = torus
	ring.material_override = _material("patina_bronze", "brass")
	ring.position = tall_center + Vector3(0.0, 1.78, 0.0)
	ring.rotation_degrees = Vector3(90.0, 0.0, 12.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	theme_props.add_child(ring)
	# 内院：独立石台 + 压扁青铜环，给内院展场第二层。
	_chamfer("court_podium", Vector3(16.6, 0.46, -10.2), Vector3(0.80, 0.92, 0.80), LIMESTONE, 0.010)
	_chamfer("court_podium_foot", Vector3(16.6, 0.04, -10.2), Vector3(0.92, 0.08, 0.92), STONE_BASE, 0.006)
	var court_torus := MeshInstance3D.new()
	court_torus.name = "court_podium_ring"
	var court_mesh := TorusMesh.new()
	court_mesh.inner_radius = 0.16
	court_mesh.outer_radius = 0.30
	court_mesh.rings = 30
	court_mesh.ring_segments = 12
	court_torus.mesh = court_mesh
	court_torus.material_override = _material("patina_bronze", "brass")
	court_torus.position = Vector3(16.6, 1.06, -10.2)
	court_torus.rotation_degrees = Vector3(90.0, 24.0, 0.0)
	court_torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	theme_props.add_child(court_torus)
	# 天光展翼中央装置：三片错位铜叶围绕浅石圆盘，作为从内院进入展翼后的视觉落点。
	var wing_center := Vector3(25.5, 0.0, -9.5)
	_chamfer("wing_art_dais", wing_center + Vector3(0.0, 0.06, 0.0), Vector3(2.0, 0.12, 1.8), STONE_BASE, 0.025)
	_chamfer("wing_art_dais_inlay", wing_center + Vector3(0.0, 0.13, 0.0), Vector3(1.78, 0.025, 1.58), BRASS, 0.012)
	var blade_specs: Array[Dictionary] = [
		{"position": Vector3(-0.45, 1.12, 0.0), "size": Vector3(0.16, 1.85, 0.56), "yaw": -18.0},
		{"position": Vector3(0.22, 1.08, -0.08), "size": Vector3(0.16, 1.70, 0.52), "yaw": 24.0},
		{"position": Vector3(0.62, 0.92, 0.12), "size": Vector3(0.14, 1.40, 0.46), "yaw": 58.0},
	]
	for index in range(blade_specs.size()):
		var blade: Dictionary = blade_specs[index]
		_chamfer("wing_art_bronze_blade", wing_center + blade["position"], blade["size"],
			"patina_bronze" if index != 1 else BRASS, 0.035, float(blade["yaw"]))
	var halo := MeshInstance3D.new()
	halo.name = "wing_art_halo"
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 0.48
	halo_mesh.outer_radius = 0.54
	halo_mesh.rings = 32
	halo_mesh.ring_segments = 12
	halo.mesh = halo_mesh
	halo.material_override = _material(BRASS)
	halo.position = wing_center + Vector3(0.0, 2.0, 0.0)
	halo.rotation_degrees = Vector3(90.0, 0.0, 12.0)
	theme_props.add_child(halo)



func _build_signage() -> void:
	for raw in venue.get("signs", []):
		if not raw is Dictionary:
			continue
		var spec: Dictionary = raw
		var position := _vec3(spec.get("position", []))
		var yaw := deg_to_rad(float(spec.get("yaw", 0.0)))
		var size := Vector2(float(spec.get("width", 2.4)), float(spec.get("height", 0.8)))
		var group := Node3D.new()
		group.name = "sign_" + String(spec.get("id", "sign"))
		group.position = position
		group.rotation.y = yaw
		architecture.add_child(group)
		kit.box(group, "plate", Vector3.ZERO, Vector3(size.x, size.y, 0.08), String(spec.get("material", "plinth_dark")), false)
		kit.box(group, "plate_edge", Vector3(0.0, -size.y * 0.5 + 0.025, 0.0), Vector3(size.x + 0.04, 0.03, 0.1), "brass", false)
		var title: Label3D = kit.label(
			group, "title", String(spec.get("title", "")), FONT,
			Vector3(0.0, size.y * 0.16, -0.046), 0.0, 58, 0.0036,
			Color(0.95, 0.91, 0.83), Color(0.02, 0.02, 0.02, 0.95), 8
		)
		title.rotation.y = PI
		var subtitle: Label3D = kit.label(
			group, "subtitle", String(spec.get("subtitle", "")), FONT,
			Vector3(0.0, -size.y * 0.22, -0.046), 0.0, 26, 0.0032,
			Color(0.84, 0.79, 0.70), Color(0.02, 0.02, 0.02, 0.95), 6
		)
		subtitle.rotation.y = PI

# ---------------------------------------------------------------------------
# 辅助构件
# ---------------------------------------------------------------------------


func _prop_multimesh(node_name: String, mesh: Mesh, material_key: String, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	instance.multimesh = multi
	instance.material_override = materials[material_key]
	theme_props.add_child(instance)
	return instance


func _reveal_z(
	node_name: String,
	wall_x: float,
	z_start: float,
	z_end: float,
	face_sign: float,
	height: float = 0.12,
	top_y: float = 0.0,
	base_y: float = 0.0,
	wall_thickness: float = T_WALL
) -> void:
	# Gate 7: a 14 mm recessed shadow slot instead of the old 5 cm black metal
	# band that stuck 3 cm out of the wall and framed every white cube in black.
	var mid := (z_start + z_end) * 0.5
	var slot := 0.016
	var y := base_y + top_y - slot * 1.5 if top_y > 0.0 else base_y + slot * 1.5
	kit.detail_box(architecture, node_name,
		Vector3(wall_x + face_sign * (wall_thickness * 0.5 + 0.004), y, mid),
		Vector3(0.012, slot, absf(z_end - z_start)), JOINT, Vector3.ZERO, false, false)
	if height <= 0.0:
		return


func _reveal_x(
	node_name: String,
	wall_z: float,
	x_start: float,
	x_end: float,
	face_sign: float,
	height: float = 0.12,
	top_y: float = 0.0,
	base_y: float = 0.0,
	wall_thickness: float = T_WALL
) -> void:
	var mid := (x_start + x_end) * 0.5
	var slot := 0.016
	var y := base_y + top_y - slot * 1.5 if top_y > 0.0 else base_y + slot * 1.5
	kit.detail_box(architecture, node_name,
		Vector3(mid, y, wall_z + face_sign * (wall_thickness * 0.5 + 0.004)),
		Vector3(absf(x_end - x_start), slot, 0.012), JOINT, Vector3.ZERO, false, false)
	if height <= 0.0:
		return


func _glass_railing(node_name: String, start: Vector3, end: Vector3) -> void:
	var delta := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := delta.length()
	if length < 0.3:
		return
	var direction := delta / length
	var base_y := start.y
	var mid := (start + end) * 0.5
	var yaw := atan2(-direction.z, direction.x)
	# 玻璃板中心只加一次基座高度：旧版把 start.y 加了两次，玻璃飞到屋顶之上。
	kit.box(architecture, node_name + "_glass", Vector3(mid.x, base_y + 0.49, mid.z), Vector3(length - 0.12, 0.98, 0.035), GLASS, false, Vector3(0.0, yaw, 0.0))
	kit.box(architecture, node_name + "_cap", Vector3(mid.x, base_y + 1.06, mid.z), Vector3(length, 0.06, 0.09), METAL, false, Vector3(0.0, yaw, 0.0))
	var posts := maxi(2, int(ceil(length / 2.1)) + 1)
	for index in range(posts):
		var t := float(index) / float(posts - 1)
		var pos := start.lerp(end, t)
		kit.box(architecture, node_name + "_post", Vector3(pos.x, base_y + 0.52, pos.z), Vector3(0.06, 1.04, 0.06), METAL, false)
	kit.add_collision_transform(Vector3(mid.x, base_y + 0.55, mid.z), Basis(Vector3.UP, yaw), Vector3(length, 1.1, 0.12), node_name)


func _bench(position: Vector3, yaw_degrees: float, seat_material: String, frame_material: String, with_back: bool) -> void:
	# Gate 9 hero 替换：authored 胡桃木长凳（bench_walnut_01，1.8 m）替换程序化
	# 座板长凳；按原长 2.3 m 沿 X 缩放，Y 保持 1.0、Z 1.05 对齐原进深。旧节点
	# 不删除，只 visible=false（便于回滚，静态合批也会跳过不可见 mesh）；长凳
	# 属装饰道具，不带碰撞体，碰撞/锚点/动线不变。
	var length := 2.3
	var legacy: Node3D = kit.bench_detailed(theme_props, "bench", position, length, 0.52, 0.455, seat_material, frame_material, yaw_degrees)
	var legacy_back: Node3D = null
	if with_back:
		legacy_back = Node3D.new()
		legacy_back.name = "bench_back"
		legacy_back.position = position
		legacy_back.rotation.y = deg_to_rad(yaw_degrees)
		theme_props.add_child(legacy_back)
		for index in range(3):
			_chamfer("bench_back_slat", Vector3(0.0, 0.63 + 0.17 * float(index), 0.25),
				Vector3(length - 0.1, 0.11, 0.04), seat_material, 0.005, 0.0, legacy_back)
		for side: float in [-0.85, 0.85]:
			_chamfer("bench_back_post", Vector3(side, 0.72, 0.25), Vector3(0.05, 0.70, 0.05),
				frame_material, 0.004, 0.0, legacy_back)
	var hero := add_hero_asset("bench_walnut_01", position, yaw_degrees, {"name": "hero_bench_walnut"})
	if hero != null:
		hero.scale = Vector3(length / 1.8, 1.0, 1.05)
		if legacy != null:
			legacy.visible = false
		if legacy_back != null:
			legacy_back.visible = false


func _desk(position: Vector3) -> void:
	var group := Node3D.new()
	group.name = "info_desk"
	group.position = position
	theme_props.add_child(group)
	# 倒角多点组合的接待台：台身 + 台面 + 石基座 + 灯槽 + 屏幕 + 纸张。
	_chamfer("desk_body", Vector3(0.0, 0.45, 0.0), Vector3(2.4, 0.9, 0.72), OAK, 0.012, 0.0, group)
	_chamfer("desk_top", Vector3(0.0, 0.92, 0.0), Vector3(2.6, 0.055, 0.88), OAK_LIGHT, 0.008, 0.0, group)
	_chamfer("desk_plinth", Vector3(0.0, 0.035, 0.20), Vector3(2.28, 0.07, 0.30), STONE_BASE, 0.006, 0.0, group, false)
	_detail("desk_light", Vector3(0.0, 0.86, -0.365), Vector3(2.2, 0.014, 0.02), SOFT, 0.0, group)
	_chamfer("desk_screen", Vector3(0.55, 1.24, -0.10), Vector3(0.50, 0.33, 0.028), DARK_STEEL, 0.005, 0.0, group)
	_detail("desk_screen_face", Vector3(0.55, 1.24, -0.122), Vector3(0.44, 0.27, 0.01), SOFT, 0.0, group)
	_detail("desk_paper", Vector3(-0.62, 0.952, 0.10), Vector3(0.30, 0.008, 0.22), PAPER, 0.0, group)


func _reading_table(center: Vector3) -> void:
	# 共享细部桌面：倒角台面 + 内缩裙板 + 四腿 + 黄铜脚垫 + 通长拉档。
	kit.table_detailed(theme_props, "reading_table", center, 2.3, 0.95, 0.74, OAK, DARK_STEEL, 0.0)
	_detail("table_book", center + Vector3(-0.62, 0.792, 0.12), Vector3(0.36, 0.045, 0.26), OCHRE)
	_detail("table_book", center + Vector3(-0.60, 0.836, 0.10), Vector3(0.32, 0.036, 0.24), PAPER)
	# 发光台灯：石座 + 细灯杆 + 麻布灯罩 + 暖光点光（阅读区真正有光源）。
	kit.detail_cylinder(theme_props, "table_lamp_base", center + Vector3(0.68, 0.762, -0.12),
		0.075, 0.09, 0.035, DARK_STEEL, Vector3.ZERO, false, 14)
	kit.detail_cylinder(theme_props, "table_lamp_stem", center + Vector3(0.68, 0.94, -0.12),
		0.010, 0.010, 0.32, BRASS, Vector3.ZERO, false, 8)
	kit.detail_cylinder(theme_props, "table_lamp_shade", center + Vector3(0.68, 1.115, -0.12),
		0.13, 0.155, 0.17, PAPER, Vector3.ZERO, false, 16)
	kit.detail_cylinder(theme_props, "table_lamp_lens", center + Vector3(0.68, 1.035, -0.12),
		0.12, 0.12, 0.012, SOFT, Vector3.ZERO, false, 16)
	add_omni("table_lamp_glow", center + Vector3(0.68, 1.10, -0.12), 0.55, 1.6,
		Color(1.0, 0.82, 0.60), false)


func _stool(position: Vector3) -> void:
	# 共享细部凳：分层坐垫 + 锥形四条腿 + 底部拉档环，座高 0.46 m。
	kit.stool_detailed(theme_props, "stool", position, 0.21, 0.46, OAK_LIGHT, DARK_STEEL)


func _bookshelf(center: Vector3, width: float, yaw_degrees: float = 0.0) -> void:
	var group := Node3D.new()
	group.name = "bookshelf"
	group.position = center
	group.rotation.y = deg_to_rad(yaw_degrees)
	theme_props.add_child(group)
	var group_basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	kit.box(group, "shelf_back", Vector3(0.0, 1.15, -0.16), Vector3(width, 2.3, 0.04), OAK, false)
	for side: float in [-0.5, 0.5]:
		kit.box(group, "shelf_side", Vector3(side * width, 1.15, 0.0), Vector3(0.06, 2.3, 0.36), OAK, false)
	for row in range(5):
		kit.box(group, "shelf_board", Vector3(0.0, 0.16 + float(row) * 0.52, 0.0), Vector3(width, 0.045, 0.36), OAK_LIGHT, false)
	# 书：三种颜色的 MultiMesh，按行随机排布（世界坐标，随书架朝向旋转）
	var light_books: Array[Transform3D] = []
	var dark_books: Array[Transform3D] = []
	var blue_books: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4107
	var local_y := 0.0
	for row in range(4):
		var shelf_y := 0.16 + float(row) * 0.52 + 0.023
		var cursor := -width * 0.5 + 0.12
		while cursor < width * 0.5 - 0.16:
			var thickness := rng.randf_range(0.05, 0.16)
			var book_height := rng.randf_range(0.2, 0.34)
			local_y = shelf_y + book_height * 0.5
			var local := Vector3(cursor + thickness * 0.5, local_y, rng.randf_range(0.0, 0.04))
			var scale := Vector3(thickness, book_height, rng.randf_range(0.2, 0.3))
			var basis := group_basis * Basis.from_scale(scale) * Basis(Vector3.UP, rng.randf_range(-0.03, 0.03))
			var world := center + group_basis * local
			var transform := Transform3D(basis, world)
			var roll := rng.randf()
			if roll < 0.5:
				light_books.append(transform)
			elif roll < 0.8:
				dark_books.append(transform)
			else:
				blue_books.append(transform)
			cursor += thickness + rng.randf_range(0.005, 0.02)
	var book_mesh := BoxMesh.new()
	book_mesh.size = Vector3.ONE
	if not light_books.is_empty():
		_prop_multimesh("shelf_books_light", book_mesh, PAPER, light_books)
	if not dark_books.is_empty():
		_prop_multimesh("shelf_books_dark", book_mesh, OCHRE, dark_books)
	if not blue_books.is_empty():
		_prop_multimesh("shelf_books_blue", book_mesh, BLUE, blue_books)


func _planter_box(position: Vector3) -> void:
	# 石质花池 + 分层小树：替换旧的"白色方盒 + 棒棒糖树"。
	_rect_planter("entry_planter", position, Vector2(1.05, 1.05), 801 if position.x < 0.0 else 802, CONCRETE, LIMESTONE)
	var seed_value := 801 if position.x < 0.0 else 802
	_slender_tree("entry_tree", position + Vector3(0.0, 0.50, 0.0), 2.4, 0.52, seed_value)
	# 花池埋地灯只保留可见灯具几何，不再加灯：入口已有雨棚灯与标牌灯，
# 41 盏灯会让 high 档的 forward+ 逐像素灯光开销过高。
	kit.light_fixture(theme_props, "entry_planter_uplight", position + Vector3(0.0, 0.5, 0.0),
		"uplight", DARK_STEEL, LENS, 0.0, 1.0)


func _plant(base: Vector3, scale_value: float) -> void:
	# 陶盆盆栽：黄铜盆口 + 两丛叶卡，体量受控，避免"绿色大方块"。
	var pot_h := 0.46 * scale_value
	kit.detail_cylinder(theme_props, "plant_pot", base + Vector3(0.0, pot_h * 0.5, 0.0),
		0.27 * scale_value, 0.24 * scale_value, pot_h, CONCRETE, Vector3.ZERO, true, 16)
	kit.detail_cylinder(theme_props, "plant_pot_rim", base + Vector3(0.0, pot_h - 0.015, 0.0),
		0.285 * scale_value, 0.285 * scale_value, 0.03, BRASS, Vector3.ZERO, false, 16)
	kit.detail_cylinder(theme_props, "plant_soil", base + Vector3(0.0, pot_h, 0.0),
		0.23 * scale_value, 0.23 * scale_value, 0.03, "soil", Vector3.ZERO, false, 14)
	kit.shrub(
		"plant_foliage", base + Vector3(0.0, pot_h + 0.02, 0.0),
		0.40 * scale_value, 0.82 * scale_value, 54, "leaf_card", int(absf(base.x * 131.0 + base.z * 71.0))
	)
	kit.shrub(
		"plant_foliage_light", base + Vector3(0.06 * scale_value, pot_h + 0.18 * scale_value, -0.04 * scale_value),
		0.26 * scale_value, 0.55 * scale_value, 26, "leaf_card_light", int(absf(base.x * 37.0 + base.z * 19.0))
	)


func _niche_sculpture(base: Vector3) -> void:
	# 倒角石台 + 黄铜环雕塑；台面与底座分开材质，近景不再是"白色方盒子"。
	_chamfer("sculpture_pedestal", base + Vector3(0.0, 0.5, 0.0), Vector3(0.95, 1.0, 0.95), PLINTH, 0.014, 0.0, theme_props)
	_chamfer("sculpture_pedestal_cap", base + Vector3(0.0, 1.02, 0.0), Vector3(1.03, 0.04, 1.03), LIMESTONE, 0.008, 0.0, theme_props)
	_chamfer("sculpture_pad", base + Vector3(0.0, 1.10, 0.0), Vector3(0.42, 0.12, 0.42), STONE_BASE, 0.006, 0.0, theme_props)
	var torus_instance := MeshInstance3D.new()
	torus_instance.name = "torus_sculpture"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.3
	torus.outer_radius = 0.55
	torus.rings = 32
	torus.ring_segments = 12
	torus_instance.mesh = torus
	torus_instance.material_override = _material("brass")
	torus_instance.position = base + Vector3(0.0, 1.71, 0.0)
	torus_instance.rotation_degrees = Vector3(90.0, 20.0, 0.0)
	torus_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	theme_props.add_child(torus_instance)


# 天花轨道灯具的可见几何（黑色灯头 + 微亮镜片）
func _track_fixture(position: Vector3, target: Vector3) -> void:
	_track_fixture_geometry(position, target)


func _track_fixture_geometry(position: Vector3, target: Vector3) -> void:
	var direction := (target - position).normalized()
	if direction.length() < 0.01:
		return
	var up_vector := Vector3.FORWARD if absf(direction.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var basis := Basis.looking_at(direction, up_vector) * Basis(Vector3.RIGHT, PI * 0.5)
	var head := MeshInstance3D.new()
	head.name = "track_head"
	var head_mesh := CylinderMesh.new()
	head_mesh.top_radius = 0.055
	head_mesh.bottom_radius = 0.055
	head_mesh.height = 0.17
	head_mesh.radial_segments = 10
	head.mesh = head_mesh
	head.material_override = materials[METAL]
	head.transform = Transform3D(basis, position + direction * 0.09)
	theme_props.add_child(head)
	var lens := MeshInstance3D.new()
	lens.name = "track_lens"
	var lens_mesh := CylinderMesh.new()
	lens_mesh.top_radius = 0.042
	lens_mesh.bottom_radius = 0.042
	lens_mesh.height = 0.02
	lens_mesh.radial_segments = 10
	lens.mesh = lens_mesh
	lens.material_override = materials[SOFT]
	lens.transform = Transform3D(basis, position + direction * 0.185)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	theme_props.add_child(lens)
