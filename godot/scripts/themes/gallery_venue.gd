extends "res://scripts/venue_base.gd"
## 艺术画廊 · 色廊与光庭（Chromatic Courts）
##
## 2026-12-20 入口立面重做：22 m 立面按对称开间
##   2.0 边墙 + 3.8 窗 + 2.5 墙垛 + 5.4 门廊 + 2.5 墙垛 + 3.8 窗 + 2.0 边墙
## 组织。中央 1.30 m 进深深古铜门廊、两樘等宽 3.8×3.1 m 窗、0.60 m 石勒脚、
## 2.0×1.0 m 石板分缝、0.38 m 石檐口 + 0.34 m 厚 1.5 m 出挑金属屋面。
## 只改外皮与前庭，不动室内房间、展位锚点、动线。
##
## 2026-12 材质与色彩修订版。空间沿用已扩建的 8 房间平面：
##   入口花园（镜池 + 砖墙 + 黄铜园门）→ 4.2 m 门厅 → 21×7 m 大画廊（双天窗）
##   → 13×5.7 m 色匣 → 20×12.3 m 光塔大厅（整幅天窗 + 环形吊灯）→ 16×12 m 光庭
##   → 夹层阅读廊（16×6.5 m）→ 西侧 12×15 m 沙龙。
##
## 本版重点：墙/地/木/软装改为画廊专属 CC0 贴图（assets/gallery/materials），不再
## 复用其他展馆反复出现的 gallery_white / gallery_floor / wall_plaster / floor_marble
## 等共享套；色彩收敛为温白石灰泥 + 灰褐微水泥 + 少量陶土/松绿重点墙；远景不再
## 堆街区盒子和山丘，改由带真实地平线的 autumn_park HDRI 秋色林带承担，近景只留
## 围墙、镜池、草坪、黄铜园门、小玻璃亭与光庭主树。
##
## 四个章节房间 ID（seq1 / seq2 / tall_room / courtyard）、13 个核心锚点 ID 与
## 「核心 13 + 扩展 17 = 30 锚点」契约保持不变；旧展览包的 placement 仍可加载。

# ---------------------------------------------------------------------------
# 材质键（全部在 _theme_materials 里由共享材质库派生，不改其他场馆）
# ---------------------------------------------------------------------------
const WALL_CREAM := "g_cream"
const WALL_EXTERIOR := "g_exterior_wall"
const WALL_TAUPE := "g_wall_taupe"
const WALL_ROSE := "g_rose"
const WALL_TEAL := "g_teal"
const WALL_INK := "g_ink"
const WALL_OCHRE := "g_ochre"
const CEIL := "g_ceil"
const CEIL_WARM := "g_ceil_warm"
const FLOOR := "g_floor"
const FLOOR_DARK := "g_floor_dark"
const FLOOR_OAK := "g_floor_oak"
const FLOOR_COURT := "g_floor_court"
const PATH := "g_path"
const GRAVEL := "g_gravel"
const LAWN := "g_lawn"
const BRICK := "g_brick"
const ROOF_CLAY := "g_roof_clay"
const ROOF_SLATE := "g_roof_slate"
const EAVE_ROOF := "g_eave_roof"
const EAVE_SOFFIT := "g_eave_soffit"
const FACADE_STONE := "g_facade_stone"
const FLOOR_EXTERIOR := "g_floor_exterior"
const FACADE_GLASS := "g_facade_glass"
const PORTAL_BRONZE := "g_portal_bronze"
const SIGN_TEAL := "g_sign_teal"
const HILL_FAR := "g_hill_far"
const HILL_MID := "g_hill_mid"
const WINDOW_DARK := "g_window_dark"
const CITY_SAND := "g_city_sand"
const CITY_DARK := "g_city_dark"
const MURAL_RUST := "g_mural_rust"
const MURAL_CREAM := "g_mural_cream"

const GLASS := "glass"
const METAL := "dark_steel"
const BRONZE := "brushed_brass"
const BRASS := "brass"
const OAK := "oak"
const OAK_LIGHT := "oak_light"
const WALNUT := "walnut"
const STONE := "stone_base"
const STONE_TRIM := "stone_base"
const STONE_LIGHT := "stone_trim"
const LIMESTONE := "limestone"
const SOFT := "emissive_soft"
const LENS := "lens_warm"
const WATER := "water"
const DARK := "black_steel"
const FELT := "acoustic_felt"
const PLINTH := "plinth_white"
const WALL := WALL_CREAM
const OCHRE := "accent_ochre"
const RUST := "accent_rust"

# ---------------------------------------------------------------------------
# 平面（数值为墙中线 / 室内完成面，+X 东，-Z 北，+Z 南）
# ---------------------------------------------------------------------------
const APPROACH_W := -11.0
const APPROACH_E := 11.0
const APPROACH_S := 12.0
const APPROACH_FAR := 34.0

const VEST_W := -10.5
const VEST_E := 10.5
const VEST_S := 12.0
const VEST_N := 9.0
const H_VEST := 4.2

const G_W := -10.5
const G_E := 10.5
const G_S := 9.0
const G_N := 2.0
const H_G := 5.6

const C_W := -6.5
const C_E := 6.5
const C_S := 2.0
const C_N := -3.7
const H_C := 3.8

const T_W := -12.0
const T_E := 8.0
const T_S := -3.7
const T_N := -16.0
const H_TALL := 8.0

const Y_W := 8.0
const Y_E := 24.0
const Y_S := -4.0
const Y_N := -16.0
const H_COURT := 8.6

const M_W := 8.0
const M_E := 24.0
const M_S := -16.0
const M_N := -22.5
const H_MEZZ := 3.9
const H_MEZZ_ROOF := 8.2

const S_W := -24.0
const S_E := -12.0
const S_S := -1.0
const S_N := -16.0
const H_SALON := 5.4

const T_FLOOR := 0.34
const T_WALL := 0.36
const T_WALL_HEAVY := 0.40
const T_CEIL := 0.18

const STAIR_WEST := 22.1
const STAIR_WIDTH := 1.5
const STAIR_START_Z := -8.8
const STAIR_RUN := 6.4
const STAIR_STEPS := 24
const STAIR_RISE := 3.9

const TREE_BASE := Vector3(12.7, 0.425, -7.9)
const TREE_HEIGHT := 6.8
const TREE_CROWN := 1.85

# 外景树冠共用的全局 MultiMesh 桶（3 次 draw call 容纳全部树冠叶卡）
var _leaf_dark: Array[Transform3D] = []
var _leaf_light: Array[Transform3D] = []
var _leaf_gold: Array[Transform3D] = []


func _init() -> void:
	venue_id = "gallery"


func _ready() -> void:
	super._ready()
	call_deferred("_dress_wall_art")


# ---------------------------------------------------------------------------
# 材质：奶油石膏 + 赤陶玫瑰 + 深孔雀蓝 + 靛蓝 + 赭金；地面为暖洞石 / 深色磨石
# ---------------------------------------------------------------------------


func _theme_materials(library: Dictionary) -> void:
	# 画廊专属 CC0 贴图（Poly Haven，CC0）：全部放在 assets/gallery/materials，
	# 不复用其他展馆反复出现的 gallery_white / gallery_floor / wall_plaster /
	# floor_marble / paving_courtyard 等共享套。墙、地、木、软装各自有独立贴图。
	library[WALL_CREAM] = _gallery_pbr("gal_limewash", 3.1, Color(1.0, 0.96, 0.91), 0.90, 0.0, true, 0.75, 0.12)
	# 入口外立面：Poly Haven 的 painted_plaster_wall 实拍宽度为 2 m，按 2 m
	# 铺贴才得到真实抹灰颗粒；同时启用 2.0 × 1.0 m 的石板分缝。此前 3.0 m 的
	# 铺贴把纹理尺度放大 1.5 倍，22 m 大墙只剩一片被染成米色的灰。分缝沿世界
	# 坐标生成在实体墙段上，洞口与玻璃不会被画到。
	library[WALL_EXTERIOR] = _gallery_pbr("gal_limestone", 2.0, Color(0.99, 0.95, 0.88), 0.88, 0.0, true, 1.10, 0.24)
	var exterior_wall: Material = library[WALL_EXTERIOR]
	_panel_joints(exterior_wall, 2.0, 0.5, 0.024, 0.32, 0.65, 0.14, 0.22, 0.24)
	if exterior_wall is ShaderMaterial:
		var exterior_shader := exterior_wall as ShaderMaterial
		# 墙脚 1.4 m 的返潮/雨痕，作为水往重力方向走的尺度线索；上部留给分缝。
		exterior_shader.set_shader_parameter("grime_height", 1.4)
		exterior_shader.set_shader_parameter("grime_color", Color(0.27, 0.23, 0.19))
		exterior_shader.set_shader_parameter("macro_scale", 0.14)
		exterior_shader.set_shader_parameter("specular_base", 0.28)
	# 灰褐微水泥墙：改用平滑的 painted_plaster_wall，比 plastered_wall_03 的大块
	# 补丁更干净，不会在沙龙/光塔墙上读成脏污混凝土。
	library[WALL_TAUPE] = _gallery_pbr("gal_limestone", 3.0, Color(0.86, 0.82, 0.76), 0.86, 0.0, true, 0.80, 0.10)
	library[WALL_ROSE] = _gallery_pbr("gal_sandplaster", 2.8, Color(0.84, 0.66, 0.57), 0.88, 0.0, true, 0.95, 0.10)
	library[WALL_TEAL] = _gallery_pbr("gal_limewash", 3.0, Color(0.32, 0.40, 0.35), 0.90, 0.0, true, 0.75, 0.12)
	library[WALL_INK] = _gallery_pbr("gal_cement", 2.5, Color(0.18, 0.25, 0.22), 0.88, 0.0, true, 0.90, 0.12)
	library[WALL_OCHRE] = _gallery_pbr("gal_cement", 2.8, Color(0.76, 0.69, 0.58), 0.88, 0.0, true, 0.85, 0.10)

	library[CEIL] = _gallery_pbr("gal_ceiling", 2.0, Color(0.97, 0.95, 0.91), 0.93, 0.0, true, 0.70, 0.10)
	library[CEIL_WARM] = _gallery_pbr("gal_cement", 2.4, Color(0.26, 0.22, 0.19), 0.88, 0.0, true, 0.90, 0.10)
	library[FLOOR] = _gallery_pbr("gal_floor_limestone", 4.0, Color(0.95, 0.92, 0.86), 0.64, 0.0, true, 0.80, 0.08)
	library[FLOOR_DARK] = _gallery_pbr("gal_floor_slate", 3.0, Color(0.88, 0.87, 0.84), 0.62, 0.0, true, 0.85, 0.08)
	library[FLOOR_OAK] = _gallery_pbr("gal_floor_wood", 2.4, Color(0.74, 0.75, 0.72), 0.68, 0.0, true, 0.80, 0.08)
	library[FLOOR_COURT] = _gallery_pbr("gal_floor_terracotta", 2.15, Color(0.86, 0.80, 0.72), 0.82, 0.0, true, 0.85, 0.08)
	library[PATH] = _gallery_pbr("gal_floor_terracotta", 2.15, Color(0.76, 0.71, 0.64), 0.88, 0.0, true, 0.90, 0.10)
	library[GRAVEL] = _gallery_pbr("gal_soil", 2.0, Color(0.95, 0.89, 0.80), 0.95, 0.0, true, 0.90, 0.12)
	library[LAWN] = _gallery_pbr("gal_lawn", 2.0, Color(0.76, 0.82, 0.70), 0.95, 0.0, true, 0.60, 0.12)
	# red_brick_03 的实拍宽度是 1 m：2.1 m 会把单砖放大到约 0.45 m，整面墙读成
	# 玩具积木。回到 1 m 并略去饱和度，让庭院砖墙退回背景。
	library[BRICK] = _gallery_pbr("gal_brick", 1.0, Color(0.84, 0.78, 0.72), 0.90, 0.0, true, 1.0, 0.10)
	library[ROOF_CLAY] = _gallery_pbr("gal_roof_clay", 2.2, Color(0.72, 0.68, 0.62), 0.86, 0.0, true, 0.90, 0.08)
	library[ROOF_SLATE] = _gallery_pbr("gal_roof_slate", 3.0, Color(0.78, 0.80, 0.82), 0.78, 0.0, true, 0.90, 0.08)
	# 入口挑檐：改成厚实的深色金属屋面，不再是压暗的板岩“薄黑片”。屋面
	# 下面另铺暖木檐底，阴影里才有反射光。
	library[EAVE_ROOF] = _gallery_pbr("gal_cement", 2.0, Color(0.17, 0.165, 0.155), 0.64, 0.22, true, 0.75, 0.08)
	library[EAVE_SOFFIT] = _gallery_pbr("gal_oak", 1.15, Color(0.42, 0.34, 0.27), 0.78, 0.0, true, 0.85, 0.10)
	var eave_soffit: Material = library[EAVE_SOFFIT]
	if eave_soffit is ShaderMaterial:
		# 檐底是哑光木，不抢高光；低角度太阳在左端曾打出一块白亮斑。
		(eave_soffit as ShaderMaterial).set_shader_parameter("roughness_base", 0.92)
		(eave_soffit as ShaderMaterial).set_shader_parameter("specular_base", 0.16)
	# 立面深色石材：窗台、窗楣、勒脚、檐口压顶共用。比墙面深 2–3 个明度级，
	# 才可能在 30 m 外把洞口和基座读出来。
	library[FACADE_STONE] = _gallery_pbr("gal_limestone", 2.0, Color(0.72, 0.68, 0.61), 0.74, 0.0, true, 0.85, 0.10)
	# 前庭中轴铺装：比室内地面更哑光、稍暗，避免正午高光把视线从立面上抢走。
	library[FLOOR_EXTERIOR] = _gallery_pbr("gal_floor_limestone", 4.0, Color(0.82, 0.78, 0.71), 0.82, 0.0, true, 0.75, 0.12)
	# 深古铜门廊：粗糙的金属包板，不是亮金。它给 22 m 浅墙一个真正深的
	# 入口体量和明确的材料对位。
	library[PORTAL_BRONZE] = _gallery_pbr("gal_cement", 2.4, Color(0.21, 0.17, 0.13), 0.50, 0.42, true, 0.70, 0.08)
	var facade_stone: Material = library[FACADE_STONE]
	if facade_stone is ShaderMaterial:
		(facade_stone as ShaderMaterial).set_shader_parameter("roughness_base", 0.84)
		(facade_stone as ShaderMaterial).set_shader_parameter("specular_base", 0.32)
	# 立面玻璃：在共享透明玻璃上叠 14% 的冷灰膜和很低粗糙度。它不是要“挡住”
	# 室内，而是让窗在掠射角能反射天空、在正面保留一层很淡的釉，别再读成洞。
	var facade_glass := (library["glass"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	facade_glass.albedo_color = Color(0.54, 0.63, 0.66, 0.14)
	facade_glass.roughness = 0.05
	library[FACADE_GLASS] = facade_glass
	# 前庭中轴铺装是室外干石材：把高光压低，别让一条塑料反光抢走立面。
	var exterior_floor: Material = library[FLOOR_EXTERIOR]
	if exterior_floor is ShaderMaterial:
		(exterior_floor as ShaderMaterial).set_shader_parameter("roughness_base", 0.95)
		(exterior_floor as ShaderMaterial).set_shader_parameter("specular_base", 0.26)

	# 小五金与标牌：不再复用共享的 worn metal 纹理。
	library[BRONZE] = Materials.with_tint(null, Color(0.25, 0.21, 0.145), 0.36, 0.78)
	library["dark_steel"] = Materials.with_tint(null, Color(0.14, 0.15, 0.15), 0.42, 0.55)
	library[SIGN_TEAL] = Materials.with_tint(null, Color(0.085, 0.145, 0.135), 0.44, 0.25)
	library[WINDOW_DARK] = Materials.with_tint(null, Color(0.035, 0.045, 0.045), 0.25, 0.15)

	# 外景/装置的旧键保留但改为画廊新贴图派生；当前外景不再用大体量街区与山丘。
	library[HILL_FAR] = _gallery_pbr("gal_lawn", 30.0, Color(0.60, 0.66, 0.64), 0.98, 0.0, true, 0.20, 0.06)
	library[HILL_MID] = _gallery_pbr("gal_lawn", 24.0, Color(0.48, 0.54, 0.48), 0.98, 0.0, true, 0.20, 0.06)
	library[CITY_SAND] = _gallery_pbr("gal_brick", 3.0, Color(0.90, 0.84, 0.76), 0.90, 0.0, true, 0.60, 0.08)
	library[CITY_DARK] = _gallery_pbr("gal_cement", 3.0, Color(0.60, 0.55, 0.49), 0.90, 0.0, true, 0.60, 0.08)
	library[MURAL_RUST] = _gallery_pbr("gal_limestone", 1.2, Color(0.70, 0.46, 0.36), 0.82, 0.0, true, 0.80, 0.06)
	library[MURAL_CREAM] = _gallery_pbr("gal_limestone", 1.2, Color(0.94, 0.90, 0.83), 0.84, 0.0, true, 0.80, 0.06)

	# 展台、家具、展签共用键：覆盖为画廊专属木/石/布，旧展览包也会自动用上新材质。
	library[WALNUT] = _gallery_pbr("gal_walnut", 1.25, Color(0.58, 0.49, 0.41), 0.50, 0.0, true, 1.0, 0.10)
	library[OAK] = _gallery_pbr("gal_oak", 1.15, Color(0.80, 0.73, 0.64), 0.58, 0.0, true, 0.95, 0.10)
	library[OAK_LIGHT] = _gallery_pbr("gal_oak", 1.15, Color(0.92, 0.86, 0.78), 0.60, 0.0, true, 0.95, 0.10)
	library["limestone_light"] = _gallery_pbr("gal_limestone", 1.5, Color(0.95, 0.91, 0.85), 0.62, 0.0, true, 0.55, 0.06)
	library[LIMESTONE] = _gallery_pbr("gal_limestone", 2.0, Color(0.88, 0.84, 0.77), 0.66, 0.0, true, 0.60, 0.06)
	library["stone_dark"] = _gallery_pbr("gal_floor_slate", 1.4, Color(0.52, 0.52, 0.50), 0.68, 0.0, true, 0.70, 0.06)
	library[STONE] = _gallery_pbr("gal_limestone", 1.2, Color(0.64, 0.60, 0.54), 0.78, 0.0, true, 0.65, 0.08)
	library[STONE_LIGHT] = _gallery_pbr("gal_limestone", 1.0, Color(0.88, 0.84, 0.77), 0.62, 0.0, true, 0.50, 0.06)
	library[PLINTH] = _gallery_pbr("gal_limestone", 1.0, Color(1.0, 0.97, 0.92), 0.55, 0.0, true, 0.40, 0.05)
	library["plinth_dark"] = _gallery_pbr("gal_floor_slate", 1.2, Color(0.34, 0.33, 0.31), 0.56, 0.0, true, 0.50, 0.06)
	library["runner"] = _gallery_pbr("gal_wool", 1.05, Color(0.95, 0.92, 0.87), 0.94, 0.0, true, 1.0, 0.08)
	library["soil"] = _gallery_pbr("gal_soil", 0.65, Color(0.36, 0.30, 0.24), 0.96, 0.0, true, 1.0, 0.08)
	library["soil_light"] = _gallery_pbr("gal_soil", 0.65, Color(0.58, 0.50, 0.40), 0.95, 0.0, true, 1.0, 0.08)
	library["tree_bark"] = _gallery_pbr("gal_walnut", 0.55, Color(0.27, 0.20, 0.14), 0.86, 0.0, true, 1.4, 0.06)
	library["tree_bark_light"] = _gallery_pbr("gal_walnut", 0.55, Color(0.38, 0.29, 0.20), 0.82, 0.0, true, 1.2, 0.06)
	# 叶色统一降饱和到灰绿/橄榄/旧金，配合秋季地平线。
	library["leaf_card"] = Materials.with_tint(library["leaf_card"], Color(0.80, 0.84, 0.76), 0.72, 0.0)
	library["leaf_card_light"] = Materials.with_tint(library["leaf_card_light"], Color(0.88, 0.90, 0.80), 0.72, 0.0)
	library["leaf_card_dark"] = Materials.with_tint(library["leaf_card_dark"], Color(0.70, 0.76, 0.70), 0.74, 0.0)
	library["leaf_card_gold"] = Materials.with_tint(library["leaf_card_gold"], Color(0.86, 0.80, 0.66), 0.72, 0.0)


func _gallery_pbr(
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
		set_name, "res://assets/gallery/materials/%s/" % set_name, world_size, tint,
		roughness, metallic, use_albedo, normal_strength, macro_variation
	)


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


func _material(material_key: String, fallback: String = WALL) -> Material:
	var resolved: Material = materials.get(material_key, null)
	if resolved != null:
		return resolved
	return materials.get(fallback, materials.get("plaster"))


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
	mesh.radial_segments = 10
	mesh.rings = 1
	instance.mesh = mesh
	instance.material_override = _material(material_key, BRONZE)
	var up_vector := Vector3.FORWARD if absf(delta.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
	instance.transform = Transform3D(
		Basis.looking_at(delta, up_vector) * Basis(Vector3.RIGHT, PI * 0.5), (from + to) * 0.5)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else theme_props).add_child(instance)
	return instance


func _opening_lining(
	node_name: String,
	center_bottom: Vector3,
	width: float,
	height: float,
	wall_thickness: float,
	yaw_degrees: float,
	material_key: String = METAL
) -> void:
	var group := Node3D.new()
	group.name = node_name
	group.position = center_bottom
	group.rotation.y = deg_to_rad(yaw_degrees)
	architecture.add_child(group)
	var edge := 0.026
	var depth := maxf(wall_thickness, 0.06) + 0.016
	# 门套座进洞口一个 edge：竖框/横框内表面退入洞内，墙洞切面被门套体量
	# 遮住。原先内表面正好落在 width/2，与 wall_with_openings 的洞口切面
	# 0.00mm 同向共面，行走时在两种材质间来回闪（黑框白点/白墙黑点）。
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "lining_jamb",
			Vector3(side * (width * 0.5 - edge * 0.5), height * 0.5, 0.0),
			Vector3(edge, height, depth), material_key, 0.004, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "lining_head", Vector3(0.0, height - edge * 0.5, 0.0),
		Vector3(maxf(width - edge * 2.0, 0.01), edge, depth), material_key, 0.004, false, Vector3.ZERO, false)


func _line_opening(
	node_name: String,
	start: Vector3,
	end: Vector3,
	offset: float,
	width: float,
	bottom: float,
	top: float,
	wall_thickness: float,
	material_key: String = METAL
) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.01:
		return
	var direction := horizontal / length
	var yaw := rad_to_deg(atan2(-direction.z, direction.x))
	var center := start + direction * (offset + width * 0.5) + Vector3(0.0, bottom, 0.0)
	_opening_lining(node_name, center, width, top - bottom, wall_thickness, yaw, material_key)


func _aimed_track_head(node_name: String, position: Vector3, target: Vector3) -> void:
	var direction := target - position
	if direction.length() < 0.05:
		direction = Vector3.DOWN
	direction = direction.normalized()
	var head: Node3D = kit.light_fixture(theme_props, node_name, position, "track_spot", METAL, LENS, 0.0, 1.0)
	head.transform = Transform3D(Basis.looking_at(direction, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), position)


func _guard(node_name: String, center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	kit.add_collision_transform(center, basis, size, node_name)


# ---------------------------------------------------------------------------
# 玻璃与窗框（开口留洞后统一补玻璃、竖梃、横档与碰撞挡板）
# ---------------------------------------------------------------------------


func _glazing_z(
	node_name: String, x0: float, x1: float, z: float, y0: float, y1: float,
	divisions: int, frame_mat: String = BRONZE, transoms: Array = [], deep: float = 0.28,
	guard: bool = true, frame_bar: float = 0.085, mullion_w: float = 0.048,
	glass_mat: String = GLASS
) -> void:
	var cx := (x0 + x1) * 0.5
	var cy := (y0 + y1) * 0.5
	var w := absf(x1 - x0)
	var h := absf(y1 - y0)
	kit.box(architecture, node_name + "_glass", Vector3(cx, cy, z), Vector3(w, h, 0.035), glass_mat, false, Vector3.ZERO, false)
	var bar := frame_bar
	# 框料中心向洞内压 2cm：内表面越过洞口边界 2cm，框体吞掉墙洞切面，
	# 不再与之 0.00mm 共面。框料尺寸不变。
	var overlap := 0.02
	for side: float in [-1.0, 1.0]:
		_chamfer(node_name + "_jamb", Vector3(cx + side * (w * 0.5 + bar * 0.5 - overlap), cy, z),
			Vector3(bar, h + bar * 2.0, deep), frame_mat, 0.008, 0.0, architecture, false)
		_chamfer(node_name + "_lintel", Vector3(cx, cy + side * (h * 0.5 + bar * 0.5 - overlap), z),
			Vector3(w + bar * 2.0, bar, deep), frame_mat, 0.008, 0.0, architecture, false)
	for i in range(1, divisions):
		var bx := x0 + (x1 - x0) * float(i) / float(divisions)
		kit.box(architecture, node_name + "_mullion", Vector3(bx, cy, z),
			Vector3(mullion_w, h, maxf(0.06, deep * 0.6)), frame_mat, false, Vector3.ZERO, false)
	for raw_t: Variant in transoms:
		var ty := y0 + h * float(raw_t)
		kit.box(architecture, node_name + "_transom", Vector3(cx, ty, z),
			Vector3(w, mullion_w, maxf(0.06, deep * 0.6)), frame_mat, false, Vector3.ZERO, false)
	if guard:
		_guard(node_name + "_guard", Vector3(cx, cy, z), Vector3(w + 0.16, h + 0.16, 0.26))


func _glazing_x(
	node_name: String, x: float, z0: float, z1: float, y0: float, y1: float,
	divisions: int, frame_mat: String = BRONZE, transoms: Array = [], deep: float = 0.28,
	guard: bool = true
) -> void:
	var cz := (z0 + z1) * 0.5
	var cy := (y0 + y1) * 0.5
	var w := absf(z1 - z0)
	var h := absf(y1 - y0)
	kit.box(architecture, node_name + "_glass", Vector3(x, cy, cz), Vector3(0.035, h, w), GLASS, false, Vector3.ZERO, false)
	var bar := 0.085
	# 与 _glazing_z 相同的 2cm 座入量，避免框料内表面与窗洞切面共面。
	var overlap := 0.02
	for side: float in [-1.0, 1.0]:
		_chamfer(node_name + "_jamb", Vector3(x, cy, cz + side * (w * 0.5 + bar * 0.5 - overlap)),
			Vector3(deep, h + bar * 2.0, bar), frame_mat, 0.008, 0.0, architecture, false)
		_chamfer(node_name + "_lintel", Vector3(x, cy + side * (h * 0.5 + bar * 0.5 - overlap), cz),
			Vector3(deep, bar, w + bar * 2.0), frame_mat, 0.008, 0.0, architecture, false)
	for i in range(1, divisions):
		var bz := z0 + (z1 - z0) * float(i) / float(divisions)
		kit.box(architecture, node_name + "_mullion", Vector3(x, cy, bz),
			Vector3(maxf(0.06, deep * 0.6), h, 0.048), frame_mat, false, Vector3.ZERO, false)
	for raw_t: Variant in transoms:
		var ty := y0 + h * float(raw_t)
		kit.box(architecture, node_name + "_transom", Vector3(x, ty, cz),
			Vector3(maxf(0.06, deep * 0.6), 0.048, w), frame_mat, false, Vector3.ZERO, false)
	if guard:
		_guard(node_name + "_guard", Vector3(x, cy, cz), Vector3(0.26, h + 0.16, w + 0.16))


func _floor_lines(node_name: String, x0: float, z0: float, x1: float, z1: float, width: float, material_key: String, y: float = 0.006) -> void:
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	_detail(node_name + "_n", Vector3(cx, y, z0), Vector3(absf(x1 - x0) + width, 0.012, width), material_key)
	_detail(node_name + "_s", Vector3(cx, y, z1), Vector3(absf(x1 - x0) + width, 0.012, width), material_key)
	_detail(node_name + "_w", Vector3(x0, y, cz), Vector3(width, 0.012, absf(z1 - z0) - width), material_key)
	_detail(node_name + "_e", Vector3(x1, y, cz), Vector3(width, 0.012, absf(z1 - z0) - width), material_key)


func _torus(node_name: String, center: Vector3, inner: float, outer: float, material_key: String, vertical: bool = false, parent: Node3D = null) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = node_name
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 48
	torus.ring_segments = 12
	ring.mesh = torus
	ring.material_override = _material(material_key, BRONZE)
	ring.position = center
	if vertical:
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else theme_props).add_child(ring)
	return ring


# ---------------------------------------------------------------------------
# 树：全部改用分层叶卡树，树冠叶卡汇入全局 MultiMesh（3 次 draw call）
# ---------------------------------------------------------------------------


func _slender_tree(
	node_name: String, base: Vector3, height: float, spread: float, seed: int,
	autumn: bool = false, density: float = 1.0, batch_leaves: bool = true
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var s := height / 5.8
	var local_dark: Array[Transform3D] = []
	var local_light: Array[Transform3D] = []
	var local_gold: Array[Transform3D] = []
	var trunk_h := height * 0.54
	kit.detail_cylinder(theme_props, node_name + "_trunk", base + Vector3(0.0, trunk_h * 0.5, 0.0),
		0.046 * s, 0.115 * s, trunk_h, "tree_bark", Vector3.ZERO, true, 10)
	for index in range(4):
		var angle := TAU * float(index) / 4.0 + rng.randf_range(-0.4, 0.4)
		_tube_between(node_name + "_root",
			base + Vector3(cos(angle) * 0.10 * s, 0.05, sin(angle) * 0.10 * s),
			base + Vector3(cos(angle) * 0.34 * s, 0.18, sin(angle) * 0.34 * s), 0.032 * s, "tree_bark")
	var cluster_centers: Array[Vector3] = []
	var tiers: Array[Dictionary] = [
		{"y": 0.56, "radius": 1.0, "count": 5, "lift": 0.10},
		{"y": 0.73, "radius": 0.82, "count": 5, "lift": 0.10},
		{"y": 0.89, "radius": 0.46, "count": 4, "lift": 0.06},
	]
	for tier in tiers:
		var tier_y := float(tier["y"])
		var tier_radius := float(tier["radius"])
		var tier_count := int(tier["count"])
		for index in range(tier_count):
			var angle := TAU * float(index) / float(tier_count) + rng.randf_range(-0.42, 0.42) + tier_y * 3.1
			var reach := spread * tier_radius * (0.74 + rng.randf_range(-0.10, 0.12))
			var tip := base + Vector3(cos(angle) * reach,
				height * (tier_y + float(tier["lift"]) + rng.randf_range(-0.03, 0.03)),
				sin(angle) * reach)
			var fork := base + Vector3(cos(angle) * reach * 0.16, height * (tier_y - 0.17), sin(angle) * reach * 0.16)
			_tube_between(node_name + "_branch", fork, tip, 0.026 * s, "tree_bark")
			cluster_centers.append(tip)
	var leaf_count := int(round(250.0 * density))
	var scatter := 0.40 * clampf(spread / 1.5, 0.7, 1.35)
	for index in range(leaf_count):
		var center := cluster_centers[index % cluster_centers.size()]
		var local := Vector3(rng.randf_range(-scatter, scatter), rng.randf_range(-scatter * 0.72, scatter * 0.78), rng.randf_range(-scatter, scatter))
		var scale_value := rng.randf_range(0.78, 1.34)
		var basis := Basis.from_euler(Vector3(
			rng.randf_range(-1.2, 1.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.9, 0.9)
		)).scaled(Vector3(scale_value, scale_value, scale_value))
		var transform := Transform3D(basis, center + local)
		var roll := rng.randf()
		if autumn:
			if roll < 0.26:
				if batch_leaves: _leaf_dark.append(transform)
				else: local_dark.append(transform)
			elif roll < 0.62:
				if batch_leaves: _leaf_light.append(transform)
				else: local_light.append(transform)
			else:
				if batch_leaves: _leaf_gold.append(transform)
				else: local_gold.append(transform)
		else:
			if roll < 0.40:
				if batch_leaves: _leaf_dark.append(transform)
				else: local_dark.append(transform)
			elif roll < 0.87:
				if batch_leaves: _leaf_light.append(transform)
				else: local_light.append(transform)
			else:
				if batch_leaves: _leaf_gold.append(transform)
				else: local_gold.append(transform)
	if not batch_leaves:
		var leaf_mesh := QuadMesh.new()
		leaf_mesh.size = Vector2(0.26, 0.36)
		if not local_dark.is_empty():
			_prop_multimesh(node_name + "_leaves", leaf_mesh, "leaf_card", local_dark)
		if not local_light.is_empty():
			_prop_multimesh(node_name + "_leaves_light", leaf_mesh, "leaf_card_light", local_light)
		if not local_gold.is_empty():
			_prop_multimesh(node_name + "_leaves_gold", leaf_mesh, "leaf_card_gold", local_gold)


func _flush_grove_leaves() -> void:
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.26, 0.36)
	if not _leaf_dark.is_empty():
		_prop_multimesh("grove_leaves_dark", leaf_mesh, "leaf_card", _leaf_dark)
	if not _leaf_light.is_empty():
		_prop_multimesh("grove_leaves_light", leaf_mesh, "leaf_card_light", _leaf_light)
	if not _leaf_gold.is_empty():
		_prop_multimesh("grove_leaves_gold", leaf_mesh, "leaf_card_gold", _leaf_gold)
	_leaf_dark.clear()
	_leaf_light.clear()
	_leaf_gold.clear()


func _context_tree(prefix: String, x: float, z: float, height: float, spread: float, seed: int, autumn: bool = false, density: float = 0.72) -> void:
	_slender_tree(prefix, Vector3(x, -0.10, z), height, spread, seed, autumn, density, true)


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


func _skylight_grid(node_name: String, center: Vector3, size: Vector2, spacing: float, material_key: String = METAL) -> void:
	var count_z := maxi(2, int(floor(size.y / maxf(spacing, 0.2))) + 1)
	var mesh_x := BoxMesh.new()
	mesh_x.size = Vector3(size.x, 0.05, 0.055)
	var transforms_x: Array[Transform3D] = []
	for index in range(count_z):
		var z := center.z - size.y * 0.5 + size.y * float(index) / float(count_z - 1)
		transforms_x.append(Transform3D(Basis.IDENTITY, Vector3(center.x, center.y, z)))
	_prop_multimesh(node_name + "_x", mesh_x, material_key, transforms_x)
	var count_x := maxi(2, int(floor(size.x / maxf(spacing, 0.2))) + 1)
	var mesh_z := BoxMesh.new()
	mesh_z.size = Vector3(0.05, 0.05, size.y)
	var transforms_z: Array[Transform3D] = []
	for index in range(count_x):
		var x := center.x - size.x * 0.5 + size.x * float(index) / float(count_x - 1)
		transforms_z.append(Transform3D(Basis.IDENTITY, Vector3(x, center.y + 0.015, center.z)))
	_prop_multimesh(node_name + "_z", mesh_z, material_key, transforms_z)
	for side: float in [-1.0, 1.0]:
		kit.beam_between(node_name + "_beam", Vector3(center.x + side * (size.x * 0.5 - 0.35), center.y + 0.03, center.z - size.y * 0.5),
			Vector3(center.x + side * (size.x * 0.5 - 0.35), center.y + 0.03, center.z + size.y * 0.5),
			0.07, material_key, false, 0.09)


func _threshold(node_name: String, center_x: float, center_z: float, width: float, along_x: bool, material_key: String = LIMESTONE, base_y: float = 0.0) -> void:
	var size := Vector3(width, 0.035, 0.34) if along_x else Vector3(0.34, 0.035, width)
	_chamfer(node_name, Vector3(center_x, base_y + 0.0175, center_z), size, material_key, 0.008, 0.0, architecture, false)


func _build_theme() -> void:
	_build_ground_and_approach()
	_build_context()
	_build_entry()
	_build_grand_gallery()
	_build_cabinet()
	_build_tall_hall()
	_build_courtyard()
	_build_mezzanine()
	_build_salon()
	_build_displays()


# ---------------------------------------------------------------------------
# 场地、入口花园与镜池
# ---------------------------------------------------------------------------


func _build_ground_and_approach() -> void:
	# 整个园区的大草坪（视觉底板，不参与碰撞）
	kit.floor_rect("site_ground", Rect2(-200.0, -200.0, 400.0, 400.0), -0.16, 0.30, LAWN, false)
	# 入口花园：22 × 22 m 可行走前庭
	kit.floor_rect("forecourt_floor", Rect2(APPROACH_W, APPROACH_S, APPROACH_E - APPROACH_W, APPROACH_FAR - APPROACH_S), 0.0, T_FLOOR, PATH, true)
	kit.floor_rect("forecourt_spine", Rect2(-3.0, 12.0, 6.0, 22.0), 0.010, 0.03, FLOOR_EXTERIOR, false)
	# 中轴两侧 26 cm 深色石材压边 + 细铜线：把前庭步道从“发亮的大平板”变成
	# 一条有边界的到达路径，同时压低正午反光。
	for side: float in [-1.0, 1.0]:
		kit.floor_rect("forecourt_spine_border", Rect2(side * 3.0 - (0.26 if side > 0.0 else 0.0), 12.0, 0.26, 22.0), 0.014, 0.014, FACADE_STONE, false)
	kit.floor_rect("forecourt_east_bed", Rect2(3.6, 15.4, 6.8, 16.8), 0.016, 0.02, LAWN, false)
	_detail("forecourt_spine_edge_w", Vector3(-3.0, 0.018, 23.0), Vector3(0.06, 0.012, 22.0), BRONZE)
	_detail("forecourt_spine_edge_e", Vector3(3.0, 0.018, 23.0), Vector3(0.06, 0.012, 22.0), BRONZE)
	for row in range(3):
		var z := 14.0 + 6.8 * float(row)
		_detail("forecourt_spine_cross", Vector3(0.0, 0.018, z), Vector3(6.0, 0.012, 0.06), BRONZE)

	# 镜池：4.6 × 13.4 m，深色池底 + 浅水 + 厚石压顶
	var pool_x := -6.3
	var pool_z := 21.9
	kit.box(architecture, "mirror_pool_bed", Vector3(pool_x, 0.016, pool_z), Vector3(4.6, 0.032, 13.4), FLOOR_DARK, false, Vector3.ZERO, false)
	kit.box(architecture, "mirror_pool_water", Vector3(pool_x, 0.039, pool_z), Vector3(4.54, 0.012, 13.34), WATER, false, Vector3.ZERO, false)
	_chamfer("mirror_pool_coping_n", Vector3(pool_x, 0.062, 15.06), Vector3(5.18, 0.124, 0.30), LIMESTONE, 0.014, 0.0, architecture, false)
	_chamfer("mirror_pool_coping_s", Vector3(pool_x, 0.062, 28.74), Vector3(5.18, 0.124, 0.30), LIMESTONE, 0.014, 0.0, architecture, false)
	_chamfer("mirror_pool_coping_w", Vector3(-8.75, 0.058, pool_z), Vector3(0.28, 0.116, 13.4), LIMESTONE, 0.014, 0.0, architecture, false)
	_chamfer("mirror_pool_coping_e", Vector3(-3.85, 0.058, pool_z), Vector3(0.28, 0.116, 13.4), LIMESTONE, 0.014, 0.0, architecture, false)
	# 池底六块踏步石，让水面有尺度参照
	for index in range(5):
		var stone_z := 16.4 + float(index) * 2.4
		_chamfer("pool_step_stone", Vector3(pool_x + (0.35 if index % 2 == 0 else -0.35), 0.056, stone_z),
			Vector3(0.82, 0.035, 1.15), STONE_LIGHT, 0.02, float(8 - index * 4), architecture, false)
	_guard("mirror_pool_guard", Vector3(pool_x, 0.45, pool_z), Vector3(5.2, 0.9, 14.0))

	# 围墙：真尺度赤陶砖 + 深色石压顶，2.4 m 高。原来 2.8 m 红砖墙与 7 m
	# 立面同宽同高、颜色又重，把建筑压成了院墙的端板；降低并去饱和后，立面
	# 重新成为画面的主体。墙后直接接 HDRI 秋色林带。
	kit.wall_z("approach_wall_west", APPROACH_W, APPROACH_S, APPROACH_FAR, 0.0, 2.4, 0.36, BRICK, true)
	kit.wall_z("approach_wall_east", APPROACH_E, APPROACH_S, APPROACH_FAR, 0.0, 2.4, 0.36, BRICK, true)
	kit.wall_with_openings(
		"approach_gate_wall", Vector3(APPROACH_W, 0.0, APPROACH_FAR), Vector3(APPROACH_E, 0.0, APPROACH_FAR),
		3.4, 0.4, BRICK, [{"offset": 8.6, "width": 4.8, "bottom": 0.0, "top": 3.05}],
		true, STONE, ""
	)
	_chamfer("approach_coping_w", Vector3(APPROACH_W, 2.47, 23.0), Vector3(0.54, 0.16, 22.0), FACADE_STONE, 0.014, 0.0, architecture, false)
	_chamfer("approach_coping_e", Vector3(APPROACH_E, 2.47, 23.0), Vector3(0.54, 0.16, 22.0), FACADE_STONE, 0.014, 0.0, architecture, false)
	_chamfer("approach_coping_s", Vector3(0.0, 3.47, APPROACH_FAR), Vector3(22.54, 0.14, 0.58), LIMESTONE, 0.012, 0.0, architecture, false)
	# 旧版每 4 m 一根的浅色壁柱已撤掉：它们把长墙切成重复的竖条，却没有结构
	# 或排水上的理由。砖墙用真尺度砖、压顶和一条干净的阴影自己成立。
	# 南门：砖门楼。门洞常开（原黄铜竖栅与挡人碰撞已按"走出大门=离馆"动线
	# 移除），玩家穿过门楼即踏上林荫道；走出楼外 1.2 m 触发退出展馆。
	for x_pos: float in [-2.55, 2.55]:
		_chamfer("approach_gate_pier", Vector3(x_pos, 1.78, APPROACH_FAR), Vector3(0.46, 3.56, 0.64), LIMESTONE, 0.018, 0.0, architecture, false)
		_chamfer("approach_gate_pier_cap", Vector3(x_pos, 3.62, APPROACH_FAR), Vector3(0.58, 0.12, 0.76), BRONZE, 0.014, 0.0, architecture, false)
	# 2026-12-20：门内两侧的砖缸花钵（gate_urn）按截图要求整组删除。
	# 入口花园中央步道灯：矮铜柱 + 暖光片
	for z: float in [17.6, 24.4, 30.2]:
		for side: float in [-1.0, 1.0]:
			_chamfer("garden_bollard", Vector3(side * 3.32, 0.28, z), Vector3(0.12, 0.56, 0.12), BRONZE, 0.012, 0.0, theme_props, false)
			_detail("garden_bollard_lens", Vector3(side * 3.32, 0.58, z), Vector3(0.135, 0.055, 0.135), LENS)
	# 2026-12-20：东侧绿地的抽象铜环雕塑（环/基座/叶片）按截图要求整组删除。


# ---------------------------------------------------------------------------
# 入口立面、门厅
# ---------------------------------------------------------------------------


func _build_entry() -> void:
	# 入口立面（2026-12-20 重做）：不动门厅/展厅内部，只把外立面真正“建”出来。
	#   1) 22 m 立面按对称开间：2.0 边墙 + 3.8 窗 + 2.5 墙垛 + 5.4 门廊 +
	#      2.5 墙垛 + 3.8 窗 + 2.0 边墙。两窗同尺寸 3.8×3.1 m，窗中心 ±7.1 m，
	#      窗台 1.1 m、窗头 4.2 m；原来“一宽一窄”的住宅式开窗撤掉。
	#   2) 1.30 m 进深的深古铜门廊（5.4×4.9 m）+ 0.82 m 净深墙洞，门洞仍是
	#      3.4×3.6 m，原有动线、门槛、展位锚点不变。
	#   3) 0.34 m 厚金属挑檐 + 0.38 m 石檐口 + 暖木檐底 + 檐下阴影槽；檐口
	#      挑出 1.5 m，第一次真正能投下阴影。
	#   4) 0.60 m 深色石勒脚、220 mm 厚窗台/窗楣、2.0×1.0 m 石板分缝。
	var facade_h := 7.0
	var win_w := 3.8
	var win_cx := 7.1
	var win_bottom := 1.1
	# 窗顶比门厅吊顶（H_VEST=4.2）低 2cm：窗顶墙面切面（朝下）原先与
	# 吊顶底面 0.00mm 同向共面（吊顶伸到 VEST_S 墙中线），行走时窗楣
	# 上方一条 0.2m 深的石灰岩/吊顶交界带来回闪。
	var win_top := 4.18
	kit.wall_with_openings(
		"south_facade", Vector3(APPROACH_W, 0.0, VEST_S), Vector3(APPROACH_E, 0.0, VEST_S),
		facade_h, 0.5, WALL_EXTERIOR, [
			{"offset": 11.0 - win_cx - win_w * 0.5, "width": win_w, "bottom": win_bottom, "top": win_top},
			{"offset": 9.3, "width": 3.4, "bottom": 0.0, "top": 3.6},
			{"offset": 11.0 + win_cx - win_w * 0.5, "width": win_w, "bottom": win_bottom, "top": win_top},
		], true, FACADE_STONE, ""
	)
	# 两樘同宽高窗：玻璃退到墙面以内约 0.27 m，框料从 85 mm 加到 130 mm，
	# 竖向三分、上部一道横梃；深古铜窗框和浅石墙形成第一层材料对比。
	_glazing_z("facade_west_window", -win_cx - win_w * 0.5, -win_cx + win_w * 0.5, VEST_S - 0.02, win_bottom, win_top, 3, PORTAL_BRONZE, [0.58], 0.40, true, 0.13, 0.058, FACADE_GLASS)
	_glazing_z("facade_east_window", win_cx - win_w * 0.5, win_cx + win_w * 0.5, VEST_S - 0.02, win_bottom, win_top, 3, PORTAL_BRONZE, [0.58], 0.40, true, 0.13, 0.058, FACADE_GLASS)
	for side: float in [-1.0, 1.0]:
		var cx: float = side * win_cx
		# 220 mm 厚的深色石窗台，出挑约 440 mm，下面一条 60 mm 阴影槽；
		# 窗楣 220 mm 厚、出挑约 390 mm，压住上方墙面并给窗洞投下真实阴影。
		_chamfer("facade_window_sill", Vector3(cx, win_bottom - 0.106, 12.42), Vector3(win_w + 0.42, 0.22, 0.54), FACADE_STONE, 0.018, 0.0, architecture, false)
		_detail("facade_window_sill_reveal", Vector3(cx, win_bottom - 0.24, 12.265), Vector3(win_w + 0.42, 0.04, 0.06), PORTAL_BRONZE)
		_chamfer("facade_window_head", Vector3(cx, win_top + 0.15, 12.40), Vector3(win_w + 0.42, 0.22, 0.48), FACADE_STONE, 0.018, 0.0, architecture, false)
	# 0.60 m 深色石勒脚：在 5.4 m 门廊处断开，顶上一道 50 mm 阴影槽。
	for side: float in [-1.0, 1.0]:
		var plinth_cx: float = side * 6.85
		_chamfer("facade_plinth", Vector3(plinth_cx, 0.30, 12.36), Vector3(8.30, 0.60, 0.22), FACADE_STONE, 0.02, 0.0, architecture, false)
		_detail("facade_plinth_reveal", Vector3(plinth_cx, 0.625, 12.248), Vector3(8.30, 0.05, 0.02), PORTAL_BRONZE)
	# 窗上水平分缝：上方 0.18 m 石线脚 + 其下 0.08 m 深色阴影槽。它从两樘窗
	# 的窗楣上方连续通过，把 2.8 m 高的大空墙分成“窗上带 + 顶层墙”两段。
	_detail("facade_string_shadow", Vector3(0.0, 4.56, 12.262), Vector3(22.0, 0.08, 0.03), PORTAL_BRONZE)
	_chamfer("facade_string_course", Vector3(0.0, 4.70, 12.30), Vector3(22.12, 0.18, 0.14), FACADE_STONE, 0.02, 0.0, architecture, false)
	# 深古铜门廊：净宽 3.4 m、净高 3.6 m 的门洞不变；外包 5.4 m 宽、4.9 m 高、
	# 1.30 m 深的暗色金属体量。两根 1.0 m 柱墩从地面立起，门楣 1.3 m 高，
	# 门楣下方是暖木檐底 + 两道嵌入灯带；最上面压一块 0.16 m 厚铜压顶。
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "entry_portal_pier", Vector3(side * 2.2, 1.8, 12.90),
			Vector3(1.0, 3.6, 1.30), PORTAL_BRONZE, 0.03, true)
	kit.chamfer_box(architecture, "entry_portal_lintel", Vector3(0.0, 4.25, 12.90),
		Vector3(5.4, 1.3, 1.30), PORTAL_BRONZE, 0.03, true)
	_chamfer("entry_portal_cap", Vector3(0.0, 4.98, 12.92), Vector3(5.72, 0.16, 1.50), EAVE_ROOF, 0.024, 0.0, architecture, false)
	_detail("entry_portal_cap_edge", Vector3(0.0, 4.98, 13.685), Vector3(5.74, 0.05, 0.05), BRONZE)
	_line_opening("entry_portal_lining", Vector3(APPROACH_W, 0.0, VEST_S), Vector3(APPROACH_E, 0.0, VEST_S), 9.3, 3.4, 0.0, 3.6, 0.5, BRONZE)
	# 暖木檐底：铺在 1.3 m 深门楣下面，只在门洞净宽内；从正面看是一条温暖的
	# 暗面，和深古铜门楣区分开，让入口有“里面”而不是一块平面。
	_chamfer("entry_portal_soffit", Vector3(0.0, 3.585, 12.92), Vector3(3.36, 0.03, 1.26), EAVE_SOFFIT, 0.006, 0.0, architecture, false)
	for light_z: float in [12.62, 13.22]:
		kit.detail_box(architecture, "entry_portal_soffit_light", Vector3(0.0, 3.562, light_z),
			Vector3(2.40, 0.016, 0.06), SOFT, Vector3.ZERO, false)
	# 檐口→屋面：0.38 m 厚深色石檐口（出挑 0.48 m）+ 下方 0.08 m 阴影槽，
	# 上面是 0.34 m 厚、出挑 1.5 m 的深色金属屋面；24.8 m 宽，两端各挑出
	# 1.4 m。屋面下沿铺暖木檐底，前缘/两端用 260 mm 高铜封檐板 + 滴水收口。
	_chamfer("facade_cornice", Vector3(0.0, 6.62, 12.42), Vector3(22.48, 0.38, 0.62), FACADE_STONE, 0.025, 0.0, architecture, false)
	_detail("facade_cornice_shadow", Vector3(0.0, 6.39, 12.262), Vector3(22.0, 0.08, 0.03), PORTAL_BRONZE)
	_chamfer("facade_eave", Vector3(0.0, 7.18, 12.35), Vector3(24.8, 0.34, 3.0), EAVE_ROOF, 0.035, 0.0, architecture, false)
	_chamfer("facade_eave_soffit", Vector3(0.0, 7.00, 13.03), Vector3(24.72, 0.03, 1.64), EAVE_SOFFIT, 0.006, 0.0, architecture, false)
	_chamfer("facade_eave_fascia", Vector3(0.0, 7.20, 13.88), Vector3(24.86, 0.26, 0.10), PORTAL_BRONZE, 0.02, 0.0, architecture, false)
	_detail("facade_eave_drip", Vector3(0.0, 7.075, 13.945), Vector3(24.86, 0.04, 0.05), BRONZE)
	for side: float in [-1.0, 1.0]:
		_chamfer("facade_eave_return", Vector3(side * 12.43, 7.20, 12.35), Vector3(0.10, 0.26, 3.0), PORTAL_BRONZE, 0.02, 0.0, architecture, false)
	# 入口平台：伸到门廊前缘外 0.30 m，宽 5.9 m，深色石压边 + 细铜防滑收口。
	kit.box(architecture, "entry_landing", Vector3(0.0, 0.03, 13.08), Vector3(5.90, 0.06, 1.75), LIMESTONE, true)
	_chamfer("entry_landing_nosing", Vector3(0.0, 0.064, 13.97), Vector3(5.96, 0.03, 0.09), BRONZE, 0.008, 0.0, architecture, false)
	_threshold("entry_threshold", 0.0, 12.02, 3.46, true, STONE_LIGHT, 0.0)

	# 门厅西/东墙：深松绿前言墙 + 灰褐微水泥导览墙，颜色只留一处重点
	kit.wall_z("vest_wall_west", VEST_W, VEST_N, VEST_S, 0.0, H_VEST, T_WALL, WALL_TEAL, true)
	kit.wall_z("vest_wall_east", VEST_E, VEST_N, VEST_S, 0.0, H_VEST, T_WALL, WALL_TAUPE, true)
	# 门厅北墙 = 大画廊南墙
	kit.wall_with_openings(
		"foyer_gallery_wall", Vector3(G_W, 0.0, VEST_N), Vector3(G_E, 0.0, VEST_N),
		H_G, T_WALL, WALL_CREAM, [{"offset": 8.1, "width": 4.8, "bottom": 0.0, "top": 3.66}],
		true, STONE, ""
	)
	_line_opening("foyer_gallery_portal", Vector3(G_W, 0.0, VEST_N), Vector3(G_E, 0.0, VEST_N), 8.1, 4.8, 0.0, 3.66, T_WALL)
	_threshold("foyer_gallery_threshold", 0.0, VEST_N, 4.9, true, LIMESTONE)
	# 门厅地面与天花
	kit.floor_rect("vestibule_floor", Rect2(VEST_W, VEST_N, VEST_E - VEST_W, VEST_S - VEST_N), 0.0, T_FLOOR, FLOOR, true)
	kit.floor_rect("gallery_floor", Rect2(G_W, G_N, G_E - G_W, G_S - G_N), 0.0, T_FLOOR, FLOOR, true)
	_floor_lines("vest_floor_line", -9.95, VEST_N + 0.42, 9.95, 11.58, 0.035, BRONZE)
	# 门厅天花：10.6 × 1.2 m 条形天窗（21 × 3 m 门厅，两侧墙面留给前言墙与导览墙）
	kit.ceiling_rect("vest_ceiling_w", Rect2(VEST_W, VEST_N, 5.2, VEST_S - VEST_N), H_VEST, T_CEIL, CEIL)
	kit.ceiling_rect("vest_ceiling_e", Rect2(5.3, VEST_N, 5.2, VEST_S - VEST_N), H_VEST, T_CEIL, CEIL)
	kit.ceiling_rect("vest_ceiling_s", Rect2(-5.3, VEST_N, 10.6, 0.9), H_VEST, T_CEIL, CEIL)
	kit.ceiling_rect("vest_ceiling_n", Rect2(-5.3, 11.1, 10.6, 0.9), H_VEST, T_CEIL, CEIL)
	kit.skylight("vest_skylight", Vector3(0.0, H_VEST + 0.02, 10.5), Vector2(10.6, 1.2), GLASS, BRONZE, 6)
	_skylight_curb("vest_skylight_curb", Vector3(0.0, H_VEST + 0.02, 10.5), Vector2(10.6, 1.2), H_VEST, -0.11)
	_ceiling_cove("vest_cove", Vector2(10.6, 1.2), Vector3(0.0, H_VEST - 0.02, 10.5))
	for z_bar: float in [10.1, 10.5, 10.9]:
		kit.box(architecture, "vest_skylight_bar", Vector3(0.0, H_VEST + 0.068, z_bar), Vector3(10.6, 0.05, 0.05), BRONZE, false)
	# 门厅条形灯（两侧）
	for z_strip: float in [9.5, 11.5]:
		_detail("vest_strip_light", Vector3(0.0, H_VEST - 0.015, z_strip), Vector3(13.0, 0.03, 0.085), SOFT)
	# 入口绿松石腰线
	_detail("vest_brass_line_w", Vector3(VEST_W + 0.195, 2.86, 10.5), Vector3(0.024, 0.03, 2.6), BRONZE)
	_detail("vest_brass_line_e", Vector3(VEST_E - 0.195, 2.86, 10.5), Vector3(0.024, 0.03, 2.6), BRONZE)


# ---------------------------------------------------------------------------
# 大画廊（seq1）：21 × 6 m，5.6 m 高
# ---------------------------------------------------------------------------


func _build_grand_gallery() -> void:
	# 北墙（与色匣共用）：赤陶玫瑰色，中央 4.4 m 门洞
	kit.wall_with_openings(
		"gallery_north_wall", Vector3(G_W, 0.0, G_N), Vector3(G_E, 0.0, G_N),
		H_G, T_WALL, WALL_ROSE, [{"offset": 8.3, "width": 4.4, "bottom": 0.0, "top": 3.5}],
		true, STONE, ""
	)
	_line_opening("gallery_cabinet_portal", Vector3(G_W, 0.0, G_N), Vector3(G_E, 0.0, G_N), 8.3, 4.4, 0.0, 3.5, T_WALL)
	_threshold("gallery_cabinet_threshold", 0.0, G_N, 4.5, true, LIMESTONE)
	# 西墙：暖白石灰泥（主展墙留白给作品）
	kit.wall_z("gallery_west_wall", G_W, G_N, G_S, 0.0, H_G, T_WALL, WALL_CREAM, true)
	# 东墙：灰褐微水泥，两樘竖向长窗望向东侧雕塑花园
	kit.wall_with_openings(
		"gallery_east_wall", Vector3(G_E, 0.0, G_N), Vector3(G_E, 0.0, G_S),
		H_G, T_WALL, WALL_TAUPE, [
			{"offset": 0.99, "width": 0.62, "bottom": 1.15, "top": 4.35},
			{"offset": 4.39, "width": 0.62, "bottom": 1.15, "top": 4.35},
		], true, STONE, ""
	)
	_glazing_x("gallery_east_slot_a", G_E, 2.99, 3.61, 1.15, 4.35, 1, BRONZE, [], 0.30, true)
	_glazing_x("gallery_east_slot_b", G_E, 6.39, 7.01, 1.15, 4.35, 1, BRONZE, [], 0.30, true)
	# 两樘 3.2 × 4.4 m 采光天窗（灯笼顶）
	kit.ceiling_rect("gallery_ceiling_center", Rect2(-4.5, G_N, 9.0, G_S - G_N), H_G, T_CEIL, CEIL)
	kit.ceiling_rect("gallery_ceiling_w", Rect2(-10.5, G_N, 2.8, G_S - G_N), H_G, T_CEIL, CEIL)
	kit.ceiling_rect("gallery_ceiling_e", Rect2(7.7, G_N, 2.8, G_S - G_N), H_G, T_CEIL, CEIL)
	for side_x: float in [-6.1, 6.1]:
		var x0 := side_x - 1.6
		kit.ceiling_rect("gallery_ceiling_n", Rect2(x0, 2.0, 3.2, 0.8), H_G, T_CEIL, CEIL)
		kit.ceiling_rect("gallery_ceiling_s", Rect2(x0, 7.2, 3.2, G_S - 7.2), H_G, T_CEIL, CEIL)
		kit.skylight("gallery_skylight", Vector3(side_x, H_G + 0.02, 5.0), Vector2(3.2, 4.4), GLASS, BRONZE, 4)
		_skylight_curb("gallery_skylight_curb", Vector3(side_x, H_G + 0.02, 5.0), Vector2(3.2, 4.4), H_G, -0.11)
		_ceiling_cove("gallery_cove", Vector2(3.2, 4.4), Vector3(side_x, H_G - 0.02, 5.0))
		for z_bar: float in [3.3, 5.0, 6.7]:
			kit.box(architecture, "gallery_skylight_bar", Vector3(side_x, H_G + 0.068, z_bar), Vector3(3.2, 0.055, 0.055), BRONZE, false)
	# 四根胡桃木横梁 + 铜梁托
	for z_beam: float in [3.05, 5.0, 6.95, 8.5]:
		kit.beam_between("gallery_beam", Vector3(-10.25, H_G - 0.16, z_beam), Vector3(10.25, H_G - 0.16, z_beam), 0.24, WALNUT, false, 0.18)
		for side_x: float in [-10.18, 10.18]:
			_chamfer("gallery_beam_shoe", Vector3(side_x, H_G - 0.32, z_beam), Vector3(0.28, 0.38, 0.26), BRONZE, 0.014, 0.0, architecture, false)
	# 地面：大块暖洞石 + 铜嵌条；中央留出完整展区
	_floor_lines("gallery_floor_line", -9.85, 2.55, 9.85, G_S - 0.55, 0.035, BRONZE)
	# 东西墙踢脚上方的黄铜腰线
	for side_x: float in [G_W + 0.195, G_E - 0.195]:
		_detail("gallery_brass_line", Vector3(side_x, 2.92, 5.5), Vector3(0.024, 0.028, 6.4), BRONZE)


# ---------------------------------------------------------------------------
# 色匣（seq2）：13 × 6 m，3.8 m 低顶，靛蓝墙 + 赭金天花
# ---------------------------------------------------------------------------


func _build_cabinet() -> void:
	kit.wall_z("cabinet_wall_west", C_W, C_N, C_S, 0.0, H_C, T_WALL, WALL_INK, true)
	kit.wall_z("cabinet_wall_east", C_E, C_N, C_S, 0.0, H_C, T_WALL, WALL_INK, true)
	kit.floor_rect("cabinet_floor", Rect2(C_W, C_N, C_E - C_W, C_S - C_N), 0.0, T_FLOOR, FLOOR_DARK, true)
	# 天花：中央 2.8 × 3.0 m 天窗，四周为赭金色顶面
	kit.ceiling_rect("cabinet_ceiling_w", Rect2(C_W, C_N, 5.1, C_S - C_N), H_C, T_CEIL, CEIL)
	kit.ceiling_rect("cabinet_ceiling_e", Rect2(1.4, C_N, 5.1, C_S - C_N), H_C, T_CEIL, CEIL)
	kit.ceiling_rect("cabinet_ceiling_s", Rect2(-1.4, 0.3, 2.8, 1.7), H_C, T_CEIL, CEIL)
	kit.ceiling_rect("cabinet_ceiling_n", Rect2(-1.4, C_N, 2.8, -2.7 - C_N), H_C, T_CEIL, CEIL)
	kit.skylight("cabinet_skylight", Vector3(0.0, H_C + 0.02, -1.2), Vector2(2.8, 3.0), GLASS, BRONZE, 4)
	_skylight_curb("cabinet_skylight_curb", Vector3(0.0, H_C + 0.02, -1.2), Vector2(2.8, 3.0), H_C, -0.10)
	_ceiling_cove("cabinet_cove", Vector2(2.8, 3.0), Vector3(0.0, H_C - 0.02, -1.2))
	for z_bar: float in [-2.15, -0.25]:
		kit.box(architecture, "cabinet_skylight_bar", Vector3(0.0, H_C + 0.066, z_bar), Vector3(2.8, 0.055, 0.055), BRONZE, false)
	# 靛蓝墙面上的铜腰线与转角铜条
	for side_x: float in [C_W + 0.195, C_E - 0.195]:
		_detail("cabinet_brass_line", Vector3(side_x, 2.92, -1.0), Vector3(0.026, 0.03, 5.7), BRONZE)
		_detail("cabinet_brass_rail", Vector3(side_x, 1.72, -1.0), Vector3(0.045, 0.05, 5.7), BRONZE)
	for corner: Vector2 in [Vector2(-6.29, -3.79), Vector2(6.29, -3.79), Vector2(-6.29, 1.79), Vector2(6.29, 1.79)]:
		_detail("cabinet_corner_brass", Vector3(corner.x, H_C * 0.5, corner.y), Vector3(0.055, H_C - 0.35, 0.055), BRONZE)
	# 深色地面上的黄铜嵌框
	_floor_lines("cabinet_floor_line", -5.7, C_N + 0.75, 5.7, 1.25, 0.035, BRONZE)
	_threshold("cabinet_tall_threshold", 0.0, T_S, 4.5, true, LIMESTONE)


# ---------------------------------------------------------------------------
# 光塔大厅（tall_room）：20 × 12 m，8.0 m 高
# ---------------------------------------------------------------------------


func _build_tall_hall() -> void:
	kit.floor_rect("tall_floor", Rect2(T_W, T_N, T_E - T_W, T_S - T_N), 0.0, T_FLOOR, FLOOR_DARK, true)
	# 一层薄洞石“光毯”承接天窗，四周走深色磨石
	kit.box(architecture, "tall_light_runner", Vector3(-2.0, 0.012, -9.9), Vector3(5.2, 0.024, 8.6), FLOOR, false, Vector3.ZERO, false)
	_floor_lines("tall_runner_line", -4.6, -14.2, 0.6, -5.6, 0.035, BRONZE, 0.030)
	_floor_lines("tall_floor_line", -10.8, -14.8, 6.8, -5.2, 0.04, BRONZE)
	# 南墙（与色匣共用）：灰褐微水泥
	kit.wall_with_openings(
		"tall_south_wall", Vector3(T_W, 0.0, T_S), Vector3(T_E, 0.0, T_S),
		H_TALL, T_WALL, WALL_TAUPE, [{"offset": 9.8, "width": 4.4, "bottom": 0.0, "top": 3.5}],
		true, STONE, ""
	)
	_line_opening("tall_cabinet_portal", Vector3(T_W, 0.0, T_S), Vector3(T_E, 0.0, T_S), 9.8, 4.4, 0.0, 3.5, T_WALL)
	# 西墙（与沙龙共用）：奶油色，z[-11,-7] 的 4 m 门洞通往沙龙
	kit.wall_with_openings(
		"tall_west_wall", Vector3(T_W, 0.0, T_N), Vector3(T_W, 0.0, T_S),
		H_TALL, T_WALL_HEAVY, WALL_CREAM, [{"offset": 5.0, "width": 4.0, "bottom": 0.0, "top": 4.0}],
		true, STONE, ""
	)
	_line_opening("salon_portal_lining", Vector3(T_W, 0.0, T_N), Vector3(T_W, 0.0, T_S), 5.0, 4.0, 0.0, 4.0, T_WALL_HEAVY)
	# 东墙（与光庭共用）：灰褐微水泥，z[-11,-6] 的 5 m 大洞口
	kit.wall_with_openings(
		"tall_east_wall", Vector3(T_E, 0.0, T_N), Vector3(T_E, 0.0, T_S),
		H_COURT, T_WALL_HEAVY, WALL_TAUPE, [{"offset": 5.0, "width": 5.0, "bottom": 0.0, "top": 4.6}],
		true, STONE, ""
	)
	_line_opening("court_portal_lining", Vector3(T_E, 0.0, T_N), Vector3(T_E, 0.0, T_S), 5.0, 5.0, 0.0, 4.6, T_WALL_HEAVY)
	# 北墙：深孔雀蓝，两樘 1.5 × 5.4 m 高窗，把北侧花园的树影借进来
	kit.wall_with_openings(
		"tall_north_wall", Vector3(T_W, 0.0, T_N), Vector3(T_E, 0.0, T_N),
		H_TALL, T_WALL_HEAVY, WALL_TEAL, [
			{"offset": 1.75, "width": 1.5, "bottom": 1.2, "top": 6.6},
			{"offset": 16.75, "width": 1.5, "bottom": 1.2, "top": 6.6},
		], true, STONE, ""
	)
	_glazing_z("tall_north_window_w", -10.25, -8.75, T_N, 1.2, 6.6, 1, BRONZE, [0.34, 0.67], 0.32, true)
	_glazing_z("tall_north_window_e", 4.75, 6.25, T_N, 1.2, 6.6, 1, BRONZE, [0.34, 0.67], 0.32, true)
	for side_x: float in [-9.5, 5.5]:
		_chamfer("tall_window_sill", Vector3(side_x, 1.12, T_N + 0.42), Vector3(1.9, 0.14, 0.55), LIMESTONE, 0.012, 0.0, architecture, false)
		_chamfer("tall_window_head", Vector3(side_x, 6.70, T_N + 0.42), Vector3(1.9, 0.14, 0.55), LIMESTONE, 0.012, 0.0, architecture, false)
	# 天花与 4.8 × 8.2 m 中央天窗
	kit.ceiling_rect("tall_ceiling_w", Rect2(T_W, T_N, 7.6, T_S - T_N), H_TALL, T_CEIL, CEIL)
	kit.ceiling_rect("tall_ceiling_e", Rect2(0.4, T_N, 7.6, T_S - T_N), H_TALL, T_CEIL, CEIL)
	kit.ceiling_rect("tall_ceiling_n", Rect2(-4.4, T_N, 4.8, 2.0), H_TALL, T_CEIL, CEIL)
	kit.ceiling_rect("tall_ceiling_s", Rect2(-4.4, -5.8, 4.8, T_S + 5.8), H_TALL, T_CEIL, CEIL)
	kit.skylight("tall_skylight", Vector3(-2.0, H_TALL + 0.02, -9.9), Vector2(4.8, 8.2), GLASS, BRONZE, 5)
	_skylight_curb("tall_skylight_curb", Vector3(-2.0, H_TALL + 0.02, -9.9), Vector2(4.8, 8.2), H_TALL, -0.14)
	_ceiling_cove("tall_cove", Vector2(4.8, 8.2), Vector3(-2.0, H_TALL - 0.02, -9.9))
	for z_bar: float in [-13.2, -11.5, -9.9, -8.3, -6.6]:
		kit.box(architecture, "tall_skylight_bar", Vector3(-2.0, H_TALL + 0.07, z_bar), Vector3(4.86, 0.06, 0.06), BRONZE, false)
	for z_beam: float in [-13.3, -9.9, -6.5]:
		kit.beam_between("tall_roof_beam", Vector3(-11.65, H_TALL - 0.22, z_beam), Vector3(7.65, H_TALL - 0.22, z_beam), 0.26, WALNUT, false, 0.20)
	# 北墙铜腰线与顶部铜线
	_detail("tall_north_brass", Vector3(-4.7, 7.35, T_N + 0.22), Vector3(5.2, 0.04, 0.05), BRONZE)
	_detail("tall_north_brass_low", Vector3(-4.7, 1.05, T_N + 0.22), Vector3(13.0, 0.035, 0.045), BRONZE)


# ---------------------------------------------------------------------------
# 光庭（courtyard）：16 × 12 m，8.6 m 玻璃网格天顶
# ---------------------------------------------------------------------------


func _build_courtyard() -> void:
	kit.floor_rect("court_floor", Rect2(Y_W, Y_N, Y_E - Y_W, Y_S - Y_N), 0.0, T_FLOOR, FLOOR_COURT, true)
	# 南墙（面向东侧花园）：赤陶玫瑰 + 11 × 2 m 高侧长窗
	kit.wall_with_openings(
		"court_south_wall", Vector3(Y_W, 0.0, Y_S), Vector3(Y_E, 0.0, Y_S),
		H_COURT, T_WALL_HEAVY, WALL_ROSE, [{"offset": 2.5, "width": 11.0, "bottom": 5.2, "top": 7.2}],
		true, STONE, ""
	)
	_glazing_z("court_south_window", 10.5, 21.5, Y_S, 5.2, 7.2, 8, BRONZE, [], 0.34, true)
	_chamfer("court_south_sill", Vector3(16.0, 5.12, Y_S + 0.44), Vector3(11.5, 0.14, 0.58), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("court_south_head", Vector3(16.0, 7.28, Y_S + 0.36), Vector3(11.5, 0.13, 0.42), BRONZE, 0.012, 0.0, architecture, false)
	# 东墙：暖白石灰泥 + 两樘 2 × 5.2 m 竖窗，望向东侧树阵与地平线
	kit.wall_with_openings(
		"court_east_wall", Vector3(Y_E, 0.0, Y_N), Vector3(Y_E, 0.0, Y_S),
		H_COURT, T_WALL_HEAVY, WALL_CREAM, [
			{"offset": 2.2, "width": 2.0, "bottom": 2.2, "top": 7.4},
			{"offset": 7.8, "width": 2.0, "bottom": 2.2, "top": 7.4},
		], true, STONE, ""
	)
	_glazing_x("court_east_window_n", Y_E, -13.8, -11.8, 2.2, 7.4, 2, BRONZE, [0.36, 0.70], 0.34, true)
	_glazing_x("court_east_window_s", Y_E, -8.2, -6.2, 2.2, 7.4, 2, BRONZE, [0.36, 0.70], 0.34, true)
	for side_z: float in [-12.8, -7.2]:
		_chamfer("court_east_head", Vector3(Y_E - 0.36, 7.46, side_z), Vector3(0.42, 0.13, 2.42), BRONZE, 0.012, 0.0, architecture, false)
		# 2026-12-21：南窗窗台（z=-12.8 樘）与通往夹层的木楼梯穿模——窗台伸进
		# x 23.27..23.85，正压在梯段 x 22.1..23.6、z -8.8..-15.2 的中段上。按
		# 截图要求删除该窗沿；北窗窗台（z=-7.2）不碰楼梯，保留。
		if side_z > -12.0:
			_chamfer("court_east_sill", Vector3(Y_E - 0.44, 2.12, side_z), Vector3(0.58, 0.14, 2.42), LIMESTONE, 0.012, 0.0, architecture, false)
	# 北墙（夹层楼板之下）：深孔雀蓝 3.86 m 高背景墙
	kit.wall_x("court_north_wall", Y_N, Y_W, Y_E, 0.0, 3.86, T_WALL, WALL_TEAL, true)
	_chamfer("court_north_cap", Vector3(16.0, 3.92, Y_N + 0.20), Vector3(16.0, 0.08, 0.46), LIMESTONE, 0.012, 0.0, architecture, false)
	# 屋面边框 + 15 × 11 m 玻璃天顶 + 双向遮阳格栅
	for spec: Array in [
		[Vector3(16.0, H_COURT + 0.06, -15.75), Vector3(16.0, 0.12, 0.50)],
		[Vector3(16.0, H_COURT + 0.06, -4.25), Vector3(16.0, 0.12, 0.50)],
		[Vector3(8.25, H_COURT + 0.06, -10.0), Vector3(0.50, 0.12, 11.0)],
		[Vector3(23.75, H_COURT + 0.06, -10.0), Vector3(0.50, 0.12, 11.0)],
	]:
		kit.box(architecture, "court_roof_border", spec[0], spec[1], CEIL, false, Vector3.ZERO, false)
	kit.skylight("court_skylight", Vector3(16.0, H_COURT + 0.02, -10.0), Vector2(15.0, 11.0), GLASS, BRONZE, 8)
	_skylight_grid("court_skylight_grid", Vector3(16.0, H_COURT - 0.36, -10.0), Vector2(14.6, 10.6), 0.92, METAL)
	# 南北向主梁（隐藏于格栅上方）
	for x_beam: float in [11.7, 16.0, 20.3]:
		kit.beam_between("court_roof_beam", Vector3(x_beam, H_COURT - 0.20, -15.6), Vector3(x_beam, H_COURT - 0.20, -4.4), 0.26, WALNUT, false, 0.18)
	# 西墙（光塔大厅东墙）在 _build_tall_hall 里建成 8.6 m 高；此处仅补一根门楣横梁
	kit.beam_between("court_portal_header", Vector3(T_E, 4.68, -11.1), Vector3(T_E, 4.68, -5.9), 0.20, WALNUT, false, 0.26)


# ---------------------------------------------------------------------------
# 夹层阅读廊：16 × 6.5 m，楼面 3.9 m，北向全景窗 + 10.2 × 1.8 m 天窗
# ---------------------------------------------------------------------------


func _build_mezzanine() -> void:
	# 北墙（大窗）、东墙（灰褐微水泥）、西墙（深松绿）
	kit.wall_with_openings(
		"mezz_north_wall", Vector3(M_W, 0.0, M_N), Vector3(M_E, 0.0, M_N),
		H_MEZZ_ROOF, T_WALL_HEAVY, WALL_CREAM, [{"offset": 2.8, "width": 12.0, "bottom": 4.9, "top": 7.7}],
		true, STONE, ""
	)
	_glazing_z("mezz_north_window", 10.8, 22.8, M_N, 4.9, 7.7, 4, BRONZE, [], 0.34, true)
	_chamfer("mezz_window_sill", Vector3(16.8, 4.83, M_N + 0.42), Vector3(12.5, 0.14, 0.58), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("mezz_window_head", Vector3(16.8, 7.77, M_N + 0.38), Vector3(12.5, 0.13, 0.46), BRONZE, 0.012, 0.0, architecture, false)
	kit.wall_z("mezz_east_wall", M_E, M_N, M_S, 0.0, H_MEZZ_ROOF, T_WALL_HEAVY, WALL_TAUPE, true)
	kit.wall_z("mezz_west_wall", M_W, M_N, M_S, 0.0, H_MEZZ_ROOF, T_WALL_HEAVY, WALL_TEAL, true)
	# 楼面：暖橡木拼花
	kit.floor_rect("mezz_floor", Rect2(M_W, M_N, M_E - M_W, M_S - M_N), H_MEZZ, 0.30, FLOOR_OAK, true)
	# 天花与条形天窗
	kit.ceiling_rect("mezz_ceiling_w", Rect2(8.0, M_N, 2.2, 6.5), H_MEZZ_ROOF, 0.22, CEIL)
	kit.ceiling_rect("mezz_ceiling_e", Rect2(20.4, M_N, 3.6, 6.5), H_MEZZ_ROOF, 0.22, CEIL)
	kit.ceiling_rect("mezz_ceiling_n", Rect2(10.2, M_N, 10.2, 2.3), H_MEZZ_ROOF, 0.22, CEIL)
	kit.ceiling_rect("mezz_ceiling_s", Rect2(10.2, -18.4, 10.2, 2.4), H_MEZZ_ROOF, 0.22, CEIL)
	kit.skylight("mezz_skylight", Vector3(15.3, H_MEZZ_ROOF + 0.02, -19.3), Vector2(10.2, 1.8), GLASS, BRONZE, 6)
	_skylight_curb("mezz_skylight_curb", Vector3(15.3, H_MEZZ_ROOF + 0.02, -19.3), Vector2(10.2, 1.8), H_MEZZ_ROOF, -0.10)
	_ceiling_cove("mezz_cove", Vector2(10.2, 1.8), Vector3(15.3, H_MEZZ_ROOF - 0.02, -19.3))
	_skylight_grid("mezz_skylight_grid", Vector3(15.3, H_MEZZ_ROOF - 0.24, -19.3), Vector2(9.9, 1.55), 0.55, METAL)
	# 南缘楼板梁、檐口梁与压顶
	_chamfer("mezz_roof_fascia", Vector3(16.0, 8.12, -16.04), Vector3(16.1, 0.26, 0.26), WALL_CREAM, 0.012, 0.0, architecture, false)
	_chamfer("mezz_fascia", Vector3(16.0, 3.74, -16.03), Vector3(16.1, 0.34, 0.14), WALL_CREAM, 0.012, 0.0, architecture, false)
	_detail("mezz_soffit_light", Vector3(16.0, 3.565, -16.25), Vector3(16.0, 0.024, 0.08), SOFT)
	kit.box(architecture, "mezz_edge_curb", Vector3(15.0, 3.955, -16.03), Vector3(13.6, 0.11, 0.16), LIMESTONE, false)
	_chamfer("mezz_newel_w_base", Vector3(8.16, 3.94, -16.03), Vector3(0.22, 0.08, 0.22), BRONZE, 0.008, 0.0, architecture, false)
	kit.box(architecture, "mezz_newel_w", Vector3(8.16, 4.48, -16.03), Vector3(0.09, 1.08, 0.09), METAL, false)
	_chamfer("mezz_newel_e_base", Vector3(21.86, 3.94, -16.03), Vector3(0.24, 0.08, 0.24), BRONZE, 0.008, 0.0, architecture, false)
	kit.box(architecture, "mezz_newel_e", Vector3(21.86, 4.48, -16.03), Vector3(0.09, 1.08, 0.09), METAL, false)
	_glass_railing("mezz_rail", Vector3(8.22, H_MEZZ + 0.02, -16.03), Vector3(21.82, H_MEZZ + 0.02, -16.03))
	# 地毯 + 衬边
	kit.box(architecture, "mezz_rug_underlay", Vector3(14.2, H_MEZZ + 0.006, -19.25), Vector3(8.8, 0.012, 3.3), DARK, false)
	kit.box(architecture, "mezz_rug", Vector3(14.2, H_MEZZ + 0.018, -19.25), Vector3(8.6, 0.024, 3.1), "runner", false)
	for z_edge: float in [-20.82, -17.68]:
		_detail("mezz_rug_edge", Vector3(14.2, H_MEZZ + 0.032, z_edge), Vector3(8.64, 0.012, 0.055), BRONZE)
	# 铜腰线
	_detail("mezz_east_brass", Vector3(M_E - 0.22, 5.92, -19.2), Vector3(0.026, 0.03, 6.0), BRONZE)
	_detail("mezz_north_brass", Vector3(16.0, 7.95, M_N + 0.22), Vector3(15.5, 0.04, 0.05), BRONZE)
	# 通往夹层的木楼梯
	_build_stair()


func _build_stair() -> void:
	var center_x := STAIR_WEST + STAIR_WIDTH * 0.5
	# 2026-12-19：原先每一级都是从地面落地到踏面的整块白盒，侧面等于一整面
	# 白色斜墙。现在改由共享楼梯构件生成：橡木踏板（带细挑檐）+ 白色踢面 +
	# 两道 70 mm 黑钢梯梁，梯下真正通透；上端仍用原凸包坡道平顺接入夹层。
	kit.stair("gallery_mezz_stair", Vector3(center_x, 0.0, STAIR_START_Z), Vector3(0.0, 0.0, -1.0),
		STAIR_WIDTH, STAIR_RUN, STAIR_RISE, STAIR_STEPS, WALL_CREAM, false, "", {
			"tread_material": OAK,
			"riser_material": WALL_CREAM,
			"stringer_material": METAL,
			"tread_thickness": 0.05,
			"riser_thickness": 0.028,
			"nosing_overhang": 0.032,
			"stringer_width": 0.07,
			"stringer_depth": 0.26,
			"stringer_inset": 0.0,
		})
	# 楼梯与夹层的碰撞用一块“坡道 + 平顶”的凸包楔体：顶面从入口 0 m 平滑升到
	# 3.9 m，再平伸 0.45 m 插入夹层楼板下方（同高贴合）。这样上下行都不会被
	# 楼板或平台的竖直边卡住，胶囊体的脚底始终贴着一条连续曲面。
	var wedge_top_z := STAIR_START_Z - STAIR_RUN
	var wedge_overlap_z := M_S - 0.45
	_stair_wedge_collision(center_x, STAIR_WIDTH, STAIR_START_Z, wedge_top_z, wedge_overlap_z, STAIR_RISE)
	# 单侧细钢栏板（靠中庭一侧）
	var rail_x := STAIR_WEST + 0.09
	for step_index: int in [0, 6, 12, 18, 23]:
		var t := float(step_index) / float(STAIR_STEPS)
		var nose_y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		kit.box(architecture, "stair_rail_post", Vector3(rail_x, nose_y + 0.5, z), Vector3(0.055, 1.0, 0.055), METAL, false)
	for index in range(13):
		var t := 0.04 + 0.077 * float(index)
		var nose_y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		kit.box(architecture, "stair_baluster", Vector3(rail_x, nose_y + 0.55, z), Vector3(0.018, 0.86, 0.018), METAL, false)
	kit.beam_between("stair_rail_top", Vector3(rail_x, 1.0, STAIR_START_Z), Vector3(rail_x, STAIR_RISE + 1.0, STAIR_START_Z - STAIR_RUN), 0.05, METAL, false, 0.075)
	kit.beam_between("stair_rail_mid", Vector3(rail_x, 0.55, STAIR_START_Z), Vector3(rail_x, STAIR_RISE + 0.55, STAIR_START_Z - STAIR_RUN), 0.028, METAL, false, 0.028)
	# 靠东墙一侧的连续扶手 + 支架
	var wall_rail_x := Y_E - 0.10
	for index in range(5):
		var t := 0.10 + 0.20 * float(index)
		var nose_y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		kit.box(architecture, "stair_wall_bracket", Vector3(Y_E - 0.045, nose_y + 0.88, z), Vector3(0.10, 0.035, 0.035), METAL, false)
	kit.beam_between("stair_wall_rail", Vector3(wall_rail_x, 0.92, STAIR_START_Z), Vector3(wall_rail_x, STAIR_RISE + 0.92, STAIR_START_Z - STAIR_RUN), 0.045, METAL, false, 0.045)
	# 起步柱、顶部收头与防滑收边
	_chamfer("stair_newel_base", Vector3(STAIR_WEST + 0.10, 0.03, STAIR_START_Z - 0.02), Vector3(0.2, 0.06, 0.2), BRONZE, 0.008, 0.0, architecture, false)
	kit.box(architecture, "stair_newel", Vector3(STAIR_WEST + 0.10, 0.54, STAIR_START_Z - 0.02), Vector3(0.095, 1.08, 0.095), METAL, false)
	kit.box(architecture, "stair_top_newel", Vector3(STAIR_WEST + 0.10, H_MEZZ + 0.52, STAIR_START_Z - STAIR_RUN), Vector3(0.095, 1.04, 0.095), METAL, false)
	# 顶部 1 m 休息平台：与坡道碰撞齐平，再接到夹层楼板；避免胶囊体撞上楼板立面
	var top_z := STAIR_START_Z - STAIR_RUN
	var landing_depth := M_S - top_z
	kit.floor_rect("stair_top_landing", Rect2(STAIR_WEST, top_z, STAIR_WIDTH, landing_depth), H_MEZZ, 0.18, OAK, false)
	_chamfer("stair_top_trim", Vector3(center_x, H_MEZZ + 0.008, top_z + 0.10), Vector3(STAIR_WIDTH, 0.016, 0.22), METAL, 0.004, 0.0, architecture, false)
	_chamfer("stair_top_nosing", Vector3(center_x, H_MEZZ - 0.027, top_z - 0.01), Vector3(STAIR_WIDTH + 0.04, 0.06, 0.10), OAK_LIGHT, 0.006, 0.0, architecture, false)
	kit.box(architecture, "stair_bottom_nosing", Vector3(center_x, 0.012, STAIR_START_Z + 0.04), Vector3(STAIR_WIDTH + 0.1, 0.024, 0.16), OAK_LIGHT, false)
	# 休息平台西侧的防坠栏板（与夹层玻璃栏板在新翼柱处衔接）
	_glass_railing("stair_landing_rail", Vector3(STAIR_WEST + 0.04, H_MEZZ + 0.02, STAIR_START_Z - STAIR_RUN - 0.02), Vector3(STAIR_WEST + 0.04, H_MEZZ + 0.02, M_S + 0.02))
	kit.box(architecture, "stair_landing_newel", Vector3(STAIR_WEST + 0.06, H_MEZZ + 0.54, top_z - 0.02), Vector3(0.085, 1.08, 0.085), METAL, false)
	# 楼梯侧向防坠碰撞（沿坡线 6 段挡板）
	for index in range(6):
		var t := (float(index) + 0.5) / 6.0
		var y := STAIR_RISE * t
		var z := STAIR_START_Z - STAIR_RUN * t
		_guard("stair_rail_collision", Vector3(STAIR_WEST + 0.05, y + 0.55, z), Vector3(0.08, 1.1, STAIR_RUN / 6.0 + 0.08))


func _stair_wedge_collision(center_x: float, width: float, start_z: float, top_z: float, overlap_z: float, rise: float) -> void:
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	var half := width * 0.5
	for sx: float in [-half, half]:
		for profile: Vector2 in [
			Vector2(-0.28, start_z), Vector2(0.0, start_z), Vector2(rise, top_z),
			Vector2(rise, overlap_z), Vector2(-0.28, overlap_z),
		]:
			pts.append(Vector3(center_x + sx, profile.x, profile.y))
	shape.points = pts
	var collider := CollisionShape3D.new()
	collider.name = "mezz_stair_wedge"
	collider.shape = shape
	collision_body.add_child(collider)


# ---------------------------------------------------------------------------
# 西沙龙：12 × 15 m，5.4 m 高，南向整面落地窗正对雕塑花园
# ---------------------------------------------------------------------------


func _build_salon() -> void:
	kit.floor_rect("salon_floor", Rect2(S_W, S_N, S_E - S_W, S_S - S_N), 0.0, T_FLOOR, FLOOR_OAK, true)
	# 北墙：赤陶玫瑰
	kit.wall_x("salon_north_wall", S_N, S_W, S_E, 0.0, H_SALON, T_WALL_HEAVY, WALL_ROSE, true)
	# 西墙：灰褐微水泥 + 两樘 0.9 × 3.3 m 竖窗
	kit.wall_with_openings(
		"salon_west_wall", Vector3(S_W, 0.0, S_N), Vector3(S_W, 0.0, S_S),
		H_SALON, T_WALL_HEAVY, WALL_TAUPE, [
			{"offset": 4.05, "width": 0.90, "bottom": 1.1, "top": 4.4},
			{"offset": 9.55, "width": 0.90, "bottom": 1.1, "top": 4.4},
		], true, STONE, ""
	)
	_glazing_x("salon_west_window_n", S_W, -11.95, -11.05, 1.1, 4.4, 1, BRONZE, [0.5], 0.32, true)
	_glazing_x("salon_west_window_s", S_W, -6.45, -5.55, 1.1, 4.4, 1, BRONZE, [0.5], 0.32, true)
	# 东墙：z[-16,-4] 由光塔大厅西墙兼任；z[-4,-1] 为南段实墙
	kit.wall_z("salon_east_wall_south", S_E, T_S, S_S, 0.0, H_SALON, T_WALL_HEAVY, WALL_CREAM, true)
	# 南墙：11.2 × 4.05 m 整面玻璃窗（不可穿越）
	kit.wall_with_openings(
		"salon_south_wall", Vector3(S_W, 0.0, S_S), Vector3(S_E, 0.0, S_S),
		H_SALON, T_WALL_HEAVY, WALL_CREAM, [{"offset": 0.8, "width": 10.4, "bottom": 0.65, "top": 4.7}],
		true, STONE, ""
	)
	_glazing_z("salon_south_window", -23.2, -12.8, S_S, 0.65, 4.7, 5, BRONZE, [0.34, 0.68], 0.34, true)
	_chamfer("salon_window_sill", Vector3(-18.0, 0.603, S_S - 0.42), Vector3(10.9, 0.14, 0.58), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("salon_window_head", Vector3(-18.0, 4.77, S_S - 0.38), Vector3(10.9, 0.13, 0.46), BRONZE, 0.012, 0.0, architecture, false)
	_threshold("salon_portal_threshold", T_W, -9.0, 4.1, false, LIMESTONE)
	# 天花与 4.4 × 6.0 m 天窗
	kit.ceiling_rect("salon_ceiling_w", Rect2(S_W, S_N, 3.8, 15.0), H_SALON, T_CEIL, CEIL)
	kit.ceiling_rect("salon_ceiling_e", Rect2(-15.8, S_N, 3.8, 15.0), H_SALON, T_CEIL, CEIL)
	kit.ceiling_rect("salon_ceiling_n", Rect2(-20.2, -16.0, 4.4, 4.0), H_SALON, T_CEIL, CEIL)
	kit.ceiling_rect("salon_ceiling_s", Rect2(-20.2, -6.0, 4.4, 5.0), H_SALON, T_CEIL, CEIL)
	kit.skylight("salon_skylight", Vector3(-18.0, H_SALON + 0.02, -9.0), Vector2(4.4, 6.0), GLASS, BRONZE, 4)
	_skylight_curb("salon_skylight_curb", Vector3(-18.0, H_SALON + 0.02, -9.0), Vector2(4.4, 6.0), H_SALON, -0.11)
	_ceiling_cove("salon_cove", Vector2(4.4, 6.0), Vector3(-18.0, H_SALON - 0.02, -9.0))
	for z_bar: float in [-10.5, -9.0, -7.5]:
		kit.box(architecture, "salon_skylight_bar", Vector3(-18.0, H_SALON + 0.068, z_bar), Vector3(4.4, 0.055, 0.055), BRONZE, false)
	kit.beam_between("salon_roof_beam", Vector3(-23.75, H_SALON - 0.20, -9.0), Vector3(-12.25, H_SALON - 0.20, -9.0), 0.24, WALNUT, false, 0.18)
	# 黄铜腰线和地面嵌框
	_detail("salon_west_brass", Vector3(S_W + 0.22, 2.95, -8.5), Vector3(0.026, 0.03, 14.2), BRONZE)
	_detail("salon_north_brass", Vector3(-18.0, 2.95, S_N + 0.22), Vector3(11.2, 0.03, 0.026), BRONZE)
	_floor_lines("salon_floor_line", -23.2, -15.2, -12.8, -2.0, 0.04, BRONZE)


# ---------------------------------------------------------------------------
# 固定艺术装置：光塔大厅北墙壁画与环形吊灯、光庭北墙金盘
# ---------------------------------------------------------------------------


func _build_displays() -> void:
	# 光塔大厅北墙留白给深松绿灰泥 + 两樘高窗，不再叠加扁平圆盘/圆点几何。
	# 仅保留一件收束空间的雕塑：双环黄铜吊灯（两道环 + 四根吊索），悬在天窗下方。
	var halo_center := Vector3(-2.0, 5.65, -9.9)
	_torus("tall_halo_outer", halo_center, 1.42, 1.58, BRONZE)
	_torus("tall_halo_inner", halo_center + Vector3(0.0, 0.18, 0.0), 0.92, 1.02, BRONZE)
	for index in range(4):
		var angle := TAU * float(index) / 4.0 + PI * 0.25
		var anchor_point := halo_center + Vector3(cos(angle) * 1.5, 0.0, sin(angle) * 1.5)
		_tube_between("tall_halo_cable", anchor_point, Vector3(anchor_point.x, H_TALL - 0.02, anchor_point.z), 0.012, METAL)
	# 黄铜小灯头沿外环分布，作为可见的暖光点
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var lamp_pos := halo_center + Vector3(cos(angle) * 1.5, -0.075, sin(angle) * 1.5)
		_chamfer("tall_halo_lamp", lamp_pos, Vector3(0.16, 0.09, 0.16), BRONZE, 0.01, 0.0, theme_props, false)
		_detail("tall_halo_lens", lamp_pos + Vector3(0.0, -0.05, 0.0), Vector3(0.12, 0.022, 0.12), LENS)


# ---------------------------------------------------------------------------
# 外景：真实近景（围墙、庭园、镜池、小玻璃亭）+ 自带地平线的 HDRI
# 不再堆 40 个街区盒子 / 20 座山丘 / 8 栋低模馆舍。
# ---------------------------------------------------------------------------


func _build_context() -> void:
	# 南侧：黄铜栅门 + 林荫道树列 + 尽头黄铜园门，远景街区/山脊收尾（2026-12-21
	# 恢复）；HDRI 秋色树线仍在最外层兜底。
	# 2026-12-20：走出南门楼=离馆的落地点。此前林荫道只有视觉网格、无碰撞，
	# 玩家越过门线前会先踩空下坠；补上碰撞让门外 1.2 m 判定段仍是实地。
	kit.floor_rect("allee_path", Rect2(-2.5, APPROACH_FAR, 5.0, 15.5), 0.0, 0.14, PATH, true)
	# 2026-12-21：恢复林荫道尽端的黄铜园门（艺术花园大门）与远景街区/山脊。
	# 此前修订把这两处调用裁掉后，南门外只剩一条断头步道，用户指出"大门和
	# 远景没了"。北窗正对的树线仍由 autumn_park HDRI 收景，不受影响。
	_build_art_garden_gate()
	_distant_skyline()
	# 西侧：沙龙落地窗外的雕塑花园
	_build_west_garden()
	# 东侧：大画廊长窗与光庭高窗下的雕塑花园
	_build_east_garden()
	# 北侧：夹层全景窗外的水景花园 + 小型玻璃亭
	_build_north_garden()
	# 只保留近景/中景树，不再布置四向街区树阵
	_build_context_trees()


func _build_art_garden_gate() -> void:
	var cz := 52.5
	var px := 26.0
	var pz := 5.2
	var wall_h := 4.6
	kit.box(architecture, "art_garden_plinth", Vector3(0.0, 0.16, cz), Vector3(px + 0.7, 0.32, pz + 0.7), STONE, false)
	kit.box(architecture, "art_garden_brick", Vector3(0.0, 1.4, cz), Vector3(px, 2.8, pz), BRICK, false)
	kit.box(architecture, "art_garden_upper", Vector3(0.0, 3.55, cz), Vector3(px - 0.2, 1.5, pz - 0.04), WALL_CREAM, false)
	_chamfer("art_garden_course", Vector3(0.0, 2.85, cz), Vector3(px + 0.16, 0.16, pz + 0.16), LIMESTONE, 0.014, 0.0, architecture, false)
	kit.gable_roof("art_garden_roof", Vector3(0.0, wall_h, cz), px + 1.1, pz + 1.0, 2.0, 0.32, ROOF_CLAY, 0.0)
	var zf := cz - pz * 0.5 - 0.06
	# 中央门洞：深青门板 + 赤陶门套 + 黄铜格栅
	_chamfer("art_garden_portal", Vector3(0.0, 1.72, zf), Vector3(5.2, 3.44, 0.10), SIGN_TEAL, 0.012, 0.0, architecture, false)
	for side: float in [-1.0, 1.0]:
		_chamfer("art_garden_portal_pilaster", Vector3(side * 3.05, 1.96, zf - 0.06), Vector3(0.70, 3.92, 0.26), WALL_ROSE, 0.02, 0.0, architecture, false)
	_chamfer("art_garden_portal_lintel", Vector3(0.0, 3.95, zf - 0.06), Vector3(6.8, 0.62, 0.26), WALL_ROSE, 0.02, 0.0, architecture, false)
	for index in range(9):
		kit.box(architecture, "art_garden_portal_bar", Vector3(-2.0 + 0.5 * float(index), 1.72, zf - 0.09), Vector3(0.055, 3.1, 0.05), BRONZE, false, Vector3.ZERO, false)
	for bar_y: float in [0.52, 1.72, 2.92]:
		kit.box(architecture, "art_garden_portal_rail", Vector3(0.0, bar_y, zf - 0.10), Vector3(4.9, 0.055, 0.055), BRONZE, false, Vector3.ZERO, false)
	# 上层只留中央一行铜字与一条石线脚；不做窗格、圆盘、壁灯等假细节。
	kit.label(architecture, "art_garden_title", "艺 术 花 园   ·   ART GARDEN", FONT, Vector3(0.0, 3.62, zf - 0.14), 180.0, 52, 0.0042, Color(0.95, 0.88, 0.75), Color(0.02, 0.03, 0.03, 0.85), 8)


func _window_on_z(node_name: String, cx: float, z: float, cy: float, w: float, h: float, outward: float) -> void:
	var face_z := z + outward * 0.045
	kit.box(architecture, node_name + "_glass_dark", Vector3(cx, cy, face_z), Vector3(w, h, 0.06), WINDOW_DARK, false, Vector3.ZERO, false)
	_chamfer(node_name + "_head", Vector3(cx, cy + h * 0.5 + 0.09, face_z + outward * 0.05), Vector3(w + 0.34, 0.14, 0.20), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer(node_name + "_sill", Vector3(cx, cy - h * 0.5 - 0.09, face_z + outward * 0.06), Vector3(w + 0.40, 0.14, 0.24), LIMESTONE, 0.012, 0.0, architecture, false)
	for side: float in [-1.0, 1.0]:
		_chamfer(node_name + "_jamb", Vector3(cx + side * (w * 0.5 + 0.075), cy, face_z + outward * 0.04), Vector3(0.15, h, 0.18), BRONZE, 0.012, 0.0, architecture, false)
	kit.box(architecture, node_name + "_mullion", Vector3(cx, cy, face_z + outward * 0.065), Vector3(0.055, h, 0.06), BRONZE, false, Vector3.ZERO, false)
	kit.box(architecture, node_name + "_transom", Vector3(cx, cy, face_z + outward * 0.065), Vector3(w, 0.055, 0.06), BRONZE, false, Vector3.ZERO, false)


func _build_west_garden() -> void:
	kit.floor_rect("west_garden_lawn", Rect2(-24.2, -1.0, 12.4, 9.2), -0.04, 0.20, LAWN, false)
	kit.floor_rect("west_garden_terrace", Rect2(-23.2, -1.0, 10.4, 2.2), -0.02, 0.12, PATH, false)
	kit.wall_z("west_garden_wall_w", -24.28, -1.3, 8.45, 0.0, 2.5, 0.30, BRICK, false)
	kit.wall_x("west_garden_wall_s", 8.42, -24.28, -11.7, 0.0, 2.5, 0.30, BRICK, false)
	kit.wall_z("west_garden_wall_e", -11.88, -0.7, 8.42, 0.0, 2.5, 0.30, BRICK, false)
	_chamfer("west_garden_coping_w", Vector3(-24.28, 2.56, 3.55), Vector3(0.44, 0.12, 9.9), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("west_garden_coping_s", Vector3(-18.0, 2.56, 8.42), Vector3(12.9, 0.12, 0.44), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("west_garden_coping_e", Vector3(-11.88, 2.56, 3.85), Vector3(0.44, 0.12, 9.3), LIMESTONE, 0.012, 0.0, architecture, false)
	# 水镜
	var bx := -20.2
	var bz := 3.6
	kit.box(architecture, "west_basin_bed", Vector3(bx, 0.005, bz), Vector3(4.0, 0.03, 3.2), FLOOR_DARK, false, Vector3.ZERO, false)
	kit.box(architecture, "west_basin_water", Vector3(bx, 0.022, bz), Vector3(3.94, 0.012, 3.14), WATER, false, Vector3.ZERO, false)
	_chamfer("west_basin_coping_n", Vector3(bx, 0.05, bz - 1.74), Vector3(4.44, 0.10, 0.28), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("west_basin_coping_s", Vector3(bx, 0.05, bz + 1.74), Vector3(4.44, 0.10, 0.28), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("west_basin_coping_w", Vector3(bx - 2.08, 0.05, bz), Vector3(0.28, 0.10, 3.2), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("west_basin_coping_e", Vector3(bx + 2.08, 0.05, bz), Vector3(0.28, 0.10, 3.2), LIMESTONE, 0.012, 0.0, architecture, false)
	# 草坪中的铜环雕塑
	# 2026-12-20：西园铜环雕塑整组删除（与东绿地同款重复陈设）。


func _build_east_garden() -> void:
	kit.floor_rect("east_garden_lawn_a", Rect2(6.72, -4.0, 17.5, 6.0), -0.04, 0.20, LAWN, false)
	kit.floor_rect("east_garden_lawn_b", Rect2(10.72, 2.0, 13.5, 6.0), -0.04, 0.20, LAWN, false)
	kit.floor_rect("east_garden_path", Rect2(12.2, -3.5, 3.0, 11.0), -0.02, 0.12, PATH, false)
	kit.floor_rect("east_garden_terrace", Rect2(18.6, 3.6, 5.4, 4.4), -0.02, 0.12, PATH, false)
	kit.wall_z("east_garden_wall_e", 24.28, -4.0, 8.45, 0.0, 2.5, 0.30, BRICK, false)
	kit.wall_x("east_garden_wall_s", 8.42, 10.7, 24.3, 0.0, 2.5, 0.30, BRICK, false)
	kit.wall_x("east_garden_wall_nw", -4.1, 6.6, 8.1, 0.0, 2.2, 0.28, BRICK, false)
	_chamfer("east_garden_coping_e", Vector3(24.28, 2.56, 2.2), Vector3(0.44, 0.12, 12.8), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("east_garden_coping_s", Vector3(17.5, 2.56, 8.42), Vector3(13.9, 0.12, 0.44), LIMESTONE, 0.012, 0.0, architecture, false)
	# 长条水池
	var bx := 19.2
	var bz := 6.5
	kit.box(architecture, "east_rill_bed", Vector3(bx, 0.005, bz), Vector3(6.2, 0.03, 1.35), FLOOR_DARK, false, Vector3.ZERO, false)
	kit.box(architecture, "east_rill_water", Vector3(bx, 0.022, bz), Vector3(6.14, 0.012, 1.29), WATER, false, Vector3.ZERO, false)
	_chamfer("east_rill_coping_n", Vector3(bx, 0.045, bz - 0.82), Vector3(6.6, 0.09, 0.24), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("east_rill_coping_s", Vector3(bx, 0.045, bz + 0.82), Vector3(6.6, 0.09, 0.24), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("east_rill_coping_w", Vector3(bx - 3.24, 0.045, bz), Vector3(0.24, 0.09, 1.52), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("east_rill_coping_e", Vector3(bx + 3.24, 0.045, bz), Vector3(0.24, 0.09, 1.52), LIMESTONE, 0.012, 0.0, architecture, false)
	# 2026-12-20：东园铜环雕塑整组删除（同款重复陈设）。


func _build_north_garden() -> void:
	kit.floor_rect("north_garden_lawn", Rect2(-34.0, -50.0, 74.0, 27.4), -0.08, 0.14, LAWN, false)
	# 光塔大厅北窗外的近景草坪与石砌平台：把花园一直铺到墙脚，高窗不再对着虚空
	kit.floor_rect("northwest_garden_lawn", Rect2(-34.0, -22.6, 42.0, 6.6), -0.08, 0.14, LAWN, false)
	kit.floor_rect("tall_north_terrace", Rect2(-11.6, -18.8, 19.2, 2.55), -0.035, 0.10, PATH, false)
	kit.floor_rect("north_garden_terrace", Rect2(8.0, -27.0, 16.0, 4.5), -0.04, 0.10, PATH, false)
	kit.floor_rect("north_garden_path", Rect2(14.0, -41.5, 4.0, 14.5), -0.03, 0.10, FLOOR, false)
	# 西侧水院：深色池底 + 浅水 + 石边
	var px := 5.75
	var pz := -31.4
	kit.box(architecture, "north_pond_bed", Vector3(px, -0.066, pz), Vector3(9.2, 0.04, 6.0), FLOOR_DARK, false, Vector3.ZERO, false)
	kit.box(architecture, "north_pond_water", Vector3(px, -0.045, pz), Vector3(9.14, 0.014, 5.94), WATER, false, Vector3.ZERO, false)
	_chamfer("north_pond_coping_n", Vector3(px, -0.03, pz - 3.18), Vector3(9.9, 0.10, 0.30), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("north_pond_coping_s", Vector3(px, -0.03, pz + 3.18), Vector3(9.9, 0.10, 0.30), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("north_pond_coping_w", Vector3(px - 4.78, -0.03, pz), Vector3(0.30, 0.10, 6.06), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("north_pond_coping_e", Vector3(px + 4.78, -0.03, pz), Vector3(0.30, 0.10, 6.06), LIMESTONE, 0.012, 0.0, architecture, false)
	# 池中三块踏石
	for index in range(3):
		_chamfer("north_pond_step", Vector3(px - 2.0 + float(index) * 2.0, -0.014, pz + (0.45 if index % 2 == 0 else -0.45)), Vector3(1.1, 0.05, 0.7), STONE_LIGHT, 0.02, float(index * 12 - 10), architecture, false)
	# 东侧细水渠
	kit.box(architecture, "north_rill_bed", Vector3(27.0, -0.066, -32.0), Vector3(8.0, 0.04, 2.4), FLOOR_DARK, false, Vector3.ZERO, false)
	kit.box(architecture, "north_rill_water", Vector3(27.0, -0.045, -32.0), Vector3(7.94, 0.014, 2.34), WATER, false, Vector3.ZERO, false)
	_chamfer("north_rill_coping_n", Vector3(27.0, -0.03, -33.28), Vector3(8.5, 0.10, 0.26), LIMESTONE, 0.012, 0.0, architecture, false)
	_chamfer("north_rill_coping_s", Vector3(27.0, -0.03, -30.72), Vector3(8.5, 0.10, 0.26), LIMESTONE, 0.012, 0.0, architecture, false)
	# 北侧玻璃花房：赤陶砖基座 + 深色玻璃带 + 青铜窗格 + 板岩双坡顶
	_build_north_orangery()
	# 露台矮石栏（不参与碰撞，纯视觉）
	for side_x: float in [8.2, 23.8]:
		_chamfer("north_terrace_rail", Vector3(side_x, -0.02, -27.0), Vector3(0.22, 0.56, 4.4), LIMESTONE, 0.014, 0.0, architecture, false)


func _build_north_orangery() -> void:
	## 夹层北窗外的小玻璃亭（10 × 4.2 m）：低矮退后，不再用巨大奶油墙和宽屋顶
	## 挡住地平线；远景主体交给 HDRI 的秋色树线。
	var cx := 19.0
	var cz := -47.0
	var sx := 10.0
	var sz := 4.2
	kit.box(architecture, "north_orangery_plinth", Vector3(cx, 0.13, cz), Vector3(sx + 0.6, 0.26, sz + 0.6), STONE, false)
	kit.box(architecture, "north_orangery_base", Vector3(cx, 0.55, cz), Vector3(sx, 1.0, sz), BRICK, false)
	kit.box(architecture, "north_orangery_body", Vector3(cx, 2.15, cz - 0.8), Vector3(sx - 0.8, 2.3, sz - 1.6), WALL_TAUPE, false)
	_chamfer("north_orangery_band", Vector3(cx, 1.08, cz), Vector3(sx + 0.14, 0.14, sz + 0.14), LIMESTONE, 0.012, 0.0, architecture, false)
	# 南立面玻璃带（朝花园/夹层）
	var face_z := cz + sz * 0.5
	var glass_w := sx - 1.8
	var glass_h := 2.25
	var glass_y := 2.45
	kit.box(architecture, "north_orangery_glass_back", Vector3(cx, glass_y, face_z - 0.22), Vector3(glass_w, glass_h, 0.08), WINDOW_DARK, false, Vector3.ZERO, false)
	kit.box(architecture, "north_orangery_glass", Vector3(cx, glass_y, face_z - 0.05), Vector3(glass_w, glass_h, 0.04), GLASS, false, Vector3.ZERO, false)
	for side_x: float in [-1.0, 1.0]:
		_chamfer("north_orangery_pier", Vector3(cx + side_x * (sx * 0.5 - 0.426), 2.20, face_z - 0.06), Vector3(0.84, 3.70, 0.84), WALL_CREAM, 0.016, 0.0, architecture, false)
	_chamfer("north_orangery_lintel", Vector3(cx, 3.78, face_z - 0.04), Vector3(sx + 0.3, 0.34, 0.66), LIMESTONE, 0.014, 0.0, architecture, false)
	for index in range(7):
		var mx := cx - glass_w * 0.5 + glass_w * float(index) / 6.0
		kit.box(architecture, "north_orangery_mullion", Vector3(mx, glass_y, face_z - 0.03), Vector3(0.06, glass_h, 0.10), BRONZE, false, Vector3.ZERO, false)
	kit.box(architecture, "north_orangery_transom", Vector3(cx, glass_y, face_z - 0.03), Vector3(glass_w, 0.06, 0.10), BRONZE, false, Vector3.ZERO, false)
	kit.gable_roof("north_orangery_roof", Vector3(cx, 3.96, cz), sx + 1.0, sz + 0.9, 1.25, 0.30, ROOF_SLATE, 0.0)


func _villa(node_name: String, cx: float, cz: float, sx: float, height: float, sz: float, wall_key: String, roof_key: String, roof_h: float, face: int, cols: int, rows: int) -> void:
	kit.box(architecture, node_name + "_plinth", Vector3(cx, 0.15, cz), Vector3(sx + 0.5, 0.30, sz + 0.5), STONE, false)
	kit.box(architecture, node_name + "_body", Vector3(cx, height * 0.5, cz), Vector3(sx, height, sz), wall_key, false)
	_chamfer(node_name + "_course", Vector3(cx, height - 0.42, cz), Vector3(sx + 0.12, 0.16, sz + 0.12), LIMESTONE, 0.014, 0.0, architecture, false)
	for sx_sign: float in [-1.0, 1.0]:
		for sz_sign: float in [-1.0, 1.0]:
			_chamfer(node_name + "_corner", Vector3(cx + sx_sign * (sx * 0.5 - 0.03), height * 0.5, cz + sz_sign * (sz * 0.5 - 0.03)), Vector3(0.28, height, 0.28), STONE_LIGHT, 0.012, 0.0, architecture, false)
	if roof_h > 0.01:
		kit.gable_roof(node_name + "_roof", Vector3(cx, height, cz), sx + 1.1, sz + 1.1, roof_h, 0.34, roof_key, 0.0)
	else:
		_chamfer(node_name + "_flat_roof", Vector3(cx, height + 0.15, cz), Vector3(sx + 0.6, 0.30, sz + 0.6), STONE_LIGHT, 0.02, 0.0, architecture, false)
	if cols > 0:
		_context_windows(node_name, cx, cz, sx, sz, height, face, cols, rows)


func _context_windows(node_name: String, cx: float, cz: float, sx: float, sz: float, height: float, face: int, cols: int, rows: int) -> void:
	var win_w := 1.05
	var win_h := 1.45
	for row in range(rows):
		var y := height * 0.58 if rows <= 1 else lerpf(1.7, height - 1.7, float(row) / float(rows - 1))
		for col in range(cols):
			var t := (float(col) + 0.5) / float(cols)
			var pos := Vector3.ZERO
			var wsize := Vector3.ZERO
			match face:
				0:
					pos = Vector3(cx + (t - 0.5) * (sx - 2.6), y, cz + sz * 0.5 + 0.04)
					wsize = Vector3(win_w, win_h, 0.06)
				1:
					pos = Vector3(cx + (t - 0.5) * (sx - 2.6), y, cz - sz * 0.5 - 0.04)
					wsize = Vector3(win_w, win_h, 0.06)
				2:
					pos = Vector3(cx + sx * 0.5 + 0.04, y, cz + (t - 0.5) * (sz - 2.6))
					wsize = Vector3(0.06, win_h, win_w)
				_:
					pos = Vector3(cx - sx * 0.5 - 0.04, y, cz + (t - 0.5) * (sz - 2.6))
					wsize = Vector3(0.06, win_h, win_w)
			kit.box(architecture, node_name + "_window", pos, wsize, WINDOW_DARK, false, Vector3.ZERO, false)
			if face < 2:
				var out_sign := 1.0 if face == 0 else -1.0
				_chamfer(node_name + "_win_head", pos + Vector3(0.0, win_h * 0.5 + 0.10, out_sign * 0.05), Vector3(win_w + 0.30, 0.10, 0.18), STONE_LIGHT, 0.012, 0.0, architecture, false)
				_chamfer(node_name + "_win_sill", pos + Vector3(0.0, -win_h * 0.5 - 0.10, out_sign * 0.07), Vector3(win_w + 0.34, 0.10, 0.22), STONE_LIGHT, 0.012, 0.0, architecture, false)
				kit.box(architecture, node_name + "_win_mullion", pos + Vector3(0.0, 0.0, out_sign * 0.04), Vector3(0.05, win_h, 0.05), BRONZE, false, Vector3.ZERO, false)
				kit.box(architecture, node_name + "_win_transom", pos + Vector3(0.0, 0.0, out_sign * 0.04), Vector3(win_w, 0.05, 0.05), BRONZE, false, Vector3.ZERO, false)
			else:
				var out_x := 1.0 if face == 2 else -1.0
				_chamfer(node_name + "_win_head", pos + Vector3(out_x * 0.05, win_h * 0.5 + 0.10, 0.0), Vector3(0.18, 0.10, win_w + 0.30), STONE_LIGHT, 0.012, 0.0, architecture, false)
				_chamfer(node_name + "_win_sill", pos + Vector3(out_x * 0.07, -win_h * 0.5 - 0.10, 0.0), Vector3(0.22, 0.10, win_w + 0.34), STONE_LIGHT, 0.012, 0.0, architecture, false)
				kit.box(architecture, node_name + "_win_mullion", pos + Vector3(out_x * 0.04, 0.0, 0.0), Vector3(0.05, win_h, 0.05), BRONZE, false, Vector3.ZERO, false)
				kit.box(architecture, node_name + "_win_transom", pos + Vector3(out_x * 0.04, 0.0, 0.0), Vector3(0.05, 0.05, win_w), BRONZE, false, Vector3.ZERO, false)


func _distant_block(node_name: String, cx: float, cz: float, sx: float, sz: float, height: float, wall_key: String, roof_key: String) -> void:
	kit.box(architecture, node_name + "_body", Vector3(cx, height * 0.5 - 0.08, cz), Vector3(sx, height, sz), wall_key, false)
	_chamfer(node_name + "_roof", Vector3(cx, height + 0.16, cz), Vector3(sx + 0.7, 0.44, sz + 0.7), roof_key, 0.02, 0.0, architecture, false)
	_chamfer(node_name + "_band", Vector3(cx, height * 0.62, cz), Vector3(sx + 0.10, 0.16, sz + 0.10), STONE_LIGHT, 0.012, 0.0, architecture, false)
	# 一排暗窗带，给远景街区一点尺度
	kit.box(architecture, node_name + "_windows", Vector3(cx, height * 0.38, cz + sz * 0.5 + 0.035), Vector3(sx * 0.72, 0.65, 0.05), WINDOW_DARK, false, Vector3.ZERO, false)
	kit.box(architecture, node_name + "_windows_n", Vector3(cx, height * 0.38, cz - sz * 0.5 - 0.035), Vector3(sx * 0.72, 0.65, 0.05), WINDOW_DARK, false, Vector3.ZERO, false)


func _distant_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90931
	var walls: Array = [CITY_SAND, BRICK, CITY_DARK, WALL_CREAM, CITY_SAND, WALL_ROSE]
	var roofs: Array = [ROOF_CLAY, ROOF_SLATE, ROOF_CLAY, ROOF_SLATE]
	var counter := 0
	# 南、北两排（东西向展开）
	for z_sign: float in [1.0, -1.0]:
		for index in range(11):
			var bx := -55.0 + float(index) * 11.0 + rng.randf_range(-1.2, 1.2)
			var bz := z_sign * (66.0 + rng.randf_range(-2.0, 3.0))
			var bw := rng.randf_range(8.0, 10.5)
			var bd := rng.randf_range(7.0, 10.0)
			var bh := rng.randf_range(5.5, 11.5)
			_distant_block("skyline_s%d" % counter, bx, bz, bw, bd, bh, walls[rng.randi() % walls.size()], roofs[rng.randi() % roofs.size()])
			counter += 1
	# 东、西两列（南北向展开）
	for x_sign: float in [1.0, -1.0]:
		for index in range(9):
			var bz2 := -48.0 + float(index) * 12.0 + rng.randf_range(-1.3, 1.3)
			var bx2 := x_sign * (62.0 + rng.randf_range(-2.0, 3.0))
			var bw2 := rng.randf_range(7.0, 10.0)
			var bd2 := rng.randf_range(8.0, 10.5)
			var bh2 := rng.randf_range(5.5, 11.5)
			_distant_block("skyline_e%d" % counter, bx2, bz2, bw2, bd2, bh2, walls[rng.randi() % walls.size()], roofs[rng.randi() % roofs.size()])
			counter += 1
	# 四个斜角
	_distant_block("skyline_corner_a", 50.0, 50.0, 10.0, 9.0, 8.5, CITY_SAND, ROOF_CLAY)
	_distant_block("skyline_corner_b", -50.0, 50.0, 10.0, 9.0, 9.2, BRICK, ROOF_SLATE)
	_distant_block("skyline_corner_c", 50.0, -50.0, 9.5, 10.0, 8.8, WALL_CREAM, ROOF_CLAY)
	_distant_block("skyline_corner_d", -50.0, -50.0, 9.5, 10.0, 8.0, CITY_DARK, ROOF_SLATE)
	# 四向山脊：两到三层，颜色由近及远变灰蓝
	var hills: Array = [
		[0.0, 112.0, 64.0, 15.0, 32.0, HILL_FAR], [-46.0, 102.0, 42.0, 12.0, 24.0, HILL_MID], [46.0, 101.0, 44.0, 11.5, 24.0, HILL_MID],
		[-20.0, 96.0, 30.0, 7.5, 18.0, HILL_MID], [23.0, 97.0, 32.0, 8.5, 19.0, HILL_MID],
		[0.0, -114.0, 66.0, 15.0, 33.0, HILL_FAR], [-44.0, -104.0, 40.0, 11.5, 24.0, HILL_MID], [44.0, -104.0, 42.0, 12.5, 24.0, HILL_MID],
		[-21.0, -98.0, 30.0, 7.5, 18.0, HILL_MID], [22.0, -99.0, 32.0, 8.5, 19.0, HILL_MID],
		[106.0, 0.0, 30.0, 13.0, 60.0, HILL_FAR], [98.0, -28.0, 24.0, 8.5, 34.0, HILL_MID], [98.0, 29.0, 24.0, 9.0, 34.0, HILL_MID],
		[-106.0, 0.0, 30.0, 14.0, 60.0, HILL_FAR], [-98.0, -28.0, 24.0, 9.0, 34.0, HILL_MID], [-98.0, 29.0, 24.0, 8.5, 34.0, HILL_MID],
		[74.0, 74.0, 38.0, 9.5, 30.0, HILL_MID], [-74.0, 74.0, 38.0, 10.0, 30.0, HILL_MID],
		[74.0, -74.0, 40.0, 10.0, 30.0, HILL_MID], [-74.0, -74.0, 40.0, 9.5, 30.0, HILL_MID],
	]
	for index in range(hills.size()):
		var h: Array = hills[index]
		_hill("hill_%02d" % index, float(h[0]), float(h[1]), float(h[2]), float(h[3]), float(h[4]), String(h[5]))


func _hill(node_name: String, cx: float, cz: float, radius_x: float, top_y: float, radius_z: float, material_key: String) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 32
	mesh.rings = 12
	instance.mesh = mesh
	instance.material_override = _material(material_key, HILL_MID)
	var half_h := (top_y + 0.4) * 0.5
	instance.scale = Vector3(radius_x, half_h, radius_z)
	instance.position = Vector3(cx, top_y - half_h, cz)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(instance)


func _build_context_trees() -> void:
	# 2026-12-21：恢复南向林荫道树列——两排秋色树夹住砖门楼外的步道，与
	# autumn_park HDRI 的秋色树线衔接，也把黄铜园门从空草坪里衬托出来。
	# 叶片全部汇入 _leaf_* 桶，函数末尾统一 _flush_grove_leaves 合成三张
	# MultiMesh（入口花池小树的叶卡此前一直没有落盘，这次一并补上）。
	for side: float in [-1.0, 1.0]:
		for index in range(5):
			var tree_z := 36.6 + 3.2 * float(index)
			var tree_x := side * (4.35 + 0.30 * float(index % 2))
			var tree_height := 5.4 + 0.7 * float((index * 5 + 3) % 3)
			var tree_spread := 1.45 + 0.25 * float((index + int(absf(side))) % 3)
			var tree_seed := 7300 + int(side + 1.0) * 100 + index * 17
			var tree_name := "allee_tree_%s_%d" % ["w" if side < 0.0 else "e", index]
			_context_tree(tree_name, tree_x, tree_z, tree_height, tree_spread, tree_seed, true, 0.95)
	_flush_grove_leaves()


# ---------------------------------------------------------------------------
# 灯光：房间补光 + 天窗光轴 + 每个室内锚点的轨道重点光
# ---------------------------------------------------------------------------


func _build_lighting() -> void:
	# 去掉贴地暖色补光与低效重复灯：用天窗、HDRI 和少量中性房间补光塑形。
	add_omni("vest_fill", Vector3(0.0, 3.55, 10.5), 1.4, 10.0, Color(1.0, 0.96, 0.90), true)
	add_omni("gallery_fill_w", Vector3(-5.8, 4.75, 5.0), 1.8, 12.0, Color(1.0, 0.96, 0.90), true)
	add_omni("gallery_fill_e", Vector3(5.4, 4.75, 5.0), 1.8, 12.0, Color(1.0, 0.96, 0.90), true)
	add_omni("gallery_fill_c", Vector3(0.0, 4.45, 4.9), 1.2, 10.0, Color(0.93, 0.95, 1.0), false)
	add_omni("cabinet_fill", Vector3(0.0, 3.0, -1.2), 1.4, 7.5, Color(1.0, 0.95, 0.88), true)
	add_omni("tall_fill_w", Vector3(-6.8, 5.6, -9.5), 2.2, 15.0, Color(1.0, 0.96, 0.90), true)
	add_omni("tall_fill_e", Vector3(2.6, 5.6, -9.5), 2.2, 15.0, Color(1.0, 0.96, 0.90), true)
	add_omni("tall_low", Vector3(-1.0, 2.1, -7.0), 0.9, 9.0, Color(1.0, 0.95, 0.88), false)
	add_omni("tall_halo_glow", Vector3(-2.0, 5.55, -9.9), 0.7, 7.0, Color(1.0, 0.86, 0.68), false)
	add_omni("court_fill_s", Vector3(18.6, 3.8, -6.2), 1.9, 11.0, Color(1.0, 0.95, 0.88), true)
	add_omni("court_fill_tree", Vector3(11.4, 4.6, -8.0), 1.2, 9.0, Color(0.96, 0.95, 0.90), false)
	add_omni("mezz_fill", Vector3(15.0, 6.55, -19.0), 1.8, 11.0, Color(1.0, 0.95, 0.89), true)
	add_omni("salon_fill", Vector3(-18.0, 4.55, -8.5), 2.0, 13.0, Color(1.0, 0.96, 0.90), true)
	# 天窗光轴：只在真正有天窗的房间加一盏向下的柔和重点光
	add_spot("vest_skylight_shaft", Vector3(0.0, 4.08, 10.5), Vector3(0.22, 0.0, 10.62), 1.5, 6.5, 42.0, Color(0.94, 0.96, 1.0), false, false)
	add_spot("gallery_skylight_w", Vector3(-6.1, 5.45, 5.0), Vector3(-5.88, 0.0, 5.12), 2.2, 9.5, 46.0, Color(0.96, 0.96, 1.0), false, false)
	add_spot("gallery_skylight_e", Vector3(6.1, 5.45, 5.0), Vector3(6.32, 0.0, 5.12), 2.2, 9.5, 46.0, Color(0.96, 0.96, 1.0), false, false)
	add_spot("cabinet_skylight_spot", Vector3(0.0, 3.66, -1.2), Vector3(0.24, 0.0, -1.08), 1.4, 6.5, 44.0, Color(1.0, 0.96, 0.90), false, false)
	add_spot("tall_skylight_shaft", Vector3(-2.0, 7.72, -9.9), Vector3(-1.78, 0.0, -9.78), 3.0, 14.0, 50.0, Color(0.95, 0.97, 1.0), false, false)
	add_spot("court_skylight_shaft", Vector3(15.2, 8.30, -10.0), Vector3(15.45, 0.0, -9.88), 3.0, 14.0, 52.0, Color(0.96, 0.97, 1.0), false, false)
	add_spot("salon_skylight_shaft", Vector3(-18.0, 5.2, -9.0), Vector3(-17.78, 0.0, -8.88), 2.0, 10.0, 46.0, Color(0.97, 0.96, 0.92), false, false)
	add_spot("mezz_skylight_shaft", Vector3(15.3, 8.0, -19.3), Vector3(15.52, 3.9, -19.18), 1.8, 7.0, 46.0, Color(1.0, 0.96, 0.90), false, false)
	# 锚点重点光：每个室内锚点一盏轨道射灯；入口花园的室外锚点不参与
	var ceilings := {
		"vestibule": H_VEST,
		"seq1": H_G,
		"seq2": H_C,
		"tall_room": H_TALL,
		"courtyard": H_COURT,
		"mezzanine": H_MEZZ_ROOF,
		"salon": H_SALON,
	}
	for marker: Marker3D in anchors:
		var room := String(marker.get_meta("room", ""))
		if not ceilings.has(room):
			continue
		var kind := String(marker.get_meta("kind", "plinth"))
		var ceiling_y := float(ceilings[room])
		var base := marker.global_position
		var forward := -marker.global_transform.basis.z
		var right := marker.global_transform.basis.x
		if kind == "wall":
			var head := Vector3(base.x, ceiling_y - 0.38, base.z) + forward * 1.05
			var art_center := Vector3(base.x, base.y + 2.18, base.z) + forward * 0.10
			kit.beam_between("art_track",
				Vector3(base.x, ceiling_y - 0.34, base.z) + forward * 1.02 - right * 1.1,
				Vector3(base.x, ceiling_y - 0.34, base.z) + forward * 1.02 + right * 1.1,
				0.036, METAL, false, 0.042)
			add_spot("anchor_spot", head, art_center, 1.6, 7.5, 27.0, Color(1.0, 0.96, 0.90), false, true)
			_aimed_track_head("anchor_head", head, art_center)
			continue
		var target := Vector3(base.x + 0.24, base.y + 0.98, base.z + 0.18)
		var light_position := Vector3(base.x, ceiling_y - 0.38, base.z)
		add_spot("anchor_spot", light_position, target, 1.3, 8.0, 34.0, Color(1.0, 0.95, 0.88), false, true)
		_track_fixture_geometry(light_position, target)


# ---------------------------------------------------------------------------
# 家具、树木、陈设
# ---------------------------------------------------------------------------


func _build_props() -> void:
	# 2026-12-20 资产优化：全部陈设换成联网下载的真实扫描资产（Poly Haven
	# CC0 + grab3d/mint CC0），程序化 bench_detailed / kit.shrub / detail_cylinder
	# 盆栽全部退场。各厅坐具/盆栽各不相同，不再跨厅复制同一种长凳。
	# 入口花园：三张真木花园长凳（Poly Haven painted_wooden_bench）
	_bench(Vector3(-9.86, 0.0, 25.6), -90.0, "bench_painted_wood_01")
	_bench(Vector3(9.74, 0.0, 20.8), 90.0, "bench_painted_wood_01")
	_bench(Vector3(6.6, 0.0, 30.6), 180.0, "bench_painted_wood_01")
	_build_entry_planting()

	# 门厅：古典条案作接待台、皮沙发、蕨类盆栽
	_desk(Vector3(5.3, 0.0, 10.05))
	_bench(Vector3(7.45, 0.0, 11.42), 0.0, "sofa_leather_01")
	_plant(Vector3(9.6, 0.0, 9.5), 0.8, "fern_01")

	# 2026-12-20 展厅净场：大画廊、色匣、光塔大厅、西沙龙里的软凳/长凳/古董榻/
	# 阅读桌与沙发会与新增台座排位线抢地面（属于可移动的小装饰），全部撤出展厅，
	# 只保留各厅墙角盆栽；家具集中留在夹层阅读廊与入口花园。
	_plant(Vector3(9.35, 0.0, 2.9), 1.0, "potted_plant_a_01")
	_plant(Vector3(5.55, 0.0, 1.32), 0.55, "potted_calathea_01")
	_plant(Vector3(6.85, 0.0, -4.85), 0.5, "potted_anthurium_01")
	_plant(Vector3(-11.1, 0.0, -14.55), 1.0, "potted_plant_b_01")

	# 光庭：树池真树（蓝花楹）+ 盆栽。2026-12-20：两张 bench_street_modular
	# 街具长凳按截图要求删除（其一紧贴楼梯脚，视觉上像楼梯下的黑色楔块）。
	_court_tree()
	_plant(Vector3(9.2, 0.0, -14.75), 1.0, "potted_plant_a_01")
	_plant(Vector3(22.95, 0.0, -4.75), 1.3, "potted_plant_b_01")

	# 夹层阅读廊：实木阅读桌（原桌 1.8×0.55，×1.3 到 2.3×0.72 阅读桌尺度）、
	# 金属圆凳、明式书架+实木展示柜、木凳、盆栽
	_reading_table(Vector3(12.3, H_MEZZ, -19.25))
	_reading_table(Vector3(15.8, H_MEZZ, -19.25))
	_stool(Vector3(10.95, H_MEZZ, -19.25), "stool_metal_a_01")
	_stool(Vector3(13.65, H_MEZZ, -19.25), "stool_metal_b_01")
	_stool(Vector3(14.45, H_MEZZ, -19.25), "stool_metal_c_01")
	_stool(Vector3(17.05, H_MEZZ, -19.25), "stool_metal_a_01")
	_bookshelf(Vector3(8.56, H_MEZZ, -19.4), 3.4, 90.0)
	_bench(Vector3(16.1, H_MEZZ, -21.72), 180.0, "bench_painted_wood_01")
	_bench(Vector3(14.3, H_MEZZ, -16.84), 0.0, "ottoman_upholstered_01")
	_plant(Vector3(22.95, H_MEZZ, -16.72), 1.0, "potted_plant_b_01")
	_plant(Vector3(8.78, H_MEZZ, -16.76), 1.0, "potted_plant_b_01")

	# 西沙龙：只保留两角盆栽，阅读桌/沙发/单椅撤出，腾出完整展线。
	_plant(Vector3(-23.2, 0.0, -2.25), 1.0, "potted_calathea_01")
	_plant(Vector3(-22.95, 0.0, -15.12), 1.0, "potted_plant_b_01")


func _rect_planter(node_name: String, base: Vector3, size: Vector2, seed_value: int, pot_material: String, cap_material: String) -> void:
	var height := 0.46
	_chamfer(node_name + "_plinth", base + Vector3(0.0, 0.02, 0.0), Vector3(size.x - 0.10, 0.04, size.y - 0.10), STONE, 0.008, 0.0, architecture, false)
	_chamfer(node_name + "_body", base + Vector3(0.0, height * 0.5 + 0.03, 0.0), Vector3(size.x, height - 0.06, size.y), pot_material, 0.012, 0.0, architecture, true)
	var rim_w := 0.09
	for face: float in [-1.0, 1.0]:
		_chamfer(node_name + "_rim", base + Vector3(face * (size.x * 0.5 - rim_w * 0.5 + 0.03), height + 0.02, 0.0),
			Vector3(rim_w, 0.05, size.y + 0.06), cap_material, 0.006, 0.0, architecture, false)
		_chamfer(node_name + "_rim", base + Vector3(0.0, height + 0.02, face * (size.y * 0.5 - rim_w * 0.5 + 0.03)),
			Vector3(size.x - rim_w * 2.0 + 0.06, 0.05, rim_w), cap_material, 0.006, 0.0, architecture, false)
	_detail(node_name + "_soil", base + Vector3(0.0, height - 0.015, 0.0), Vector3(size.x - 0.20, 0.02, size.y - 0.20), "soil")
	_guard(node_name + "_guard", Vector3(base.x, 0.25, base.z), Vector3(size.x, 0.5, size.y))


func _build_entry_planting() -> void:
	## 两樘等宽窗下各一条 4.3×1.0 m 的低矮种植带，中央 6 m 步道和门廊前区
	## 完全净空。撤掉低模多干树：它的树冠像一组球团，从主视角正好挡住右窗，
	## 比任何墙面细节都更早暴露 CGI。近景真实感交给真尺度砖、石、铜和 HDRI
	## 背景树线，不再用一棵贴图树和照片抢戏。
	var bed_w := 4.30
	var bed_d := 1.00
	var bed_z := 13.05
	for side: float in [-1.0, 1.0]:
		var cx := side * 7.1
		kit.detail_box(architecture, "entry_bed_soil", Vector3(cx, 0.115, bed_z),
			Vector3(bed_w - 0.24, 0.03, bed_d - 0.24), "soil", Vector3.ZERO, false)
		_chamfer("entry_bed_curb_n", Vector3(cx, 0.07, bed_z - bed_d * 0.5 + 0.07),
			Vector3(bed_w, 0.14, 0.14), FACADE_STONE, 0.008, 0.0, architecture, false)
		_chamfer("entry_bed_curb_s", Vector3(cx, 0.07, bed_z + bed_d * 0.5 - 0.07),
			Vector3(bed_w, 0.14, 0.14), FACADE_STONE, 0.008, 0.0, architecture, false)
		for edge: float in [-1.0, 1.0]:
			_chamfer("entry_bed_curb_e", Vector3(cx + edge * (bed_w * 0.5 - 0.07), 0.07, bed_z),
				Vector3(0.14, 0.14, bed_d - 0.28), FACADE_STONE, 0.008, 0.0, architecture, false)
		var shrub_ids := ["shrub_a_01", "shrub_b_01", "shrub_c_01", "shrub_d_01", "shrub_b_01"]
		var shrub_scales := {"shrub_a_01": 0.31, "shrub_b_01": 0.13, "shrub_c_01": 0.58, "shrub_d_01": 1.4}
		for index in range(5):
			var fx := -1.65 + float(index) * 0.82 + (0.10 if side > 0.0 else -0.10)
			var fz := bed_z + (0.17 if index % 2 == 0 else -0.16)
			var shrub_id: String = shrub_ids[index]
			var shrub := add_hero_asset(shrub_id,
				Vector3(cx + fx, 0.11, fz),
				float(index) * 63.0 + (11.0 if side > 0.0 else 47.0),
				{"name": "hero_entry_shrub"})
			if shrub != null:
				shrub.scale = Vector3.ONE * float(shrub_scales.get(shrub_id, 0.3))
		_guard("entry_bed_guard", Vector3(cx, 0.20, bed_z), Vector3(bed_w, 0.40, bed_d))


func _multi_stem_tree(node_name: String, base: Vector3, height: float, spread: float, seed_value: int) -> void:
	## 三干丛生秋色树：三根斜干从同一根部向外展开，每根干分三枝、枝端成簇。
	## 叶片全部写入 `_leaf_*` 桶，由 `_flush_grove_leaves()` 合成三张 MultiMesh；
	## 不再生成原来自立、球形、左右复制粘贴的“棒棒糖树”。
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cluster_centers: Array[Vector3] = []
	for index in range(3):
		var angle := TAU * float(index) / 3.0 + 0.42 + rng.randf_range(-0.24, 0.24)
		var start := base + Vector3(cos(angle) * 0.09, 0.0, sin(angle) * 0.09)
		var mid := base + Vector3(cos(angle) * spread * 0.24, height * 0.34, sin(angle) * spread * 0.24)
		var elbow := base + Vector3(cos(angle) * spread * 0.50, height * (0.60 + 0.035 * float(index)), sin(angle) * spread * 0.50)
		_tube_between(node_name + "_stem", start, mid, 0.074, "tree_bark")
		_tube_between(node_name + "_stem", mid, elbow, 0.052, "tree_bark")
		cluster_centers.append(elbow + Vector3(0.0, height * 0.07, 0.0))
		for branch_index in range(3):
			var branch_angle := angle + rng.randf_range(-1.25, 1.25) + (PI if branch_index == 1 else 0.0)
			var reach := spread * rng.randf_range(0.34, 0.60)
			var tip := elbow + Vector3(cos(branch_angle) * reach, height * rng.randf_range(0.07, 0.25), sin(branch_angle) * reach)
			_tube_between(node_name + "_branch", mid.lerp(elbow, 0.62), tip, 0.027, "tree_bark")
			cluster_centers.append(tip)
	var scatter := 0.36 * clampf(spread / 1.5, 0.7, 1.3)
	for leaf_index in range(480):
		var center: Vector3 = cluster_centers[leaf_index % cluster_centers.size()]
		var local := Vector3(rng.randf_range(-scatter, scatter),
			rng.randf_range(-scatter * 0.70, scatter * 0.78), rng.randf_range(-scatter, scatter))
		var leaf_scale := rng.randf_range(0.75, 1.25)
		var leaf_basis := Basis.from_euler(Vector3(
			rng.randf_range(-1.05, 1.05), rng.randf_range(0.0, TAU), rng.randf_range(-0.9, 0.9)
		)).scaled(Vector3(leaf_scale, leaf_scale, leaf_scale))
		var leaf_transform := Transform3D(leaf_basis, center + local)
		var roll := rng.randf()
		if roll < 0.28:
			_leaf_dark.append(leaf_transform)
		elif roll < 0.66:
			_leaf_light.append(leaf_transform)
		else:
			_leaf_gold.append(leaf_transform)


func _planter_box(position: Vector3) -> void:
	_rect_planter("entry_planter", position, Vector2(1.05, 1.05), 801 if position.x < 0.0 else 802, WALL_CREAM, LIMESTONE)
	var seed_value := 801 if position.x < 0.0 else 802
	_slender_tree("entry_tree", position + Vector3(0.0, 0.5, 0.0), 2.9, 0.55, seed_value, position.x > 0.0, 1.15, true)


func _court_tree() -> void:
	var base := TREE_BASE
	# 圆形石树池（半径 2.0 m）+ 铜压环 + 种植土
	kit.cylinder(architecture, "court_tree_planter", Vector3(base.x, 0.21, base.z), 2.0, 0.42, STONE_LIGHT, false, Vector3.ZERO, true, 40)
	kit.add_collision_cylinder(Vector3(base.x, 0.21, base.z), 2.03, 0.42, Vector3.ZERO, "court_tree_planter_collision")
	_torus("court_tree_rim", Vector3(base.x, 0.43, base.z), 1.80, 2.04, LIMESTONE, false, architecture)
	kit.detail_cylinder(architecture, "court_tree_soil", Vector3(base.x, 0.41, base.z), 1.80, 1.80, 0.03, "soil", Vector3.ZERO, false, 32)
	_torus("court_tree_inner_rim", Vector3(base.x, 0.425, base.z), 0.82, 0.90, BRONZE, false, architecture)
	# 主树换成 Poly Haven 蓝花楹真实扫描（canopy 高约 19 m 原尺寸，缩放到厅内尺度）。
	var tree := add_hero_asset("tree_jacaranda_01", base, 24.0, {"name": "hero_court_tree_jacaranda"})
	if tree != null:
		tree.scale = Vector3.ONE * 0.34
	else:
		push_warning("Gallery: court tree asset missing")
	# 树池边缘的低模灌木球换成真实扫描灌木（verdant_trail 低灌木，按原生
	# 宽度折算：a 2.59 m / b 6.05 m / c 1.37 m / d 0.58 m → 目标 1.0 m 左右）。
	var shrub_ids := ["shrub_a_01", "shrub_b_01", "shrub_c_01", "shrub_d_01", "shrub_b_01", "shrub_c_01"]
	var shrub_scales := {"shrub_a_01": 0.40, "shrub_b_01": 0.16, "shrub_c_01": 0.73, "shrub_d_01": 1.7}
	var shrub_index := 0
	for shrub_spec: Array in [
		[11.35, 0.44, -7.05], [13.75, 0.44, -6.95],
		[11.45, 0.44, -8.85], [13.70, 0.44, -8.90],
		[12.65, 0.44, -9.45], [14.05, 0.44, -6.35],
	]:
		var shrub_id: String = shrub_ids[shrub_index % shrub_ids.size()]
		var shrub := add_hero_asset(shrub_id,
			Vector3(float(shrub_spec[0]), float(shrub_spec[1]), float(shrub_spec[2])),
			float(shrub_index) * 61.0, {"name": "hero_court_shrub"})
		if shrub != null:
			shrub.scale = Vector3.ONE * float(shrub_scales.get(shrub_id, 0.4))
		shrub_index += 1
	# 两盏埋地灯洗树干
	for spec: Array in [[Vector3(base.x - 0.62, base.y + 0.02, base.z + 0.66), 1.9], [Vector3(base.x + 0.62, base.y + 0.02, base.z - 0.66), 1.7]]:
		var lamp_pos: Vector3 = spec[0]
		add_spot("court_tree_uplight", lamp_pos, Vector3(base.x + (0.25 if lamp_pos.x < base.x else -0.25), 3.6, base.z), float(spec[1]), 6.5, 50.0, Color(1.0, 0.86, 0.66), false, true)
		kit.light_fixture(theme_props, "court_tree_uplight_fixture", lamp_pos, "uplight", METAL, LENS, 0.0, 1.0)


func _bench(position: Vector3, yaw_degrees: float, asset_id: String = "bench_painted_wood_01") -> void:
	## 真实扫描坐具：位置沿用旧长凳动线，坐具样式按厅分别指定，不再跨厅复用。
	## 按资产原生尺寸微调（street_modular 原长 4.34 m，缩到 2.4 m 对齐旧动线）。
	var node := add_hero_asset(asset_id, position, yaw_degrees, {"name": "hero_bench_" + asset_id})
	if node != null:
		var asset_scale := 0.55 if asset_id == "bench_street_modular_01" else 1.0
		node.scale = Vector3.ONE * asset_scale
	else:
		push_warning("Gallery: bench asset missing " + asset_id)


func _plant(base: Vector3, scale_value: float, asset_id: String = "potted_plant_a_01") -> void:
	## 真实扫描盆栽：每个厅指定不同品种（Poly Haven potted_plant 系列扫描）。
	## scale_value 按各品种原生尺寸折算（见 manifest dimensions_m）。
	var node := add_hero_asset(asset_id, base, 0.0, {"name": "hero_plant_" + asset_id})
	if node != null:
		node.scale = Vector3.ONE * clampf(scale_value, 0.3, 1.8)
	else:
		push_warning("Gallery: plant asset missing " + asset_id)


func _desk(position: Vector3) -> void:
	## 接待台换成 Poly Haven 古典条案扫描（ClassicConsole_01）。
	var group := Node3D.new()
	group.name = "info_desk"
	group.position = position
	theme_props.add_child(group)
	var hero := add_hero_asset("console_classic_01", Vector3.ZERO, 0.0, {"name": "hero_info_console"}, group)
	if hero == null:
		push_warning("Gallery: console asset missing")
	_guard("info_desk_guard", Vector3(position.x, 0.5, position.z), Vector3(2.6, 1.0, 0.95))


func _reading_table(center: Vector3) -> void:
	## 阅读桌换成 Poly Haven 实木桌扫描（WoodenTable_01 原高 0.55，×1.3 → 0.72 m）。
	var node := add_hero_asset("table_wood_01", center, 0.0, {"name": "hero_reading_table"})
	if node != null:
		node.scale = Vector3.ONE * 1.3
	else:
		push_warning("Gallery: reading table asset missing")
	_guard("reading_table_guard", Vector3(center.x, center.y + 0.45, center.z), Vector3(2.45, 0.9, 1.1))


func _stool(position: Vector3, asset_id: String = "stool_metal_a_01") -> void:
	## 阅览凳换成 Poly Haven 金属凳扫描（三种花色按位轮换）。
	add_hero_asset(asset_id, position, 0.0, {"name": "hero_stool_" + asset_id})


func _bookshelf(center: Vector3, width: float, yaw_degrees: float = 0.0) -> void:
	## 夹层书架：明式实木书架（ph_bookshelf_filled_01，2.68 m 带书）；
	## 不再用程序化书板与盒装书，端头展示柜已按要求删除。
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	# 2026-12-20 修复：书架正面（+Z）经 yaw 90° 应朝向东侧房间；原 +180°
	# 让书脊全部对着西墙、房间看到的是书架背面（白色书页）。
	var main := add_hero_asset("ph_bookshelf_filled_01",
		center + (basis * Vector3(-0.35, 0.0, 0.0)), yaw_degrees,
		{"name": "hero_shelf_books"})
	if main == null:
		push_warning("Gallery: bookshelf asset missing")
	# 2026-12-20：端头浅木展示柜（shelf_display_wood_01）按截图要求删除。


func _detail_plate(parent: Node3D, x: float, y: float, z: float, title: String) -> void:
	_chamfer("art_label_plate", Vector3(x, y, z), Vector3(0.44, 0.16, 0.022), LIMESTONE, 0.004, 0.0, parent, false)
	_detail("art_label_edge", Vector3(x, y - 0.085, z - 0.002), Vector3(0.46, 0.012, 0.026), BRONZE, 0.0, parent)
	if title.is_empty():
		return
	var label: Label3D = kit.label(parent, "art_label_text",
		title.left(14) if title.length() > 14 else title,
		FONT, Vector3(x, y + 0.012, z - 0.016), 180.0, 30, 0.0016,
		Color(0.16, 0.15, 0.135), Color(0.0, 0.0, 0.0, 0.0), 0)
	label.no_depth_test = false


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
		var light_rooms := ["vestibule", "seq1", "seq2"]
		var frame_material := OAK if room in light_rooms else BRONZE
		var frame_z := -0.195 if wall_mounted else -0.095
		var frame_depth := 0.04
		var frame_back := frame_z + frame_depth * 0.5
		var mount_back := 0.045 if wall_mounted else 0.03
		var mount_front := frame_back + 0.010
		_chamfer("art_mount_box", Vector3(0.0, art_center.y, (mount_back + mount_front) * 0.5),
			Vector3(art_size.x + 0.16, art_size.y + 0.16, absf(mount_back - mount_front)),
			WALL_CREAM, 0.006, 0.0, group, false)
		kit.frame(group, "art_frame", Vector3(0.0, art_center.y, frame_z),
			art_size + Vector2(0.09, 0.09), frame_depth, 0.045, frame_material, 0.0, "")
		var plate_y: float = art_center.y - art_size.y * 0.5 - 0.20
		var plate_x: float = art_size.x * 0.5 - 0.25
		_detail_plate(group, plate_x, plate_y, frame_z - 0.01, title)
		var light_y: float = art_center.y + art_size.y * 0.5 + 0.115
		var light_width: float = minf(art_size.x * 0.72, 1.25)
		_chamfer("art_light_bar", Vector3(0.0, light_y, frame_z - 0.05), Vector3(light_width, 0.036, 0.072), METAL, 0.006, 0.0, group, false)
		_detail("art_light_lens", Vector3(0.0, light_y - 0.025, frame_z - 0.05), Vector3(light_width - 0.05, 0.010, 0.048), SOFT, 0.0, group)
		for side: float in [-1.0, 1.0]:
			_detail("art_light_arm", Vector3(side * light_width * 0.42, light_y + 0.06, frame_z + 0.02), Vector3(0.026, 0.026, 0.16), METAL, 0.0, group)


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
		kit.box(group, "plate", Vector3.ZERO, Vector3(size.x, size.y, 0.12), String(spec.get("material", "plinth_dark")), false)
		kit.box(group, "plate_edge", Vector3(0.0, -size.y * 0.5 + 0.03, 0.0), Vector3(size.x + 0.06, 0.04, 0.16), BRONZE, false)
		kit.box(group, "plate_edge_top", Vector3(0.0, size.y * 0.5 - 0.03, 0.0), Vector3(size.x + 0.06, 0.04, 0.16), BRONZE, false)
		var title: Label3D = kit.label(
			group, "title", String(spec.get("title", "")), FONT,
			Vector3(0.0, size.y * 0.17, -0.075), 0.0, 104, 0.0068,
			Color(0.97, 0.92, 0.82), Color(0.02, 0.02, 0.02, 0.95), 8
		)
		title.rotation.y = PI
		var subtitle: Label3D = kit.label(
			group, "subtitle", String(spec.get("subtitle", "")), FONT,
			Vector3(0.0, -size.y * 0.26, -0.075), 0.0, 40, 0.0044,
			Color(0.88, 0.81, 0.68), Color(0.02, 0.02, 0.02, 0.95), 6
		)
		subtitle.rotation.y = PI


# 2026-12-20：正门门楣铜字「艺术画廊 / GALLERY OF CHROMATIC COURTS」
# （原 _build_facade_sign）已按要求删除，石过梁保持素面，不再放馆名文字/牌子。


# ---------------------------------------------------------------------------
# 天窗压顶 / 灯槽 / 玻璃栏板（沿用原画廊已验证的构造）
# ---------------------------------------------------------------------------


func _skylight_curb(node_name: String, center: Vector3, size: Vector2, base_y: float, height: float, material_key: String = WALL) -> void:
	var up := height >= 0.0
	var curb_h := maxf(absf(height), 0.04)
	var band := 0.09
	var frame_edge := 0.035
	if up:
		var half_x := size.x * 0.5 + frame_edge
		var half_z := size.y * 0.5 + frame_edge
		var curb_y := base_y + curb_h * 0.5
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_x", Vector3(center.x, curb_y, center.z + side * (half_z + band * 0.5)),
				Vector3(size.x + frame_edge * 2.0 + band * 2.0, curb_h, band), material_key, false)
			kit.box(architecture, node_name + "_z", Vector3(center.x + side * (half_x + band * 0.5), curb_y, center.z),
				Vector3(band, curb_h, size.y + frame_edge * 2.0), material_key, false)
		var cap_y := base_y + curb_h + 0.015
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_cap_x", Vector3(center.x, cap_y, center.z + side * (half_z + band * 0.5)),
				Vector3(size.x + frame_edge * 2.0 + band * 2.0 + 0.03, 0.03, band + 0.03), LIMESTONE, false)
			kit.box(architecture, node_name + "_cap_z", Vector3(center.x + side * (half_x + band * 0.5), cap_y, center.z),
				Vector3(band + 0.03, 0.03, size.y + frame_edge * 2.0), LIMESTONE, false)
	else:
		var curb_y := base_y - curb_h * 0.5
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, node_name + "_x", Vector3(center.x, curb_y, center.z + side * (size.y * 0.5 - band * 0.5)),
				Vector3(size.x - band * 2.0, curb_h, band), material_key, false)
			kit.box(architecture, node_name + "_z", Vector3(center.x + side * (size.x * 0.5 - band * 0.5), curb_y, center.z),
				Vector3(band, curb_h, size.y), material_key, false)


func _ceiling_cove(node_name: String, size: Vector2, center: Vector3) -> void:
	var y := center.y
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, node_name + "_long", Vector3(center.x, y, center.z + side * (size.y * 0.5 + 0.10)), Vector3(size.x + 0.18, 0.022, 0.045), SOFT, false, Vector3.ZERO, false)
		kit.box(architecture, node_name + "_short", Vector3(center.x + side * (size.x * 0.5 + 0.10), y, center.z), Vector3(0.045, 0.022, size.y + 0.18), SOFT, false, Vector3.ZERO, false)


func _glass_railing(node_name: String, start: Vector3, end: Vector3) -> void:
	var delta := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := delta.length()
	if length < 0.3:
		return
	var direction := delta / length
	var base_y := start.y
	var mid := (start + end) * 0.5
	var yaw := atan2(-direction.z, direction.x)
	kit.box(architecture, node_name + "_glass", Vector3(mid.x, base_y + 0.49, mid.z), Vector3(length - 0.12, 0.98, 0.035), GLASS, false, Vector3(0.0, yaw, 0.0))
	kit.box(architecture, node_name + "_cap", Vector3(mid.x, base_y + 1.06, mid.z), Vector3(length, 0.06, 0.09), METAL, false, Vector3(0.0, yaw, 0.0))
	var posts := maxi(2, int(ceil(length / 2.1)) + 1)
	for index in range(posts):
		var t := float(index) / float(posts - 1)
		var pos := start.lerp(end, t)
		kit.box(architecture, node_name + "_post", Vector3(pos.x, base_y + 0.52, pos.z), Vector3(0.06, 1.04, 0.06), METAL, false)
	_guard(node_name, Vector3(mid.x, base_y + 0.55, mid.z), Vector3(length, 1.1, 0.12), Basis(Vector3.UP, yaw))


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
	head.material_override = _material(METAL, BRONZE)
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
	lens.material_override = _material(SOFT, LENS)
	lens.transform = Transform3D(basis, position + direction * 0.185)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	theme_props.add_child(lens)
