extends "res://scripts/venue_base.gd"
## 校园文化馆 · 四方院学院（2026-12 材质与南轴改造）
##
## 平面沿用既有 U 形学院楼：南侧前院 → 双高入口大厅 → 中央庭院 → 东西翼
## （荣誉/社团/图书）→ 北端礼堂舞台。8 个房间 ID、30 个锚点与旧包展位保持。
##
## 本版重制：所有大面改用校园馆专属 CC0 贴图（assets/campus/materials）——
## 新红砖 `red_brick`、浅石 `white_sandstone_blocks_02`、暖灰铺装
## `concrete_tiles_02`、水磨石、橡木、胡桃木、石板瓦、铜绿立边铁皮、草与皮革。
## 红砖 / 浅石勒脚 / 石门窗套 / 铜绿压顶 / 深古铜金属重做立面层次；
## 前院南延 4.6 m，旧整面砖墙改为浅石基座 + 铁艺围栏 + 红砖门柱的新校门，
## 门内只留一小段草坪，门外草坪、树阵与学院建筑全部交给旋转后的
## `quadrangle_sunny` HDRI 作远景。低模 hero 树、黑亮钢桥面和 3D 远景楼已撤掉。
##
## 2026-12-20 南立面书院化：屋面增加戗脊、翘角、封檐板与檐椽；门厅前加抱厦
## （两根朱漆柱、小式瓦顶、木檐底、宫灯），正立面加石腰带、圆漏窗与下层石框
## 槛窗；东西翼南门改为纸背隔扇门 + 石门套 + 小瓦檐门罩，上层槛窗加石套。
## 只改外立面与屋面的可见结构，房间 id、30 个锚点与室内动线保持不变。

const BRICK := "brick_red"
const PAVING := "courtyard"
const STONE := "terrazzo_warm"
const WOOD := "school_wood"
const OAK := "oak"
const METAL := "black_metal"
const GLASS := "glass"
const CHALK := "chalkboard"
const GREEN := "school_green"
const PLASTER := "plaster"
const CEILING := "ceiling"
const CEILING_DARK := "ceiling_dark"
const DARK := "stone_dark"
const WHITE := "plinth_white"
const GLOW := "emissive_soft"
const WARM := "emissive_warm"
const BRASS := "brass"
const ROOF := "charcoal_tile"
const FOLIAGE := "leaf_card"
const FOLIAGE_LIGHT := "leaf_card_light"
const BARK := "tree_bark"
const PAPER := "paper"
const CANVAS := "canvas_light"
const SOIL := "soil"
const RED_CLOTH := "cp_red_cloth"
const LAWN := "cp_lawn"
const LIMESTONE := "cp_limestone"
const PATH := "cp_path"
const GREY_BRICK := "cp_grey_brick"
const CINNABAR := "cp_cinnabar"
const HEDGE := "cp_hedge"
const FAR_GROUND := "far_ground"
const FAR_WINDOW := "far_window"
const FAR_WHITE := "far_white"
const FAR_ROOF := "far_roof"
const LIMESTONE_DARK := "cp_limestone_dark"
const WINDOW_PAPER := "campus_window_paper"

# Floor elevations and storey heights.
const L1 := 3.8
const EAVE := 7.4
const CEIL := 7.15
const AUD_EAVE := 8.2
const AUD_CEIL := 7.6
const ENTRY_H := 8.6

# Plan grid.
const WING_OUT := 18.0
const WING_IN := 9.0
const WING_SOUTH := 12.0
const AUD_NORTH := -17.0
const AUD_SOUTH := -2.0
const ENTRY_WEST := -6.0
const ENTRY_EAST := 6.0
const ENTRY_SOUTH := 19.0


func _init() -> void:
	venue_id = "campus"


func _theme_materials(library: Dictionary) -> void:
	# 江南书院 / 白墙黛瓦配色（2026-12 大改）：
	# 白灰粉墙占主导，青砖做勒脚，青灰瓦做翘檐屋面，石铺地，深木构架，朱红只作门柱/匾额点缀。
	# 旧代码里 "brick_red" 这个材质键现在承载白色粉墙；其它展示部件仍按旧键取材质。
	library["brick_red"] = _cp_pbr("cp_plaster", 3.8, Color(1.06, 1.03, 0.97), 0.92, 0.0, true, 0.55, 0.04)
	library["plaster"] = _cp_pbr("cp_plaster", 3.6, Color(1.02, 0.99, 0.93), 0.92, 0.0, true, 0.50, 0.04)
	library["white_paint"] = _cp_flat(Color(0.94, 0.92, 0.86), 0.88, 0.0)
	library["ceiling"] = _cp_pbr("cp_plaster", 3.4, Color(1.02, 0.99, 0.94), 0.92, 0.0, true, 0.35, 0.03)
	library["ceiling_dark"] = _cp_pbr("cp_plaster", 3.2, Color(0.78, 0.76, 0.71), 0.90, 0.0, true, 0.45, 0.04)
	# 钟表：象牙白表盘 + 深墨刻度与指针（门厅北立面，按系统时间走动）。
	library["clock_face"] = _cp_flat(Color(0.93, 0.91, 0.85), 0.72, 0.0)
	library["clock_ink"] = _cp_flat(Color(0.055, 0.05, 0.045), 0.55, 0.20)
	# 青砖勒脚 / 灰石线脚（不再用红砖和米黄砂石）。
	library[GREY_BRICK] = _cp_pbr("cp_grey_brick", 1.35, Color(0.86, 0.91, 0.95), 0.90, 0.0, true, 0.85, 0.08)
	library[LIMESTONE] = _cp_pbr("cp_limestone", 1.9, Color(0.72, 0.74, 0.76), 0.86, 0.0, true, 0.80, 0.06)
	library[LIMESTONE_DARK] = _cp_pbr("cp_limestone", 1.9, Color(0.38, 0.40, 0.42), 0.86, 0.0, true, 0.80, 0.06)
	library["plinth_white"] = library[LIMESTONE]
	library["stone_dark"] = library[LIMESTONE_DARK]
	library["stone_trim"] = library[LIMESTONE]
	library["stone_limestone"] = library[LIMESTONE]
	# 室外：青灰石板墁地；中轴步道稍亮。
	library["courtyard"] = _cp_pbr("cp_stone_paving", 4.5, Color(0.82, 0.86, 0.88), 0.84, 0.0, true, 0.85, 0.08)
	library[PATH] = _cp_pbr("cp_stone_paving", 3.1, Color(1.0, 0.97, 0.92), 0.82, 0.0, true, 0.75, 0.06)
	# 室内：冷灰大方砖（原水磨石键继续给展示系统用）。
	library["terrazzo_warm"] = _cp_pbr("cp_floor_tile", 3.0, Color(0.80, 0.87, 0.90), 0.58, 0.0, true, 0.55, 0.05)
	# 木构：梁柱、门窗、栏杆用深木；书桌、书架、展台用浅木。
	library["school_wood"] = _cp_pbr("cp_dark_wood", 1.7, Color(0.42, 0.38, 0.34), 0.72, 0.0, true, 0.90, 0.06)
	library["walnut"] = _cp_pbr("cp_dark_wood", 1.4, Color(0.35, 0.31, 0.27), 0.66, 0.0, true, 0.85, 0.05)
	library["oak"] = _cp_pbr("cp_light_wood", 1.6, Color(0.78, 0.80, 0.82), 0.70, 0.0, true, 0.85, 0.06)
	# 屋面：青灰瓦（带法线/粗糙度/遮蔽，真正的瓦垄，不再是深色平板）。
	library["charcoal_tile"] = _cp_roof_material("cp_roof_tile", 1.65, Color(0.56, 0.60, 0.66), 0.92)
	# 远景屋面再压暗一档、偏冷，保证成片白墙之间有一条清楚的灰瓦屋脊线。
	library[FAR_ROOF] = _cp_roof_material("cp_roof_tile", 2.5, Color(0.30, 0.34, 0.40), 0.93)
	# 金属 / 朱漆 / 绿色 / 布料。
	library["black_metal"] = _cp_flat(Color(0.13, 0.13, 0.12), 0.55, 0.35)
	library["brass"] = _cp_flat(Color(0.48, 0.39, 0.24), 0.46, 0.45)
	library["school_green"] = _cp_flat(Color(0.11, 0.23, 0.18), 0.70, 0.0)
	library["chalkboard"] = _cp_flat(Color(0.07, 0.12, 0.10), 0.80, 0.0)
	library[RED_CLOTH] = _cp_flat(Color(0.36, 0.07, 0.06), 0.82, 0.0)
	library[CINNABAR] = _cp_flat(Color(0.35, 0.075, 0.06), 0.42, 0.0)
	# 庭院植物与土壤。
	library["cp_lawn"] = _cp_pbr("cp_grass", 3.4, Color(0.48, 0.62, 0.42), 0.95, 0.0, true, 0.85, 0.10)
	library["soil"] = _cp_pbr("cp_soil", 1.4, Color(0.40, 0.34, 0.26), 0.95, 0.0, true, 0.85, 0.08)
	library["leaf_card"] = Materials.with_tint(library["leaf_card"], Color(0.62, 0.76, 0.50), 0.82)
	library["leaf_card_light"] = Materials.with_tint(library["leaf_card_light"], Color(0.72, 0.84, 0.56), 0.84)
	library["tree_bark"] = Materials.with_tint(library["tree_bark"], Color(0.30, 0.25, 0.20), 0.90)
	# 修剪黄杨球/绿篱：用细叶贴图加球体，代替上一版刺眼的叶卡团。
	library[HEDGE] = _cp_pbr("cp_grass", 0.65, Color(0.32, 0.42, 0.26), 0.95, 0.0, true, 0.90, 0.06)
	# 远景地面：压暗的青灰石墁地，避免"大片亮绿草地"，建筑群才是主体。
	library[FAR_GROUND] = _cp_pbr("cp_stone_paving", 9.0, Color(0.34, 0.37, 0.36), 0.93, 0.0, true, 0.65, 0.10)
	library[FAR_WINDOW] = _cp_flat(Color(0.10, 0.09, 0.08), 0.42, 0.0)
	# 远景概念主楼：背光面用一点自发光保持"白墙"读感，属于远景绘景材质而不是近景PBR。
	var far_wall := StandardMaterial3D.new()
	far_wall.albedo_color = Color(1.06, 1.02, 0.94)
	far_wall.albedo_texture = load("res://assets/campus/materials/cp_plaster/albedo.jpg")
	far_wall.roughness = 0.92
	far_wall.uv1_triplanar = true
	far_wall.uv1_world_triplanar = true
	far_wall.uv1_scale = Vector3.ONE / 4.0
	far_wall.emission_enabled = true
	far_wall.emission = Color(0.40, 0.37, 0.31)
	far_wall.emission_energy_multiplier = 0.35
	far_wall.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	library[FAR_WHITE] = far_wall
	# 纸张 / 布面 / 展签。
	library["paper"] = _cp_pbr("cp_paper", 0.8, Color(0.86, 0.82, 0.72), 0.86, 0.0, true, 0.35, 0.03)
	library["canvas_light"] = _cp_pbr("cp_paper", 1.0, Color(0.80, 0.76, 0.66), 0.90, 0.0, true, 0.35, 0.03)
	# 楼梯厅背墙的暖纸窗：室内光本来就弱，用一张带微弱自发光的手工纸做窗芯，
	# 与木格栅一起把原来“直通到顶的木板端面”变成学院里的灯窗。
	var window_paper := StandardMaterial3D.new()
	window_paper.albedo_texture = load("res://assets/campus/materials/cp_paper/albedo.jpg")
	window_paper.albedo_color = Color(0.86, 0.69, 0.48)
	window_paper.roughness = 0.92
	window_paper.uv1_triplanar = true
	window_paper.uv1_world_triplanar = true
	window_paper.uv1_scale = Vector3.ONE / 0.85
	window_paper.emission_enabled = true
	window_paper.emission = Color(1.0, 0.56, 0.24)
	window_paper.emission_energy_multiplier = 0.10
	library[WINDOW_PAPER] = window_paper


func _cp_pbr(
	set_name: String,
	world_size: float,
	tint: Color,
	roughness: float,
	metallic: float = 0.0,
	use_albedo: bool = true,
	normal_strength: float = 1.0,
	macro_variation: float = 0.08
) -> Material:
	return Materials.pbr_from_texture_root(
		set_name, "res://assets/campus/materials/%s/" % set_name, world_size, tint,
		roughness, metallic, use_albedo, normal_strength, macro_variation
	)


func _cp_flat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _cp_roof_material(set_name: String, world_size: float, tint: Color, roughness: float) -> StandardMaterial3D:
	var root := "res://assets/campus/materials/%s/" % set_name
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = load(root + "albedo.jpg")
	material.normal_enabled = true
	material.normal_texture = load(root + "normal.jpg")
	material.normal_scale = 0.9
	material.roughness_texture = load(root + "roughness.jpg")
	material.roughness = roughness
	material.ao_enabled = true
	material.ao_texture = load(root + "ao.jpg")
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / world_size
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


func _cp_chinese_roof(
	node_name: String,
	center: Vector3,
	width: float,
	depth: float,
	height: float,
	ridge_ratio: float = 0.58,
	yaw: float = 0.0,
	eave_lift: float = 0.55,
	ornate: bool = true,
	material_key: String = ROOF,
	back_rafters: bool = true
) -> MeshInstance3D:
	# 江南书院式四坡翘檐屋面：正脊缩短、檐角起翘、坡度带凹曲。
	# 材质由 _cp_roof_material() 提供（青灰瓦，三平面世界贴图，双面渲染）。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 14
	var nt := 6
	var half_w := width * 0.5
	var half_d := depth * 0.5
	var ridge_half := clampf(ridge_ratio, 0.12, 0.88) * half_w
	for zsign: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				var p00 := _cp_roof_slope_point(u0, t0, zsign, half_w, half_d, ridge_half, height, eave_lift)
				var p10 := _cp_roof_slope_point(u1, t0, zsign, half_w, half_d, ridge_half, height, eave_lift)
				var p01 := _cp_roof_slope_point(u0, t1, zsign, half_w, half_d, ridge_half, height, eave_lift)
				var p11 := _cp_roof_slope_point(u1, t1, zsign, half_w, half_d, ridge_half, height, eave_lift)
				_cp_roof_quad(st, p00, p10, p01, p11)
	for xside: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				var p00 := _cp_roof_hip_point(u0, t0, xside, half_w, half_d, ridge_half, height, eave_lift)
				var p10 := _cp_roof_hip_point(u1, t0, xside, half_w, half_d, ridge_half, height, eave_lift)
				var p01 := _cp_roof_hip_point(u0, t1, xside, half_w, half_d, ridge_half, height, eave_lift)
				var p11 := _cp_roof_hip_point(u1, t1, xside, half_w, half_d, ridge_half, height, eave_lift)
				_cp_roof_quad(st, p00, p10, p01, p11)
	var mesh := st.commit()
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = materials.get(material_key)
	instance.position = center
	instance.rotation.y = yaw
	architecture.add_child(instance)
	if not ornate:
		return instance
	# 正脊：长度与正脊线齐平（不再向两端外挑），底面压进屋脊折线，
	# 两端用小方墩收头，正脊与戗脊的交接缝不再露出悬空的杆头。
	var basis := Basis(Vector3.UP, yaw)
	kit.box(architecture, node_name + "_ridge", center + basis * Vector3(0.0, height + 0.05, 0.0),
		Vector3(ridge_half * 2.0 + 0.04, 0.16, 0.22), material_key, false, Vector3(0.0, yaw, 0.0))
	for sx: float in [-1.0, 1.0]:
		kit.box(architecture, node_name + "_ridge_cap", center + basis * Vector3(sx * (ridge_half + 0.015), height + 0.08, 0.0),
			Vector3(0.10, 0.26, 0.30), material_key, false, Vector3(0.0, yaw, 0.0))
	# 戗脊：沿凹曲瓦面分段折线铺设（旧版一根直梁架在 sagging 屋面上，
	# 中段悬空形成“横杆 + 缝隙”，2026-12-20 按真实中式屋顶改为贴面戗脊）。
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var hip_u := 0.0 if sz < 0.0 else 1.0
			var prev_point := Vector3.ZERO
			var seg_count := 8
			for step in range(seg_count + 1):
				var t := float(step) / float(seg_count)
				var p := _cp_roof_hip_point(hip_u, t, sx, half_w, half_d, ridge_half, height, eave_lift)
				var world_point := center + basis * (p + Vector3(0.0, 0.05, 0.0))
				if step > 0:
					kit.beam_between(node_name + "_hip_ridge_seg", prev_point, world_point, 0.085, material_key, false, 0.11)
				prev_point = world_point
	# 檐口封边与瓦口：沿屋面边界曲线生成ribbon（旧版平直木枋在翘角处
	# 与抬升的檐口脱开，出现横杆悬空与透缝；现随檐口曲线弯曲）。
	var edge_loop := _cp_roof_edge_loop(half_w, half_d, ridge_half, height, eave_lift)
	_cp_roof_ribbon(node_name + "_eave_fascia", center, yaw, edge_loop, -0.16, 0.015, 0.03, "school_wood")
	_cp_roof_ribbon(node_name + "_eave_tile_lip", center, yaw, edge_loop, 0.015, 0.085, 0.055, material_key)
	# 檐椽：从前/后/侧檐口向内伸约 1.15 m 的一排深木椽尾，给深檐一个真实的
	# 底面节奏；小屋顶（石灯）不装。
	if half_d > 1.1 and half_w > 1.5:
		var count_x := maxi(4, int(ceil(width / 0.62)))
		for zsign: float in [-1.0, 1.0]:
			if zsign < 0.0 and not back_rafters:
				continue
			for i in range(count_x):
				var tx := (float(i) + 0.5) / float(count_x)
				var lx := lerpf(-half_w * 0.78, half_w * 0.78, tx)
				kit.box(architecture, node_name + "_rafter_tail", center + basis * Vector3(lx, -0.13, zsign * (half_d - 0.60)),
					Vector3(0.075, 0.10, 1.15), "school_wood", false, Vector3(0.0, yaw, 0.0), false)
		var count_z := maxi(3, int(ceil(depth / 0.68)))
		for xside: float in [-1.0, 1.0]:
			for i in range(count_z):
				var tz := (float(i) + 0.5) / float(count_z)
				var lz := lerpf(-half_d * 0.78, half_d * 0.78, tz)
				kit.box(architecture, node_name + "_rafter_tail_side", center + basis * Vector3(xside * (half_w - 0.60), -0.13, lz),
					Vector3(1.15, 0.10, 0.075), "school_wood", false, Vector3(0.0, yaw, 0.0), false)
	return instance


func _cp_roof_slope_point(u: float, t: float, zsign: float, half_w: float, half_d: float, ridge_half: float, height: float, eave_lift: float) -> Vector3:
	var x_eave := lerpf(-half_w, half_w, u)
	var x_ridge := lerpf(-ridge_half, ridge_half, u)
	var x := lerpf(x_eave, x_ridge, t)
	var z := zsign * half_d * (1.0 - t)
	var y := height * pow(t, 1.55) + eave_lift * pow(absf(2.0 * u - 1.0), 6.0) * pow(1.0 - t, 2.5)
	return Vector3(x, y, z)


func _cp_roof_hip_point(u: float, t: float, xside: float, half_w: float, half_d: float, ridge_half: float, height: float, eave_lift: float) -> Vector3:
	var z_eave := lerpf(-half_d, half_d, u)
	var x := xside * lerpf(half_w, ridge_half, t)
	var z := z_eave * (1.0 - t)
	var y := height * pow(t, 1.55) + eave_lift * pow(absf(2.0 * u - 1.0), 6.0) * pow(1.0 - t, 2.5)
	return Vector3(x, y, z)


func _cp_roof_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# a,b = lower edge; c,d = upper edge. Normals are forced upward/outward;
	# the material renders double-sided, so winding only affects shading.
	var normal := (b - a).cross(c - a)
	if normal.y < 0.0:
		normal = -normal
	normal = normal.normalized()
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(d)
	st.set_normal(normal)
	st.add_vertex(c)


func _cp_roof_edge_loop(half_w: float, half_d: float, ridge_half: float, height: float, eave_lift: float) -> PackedVector3Array:
	## 屋面檐口一周的边界折线（局部坐标）：前檐 → 右侧檐 → 后檐 → 左侧檐，
	## 端点与瓦面网格共享同一函数，保证封边与瓦面零缝隙。
	var loop := PackedVector3Array()
	for u in range(13):
		loop.append(_cp_roof_slope_point(float(u) / 12.0, 0.0, -1.0, half_w, half_d, ridge_half, height, eave_lift))
	for u in range(1, 13):
		loop.append(_cp_roof_hip_point(float(u) / 12.0, 0.0, 1.0, half_w, half_d, ridge_half, height, eave_lift))
	for u in range(11, -1, -1):
		loop.append(_cp_roof_slope_point(float(u) / 12.0, 0.0, 1.0, half_w, half_d, ridge_half, height, eave_lift))
	for u in range(11, 0, -1):
		loop.append(_cp_roof_hip_point(float(u) / 12.0, 0.0, -1.0, half_w, half_d, ridge_half, height, eave_lift))
	return loop


func _cp_roof_ribbon(node_name: String, center: Vector3, yaw: float, loop: PackedVector3Array,
		y_bottom: float, y_top: float, outward: float, material_key: String) -> void:
	## 沿檐口边界折线扫出的竖向封边带：随檐角起翘弯曲，消除旧平直木枋
	## 与翘檐之间的悬空横杆与透缝。双面三角形，法线取水平外向。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := loop.size()
	for i in range(count):
		var p0: Vector3 = loop[i]
		var p1: Vector3 = loop[(i + 1) % count]
		var dir := p1 - p0
		if dir.length() < 1e-5:
			continue
		var normal := Vector3(p0.x, 0.0, p0.z)
		if normal.length() < 1e-4:
			normal = Vector3(dir.z, 0.0, -dir.x)
		normal = (normal + Vector3(dir.z, 0.0, -dir.x) * 0.5).normalized()
		var a := p0 + Vector3(0.0, y_bottom, 0.0) + normal * outward
		var b := p1 + Vector3(0.0, y_bottom, 0.0) + normal * outward
		var c := p1 + Vector3(0.0, y_top, 0.0) + normal * outward
		var d := p0 + Vector3(0.0, y_top, 0.0) + normal * outward
		for winding: int in [0, 1]:
			var va := a
			var vb := b
			var vc := c
			var vd := d
			if winding == 1:
				vb = a
				va = b
				vd = c
				vc = d
			st.set_normal(normal)
			st.add_vertex(va)
			st.set_normal(normal)
			st.add_vertex(vb)
			st.set_normal(normal)
			st.add_vertex(vc)
			st.set_normal(normal)
			st.add_vertex(vb)
			st.set_normal(normal)
			st.add_vertex(vd)
			st.set_normal(normal)
			st.add_vertex(vc)
	var mesh := st.commit()
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = materials.get(material_key)
	instance.position = center
	instance.rotation.y = yaw
	architecture.add_child(instance)


func _build_theme() -> void:
	_build_ground()
	_build_perimeter_wall()
	_build_south_campus_gate_and_vista()
	_build_distant_academy()
	_build_west_wing()
	_build_east_wing()
	_build_entry_hall()
	_build_auditorium()
	_build_upper_levels()
	_build_stairs()
	_build_courtyard_hardscape()


# ---------------------------------------------------------------------------
# Site: forecourt paving, aprons and campus wall.
# ---------------------------------------------------------------------------


func _build_ground() -> void:
	# Every walkable top surface is exactly y=0 so the CharacterBody has no
	# hidden steps between forecourt, courtyard, wings and entrance hall.
	kit.floor_rect("forecourt_west", Rect2(-20.0, 12.0, 11.0, 15.0), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_west_passage", Rect2(-9.0, 12.0, 3.0, 7.0), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_west_front", Rect2(-9.0, 19.0, 5.6, 8.0), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_path", Rect2(-3.4, 19.0, 6.8, 8.0), 0.0, 0.4, PATH)
	kit.floor_rect("forecourt_east_front", Rect2(3.4, 19.0, 5.6, 8.0), 0.0, 0.4, PAVING)
	# 2026-12: 前广场向南延长 4.6 m，中轴石径直通新校门。
	# 2026-12: 中轴石径只在 x=-3.4..3.4，南延段分成东西两块铺装，避免叠面闪烁。
	kit.floor_rect("forecourt_south_west", Rect2(-20.0, 27.0, 16.6, 4.6), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_south_path", Rect2(-3.4, 27.0, 6.8, 4.6), 0.0, 0.4, PATH)
	kit.floor_rect("forecourt_south_east", Rect2(3.4, 27.0, 16.6, 4.6), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_east_passage", Rect2(6.0, 12.0, 3.0, 7.0), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_east", Rect2(9.0, 12.0, 11.0, 15.0), 0.0, 0.4, PAVING)
	kit.floor_rect("north_apron", Rect2(-20.0, -19.0, 40.0, 2.0), 0.0, 0.4, PAVING)
	kit.floor_rect("west_apron", Rect2(-20.0, -17.0, 2.0, 29.0), 0.0, 0.4, PAVING)
	kit.floor_rect("east_apron", Rect2(18.0, -17.0, 2.0, 29.0), 0.0, 0.4, PAVING)
	kit.floor_rect("courtyard_paving", Rect2(-9.0, -2.0, 18.0, 14.0), 0.0, 0.4, PAVING)
	kit.floor_rect("west_wing_floor", Rect2(-18.0, -2.0, 9.0, 14.0), 0.0, 0.4, STONE)
	kit.floor_rect("east_wing_floor", Rect2(9.0, -2.0, 9.0, 14.0), 0.0, 0.4, STONE)
	kit.floor_rect("auditorium_floor", Rect2(-18.0, -17.0, 36.0, 15.0), 0.0, 0.4, STONE)
	kit.floor_rect("entry_floor", Rect2(-6.0, 12.0, 12.0, 7.0), 0.0, 0.4, STONE)
	# 2026-12: 不再铺 150×150 m 的绿色大平板——南门外的大草坪、树阵和学院楼
	# 交给明亮纯天空 HDRI 与一栋概念中式主楼；3D 草坪只保留新门前的一小段过渡。
	# Courtyard paving threshold bands (kept light for the frame budget).
	for x in [-8.2, -2.2, 2.2, 8.2]:
		kit.box(architecture, "courtyard_joint", Vector3(x, 0.0015, 5.0), Vector3(0.06, 0.003, 13.6), DARK, false)


func _build_perimeter_wall() -> void:
	# 2026-12: 东西围墙延伸 4.6 m 到新校门；南端旧整面砖墙、门柱和门楣全部拆除，
	# 改由 _build_south_campus_gate_and_vista() 建浅石基座 + 铁艺栏栅 + 砖门柱。
	kit.wall_z("perimeter_west", -20.0, -19.0, 31.6, -0.3, 2.5, 0.4, BRICK, true)
	kit.wall_z("perimeter_east", 20.0, -19.0, 31.6, -0.3, 2.5, 0.4, BRICK, true)
	kit.wall_x("perimeter_north", -19.0, -20.0, 20.0, -0.3, 2.5, 0.4, BRICK, true)
	kit.box(architecture, "perimeter_north_cap", Vector3(0.0, 2.22, -19.0), Vector3(40.2, 0.14, 0.56), DARK, false)
	for marker_x: float in [-20.0, 20.0]:
		kit.box(architecture, "perimeter_cap", Vector3(marker_x, 2.22, 6.3), Vector3(0.56, 0.14, 50.6), DARK, false)
		kit.box(architecture, "perimeter_limestone_cap", Vector3(marker_x, 2.31, 6.3), Vector3(0.66, 0.06, 50.7), LIMESTONE, false)
	kit.wall_z("perimeter_west_plinth", -19.96, -19.0, 31.66, -0.3, 0.42, 0.5, DARK, false)
	kit.wall_z("perimeter_east_plinth", 19.96, -19.0, 31.66, -0.3, 0.42, 0.5, DARK, false)
	kit.wall_x("perimeter_north_plinth", -18.96, -20.0, 20.0, -0.3, 0.42, 0.5, DARK, false)


func _build_south_campus_gate_and_vista() -> void:
	# 南校门：白墙黛瓦的江南书院门楼，代替上一版的铁艺栏栅 + 校名碑。
	# 两侧白墙 + 青砖勒脚 + 小青瓦压顶，中央两柱单间门楼（朱木柱、木额枋、青瓦翘檐、木匾）。
	var gate_z := 31.6
	for side: float in [-1.0, 1.0]:
		var wall_center_x: float = side * 11.78
		var wall_length := 16.45
		kit.box(architecture, "south_wall_white", Vector3(wall_center_x, 1.16, gate_z), Vector3(wall_length, 2.32, 0.35), BRICK, true)
		# 墙裙比白墙长 10cm（两端各 5cm）：包住白墙端头，端面不再与
		# 白墙端面 0.00mm 共面。
		kit.box(architecture, "south_wall_dado", Vector3(wall_center_x, 0.47, gate_z), Vector3(wall_length + 0.10, 0.94, 0.42), GREY_BRICK, false)
		kit.box(architecture, "south_wall_cap_n", Vector3(wall_center_x, 2.42, gate_z - 0.19), Vector3(wall_length + 0.08, 0.08, 0.43), ROOF, false, Vector3(0.32, 0.0, 0.0))
		kit.box(architecture, "south_wall_cap_s", Vector3(wall_center_x, 2.42, gate_z + 0.19), Vector3(wall_length + 0.08, 0.08, 0.43), ROOF, false, Vector3(-0.32, 0.0, 0.0))
		kit.box(architecture, "south_wall_ridge", Vector3(wall_center_x, 2.49, gate_z), Vector3(wall_length + 0.10, 0.09, 0.15), ROOF, false)
	# 门楼木柱与石础。
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "south_gate_column_base", Vector3(side * 3.30, 0.24, gate_z), Vector3(0.68, 0.48, 0.68), LIMESTONE, false)
		kit.cylinder(architecture, "south_gate_column", Vector3(side * 3.30, 2.15, gate_z), 0.21, 3.82, CINNABAR, true, Vector3.ZERO, true, 16)
		kit.box(architecture, "south_gate_column_cap", Vector3(side * 3.30, 4.07, gate_z), Vector3(0.62, 0.12, 0.46), WOOD, false)
		# 雀替（简化的斜撑木件）。
		kit.box(architecture, "south_gate_bracket", Vector3(side * 2.92, 3.62, gate_z), Vector3(0.55, 0.18, 0.16), WOOD, false, Vector3(0.0, 0.0, side * 0.55))
	kit.beam_between("south_gate_lintel_low", Vector3(-4.35, 3.46, gate_z), Vector3(4.35, 3.46, gate_z), 0.22, WOOD, false, 0.18)
	kit.beam_between("south_gate_lintel_high", Vector3(-4.55, 3.88, gate_z), Vector3(4.55, 3.88, gate_z), 0.28, WOOD, false, 0.22)
	_cp_chinese_roof("south_gate_roof", Vector3(0.0, 4.08, gate_z), 8.8, 3.0, 1.05, 0.56, 0.0, 0.20)
	# 檐下灯笼（门楼两柱内侧）。
	for side: float in [-1.0, 1.0]:
		_place_hanging_lantern(Vector3(side * 2.35, 3.98, gate_z - 0.16), 1.28, "south_gate")
	# 门槛与中轴石径。
	kit.box(architecture, "south_gate_threshold", Vector3(0.0, 0.035, gate_z + 0.02), Vector3(6.2, 0.07, 0.64), LIMESTONE, false)
	kit.box(architecture, "south_gate_axis_line", Vector3(0.0, 0.006, 29.1), Vector3(0.18, 0.012, 4.8), LIMESTONE_DARK, false)
	# 门楼外石板过渡（2026-12-20）：校门现在可通行，"走出校门=离馆"，
	# 门外补一小段石板让观众踏出门洞后仍有地面，随后才交给 HDRI 远景。
	kit.floor_rect("south_gate_outside_apron", Rect2(-5.5, gate_z, 11.0, 3.2), 0.0, 0.4, PAVING)
	# 门前草坪：只做新门口的一小段过渡，墙外/门外换成明亮纯天空 HDRI，远景由一栋概念中式主楼收景。
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "forecourt_south_lawn", Vector3(side * 10.55, 0.025, 29.45), Vector3(11.7, 0.05, 3.25), LAWN, false)
		kit.box(architecture, "forecourt_south_lawn_edge_n", Vector3(side * 10.55, 0.07, 27.80), Vector3(11.8, 0.10, 0.14), LIMESTONE, false)
		kit.box(architecture, "forecourt_south_lawn_edge_s", Vector3(side * 10.55, 0.07, 31.10), Vector3(11.8, 0.10, 0.14), LIMESTONE, false)
		kit.box(architecture, "forecourt_south_lawn_edge_in", Vector3(side * 4.66, 0.07, 29.45), Vector3(0.14, 0.10, 3.4), LIMESTONE, false)
		kit.box(architecture, "forecourt_south_lawn_edge_out", Vector3(side * 16.44, 0.07, 29.45), Vector3(0.14, 0.10, 3.4), LIMESTONE, false)
	# 中轴两侧石灯笼。
	_cp_stone_lantern(Vector3(-3.55, 0.0, 28.7))
	_cp_stone_lantern(Vector3(3.55, 0.0, 28.7))


func _far_window_strip(node_name: String, center: Vector3, horizontal: bool, span: float, height: float) -> void:
	# 远景简化窗带：一块深色玻璃 + 两根竖棂 + 一根横棂；远处只读格心，不做细部。
	if horizontal:
		kit.box(architecture, node_name + "_glass", center, Vector3(span, height, 0.06), FAR_WINDOW, false, Vector3.ZERO, false)
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_mullion", Vector3(center.x + side * span * 0.25, center.y, center.z), Vector3(0.06, height, 0.10), WOOD, false, Vector3.ZERO, false)
		kit.box(architecture, node_name + "_transom", center, Vector3(span, 0.07, 0.10), WOOD, false, Vector3.ZERO, false)
	else:
		kit.box(architecture, node_name + "_glass", center, Vector3(0.06, height, span), FAR_WINDOW, false, Vector3.ZERO, false)
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_mullion", Vector3(center.x, center.y, center.z + side * span * 0.25), Vector3(0.10, height, 0.06), WOOD, false, Vector3.ZERO, false)
		kit.box(architecture, node_name + "_transom", center, Vector3(0.10, 0.07, span), WOOD, false, Vector3.ZERO, false)


func _far_hall(node_name: String, cx: float, cz: float, span: float, depth: float, body_height: float, roof_height: float, facing: String = "north", upper: bool = false, base_h: float = 0.4, columns: bool = false) -> void:
	# 远景概念建筑：白墙 + 青砖台基 + 深木檐带 + 青瓦翘檐；无内部结构、无碰撞、无阴影。
	var east_west := facing == "east" or facing == "west"
	var size_x := depth if east_west else span
	var size_z := span if east_west else depth
	kit.box(architecture, node_name + "_base", Vector3(cx, base_h * 0.5, cz), Vector3(size_x + 0.5, base_h, size_z + 0.5), GREY_BRICK, false, Vector3.ZERO, false)
	kit.box(architecture, node_name + "_body", Vector3(cx, base_h + body_height * 0.5, cz), Vector3(size_x, body_height, size_z), FAR_WHITE, false, Vector3.ZERO, false)
	kit.box(architecture, node_name + "_cornice", Vector3(cx, base_h + body_height - 0.12, cz), Vector3(size_x + 0.22, 0.20, size_z + 0.22), WOOD, false, Vector3.ZERO, false)
	var roof_yaw := PI * 0.5 if east_west else 0.0
	_cp_chinese_roof(node_name + "_roof", Vector3(cx, base_h + body_height, cz), span + 2.8, depth + 2.4, roof_height, 0.58, roof_yaw, 0.20, false, FAR_ROOF)
	var lower_ridge_len := 0.58 * (span + 2.8) + 0.18
	if east_west:
		kit.box(architecture, node_name + "_roof_ridge", Vector3(cx, base_h + body_height + roof_height + 0.08, cz), Vector3(0.22, 0.18, lower_ridge_len), FAR_ROOF, false, Vector3.ZERO, false)
	else:
		kit.box(architecture, node_name + "_roof_ridge", Vector3(cx, base_h + body_height + roof_height + 0.08, cz), Vector3(lower_ridge_len, 0.18, 0.22), FAR_ROOF, false, Vector3.ZERO, false)
	# 朝向校园的主立面
	var face_offset := Vector3(0.0, 0.0, -size_z * 0.5 - 0.05)
	if facing == "south":
		face_offset = Vector3(0.0, 0.0, size_z * 0.5 + 0.05)
	elif facing == "east":
		face_offset = Vector3(size_x * 0.5 + 0.05, 0.0, 0.0)
	elif facing == "west":
		face_offset = Vector3(-size_x * 0.5 - 0.05, 0.0, 0.0)
	var horizontal := not east_west
	var front_span := span * 0.62
	var win_height := clampf(body_height * 0.22, 0.95, 1.65)
	var rows := 2 if body_height >= 5.8 else 1
	for row in range(rows):
		var wy := base_h + body_height * (0.60 if rows == 1 else (0.70 - 0.31 * float(row)))
		_far_window_strip(node_name + "_win_%d" % row, Vector3(cx, wy, cz) + face_offset, horizontal, front_span, win_height)
		# 两侧立面也补一条深色窗带，避免从侧向看是一片空白墙。
		for side: float in [-1.0, 1.0]:
			var side_tag := "a" if side < 0.0 else "b"
			if east_west:
				kit.box(architecture, node_name + "_sidewin_%d_%s" % [row, side_tag], Vector3(cx, wy, cz + side * (size_z * 0.5 + 0.05)), Vector3(size_x * 0.56, win_height, 0.05), FAR_WINDOW, false, Vector3.ZERO, false)
			else:
				kit.box(architecture, node_name + "_sidewin_%d_%s" % [row, side_tag], Vector3(cx + side * (size_x * 0.5 + 0.05), wy, cz), Vector3(0.05, win_height, size_z * 0.56), FAR_WINDOW, false, Vector3.ZERO, false)
	if columns:
		var col_height := body_height * 0.72
		for side: float in [-1.0, 1.0]:
			var col_pos := Vector3(cx, base_h + col_height * 0.5, cz) + face_offset
			if horizontal:
				col_pos.x += side * span * 0.38
			else:
				col_pos.z += side * span * 0.38
			kit.box(architecture, node_name + "_column", col_pos, Vector3(0.26, col_height, 0.26), CINNABAR, false, Vector3.ZERO, false)
	if upper:
		var up_span := span * 0.56
		var up_depth := maxf(3.2, depth * 0.58)
		var up_height := body_height * 0.40
		var up_base_y := base_h + body_height + roof_height - 0.28
		var up_x := up_depth if east_west else up_span
		var up_z := up_span if east_west else up_depth
		kit.box(architecture, node_name + "_upper_base", Vector3(cx, up_base_y - 0.10, cz), Vector3(up_x + 0.45, 0.22, up_z + 0.45), WOOD, false, Vector3.ZERO, false)
		kit.box(architecture, node_name + "_upper_body", Vector3(cx, up_base_y + up_height * 0.5, cz), Vector3(up_x, up_height, up_z), FAR_WHITE, false, Vector3.ZERO, false)
		_cp_chinese_roof(node_name + "_upper_roof", Vector3(cx, up_base_y + up_height, cz), up_span + 2.2, up_depth + 2.0, roof_height * 0.78, 0.54, roof_yaw, 0.16, false, FAR_ROOF)
		var upper_ridge_len := 0.54 * (up_span + 2.2) + 0.16
		if east_west:
			kit.box(architecture, node_name + "_upper_ridge", Vector3(cx, up_base_y + up_height + roof_height * 0.78 + 0.07, cz), Vector3(0.20, 0.16, upper_ridge_len), FAR_ROOF, false, Vector3.ZERO, false)
		else:
			kit.box(architecture, node_name + "_upper_ridge", Vector3(cx, up_base_y + up_height + roof_height * 0.78 + 0.07, cz), Vector3(upper_ridge_len, 0.16, 0.20), FAR_ROOF, false, Vector3.ZERO, false)
		var up_offset := face_offset
		if facing == "south":
			up_offset.z = up_z * 0.5 + 0.05
		elif facing == "east":
			up_offset.x = up_x * 0.5 + 0.05
		elif facing == "west":
			up_offset.x = -up_x * 0.5 - 0.05
		else:
			up_offset.z = -up_z * 0.5 - 0.05
		_far_window_strip(node_name + "_upper_win", Vector3(cx, up_base_y + up_height * 0.55, cz) + up_offset, horizontal, up_span * 0.58, clampf(up_height * 0.42, 0.80, 1.40))


func _far_pagoda(node_name: String, cx: float, cz: float, tiers: int, base_span: float, tier_height: float, roof_height: float, roof_extra: float) -> void:
	# 远景塔：层层收分的白墙塔身 + 小式翘檐，只有最高层加正脊。
	var base_h := 0.5
	kit.box(architecture, node_name + "_base", Vector3(cx, base_h * 0.5, cz), Vector3(base_span + 2.2, base_h, base_span * 0.82 + 2.2), GREY_BRICK, false, Vector3.ZERO, false)
	var y := base_h
	var top_y := y
	for tier in range(tiers):
		var w := base_span * (1.0 - 0.12 * float(tier))
		var d := w * 0.82
		kit.box(architecture, node_name + "_body_%d" % tier, Vector3(cx, y + tier_height * 0.5, cz), Vector3(w, tier_height, d), FAR_WHITE, false, Vector3.ZERO, false)
		kit.box(architecture, node_name + "_band_%d" % tier, Vector3(cx, y + tier_height - 0.14, cz), Vector3(w + 0.20, 0.16, d + 0.20), WOOD, false, Vector3.ZERO, false)
		_cp_chinese_roof(node_name + "_roof_%d" % tier, Vector3(cx, y + tier_height, cz), w + roof_extra, d + roof_extra * 0.9, roof_height, 0.52, 0.0, 0.15, tier == tiers - 1, FAR_ROOF)
		_far_window_strip(node_name + "_win_%d" % tier, Vector3(cx, y + tier_height * 0.56, cz - d * 0.5 - 0.05), true, w * 0.40, clampf(tier_height * 0.35, 0.7, 1.1))
		if tier < tiers - 1:
			kit.box(architecture, node_name + "_ridge_%d" % tier, Vector3(cx, y + tier_height + roof_height + 0.07, cz), Vector3(0.52 * (w + roof_extra) + 0.14, 0.15, 0.18), FAR_ROOF, false, Vector3.ZERO, false)
		top_y = y + tier_height + roof_height
		y += tier_height + roof_height * 0.62
	kit.cylinder(architecture, node_name + "_spire", Vector3(cx, top_y + 0.75, cz), 0.14, 2.0, BRASS, false, Vector3.ZERO, false, 8)


func _build_distant_academy() -> void:
	# 远景：南门中轴尽端的重檐大殿是骨架，外围用成片白墙青瓦的中式建筑群填满整个远景；
	# 全部在安全范围之外，只做视觉，不加碰撞。
	const CZ := 51.0
	kit.box(architecture, "far_ground", Vector3(0.0, -0.12, 300.0), Vector3(900.0, 0.12, 900.0), FAR_GROUND, false, Vector3.ZERO, false)
	kit.box(architecture, "far_axis_path", Vector3(0.0, 0.02, 37.4), Vector3(6.8, 0.06, 11.8), PATH, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "far_axis_edge", Vector3(side * 3.55, 0.05, 37.4), Vector3(0.22, 0.10, 11.8), LIMESTONE, false, Vector3.ZERO, false)
	# 台基、三级踏步、主体、青砖勒脚。
	kit.box(architecture, "far_terrace", Vector3(0.0, 0.30, CZ), Vector3(24.5, 0.60, 15.0), LIMESTONE, false)
	for i in range(3):
		var step_top := 0.15 + 0.15 * float(i)
		kit.box(architecture, "far_step", Vector3(0.0, step_top * 0.5, 43.25 - float(2 - i) * 0.28), Vector3(8.0, step_top, 0.30), LIMESTONE, false)
	kit.box(architecture, "far_hall_body", Vector3(0.0, 3.15, CZ), Vector3(16.0, 5.0, 7.0), FAR_WHITE, false)
	kit.box(architecture, "far_hall_plinth", Vector3(0.0, 1.15, CZ), Vector3(16.5, 1.10, 7.45), GREY_BRICK, false)
	# 前檐朱柱 + 柱础 + 木额枋。
	for x: float in [-6.25, -2.08, 2.08, 6.25]:
		kit.box(architecture, "far_column_base", Vector3(x, 0.74, 46.55), Vector3(0.62, 0.22, 0.62), LIMESTONE, false)
		kit.cylinder(architecture, "far_column", Vector3(x, 2.58, 46.55), 0.20, 3.60, CINNABAR, false, Vector3.ZERO, true, 16)
	kit.box(architecture, "far_entablature", Vector3(0.0, 4.56, 46.60), Vector3(14.0, 0.28, 0.32), WOOD, false)
	# 正面一间大门 + 四扇木格窗。
	_cp_lattice_window(Vector3(0.0, 2.55, 47.44), 2.35, 3.45, "z")
	for x: float in [-4.1, 4.1]:
		_cp_lattice_window(Vector3(x, 3.0, 47.44), 1.65, 2.25, "z")
	for x: float in [-7.0, 7.0]:
		_cp_lattice_window(Vector3(x, 3.05, 47.44), 1.30, 1.90, "z")
	kit.box(architecture, "far_hall_plaque", Vector3(0.0, 4.98, 47.40), Vector3(3.4, 0.52, 0.10), WOOD, false)
	# 下层大屋顶 + 上层小殿 + 上层屋顶（重檐）。
	_cp_chinese_roof("far_roof_low", Vector3(0.0, 5.65, CZ), 21.5, 11.0, 2.60, 0.60, 0.0, 0.22)
	kit.box(architecture, "far_upper_body", Vector3(0.0, 9.20, CZ), Vector3(8.2, 2.60, 4.4), FAR_WHITE, false)
	kit.box(architecture, "far_upper_plinth", Vector3(0.0, 8.10, CZ), Vector3(8.5, 0.24, 4.7), WOOD, false)
	for x: float in [-2.4, 0.0, 2.4]:
		_cp_lattice_window(Vector3(x, 9.55, 48.74), 1.30, 1.55, "z")
	_cp_chinese_roof("far_roof_high", Vector3(0.0, 10.5, CZ), 12.5, 6.6, 2.1, 0.55, 0.0, 0.18)
	kit.cylinder(architecture, "far_finial", Vector3(0.0, 12.55, CZ), 0.10, 0.45, ROOF, false, Vector3.ZERO, true, 8)



	# ---- 远景建筑群：南、东、西、北四向成片铺开，填满整个远景，不再裸露大片草地 ----
	# 南向主远景：四排纵深、中轴重檐大殿、中轴高塔与左右配塔，横向铺到 x≈±92 m。
	var south_front: Array[float] = [-66.0, -35.0, 35.0, 66.0]
	for i in range(south_front.size()):
		_far_hall("far_s_front_%d" % i, south_front[i], 40.5, 17.0, 6.8, 4.4, 1.85, "north", false, 0.40, true)
	var south_mid: Array[float] = [-82.0, -49.0, 49.0, 82.0]
	for i in range(south_mid.size()):
		_far_hall("far_s_mid_%d" % i, south_mid[i], 62.0, 19.0, 7.8, 5.5, 2.10, "north", i >= 2, 0.40, true)
	var south_back: Array[float] = [-88.0, -55.0, 55.0, 88.0]
	for i in range(south_back.size()):
		_far_hall("far_s_back_%d" % i, south_back[i], 80.0, 20.0, 8.2, 6.3, 2.35, "north", true, 0.40, true)
	var south_far: Array[float] = [-91.0, -58.0, -30.0, 30.0, 58.0, 91.0]
	for i in range(south_far.size()):
		_far_hall("far_s_far_%d" % i, south_far[i], 100.0, 23.0, 9.0, 7.0, 2.55, "north", true, 0.40, true)
	for side: float in [-1.0, 1.0]:
		_far_hall("far_s_gate_pavilion_%s" % ("w" if side < 0.0 else "e"), side * 11.6, 36.2, 5.6, 4.2, 3.4, 1.35, "north", false, 0.35, true)
	_far_hall("far_s_rear_hall", 0.0, 107.0, 31.0, 12.0, 8.2, 2.90, "north", true, 0.50, true)
	_far_pagoda("far_pagoda_center", 0.0, 83.0, 5, 8.0, 2.75, 1.15, 2.1)
	for side: float in [-1.0, 1.0]:
		_far_pagoda("far_pagoda_side_%s" % ("w" if side < 0.0 else "e"), side * 47.0, 90.0, 3, 5.6, 2.30, 1.00, 1.8)
	# 东、西两侧：朝校园内开窗，补二层阅览廊与外墙窗外远景。
	for side_idx in range(2):
		var side: float = -1.0 if side_idx == 0 else 1.0
		var facing: String = "east" if side_idx == 0 else "west"
		var tag: String = "w" if side_idx == 0 else "e"
		var near_z: Array[float] = [-10.0, 14.0]
		for i in range(near_z.size()):
			_far_hall("far_%s_near_%d" % [tag, i], side * 34.0, near_z[i], 18.0, 7.0, 4.4, 1.90, facing, false, 0.40, true)
		var mid_z: Array[float] = [-22.0, 0.0, 18.0]
		for i in range(mid_z.size()):
			_far_hall("far_%s_mid_%d" % [tag, i], side * 56.0, mid_z[i], 21.0, 8.2, 5.6, 2.15, facing, i == 1, 0.40, true)
		var far_z: Array[float] = [-24.0, 0.0, 20.0]
		for i in range(far_z.size()):
			_far_hall("far_%s_far_%d" % [tag, i], side * 78.0, far_z[i], 24.0, 9.0, 6.6, 2.40, facing, true, 0.40, true)
	# 北侧：三排 + 中轴后殿，补北窗与藏书楼屋脊后的远景。
	var north_near: Array[float] = [-64.0, -32.0, 32.0, 64.0]
	for i in range(north_near.size()):
		_far_hall("far_n_near_%d" % i, north_near[i], -38.0, 18.0, 7.0, 4.5, 1.90, "south", false, 0.40, true)
	var north_mid: Array[float] = [-77.0, -45.0, 45.0, 77.0]
	for i in range(north_mid.size()):
		_far_hall("far_n_mid_%d" % i, north_mid[i], -60.0, 20.0, 8.0, 5.6, 2.15, "south", true, 0.40, true)
	var north_far: Array[float] = [-82.0, -48.0, -20.0, 20.0, 48.0, 82.0]
	for i in range(north_far.size()):
		_far_hall("far_n_far_%d" % i, north_far[i], -84.0, 22.0, 8.8, 6.7, 2.40, "south", true, 0.40, true)
	_far_hall("far_n_rear_hall", 0.0, -102.0, 31.0, 12.0, 8.2, 2.90, "south", true, 0.50, true)
	# 远景建筑只作视觉背景：关闭阴影，避免遮住校园日照。
	for child in architecture.get_children():
		if child is GeometryInstance3D and String(child.name).begins_with("far_"):
			(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _cp_stone_lantern(position: Vector3) -> void:
	# 2026-12-20：庭院石灯换成 Gate 9 authored 实体石灯（stone_lamp_01，
	# 自带暖光），放大到 1.45 倍 ≈ 1.6 m；资产缺失时回退旧程序化解法。
	var lamp := add_hero_asset("stone_lamp_01", position, 0.0, {"name": "hero_stone_lantern"})
	if lamp != null:
		lamp.scale = Vector3.ONE * 1.45
		return
	# 简洁的中式石灯笼：底座、竿、灯室、出檐小顶、宝珠。
	kit.box(architecture, "stone_lantern_base", position + Vector3(0.0, 0.10, 0.0), Vector3(0.52, 0.20, 0.52), LIMESTONE, true)
	kit.cylinder(architecture, "stone_lantern_post", position + Vector3(0.0, 0.58, 0.0), 0.10, 0.76, LIMESTONE, false, Vector3.ZERO, true, 8)
	kit.box(architecture, "stone_lantern_box", position + Vector3(0.0, 1.10, 0.0), Vector3(0.44, 0.42, 0.44), LIMESTONE_DARK, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "stone_lantern_window", position + Vector3(side * 0.225, 1.10, 0.0), Vector3(0.012, 0.22, 0.24), GLOW, false, Vector3.ZERO, false)
		kit.box(architecture, "stone_lantern_window", position + Vector3(0.0, 1.10, side * 0.225), Vector3(0.24, 0.22, 0.012), GLOW, false, Vector3.ZERO, false)
	_cp_chinese_roof("stone_lantern_roof", position + Vector3(0.0, 1.32, 0.0), 0.70, 0.70, 0.24, 0.20, 0.0, 0.06, false)
	kit.sphere(architecture, "stone_lantern_finial", position + Vector3(0.0, 1.74, 0.0), 0.07, LIMESTONE)


func _place_hanging_lantern(position: Vector3, old_scale: float, label: String) -> void:
	# 2026-12-20：悬挂灯笼统一换成 authored 六角宫灯（lantern_chinese_01，
	# pivot 在吊点、自带暖光 omni）。old_scale 是旧程序化灯笼的 scale 参数，
	# 换算系数 0.62 保持原灯体投影尺寸。资产缺失时回退旧程序化灯笼。
	var lantern := add_hero_asset("lantern_chinese_01", position, 0.0, {"name": "hero_lantern_" + label})
	if lantern != null:
		lantern.scale = Vector3.ONE * clampf(old_scale * 0.62, 0.3, 2.0)
		return
	kit.light_fixture(architecture, label + "_fallback_lantern", position, "lantern", "dark_steel", "lens_warm", 0.0, old_scale)


# ---------------------------------------------------------------------------
# West wing: honor corridor (ground) + honor gallery (upper) + roof.
# ---------------------------------------------------------------------------


func _window_openings() -> Array:
	return [
		{"offset": 4.2, "width": 1.4, "bottom": 1.1, "top": 2.9},
		{"offset": 9.0, "width": 1.4, "bottom": 1.1, "top": 2.9},
		{"offset": 4.2, "width": 1.4, "bottom": 4.9, "top": 6.7},
		{"offset": 9.0, "width": 1.4, "bottom": 4.9, "top": 6.7},
	]


func _build_west_wing() -> void:
	kit.wall_with_openings(
		"west_outer_wall", Vector3(-WING_OUT, 0.0, AUD_SOUTH), Vector3(-WING_OUT, 0.0, WING_SOUTH),
		EAVE, 0.5, BRICK, _window_openings()
	)
	_add_windows(-WING_OUT, [2.9, 7.7], 2.0)
	_add_windows(-WING_OUT, [2.9, 7.7], 5.8)
	# 勒脚/腰线比墙面外凸 30 mm 并在两端各吃进垂直墙 0.1 m：外表面不再与
	# 外墙面 0.00mm 共面（审计 4.20m² 冲突），端头埋进垂直墙体。
	kit.wall_z("west_plinth_course", -17.97, AUD_SOUTH - 0.1, WING_SOUTH + 0.1, 0.0, 1.0, 0.62, GREY_BRICK, false)
	kit.wall_z("west_string_course", -17.95, AUD_SOUTH - 0.1, WING_SOUTH + 0.1, L1 - 0.16, 0.2, 0.66, LIMESTONE, false)
	# Courtyard side: open brick colonnade on the ground floor.
	for z: float in [-1.75, 1.6, 5.2, 8.4, 11.75]:
		kit.box(architecture, "west_pier_base", Vector3(-WING_IN, 0.22, z), Vector3(0.72, 0.44, 0.72), LIMESTONE, false)
		# 朱柱顶与额枋顶面平齐（3.50），不再从梁上冒出一个红色方块。
		kit.box(architecture, "west_pier", Vector3(-WING_IN, 1.96, z), Vector3(0.38, 3.04, 0.38), CINNABAR, true)
	kit.beam_between("west_colonnade_lintel", Vector3(-WING_IN, 3.32, -1.75), Vector3(-WING_IN, 3.32, 11.75), 0.36, WOOD, false, 0.56)
	kit.wall_with_openings(
		"west_south_wall", Vector3(-WING_OUT, 0.0, WING_SOUTH), Vector3(-WING_IN, 0.0, WING_SOUTH),
		EAVE, 0.5, BRICK, [{"offset": 4.0, "width": 2.4, "bottom": 0.0, "top": 3.0}]
	)
	_cp_lattice_screen(Vector3(-13.0, 5.5, 12.32), 2.4, 1.5, "z")
	_add_facade_band("west_south", Vector3(-13.5, 3.62, 12.3), 9.0)
	_cp_dress_wing_bay("west_south", -12.8, -WING_OUT, -WING_IN, -13.0)
	kit.ceiling_rect("west_ceiling", Rect2(-WING_OUT, AUD_SOUTH, 9.0, 14.0), CEIL, 0.16, CEILING)
	for z in [-1.0, 1.8, 4.6, 7.4, 10.2, 11.4]:
		kit.box(architecture, "west_roof_beam", Vector3(-13.5, CEIL - 0.12, z), Vector3(8.9, 0.24, 0.18), WOOD, false)
	kit.box(architecture, "west_ridge_beam", Vector3(-13.5, CEIL - 0.14, 5.0), Vector3(0.2, 0.22, 13.8), WOOD, false)
	_cp_chinese_roof("west_roof", Vector3(-13.5, EAVE, 5.0), 16.0, 11.0, 2.75, 0.58, PI * 0.5, 0.40)


func _build_east_wing() -> void:
	kit.wall_with_openings(
		"east_outer_wall", Vector3(WING_OUT, 0.0, AUD_SOUTH), Vector3(WING_OUT, 0.0, WING_SOUTH),
		EAVE, 0.5, BRICK, _window_openings()
	)
	_add_windows(WING_OUT, [2.9, 7.7], 2.0)
	_add_windows(WING_OUT, [2.9, 7.7], 5.8)
	# 与西侧勒脚/腰线同修法：外凸 30 mm + 端头吃进垂直墙。
	kit.wall_z("east_plinth_course", 17.97, AUD_SOUTH - 0.1, WING_SOUTH + 0.1, 0.0, 1.0, 0.62, GREY_BRICK, false)
	kit.wall_z("east_string_course", 17.95, AUD_SOUTH - 0.1, WING_SOUTH + 0.1, L1 - 0.16, 0.2, 0.66, LIMESTONE, false)
	for z: float in [-1.75, 1.6, 5.2, 8.4, 11.75]:
		kit.box(architecture, "east_pier_base", Vector3(WING_IN, 0.22, z), Vector3(0.72, 0.44, 0.72), LIMESTONE, false)
		# 朱柱顶与额枋顶面平齐（3.50），不再从梁上冒出一个红色方块。
		kit.box(architecture, "east_pier", Vector3(WING_IN, 1.96, z), Vector3(0.38, 3.04, 0.38), CINNABAR, true)
	kit.beam_between("east_colonnade_lintel", Vector3(WING_IN, 3.32, -1.75), Vector3(WING_IN, 3.32, 11.75), 0.36, WOOD, false, 0.56)
	kit.wall_with_openings(
		"east_south_wall", Vector3(WING_IN, 0.0, WING_SOUTH), Vector3(WING_OUT, 0.0, WING_SOUTH),
		EAVE, 0.5, BRICK, [{"offset": 4.0, "width": 2.4, "bottom": 0.0, "top": 3.0}]
	)
	_cp_lattice_screen(Vector3(14.0, 5.5, 12.32), 2.4, 1.5, "z")
	_add_facade_band("east_south", Vector3(13.5, 3.62, 12.3), 9.0)
	_cp_dress_wing_bay("east_south", 14.2, WING_IN, WING_OUT, 14.0)
	kit.ceiling_rect("east_ceiling", Rect2(WING_IN, AUD_SOUTH, 9.0, 14.0), CEIL, 0.16, CEILING)
	for z in [-1.0, 1.8, 4.6, 7.4, 10.2, 11.4]:
		kit.box(architecture, "east_roof_beam", Vector3(13.5, CEIL - 0.12, z), Vector3(8.9, 0.24, 0.18), WOOD, false)
	kit.box(architecture, "east_ridge_beam", Vector3(13.5, CEIL - 0.14, 5.0), Vector3(0.2, 0.22, 13.8), WOOD, false)
	_cp_chinese_roof("east_roof", Vector3(13.5, EAVE, 5.0), 16.0, 11.0, 2.75, 0.58, PI * 0.5, 0.40)


# ---------------------------------------------------------------------------
# Entrance hall: double-height white-walled academy gate hall with a glazed
# portal, a timber Bào-Shà porch and a Jiangnan hipped roof.
# ---------------------------------------------------------------------------


func _build_entry_hall() -> void:
	kit.wall_z("entry_west_wall", ENTRY_WEST, 12.0, ENTRY_SOUTH, 0.0, ENTRY_H, 0.5, BRICK, true)
	kit.wall_z("entry_east_wall", ENTRY_EAST, 12.0, ENTRY_SOUTH, 0.0, ENTRY_H, 0.5, BRICK, true)
	kit.wall_with_openings(
		"entry_south_wall", Vector3(ENTRY_WEST, 0.0, ENTRY_SOUTH), Vector3(ENTRY_EAST, 0.0, ENTRY_SOUTH),
		ENTRY_H, 0.5, BRICK, [{"offset": 3.7, "width": 4.6, "bottom": 0.0, "top": 3.8}]
	)
	kit.wall_with_openings(
		"entry_north_wall", Vector3(ENTRY_WEST, 0.0, 12.0), Vector3(ENTRY_EAST, 0.0, 12.0),
		ENTRY_H, 0.5, BRICK, [{"offset": 3.0, "width": 6.0, "bottom": 0.0, "top": 4.6}]
	)
	# South glazing: sidelights, mullions and a transom leave a walk-through bay.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "entry_sidelight", Vector3(side * 1.95, 1.9, ENTRY_SOUTH), Vector3(0.7, 3.8, 0.05), GLASS, false, Vector3.ZERO, false)
		kit.box(architecture, "entry_mullion", Vector3(side * 1.6, 1.9, ENTRY_SOUTH), Vector3(0.1, 3.8, 0.14), METAL, false)
		kit.box(architecture, "entry_mullion_outer", Vector3(side * 2.3, 1.9, ENTRY_SOUTH), Vector3(0.1, 3.8, 0.14), METAL, false)
		kit.box(architecture, "entry_sidelight_sill", Vector3(side * 1.95, 0.06, ENTRY_SOUTH), Vector3(0.78, 0.12, 0.24), DARK, false)
	kit.box(architecture, "entry_transom", Vector3(0.0, 3.35, ENTRY_SOUTH), Vector3(4.1, 0.9, 0.05), GLASS, false, Vector3.ZERO, false)
	kit.box(architecture, "entry_transom_bar", Vector3(0.0, 2.9, ENTRY_SOUTH), Vector3(4.6, 0.1, 0.16), METAL, false)
	# Interior cornice and pilaster caps frame the double-height volume.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("entry_cornice", side * 5.72, 12.25, 18.75, 7.96, 0.2, 0.14, DARK, false)
		kit.wall_z("entry_dado", side * 5.74, 12.25, 18.75, 0.0, 1.1, 0.08, DARK, false)
	kit.wall_x("entry_cornice_s", 18.72, -5.75, 5.75, 7.96, 0.2, 0.14, DARK, false)
	kit.wall_x("entry_cornice_n", 12.28, -5.75, 5.75, 7.96, 0.2, 0.14, DARK, false)
	# 2026-12-20：原来的平面色块圆盘换成真实表盘钟：金属表圈、象牙白盘面、
	# 60 分刻度、12 时标、带平衡尾的时针/分针/秒针与中心轴帽；指针由
	# campus_clock.gd 按系统本地时间逐帧驱动，钟会真正走动。
	_build_entry_clock()
	# 2026-12-20：门厅地面圆形拼花（entry_medallion / entry_medallion_ring /
	# entry_medallion_centre，黄铜圆环）按要求整体删除，门厅地面只留铺石。
	# Facade articulation: corner pilasters, a cornice band and a brick oculus
	# over the entrance sign so the tall south wall is not a blank brick field.
	var facade_out := ENTRY_SOUTH + 0.25
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "entry_pilaster", Vector3(side * 5.62, 4.3, facade_out + 0.15), Vector3(0.5, 8.6, 0.3), CINNABAR, false)
		kit.box(architecture, "entry_pilaster_cap", Vector3(side * 5.62, 8.42, facade_out + 0.15), Vector3(0.62, 0.22, 0.4), LIMESTONE, false)
	kit.box(architecture, "entry_cornice", Vector3(0.0, 8.16, facade_out + 0.15), Vector3(11.2, 0.24, 0.34), LIMESTONE, false)
	kit.box(architecture, "entry_soldier_band", Vector3(0.0, 7.8, facade_out + 0.08), Vector3(10.6, 0.28, 0.16), LIMESTONE, false)
	# 砖细圆漏窗：深灰石圈 + 暖纸背 + 木棂。原版只有浅石圈和透明玻璃，
	# 从斜侧看只剩几根悬空木条；换成纸背后圆窗才真正成形。
	kit.cylinder(architecture, "entry_oculus_ring", Vector3(0.0, 6.85, facade_out + 0.02), 0.74, 0.12, LIMESTONE_DARK, false, Vector3(PI * 0.5, 0.0, 0.0), false, 28)
	kit.cylinder(architecture, "entry_oculus_paper", Vector3(0.0, 6.85, facade_out + 0.07), 0.60, 0.04, WINDOW_PAPER, false, Vector3(PI * 0.5, 0.0, 0.0), false, 28)
	# 圆形漏窗：玻璃前加一小组井字/十字木棂，圆窗不再是一块发亮的空圆盘。
	for offset: float in [-0.32, 0.0, 0.32]:
		var chord := sqrt(maxf(0.60 * 0.60 - offset * offset, 0.01)) - 0.02
		kit.box(architecture, "entry_oculus_bar_v", Vector3(offset, 6.85, facade_out + 0.105),
			Vector3(0.032, chord * 2.0, 0.05), WOOD, false, Vector3.ZERO, false)
		kit.box(architecture, "entry_oculus_bar_h", Vector3(0.0, 6.85 + offset, facade_out + 0.105),
			Vector3(chord * 2.0, 0.032, 0.05), WOOD, false, Vector3.ZERO, false)
	# 4.36 m 处的石腰带 + 阴影槽：把 8.6 m 高大白墙分成上下两段；门廊屋面在
	# 前面穿过时自然被挡住，两侧仍能看到石线脚。
	kit.chamfer_box(architecture, "entry_belt_course", Vector3(0.0, 4.42, facade_out + 0.06),
		Vector3(10.30, 0.16, 0.22), LIMESTONE, 0.014, false, Vector3.ZERO, true)
	kit.box(architecture, "entry_belt_shadow", Vector3(0.0, 4.31, facade_out + 0.01),
		Vector3(10.30, 0.05, 0.06), LIMESTONE_DARK, false, Vector3.ZERO, false)
	# 2026-12: 浅石勒脚、石门套和柱础；把整面红砖拆成基座/墙身/檐口三层。
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "entry_base_course", Vector3(side * 4.14, 0.52, facade_out + 0.08), Vector3(3.58, 1.04, 0.18), GREY_BRICK, false)
		kit.box(architecture, "entry_base_cap", Vector3(side * 4.14, 1.09, facade_out + 0.11), Vector3(3.64, 0.11, 0.25), LIMESTONE_DARK, false)
		kit.box(architecture, "entry_pilaster_base", Vector3(side * 5.62, 0.60, facade_out + 0.17), Vector3(0.68, 1.20, 0.40), LIMESTONE, false)
		kit.box(architecture, "entry_portal_jamb", Vector3(side * 2.47, 1.95, facade_out + 0.15), Vector3(0.34, 3.90, 0.24), LIMESTONE, false)
		# 低石台明：只做门廊两侧，留出中间 6 m 入户通道；把 1.04 m 高的
		# 墙裙真正“坐”在一块出挑的石台上，而不是直接贴到地面。
		kit.chamfer_box(architecture, "entry_side_terrace", Vector3(side * 4.55, 0.16, facade_out + 0.275),
			Vector3(3.10, 0.32, 0.55), LIMESTONE_DARK, 0.025, true, Vector3.ZERO, true)
	kit.box(architecture, "entry_portal_lintel", Vector3(0.0, 3.95, facade_out + 0.15), Vector3(5.28, 0.34, 0.26), LIMESTONE, false)
	kit.box(architecture, "entry_portal_lintel_cap", Vector3(0.0, 4.15, facade_out + 0.17), Vector3(5.46, 0.08, 0.32), LIMESTONE_DARK, false)
	# 木作门框、木格栅和木板门脸：白墙 + 灰砖勒脚 + 朱木柱 + 青瓦顶。
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "entry_wood_jamb", Vector3(side * 2.32, 1.90, ENTRY_SOUTH + 0.03), Vector3(0.18, 3.80, 0.22), WOOD, false)
		for hy: float in [1.2, 2.5]:
			kit.box(architecture, "entry_lattice_h", Vector3(side * 1.90, hy, ENTRY_SOUTH + 0.04), Vector3(0.72, 0.06, 0.11), WOOD, false)
		for hx: float in [-0.23, 0.23]:
			kit.box(architecture, "entry_lattice_v", Vector3(side * 1.95 + hx, 1.90, ENTRY_SOUTH + 0.04), Vector3(0.055, 3.60, 0.11), WOOD, false)
	kit.box(architecture, "entry_wood_lintel", Vector3(0.0, 3.86, ENTRY_SOUTH + 0.03), Vector3(4.84, 0.16, 0.22), WOOD, false)
	for tx: float in [-1.55, -0.5, 0.55, 1.55]:
		kit.box(architecture, "entry_transom_lattice_v", Vector3(tx, 3.35, ENTRY_SOUTH + 0.04), Vector3(0.06, 0.82, 0.11), WOOD, false)
	for ty: float in [3.25, 3.48]:
		kit.box(architecture, "entry_transom_lattice_h", Vector3(0.0, ty, ENTRY_SOUTH + 0.04), Vector3(4.0, 0.055, 0.11), WOOD, false)
	# 白色天花、深木梁与江南式四坡翘檐顶。
	kit.ceiling_rect("entry_ceiling", Rect2(ENTRY_WEST, 12.0, 12.0, 7.0), ENTRY_H - 0.16, 0.16, CEILING)
	for bz: float in [13.1, 15.0, 16.9]:
		kit.box(architecture, "entry_ceiling_beam", Vector3(0.0, ENTRY_H - 0.36, bz), Vector3(11.9, 0.26, 0.20), WOOD, false)
	for bx: float in [-3.8, 0.0, 3.8]:
		kit.box(architecture, "entry_ceiling_purlin", Vector3(bx, ENTRY_H - 0.34, 15.5), Vector3(0.18, 0.22, 6.9), WOOD, false)
	# 主屋顶：原来 14.4×9.0×2.65、只出檐 0.75 m，8.6 m 的墙身把屋顶
	# 压成一片“帽子”。现在 15.4×10.8×3.7，正面出檐 1.65 m、侧面 1.45 m，
	# 屋顶占总高约 30%，戗脊、翘角和檐椽才有足够的尺度展开。
	_cp_chinese_roof("entry_roof", Vector3(0.0, ENTRY_H, 15.5), 15.4, 10.8, 3.7, 0.56, 0.0, 0.42)
	# 抱厦门廊：6.9 m 宽、2.7 m 深的小式四坡屋面向南挑出；后檐正好落在墙面
	# z=19.25，只向庭院挑出，不探进室内。两根朱漆柱承托前檐，柱间是深木额枋、
	# 木檐底与宫灯；屋面压低到 4.82 m，让上方白墙和圆漏窗完整露出。
	_cp_chinese_roof("entry_porch_roof", Vector3(0.0, 4.82, ENTRY_SOUTH + 0.25 + 1.50),
		7.6, 3.0, 1.15, 0.48, 0.0, 0.22, true, ROOF, false)
	for side: float in [-1.0, 1.0]:
		var column_x: float = side * 2.8
		kit.box(architecture, "entry_porch_base", Vector3(column_x, 0.17, 21.0),
			Vector3(0.62, 0.34, 0.62), LIMESTONE, false)
		kit.cylinder(architecture, "entry_porch_drum", Vector3(column_x, 0.43, 21.0),
			0.28, 0.18, LIMESTONE_DARK, false, Vector3.ZERO, true, 16)
		kit.cylinder(architecture, "entry_porch_column", Vector3(column_x, 2.49, 21.0),
			0.23, 4.06, CINNABAR, true, Vector3.ZERO, true, 20)
		kit.box(architecture, "entry_porch_column_cap", Vector3(column_x, 4.58, 21.0),
			Vector3(0.52, 0.10, 0.52), WOOD, false)
		kit.beam_between("entry_porch_tie", Vector3(column_x, 4.66, ENTRY_SOUTH + 0.25),
			Vector3(column_x, 4.66, 21.0), 0.18, WOOD, false, 0.16)
		kit.beam_between("entry_porch_brace", Vector3(column_x + side * 0.04, 4.18, 21.0),
			Vector3(column_x + side * 0.58, 4.62, 21.0), 0.09, WOOD, false, 0.13)
		_place_hanging_lantern(Vector3(side * 1.40, 4.14, 20.94), 1.30, "entry_porch")
	kit.beam_between("entry_porch_beam", Vector3(-3.10, 4.66, 21.0),
		Vector3(3.10, 4.66, 21.0), 0.24, WOOD, false, 0.22)
	kit.chamfer_box(architecture, "entry_porch_soffit", Vector3(0.0, 4.73, 20.13),
		Vector3(6.10, 0.05, 1.74), WOOD, 0.01, false, Vector3.ZERO, false)
	for pz: float in [19.55, 20.30]:
		kit.box(architecture, "entry_porch_purlin", Vector3(0.0, 4.68, pz),
			Vector3(5.80, 0.10, 0.14), WOOD, false, Vector3.ZERO, false)
	# 门厅内部：两侧白墙上装木格纸窗，檐下挂灯笼。正立面只保留下层两樘石框
	# 纸窗（x=±4.47），上层白墙交给石腰带和圆漏窗，避免再被抱厦屋面切成碎片。
	for side: float in [-1.0, 1.0]:
		for wz: float in [13.6, 17.0]:
			_cp_lattice_screen(Vector3(side * 5.68, 4.6, wz), 1.8, 2.2, "x")
		_cp_lattice_screen(Vector3(side * 4.47, 2.42, 19.30), 1.00, 1.50, "z")
		_cp_stone_window_frame("entry_lower_frame", side * 4.47, 2.42, 1.00, 1.50, facade_out, true, 0.14, 0.26)
		_place_hanging_lantern(Vector3(side * 2.7, 8.28, 14.6), 1.9, "entry_hall")


## 门厅北立面的真实表盘钟：金属外圈 + 象牙白盘面 + 分/时刻度 + 三根可动指针。
## 本地 XY 平面建盘、+Z 朝观众，整组绕 Y 转 180° 贴到北墙外表面（朝庭院）。
## 指针由 res://scripts/campus_clock.gd 每帧按系统时间旋转；整组标
## gate9_keep_separate，避免被静态合批吞掉而无法转动。
func _build_entry_clock() -> void:
	var clock := Node3D.new()
	clock.name = "entry_clock"
	clock.set_meta("gate9_keep_separate", true)
	clock.position = Vector3(0.0, 7.2, 11.70)
	clock.rotation.y = PI
	var ink: Material = materials["clock_ink"]
	var half_pi := PI * 0.5
	# 背板与凸出的金属表圈（圆筒轴向旋转到本地 Z）。
	kit.cylinder(clock, "clock_case", Vector3(0.0, 0.0, -0.035), 0.95, 0.11, METAL, false, Vector3(half_pi, 0.0, 0.0), false, 48)
	kit.cylinder(clock, "clock_bezel", Vector3(0.0, 0.0, 0.010), 0.99, 0.045, METAL, false, Vector3(half_pi, 0.0, 0.0), false, 48)
	kit.cylinder(clock, "clock_face", Vector3(0.0, 0.0, 0.036), 0.89, 0.040, "clock_face", false, Vector3(half_pi, 0.0, 0.0), false, 48)
	var face_z := 0.036 + 0.020
	# 黄铜内圈与两道墨色刻度环。
	var bezel := MeshInstance3D.new()
	bezel.name = "clock_brass_ring"
	var bezel_torus := TorusMesh.new()
	bezel_torus.inner_radius = 0.870
	bezel_torus.outer_radius = 0.900
	bezel_torus.rings = 64
	bezel_torus.ring_segments = 8
	bezel.mesh = bezel_torus
	bezel.material_override = materials[BRASS]
	bezel.position = Vector3(0.0, 0.0, face_z + 0.004)
	bezel.rotation.x = half_pi
	bezel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clock.add_child(bezel)
	for ring_spec: Array in [[0.700, 0.708], [0.806, 0.818]]:
		var ring := MeshInstance3D.new()
		ring.name = "clock_track_ring"
		var torus := TorusMesh.new()
		torus.inner_radius = float(ring_spec[0])
		torus.outer_radius = float(ring_spec[1])
		torus.rings = 72
		torus.ring_segments = 6
		ring.mesh = torus
		ring.material_override = ink
		ring.position = Vector3(0.0, 0.0, face_z + 0.002)
		ring.rotation.x = half_pi
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clock.add_child(ring)
	# 60 分刻度：每 5 分一格加长的分刻度，其余为细短刻度。
	for i in range(60):
		var angle := TAU * float(i) / 60.0
		var is_five := i % 5 == 0
		var radius := 0.755
		var tick_size := Vector3(0.026, 0.088, 0.008) if is_five else Vector3(0.012, 0.056, 0.006)
		kit.box(clock, "clock_minute_tick", Vector3(sin(angle) * radius, cos(angle) * radius, face_z + 0.004),
			tick_size, "clock_ink", false, Vector3(0.0, 0.0, -angle), false)
	# 12 时标：12/3/6/9 更宽更长，其余同宽短条。
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		var card := i % 3 == 0
		var radius := 0.615
		var marker_size := Vector3(0.078, 0.205, 0.010) if card else Vector3(0.052, 0.170, 0.010)
		kit.box(clock, "clock_hour_marker", Vector3(sin(angle) * radius, cos(angle) * radius, face_z + 0.006),
			marker_size, "clock_ink", false, Vector3(0.0, 0.0, -angle), false)
	# 时针（短、带菱形针叶）。
	var hour_hand := Node3D.new()
	hour_hand.name = "HourHand"
	hour_hand.position = Vector3(0.0, 0.0, face_z + 0.020)
	clock.add_child(hour_hand)
	kit.box(hour_hand, "hour_shaft", Vector3(0.0, 0.160, 0.0), Vector3(0.050, 0.360, 0.014), "clock_ink", false, Vector3.ZERO, false)
	kit.box(hour_hand, "hour_leaf", Vector3(0.0, 0.315, 0.0), Vector3(0.108, 0.108, 0.014), "clock_ink", false, Vector3(0.0, 0.0, PI * 0.25), false)
	kit.box(hour_hand, "hour_tail", Vector3(0.0, -0.055, 0.0), Vector3(0.060, 0.110, 0.014), "clock_ink", false, Vector3.ZERO, false)
	# 分针（更长、更细）。
	var minute_hand := Node3D.new()
	minute_hand.name = "MinuteHand"
	minute_hand.position = Vector3(0.0, 0.0, face_z + 0.032)
	clock.add_child(minute_hand)
	kit.box(minute_hand, "minute_shaft", Vector3(0.0, 0.285, 0.0), Vector3(0.036, 0.560, 0.012), "clock_ink", false, Vector3.ZERO, false)
	kit.box(minute_hand, "minute_tip", Vector3(0.0, 0.560, 0.0), Vector3(0.026, 0.130, 0.012), "clock_ink", false, Vector3.ZERO, false)
	kit.box(minute_hand, "minute_leaf", Vector3(0.0, 0.465, 0.0), Vector3(0.086, 0.086, 0.012), "clock_ink", false, Vector3(0.0, 0.0, PI * 0.25), false)
	kit.box(minute_hand, "minute_tail", Vector3(0.0, -0.075, 0.0), Vector3(0.050, 0.150, 0.012), "clock_ink", false, Vector3.ZERO, false)
	# 秒针（朱红细针 + 圆形平衡尾）。
	var second_hand := Node3D.new()
	second_hand.name = "SecondHand"
	second_hand.position = Vector3(0.0, 0.0, face_z + 0.046)
	clock.add_child(second_hand)
	kit.box(second_hand, "second_shaft", Vector3(0.0, 0.330, 0.0), Vector3(0.016, 0.780, 0.010), CINNABAR, false, Vector3.ZERO, false)
	kit.cylinder(second_hand, "second_counterweight", Vector3(0.0, -0.105, 0.0), 0.038, 0.012, CINNABAR, false, Vector3(half_pi, 0.0, 0.0), false, 18)
	# 中心轴帽。
	kit.cylinder(clock, "clock_hub", Vector3(0.0, 0.0, face_z + 0.062), 0.058, 0.046, BRASS, false, Vector3(half_pi, 0.0, 0.0), false, 24)
	clock.set_script(load("res://scripts/campus_clock.gd"))
	architecture.add_child(clock)


# ---------------------------------------------------------------------------
# North bar: full-height auditorium, proscenium stage, theater seats.
# ---------------------------------------------------------------------------


func _build_auditorium() -> void:
	# 2026-12 大改：原礼堂（舞台 + 固定座椅）改为「藏书楼」阅览大厅。
	# 房间 id / 锚点 / 旧展墙坐标保持；固定座椅、舞台、幕布、声学墙全部退场。
	kit.wall_segment("aud_west_wall", Vector3(-WING_OUT, 0.0, AUD_NORTH), Vector3(-WING_OUT, 0.0, AUD_SOUTH), AUD_EAVE, 0.5, BRICK, true)
	kit.wall_with_openings(
		"aud_north_wall", Vector3(-WING_OUT, 0.0, AUD_NORTH), Vector3(WING_OUT, 0.0, AUD_NORTH),
		AUD_EAVE, 0.5, BRICK, [
			{"offset": 4.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
			{"offset": 10.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
			{"offset": 20.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
			{"offset": 26.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
		]
	)
	for x: float in [-12.8, -6.8, 3.2, 9.2]:
		_cp_lattice_window(Vector3(x, 6.0, AUD_NORTH), 2.4, 2.0, "z")
	kit.wall_with_openings(
		"aud_east_wall", Vector3(WING_OUT, 0.0, AUD_NORTH), Vector3(WING_OUT, 0.0, AUD_SOUTH),
		AUD_EAVE, 0.5, BRICK, [
			{"offset": 4.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
			{"offset": 9.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
		]
	)
	for z: float in [-11.8, -6.8]:
		_cp_lattice_window(Vector3(WING_OUT, 6.0, z), 2.4, 2.0, "x")
	# 南立面（面向庭院）：中央门洞 + 两侧门 + 四扇高窗。
	# 2026-12-20：东西两端原先 0..3.0 m 的侧门洞（洞里只塞一块深色木板，像卷帘）
	# 改为真正窗户：窗台 0.95 m、窗高 2.1 m，洞内嵌入木格玻璃窗，与南立面其余
	# 槛窗同一做法；不再保留木板门扇。
	kit.wall_with_openings(
		"aud_south_wall", Vector3(-WING_OUT, 0.0, AUD_SOUTH), Vector3(WING_OUT, 0.0, AUD_SOUTH),
		AUD_EAVE, 0.5, BRICK, [
			{"offset": 3.4, "width": 2.4, "bottom": 0.95, "top": 3.05},
			{"offset": 7.6, "width": 2.4, "bottom": 5.0, "top": 7.0},
			{"offset": 11.0, "width": 2.2, "bottom": 5.0, "top": 7.0},
			{"offset": 14.5, "width": 7.0, "bottom": 0.0, "top": 4.6},
			{"offset": 22.4, "width": 2.2, "bottom": 5.0, "top": 7.0},
			{"offset": 25.6, "width": 2.4, "bottom": 5.0, "top": 7.0},
			{"offset": 32.2, "width": 2.4, "bottom": 0.95, "top": 3.05},
		]
	)
	for side: float in [-1.0, 1.0]:
		_cp_lattice_window(Vector3(side * 2.4, 2.3, AUD_SOUTH), 2.2, 4.5, "z")
	# 东西两端侧窗（原深色侧门板位置）：木格 + 玻璃，与正立面槛窗一致。
	_cp_lattice_window(Vector3(-13.4, 2.0, AUD_SOUTH), 2.3, 2.0, "z")
	_cp_lattice_window(Vector3(15.4, 2.0, AUD_SOUTH), 2.3, 2.0, "z")
	for cxw: float in [-9.2, -5.9, 5.5, 8.8]:
		_cp_lattice_window(Vector3(cxw, 6.0, AUD_SOUTH), 2.4 if absf(cxw) > 7.0 else 2.0, 2.0, "z")
	# 门廊：小式四坡翘檐 + 朱漆木柱 + 灯笼，替代旧平顶砖雨棚。
	_cp_chinese_roof("library_porch_roof", Vector3(0.0, 5.05, -0.55), 8.9, 3.1, 1.25, 0.55, 0.0, 0.25)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "library_porch_column_base", Vector3(side * 3.95, 0.24, 0.25), Vector3(0.62, 0.48, 0.62), LIMESTONE, false)
		kit.box(architecture, "library_porch_column", Vector3(side * 3.95, 2.60, 0.25), Vector3(0.32, 4.32, 0.32), CINNABAR, true)
		kit.box(architecture, "library_porch_cap", Vector3(side * 3.95, 4.82, 0.25), Vector3(0.58, 0.12, 0.42), WOOD, false)
		_place_hanging_lantern(Vector3(side * 3.25, 4.96, 0.42), 1.35, "library_porch")
	kit.beam_between("library_porch_beam", Vector3(-4.35, 4.88, 0.25), Vector3(4.35, 4.88, 0.25), 0.26, WOOD, false, 0.20)
	kit.box(architecture, "library_porch_soffit", Vector3(0.0, 4.60, -0.55), Vector3(7.7, 0.08, 2.25), WOOD, false)
	for sx: float in [-2.4, 0.0, 2.4]:
		kit.box(architecture, "library_porch_soffit_beam", Vector3(sx, 4.52, -0.55), Vector3(0.14, 0.12, 2.25), WOOD, false)
	kit.beam_between("library_porch_tie", Vector3(-4.35, 4.50, -1.85), Vector3(4.35, 4.50, -1.85), 0.16, WOOD, false, 0.12)
	# 白色天花与深木桁架（不要黑顶/吸音板）。
	kit.ceiling_rect("aud_ceiling", Rect2(-WING_OUT, AUD_NORTH, 36.0, 15.0), AUD_CEIL, 0.18, CEILING)
	for z: float in [-15.0, -12.0, -9.0, -6.0, -3.0]:
		kit.box(architecture, "aud_truss", Vector3(0.0, AUD_CEIL - 0.18, z), Vector3(36.2, 0.30, 0.22), WOOD, false)
	for x: float in [-14.0, -9.0, -4.0, 1.0, 6.0, 11.0, 16.0]:
		kit.box(architecture, "aud_purlin", Vector3(x, AUD_CEIL - 0.15, -9.5), Vector3(0.20, 0.24, 15.2), WOOD, false)
	_cp_chinese_roof("aud_roof", Vector3(0.0, AUD_EAVE, -9.5), 38.6, 16.8, 3.55, 0.64, 0.0, 0.38)
	# 外墙灰砖勒脚与石腰线。两端各伸出 5cm 包住墙体端头：原先端面与
	# 礼堂墙端面在 x=±18.0 共面（灰砖/石灰岩 vs 粉墙）来回闪。
	kit.wall_x("aud_north_plinth", AUD_NORTH + 0.02, -WING_OUT - 0.05, WING_OUT + 0.05, 0.0, 0.95, 0.62, GREY_BRICK, false)
	kit.wall_x("aud_north_string", AUD_NORTH + 0.03, -WING_OUT - 0.05, WING_OUT + 0.05, 4.0, 0.18, 0.58, LIMESTONE, false)
	kit.wall_x("aud_south_plinth_w", AUD_SOUTH - 0.02, -WING_OUT - 0.05, -3.6, 0.0, 0.95, 0.62, GREY_BRICK, false)
	kit.wall_x("aud_south_plinth_e", AUD_SOUTH - 0.02, 3.6, WING_OUT + 0.05, 0.0, 0.95, 0.62, GREY_BRICK, false)
	# 室内灰砖墙裙（西/北/东墙）与木楼地面。
	kit.wall_x("aud_interior_dado_n", AUD_NORTH + 0.30, -17.7, 17.7, 0.0, 1.0, 0.08, GREY_BRICK, false)
	kit.wall_z("aud_interior_dado_w", -17.70, AUD_NORTH + 0.1, AUD_SOUTH - 0.1, 0.0, 1.0, 0.08, GREY_BRICK, false)
	kit.wall_z("aud_interior_dado_e", 17.70, AUD_NORTH + 0.1, AUD_SOUTH - 0.1, 0.0, 1.0, 0.08, GREY_BRICK, false)
	_cp_library_hall_fitout()


func _cp_library_hall_fitout() -> void:
	# 2026-12-20：阅览桌凳、书架、借还书台与吊灯全部换成 Poly Haven CC0
	# 实拍扫描模型（明式长桌/方凳/藏书架+成排百科全书/条案借还台/乳白吊灯），
	# 不再使用 box/cylinder 程序化低模组合。西半部（x=-7.2/-3.6）留给展墙锚点。
	for tz: float in [-13.2, -6.8]:
		for tx: float in [4.6, 8.4, 12.2]:
			_cp_reading_table(Vector3(tx, 0.0, tz))
	# 东墙四组书架（朝西）与北墙四组书架（朝南）。
	for bay_z: float in [-14.4, -11.4, -8.4, -5.4]:
		add_hero_asset("ph_bookshelf_filled_01", Vector3(17.42, 0.0, bay_z), -90.0, {"name": "hero_hall_shelf_e"})
	for bay_x: float in [3.4, 7.0, 10.6, 14.2]:
		add_hero_asset("ph_bookshelf_filled_01", Vector3(bay_x, 0.0, -16.40), 0.0, {"name": "hero_hall_shelf_n"})
	# 借还书台：明式条案加长版，台面 0.86 m。
	var counter := add_hero_asset("ph_counter_console_01", Vector3(10.9, 0.0, -3.15), 0.0, {"name": "hero_library_counter"})
	if counter != null:
		counter.scale = Vector3(1.32, 1.0, 1.0)
	add_hero_asset("ph_vase_bluewhite_01", Vector3(9.95, 0.86, -3.15), 0.0, {"name": "hero_counter_vase"})
	add_hero_asset("ph_tea_service_01", Vector3(11.85, 0.86, -3.2), 0.0, {"name": "hero_counter_tea"})
	# 借还台旁的立式书柜（青花瓷罐放在柜顶格内）。
	add_hero_asset("ph_cabinet_chinese_01", Vector3(13.45, 0.0, -3.30), 0.0, {"name": "hero_library_cabinet"})
	add_hero_asset("ph_vase_bluewhite_01", Vector3(13.45, 1.62, -3.30), 0.62, {"name": "hero_cabinet_vase"})
	# 乳白玻璃球吊灯（Poly Haven modern_ceiling_lamp_01，吊点在顶部）。
	for position: Vector3 in [Vector3(-8.6, 7.48, -4.5), Vector3(-8.6, 7.48, -10.4), Vector3(-8.6, 7.48, -15.0), Vector3(0.0, 7.48, -4.5), Vector3(0.0, 7.48, -10.4), Vector3(0.0, 7.48, -15.0), Vector3(8.4, 7.48, -6.0), Vector3(8.4, 7.48, -11.6), Vector3(8.4, 7.48, -15.0)]:
		var pendant := add_hero_asset("ph_pendant_globe_01", position, 0.0, {"name": "hero_library_pendant"})
		if pendant != null:
			pendant.scale = Vector3.ONE * 1.35


func _cp_reading_table(center: Vector3) -> void:
	# 明式长桌（1.89 × 0.75 × 0.88）+ 每桌四只方凳 + 铜座油灯/陈设。
	# 桌长轴默认沿 X，旋转 90° 后与原 3.0 m 长桌同向（沿 Z）。
	add_hero_asset("ph_reading_table_01", center, 90.0, {"name": "hero_reading_table"})
	for side: float in [-1.0, 1.0]:
		for k in range(2):
			var stool_pos := center + Vector3(side * 0.82, 0.0, -0.52 + float(k) * 1.04)
			add_hero_asset("ph_stool_chinese_01", stool_pos, 0.0, {"name": "hero_reading_stool"})
	# 桌面陈设：油灯常驻，中列加青花瓷瓶/成套茶具。
	add_hero_asset("ph_oil_lamp_01", center + Vector3(0.10, 0.748, -0.58), 0.0, {"name": "hero_reading_lamp"})
	if absf(center.x - 8.4) < 0.01:
		add_hero_asset("ph_vase_bluewhite_01", center + Vector3(-0.12, 0.748, 0.60), 0.0, {"name": "hero_table_vase"})
	if absf(center.x - 12.2) < 0.01 and absf(center.z + 6.8) < 0.01:
		add_hero_asset("ph_tea_service_01", center + Vector3(-0.05, 0.748, 0.62), 24.0, {"name": "hero_table_tea"})


# ---------------------------------------------------------------------------
# Upper level: slabs, loggia balustrades, stairwell guards, library fit-out.
# ---------------------------------------------------------------------------


func _build_upper_levels() -> void:
	# West gallery slab, built in strips around the interior stair well.
	kit.floor_rect("west_slab_east", Rect2(-12.3, AUD_SOUTH, 3.28, 14.0), L1, 0.32, WOOD)
	kit.floor_rect("west_slab_west", Rect2(-WING_OUT, AUD_SOUTH, 3.1, 14.0), L1, 0.32, WOOD)
	kit.floor_rect("west_slab_north", Rect2(-14.9, AUD_SOUTH, 2.6, 7.4), L1, 0.32, WOOD)
	kit.floor_rect("west_slab_south", Rect2(-14.9, 10.7, 2.6, 1.3), L1, 0.32, WOOD)
	kit.beam_between("west_slab_edge", Vector3(-WING_IN, 3.52, -1.75), Vector3(-WING_IN, 3.52, 11.75), 0.26, METAL, false, 0.12)
	# Gate 8: the gallery rails stopped exactly on the wall face, so the end post
	# was half buried in the brick. They now stop 8 cm clear of the wall and a
	# steel end plate bridges the gap (no more post embedded in the wall).
	_balustrade("west_gallery_rail_n", Vector3(-9.12, 0.0, -1.67), Vector3(-9.12, 0.0, 2.2), L1, WOOD)
	_balustrade("west_gallery_rail_s", Vector3(-9.12, 0.0, 4.7), Vector3(-9.12, 0.0, 11.67), L1, WOOD)
	for z: float in [-1.735, 11.735]:
		kit.box(architecture, "west_gallery_rail_endplate", Vector3(-9.12, L1 + 0.55, z), Vector3(0.05, 1.1, 0.07), METAL, false)
	# Stair-well fall protection.
	_balustrade("west_well_rail_east", Vector3(-12.3, 0.0, 5.5), Vector3(-12.3, 0.0, 10.7), L1, WOOD)
	_balustrade("west_well_rail_west", Vector3(-14.9, 0.0, 5.5), Vector3(-14.9, 0.0, 10.7), L1, WOOD)
	_balustrade("west_well_rail_south", Vector3(-14.9, 0.0, 10.7), Vector3(-12.3, 0.0, 10.7), L1, WOOD)
	# East gallery: floor strips around the new interior stairwell.
	kit.floor_rect("east_slab_east", Rect2(14.9, AUD_SOUTH, 3.1, 14.0), L1, 0.32, WOOD)
	kit.floor_rect("east_slab_west", Rect2(WING_IN + 0.02, AUD_SOUTH, 3.28, 14.0), L1, 0.32, WOOD)
	kit.floor_rect("east_slab_north", Rect2(12.3, AUD_SOUTH, 2.6, 7.4), L1, 0.32, WOOD)
	kit.floor_rect("east_slab_south", Rect2(12.3, 10.7, 2.6, 1.3), L1, 0.32, WOOD)
	kit.beam_between("east_slab_edge", Vector3(WING_IN, 3.52, -1.75), Vector3(WING_IN, 3.52, 11.75), 0.26, METAL, false, 0.12)
	_balustrade("east_gallery_rail_n", Vector3(9.12, 0.0, -1.67), Vector3(9.12, 0.0, 2.2), L1, WOOD)
	_balustrade("east_gallery_rail_s", Vector3(9.12, 0.0, 4.7), Vector3(9.12, 0.0, 11.67), L1, WOOD)
	for z: float in [-1.735, 11.735]:
		kit.box(architecture, "east_gallery_rail_endplate", Vector3(9.12, L1 + 0.55, z), Vector3(0.05, 1.1, 0.07), METAL, false)
	_balustrade("east_well_rail_west", Vector3(12.3, 0.0, 5.5), Vector3(12.3, 0.0, 10.7), L1, WOOD)
	_balustrade("east_well_rail_east", Vector3(14.9, 0.0, 5.5), Vector3(14.9, 0.0, 10.7), L1, WOOD)
	_balustrade("east_well_rail_south", Vector3(12.3, 0.0, 10.7), Vector3(14.9, 0.0, 10.7), L1, WOOD)
	# 2026-12-20：二层阅览廊陈设全部换成 Poly Haven 实拍模型，并给楼梯口
	# （x=13.6, z=5.4 北出口）留出完整净空：x∈[11.6,15.6]、z∈[0.6,5.8] 内不放家具。
	add_hero_asset("ph_bookshelf_filled_01", Vector3(17.42, L1, 1.0), -90.0, {"name": "hero_rg_shelf_n"})
	add_hero_asset("ph_bookshelf_filled_01", Vector3(17.42, L1, 9.9), -90.0, {"name": "hero_rg_shelf_s"})
	# 北墙阅读桌：贴北墙摆放（桌长沿 X），凳子在南侧，楼梯出口前 5 m 全空。
	var north_table := Vector3(13.6, L1, -0.98)
	add_hero_asset("ph_reading_table_01", north_table, 0.0, {"name": "hero_rg_table"})
	for sx: float in [-0.50, 0.50]:
		add_hero_asset("ph_stool_chinese_01", north_table + Vector3(sx, 0.0, 0.68), 180.0, {"name": "hero_rg_stool"})
	add_hero_asset("ph_oil_lamp_01", north_table + Vector3(0.35, 0.748, -0.10), 0.0, {"name": "hero_rg_lamp"})
	add_hero_asset("ph_vase_bluewhite_01", north_table + Vector3(-0.35, 0.748, 0.02), 0.0, {"name": "hero_rg_vase"})
	# 东墙书架之间的阅读角：官帽椅 + 明式小茶几 + 茶具（避开 reading_wall_a 锚点 z=5.2）。
	add_hero_asset("ph_armchair_chinese_01", Vector3(16.55, L1, 6.9), -90.0, {"name": "hero_rg_armchair"})
	add_hero_asset("ph_tea_table_01", Vector3(16.62, L1, 7.85), 0.0, {"name": "hero_rg_tea_table"})
	add_hero_asset("ph_tea_service_01", Vector3(16.62, L1 + 0.499, 7.85), 20.0, {"name": "hero_rg_tea_set"})


func _build_library_shelves() -> void:
	pass


# ---------------------------------------------------------------------------
# Courtyard bridge and stairs.
# ---------------------------------------------------------------------------


func _build_stairs() -> void:
	# 2026-12 大改：庭院天桥和室外楼梯全部撤掉，只保留两侧室内楼梯。
	# 2026-12-19：楼梯从“叠起来的实心木块”改为双梁悬挑踏步：橡木踏面、
	# 深木踢面与梯梁，扶手仍是黑钢。原来高 3.8 m、宽 2.4 m 的裸露木板端面
	# 2026-12-20：楼梯上端那面独立的白墙+纸窗（_build_stair_hall_wall）按
	# 要求整面删除，东西两侧楼梯上端直接与夹层楼板相接，不再立墙挡景。
	var stair_options := {
		"tread_material": OAK,
		"riser_material": WOOD,
		"stringer_material": WOOD,
		"stringer_width": 0.18,
		"stringer_depth": 0.36,
		"stringer_inset": 0.04,
		"tread_thickness": 0.06,
		"riser_thickness": 0.032,
		"nosing_overhang": 0.03,
		"center_stringer": true,
		"center_stringer_width": 0.10,
		"center_stringer_depth": 0.24,
	}
	for side: float in [-1.0, 1.0]:
		var stair_x: float = side * 13.6
		var stair_name := "west_stair" if side < 0.0 else "east_stair"
		kit.stair(stair_name, Vector3(stair_x, 0.0, 10.6), Vector3(0.0, 0.0, -1.0),
			2.4, 5.2, 3.8, 19, WOOD, false, METAL, stair_options)
		_stair_ramp(stair_name + "_ramp", Vector3(stair_x, 0.0, 10.6), 0.0, 5.2, 3.8, 2.4)


# ---------------------------------------------------------------------------
# Courtyard: lawn, campus stone, notices, benches, lights.
# ---------------------------------------------------------------------------


func _build_courtyard_hardscape() -> void:
	# 2026-12-20：庭院“砚池”水景（四边石沿、水面、六片睡莲叶与 pond_guard
	# 碰撞）整体删除，庭院恢复为完整平整的铺石广场；原先坐在池沿上的两座
	# 石灯下落到地面（y=0），沿原址作为独立庭院灯保留。
	_cp_stone_lantern(Vector3(-2.9, 0.0, 6.40))
	_cp_stone_lantern(Vector3(2.9, 0.0, 10.40))
	# 庭院长凳（pool 畔与两侧）全部删除：不再使用白色长凳。
	# Threshold bands under the colonnades.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "colonnade_threshold", Vector3(side * 8.72, 0.0015, 5.0), Vector3(0.5, 0.003, 13.6), DARK, false)
	kit.box(architecture, "aud_threshold", Vector3(0.0, 0.0015, -1.68), Vector3(36.0, 0.003, 0.22), DARK, false)


# ---------------------------------------------------------------------------
# Lighting: layered warm light, no dead-black orbs.
# ---------------------------------------------------------------------------


func _build_lighting() -> void:
	# Courtyard daylight fill (the directional sun comes from the environment).
	add_omni("courtyard_ambient", Vector3(0.0, 6.2, 5.6), 2.0, 23.0, Color(1.0, 0.95, 0.88), true)
	add_omni("courtyard_north", Vector3(0.0, 4.8, 0.2), 1.1, 14.0, Color(1.0, 0.94, 0.86), false)
	# Courtyard-facing facade wash keeps the brick walls, clock and stone readable.
	add_spot("courtyard_clock_spot", Vector3(0.0, 2.6, 8.0), Vector3(0.0, 7.2, 11.6), 3.0, 13.0, 30.0, Color(1.0, 0.95, 0.88), false, true)
	# Entrance hall: high volume light, mid fill and porch.
	add_omni("lobby_high", Vector3(0.0, 7.5, 15.4), 2.6, 16.0, Color(1.0, 0.95, 0.88), true)
	add_omni("lobby_mid", Vector3(0.0, 4.2, 15.6), 1.3, 11.0, Color(1.0, 0.92, 0.84), false)
	# Gate 8: the porch and the auditorium canopy were dead black from below; the
	# fill now sits under each canopy, lifts the new light soffit and stops the
	# underside reading as a hole.
	add_omni("entry_porch_fill", Vector3(0.0, 4.0, 20.6), 1.2, 12.0, Color(1.0, 0.95, 0.88), false)
	# 藏书楼阅览大厅：暖白阅读照明，展陈区加两盏柔和补光；没有舞台追光。
	for index in range(3):
		var read_x := -8.5 + float(index) * 8.5
		add_omni("library_ceiling_light", Vector3(read_x, 6.85, -9.5), 2.6, 20.0, Color(1.0, 0.96, 0.90), index == 1)
	add_omni("library_reading_west", Vector3(-2.0, 3.4, -10.5), 1.2, 12.0, Color(1.0, 0.95, 0.88), false)
	add_omni("library_reading_east", Vector3(8.5, 3.4, -10.5), 1.5, 14.0, Color(1.0, 0.95, 0.88), false)
	add_omni("library_entrance_fill", Vector3(0.0, 4.0, -3.0), 1.2, 10.0, Color(1.0, 0.95, 0.88), false)
	add_omni("library_exhibit_fill", Vector3(-5.8, 4.0, -9.5), 1.2, 12.0, Color(1.0, 0.95, 0.90), false)
	# Honor corridor (west, ground) and honor gallery (west, upper).
	add_omni("west_corridor_a", Vector3(-13.5, 3.0, 2.6), 1.8, 10.0, Color(1.0, 0.94, 0.86), false)
	add_omni("west_corridor_b", Vector3(-13.5, 3.0, 8.6), 1.8, 10.0, Color(1.0, 0.94, 0.86), false)
	# 荣誉走道北端补光：把藏书楼南墙（含新开的木格侧窗）在阴影里也照成
	# 与白墙一致的暖白，不再出现一块发灰的阴面。
	add_omni("west_corridor_north", Vector3(-13.4, 2.6, 0.3), 1.5, 8.0, Color(1.0, 0.93, 0.84), false)
	add_omni("west_gallery_a", Vector3(-13.6, 6.0, 2.0), 1.9, 11.0, Color(1.0, 0.95, 0.88), false)
	add_omni("west_gallery_b", Vector3(-13.6, 6.0, 7.6), 1.9, 11.0, Color(1.0, 0.95, 0.88), false)
	# Club gallery (east, ground) and reading gallery (east, upper).
	add_omni("east_gallery_a", Vector3(13.5, 3.0, 2.6), 1.6, 10.0, Color(1.0, 0.94, 0.86), false)
	add_omni("east_gallery_b", Vector3(13.5, 3.0, 8.6), 1.6, 10.0, Color(1.0, 0.94, 0.86), false)
	add_omni("east_corridor_north", Vector3(13.4, 2.6, 0.3), 1.5, 8.0, Color(1.0, 0.93, 0.84), false)
	add_omni("library_a", Vector3(13.4, 6.0, 1.6), 2.2, 11.0, Color(1.0, 0.95, 0.88), false)
	add_omni("library_b", Vector3(13.4, 6.0, 8.0), 2.2, 11.0, Color(1.0, 0.95, 0.88), false)
	# Forecourt and gate.
	add_omni("forecourt_lamp", Vector3(0.0, 4.0, 23.4), 1.2, 14.0, Color(1.0, 0.94, 0.86), false)
	# 新校门、门前草坪与中轴路灯（2026-12）。
	for side: float in [-1.0, 1.0]:
		add_omni("south_gate_lamp", Vector3(side * 2.8, 4.0, 31.2), 0.45, 7.0, Color(1.0, 0.90, 0.80), false)
		add_omni("south_path_lamp", Vector3(side * 3.2, 2.2, 28.9), 0.45, 5.0, Color(1.0, 0.90, 0.80), false)
	# One anti-shadow accent spot per exhibit anchor, matching the shared
	# per-anchor lighting pattern used by the other Gate 4 venues.
	for marker in anchors:
		var forward: Vector3 = -marker.global_transform.basis.z
		var kind := String(marker.get_meta("kind", "plinth"))
		var lift := 2.6 if kind == "wall" else 3.2
		add_spot(
			"exhibit_spot",
			marker.global_position + Vector3(0.0, lift, 0.0) + forward * 1.5,
			marker.global_position + Vector3(0.0, 1.5, 0.0),
			1.0, 6.0, 34.0, Color(1.0, 0.94, 0.86), false, true
		)


# ---------------------------------------------------------------------------
# Props: forecourt, entrance hall, corridors, trees and signage.
# ---------------------------------------------------------------------------


func _build_props() -> void:
	_build_forecourt_props()
	_build_building_props()
	_build_trees()


func _build_forecourt_props() -> void:
	# 2026-12-21：旗杆与红旗整体删除（用户要求，书院门口不放旗）。
	# 2026-12-20：前广场长凳（4 张）、砖花池与球形修剪灌木（4 座）、道路
	# 两侧花坛与其中的球形灌木（2 组）全部删除，不再反复使用白色长凳与
	# 粗糙球状几何低模装饰；前广场只保留铺地收边与中轴石径。
	# Low limestone edging along the forecourt path, continuing to the new gate.
	for side: float in [-1.0, 1.0]:
		kit.box(theme_props, "path_edging", Vector3(side * 3.55, 0.06, 23.0), Vector3(0.28, 0.12, 7.6), LIMESTONE, false)
		kit.box(theme_props, "path_edging", Vector3(side * 3.55, 0.06, 29.15), Vector3(0.28, 0.12, 4.3), LIMESTONE, false)


func _build_building_props() -> void:
	# 2026-12-20：门厅接待台（reception_body/top/plinth/screen）、接待柜
	# （reception_cabinet）、两张白色长凳与门角圆柱球状盆栽（lobby_planter +
	# clipped_boxwood）按要求全部删除；门厅只保留壁灯、吊灯及固定建筑构件。
	# 荣誉走道、二层荣誉廊与阅读廊的长凳同样删除。
	# 门厅壁灯/吊灯换成 Poly Haven 实拍灯具（铁笼壁灯 + 乳白球吊灯）。
	for side: float in [-1.0, 1.0]:
		add_hero_asset("ph_wall_lamp_cage_01", Vector3(side * 5.93, 4.68, 15.4), side * -90.0, {"name": "hero_lobby_sconce"})
		var pendant := add_hero_asset("ph_pendant_globe_01", Vector3(side * 2.4, 7.3, 15.6), 0.0, {"name": "hero_lobby_pendant"})
		if pendant != null:
			pendant.scale = Vector3.ONE * 1.25
	# 2026-12-20 净场：社团展廊的明式长桌+方凳+茶具、二层校史阅览廊的官帽椅
	# 茶几组都是会挡住展线的小装饰，整体撤出，两厅改作完整展廊；藏书楼阅览
	# 桌椅与阅览廊北窗书桌保留。


## Gate 9 阶段 2 hero 树：2026-12-20 资产优化——低模 lollipop 树整体退场后，
## 前院与砚池庭院改用 Poly Haven 真实扫描树（island_tree_02/03，约 5 m 冠幅），
## 低模灌木球/叶卡草丛换成 shrub_* / grass_* 扫描件。树位已同步登记进
## venue.json 的 floor_obstacles（circle，r=0.5），规划器不会把台座排进树池。
func _build_trees() -> void:
	var forecourt_trees: Array = [
		[-14.2, 21.2, 12.0, "tree_island_02", "hero_forecourt_tree_w1"],
		[-14.6, 27.2, 65.0, "tree_island_03", "hero_forecourt_tree_w2"],
		[14.2, 21.6, -14.0, "tree_island_03", "hero_forecourt_tree_e1"],
		[14.5, 27.4, 101.0, "tree_island_02", "hero_forecourt_tree_e2"],
	]
	var courtyard_trees: Array = [
		[-7.3, 4.6, 8.0, "tree_island_02", "hero_courtyard_tree_w"],
		[8.1, 5.6, -102.0, "tree_island_03", "hero_courtyard_tree_e"],
	]
	for tree_spec: Array in forecourt_trees:
		var tree := add_hero_asset(String(tree_spec[3]),
			Vector3(float(tree_spec[0]), 0.0, float(tree_spec[1])), float(tree_spec[2]),
			{"name": String(tree_spec[4])})
		if tree != null:
			# island_02 原生 3.4 m / island_03 原生 2.6 m，×1.7 → 5.8/4.4 m 前院行道树。
			tree.scale = Vector3.ONE * 1.7
	for tree_spec: Array in courtyard_trees:
		var court_tree := add_hero_asset(String(tree_spec[3]),
			Vector3(float(tree_spec[0]), 0.0, float(tree_spec[1])), float(tree_spec[2]),
			{"name": String(tree_spec[4])})
		if court_tree != null:
			court_tree.scale = Vector3.ONE * (1.5 if String(tree_spec[3]) == "tree_island_02" else 1.4)
	# 砚池北墙沿：真实灌木代替低模灌木球（避开正中藏书楼入口与柱廊）。
	# 按原生宽度折算：a 2.59 m / c 1.37 m / d 0.58 m → 0.9–1.0 m 一株。
	var shrub_ids := ["shrub_a_01", "shrub_c_01", "shrub_d_01"]
	var shrub_scales := {"shrub_a_01": 0.4, "shrub_c_01": 0.68, "shrub_d_01": 1.6}
	var shrub_index := 0
	for shrub_x: float in [-7.3, -6.0, -4.7, -3.4, 3.4, 4.7, 6.0, 7.3]:
		var shrub_id: String = shrub_ids[shrub_index % shrub_ids.size()]
		var shrub := add_hero_asset(shrub_id,
			Vector3(shrub_x, 0.0, -1.35), float(shrub_index) * 57.0,
			{"name": "hero_courtyard_shrub"})
		if shrub != null:
			shrub.scale = Vector3.ONE * float(shrub_scales.get(shrub_id, 0.5))
		shrub_index += 1
	# 柱廊内侧草丛点景（不在排位内圈，不设禁区）。grass_tuft_01 原宽 5.6 m，
	# ×0.22 收成一丛；grass_tuft_02 原宽 1.3 m 直接用。
	var grass_ids := ["grass_tuft_01", "grass_tuft_02"]
	var grass_scales := {"grass_tuft_01": 0.22, "grass_tuft_02": 0.9}
	var grass_index := 0
	for grass_spec: Array in [
		[-7.9, 2.6], [-7.9, 6.4], [-7.9, 10.2],
		[7.9, 3.2], [7.9, 7.0], [7.9, 10.8],
	]:
		var grass_id: String = grass_ids[grass_index % grass_ids.size()]
		var grass := add_hero_asset(grass_id,
			Vector3(float(grass_spec[0]), 0.0, float(grass_spec[1])), float(grass_index) * 71.0,
			{"name": "hero_courtyard_grass"})
		if grass != null:
			grass.scale = Vector3.ONE * float(grass_scales.get(grass_id, 0.5))
		grass_index += 1


# ---------------------------------------------------------------------------
# Detail helpers.
# ---------------------------------------------------------------------------


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _add_windows(wall_x: float, z_centers: Array, y_center: float) -> void:
	for raw in z_centers:
		var z := float(raw)
		kit.box(architecture, "window_glass", Vector3(wall_x, y_center, z), Vector3(0.06, 1.8, 1.4), GLASS, false, Vector3.ZERO, false)
		# 木格窗：深木外框 + 三道竖棂 + 两道横棂；石窗台/窗楣保留为灰色石线脚。
		for sz: float in [-1.0, 1.0]:
			kit.box(architecture, "window_frame_v", Vector3(wall_x, y_center, z + sz * 0.70), Vector3(0.14, 1.94, 0.12), WOOD, false)
			kit.box(architecture, "window_frame_h", Vector3(wall_x, y_center + sz * 0.93, z), Vector3(0.14, 0.12, 1.54), WOOD, false)
		for sx: float in [-1.0, 0.0, 1.0]:
			kit.box(architecture, "window_lattice_v", Vector3(wall_x, y_center, z + sx * 0.35), Vector3(0.10, 1.78, 0.055), WOOD, false)
		for sy: float in [-0.45, 0.45]:
			kit.box(architecture, "window_lattice_h", Vector3(wall_x, y_center + sy, z), Vector3(0.10, 0.055, 1.38), WOOD, false)
		kit.box(architecture, "window_stone_sill", Vector3(wall_x, y_center - 0.98, z), Vector3(0.22, 0.14, 1.66), LIMESTONE, false)
		kit.box(architecture, "window_stone_head", Vector3(wall_x, y_center + 0.98, z), Vector3(0.20, 0.14, 1.62), LIMESTONE, false)


func _cp_lattice_window(center: Vector3, width: float, height: float, axis: String = "z") -> void:
	# 通用木格窗：玻璃 + 深木外框 + 3×3 格心；用于藏书楼的大窗和入口玻璃。
	var thickness: Vector3 = Vector3(0.06, height - 0.12, width - 0.12) if axis == "x" else Vector3(width - 0.12, height - 0.12, 0.06)
	kit.box(architecture, "lattice_glass", center, thickness, GLASS, false, Vector3.ZERO, false)
	if axis == "z":
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, "lattice_frame_v", center + Vector3(side * width * 0.5, 0.0, 0.0), Vector3(0.16, height + 0.28, 0.16), WOOD, false)
			kit.box(architecture, "lattice_frame_h", center + Vector3(0.0, side * height * 0.5, 0.0), Vector3(width + 0.28, 0.16, 0.16), WOOD, false)
		for i in range(1, 4):
			kit.box(architecture, "lattice_v", center + Vector3(-width * 0.5 + width * float(i) / 4.0, 0.0, 0.0), Vector3(0.055, height - 0.10, 0.11), WOOD, false)
			kit.box(architecture, "lattice_h", center + Vector3(0.0, -height * 0.5 + height * float(i) / 4.0, 0.0), Vector3(width - 0.10, 0.055, 0.11), WOOD, false)
		kit.box(architecture, "lattice_sill", center + Vector3(0.0, -height * 0.5 - 0.14, 0.0), Vector3(width + 0.36, 0.14, 0.28), LIMESTONE, false)
	else:
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, "lattice_frame_v", center + Vector3(0.0, 0.0, side * width * 0.5), Vector3(0.16, height + 0.28, 0.16), WOOD, false)
			kit.box(architecture, "lattice_frame_h", center + Vector3(0.0, side * height * 0.5, 0.0), Vector3(0.16, 0.16, width + 0.28), WOOD, false)
		for i in range(1, 4):
			kit.box(architecture, "lattice_v", center + Vector3(0.0, 0.0, -width * 0.5 + width * float(i) / 4.0), Vector3(0.11, height - 0.10, 0.055), WOOD, false)
			kit.box(architecture, "lattice_h", center + Vector3(0.0, -height * 0.5 + height * float(i) / 4.0, 0.0), Vector3(0.11, 0.055, width - 0.10), WOOD, false)
		kit.box(architecture, "lattice_sill", center + Vector3(0.0, -height * 0.5 - 0.14, 0.0), Vector3(0.28, 0.14, width + 0.36), LIMESTONE, false)


func _cp_lattice_screen(center: Vector3, width: float, height: float, axis: String = "z") -> void:
	# 贴在白墙上的木格纸窗：白纸/浅色纸作底，深木框与木棂；不开洞，用于门厅侧墙和入口上层。
	if axis == "x":
		kit.box(architecture, "lattice_paper", center, Vector3(0.035, height - 0.10, width - 0.10), PAPER, false)
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, "paper_frame_v", center + Vector3(0.0, 0.0, side * width * 0.5), Vector3(0.14, height + 0.24, 0.14), WOOD, false)
			kit.box(architecture, "paper_frame_h", center + Vector3(0.0, side * height * 0.5, 0.0), Vector3(0.14, 0.14, width + 0.24), WOOD, false)
		for i in range(1, 4):
			kit.box(architecture, "paper_lattice_v", center + Vector3(0.0, 0.0, -width * 0.5 + width * float(i) / 4.0), Vector3(0.10, height - 0.10, 0.045), WOOD, false)
			kit.box(architecture, "paper_lattice_h", center + Vector3(0.0, -height * 0.5 + height * float(i) / 4.0, 0.0), Vector3(0.10, 0.045, width - 0.10), WOOD, false)
	else:
		kit.box(architecture, "lattice_paper", center, Vector3(width - 0.10, height - 0.10, 0.035), PAPER, false)
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, "paper_frame_v", center + Vector3(side * width * 0.5, 0.0, 0.0), Vector3(0.14, height + 0.24, 0.14), WOOD, false)
			kit.box(architecture, "paper_frame_h", center + Vector3(0.0, side * height * 0.5, 0.0), Vector3(width + 0.24, 0.14, 0.14), WOOD, false)
		for i in range(1, 4):
			kit.box(architecture, "paper_lattice_v", center + Vector3(-width * 0.5 + width * float(i) / 4.0, 0.0, 0.0), Vector3(0.045, height - 0.10, 0.10), WOOD, false)
			kit.box(architecture, "paper_lattice_h", center + Vector3(0.0, -height * 0.5 + height * float(i) / 4.0, 0.0), Vector3(width - 0.10, 0.045, 0.10), WOOD, false)


func _add_facade_band(node_name: String, position: Vector3, width: float) -> void:
	kit.box(architecture, node_name + "_band", position, Vector3(width, 0.2, 0.12), DARK, false)


## 东西翼朝前院的南立面：一樘退入墙洞的纸背隔扇门 + 石门套 + 小瓦檐门罩，
## 上面是带石框的槛窗，下面是青砖勒脚。原先那块“玻璃上贴木格”的黑方板
## 被真实门扇取代，门的后面是暖纸而不是房间的暗部。
func _cp_dress_wing_bay(prefix: String, cx: float, x_min: float, x_max: float, upper_x: float) -> void:
	_cp_academy_door(Vector3(cx, 1.41, 11.96), 2.16, 2.82)
	kit.box(architecture, prefix + "_door_transom", Vector3(cx, 2.91, 12.0),
		Vector3(2.16, 0.18, 0.12), WOOD, false, Vector3.ZERO, false)
	kit.add_collision_box(Vector3(cx, 1.5, 12.08), Vector3(2.4, 3.0, 0.18), Vector3.ZERO, prefix + "_door_collision")
	_cp_stone_window_frame(prefix + "_door_frame", cx, 1.5, 2.4, 3.0, 12.25, false, 0.18, 0.32)
	kit.box(architecture, prefix + "_door_threshold", Vector3(cx, 0.035, 12.22),
		Vector3(2.62, 0.07, 0.42), LIMESTONE_DARK, false)
	# 门罩小瓦檐：后檐正好落在墙面 z=12.25，不探进室内；前檐向庭院挑出 1.3 m。
	_cp_chinese_roof(prefix + "_door_hood", Vector3(cx, 3.40, 12.90), 3.5, 1.3, 0.46, 0.5, 0.0, 0.08)
	kit.box(architecture, prefix + "_door_hood_beam", Vector3(cx, 3.28, 12.95),
		Vector3(3.0, 0.16, 0.18), WOOD, false, Vector3.ZERO, true)
	for side: float in [-1.0, 1.0]:
		kit.beam_between(prefix + "_door_hood_strut",
			Vector3(cx + side * 1.24, 2.92, 12.30), Vector3(cx + side * 1.24, 3.22, 12.92),
			0.08, WOOD, false, 0.12)
	# 青砖勒脚避开石门套；上加一道深石压顶。
	for span: Array in [[x_min, cx - 1.40], [cx + 1.40, x_max]]:
		var a := float(span[0])
		var b := float(span[1])
		if b - a < 0.25:
			continue
		var mid := (a + b) * 0.5
		kit.box(architecture, prefix + "_south_plinth", Vector3(mid, 0.33, 12.30),
			Vector3(b - a, 0.66, 0.12), GREY_BRICK, false)
		kit.box(architecture, prefix + "_south_plinth_cap", Vector3(mid, 0.69, 12.31),
			Vector3(b - a + 0.04, 0.06, 0.18), LIMESTONE_DARK, false)
	_cp_stone_window_frame(prefix + "_upper_frame", upper_x, 5.5, 2.4, 1.5, 12.25, true, 0.16, 0.28)
	for side: float in [-1.0, 1.0]:
		_place_hanging_lantern(Vector3(cx + side * 1.72, 2.55, 12.52), 0.92, prefix + "_door")


## 石门窗套：给“贴在墙上的木格窗”和真实门洞加一圈有厚度的灰石框。
## outer_z 是墙的外表面；石框向室外挑出约 13 cm，并向墙内咬入 15 cm，
## 这样正面有独立的阴影线，侧面看也不是一张纸。
func _cp_stone_window_frame(
	node_name: String, cx: float, cy: float, width: float, height: float,
	outer_z: float, with_sill: bool = true, frame_w: float = 0.16, depth: float = 0.28
) -> void:
	var frame_z := outer_z + 0.13 - depth * 0.5
	# 框柱/楣/窗台向洞口内压 2cm：内表面越过洞口边界，框体吞掉墙洞切面，
	# 不再与之 0.00mm 同向共面（石框 vs 粉墙）来回闪。
	var overlap := 0.02
	for sx: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, node_name + "_jamb",
			Vector3(cx + sx * (width * 0.5 + frame_w * 0.5 - overlap), cy, frame_z),
			Vector3(frame_w, height + frame_w * (2.0 if with_sill else 1.0), depth),
			LIMESTONE, 0.012, false, Vector3.ZERO, true)
	kit.chamfer_box(architecture, node_name + "_head",
		Vector3(cx, cy + height * 0.5 + frame_w * 0.5 - overlap, frame_z),
		Vector3(width, frame_w, depth), LIMESTONE, 0.012, false, Vector3.ZERO, true)
	if with_sill:
		kit.chamfer_box(architecture, node_name + "_sill",
			Vector3(cx, cy - height * 0.5 - frame_w * 0.5 + overlap, frame_z + 0.02),
			Vector3(width + 0.10, frame_w, depth + 0.08), LIMESTONE_DARK, 0.012, false, Vector3.ZERO, true)


## 书院两扇隔扇门：下裙板、上纸背格心、套方和铜拉手。门扇退入墙洞约 0.29 m，
## 外面再由石门套与门罩小瓦檐包住；从庭院看是有进深的门，而不是一块黑格板。
func _cp_academy_door(center: Vector3, width: float, height: float) -> void:
	var half_w := width * 0.5
	var bottom := center.y - height * 0.5
	var top := center.y + height * 0.5
	var plane_z := center.z
	var frame := 0.065
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "academy_door_stile",
			Vector3(center.x + side * (half_w - frame * 0.5), center.y, plane_z),
			Vector3(frame, height, 0.14), WOOD, 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "academy_door_top", Vector3(center.x, top - frame * 0.5, plane_z),
		Vector3(width - frame * 2.0, frame, 0.14), WOOD, 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "academy_door_bottom", Vector3(center.x, bottom + frame * 0.5, plane_z),
		Vector3(width - frame * 2.0, frame, 0.14), WOOD, 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "academy_door_meeting", Vector3(center.x, center.y, plane_z + 0.005),
		Vector3(0.085, height - frame * 2.0, 0.13), WOOD, 0.010, false, Vector3.ZERO, false)
	# 纸背退后 3.5 cm：格心后面有真实缝隙和阴影，白天是一扇温纸窗，不是黑玻璃。
	kit.box(architecture, "academy_door_paper",
		Vector3(center.x, center.y, plane_z - 0.035),
		Vector3(width - frame * 2.0 - 0.02, height - frame * 2.0 - 0.02, 0.02),
		WINDOW_PAPER, false, Vector3.ZERO, false)
	# 裙板：下 0.78 m 实木，上口一道铜压条
	kit.chamfer_box(architecture, "academy_door_kick",
		Vector3(center.x, bottom + frame + 0.39, plane_z + 0.020),
		Vector3(width - frame * 2.0 - 0.018, 0.78, 0.055), WOOD, 0.012, false, Vector3.ZERO, false)
	kit.box(architecture, "academy_door_kick_bead",
		Vector3(center.x, bottom + frame + 0.78, plane_z + 0.052),
		Vector3(width - frame * 2.0 - 0.02, 0.028, 0.025), BRASS, false, Vector3.ZERO, false)
	var inner_bottom := bottom + frame + 0.82
	var inner_top := top - frame
	var inner_h := inner_top - inner_bottom
	var leaf_w := (width - frame * 2.0 - 0.085) * 0.5
	for side: float in [-1.0, 1.0]:
		var leaf_cx := center.x + side * (0.0425 + leaf_w * 0.5)
		for j in range(1, 3):
			var bx := leaf_cx - leaf_w * 0.5 + leaf_w * float(j) / 3.0
			kit.box(architecture, "academy_door_lattice_v",
				Vector3(bx, (inner_top + inner_bottom) * 0.5, plane_z + 0.03),
				Vector3(0.030, inner_h, 0.055), WOOD, false, Vector3.ZERO, false)
		for j in range(1, 4):
			var by := inner_bottom + inner_h * float(j) / 4.0
			kit.box(architecture, "academy_door_lattice_h",
				Vector3(leaf_cx, by, plane_z + 0.03),
				Vector3(leaf_w, 0.030, 0.055), WOOD, false, Vector3.ZERO, false)
		# 套方：中间一圈小方框，格心不再只是均分的方格网
		var motif_w := leaf_w * 0.44
		var motif_h := inner_h * 0.30
		var motif_cy := inner_bottom + inner_h * 0.5
		for sx: float in [-1.0, 1.0]:
			kit.box(architecture, "academy_door_motif_v",
				Vector3(leaf_cx + sx * motif_w * 0.5, motif_cy, plane_z + 0.036),
				Vector3(0.028, motif_h, 0.06), WOOD, false, Vector3.ZERO, false)
		for sy: float in [-1.0, 1.0]:
			kit.box(architecture, "academy_door_motif_h",
				Vector3(leaf_cx, motif_cy + sy * motif_h * 0.5, plane_z + 0.036),
				Vector3(motif_w, 0.028, 0.06), WOOD, false, Vector3.ZERO, false)
		# 靠中缝的铜面叶 + 竖向拉手
		var pull_x := leaf_cx - side * leaf_w * 0.33
		kit.box(architecture, "academy_door_pull_plate",
			Vector3(pull_x, center.y - 0.12, plane_z + 0.085),
			Vector3(0.06, 0.30, 0.015), BRASS, false, Vector3.ZERO, false)
		kit.cylinder(architecture, "academy_door_pull",
			Vector3(pull_x, center.y - 0.12, plane_z + 0.11),
			0.022, 0.34, BRASS, false, Vector3(PI * 0.5, 0.0, 0.0), false, 10)


func _stair_ramp(node_name: String, start: Vector3, yaw: float, run: float, rise: float, width: float) -> void:
	# World-space walk ramp whose top face follows the stair tread line.
	var slope := atan2(rise, run)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope)
	var ramp_length := sqrt(run * run + rise * rise)
	var up_slope := basis * Vector3(0.0, 0.0, -1.0)
	var surface_normal := basis * Vector3.UP
	var center := start + up_slope * (ramp_length * 0.5) - surface_normal * 0.18
	kit.add_collision_transform(center, basis, Vector3(width, 0.36, ramp_length), node_name)


func _balustrade(
	node_name: String,
	start: Vector3,
	end: Vector3,
	base_y: float,
	material_key: String = METAL,
	hero: bool = false
) -> void:
	var before := architecture.get_child_count()
	var delta := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := delta.length()
	if length < 0.05:
		return
	var direction := delta / length
	var posts := maxi(2, int(ceil(length / 2.0)) + 1)
	for index in range(posts):
		var t := float(index) / float(posts - 1)
		var point := start.lerp(end, t)
		kit.box(architecture, node_name + "_post", Vector3(point.x, base_y + 0.55, point.z), Vector3(0.06, 1.1, 0.06), material_key, false)
	kit.beam_between(node_name + "_top", Vector3(start.x, base_y + 1.1, start.z), Vector3(end.x, base_y + 1.1, end.z), 0.075, material_key, false, 0.1)
	kit.beam_between(node_name + "_mid", Vector3(start.x, base_y + 0.62, start.z), Vector3(end.x, base_y + 0.62, end.z), 0.05, material_key, false, 0.05)
	kit.beam_between(node_name + "_low", Vector3(start.x, base_y + 0.2, start.z), Vector3(end.x, base_y + 0.2, end.z), 0.05, material_key, false, 0.05)
	var yaw := atan2(-direction.z, direction.x)
	# Local X of the collision box follows the run, so a rail along +X gets a
	# long box along X (not a perpendicular wall).
	kit.add_collision_transform(
		(start + end) * 0.5 + Vector3(0.0, base_y + 0.55, 0.0),
		Basis(Vector3.UP, yaw), Vector3(length, 1.1, 0.14), node_name + "_collision"
	)
	# Gate 9 阶段 2：可选 authored 钢栏杆替换（仅连桥栏杆使用 hero=true）。
	# 按 2 m 左右一段拼接，每段沿 X 略长于间距 2 cm，让相邻端柱搭接而不是完全
	# 重合成 z-fighting；只有全部分段都成功 spawn 才隐藏旧栏杆，资产缺失时旧
	# 程序化栏杆保持可见（安全回退）。碰撞代理不受影响。
	if not hero:
		return
	var procedural_end := architecture.get_child_count()
	var segments := maxi(1, int(round(length / 2.0)))
	var spacing := length / float(segments)
	# railing_steel_01 pivots at its segment start (2.14 m module, 70 mm rear
	# overhang), so the run is tiled forward from `start` and only X is scaled.
	# The old midpoint lerp + /2.0 scale both shifted the whole guard by half a
	# panel and made each segment 7 % longer than its spacing.
	var segment_scale := (spacing + 0.02) / 2.14
	var hero_yaw := rad_to_deg(yaw)
	var spawned := 0
	for index in range(segments):
		var point := start + direction * (spacing * float(index))
		var rail := add_hero_asset("railing_steel_01", Vector3(point.x, base_y, point.z), hero_yaw, {"name": "hero_railing_steel"})
		if rail != null:
			rail.scale = Vector3(segment_scale, 1.0, 1.0)
			spawned += 1
	if spawned != segments:
		return
	for index in range(before, procedural_end):
		var child := architecture.get_child(index)
		if child is Node3D:
			(child as Node3D).visible = false


