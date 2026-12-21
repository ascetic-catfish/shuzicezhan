extends "res://scripts/venue_base.gd"
## 中华传统 · 山水庭院（2026-12-20 后园、屋面、月门与远景综合修订）
##
## Axial sequence: 山门 -> 前庭 -> 回廊 -> 正殿 -> 月洞门 -> 扩大的后园；
## 山门之外向南仍为粉墙黛瓦前院、三间四柱南牌楼；南牌楼外不再是黄昏园林
## 贴图，而是明亮纯天空 + 自建的无碰撞远景概念中式建筑群（门殿、重檐主殿、
## 两翼、双塔、甬道、围墙与树阵）。
##
## 2026-12-20 重点：后园由 22×7.5 m 扩到 26.4×15.4 m，月洞门改为 3.8 m 落地
## 满月洞，中轴全程 y=0 无台阶碰撞，敞亭台明与园路同高；山门/主殿/南牌楼/方亭
## 全部改用凹曲翘檐顶（_chinese_roof）并放大比例；新增六套 Poly Haven CC0 贴图
## 区分后园青石、卵石路、新/旧粉墙与风化木；博古架、明式家具、石桌鼓凳重做；
## 环境光切换为 chinese_bright_sky_2k.hdr 并补充远景天光。

const WALL_RED := "cinnabar"
const TIMBER := "dark_timber"
const RED := "red_lacquer"
const STONE := "stone_base"
const ROOF := "roof_tile"
const PLASTER := "plaster_warm"
const BRONZE := "bronze_green"
const LEAF := "foliage"
const LEAF_LIGHT := "foliage_light"
const BARK := "bamboo_culm"
const CH_CLOTH := "ch_cloth"
const CH_PAPER := "ch_paper"
const CH_FLOOR_FAN := "ch_floor_fan"
const CH_BRICK := "ch_brick"
const CH_GARDEN_STONE := "ch_garden_stone"
const CH_GARDEN_PAVERS := "ch_garden_pavers"
const CH_PLASTER_CLEAN := "ch_plaster_clean"
const CH_PLASTER_WEATHERED := "ch_plaster_weathered"
const CH_WEATHER_WOOD := "ch_weather_wood"
const CH_COBBLE_PATH := "ch_cobble_path"
const CH_FAR_WALL := "ch_far_wall"
const CH_FAR_RED := "ch_far_red"
const CH_FAR_STONE := "ch_far_stone"
const CH_FAR_LAWN := "ch_far_lawn"
const CH_FAR_ROOF := "ch_far_roof"
const CH_SOFFIT := "ch_soffit"

# 中华馆专属贴图（全部 CC0，见 assets/chinese/SOURCES.md）。与画廊、校园、现代、
# 科技等馆已用套件不重复：墙、地、木、瓦、铜、纸和软装各自独立。
const CH_TEX_ROOT := "res://assets/chinese/materials/"

# Theme-local paper material cache (lanterns / window screens); the frozen
# material library is never touched.
var _paper_material_cache: Dictionary = {}


func _init() -> void:
	venue_id = "chinese"


## 中华馆本地材质库：不改动其他展馆，只覆盖本馆字典。
func _theme_materials(library: Dictionary) -> void:
	# 粉墙黛瓦：暖白石灰抹灰 + 风化宫墙红灰泥。
	library[PLASTER] = _ch_pbr("ch_plaster_white", 3.2, Color(0.98, 0.95, 0.90), 0.90, 0.0, true, 0.70, 0.10)
	# 宫墙红：风化红灰泥压暗，避免整墙呈荧光珊瑚色。
	library[WALL_RED] = _ch_pbr("ch_plaster_red", 3.0, Color(0.70, 0.50, 0.45), 0.89, 0.0, true, 0.90, 0.10)
	# 朱漆木柱 + 深烟熏木梁。rosewood 原色偏橙，改用中性深木染朱红，更像大漆。
	library[RED] = _ch_pbr("ch_wood_dark", 1.15, Color(0.40, 0.16, 0.12), 0.40, 0.0, true, 0.85, 0.05)
	library[TIMBER] = _ch_pbr("ch_wood_dark", 1.25, Color(0.34, 0.29, 0.24), 0.60, 0.0, true, 1.0, 0.08)
	library["walnut"] = _ch_pbr("ch_wood_dark", 1.15, Color(0.38, 0.32, 0.26), 0.52, 0.0, true, 0.9, 0.08)
	library["walnut_light"] = _ch_pbr("ch_wood_mid", 1.15, Color(0.58, 0.48, 0.38), 0.56, 0.0, true, 0.9, 0.08)
	library["oak"] = _ch_pbr("ch_wood_mid", 1.35, Color(0.60, 0.46, 0.34), 0.58, 0.0, true, 0.9, 0.08)
	# 青石/花岗岩地面与台基。
	library[CH_FLOOR_FAN] = _ch_pbr("ch_floor_fan", 4.0, Color(0.62, 0.68, 0.69), 0.76, 0.0, true, 0.85, 0.08)
	library[CH_BRICK] = _ch_pbr("ch_brick", 1.45, Color(0.80, 0.87, 0.93), 0.88, 0.0, true, 0.95, 0.09)
	# 2026-12-20 新增的六套 CC0 PBR（全部下载自 Poly Haven，见 SOURCES.md）：
	# 后园地面不再整片复用一张方砖，白墙分成“新粉墙/旧粉墙”，木构增加风化
	# 木板；卵石与不规则青石用在月门后的园路和驳岸。
	library[CH_GARDEN_STONE] = _ch_pbr("ch_garden_stone", 2.2, Color(0.60, 0.64, 0.63), 0.86, 0.0, true, 0.90, 0.12)
	library[CH_GARDEN_PAVERS] = _ch_pbr("ch_garden_pavers", 2.4, Color(0.53, 0.58, 0.58), 0.86, 0.0, true, 1.0, 0.12)
	library[CH_PLASTER_CLEAN] = _ch_pbr("ch_plaster_clean", 3.2, Color(1.04, 1.03, 0.99), 0.93, 0.0, true, 0.65, 0.10)
	library[CH_PLASTER_WEATHERED] = _ch_pbr("ch_plaster_weathered", 3.4, Color(0.93, 0.92, 0.86), 0.95, 0.0, true, 0.80, 0.16)
	library[CH_WEATHER_WOOD] = _ch_pbr("ch_weather_wood", 1.5, Color(0.48, 0.43, 0.37), 0.82, 0.0, true, 1.0, 0.10)
	library[CH_COBBLE_PATH] = _ch_pbr("ch_cobble_path", 1.6, Color(0.64, 0.66, 0.62), 0.86, 0.0, true, 1.0, 0.12)
	# 2026-12-20 月洞门：青砖（painted_brick 调成青灰，墙裙/勒脚）与青石
	# （grey_plaster 调成冷灰蓝，砖细门套与内樘），两套 1K CC0 PBR 贴图。
	library["ch_qingbrick"] = _ch_pbr("ch_qingbrick", 2.2, Color(0.78, 0.76, 0.80), 0.88, 0.0, true, 0.70, 0.10)
	library["ch_qingshi"] = _ch_pbr("ch_qingshi", 0.90, Color(0.64, 0.72, 0.80), 0.58, 0.0, true, 0.35, 0.08)
	library["ch_qingshi_dark"] = _ch_pbr("ch_qingshi", 0.90, Color(0.44, 0.54, 0.66), 0.62, 0.0, true, 0.55, 0.10)
	# 南牌楼外远景：从“无贴图大色块”改为真实 PBR 材质 + 空气透视色阶。
	# far_* 只留给最远层（山影/雾林），近中景全部用有贴图的墙体/瓦/木/石。
	library[CH_FAR_WALL] = _ch_far_material(Color(0.86, 0.86, 0.82), Color(0.42, 0.44, 0.44), 0.32, 0.94)
	library[CH_FAR_RED] = _ch_far_material(Color(0.50, 0.27, 0.23), Color(0.26, 0.12, 0.10), 0.30, 0.90)
	library[CH_FAR_STONE] = _ch_far_material(Color(0.62, 0.63, 0.61), Color(0.24, 0.25, 0.25), 0.26, 0.92)
	library[CH_FAR_LAWN] = _ch_pbr("ch_garden_stone", 5.5, Color(0.46, 0.54, 0.37), 0.95, 0.0, true, 0.30, 0.26)
	# 屋面网格按双面瓦材设计（近景 ROOF 是 cull_disabled），远景也须双面，
	# 否则朝上的坡面被背面剔除，看起来就像白屋顶甚至透出天空。
	var far_roof := _ch_far_material(Color(0.34, 0.38, 0.42), Color(0.0, 0.0, 0.0), 0.0, 0.94)
	far_roof.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	far_roof.emission_enabled = false
	far_roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	library[CH_FAR_ROOF] = far_roof
	# 远景专用：带贴图的灰瓦（比近景略浅、偏青灰，退入空气透视）。
	var vista_roof := _ch_roof_material()
	vista_roof.albedo_color = Color(0.50, 0.56, 0.62)
	vista_roof.roughness = 0.80
	library["vista_roof"] = vista_roof
	var vista_soffit := StandardMaterial3D.new()
	vista_soffit.albedo_color = Color(0.12, 0.125, 0.135)
	vista_soffit.roughness = 0.92
	library["vista_soffit"] = vista_soffit
	var vista_dark := StandardMaterial3D.new()
	vista_dark.albedo_color = Color(0.055, 0.05, 0.045)
	vista_dark.roughness = 0.95
	library["vista_dark"] = vista_dark
	# 远景远景白墙：比园内粉墙略灰、对比更低，避免在日光下死白。
	library["vista_plaster"] = _ch_pbr("ch_plaster_weathered", 3.8, Color(0.98, 0.97, 0.94), 0.92, 0.0, true, 0.70, 0.14)
	library["vista_red"] = _ch_pbr("ch_plaster_red", 3.2, Color(0.78, 0.56, 0.50), 0.88, 0.0, true, 0.80, 0.10)
	library["vista_lawn"] = _ch_pbr("ch_garden_stone", 4.2, Color(0.44, 0.54, 0.36), 0.95, 0.0, true, 0.30, 0.28)
	library["vista_earth"] = _ch_pbr("ch_garden_stone", 3.6, Color(0.72, 0.72, 0.66), 0.90, 0.0, true, 0.50, 0.16)
	# 远景水面：偏青绿、低粗糙度，靠天空反射提亮（不透明，避免远层透明排序）。
	var vista_water := StandardMaterial3D.new()
	vista_water.albedo_color = Color(0.16, 0.28, 0.30)
	vista_water.roughness = 0.06
	vista_water.metallic = 0.35
	vista_water.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	library["vista_water"] = vista_water
	# 远山：三级空气透视的雾蓝/黛青剪影（无光照纯色，避免远山被太阳打亮）。
	library["vista_hill_far"] = _ch_far_material(Color(0.66, 0.74, 0.80), Color(0.66, 0.74, 0.80), 1.0, 1.0)
	library["vista_hill_mid"] = _ch_far_material(Color(0.54, 0.64, 0.68), Color(0.54, 0.64, 0.68), 1.0, 1.0)
	library["vista_hill_near"] = _ch_far_material(Color(0.42, 0.53, 0.52), Color(0.42, 0.53, 0.52), 1.0, 1.0)
	for hill_key in ["vista_hill_far", "vista_hill_mid", "vista_hill_near"]:
		var hill_mat := library[hill_key] as StandardMaterial3D
		hill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hill_mat.emission_enabled = false
		hill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# 远景树冠（叶卡）：压暗、降饱和，避免近景那种亮绿卡通感。
	library["vista_leaf"] = Materials.with_tint(library["leaf_card"], Color(0.30, 0.42, 0.32), 0.80, 0.0)
	library["vista_leaf_light"] = Materials.with_tint(library["leaf_card_light"], Color(0.38, 0.50, 0.34), 0.80, 0.0)
	library["vista_leaf_dark"] = Materials.with_tint(library["leaf_card_dark"], Color(0.20, 0.31, 0.24), 0.82, 0.0)
	# 远景窗纸：暖白微发光，让白墙深檐下的木窗在 30 m 外仍可读。
	var vista_window := StandardMaterial3D.new()
	vista_window.albedo_color = Color(0.96, 0.86, 0.66)
	vista_window.roughness = 0.85
	vista_window.emission_enabled = true
	vista_window.emission = Color(1.0, 0.84, 0.58)
	vista_window.emission_energy_multiplier = 0.22
	library["vista_window"] = vista_window
	library[CH_SOFFIT] = _ch_soffit_material()
	library["stone_floor"] = _ch_pbr("ch_floor_stone", 3.1, Color(0.96, 0.98, 0.96), 0.64, 0.0, true, 0.80, 0.08)
	library["stone_floor_dark"] = _ch_pbr("ch_floor_stone", 2.5, Color(0.60, 0.64, 0.64), 0.60, 0.0, true, 0.85, 0.08)
	library["stone_limestone"] = _ch_pbr("ch_stone_trim", 2.0, Color(0.88, 0.87, 0.82), 0.68, 0.0, true, 0.70, 0.07)
	library["stone_dark"] = _ch_pbr("ch_floor_stone", 1.6, Color(0.46, 0.50, 0.50), 0.58, 0.0, true, 0.80, 0.07)
	library["stone_base"] = _ch_pbr("ch_stone_trim", 1.3, Color(0.54, 0.57, 0.57), 0.74, 0.0, true, 0.75, 0.08)
	library["stone_trim"] = _ch_pbr("ch_stone_trim", 1.15, Color(0.84, 0.84, 0.79), 0.64, 0.0, true, 0.60, 0.06)
	library["plinth_white"] = _ch_pbr("ch_stone_trim", 1.0, Color(0.92, 0.90, 0.84), 0.55, 0.0, true, 0.50, 0.05)
	library["ceiling"] = _ch_pbr("ch_plaster_white", 3.4, Color(0.96, 0.93, 0.87), 0.93, 0.0, true, 0.60, 0.08)
	library["ceiling_dark"] = _ch_pbr("ch_wood_dark", 1.6, Color(0.40, 0.35, 0.30), 0.80, 0.0, true, 0.80, 0.06)
	# 青砖墙裙/台基。granite 系列做压顶与踏步。
	library[STONE] = library["stone_base"]
	# 瓦面：StandardMaterial + 世界三平面，让 hip_roof 的无 UV 壳也能显示瓦纹。
	library[ROOF] = _ch_roof_material()
	# 纸张与织物：灯笼、窗纸、幡旗、地毯。
	library["paper"] = _ch_pbr("ch_paper", 0.9, Color(0.93, 0.88, 0.76), 0.92, 0.0, true, 0.70, 0.04)
	library[CH_PAPER] = library["paper"]
	library[CH_CLOTH] = _ch_pbr("ch_linen", 1.0, Color(0.53, 0.20, 0.16), 0.94, 0.0, true, 1.0, 0.06)
	library["runner"] = _ch_pbr("ch_linen", 1.2, Color(0.42, 0.16, 0.13), 0.94, 0.0, true, 1.0, 0.06)
	# 小五金改为本馆深古铜与旧金，不沿用共享 worn metal。
	library["brass"] = Materials.with_tint(null, Color(0.62, 0.49, 0.27), 0.40, 0.82)
	library["brass_dark"] = Materials.with_tint(null, Color(0.33, 0.27, 0.16), 0.50, 0.72)
	library[BRONZE] = Materials.with_tint(null, Color(0.25, 0.34, 0.29), 0.55, 0.45)
	library["patina_bronze"] = Materials.with_tint(null, Color(0.29, 0.40, 0.34), 0.62, 0.40)
	library["black_steel"] = Materials.with_tint(null, Color(0.09, 0.10, 0.11), 0.48, 0.55)
	library["black"] = Materials.with_tint(null, Color(0.015, 0.014, 0.013), 0.90, 0.0)
	# 青绿点睛色收暗，避免高饱和塑料感。
	library["jade_tile"] = Materials.with_tint(null, Color(0.15, 0.29, 0.24), 0.42, 0.05)
	library["accent_ochre"] = Materials.with_tint(null, Color(0.40, 0.31, 0.16), 0.65, 0.02)
	library["accent_rust"] = Materials.with_tint(null, Color(0.36, 0.16, 0.11), 0.62, 0.02)
	library["accent_slate"] = Materials.with_tint(null, Color(0.19, 0.24, 0.26), 0.55, 0.02)
	library["accent_teal"] = Materials.with_tint(null, Color(0.12, 0.24, 0.23), 0.55, 0.02)
	# 植物：叶卡与新叶色降饱和，统一墨绿/竹青/柏绿。
	library["foliage"] = Materials.with_tint(null, Color(0.10, 0.16, 0.10), 0.85, 0.0)
	library["foliage_light"] = Materials.with_tint(null, Color(0.16, 0.23, 0.13), 0.82, 0.0)
	library["bamboo_culm"] = Materials.with_tint(null, Color(0.20, 0.25, 0.12), 0.58, 0.0)
	library["leaf_card"] = Materials.with_tint(library["leaf_card"], Color(0.66, 0.76, 0.62), 0.72, 0.0)
	library["leaf_card_light"] = Materials.with_tint(library["leaf_card_light"], Color(0.78, 0.84, 0.70), 0.72, 0.0)
	library["leaf_card_dark"] = Materials.with_tint(library["leaf_card_dark"], Color(0.58, 0.69, 0.60), 0.74, 0.0)
	library["leaf_card_gold"] = Materials.with_tint(library["leaf_card_gold"], Color(0.78, 0.72, 0.58), 0.72, 0.0)
	library["tree_bark"] = _ch_pbr("ch_wood_dark", 0.55, Color(0.34, 0.28, 0.22), 0.86, 0.0, true, 1.3, 0.06)
	library["tree_bark_light"] = _ch_pbr("ch_wood_mid", 0.55, Color(0.42, 0.34, 0.24), 0.84, 0.0, true, 1.2, 0.06)
	library["soil"] = _ch_pbr("ch_floor_stone", 0.6, Color(0.34, 0.28, 0.21), 0.96, 0.0, true, 1.0, 0.08)


func _ch_pbr(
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
		set_name, CH_TEX_ROOT + set_name + "/", world_size, tint,
		roughness, metallic, use_albedo, normal_strength, macro_variation
	)


## 远景建筑专用的无贴图材质：带少量自发光，模拟远处空气散射和天光补光，
## 避免向北的远景立面在背光里变成一片蓝黑；不用于园内可交互建筑。
func _ch_far_material(albedo: Color, emission: Color, energy: float, roughness: float) -> StandardMaterial3D:
	var far := StandardMaterial3D.new()
	far.albedo_color = albedo
	far.roughness = roughness
	far.metallic = 0.0
	far.emission_enabled = true
	far.emission = emission
	far.emission_energy_multiplier = energy
	return far


## 屋面板底/檐底：风化木板，双面渲染。它让屋面成为有厚度的闭合体，从檐下
## 向上看不再直接透出天空；与屋面瓦壳和外圈檐口一起构成立体屋檐。
func _ch_soffit_material() -> StandardMaterial3D:
	var soffit := StandardMaterial3D.new()
	var base := CH_TEX_ROOT + "ch_weather_wood/"
	soffit.albedo_texture = load(base + "albedo.jpg") as Texture2D
	soffit.albedo_color = Color(0.72, 0.60, 0.48)
	soffit.roughness = 0.86
	soffit.normal_enabled = true
	soffit.normal_texture = load(base + "normal.jpg") as Texture2D
	soffit.normal_scale = 0.8
	soffit.roughness_texture = load(base + "roughness.jpg") as Texture2D
	soffit.ao_enabled = true
	soffit.ao_texture = load(base + "ao.jpg") as Texture2D
	soffit.ao_light_affect = 0.35
	soffit.uv1_triplanar = true
	soffit.uv1_world_triplanar = true
	soffit.uv1_scale = Vector3(1.0 / 1.4, 1.0 / 1.4, 1.0 / 1.4)
	soffit.cull_mode = BaseMaterial3D.CULL_DISABLED
	return soffit


func _ch_roof_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	var base := CH_TEX_ROOT + "ch_roof/"
	material.albedo_texture = load(base + "albedo.jpg") as Texture2D
	material.albedo_color = Color(0.42, 0.47, 0.52)
	material.roughness = 0.86
	material.metallic = 0.0
	material.normal_enabled = true
	material.normal_texture = load(base + "normal.jpg") as Texture2D
	material.normal_scale = 0.85
	material.roughness_texture = load(base + "roughness.jpg") as Texture2D
	material.ao_enabled = true
	material.ao_texture = load(base + "ao.jpg") as Texture2D
	material.ao_light_affect = 0.35
	# hip_roof produces no UVs; world triplanar gives every face a proper tile scale.
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(1.0 / 1.6, 1.0 / 1.6, 1.0 / 1.6)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _build_theme() -> void:
	_build_ground()
	_build_approach_court()
	_build_perimeter()
	_build_gatehouse()
	_build_south_gate_and_vista()
	_build_distant_chinese_complex()
	_build_corridors()
	_build_main_hall()
	# 2026-12-20：正殿后部“观景阁”木阁楼（含楼梯、栏杆、书架、茶席与古琴）按要求
	# 整组删除，正殿恢复为通高空间，中轴直望月门与后园。
	_build_rear_garden()
	_build_paths_and_borders()
	_build_cultural_details()


func _build_ground() -> void:
	kit.floor_rect("approach_plaza", Rect2(-9.4, 15.5, 18.8, 10.1), 0.0, 0.35, CH_FLOOR_FAN)
	kit.floor_rect("gatehouse_floor", Rect2(-6.6, 13.0, 13.2, 2.5), 0.0, 0.35, CH_FLOOR_FAN)
	kit.floor_rect("courtyard_floor", Rect2(-8.75, 4.0, 17.5, 9.0), 0.0, 0.35, CH_FLOOR_FAN)
	# Corridor floors use a mid-dark stone so the warm corridor lights read as
	# pools instead of blowing the pale limestone out into a white void.
	kit.floor_rect("west_corridor_floor", Rect2(-13.0, 4.0, 4.25, 9.0), 0.0, 0.35, "stone_floor_dark")
	kit.floor_rect("east_corridor_floor", Rect2(8.75, 4.0, 4.25, 9.0), 0.0, 0.35, "stone_floor_dark")
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "corridor_runner", Vector3(side * 10.85, 0.018, 8.5), Vector3(1.35, 0.035, 8.7), "stone_floor", false)
		kit.box(architecture, "corridor_runner_edge", Vector3(side * 10.85, 0.02, 4.2), Vector3(1.55, 0.04, 0.12), "stone_dark", false)
	kit.floor_rect("main_hall_floor", Rect2(-13.0, -7.0, 26.0, 11.0), 0.0, 0.35, "stone_floor")
	# 2026-12-20：后园扩大到 26.4×15.4 m，地面改成新的不规则青石，和山门/
	# 前庭的方砖区分开；y=0 连续可走，不再用抬高的亭台切断中轴。
	kit.floor_rect("rear_garden_floor", Rect2(-13.2, -22.4, 26.4, 15.4), 0.0, 0.35, CH_GARDEN_STONE)
	# A low stone platform makes the main hall read as a raised hall, while the
	# walking surface stays flat enough for the CharacterBody capsule.
	# 2026-12-20：台面就是正殿的可见地面（顶面 y=0.15）。原来 25.0×10.0 四周
	# 比墙内面（x=±12.75 / z=-6.75..3.75）各缩进 0.25 m，墙脚留出一圈 15 cm 深
	# 的暗缝；现在台面伸到墙内 2 cm 把缝填实，正面压边条跟着移到台缘。
	kit.box(architecture, "main_hall_platform", Vector3(0.0, 0.075, -1.5), Vector3(25.54, 0.15, 10.54), "stone_limestone", false)
	kit.box(architecture, "main_hall_platform_edge", Vector3(0.0, 0.16, 3.68), Vector3(25.4, 0.18, 0.28), "stone_dark", false)


func _build_approach_court() -> void:
	# 粉墙黛瓦的南向前院：两侧院墙延长到南牌楼；原先封死南轴的照壁与后墙取消。
	for side: float in [-1.0, 1.0]:
		kit.wall_z("approach_side_wall", side * 9.4, 15.6, 25.4, 0.0, 2.85, 0.4, PLASTER, true)
		kit.wall_z("approach_side_cap", side * 9.4, 15.6, 25.4, 2.85, 0.14, 0.56, ROOF, false)
		kit.wall_z("approach_side_plinth", side * 9.22, 15.6, 25.36, 0.0, 0.42, 0.5, CH_BRICK, false)
		# 宫墙红只留 1.1 m 墙裙，白墙衬展品与长轴。
		kit.wall_z("approach_side_dado", side * 9.18, 15.6, 25.4, 0.0, 1.10, 0.09, WALL_RED, false)
		# 2026-12-20：东侧院墙上那扇半嵌进墙里、下沿压进红墙裙的格栅窗
		# （_lattice_panel @9.2,1.62,18.2）按要求删除，两侧院墙保持完整粉墙。
	kit.tree("approach_tree_west", Vector3(-10.6, 0.0, 18.4), 5.6, 2.1, 280, "leaf_card_dark", "leaf_card", "tree_bark", 63)
	kit.tree("approach_tree_east", Vector3(10.6, 0.0, 18.4), 5.6, 2.1, 280, "leaf_card", "leaf_card_light", "tree_bark", 64)
	# Paved approach with a central processional band.
	for z: float in [16.2, 17.4, 18.6, 19.8, 21.0, 22.2, 23.4, 24.6]:
		kit.detail_box(architecture, "approach_band", Vector3(0.0, 0.003, z),
			Vector3(1.6, 0.006, 0.24), "stone_limestone", Vector3.ZERO, false, false)


func _build_perimeter() -> void:
	# 2026-12-20：园区北界从 z=-15 推到 z=-23，给后园腾出 15.4 m 进深。
	# 外圈用较旧的粉墙材质，和内园新粉墙拉开一层。
	kit.wall_z("west_compound_wall", -15.0, -23.0, 15.0, 0.0, 3.3, 0.5, CH_PLASTER_WEATHERED, true)
	kit.wall_z("east_compound_wall", 15.0, -23.0, 15.0, 0.0, 3.3, 0.5, CH_PLASTER_WEATHERED, true)
	kit.wall_x("rear_compound_wall", -23.0, -15.0, 15.0, 0.0, 3.3, 0.5, CH_PLASTER_WEATHERED, true)
	kit.wall_x("front_wall_west", 15.0, -15.0, -6.5, 0.0, 3.0, 0.5, PLASTER, true)
	kit.wall_x("front_wall_east", 15.0, 6.5, 15.0, 0.0, 3.0, 0.5, PLASTER, true)
	# Dark plinth course and a continuous tile cap close the wall silhouette.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("compound_plinth", side * 14.82, -22.96, 14.96, 0.0, 0.48, 0.58, "stone_dark", false)
		kit.wall_z("compound_wall_cap", side * 15.0, -23.0, 15.0, 3.30, 0.16, 0.70, ROOF, false)
		kit.wall_z("compound_plinth_rear", side * 14.82, -22.96, -15.0, 0.0, 0.48, 0.58, "stone_dark", false)
	kit.wall_x("rear_wall_cap", -23.0, -15.0, 15.0, 3.30, 0.16, 0.70, ROOF, false)
	kit.wall_x("front_wall_cap_west", 15.0, -15.0, -6.5, 3.00, 0.14, 0.70, ROOF, false)
	kit.wall_x("front_wall_cap_east", 15.0, 6.5, 15.0, 3.00, 0.14, 0.70, ROOF, false)


func _build_gatehouse() -> void:
	# Two solid side chambers leave a 3.6 m passage; deep eaves frame the view
	# into the courtyard before it is revealed.
	for side: float in [-1.0, 1.0]:
		# 山门两侧不再是整面朱红巨箱，而是粉墙 + 青砖勒脚 + 宫墙红墙裙 +
		# 深木框格的江南门楼做法；朱红只留在柱、门扇与墙裙上。
		kit.box(architecture, "gate_side_chamber", Vector3(side * 4.25, 2.1, 14.0), Vector3(4.6, 4.2, 2.4), PLASTER, true)
		kit.box(architecture, "gate_chamber_base", Vector3(side * 4.25, 0.22, 14.0), Vector3(4.8, 0.44, 2.6), "stone_dark", false)
		kit.box(architecture, "gate_chamber_dado_front", Vector3(side * 4.25, 0.72, 15.215), Vector3(4.55, 1.10, 0.07), WALL_RED, false)
		kit.box(architecture, "gate_chamber_dado_inner", Vector3(side * 1.94, 0.72, 14.0), Vector3(0.07, 1.10, 2.2), WALL_RED, false)
		kit.box(architecture, "gate_side_beam", Vector3(side * 4.25, 4.05, 14.0), Vector3(4.8, 0.22, 2.5), TIMBER, false)
		for z: float in [13.0, 15.0]:
			kit.cylinder(architecture, "gate_column", Vector3(side * 1.9, 1.9, z), 0.22, 3.8, RED, false, Vector3.ZERO, true, 18)
		# 石鼓柱础: layered plinth, drum and collar under every gate column.
		_column_base(Vector3(side * 1.9, 0.0, 13.0), 0.24)
		_column_base(Vector3(side * 1.9, 0.0, 15.0), 0.24)
	# Lintel and bracket set.
	kit.box(architecture, "gate_lintel", Vector3(0.0, 3.75, 14.0), Vector3(4.2, 0.36, 0.42), TIMBER, false)
	kit.box(architecture, "gate_lintel_red", Vector3(0.0, 3.5, 14.0), Vector3(4.0, 0.18, 0.48), RED, false)
	for x in [-1.5, 0.0, 1.5]:
		kit.box(architecture, "gate_bracket", Vector3(x, 3.62, 14.0), Vector3(0.18, 0.42, 0.62), TIMBER, false)
	# 雀替 under the facade beam tie the posts into the timber frame.
	for side: float in [-1.0, 1.0]:
		_corner_brace(Vector3(side * 2.35, 0.0, 15.23), 0.0, 3.82, 1.0, TIMBER)
		_corner_brace(Vector3(side * 6.15, 0.0, 15.23), 0.0, 3.82, -1.0, TIMBER)
	kit.box(architecture, "gate_step", Vector3(0.0, 0.08, 15.6), Vector3(6.0, 0.16, 1.2), "stone_limestone", false)
	# Front doors are open, held against the side chambers. The stud grid is one
	# MultiMesh per leaf and each leaf keeps its hinge angle.
	for side: float in [-1.0, 1.0]:
		var leaf_yaw := side * 0.22
		kit.box(architecture, "gate_door_panel", Vector3(side * 2.85, 1.75, 13.12), Vector3(1.9, 3.35, 0.08), RED, false, Vector3(0.0, leaf_yaw, 0.0))
		kit.box(architecture, "gate_door_frame", Vector3(side * 2.85, 3.40, 13.12), Vector3(1.98, 0.12, 0.11), TIMBER, false, Vector3(0.0, leaf_yaw, 0.0))
		var stud_transforms: Array[Transform3D] = []
		var basis := Basis(Vector3.UP, leaf_yaw)
		var leaf_center := Vector3(side * 2.85, 1.75, 13.12)
		for row in range(5):
			for column in range(5):
				var local := Vector3(-0.70 + 0.35 * float(column), -1.05 + 0.52 * float(row), -0.055)
				stud_transforms.append(Transform3D(basis * Basis.from_scale(Vector3(1.0, 1.0, 0.45)), leaf_center + basis * local))
		var stud := SphereMesh.new()
		stud.radius = 0.042
		stud.height = 0.084
		stud.radial_segments = 8
		stud.rings = 4
		kit._detail_multimesh(architecture, "gate_door_stud", stud, BRONZE, stud_transforms, false)
		for offset: float in [-0.32, 0.32]:
			var knocker_group := Node3D.new()
			knocker_group.name = kit._unique_name("gate_door_knocker")
			knocker_group.position = leaf_center + basis * Vector3(offset, 0.22, -0.09)
			knocker_group.rotation.y = leaf_yaw
			architecture.add_child(knocker_group)
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.075
			torus.outer_radius = 0.105
			torus.rings = 20
			torus.ring_segments = 8
			ring.mesh = torus
			ring.material_override = kit.detail_material("brass_dark")
			ring.rotation.x = PI * 0.5
			knocker_group.add_child(ring)
			kit.detail_cylinder(knocker_group, "knocker_boss", Vector3(0.0, 0.115, 0.0),
				0.04, 0.055, 0.035, "brass_dark", Vector3(PI * 0.5, 0.0, 0.0), false, 10)
	# Gate roof.
	kit.ceiling_rect("gate_soffit", Rect2(-6.2, 12.8, 12.4, 2.5), 4.05, 0.16, "ceiling")
	# 山门主屋面：原来 12.4×4.9×1.55，屋盖甚至比 13.1 m 宽的山门还窄，
	# 墙高 4.2 m 只剩一层薄帽。改成 15.4×6.2×2.2 的凹曲翘檐顶，四面
	# 出檐约 1.15 m，并带戗脊、脊吻、封檐板和檐椽。
	_chinese_roof("gate_roof", Vector3(0.0, 4.25, 14.0), 15.4, 6.2, 2.2, 0.50, 0.0, 0.34)
	kit.box(architecture, "gate_roof_ridge", Vector3(0.0, 6.55, 14.0), Vector3(7.72, 0.22, 0.26), TIMBER, false)
	# Gate 9 note: roof_eave_tile_01 was test-seated on this overhang twice
	# (2 stretched 5.05 m segments, then six nominal 2.0 m segments). At close
	# range the clay-tile set reads as a cream tile course with exposed tile-end
	# discs, which breaks the dark slate roof language of this venue, so the
	# procedural eave cap is kept and only the ridge uses an authored hero.
	# 抱鼓石: carved drum stones flank the gate beside the lions.
	# Gate 9 final pass: the pair of crude 抱鼓石 drum stones was removed from the
	# gate forecourt (stacked-primitive decoration that read poorly at close
	# range). Their collision boxes were removed with them; nothing was added.
	for side: float in [-1.0, 1.0]:
		# Timber frame and a bronze medallion on the south face.
		for x: float in [side * 2.35, side * 6.15]:
			kit.box(architecture, "gate_face_post", Vector3(x, 2.25, 15.23), Vector3(0.16, 3.9, 0.12), TIMBER, false)
		kit.box(architecture, "gate_face_beam", Vector3(side * 4.25, 3.9, 15.23), Vector3(4.2, 0.18, 0.12), TIMBER, false)
		kit.box(architecture, "gate_face_beam", Vector3(side * 4.25, 0.85, 15.23), Vector3(4.2, 0.16, 0.12), TIMBER, false)
		# 两侧对称的冰裂纹圆漏窗：粉墙上各一扇，配朱红墙裙与深木框，
		# 东侧不再留空白大墙（标识锚点实际在前院围墙上，不占这面墙）。
		_round_lattice_window(Vector3(side * 4.25, 2.42, 15.32), 0.5, 0.0)
	# 新的闭合屋面已自带连续檐口和檐底，不再另加山门侧檐木板。


func _build_south_gate_and_vista() -> void:
	# 南牌楼：三间四柱三楼式，中央通行；背后不再封墙，直接借 chinese_garden HDRI
	# 的园林水院作远景。所有大面用本馆新贴图；瓦面靠 world triplanar 显示瓦垄。
	var gz := 25.0
	for side: float in [-1.0, 1.0]:
		# 两侧院墙与牌楼之间的粉墙接段 + 瓦顶 + 红墙裙。
		var lo := minf(side * 6.55, side * 9.4)
		var hi := maxf(side * 6.55, side * 9.4)
		var mid := (lo + hi) * 0.5
		kit.wall_x("south_gate_wing_wall", 25.22, lo, hi, 0.0, 2.85, 0.36, PLASTER, true)
		kit.box(architecture, "south_gate_wing_plinth", Vector3(mid, 0.21, 25.03), Vector3(hi - lo + 0.08, 0.42, 0.46), CH_BRICK, false)
		kit.box(architecture, "south_gate_wing_dado", Vector3(mid, 0.58, 25.03), Vector3(hi - lo, 1.12, 0.08), WALL_RED, false)
		kit.box(architecture, "south_gate_wing_cap", Vector3(mid, 2.94, 25.22), Vector3(hi - lo + 0.22, 0.16, 0.58), ROOF, false)
	# 四根朱漆柱：柱础青石，柱身带碰撞。
	for x: float in [-6.45, -2.35, 2.35, 6.45]:
		kit.cylinder(architecture, "south_gate_column", Vector3(x, 2.35, gz), 0.27, 4.70, RED, true)
		_column_base(Vector3(x, 0.0, gz), 0.29)
	# 2026-12-20：侧间改成完整木构槛窗——石栏上先落下槛，格扇落到下槛上，
	# 上沿顶住上槛，上槛与额枋之间加绦环板，两侧加抱框；四边全部收口，
	# 不再出现纸格扇悬空 17–42 cm 的缝隙。
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "south_gate_side_rail", Vector3(side * 4.40, 0.46, gz), Vector3(3.36, 0.92, 0.24), "stone_trim", true)
		kit.box(architecture, "south_gate_side_rail_cap", Vector3(side * 4.40, 0.94, gz), Vector3(3.46, 0.09, 0.32), TIMBER, false)
		kit.chamfer_box(architecture, "south_gate_bay_sill", Vector3(side * 4.40, 1.045, gz),
			Vector3(3.34, 0.11, 0.24), TIMBER, 0.012, false, Vector3.ZERO, false)
		# 格扇从下槛一直顶到 3.72 m 的上槛，上槛到 4.25 m 的额枋底之间再用
		# 绦环板封住；两侧抱框直接顶到额枋底，侧间不再留任何透天缝。
		kit.chamfer_box(architecture, "south_gate_bay_transom", Vector3(side * 4.40, 3.78, gz),
			Vector3(3.34, 0.12, 0.22), TIMBER, 0.012, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "south_gate_bay_frieze", Vector3(side * 4.40, 4.045, gz),
			Vector3(3.18, 0.41, 0.12), TIMBER, 0.012, false, Vector3.ZERO, false)
		for post_side: float in [-1.0, 1.0]:
			kit.chamfer_box(architecture, "south_gate_bay_post", Vector3(side * 4.40 + post_side * 1.66, 2.60, gz),
				Vector3(0.16, 3.36, 0.24), TIMBER, 0.012, false, Vector3.ZERO, false)
		_lattice_panel(Vector3(side * 4.40, 2.41, gz), 3.08, 2.62, 180.0, TIMBER)
	# 额枋、下枋与托木。
	kit.box(architecture, "south_gate_lintel", Vector3(0.0, 4.42, gz), Vector3(13.6, 0.34, 0.42), TIMBER, false)
	kit.box(architecture, "south_gate_lintel_red", Vector3(0.0, 4.15, gz), Vector3(13.0, 0.18, 0.48), RED, false)
	kit.box(architecture, "south_gate_lower_beam", Vector3(0.0, 3.50, gz), Vector3(5.25, 0.26, 0.36), TIMBER, false)
	for x: float in [-6.0, -4.4, -2.9, 0.0, 2.9, 4.4, 6.0]:
		kit.box(architecture, "south_gate_bracket", Vector3(x, 4.62, gz), Vector3(0.22, 0.36, 0.64), TIMBER, false)
	kit.box(architecture, "south_gate_soffit", Vector3(0.0, 4.04, gz), Vector3(12.7, 0.10, 2.55), TIMBER, false)
	# 屋面檐椽由 _chinese_roof 统一生成；旧的一排南牌楼横向椽条删除。
	# 三楼屋面：中央高、两侧低；ROOF 为带世界三平面的灰瓦。
	_chinese_roof("south_gate_roof_center", Vector3(0.0, 4.82, gz), 7.0, 3.3, 1.45, 0.46, 0.0, 0.26)
	kit.box(architecture, "south_gate_ridge_center", Vector3(0.0, 6.36, gz), Vector3(3.45, 0.17, 0.23), TIMBER, false)
	for side: float in [-1.0, 1.0]:
		_chinese_roof("south_gate_roof_side", Vector3(side * 4.42, 4.20, gz), 5.0, 3.0, 1.12, 0.44, 0.0, 0.20)
		kit.box(architecture, "south_gate_ridge_side", Vector3(side * 4.42, 5.41, gz), Vector3(2.22, 0.15, 0.21), TIMBER, false)
		kit.box(architecture, "south_gate_finial", Vector3(side * 6.85, 5.60, gz), Vector3(0.20, 0.36, 0.20), BRONZE, false)
	# 2026-12-20：中心木匾与「山水清音」文字（南牌楼正门门牌）已按要求删除，
	# 正门只保留门楼木构与屋面，不再放馆名/题字。
	# 檐下宫灯（可见灯体；局部暖光由灯光函数统一补）。
	_hanging_lantern_batch([Vector3(-1.55, 3.48, gz - 0.72), Vector3(1.55, 3.48, gz - 0.72)])
	# 牌楼外不再放石台/水面/栏杆：让 HDRI 园林的池岸、亭台和树林直接接在门槛外，
	# 这是“贴图取巧”的主体；只留一道石门槛遮住 3D 地面与全景下缘的接缝。
	kit.box(architecture, "south_gate_threshold", Vector3(0.0, 0.035, 25.62), Vector3(5.2, 0.07, 0.52), "stone_trim", false)


## 2026-12-20：南牌楼外远景整组重做 —— “小桥 · 流水 · 粉墙 · 塔影”概念长卷。
## 纯视觉装饰（无碰撞、无室内、无真实功能）：中轴正对门外不再放正面建筑，
## 视野正中是一条东西向的水面与一座微斜的石拱桥；过桥后石径向左弯入一段
## 带随墙门的粉墙黛瓦云墙，墙后露出一座水榭和一座重檐阁楼；右岸是沿水长廊、
## 两层临水楼与马头墙大屋；远处右后方立七层方塔，背后是三层远山与雾林。
## 近中景全部改用有贴图的 PBR 材质（白墙、青瓦、朱漆木、青石、青砖勒脚），
## 屋面用 _chinese_roof 的凹曲翘檐加真实瓦面，不再使用无贴图的平面色块。
const VISTA_POND_C := Vector2(-3.0, 41.6)
const VISTA_POND_RX := 41.0
const VISTA_POND_RZ := 5.0
const VISTA_WATER_Y := -0.26
const VISTA_TERRACE_Y := 0.06

func _build_distant_chinese_complex() -> void:
	_vista_build_water_and_lawn()
	_vista_build_terrace()
	_vista_arch_bridge(Vector3(-1.4, 0.0, 41.55), deg_to_rad(-6.0), 12.4, 3.4, 1.65, 3.4, 0.78)
	# 过桥后的石径：向左（世界 +X）弯入粉墙上的随墙门。
	_vista_path_strip([Vector2(-1.9, 47.4), Vector2(0.6, 48.3), Vector2(3.6, 49.3), Vector2(6.6, 50.4), Vector2(9.4, 51.6), Vector2(11.8, 52.6)], 2.0)
	# 左侧（+X）：粉墙云墙 + 随墙门 + 水榭 + 重檐阁 + 香樟竹丛
	_vista_cloud_wall()
	_vista_wall_gate("vista_wall_gate", Vector3(12.6, 0.0, 52.6), deg_to_rad(-49.0), 3.1)
	_vista_pavilion("vista_waterside_pavilion", Vector3(5.4, 0.0, 48.7), deg_to_rad(19.0), 5.2, 4.2, 3.25, 1.95, 0.34, 0.44, 1.55)
	_vista_tower(Vector3(17.8, 0.0, 59.8), deg_to_rad(27.0), 8.6, 8.0)
	# 右侧（-X）：沿水长廊 + 两层临水楼 + 马头墙大屋 + 近岸方亭
	_vista_corridor("vista_corridor", Vector3(-16.2, 0.0, 50.3), deg_to_rad(-5.0), 16.4, 2.8, 3.0, 1.15)
	_vista_house_two_storey("vista_house_a", Vector3(-12.6, 0.0, 57.0), deg_to_rad(-19.0), 10.4, 7.2, 3.5, 2.9, 2.7)
	_vista_matou_house("vista_house_b", Vector3(-25.8, 0.0, 58.6), deg_to_rad(-11.0), 8.8, 10.6, 5.0, 2.8)
	_vista_pavilion("vista_near_pavilion", Vector3(-10.6, 0.0, 35.6), deg_to_rad(17.0), 3.6, 3.6, 2.85, 1.65, 0.28, 0.16, 1.35)
	# 七层方塔（右后方，偏轴）
	_vista_pagoda(Vector3(-20.6, 0.0, 77.5), deg_to_rad(13.0), 7.6, 7)
	# 树木：近岸留数株垂柳，远岸墙后香樟与竹丛，最远处一排雾林。
	var trees := [
		[Vector3(8.8, 0.0, 34.9), 7.8, 2.9, 201, "willow", 300],
		[Vector3(16.5, 0.0, 35.2), 8.6, 3.2, 202, "willow", 320],
		[Vector3(-4.6, 0.0, 35.0), 8.0, 3.0, 203, "willow", 300],
		[Vector3(-17.4, 0.0, 34.8), 8.6, 3.3, 204, "willow", 320],
		[Vector3(20.6, 0.0, 52.0), 10.5, 4.4, 211, "camphor", 460],
		[Vector3(14.2, 0.0, 62.6), 11.6, 4.8, 212, "camphor", 460],
		[Vector3(6.8, 0.0, 58.2), 8.8, 3.5, 213, "camphor", 360],
		[Vector3(-6.6, 0.0, 61.8), 9.6, 3.9, 214, "camphor", 380],
		[Vector3(-19.4, 0.0, 65.0), 11.2, 4.6, 215, "camphor", 420],
		[Vector3(-31.5, 0.0, 63.0), 10.4, 4.2, 216, "camphor", 360],
		[Vector3(-35.0, 0.0, 52.0), 9.0, 3.6, 217, "camphor", 320],
		[Vector3(34.0, 0.0, 48.0), 9.4, 3.8, 218, "camphor", 320],
	]
	var vista_native_height := {"tree_island_01": 5.03, "tree_island_02": 3.41, "tree_island_03": 2.62}
	for spec: Array in trees:
		# 2026-12-20 资产优化：远景香樟/垂柳叶卡树换成 Poly Haven 真实扫描树
		# （island_tree 系列原生 2.6–5.0 m，按旧树高折算缩放）。
		var hero_id := "tree_island_02" if String(spec[4]) == "willow" else ("tree_island_03" if int(spec[3]) % 2 == 0 else "tree_island_01")
		var vista_tree := add_hero_asset(hero_id, spec[0], float(int(spec[3]) * 37 % 360), {"name": "hero_vista_tree"})
		if vista_tree != null:
			vista_tree.scale = Vector3.ONE * (float(spec[1]) / float(vista_native_height.get(hero_id, 5.0)))
	# 最远雾林（真实扫描树压到 10.4–13 m，形成一片树影）
	var grove := [
		[Vector3(-37.0, 0.0, 74.0), 13.0, 5.2, 301], [Vector3(-28.0, 0.0, 78.0), 12.0, 4.8, 302],
		[Vector3(-10.0, 0.0, 74.5), 11.0, 4.4, 303], [Vector3(-1.5, 0.0, 78.5), 12.5, 5.0, 304],
		[Vector3(6.5, 0.0, 74.0), 10.8, 4.3, 305], [Vector3(15.0, 0.0, 76.0), 12.2, 4.9, 306],
		[Vector3(24.0, 0.0, 72.5), 10.6, 4.2, 307], [Vector3(33.0, 0.0, 72.0), 11.5, 4.6, 308],
		[Vector3(-44.0, 0.0, 68.0), 11.0, 4.5, 309], [Vector3(41.0, 0.0, 66.0), 10.4, 4.2, 310],
	]
	for spec: Array in grove:
		var grove_tree := add_hero_asset("tree_island_01", spec[0], float(int(spec[3]) * 53 % 360), {"name": "hero_vista_grove"})
		if grove_tree != null:
			grove_tree.scale = Vector3.ONE * (float(spec[1]) / 5.0)
	# 竹丛：墙后、屋旁、近岸点缀（grab3d CC0 竹林扫描，原生 6.87 m）
	var bamboo_spots: Array = [
		[Vector3(13.2, 0.0, 55.8), 0.64, 401], [Vector3(16.4, 0.0, 63.6), 0.70, 402],
		[Vector3(10.8, 0.0, 49.9), 0.55, 403], [Vector3(-21.8, 0.0, 53.2), 0.58, 404],
		[Vector3(-31.2, 0.0, 54.4), 0.64, 405], [Vector3(-6.6, 0.0, 53.2), 0.52, 406],
	]
	for spec: Array in bamboo_spots:
		var vista_bamboo := add_hero_asset("bamboo_grove_01", spec[0], float(int(spec[2]) * 41 % 360),
			{"name": "hero_vista_bamboo", "cast_shadow": false})
		if vista_bamboo != null:
			vista_bamboo.scale = Vector3.ONE * float(spec[1])
	# 三层远山
	_vista_hills()


func _vlocal(center: Vector3, yaw: float, local: Vector3) -> Vector3:
	return center + Basis(Vector3.UP, yaw) * local


func _vbox(node_name: String, center: Vector3, yaw: float, local: Vector3, size: Vector3, material_key: String, cast_shadow: bool = false) -> MeshInstance3D:
	return kit.box(architecture, node_name, _vlocal(center, yaw, local), size, material_key, false, Vector3(0.0, yaw, 0.0), cast_shadow)


func _vflat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, want: Vector3) -> void:
	var face := (b - a).cross(c - a)
	if face.dot(want) > 0.0:
		var tmp := b
		b = c
		c = tmp
	st.set_normal(want)
	st.add_vertex(a)
	st.set_normal(want)
	st.add_vertex(b)
	st.set_normal(want)
	st.add_vertex(c)


func _vflat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, want: Vector3) -> void:
	_vflat_tri(st, a, b, c, want)
	_vflat_tri(st, a, c, d, want)


func _vista_pond_point(theta: float, scale: float = 1.0) -> Vector2:
	var rr := 1.0 + 0.10 * sin(3.0 * theta + 0.5) + 0.06 * sin(5.0 * theta + 1.7) + 0.04 * sin(2.0 * theta - 0.8)
	return VISTA_POND_C + Vector2(cos(theta) * VISTA_POND_RX, sin(theta) * VISTA_POND_RZ) * rr * scale


func _vista_ray_to_rect(c: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var tx := 1.0e9
	var tz := 1.0e9
	if dir.x > 0.00001:
		tx = (rect.end.x - c.x) / dir.x
	elif dir.x < -0.00001:
		tx = (rect.position.x - c.x) / dir.x
	if dir.y > 0.00001:
		tz = (rect.end.y - c.y) / dir.y
	elif dir.y < -0.00001:
		tz = (rect.position.y - c.y) / dir.y
	return c + dir * minf(tx, tz)


func _vista_build_water_and_lawn() -> void:
	var segs := 96
	# --- 水面：湖面多边形 + 石驳岸（内壁 + 压顶石缘） ---
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(VISTA_POND_C.x, VISTA_WATER_Y, VISTA_POND_C.y)
	for i in range(segs):
		var p0 := _vista_pond_point(TAU * float(i) / float(segs))
		var p1 := _vista_pond_point(TAU * float(i + 1) / float(segs))
		_vflat_tri(st, mid, Vector3(p0.x, VISTA_WATER_Y, p0.y), Vector3(p1.x, VISTA_WATER_Y, p1.y), Vector3.UP)
	var water := MeshInstance3D.new()
	water.name = "vista_water"
	water.mesh = st.commit()
	water.material_override = materials["vista_water"]
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(water)
	var bank_st := SurfaceTool.new()
	bank_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lip_st := SurfaceTool.new()
	lip_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var p0 := _vista_pond_point(TAU * float(i) / float(segs))
		var p1 := _vista_pond_point(TAU * float(i + 1) / float(segs))
		var q0 := _vista_pond_point(TAU * float(i) / float(segs), 1.035)
		var q1 := _vista_pond_point(TAU * float(i + 1) / float(segs), 1.035)
		var n0 := Vector3(VISTA_POND_C.x - p0.x, 0.0, VISTA_POND_C.y - p0.y).normalized()
		var n1 := Vector3(VISTA_POND_C.x - p1.x, 0.0, VISTA_POND_C.y - p1.y).normalized()
		var na := (n0 + n1).normalized()
		_vflat_quad(bank_st, Vector3(p0.x, 0.03, p0.y), Vector3(p1.x, 0.03, p1.y),
			Vector3(p1.x, -0.75, p1.y), Vector3(p0.x, -0.75, p0.y), na)
		_vflat_quad(lip_st, Vector3(p0.x, 0.015, p0.y), Vector3(p1.x, 0.015, p1.y),
			Vector3(q1.x, 0.015, q1.y), Vector3(q0.x, 0.015, q0.y), Vector3.UP)
	var bank := MeshInstance3D.new()
	bank.name = "vista_lake_bank"
	bank.mesh = bank_st.commit()
	bank.material_override = materials["stone_base"]
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(bank)
	var lip := MeshInstance3D.new()
	lip.name = "vista_lake_lip"
	lip.mesh = lip_st.commit()
	lip.material_override = materials["stone_trim"]
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(lip)
	# --- 草地：从驳岸外缘铺到矩形边界的环形草坡 ---
	var lawn_st := SurfaceTool.new()
	lawn_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_rect := Rect2(-96.0, 25.4, 192.0, 112.0)
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := _vista_pond_point(a0, 1.035)
		var p1 := _vista_pond_point(a1, 1.035)
		var d0 := (p0 - VISTA_POND_C).normalized()
		var d1 := (p1 - VISTA_POND_C).normalized()
		var o0 := _vista_ray_to_rect(VISTA_POND_C, d0, outer_rect)
		var o1 := _vista_ray_to_rect(VISTA_POND_C, d1, outer_rect)
		var y := 0.0
		_vflat_quad(lawn_st, Vector3(p0.x, y, p0.y), Vector3(o0.x, y, o0.y),
			Vector3(o1.x, y, o1.y), Vector3(p1.x, y, p1.y), Vector3.UP)
	var lawn := MeshInstance3D.new()
	lawn.name = "vista_lawn"
	lawn.mesh = lawn_st.commit()
	lawn.material_override = materials["vista_lawn"]
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(lawn)


func _vista_build_terrace() -> void:
	# 南牌楼外平台：石铺、压边、湖边三级下水位（中轴略偏左，对应桥头）。
	# 2026-12-20：走出南牌楼=离馆的落地点。平台此前仅作远景视觉（无碰撞），
	# 玩家越线前会先踩空下坠；补上碰撞后门外 1.2 m 判定段为实地（顶面 0.06）。
	kit.floor_rect("vista_terrace", Rect2(-14.0, 25.85, 28.0, 8.25), VISTA_TERRACE_Y, 0.30, CH_FLOOR_FAN, true)
	kit.box(architecture, "vista_terrace_edge", Vector3(0.0, VISTA_TERRACE_Y - 0.056, 34.14),
		Vector3(28.1, 0.12, 0.28), "stone_dark", false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "vista_terrace_side", Vector3(side * 14.04, VISTA_TERRACE_Y - 0.056, 30.0),
			Vector3(0.28, 0.12, 8.3), "stone_dark", false, Vector3.ZERO, false)
	# 石桥头前的三级石阶，从平台 0.06 落到草地 0.0 再到驳岸。
	for i in range(3):
		var step_y := VISTA_TERRACE_Y - 0.025 * float(i + 1)
		kit.box(architecture, "vista_terrace_step", Vector3(-1.6, step_y - 0.045, 34.32 + float(i) * 0.30),
			Vector3(4.2, 0.09, 0.34), "stone_limestone", false, Vector3.ZERO, false)


func _vista_path_strip(points: Array, width: float) -> void:
	# 过桥石径：把折线各段铺成浅石条（顶面 0.035）。
	for i in range(points.size() - 1):
		var p0: Vector2 = points[i]
		var p1: Vector2 = points[i + 1]
		var d := p1 - p0
		var length := d.length()
		if length < 0.2:
			continue
		var mid := (p0 + p1) * 0.5
		var yaw := atan2(-d.y, d.x)
		kit.chamfer_box(architecture, "vista_path", Vector3(mid.x, 0.015, mid.y),
			Vector3(length + 0.35, 0.07, width), CH_GARDEN_PAVERS, 0.012, false, Vector3(0.0, yaw, 0.0), false)
	# 每段折点放一块方石收口
	for i in range(1, points.size() - 1):
		var p: Vector2 = points[i]
		kit.chamfer_box(architecture, "vista_path_joint", Vector3(p.x, 0.02, p.y),
			Vector3(width * 0.92, 0.08, width * 0.92), "stone_base", 0.02, false, Vector3.ZERO, false)


func _vista_roof(node_name: String, center: Vector3, yaw: float, width: float, depth: float, height: float, ridge_ratio: float, eave_lift: float) -> void:
	_chinese_roof(node_name, center, width, depth, height, ridge_ratio, yaw, eave_lift, false, "vista_roof")
	var ridge_len := width * clampf(ridge_ratio, 0.12, 0.88) + 0.4
	var basis := Basis(Vector3.UP, yaw)
	kit.box(architecture, node_name + "_ridge", center + basis * Vector3(0.0, height + 0.10, 0.0),
		Vector3(ridge_len, 0.30, 0.32), "vista_roof", false, Vector3(0.0, yaw, 0.0), false)
	for sx: float in [-1.0, 1.0]:
		kit.box(architecture, node_name + "_ridge_end",
			center + basis * Vector3(sx * (ridge_len * 0.5 - 0.12), height + 0.36, 0.0),
			Vector3(0.32, 0.48, 0.36), "vista_roof", false, Vector3(0.0, yaw, 0.0), false)


func _vista_window(node_name: String, center: Vector3, yaw: float, local_pos: Vector3, width: float, height: float) -> void:
	_vbox(node_name + "_frame", center, yaw, local_pos, Vector3(width + 0.22, height + 0.22, 0.12), TIMBER)
	_vbox(node_name + "_pane", center, yaw, local_pos + Vector3(0.0, 0.0, -0.075), Vector3(width, height, 0.04), "vista_window")
	for i in range(2):
		var bx := (float(i) - 0.5) * width * 0.5
		_vbox(node_name + "_bar_v", center, yaw, local_pos + Vector3(bx, 0.0, -0.10), Vector3(0.055, height, 0.04), TIMBER)
	for j in range(2):
		var by := (float(j) - 0.5) * height * 0.5
		_vbox(node_name + "_bar_h", center, yaw, local_pos + Vector3(0.0, by, -0.10), Vector3(width, 0.055, 0.04), TIMBER)


func _vista_door(node_name: String, center: Vector3, yaw: float, local_pos: Vector3, width: float, height: float) -> void:
	_vbox(node_name + "_frame", center, yaw, local_pos, Vector3(width + 0.3, height + 0.2, 0.14), TIMBER)
	_vbox(node_name + "_leaf", center, yaw, local_pos + Vector3(0.0, 0.0, -0.085), Vector3(width, height, 0.05), "vista_dark")
	_vbox(node_name + "_lintel", center, yaw, local_pos + Vector3(0.0, height * 0.5 + 0.22, -0.16), Vector3(width + 0.9, 0.16, 0.16), "vista_roof")


func _vista_arch_bridge(center: Vector3, yaw: float, length: float, width: float, rise: float, arch_half: float, arch_rise: float) -> void:
	var half := length * 0.5
	var hw := width * 0.5
	var segs := 22
	var base_y := 0.10
	var deck_thick := 0.26
	var spring_y := -0.18
	var water_bottom := -0.80
	var basis := Basis(Vector3.UP, yaw)
	var top_st := SurfaceTool.new()
	top_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone_st := SurfaceTool.new()
	stone_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_st := SurfaceTool.new()
	ring_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var z0 := lerpf(-half, half, float(i) / float(segs))
		var z1 := lerpf(-half, half, float(i + 1) / float(segs))
		var y0 := base_y + rise * cos(clampf(z0 / half, -1.0, 1.0) * PI * 0.5)
		var y1 := base_y + rise * cos(clampf(z1 / half, -1.0, 1.0) * PI * 0.5)
		var up := basis * Vector3.UP
		var top0 := center + basis * Vector3(-hw, y0, z0)
		var top1 := center + basis * Vector3(hw, y0, z0)
		var top2 := center + basis * Vector3(hw, y1, z1)
		var top3 := center + basis * Vector3(-hw, y1, z1)
		_vflat_quad(top_st, top0, top1, top2, top3, up)
		var bot0 := top0 - up * deck_thick
		var bot1 := top1 - up * deck_thick
		var bot2 := top2 - up * deck_thick
		var bot3 := top3 - up * deck_thick
		_vflat_quad(top_st, bot0, bot1, bot2, bot3, -up)
		var side_n_l := basis * Vector3(-1.0, 0.0, 0.0)
		var side_n_r := basis * Vector3(1.0, 0.0, 0.0)
		_vflat_quad(top_st, bot0, top0, top3, bot3, side_n_l)
		_vflat_quad(top_st, bot1, bot2, top2, top1, side_n_r)
		# 两侧拱肩墙：从桥面底到拱洞曲线 / 水底。
		var b0 := _vista_bridge_bottom(z0, arch_half, spring_y, arch_rise, water_bottom)
		var b1 := _vista_bridge_bottom(z1, arch_half, spring_y, arch_rise, water_bottom)
		for sx: float in [-1.0, 1.0]:
			var n := basis * Vector3(sx, 0.0, 0.0)
			var e0 := center + basis * Vector3(sx * hw, y0 - deck_thick, z0)
			var e1 := center + basis * Vector3(sx * hw, y1 - deck_thick, z1)
			var w0 := center + basis * Vector3(sx * hw, b0, z0)
			var w1 := center + basis * Vector3(sx * hw, b1, z1)
			_vflat_quad(stone_st, e0, e1, w1, w0, n)
			# 拱券石：沿拱洞曲线外扩 0.28 m 的浅石带，略凸出墙面。
			var r0 := _vista_bridge_bottom(z0, arch_half, spring_y, arch_rise, water_bottom)
			var r1 := _vista_bridge_bottom(z1, arch_half, spring_y, arch_rise, water_bottom)
			if absf(z0) < arch_half + 0.01 and absf(z1) < arch_half + 0.01:
				var q0 := center + basis * Vector3(sx * (hw + 0.035), r0, z0)
				var q1 := center + basis * Vector3(sx * (hw + 0.035), r1, z1)
				var q2 := center + basis * Vector3(sx * (hw + 0.035), r1 + 0.28, z1)
				var q3 := center + basis * Vector3(sx * (hw + 0.035), r0 + 0.28, z0)
				_vflat_quad(ring_st, q0, q1, q2, q3, n)
	for spec in [[top_st, "stone_limestone"], [stone_st, "stone_base"], [ring_st, "stone_limestone"]]:
		var st: SurfaceTool = spec[0]
		var mi := MeshInstance3D.new()
		mi.name = kit._unique_name("vista_bridge_surface")
		mi.mesh = st.commit()
		mi.material_override = materials[String(spec[1])]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		architecture.add_child(mi)
	# 石栏杆：望柱 + 上下横栏。
	var posts := 11
	for sx: float in [-1.0, 1.0]:
		var px := sx * (hw - 0.10)
		var prev_top := Vector3.ZERO
		var prev_mid := Vector3.ZERO
		var has_prev := false
		for i in range(posts):
			var z := lerpf(-half + 0.22, half - 0.22, float(i) / float(posts - 1))
			var y := base_y + rise * cos(clampf(z / half, -1.0, 1.0) * PI * 0.5)
			var post_base := center + basis * Vector3(px, y, z)
			var post_mid := post_base + basis * Vector3(0.0, 0.46, 0.0)
			kit.box(architecture, "vista_bridge_post", post_mid, Vector3(0.16, 0.92, 0.16), "stone_limestone", false, Vector3(0.0, yaw, 0.0), false)
			kit.box(architecture, "vista_bridge_post_cap", post_mid + basis * Vector3(0.0, 0.50, 0.0), Vector3(0.23, 0.08, 0.23), "stone_limestone", false, Vector3(0.0, yaw, 0.0), false)
			var rail_top := post_base + basis * Vector3(0.0, 0.78, 0.0)
			var rail_mid := post_base + basis * Vector3(0.0, 0.40, 0.0)
			if has_prev:
				kit.beam_between("vista_bridge_rail", prev_top, rail_top, 0.09, "stone_limestone", false, 0.08)
				kit.beam_between("vista_bridge_rail", prev_mid, rail_mid, 0.06, "stone_limestone", false, 0.06)
			prev_top = rail_top
			prev_mid = rail_mid
			has_prev = true


func _vista_bridge_bottom(z: float, arch_half: float, spring_y: float, arch_rise: float, bottom_y: float) -> float:
	if absf(z) < arch_half:
		var k := sqrt(maxf(0.0, 1.0 - (z / arch_half) * (z / arch_half)))
		return spring_y + arch_rise * k
	return bottom_y


func _vista_wall_segment(p0: Vector2, p1: Vector2, height: float = 3.1, thickness: float = 0.46) -> void:
	var d := p1 - p0
	var length := d.length()
	if length < 0.3:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(-d.y, d.x)
	var center := Vector3(mid.x, 0.0, mid.y)
	_vbox("vista_wall", center, yaw, Vector3(0.0, height * 0.5, 0.0), Vector3(length + 0.35, height, thickness), "vista_plaster")
	_vbox("vista_wall_plinth", center, yaw, Vector3(0.0, 0.19, 0.0), Vector3(length + 0.35, 0.38, thickness + 0.07), "ch_qingbrick")
	_vbox("vista_wall_plinth_line", center, yaw, Vector3(0.0, 0.395, 0.0), Vector3(length + 0.35, 0.05, thickness + 0.11), "ch_qingshi")
	_vbox("vista_wall_cap", center, yaw, Vector3(0.0, height + 0.08, 0.0), Vector3(length + 0.55, 0.16, thickness + 0.64), "vista_roof")
	_vbox("vista_wall_cap_ridge", center, yaw, Vector3(0.0, height + 0.25, 0.0), Vector3(length + 0.62, 0.20, 0.28), "vista_roof")


func _vista_cloud_wall() -> void:
	# 左岸粉墙：从近处斜向远处，在随墙门处断开；高度 3.1 m，青砖勒脚 + 瓦压顶。
	var pts_near: Array = [Vector2(31.0, 47.4), Vector2(24.0, 48.6), Vector2(18.2, 50.0), Vector2(14.9, 51.1)]
	for i in range(pts_near.size() - 1):
		_vista_wall_segment(pts_near[i], pts_near[i + 1])
	var pts_far: Array = [Vector2(10.2, 54.5), Vector2(11.6, 59.0), Vector2(10.6, 63.5), Vector2(14.0, 68.5), Vector2(22.0, 72.0)]
	for i in range(pts_far.size() - 1):
		_vista_wall_segment(pts_far[i], pts_far[i + 1])


func _vista_wall_gate(node_name: String, center: Vector3, yaw: float, wall_h: float) -> void:
	# 随墙门（砖细门楼）：两侧门垛 + 上方墙 + 小瓦顶 + 深色门洞 + 两扇半开朱门。
	var open_w := 2.0
	var open_h := 2.42
	for sx: float in [-1.0, 1.0]:
		_vbox(node_name + "_jamb", center, yaw, Vector3(sx * (open_w * 0.5 + 0.42), wall_h * 0.5, 0.0),
			Vector3(0.84, wall_h, 0.54), "vista_plaster")
		_vbox(node_name + "_jamb_plinth", center, yaw, Vector3(sx * (open_w * 0.5 + 0.42), 0.19, 0.0),
			Vector3(0.90, 0.38, 0.60), "ch_qingbrick")
		_vbox(node_name + "_jamb_line", center, yaw, Vector3(sx * (open_w * 0.5 + 0.42), 0.395, 0.0),
			Vector3(0.94, 0.05, 0.64), "ch_qingshi")
	_vbox(node_name + "_head", center, yaw, Vector3(0.0, open_h + (wall_h - open_h) * 0.5, 0.0),
		Vector3(open_w + 0.06, wall_h - open_h, 0.52), "vista_plaster")
	_vbox(node_name + "_lintel", center, yaw, Vector3(0.0, open_h + 0.10, -0.31),
		Vector3(open_w + 1.1, 0.18, 0.14), TIMBER)
	_vbox(node_name + "_lintel_red", center, yaw, Vector3(0.0, open_h - 0.05, -0.30),
		Vector3(open_w + 0.8, 0.10, 0.10), "vista_red")
	_vista_roof(node_name + "_roof", _vlocal(center, yaw, Vector3(0.0, wall_h - 0.02, 0.0)), yaw, 3.95, 1.85, 0.66, 0.70, 0.30)
	_vbox(node_name + "_dark", center, yaw, Vector3(0.0, open_h * 0.5, 0.20), Vector3(open_w - 0.02, open_h, 0.08), "vista_dark")
	for sx: float in [-1.0, 1.0]:
		var leaf_yaw := yaw + sx * 1.05
		kit.box(architecture, node_name + "_door_leaf",
			_vlocal(center, yaw, Vector3(sx * (open_w * 0.5 - 0.16), open_h * 0.5 - 0.02, 0.02)),
			Vector3(0.56, open_h - 0.10, 0.06), "vista_red", false, Vector3(0.0, leaf_yaw, 0.0), false)
		_vbox(node_name + "_lantern", center, yaw, Vector3(sx * 0.78, wall_h - 0.42, -0.42), Vector3(0.16, 0.24, 0.16), "vista_window")


func _vista_pavilion(node_name: String, center: Vector3, yaw: float, width: float, depth: float, col_h: float, roof_h: float,
		floor_h: float = 0.30, ridge_ratio: float = 0.40, overhang: float = 1.5) -> void:
	# 石台基（向下包到水下，作水榭也稳）
	_vbox(node_name + "_platform", center, yaw, Vector3(0.0, floor_h * 0.5 - 0.28, 0.0),
		Vector3(width + 1.9, floor_h + 0.56, depth + 1.7), "stone_base")
	_vbox(node_name + "_platform_cap", center, yaw, Vector3(0.0, floor_h + 0.03, 0.0),
		Vector3(width + 2.05, 0.08, depth + 1.85), "stone_limestone")
	# 檐柱（四角 + 长边中柱）
	var col_positions: Array = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			col_positions.append(Vector2(sx * width * 0.5, sz * depth * 0.5))
	if width >= 4.6:
		for sz: float in [-1.0, 1.0]:
			col_positions.append(Vector2(0.0, sz * depth * 0.5))
	if depth >= 4.6:
		for sx: float in [-1.0, 1.0]:
			col_positions.append(Vector2(sx * width * 0.5, 0.0))
	for c: Vector2 in col_positions:
		var wpos := _vlocal(center, yaw, Vector3(c.x, floor_h + col_h * 0.5, c.y))
		kit.cylinder(architecture, node_name + "_col", wpos, 0.15, col_h, RED, false, Vector3.ZERO, false, 12)
		kit.cylinder(architecture, node_name + "_col_base", _vlocal(center, yaw, Vector3(c.x, floor_h + 0.06, c.y)),
			0.20, 0.12, "stone_trim", false, Vector3.ZERO, false, 12)
	# 额枋
	for sz: float in [-1.0, 1.0]:
		_vbox(node_name + "_lintel", center, yaw, Vector3(0.0, floor_h + col_h - 0.14, sz * depth * 0.5),
			Vector3(width + 0.55, 0.24, 0.22), TIMBER)
	for sx: float in [-1.0, 1.0]:
		_vbox(node_name + "_lintel", center, yaw, Vector3(sx * width * 0.5, floor_h + col_h - 0.14, 0.0),
			Vector3(0.22, 0.24, depth + 0.55), TIMBER)
	# 三面坐槛（临水正面敞开）
	var rail_y := floor_h + 0.55
	for sz: float in [-1.0, 1.0]:
		_vbox(node_name + "_rail", center, yaw, Vector3(0.0, rail_y, sz * depth * 0.5),
			Vector3(width, 0.07, 0.07), TIMBER)
		_vbox(node_name + "_rail_low", center, yaw, Vector3(0.0, floor_h + 0.26, sz * depth * 0.5),
			Vector3(width, 0.05, 0.05), TIMBER)
	for sx: float in [-1.0, 1.0]:
		_vbox(node_name + "_rail", center, yaw, Vector3(sx * width * 0.5, rail_y, 0.0),
			Vector3(0.07, 0.07, depth), TIMBER)
		_vbox(node_name + "_rail_low", center, yaw, Vector3(sx * width * 0.5, floor_h + 0.26, 0.0),
			Vector3(0.05, 0.05, depth), TIMBER)
	# 屋顶 + 檐下暖灯
	_vista_roof(node_name + "_roof", _vlocal(center, yaw, Vector3(0.0, floor_h + col_h, 0.0)), yaw,
		width + overhang * 2.0, depth + overhang * 2.0, roof_h, ridge_ratio, 0.55)
	_vbox(node_name + "_lamp", center, yaw, Vector3(0.0, floor_h + col_h - 0.42, 0.0), Vector3(0.30, 0.38, 0.30), "vista_window")


func _vista_tower(center: Vector3, yaw: float, width: float, depth: float) -> void:
	# 重檐阁楼：一层石台 + 白墙朱柱 + 裙檐，二层收分 + 歇山瓦顶 + 檐下暖窗。
	var node := "vista_tower"
	_vbox(node + "_platform", center, yaw, Vector3(0.0, 0.30, 0.0), Vector3(width + 3.0, 0.60, depth + 3.0), "stone_base")
	_vbox(node + "_platform_cap", center, yaw, Vector3(0.0, 0.63, 0.0), Vector3(width + 3.2, 0.08, depth + 3.2), "stone_limestone")
	var f1_h := 4.4
	var y0 := 0.64
	_vbox(node + "_f1", center, yaw, Vector3(0.0, y0 + f1_h * 0.5, 0.0), Vector3(width, f1_h, depth), "vista_plaster")
	# 一层前廊柱与暖窗
	var bay := 4
	for i in range(bay + 1):
		var cx := lerpf(-width * 0.5, width * 0.5, float(i) / float(bay))
		kit.cylinder(architecture, node + "_col1", _vlocal(center, yaw, Vector3(cx, y0 + f1_h * 0.5, -depth * 0.5 - 0.62)),
			0.17, f1_h, RED, false, Vector3.ZERO, false, 12)
		kit.cylinder(architecture, node + "_col1_base", _vlocal(center, yaw, Vector3(cx, y0 + 0.07, -depth * 0.5 - 0.62)),
			0.23, 0.14, "stone_trim", false, Vector3.ZERO, false, 12)
	_vbox(node + "_porch_beam", center, yaw, Vector3(0.0, y0 + f1_h - 0.16, -depth * 0.5 - 0.62),
		Vector3(width + 0.6, 0.28, 0.24), TIMBER)
	_vbox(node + "_porch_floor", center, yaw, Vector3(0.0, y0 - 0.06, -depth * 0.5 - 0.34),
		Vector3(width + 0.3, 0.16, 1.15), "stone_limestone")
	for i in range(3):
		var wx := (float(i) - 1.0) * width * 0.28
		_vista_window(node + "_win1", center, yaw, Vector3(wx, y0 + f1_h * 0.52, -depth * 0.5 - 0.05), width * 0.15, f1_h * 0.36)
	# 一层裙檐
	var up_w := width * 0.74
	var up_d := depth * 0.72
	var skirt_h := 1.75
	_far_skirt_roof(node + "_skirt", _vlocal(center, yaw, Vector3(0.0, y0 + f1_h, 0.0)), width + 3.4, depth + 3.4, up_w, up_d, skirt_h, 0.46, "vista_roof")
	# 二层
	var f2_h := 3.1
	var y2 := y0 + f1_h + skirt_h * 0.35
	_vbox(node + "_f2", center, yaw, Vector3(0.0, y2 + f2_h * 0.5, 0.0), Vector3(up_w, f2_h, up_d), "vista_plaster")
	_vbox(node + "_f2_band", center, yaw, Vector3(0.0, y2 + f2_h - 0.20, 0.0), Vector3(up_w + 0.14, 0.32, up_d + 0.14), TIMBER)
	for i in range(2):
		var wx2 := (float(i) - 0.5) * up_w * 0.46
		_vista_window(node + "_win2", center, yaw, Vector3(wx2, y2 + f2_h * 0.52, -up_d * 0.5 - 0.05), up_w * 0.22, f2_h * 0.40)
	_vista_roof(node + "_roof", _vlocal(center, yaw, Vector3(0.0, y2 + f2_h, 0.0)), yaw, up_w + 4.4, up_d + 4.2, 2.45, 0.44, 0.58)
	_vbox(node + "_lamp", center, yaw, Vector3(0.0, y0 + f1_h - 0.42, -depth * 0.5 - 0.30), Vector3(0.28, 0.34, 0.28), "vista_window")


func _vista_house_two_storey(node: String, center: Vector3, yaw: float, width: float, depth: float, f1_h: float, f2_h: float, roof_h: float) -> void:
	_vbox(node + "_plinth", center, yaw, Vector3(0.0, 0.28, 0.0), Vector3(width + 1.0, 0.56, depth + 1.0), "stone_base")
	var y0 := 0.54
	_vbox(node + "_f1", center, yaw, Vector3(0.0, y0 + f1_h * 0.5, 0.0), Vector3(width, f1_h, depth), "vista_plaster")
	# 前廊：柱、廊板、额枋
	var cols := 5
	for i in range(cols):
		var cx := lerpf(-width * 0.5 + 0.35, width * 0.5 - 0.35, float(i) / float(cols - 1))
		kit.cylinder(architecture, node + "_col", _vlocal(center, yaw, Vector3(cx, y0 + f1_h * 0.5, -depth * 0.5 - 0.66)),
			0.15, f1_h, RED, false, Vector3.ZERO, false, 12)
		kit.cylinder(architecture, node + "_col_base", _vlocal(center, yaw, Vector3(cx, y0 + 0.06, -depth * 0.5 - 0.66)),
			0.20, 0.12, "stone_trim", false, Vector3.ZERO, false, 12)
	_vbox(node + "_porch_floor", center, yaw, Vector3(0.0, y0 - 0.07, -depth * 0.5 - 0.36), Vector3(width + 0.35, 0.16, 1.25), "stone_limestone")
	_vbox(node + "_porch_beam", center, yaw, Vector3(0.0, y0 + f1_h - 0.15, -depth * 0.5 - 0.66), Vector3(width + 0.5, 0.28, 0.24), TIMBER)
	for i in range(3):
		var wx := (float(i) - 1.0) * width * 0.29
		_vista_window(node + "_win1", center, yaw, Vector3(wx, y0 + f1_h * 0.54, -depth * 0.5 - 0.04), width * 0.16, f1_h * 0.40)
		if i == 1:
			_vista_door(node + "_door", center, yaw, Vector3(0.0, y0 + f1_h * 0.36, -depth * 0.5 - 0.04), 1.15, 2.15)
	_vbox(node + "_belt", center, yaw, Vector3(0.0, y0 + f1_h - 0.02, 0.0), Vector3(width + 0.5, 0.24, depth + 0.5), TIMBER)
	# 两层之间的裙檐
	var w2 := width * 0.86
	var d2 := depth * 0.86
	_far_skirt_roof(node + "_skirt", _vlocal(center, yaw, Vector3(0.0, y0 + f1_h, 0.0)), width + 3.2, depth + 3.2, w2, d2, 1.30, 0.44, "vista_roof")
	var y2 := y0 + f1_h + 0.46
	_vbox(node + "_f2", center, yaw, Vector3(0.0, y2 + f2_h * 0.5, 0.0), Vector3(w2, f2_h, d2), "vista_plaster")
	_vbox(node + "_f2_band", center, yaw, Vector3(0.0, y2 + f2_h - 0.20, 0.0), Vector3(w2 + 0.14, 0.32, d2 + 0.14), TIMBER)
	for i in range(3):
		var wx2 := (float(i) - 1.0) * w2 * 0.29
		_vista_window(node + "_win2", center, yaw, Vector3(wx2, y2 + f2_h * 0.54, -d2 * 0.5 - 0.04), w2 * 0.17, f2_h * 0.44)
	_vista_roof(node + "_roof", _vlocal(center, yaw, Vector3(0.0, y2 + f2_h, 0.0)), yaw, w2 + 4.4, d2 + 4.2, roof_h, 0.44, 0.58)
	_vbox(node + "_lamp", center, yaw, Vector3(0.0, y0 + f1_h - 0.40, -depth * 0.5 - 0.20), Vector3(0.26, 0.32, 0.26), "vista_window")


func _vista_matou_house(node: String, center: Vector3, yaw: float, width: float, depth: float, wall_h: float, roof_h: float) -> void:
	# 马头墙大屋：歇山/硬山屋面两端起阶梯式山墙，白墙黛瓦压顶。
	_vbox(node + "_plinth", center, yaw, Vector3(0.0, 0.25, 0.0), Vector3(width + 0.9, 0.50, depth + 1.0), "stone_base")
	var y0 := 0.48
	_vbox(node + "_body", center, yaw, Vector3(0.0, y0 + wall_h * 0.5, 0.0), Vector3(width, wall_h, depth), "vista_plaster")
	_vbox(node + "_band", center, yaw, Vector3(0.0, y0 + wall_h - 0.16, 0.0), Vector3(width + 0.12, 0.26, depth + 0.12), TIMBER)
	var eave_y := y0 + wall_h
	_vista_roof(node + "_roof", _vlocal(center, yaw, Vector3(0.0, eave_y, 0.0)), yaw, width + 1.5, depth + 2.2, roof_h, 0.86, 0.34)
	# 两端马头墙（阶梯式山墙）
	var top_high := eave_y + roof_h * 0.96 + 0.30
	var top_mid := eave_y + roof_h * 0.62 + 0.22
	var top_low := eave_y + roof_h * 0.26 + 0.16
	var steps := [
		[-depth * 0.0, depth * 0.38, top_high],
		[-depth * 0.385, depth * 0.39, top_mid],
		[depth * 0.385, depth * 0.39, top_mid],
		[-depth * 0.79, depth * 0.40, top_low],
		[depth * 0.79, depth * 0.40, top_low],
	]
	for sx: float in [-1.0, 1.0]:
		var gx := sx * (width * 0.5 + 0.38)
		for step: Array in steps:
			var zc := float(step[0])
			var dz := float(step[1])
			var top := float(step[2])
			_vbox(node + "_gable", center, yaw, Vector3(gx, top * 0.5, zc), Vector3(0.46, top, dz), "vista_plaster")
			_vbox(node + "_gable_cap", center, yaw, Vector3(gx, top + 0.075, zc), Vector3(0.82, 0.15, dz + 0.20), "vista_roof")
			# 马头翘角
			for ez: float in [-1.0, 1.0]:
				_vbox(node + "_gable_hook", center, yaw, Vector3(gx, top + 0.22, zc + ez * (dz * 0.5 + 0.08)),
					Vector3(0.24, 0.30, 0.16), "vista_roof")
	# 前立面：门 + 两窗
	_vista_door(node + "_door", center, yaw, Vector3(0.0, y0 + 1.15, -depth * 0.5 - 0.05), 1.35, 2.25)
	for sx: float in [-1.0, 1.0]:
		_vista_window(node + "_win", center, yaw, Vector3(sx * width * 0.30, y0 + wall_h * 0.58, -depth * 0.5 - 0.05), width * 0.16, wall_h * 0.34)


func _vista_corridor(node: String, center: Vector3, yaw: float, length: float, depth: float, col_h: float, roof_h: float) -> void:
	# 沿水长廊：石平台 + 两排朱柱 + 木栏 + 长瓦顶 + 檐下暖灯。
	_vbox(node + "_platform", center, yaw, Vector3(0.0, 0.16, 0.0), Vector3(length + 1.6, 0.32, depth + 2.2), "stone_base")
	_vbox(node + "_platform_cap", center, yaw, Vector3(0.0, 0.35, 0.0), Vector3(length + 1.8, 0.07, depth + 2.4), "stone_limestone")
	var y0 := 0.38
	var bays := maxi(4, int(round(length / 2.6)))
	for i in range(bays + 1):
		var cx := lerpf(-length * 0.5, length * 0.5, float(i) / float(bays))
		for sz: float in [-1.0, 1.0]:
			kit.cylinder(architecture, node + "_col", _vlocal(center, yaw, Vector3(cx, y0 + col_h * 0.5, sz * depth * 0.5)),
				0.13, col_h, RED, false, Vector3.ZERO, false, 10)
			kit.cylinder(architecture, node + "_col_base", _vlocal(center, yaw, Vector3(cx, y0 + 0.06, sz * depth * 0.5)),
				0.18, 0.12, "stone_trim", false, Vector3.ZERO, false, 10)
		_vbox(node + "_tie", center, yaw, Vector3(cx, y0 + col_h - 0.14, 0.0), Vector3(0.16, 0.20, depth + 0.35), TIMBER)
	for sz: float in [-1.0, 1.0]:
		_vbox(node + "_beam", center, yaw, Vector3(0.0, y0 + col_h - 0.12, sz * depth * 0.5),
			Vector3(length + 0.7, 0.22, 0.20), TIMBER)
	# 背水一侧的坐栏与后墙半段（朝水一侧全开敞）
	var back_z := depth * 0.5
	_vbox(node + "_rail", center, yaw, Vector3(0.0, y0 + 0.58, back_z), Vector3(length, 0.08, 0.08), TIMBER)
	_vbox(node + "_rail_low", center, yaw, Vector3(0.0, y0 + 0.28, back_z), Vector3(length, 0.06, 0.06), TIMBER)
	# 檐下暖灯，隔一开间一盏
	for i in range(bays + 1):
		if i % 2 == 1:
			var cx := lerpf(-length * 0.5, length * 0.5, float(i) / float(bays))
			_vbox(node + "_lamp", center, yaw, Vector3(cx, y0 + col_h - 0.42, 0.0), Vector3(0.20, 0.28, 0.20), "vista_window")
	_vista_roof(node + "_roof", _vlocal(center, yaw, Vector3(0.0, y0 + col_h, 0.0)), yaw, length + 2.3, depth + 2.6, roof_h, 0.90, 0.36)


func _vista_pagoda(center: Vector3, yaw: float, base_w: float, levels: int) -> void:
	# 七层方塔：逐层收分白墙 + 朱红角柱 + 深色腰檐（用 _chinese_roof 近攒尖屋面），顶立相轮塔刹。
	var node := "vista_pagoda"
	var plat_w := base_w + 4.2
	_vbox(node + "_platform", center, yaw, Vector3(0.0, 0.7, 0.0), Vector3(plat_w, 1.4, plat_w), "stone_base")
	_vbox(node + "_platform_step", center, yaw, Vector3(0.0, 1.44, 0.0), Vector3(plat_w + 0.5, 0.14, plat_w + 0.5), "stone_limestone")
	var y := 1.5
	var w := base_w
	for i in range(levels):
		var h := 4.4 - 0.26 * float(i)
		var top_y := y + h
		_vbox(node + "_body", center, yaw, Vector3(0.0, y + h * 0.5, 0.0), Vector3(w, h, w), "vista_plaster")
		_vbox(node + "_band", center, yaw, Vector3(0.0, y + h * 0.86, 0.0), Vector3(w + 0.10, h * 0.15, w + 0.10), TIMBER)
		_vbox(node + "_band_red", center, yaw, Vector3(0.0, y + h * 0.72, 0.0), Vector3(w + 0.06, h * 0.08, w + 0.06), "vista_red")
		# 四角朱柱
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_vbox(node + "_corner", center, yaw, Vector3(sx * (w * 0.5 - 0.06), y + h * 0.45, sz * (w * 0.5 - 0.06)),
					Vector3(0.22, h * 0.90, 0.22), RED)
		# 四面窗洞（深色木格）
		var facing := [Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)]
		for f: Vector3 in facing:
			var off := Vector3(f.x * (w * 0.5 + 0.03), y + h * 0.50, f.z * (w * 0.5 + 0.03))
			var wsize := Vector3(0.09, h * 0.30, w * 0.26) if absf(f.x) > 0.5 else Vector3(w * 0.26, h * 0.30, 0.09)
			_vbox(node + "_window", center, yaw, off, wsize, "vista_dark")
			var warm_off := off + Vector3(f.x * 0.025, 0.0, f.z * 0.025)
			var warm_size := Vector3(0.05, h * 0.22, w * 0.18) if absf(f.x) > 0.5 else Vector3(w * 0.18, h * 0.22, 0.05)
			_vbox(node + "_window_glow", center, yaw, warm_off, warm_size, "vista_window")
		# 腰檐：方形攒尖式出檐（大出挑、翘角）
		var eave_w := w + 3.5
		_chinese_roof(node + "_eave", _vlocal(center, yaw, Vector3(0.0, top_y - 0.05, 0.0)),
			eave_w, eave_w, 1.30, 0.16, yaw, 0.60, false, "vista_roof")
		y = top_y + 0.82
		w *= 0.90
	# 塔刹：覆钵 + 相轮 + 宝珠
	_vbox(node + "_summit", center, yaw, Vector3(0.0, y + 0.10, 0.0), Vector3(w * 0.72, 0.9, w * 0.72), "vista_roof")
	var mast_y := y + 0.5
	kit.cylinder(architecture, node + "_mast", _vlocal(center, yaw, Vector3(0.0, mast_y + 2.6, 0.0)), 0.11, 5.2, "brass_dark", false, Vector3.ZERO, false, 10)
	for i in range(6):
		var ring_r := 0.62 - 0.065 * float(i)
		kit.cylinder(architecture, node + "_ring", _vlocal(center, yaw, Vector3(0.0, mast_y + 1.15 + 0.55 * float(i), 0.0)),
			ring_r, 0.07, "brass_dark", false, Vector3.ZERO, false, 12)
	kit.sphere(architecture, node + "_finial", _vlocal(center, yaw, Vector3(0.0, mast_y + 4.95, 0.0)), 0.22, "brass_dark")


func _vista_tree(node_name: String, base: Vector3, height: float, crown: float, seed: int, kind: String = "camphor", leaf_count: int = 420) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var lean_x := rng.randf_range(-0.035, 0.035)
	var lean_z := rng.randf_range(-0.035, 0.035)
	if kind == "willow":
		lean_x += 0.05
	var trunk_h := height * (0.60 if kind == "willow" else 0.54)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.bottom_radius = maxf(0.16, height * 0.028)
	trunk_mesh.top_radius = maxf(0.075, height * 0.011)
	trunk_mesh.height = trunk_h
	trunk_mesh.radial_segments = 9
	var trunk := MeshInstance3D.new()
	trunk.name = kit._unique_name(node_name + "_trunk")
	trunk.mesh = trunk_mesh
	trunk.material_override = materials["tree_bark"]
	trunk.position = base + Vector3(0.0, trunk_h * 0.5, 0.0)
	trunk.rotation = Vector3(lean_z, 0.0, -lean_x)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(trunk)
	var cluster_count := 7 if kind != "willow" else 5
	var centers: Array[Vector3] = []
	for i in range(cluster_count):
		var ang := TAU * float(i) / float(cluster_count) + rng.randf_range(-0.4, 0.4)
		var rad := crown * rng.randf_range(0.25, 0.72)
		var cy := height * rng.randf_range(0.68, 0.93)
		var c := base + Vector3(cos(ang) * rad - lean_x * trunk_h, cy, sin(ang) * rad - lean_z * trunk_h)
		centers.append(c)
		var start := base + Vector3(-lean_x * trunk_h * 0.75, trunk_h * rng.randf_range(0.74, 0.94), -lean_z * trunk_h * 0.75)
		kit.beam_between(node_name + "_branch", start, c, 0.11 if height < 10.0 else 0.15, "tree_bark", false)
	var dark_xf: Array[Transform3D] = []
	var light_xf: Array[Transform3D] = []
	var card_scale := clampf(crown * 0.105, 0.42, 0.72) * (1.0 if height < 10.0 else 1.12)
	for i in range(leaf_count):
		var c: Vector3 = centers[i % centers.size()]
		var local := Vector3(rng.randf_range(-1.0, 1.0) * crown * 0.42, rng.randf_range(-0.6, 0.6) * height * 0.13, rng.randf_range(-1.0, 1.0) * crown * 0.42)
		var pos := c + local
		var sc := rng.randf_range(0.62, 1.25) * card_scale
		var basis := Basis.from_euler(Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.8, 0.8))).scaled(Vector3(sc, sc, sc))
		var xf := Transform3D(basis, pos)
		if rng.randf() < 0.36:
			light_xf.append(xf)
		else:
			dark_xf.append(xf)
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.86, 1.0)
	if not dark_xf.is_empty():
		kit.multimesh(node_name + "_leaves_dark", leaf_mesh, "vista_leaf_dark", dark_xf, false)
	if not light_xf.is_empty():
		kit.multimesh(node_name + "_leaves", leaf_mesh, "vista_leaf", light_xf, false)
	if kind == "willow":
		# 垂柳：树冠外缘垂下一圈细长的叶串，走向水面。
		var strand_xf: Array[Transform3D] = []
		var strand_mesh := QuadMesh.new()
		strand_mesh.size = Vector2(0.32, 2.5)
		for k in range(28):
			var ang := TAU * float(k) / 28.0 + rng.randf_range(-0.12, 0.12)
			var rad := crown * rng.randf_range(0.62, 0.98)
			var top_y := height * rng.randf_range(0.70, 0.90)
			var pos := base + Vector3(cos(ang) * rad - lean_x * trunk_h, top_y - 1.05, sin(ang) * rad - lean_z * trunk_h)
			var sb := Basis(Vector3.UP, -ang + PI * 0.5) * Basis(Vector3.RIGHT, rng.randf_range(-0.14, 0.14))
			var ss := rng.randf_range(0.78, 1.25)
			strand_xf.append(Transform3D(sb.scaled(Vector3(ss, ss, ss)), pos))
		kit.multimesh(node_name + "_willow_strands", strand_mesh, "vista_leaf", strand_xf, false)


func _vista_bamboo(node_name: String, base: Vector3, count: int, height: float, spread: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var stalk_mesh := CylinderMesh.new()
	stalk_mesh.top_radius = 0.030
	stalk_mesh.bottom_radius = 0.052
	stalk_mesh.height = 1.0
	stalk_mesh.radial_segments = 5
	var stalk_xf: Array[Transform3D] = []
	var leaf_xf: Array[Transform3D] = []
	for s in range(count):
		var ang := rng.randf_range(0.0, TAU)
		var rad := spread * sqrt(rng.randf())
		var b := base + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var h := height * rng.randf_range(0.78, 1.12)
		var tilt := Vector3(rng.randf_range(-0.07, 0.07), 0.0, rng.randf_range(-0.07, 0.07))
		stalk_xf.append(Transform3D(Basis.from_euler(tilt).scaled(Vector3(1.0, h, 1.0)), b + Vector3(0.0, h * 0.5, 0.0)))
		for l in range(15):
			var ly := h * rng.randf_range(0.48, 1.04)
			var lpos := b + Vector3(tilt.z * ly * 0.6 + rng.randf_range(-0.72, 0.72), ly, -tilt.x * ly * 0.6 + rng.randf_range(-0.72, 0.72))
			var ls := rng.randf_range(0.55, 1.05)
			var lb := Basis.from_euler(Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.0, TAU), rng.randf_range(-0.7, 0.7))).scaled(Vector3(ls, ls, ls))
			leaf_xf.append(Transform3D(lb, lpos))
	kit.multimesh(node_name + "_stalks", stalk_mesh, "bamboo_culm", stalk_xf, false)
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.18, 0.40)
	kit.multimesh(node_name + "_leaves", leaf_mesh, "vista_leaf", leaf_xf, false)


func _vista_hills() -> void:
	# 三层远山剪影：近层黛青、中层灰青、远层雾蓝（无光照，退入天空）。
	var layers := [
		{"z": 112.0, "base": 5.0, "amp": 9.0, "freq": 0.050, "phase": 0.6, "key": "vista_hill_near"},
		{"z": 134.0, "base": 11.0, "amp": 14.0, "freq": 0.036, "phase": 2.4, "key": "vista_hill_mid"},
		{"z": 158.0, "base": 17.0, "amp": 19.0, "freq": 0.028, "phase": 4.6, "key": "vista_hill_far"},
	]
	for layer: Dictionary in layers:
		var z := float(layer["z"])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var prev_top := Vector3.ZERO
		var prev_bot := Vector3.ZERO
		var steps := 96
		for i in range(steps + 1):
			var x := lerpf(-155.0, 155.0, float(i) / float(steps))
			var env := 0.62 + 0.38 * cos((x / 155.0) * PI * 0.5)
			var h := float(layer["base"]) + float(layer["amp"]) * (0.52 + 0.48 * sin(x * float(layer["freq"]) + float(layer["phase"]))) * (0.78 + 0.22 * sin(x * float(layer["freq"]) * 2.7 + float(layer["phase"]) * 1.7))
			h *= env
			var top := Vector3(x, h, z)
			var bot := Vector3(x, -3.0, z)
			if i > 0:
				_vflat_quad(st, prev_bot, bot, top, prev_top, Vector3(0.0, 0.0, -1.0))
			prev_top = top
			prev_bot = bot
		var mi := MeshInstance3D.new()
		mi.name = "vista_hill_" + String(layer["key"])
		mi.mesh = st.commit()
		mi.material_override = materials[String(layer["key"])]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		architecture.add_child(mi)


## 远景重檐下檐：四周环绕上层墙身的闭合裙檐，中间留出矩形上墙洞口。
## 只给远景使用（无檐椽、无斗拱细节），但屋面仍有板厚、外檐封边和板底，
## 不会像一张贴在空中的瓦片。
func _far_skirt_roof(node_name: String, center: Vector3, outer_w: float, outer_d: float, inner_w: float, inner_d: float, height: float, eave_lift: float, material_key: String) -> void:
	var thickness := clampf(height * 0.08, 0.10, 0.16)
	var nu := 12
	var nt := 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zsign: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				_ch_roof_quad(st,
					_far_skirt_point(u0, t0, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift),
					_far_skirt_point(u1, t0, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift),
					_far_skirt_point(u0, t1, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift),
					_far_skirt_point(u1, t1, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift))
	for xside: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				_ch_roof_quad(st,
					_far_skirt_hip_point(u0, t0, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift),
					_far_skirt_hip_point(u1, t0, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift),
					_far_skirt_hip_point(u0, t1, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift),
					_far_skirt_hip_point(u1, t1, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift))
	for zsign: float in [-1.0, 1.0]:
		for iu in range(nu):
			var u0 := float(iu) / float(nu)
			var u1 := float(iu + 1) / float(nu)
			var a := _far_skirt_point(u0, 0.0, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift)
			var b := _far_skirt_point(u1, 0.0, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift)
			_ch_roof_eave_quad(st, a, b, b - Vector3(0.0, thickness, 0.0), a - Vector3(0.0, thickness, 0.0), Vector3(0.0, 0.0, zsign))
	for xside: float in [-1.0, 1.0]:
		for iu in range(nu):
			var u0 := float(iu) / float(nu)
			var u1 := float(iu + 1) / float(nu)
			var a := _far_skirt_hip_point(u0, 0.0, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift)
			var b := _far_skirt_hip_point(u1, 0.0, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift)
			_ch_roof_eave_quad(st, a, b, b - Vector3(0.0, thickness, 0.0), a - Vector3(0.0, thickness, 0.0), Vector3(xside, 0.0, 0.0))
	var instance := MeshInstance3D.new()
	instance.name = kit._unique_name(node_name)
	instance.mesh = st.commit()
	instance.material_override = materials.get(material_key)
	instance.position = center
	architecture.add_child(instance)
	# 板底
	var under_st := SurfaceTool.new()
	under_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zsign: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				_ch_roof_quad_down(under_st,
					_far_skirt_point(u0, t0, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0),
					_far_skirt_point(u1, t0, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0),
					_far_skirt_point(u0, t1, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0),
					_far_skirt_point(u1, t1, zsign, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0))
	for xside: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				_ch_roof_quad_down(under_st,
					_far_skirt_hip_point(u0, t0, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0),
					_far_skirt_hip_point(u1, t0, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0),
					_far_skirt_hip_point(u0, t1, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0),
					_far_skirt_hip_point(u1, t1, xside, outer_w, outer_d, inner_w, inner_d, height, eave_lift) - Vector3(0.0, thickness, 0.0))
	var under := MeshInstance3D.new()
	under.name = kit._unique_name(node_name + "_soffit")
	under.mesh = under_st.commit()
	under.material_override = materials.get(material_key)
	under.position = center
	architecture.add_child(under)
	# 四条戗脊（两段），连接外檐角与内洞口角。
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var outer_c := Vector3(sx * outer_w * 0.5, eave_lift + 0.04, sz * outer_d * 0.5)
			var inner_c := Vector3(sx * inner_w * 0.5, height + 0.04, sz * inner_d * 0.5)
			var mid_c := outer_c.lerp(inner_c, 0.5) + Vector3(0.0, 0.10, 0.0)
			kit.beam_between(node_name + "_hip", center + outer_c, center + mid_c, 0.14, material_key, false, 0.15)
			kit.beam_between(node_name + "_hip", center + mid_c, center + inner_c, 0.14, material_key, false, 0.15)


func _far_skirt_point(u: float, t: float, zsign: float, outer_w: float, outer_d: float, inner_w: float, inner_d: float, height: float, eave_lift: float) -> Vector3:
	var x_out := lerpf(-outer_w * 0.5, outer_w * 0.5, u)
	var x_in := lerpf(-inner_w * 0.5, inner_w * 0.5, u)
	var x := lerpf(x_out, x_in, t)
	var z := zsign * lerpf(outer_d * 0.5, inner_d * 0.5, t)
	var y := height * pow(t, 1.35) + eave_lift * pow(absf(2.0 * u - 1.0), 6.0) * pow(1.0 - t, 2.5)
	return Vector3(x, y, z)


func _far_skirt_hip_point(u: float, t: float, xside: float, outer_w: float, outer_d: float, inner_w: float, inner_d: float, height: float, eave_lift: float) -> Vector3:
	var z_out := lerpf(-outer_d * 0.5, outer_d * 0.5, u)
	var z_in := lerpf(-inner_d * 0.5, inner_d * 0.5, u)
	var z := lerpf(z_out, z_in, t)
	var x := xside * lerpf(outer_w * 0.5, inner_w * 0.5, t)
	var y := height * pow(t, 1.35) + eave_lift * pow(absf(2.0 * u - 1.0), 6.0) * pow(1.0 - t, 2.5)
	return Vector3(x, y, z)


func _build_corridors() -> void:
	for side: float in [-1.0, 1.0]:
		var x_outer := side * 13.0
		var x_inner := side * 8.75
		# The outer wall is now full height: it carries the wall exhibits and
		# closes the former open-sky gap above the corridor.
		kit.wall_z("corridor_back_wall", x_outer - side * 0.12, 4.0, 13.0, 0.0, 3.2, 0.3, PLASTER, true)
		kit.wall_z("corridor_back_plinth", x_outer - side * 0.28, 4.0, 13.0, 0.0, 0.38, 0.12, CH_BRICK, false)
		# 回廊外墙改为粉墙 + 宫墙红墙裙，展品和木格扇都落在干净底上。
		kit.wall_z("corridor_back_dado", x_outer - side * 0.32, 4.0, 13.0, 0.0, 1.15, 0.10, WALL_RED, false)
		kit.wall_z("corridor_back_cap", x_outer - side * 0.12, 4.0, 13.0, 3.2, 0.14, 0.44, ROOF, false)
		# Dark timber studs visually divide the long red wall into bays.
		for z: float in [4.35, 6.9, 9.55, 12.85]:
			kit.box(architecture, "corridor_wall_stud", Vector3(x_outer - side * 0.30, 1.75, z), Vector3(0.12, 3.1, 0.18), TIMBER, false)
		# 2026-12-20：末柱（z=12.95）埋进南端墙里，只露出墙脚的柱础石头，形成
		# 突兀的白色石墩；末柱与柱础整根删除，只保留 5.0 / 7.65 / 10.3 三根。
		# 2026-12-20：回廊柱列原来第一根 z=5.0 与正殿前檐角柱 (±9.2, 4.55) 只隔
		# 0.64 m，两根红柱（r=0.17 与 r=0.30）并排“叠”在一起，柱础也互相穿插；
		# 去掉 z=5.0 这根，把角部让给更粗的正殿前檐柱，回廊只留 z=7.65 / 10.3
		# 两根（与上端间距一致，仍是 2.65 m 柱距）。
		for z: float in [7.65, 10.3]:
			kit.cylinder(architecture, "corridor_column", Vector3(x_inner, 1.6, z), 0.17, 3.25, RED, false)
			_column_base(Vector3(x_inner, 0.0, z), 0.185)
		# Longitudinal beams and a real timber ceiling: no more open sky inside
		# the covered walk.
		kit.beam_between("corridor_beam", Vector3(x_inner, 3.22, 4.2), Vector3(x_inner, 3.22, 13.0), 0.18, TIMBER, false, 0.22)
		kit.beam_between("corridor_back_beam", Vector3(x_outer - side * 0.30, 3.13, 4.2), Vector3(x_outer - side * 0.30, 3.13, 13.0), 0.14, TIMBER, false, 0.18)
		var ceiling_rect := Rect2(-13.0, 4.0, 4.25, 9.0) if side < 0.0 else Rect2(8.75, 4.0, 4.25, 9.0)
		kit.ceiling_rect("corridor_ceiling", ceiling_rect, 3.18, 0.14, "ceiling")
		for z: float in [4.4, 6.2, 8.0, 9.8, 11.6, 12.9]:
			kit.box(architecture, "corridor_ceiling_beam", Vector3(side * 10.86, 3.10, z), Vector3(4.32, 0.14, 0.16), TIMBER, false)
			kit.box(architecture, "corridor_rafters", Vector3(side * 10.86, 3.30, z), Vector3(4.56, 0.10, 0.09), "dark_timber", false)
		# Inner eave board and bracket row.
		kit.box(architecture, "corridor_eave", Vector3(side * 8.66, 3.28, 8.5), Vector3(0.30, 0.22, 9.0), TIMBER, false)
		for z: float in [5.0, 7.65, 10.3, 12.95]:
			kit.box(architecture, "corridor_bracket", Vector3(side * 8.66, 3.05, z), Vector3(0.46, 0.30, 0.24), TIMBER, false)
		_eave_rafters(Vector3(side * 8.62, 3.24, 8.55), 8.4, 90.0, 24)
		# Decorative lattice infill sits on the solid wall between study bays,
		# not floating above a half-height wall.
		# 2026-12-20：原先南北两扇（z=5.25 / 12.0）贴着木柱与端墙转角，还被壁灯
		# 压进窗心（z=5.6 / 11.7），看起来像卡在墙角的补丁。改到两段柱间墙的
		# 正中：z=5.625（4.35~6.9 柱间）与 z=11.2（9.55~12.85 柱间），两侧留白
		# 均衡，不再碰柱、碰转角；壁灯同批删除。
		for z: float in [5.625, 11.2]:
			# Gate 8 S3: seat the lattice screen on the wall face instead of
			# floating it 5 cm into the walk.
			_lattice_panel(Vector3(x_outer - side * 0.30, 2.55, z), 1.5, 1.1, -90.0 if side > 0.0 else 90.0, TIMBER)
		# Hanging lattice fascia (挂落) under the corridor beam and a carved
		# inscription band on the outer wall give the long walk its rhythm.
		for z: float in [5.6, 7.4, 9.2, 11.0]:
			kit.box(architecture, "corridor_fascia", Vector3(side * 8.75, 2.92, z), Vector3(0.08, 0.34, 1.5), TIMBER, false)
			for bar in range(4):
				kit.box(architecture, "corridor_fascia_bar", Vector3(side * 8.75, 2.80, z - 0.6 + float(bar) * 0.4), Vector3(0.06, 0.22, 0.06), "dark_timber", false)
		# 2026-12-20：回廊双坡瓦顶（gable_roof corridor_roof）的北端山尖从山门外
		# 院墙尽头探出来，像两片悬空的 V 形瓦片；整条回廊屋顶按要求删除，
		# 回廊只保留室内天花、檐口板与椽头收口。
	# Tiled opening at the courtyard threshold.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "corridor_threshold", Vector3(side * 8.78, 0.04, 8.5), Vector3(0.18, 0.08, 9.0), "stone_dark", false)
	# Gate 8 §2 (highest priority): the corridor used to end at a missing floor
	# slab. Looking south from the last bay dropped the view through the world
	# into the HDRI sky, and the player could walk off z=13 and fall. The walk now
	# closes on a full-height cinnabar screen wall (stone plinth, tiled cap and
	# the centre stone band that lines up with the corridor runner) carrying two
	# opaque paper lattice windows. The kit wall keeps its default collision, so
	# the south edge is shut; the segment runs into the gate chamber and the
	# outer wall, which also closes the residual corner strip over the courtyard.
	for side: float in [-1.0, 1.0]:
		var x_low := minf(side * 6.53, side * 13.0)
		var x_high := maxf(side * 6.53, side * 13.0)
		var end_z := 12.96
		var end_mid := (x_low + x_high) * 0.5
		kit.wall_x("corridor_south_end_wall", end_z, x_low, x_high, 0.0, 3.2, 0.36, PLASTER, true)
		kit.box(architecture, "corridor_end_dado", Vector3(end_mid, 0.60, end_z - 0.20), Vector3(x_high - x_low, 1.10, 0.10), WALL_RED, false)
		kit.box(architecture, "corridor_end_plinth", Vector3(end_mid, 0.21, end_z),
			Vector3(x_high - x_low + 0.04, 0.42, 0.44), "stone_dark", false)
		kit.box(architecture, "corridor_end_cap", Vector3(end_mid, 3.27, end_z),
			Vector3(x_high - x_low + 0.08, 0.14, 0.60), ROOF, false)
		# 中线石带收口: a stone pilaster on the corridor axis closes the central
		# stone runner against the new end wall.
		kit.box(architecture, "corridor_end_axis_band", Vector3(side * 10.85, 1.81, end_z),
			Vector3(0.42, 2.78, 0.40), "stone_trim", false)
		kit.box(architecture, "corridor_runner_end", Vector3(side * 10.85, 0.02, 12.70),
			Vector3(1.55, 0.04, 0.12), "stone_dark", false)
		# 2026-12-20：南端墙上的两扇纸格窗（x=±9.70 的 authored
		# lattice_panel_01 与 x=±11.90 的程序格扇）下沿压进红墙裙、内侧又被
		# 第 3 厅章节牌盖住，属于卡叠装饰，按要求整组删除；端墙只留粉墙、
		# 红墙裙、中线石带与壁灯。
		# A soft local fill makes the termination read as a lit corridor end
		# instead of a black shutter. 2026-12-20：端墙壁灯（corridor_end_sconce）
		# 属于“小射灯”，且会被章节牌压住，整组删除，只保留补光。
		add_omni("corridor_end_fill", Vector3(side * 10.85, 2.10, 12.35), 1.0, 3.4,
			Color(1.0, 0.84, 0.62), false)
		# A second low fill keeps the wall base readable from the user's 16:57
		# look-down angle (pitch -40) instead of leaving a dead-black plinth.
		add_omni("corridor_end_low_fill", Vector3(side * 10.85, 0.90, 12.50), 0.45, 2.6,
			Color(1.0, 0.80, 0.60), false)


func _build_main_hall() -> void:
	# Side walls and lower cinnabar dado.
	kit.wall_z("hall_west_wall", -13.0, -7.0, 4.0, 0.0, 7.4, 0.5, PLASTER, true)
	kit.wall_z("hall_east_wall", 13.0, -7.0, 4.0, 0.0, 7.4, 0.5, PLASTER, true)
	kit.wall_z("hall_west_dado", -12.7, -7.0, 4.0, 0.0, 1.35, 0.12, WALL_RED, false)
	kit.wall_z("hall_east_dado", 12.7, -7.0, 4.0, 0.0, 1.35, 0.12, WALL_RED, false)
	# Front wall with a 7.6 m opening; frame it with red columns and brackets.
	kit.wall_with_openings(
		"hall_front_wall", Vector3(-13.0, 0.0, 4.0), Vector3(13.0, 0.0, 4.0),
		7.4, 0.5, PLASTER, [{"offset": 9.2, "width": 7.6, "bottom": 0.0, "top": 6.0}]
	)
	# Rear wall with the moon-gate opening.
	# 后墙月洞门：3.8 × 3.8 m 的墙洞内嵌 1.9 m 半径的满月门，门洞底部落地，
	# 门洞净宽比原 2.6 m 增加 46%；圆洞四角由 _build_moon_gate_screen 填实。
	# 2026-12-20：月洞门重建后不再需要 kit 自带的方洞石套与墙脚石线（会在圆门外
	# 留下一个方形描边），trim=false、casing 清空，墙脚改由 _build_moon_gate 的青砖
	# 勒脚收口。
	kit.wall_with_openings(
		"hall_rear_wall", Vector3(-13.0, 0.0, -7.0), Vector3(13.0, 0.0, -7.0),
		7.4, 0.5, PLASTER, [{"offset": 11.1, "width": 3.8, "bottom": 0.0, "top": 3.8}],
		false, "stone_base", ""
	)
	# Portico columns.
	for x: float in [-9.2, -3.5, 3.5, 9.2]:
		kit.cylinder(architecture, "hall_portico_column", Vector3(x, 3.1, 4.55), 0.30, 6.2, RED, true, Vector3.ZERO, true, 24)
		_column_base(Vector3(x, 0.0, 4.55), 0.32)
		kit.box(architecture, "hall_portico_cap", Vector3(x, 6.16, 4.55), Vector3(0.62, 0.22, 0.62), TIMBER, false)
	# 斗拱 bracket sets under the portico lintel: one MultiMesh batch per part.
	var portico_bracket_points: Array[Vector3] = []
	for x: float in [-11.5, -6.3, -3.5, 0.0, 3.5, 6.3, 11.5]:
		portico_bracket_points.append(Vector3(x, 6.30, 4.55))
	_bracket_batch(portico_bracket_points, 0.0)
	# 两侧槛窗：从原先 3.4×3.2 m、压住红墙裙的大纸格，改为 2.8×2.3 m
	# 的落地槛窗，窗底提到 1.67 m，四面加石窗套；比例回到正常开间尺度。
	for side: float in [-1.0, 1.0]:
		_lattice_panel(Vector3(side * 8.7, 2.82, 4.28), 2.8, 2.3, 0.0, TIMBER)
		kit.box(architecture, "hall_window_jamb_l", Vector3(side * 8.7 - 1.49, 2.82, 4.27), Vector3(0.16, 2.62, 0.22), "stone_trim", false)
		kit.box(architecture, "hall_window_jamb_r", Vector3(side * 8.7 + 1.49, 2.82, 4.27), Vector3(0.16, 2.62, 0.22), "stone_trim", false)
		kit.box(architecture, "hall_window_head", Vector3(side * 8.7, 4.06, 4.27), Vector3(3.14, 0.16, 0.25), "stone_trim", false)
		kit.box(architecture, "hall_window_sill", Vector3(side * 8.7, 1.58, 4.27), Vector3(3.20, 0.16, 0.30), "stone_trim", false)
	# 2026-12-20：旧的正殿前檐长板、阴影条和独立檐椽随新闭合屋面一起删除；
	# 檐下只保留有支承的额枋、斗拱、挂落与灯笼，不再叠加悬空横木。
	# Interior lattice panels fill the hall side of the front wall; the upper
	# view looks south across these into the courtyard opening.
	for side: float in [-1.0, 1.0]:
		_lattice_panel(Vector3(side * 6.0, 2.8, 3.73), 3.0, 3.1, 180.0, TIMBER)
	# Front dado and base course break up the large plaster field.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "front_dado", Vector3(side * 8.4, 0.72, 3.72), Vector3(8.6, 1.44, 0.07), WALL_RED, false)
		kit.box(architecture, "front_dado_cap", Vector3(side * 8.4, 1.48, 3.69), Vector3(8.7, 0.12, 0.12), TIMBER, false)
	# Portico lintel and a second tier of 斗拱 above it.
	kit.beam_between("portico_lintel", Vector3(-13.4, 6.35, 4.55), Vector3(13.4, 6.35, 4.55), 0.36, TIMBER, false, 0.5)
	var lintel_bracket_points: Array[Vector3] = []
	for x: float in [-12.4, -9.2, -6.3, -3.5, 0.0, 3.5, 6.3, 9.2, 12.4]:
		lintel_bracket_points.append(Vector3(x, 6.52, 4.55))
	_bracket_batch(lintel_bracket_points, 0.0)
	# Frieze board above the lintel closes the gap to the eave, with a gilt
	# moulding line under it.
	kit.chamfer_box(architecture, "portico_frieze", Vector3(0.0, 6.80, 4.55), Vector3(27.2, 0.36, 0.28), TIMBER, 0.02, false, Vector3.ZERO, false)
	kit.molding_run(architecture, "portico_frieze_mold", Vector3(-13.4, 0.0, 4.70), Vector3(13.4, 0.0, 4.70), 0.10, 0.05, "brass_dark", 6.58)
	# Interior columns frame the central bay (2026-12-20：后部阁楼已删除，金柱保留).
	for side: float in [-1.0, 1.0]:
		for z: float in [1.5, -1.0, -3.5]:
			kit.cylinder(architecture, "hall_inner_column", Vector3(side * 7.4, 3.55, z), 0.27, 7.1, RED, true, Vector3.ZERO, true, 20)
			_column_base(Vector3(side * 7.4, 0.0, z), 0.30)
			_bracket_batch([Vector3(side * 7.4, 6.92, z)], 0.0)
	# Exposed timber ceiling and transverse beams.
	kit.ceiling_rect("hall_ceiling", Rect2(-13.0, -7.0, 26.0, 11.0), 7.18, 0.18, "ceiling")
	for z: float in [-5.5, -3.0, -0.5, 2.0]:
		kit.box(architecture, "hall_roof_beam", Vector3(0.0, 7.0, z), Vector3(26.2, 0.24, 0.3), TIMBER, false)
	for x: float in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		kit.box(architecture, "hall_purlin", Vector3(x, 7.08, -1.5), Vector3(0.18, 0.16, 11.2), TIMBER, false)
	# Main hipped roof with deep eaves.
	_chinese_roof("main_roof", Vector3(0.0, 7.45, -1.5), 30.0, 15.5, 3.5, 0.48, 0.0, 0.48)
	var main_ridge: MeshInstance3D = kit.box(architecture, "main_roof_ridge", Vector3(0.0, 11.04, -1.5), Vector3(14.2, 0.24, 0.3), TIMBER, false)
	# Gate 9 hero: authored main ridge over the hall (14.2 m, segment pivot).
	var main_ridge_hero := _spawn_hero("roof_ridge_01", Vector3(-7.1, 11.03, -1.5), 0.0,
		Vector3(14.2 / 2.03, 1.0, 1.0), {"name": "hero_main_ridge"})
	if main_ridge_hero != null:
		main_ridge.visible = false
	for x: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		kit.box(architecture, "main_roof_ornament", Vector3(x, 11.12, -1.5), Vector3(0.28, 0.55, 0.28), BRONZE, false)
	# 月洞门：3.8 m 方洞内的四块圆角补墙 + 深灰石圆环 + 落地石门槛。
	# 不再启用旧的低矮 hero 月门（洞口仅 1.6 m，像一扇小窗而不是门）。
	_build_moon_gate()

	# Lattice screens on the interior side walls.
	for side: float in [-1.0, 1.0]:
		for z: float in [-4.9, 1.5]:
			_lattice_panel(Vector3(side * 12.58, 2.55, z), 2.0, 2.4, 90.0 if side < 0.0 else -90.0, TIMBER)
	# 2026-12-20：后墙上的阁楼高度木枋（rear_architrave 三件）与月门前的祭台
	# （altar_table / altar_top）随观景阁阁楼一并删除，后墙保持完整粉墙与月门。


func _build_rear_garden_legacy() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261115
	# Low garden walls and a small pavilion behind the moon gate.
	kit.wall_z("garden_west_wall", -11.0, -14.5, -7.0, 0.0, 2.3, 0.4, PLASTER, true)
	kit.wall_z("garden_east_wall", 11.0, -14.5, -7.0, 0.0, 2.3, 0.4, PLASTER, true)
	kit.wall_x("garden_rear_wall", -14.5, -11.0, 11.0, 0.0, 2.3, 0.4, PLASTER, true)
	for side: float in [-1.0, 1.0]:
		kit.wall_z("garden_dado_side", side * 10.78, -14.5, -7.0, 0.0, 0.95, 0.08, WALL_RED, false)
	kit.wall_x("garden_dado_rear", -14.28, -11.0, 11.0, 0.0, 0.95, 0.08, WALL_RED, false)
	for side: float in [-1.0, 1.0]:
		kit.wall_z("garden_wall_cap", side * 10.8, -14.5, -7.0, 2.25, 0.14, 0.5, ROOF, false)
	kit.wall_x("garden_rear_cap", -14.38, -11.0, 11.0, 2.25, 0.14, 0.5, ROOF, false)
	# Pavilion base and four columns.
	kit.box(architecture, "pavilion_base", Vector3(0.0, 0.14, -11.2), Vector3(7.2, 0.28, 5.0), "stone_limestone", true)
	for x: float in [-2.5, 2.5]:
		for z: float in [-13.2, -9.2]:
			kit.cylinder(architecture, "pavilion_column", Vector3(x, 1.85, z), 0.18, 3.2, RED, true)
			kit.box(architecture, "pavilion_column_base", Vector3(x, 0.34, z), Vector3(0.5, 0.42, 0.5), "stone_dark", false)
	kit.beam_between("pavilion_beam_1", Vector3(-2.8, 3.4, -13.2), Vector3(2.8, 3.4, -13.2), 0.18, TIMBER, false, 0.24)
	kit.beam_between("pavilion_beam_2", Vector3(-2.8, 3.4, -9.2), Vector3(2.8, 3.4, -9.2), 0.18, TIMBER, false, 0.24)
	kit.hip_roof("pavilion_roof", Vector3(0.0, 3.42, -11.2), 7.0, 5.4, 1.65, ROOF, 0.42, 0.0)
	kit.ceiling_rect("pavilion_ceiling", Rect2(-2.7, -13.4, 5.4, 4.4), 3.18, 0.14, "ceiling")
	for z: float in [-13.2, -11.2, -9.2]:
		kit.box(architecture, "pavilion_ceiling_beam", Vector3(0.0, 3.06, z), Vector3(5.8, 0.16, 0.18), TIMBER, false)
	# A stone table and stools make the pavilion a destination rather than an
	# empty square. The garden path leads through the moon gate to it.
	kit.box(architecture, "garden_path", Vector3(0.0, 0.06, -8.2), Vector3(2.4, 0.12, 2.8), "stone_limestone", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "garden_path_edge", Vector3(side * 1.35, 0.08, -8.2), Vector3(0.16, 0.16, 2.8), "stone_dark", false)
	kit.cylinder(architecture, "garden_table_leg", Vector3(0.0, 0.38, -11.0), 0.22, 0.76, "stone_dark", true, Vector3.ZERO, true, 10)
	kit.cylinder(architecture, "garden_table_top", Vector3(0.0, 0.80, -11.0), 0.82, 0.12, "stone_limestone", true, Vector3.ZERO, true, 24)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(architecture, "garden_stool", Vector3(side * 1.15, 0.28, -11.0), 0.30, 0.56, "stone_limestone", true, Vector3.ZERO, true, 12)
	# Lattice windows in the garden wall and side walls; they give the garden
	# scale and let the red walls read as built screens rather than blank slabs.
	# Gate 8 S3: the rear-wall screens used to be buried inside the wall volume
	# and the side-wall screens floated 8 cm off the wall, so both were reseated
	# on the finished faces.
	_lattice_panel(Vector3(0.0, 1.45, -14.27), 3.0, 1.15, 0.0, TIMBER)
	for side: float in [-1.0, 1.0]:
		_lattice_panel(Vector3(side * 5.2, 1.38, -14.27), 2.2, 0.95, 0.0, TIMBER)
		_lattice_panel(Vector3(side * 10.77, 1.35, -10.8), 2.0, 1.15, 90.0 if side < 0.0 else -90.0, TIMBER)
		kit.box(architecture, "garden_wall_base", Vector3(side * 10.74, 0.28, -10.8), Vector3(0.12, 0.56, 3.4), "stone_dark", false)
	kit.tree("distant_pine_west", Vector3(-14.5, 0.0, -17.8), 8.0, 2.6, 210, "leaf_card_dark", "leaf_card", "tree_bark", 91)
	kit.tree("distant_pine_east", Vector3(14.0, 0.0, -17.2), 7.2, 2.4, 190, "leaf_card", "leaf_card_light", "tree_bark", 92)
	# Rocks and bamboo; the garden water feature is the rectangular pond built
	# in _build_cultural_details (the old round basin is gone).
	for index in range(4):
		var angle := TAU * float(index) / 4.0
		var rock_size := 0.38 + 0.08 * float(index % 2)
		var rock := MeshInstance3D.new()
		rock.name = "garden_rock"
		var rock_mesh := BoxMesh.new()
		rock_mesh.size = Vector3(rock_size * 1.5, rock_size * 1.1, rock_size * 1.2)
		rock.mesh = rock_mesh
		rock.material_override = materials["stone_dark" if index % 2 == 0 else "stone_limestone"]
		rock.position = Vector3(-6.8 + cos(angle) * 1.25, rock_size * 0.5, -12.6 + sin(angle) * 0.95)
		rock.rotation = Vector3(0.06 * float(index), angle + 0.4, 0.08 * float(index % 2))
		architecture.add_child(rock)
		kit.sphere(architecture, "garden_rock_cap", Vector3(-6.8 + cos(angle) * 1.25, rock_size * 1.02, -12.6 + sin(angle) * 0.95), rock_size * 0.55, "stone_limestone").scale = Vector3(1.0, 0.4, 1.0)
	# The side aisles carry the garden's pedestal lines, so the bamboo that
	# used to stand at x=±7.6 is gone; the bamboo fence along the rear wall
	# keeps the material note without blocking the exhibits.
	# A pair of layered pines and low shrubs replace the old sphere-like
	# planting. Both pines moved behind the pavilion, clear of the two
	# pedestal lines at x=±9.6.
	kit.tree("garden_pine_west", Vector3(-4.6, 0.0, -13.6), 5.8, 1.8, 380, "leaf_card_dark", "leaf_card", "tree_bark", 41)
	kit.tree("garden_pine_east", Vector3(4.4, 0.0, -13.6), 5.2, 1.7, 320, "leaf_card", "leaf_card_light", "tree_bark", 77)
	kit.shrub("pond_shrub", Vector3(5.6, 0.0, -12.9), 0.8, 0.85, 80, "leaf_card_light", 8)
	kit.shrub("garden_shrub_west", Vector3(-5.6, 0.0, -12.9), 0.7, 0.75, 72, "leaf_card", 9)
	# Layered stone lanterns give the garden a believable path rhythm. The
	# west lantern moved to the path edge so it no longer sits in the pedestal
	# line; the east one stays by the pavilion.
	for lantern_pos in [Vector3(-3.0, 0.0, -8.2), Vector3(4.5, 0.0, -13.1)]:
		_stone_lantern(lantern_pos)
		# Gate 9 hero: authored stone_lamp_01 (0.56 x 1.1 x 0.56, floor pivot,
		# scaled 1.35 to the 1.5 m legacy lantern height). The garden lantern
		# pool omni is left as-is; the asset's own omni is deliberately not
		# spawned here so the garden exposure stays at Gate 8 level.
		var lamp_hero := _spawn_hero("stone_lamp_01", lantern_pos, 0.0,
			Vector3(1.35, 1.35, 1.35), {"name": "hero_garden_stone_lamp"})
		if lamp_hero != null:
			_hide_legacy(["garden_lantern_"])


## 2026-12-20 后园重做：场地从 22×7.5 m 扩到 26.8×15.4 m。中轴从月洞门
## 到方亭全程走在 y=0 的平地上（视觉铺石无碰撞台阶），方亭不再有 0.28 m
## 高的挡路台基；原先的圆桌/两只粗桶凳换成束腰石桌、四只鼓凳、茶具和侧坐凳。
func _build_rear_garden() -> void:
	var gx := 13.4
	var gn := -22.4
	# 粉墙 + 青砖勒脚 + 红墙裙 + 瓦压顶；新粉墙材质避免与主殿墙完全同纹。
	for side: float in [-1.0, 1.0]:
		kit.wall_z("garden_west_wall" if side < 0.0 else "garden_east_wall", side * gx, gn, -7.0, 0.0, 2.4, 0.4, CH_PLASTER_CLEAN, true)
		kit.wall_z("garden_plinth_side", side * (gx - 0.28), gn, -7.0, 0.0, 0.38, 0.58, CH_BRICK, false)
		kit.wall_z("garden_dado_side", side * (gx - 0.22), gn, -7.0, 0.0, 0.95, 0.08, WALL_RED, false)
		kit.wall_z("garden_wall_cap", side * gx, gn, -7.0, 2.35, 0.16, 0.56, ROOF, false)
	kit.wall_x("garden_rear_wall", gn, -gx, gx, 0.0, 2.6, 0.4, CH_PLASTER_CLEAN, true)
	kit.wall_x("garden_plinth_rear", gn + 0.28, -gx, gx, 0.0, 0.38, 0.58, CH_BRICK, false)
	kit.wall_x("garden_dado_rear", gn + 0.22, -gx, gx, 0.0, 0.95, 0.08, WALL_RED, false)
	kit.wall_x("garden_rear_cap", gn, -gx, gx, 2.55, 0.16, 0.60, ROOF, false)
	# 漏窗：后墙三扇、两山墙各两扇，长粉墙不再是一整片白。
	for z: float in [-19.0, -11.2]:
		for side: float in [-1.0, 1.0]:
			_lattice_panel(Vector3(side * (gx - 0.19), 1.55, z), 1.9, 1.0, 90.0 if side < 0.0 else -90.0, TIMBER)
	for x: float in [-8.6, 8.6]:
		_lattice_panel(Vector3(x, 1.55, gn + 0.19), 2.2, 1.0, 0.0, TIMBER)
	_lattice_panel(Vector3(0.0, 1.65, gn + 0.19), 3.0, 1.18, 0.0, TIMBER)
	# 两山只在前后角部做种植池，中段墙面空出来给展墙锚点，不再让灌木
	# 和土台顶到展墙前面（旧版 garden_wall_west/east 锚点就贴在这段墙上）。
	for side: float in [-1.0, 1.0]:
		for corner_z: float in [-21.35, -8.15]:
			kit.box(architecture, "garden_corner_bed", Vector3(side * 12.0, 0.055, corner_z), Vector3(1.9, 0.11, 1.6), "soil", false)
			kit.box(architecture, "garden_corner_bed_edge", Vector3(side * 11.02, 0.09, corner_z), Vector3(0.16, 0.18, 1.6), "stone_dark", false)
			var shrub_ids := ["shrub_a_01", "shrub_c_01", "shrub_d_01"]
			var shrub_scales := {"shrub_a_01": 0.35, "shrub_c_01": 0.6, "shrub_d_01": 1.5}
			for k in range(3):
				var shrub_id: String = shrub_ids[k]
				var shrub := add_hero_asset(shrub_id,
					Vector3(side * (11.55 + 0.30 * float(k)), 0.06, corner_z + 0.35 * float(k % 2) - 0.15),
					float(k) * 71.0 + (13.0 if side < 0.0 else 59.0),
					{"name": "hero_garden_shrub"})
				if shrub != null:
					shrub.scale = Vector3.ONE * float(shrub_scales.get(shrub_id, 0.4))
		# 墙角竹丛：低模 _bamboo_cluster 换成 grab3d/mint CC0 真实竹丛。
		var corner_bamboo_a := add_hero_asset("bamboo_clump_01",
			Vector3(side * 12.45, 0.0, -21.55), 20.0 if side < 0.0 else 160.0,
			{"name": "hero_garden_bamboo_a"})
		if corner_bamboo_a != null:
			corner_bamboo_a.scale = Vector3.ONE * 1.5
		var corner_bamboo_b := add_hero_asset("bamboo_stalk_01",
			Vector3(side * 12.45, 0.0, -7.75), 95.0 if side < 0.0 else -75.0,
			{"name": "hero_garden_bamboo_b"})
		if corner_bamboo_b != null:
			corner_bamboo_b.scale = Vector3.ONE * 1.45
	# 中轴园路：卵石 + 深石收边，只做 5 cm 厚的视觉铺石，不改变 y=0 行走面。
	# 2026-12-20：路与收边从月洞门墙内（z=-7.0）一直铺到方亭台明前沿
	# （z=-15.70），把原来亭前 0.5 m 的断缝接上、收边与路面同长并在亭前收口；
	# 原先 z=-10.4 两侧各伸出去 2.2 m 的断头支路（garden_link_path）删除。
	const GARDEN_PATH_N := -15.70
	const GARDEN_PATH_S := -7.00
	var path_mid := (GARDEN_PATH_N + GARDEN_PATH_S) * 0.5
	var path_len := GARDEN_PATH_S - GARDEN_PATH_N
	kit.box(architecture, "garden_axis_path", Vector3(0.0, 0.025, path_mid), Vector3(2.60, 0.05, path_len), CH_COBBLE_PATH, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "garden_axis_border", Vector3(side * 1.38, 0.035, path_mid), Vector3(0.16, 0.07, path_len), "stone_dark", false)
	# 方亭：台明与园路同高，侧面和后面有 10 cm 石压边；正面在园路入口两侧
	# 各补一段同规格压边（x 1.46..3.72），让园路收边正好顶到亭缘、开口留净。
	kit.floor_rect("pavilion_floor", Rect2(-3.6, -20.8, 7.2, 5.1), 0.02, 0.08, CH_GARDEN_PAVERS, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "pavilion_floor_edge_side", Vector3(side * 3.65, 0.06, -18.25), Vector3(0.14, 0.12, 5.1), "stone_dark", false)
		kit.box(architecture, "pavilion_floor_edge_front", Vector3(side * 2.59, 0.06, -15.65), Vector3(2.26, 0.12, 0.14), "stone_dark", false)
	kit.box(architecture, "pavilion_floor_edge_rear", Vector3(0.0, 0.06, -20.86), Vector3(7.3, 0.12, 0.14), "stone_dark", false)
	for side: float in [-1.0, 1.0]:
		for z: float in [-20.2, -16.0]:
			kit.cylinder(architecture, "pavilion_column", Vector3(side * 2.9, 1.9, z), 0.21, 3.2, RED, true, Vector3.ZERO, true, 18)
			_column_base(Vector3(side * 2.9, 0.0, z), 0.24)
	for z: float in [-20.2, -16.0]:
		kit.beam_between("pavilion_beam", Vector3(-3.15, 3.52, z), Vector3(3.15, 3.52, z), 0.20, TIMBER, false, 0.26)
	for side: float in [-1.0, 1.0]:
		kit.beam_between("pavilion_beam_side", Vector3(side * 2.9, 3.52, -20.2), Vector3(side * 2.9, 3.52, -16.0), 0.20, TIMBER, false, 0.26)
	kit.ceiling_rect("pavilion_ceiling", Rect2(-2.9, -20.2, 5.8, 4.2), 3.45, 0.12, "ceiling")
	for z: float in [-20.2, -19.2, -18.2, -17.2, -16.2]:
		kit.box(architecture, "pavilion_ceiling_beam", Vector3(0.0, 3.40, z), Vector3(6.0, 0.14, 0.16), TIMBER, false)
	# 檐下挂落（正面）+ 上方铜压条
	kit.slat_panel(architecture, "pavilion_frieze", Vector3(0.0, 3.25, -16.0), Vector3(5.3, 0.27, 0.055), 0.045, 0.07, TIMBER, 0.0, true, false)
	kit.box(architecture, "pavilion_frieze_rail", Vector3(0.0, 3.42, -16.0), Vector3(5.55, 0.06, 0.09), "brass_dark", false)
	_chinese_roof("pavilion_roof", Vector3(0.0, 3.76, -18.1), 9.4, 6.9, 1.9, 0.50, 0.0, 0.34)
	kit.box(architecture, "pavilion_roof_ridge", Vector3(0.0, 5.75, -18.1), Vector3(4.96, 0.20, 0.24), TIMBER, false)
	# 石桌：束腰三段式桌柱 + 厚石面；四只鼓凳；桌面有一小盘茶具。
	var table_c := Vector3(0.0, 0.0, -18.1)
	kit.cylinder(architecture, "garden_table_top", table_c + Vector3(0.0, 0.76, 0.0), 0.66, 0.09, "stone_limestone", false, Vector3.ZERO, true, 28)
	kit.cylinder(architecture, "garden_table_apron", table_c + Vector3(0.0, 0.69, 0.0), 0.60, 0.05, "stone_dark", false, Vector3.ZERO, true, 28)
	kit.cylinder(architecture, "garden_table_capital", table_c + Vector3(0.0, 0.58, 0.0), 0.30, 0.14, "stone_limestone", false, Vector3.ZERO, true, 20)
	kit.cylinder(architecture, "garden_table_shaft", table_c + Vector3(0.0, 0.34, 0.0), 0.17, 0.40, "stone_limestone", false, Vector3.ZERO, true, 16)
	kit.cylinder(architecture, "garden_table_base", table_c + Vector3(0.0, 0.08, 0.0), 0.34, 0.16, "stone_dark", false, Vector3.ZERO, true, 20)
	kit.add_collision_cylinder(table_c + Vector3(0.0, 0.4, 0.0), 0.55, 0.8, Vector3.ZERO, "pavilion_table_collision")
	kit.chamfer_box(architecture, "garden_tea_tray", table_c + Vector3(0.0, 0.82, 0.0), Vector3(0.50, 0.025, 0.34), CH_WEATHER_WOOD, 0.008, false, Vector3.ZERO, false)
	kit.sphere(architecture, "garden_teapot", table_c + Vector3(-0.10, 0.89, 0.03), 0.075, "bronze_green")
	for cup in [Vector3(0.12, 0.865, -0.06), Vector3(0.15, 0.865, 0.10), Vector3(-0.02, 0.865, -0.12)]:
		kit.cylinder(architecture, "garden_teacup", table_c + cup, 0.035, 0.06, "plinth_white", false, Vector3.ZERO, false, 10)
	for index in range(4):
		var ang := PI * 0.25 + float(index) * PI * 0.5
		var stool := table_c + Vector3(cos(ang) * 1.05, 0.0, sin(ang) * 1.05)
		kit.cylinder(architecture, "garden_stool", stool + Vector3(0.0, 0.20, 0.0), 0.24, 0.40, "stone_limestone", false, Vector3.ZERO, true, 16)
		kit.cylinder(architecture, "garden_stool_top", stool + Vector3(0.0, 0.42, 0.0), 0.27, 0.05, "stone_trim", false, Vector3.ZERO, true, 16)
	# 两侧坐凳（美人靠的简化版），留在柱内不占中轴。
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "pavilion_side_bench", Vector3(side * 2.55, 0.46, -18.1), Vector3(0.32, 0.06, 3.6), CH_WEATHER_WOOD, false)
		for z: float in [-19.7, -18.1, -16.5]:
			kit.box(architecture, "pavilion_bench_leg", Vector3(side * 2.55, 0.23, z), Vector3(0.26, 0.46, 0.10), CH_WEATHER_WOOD, false)
	# 2026-12-20：荷池石桥（_garden_pond）、东/西两侧芭蕉与园内松树均按要求
	# 删除：西侧那株粗干芭蕉（-7.4,-15.3）与方亭西侧松树（-9.8,-19.0，含树灯
	# _tree_uplight）不再生成，后园只留方亭、石灯、角部竹石与园路。
	# 入口对景的无字碑（_garden_stele）已在更早一轮删除，此处不再立碑。
	for lamp_pos in [Vector3(-3.4, 0.0, -10.8), Vector3(3.8, 0.0, -15.3), Vector3(-3.8, 0.0, -20.0)]:
		_stone_lantern(lamp_pos)
	# 2026-12-20 资产优化：墙外远景松换成 Poly Haven 冷杉/松树真实扫描
	# （墙外只露树冠，位置不变）；园内补真实山石与草丛点景。
	var distant_pine_w := add_hero_asset("tree_fir_01", Vector3(-14.6, 0.0, -18.2), 36.0, {"name": "hero_distant_pine_w"})
	if distant_pine_w != null:
		# fir 原生 18.9 m，×0.4 → 7.6 m 墙外背景松。
		distant_pine_w.scale = Vector3.ONE * 0.4
	var distant_pine_e := add_hero_asset("tree_pine_01", Vector3(14.4, 0.0, -17.4), -58.0, {"name": "hero_distant_pine_e"})
	if distant_pine_e != null:
		# pine 原生 20.4 m，×0.32 → 6.5 m。
		distant_pine_e.scale = Vector3.ONE * 0.32
	# 园内真实山石（太湖石趣味替代）：Mossy Rock / Sand Rocks 扫描按原生
	# 尺寸折算（rock_moss_a 8.0 m → 2.6 m；rock_07 0.32 m → 0.77 m；sand 4.6 m → 2.1 m）。
	var rock_a := add_hero_asset("rock_moss_a_01", Vector3(-11.9, 0.0, -9.2), 24.0, {"name": "hero_garden_rock_a"})
	if rock_a != null:
		rock_a.scale = Vector3.ONE * 0.26
	var rock_b := add_hero_asset("rock_07_01", Vector3(10.7, 0.0, -9.5), -71.0, {"name": "hero_garden_rock_b"})
	if rock_b != null:
		rock_b.scale = Vector3.ONE * 2.4
	var rock_c := add_hero_asset("rocks_sand_small_01", Vector3(-11.6, 0.0, -20.6), 8.0, {"name": "hero_garden_rock_c"})
	if rock_c != null:
		rock_c.scale = Vector3.ONE * 0.45
	var grass_scales := {"grass_tuft_01": 0.22, "grass_tuft_02": 0.9}
	for grass_spec: Array in [["grass_tuft_02", -12.4, -12.6, 11.0], ["grass_tuft_01", -12.3, -16.4, 82.0], ["grass_tuft_02", 12.4, -11.8, 147.0], ["grass_tuft_01", 12.35, -15.6, -43.0]]:
		var grass := add_hero_asset(String(grass_spec[0]),
			Vector3(float(grass_spec[1]), 0.0, float(grass_spec[2])), float(grass_spec[3]),
			{"name": "hero_garden_grass"})
		if grass != null:
			grass.scale = Vector3.ONE * float(grass_scales.get(String(grass_spec[0]), 0.4))
	# 2026-12-20：西北角池畔的太湖石小景（garden_rock ×5）按要求删除，
	# 该处留空给草地与池岸。


func _build_paths_and_borders() -> void:
	# 2026-12-20：按用户要求，正殿与前庭地面上的深色嵌边/分格带/红毯等装饰条
	# 全部删除，地面只保留各自区域自身的贴图材质（正殿=石台 stone_limestone，
	# 前庭=方砖 CH_FLOOR_FAN），不再做对比色线条。
	kit.floor_inset(architecture, "approach_inset", Rect2(-8.6, 15.8, 17.2, 9.4), 0.0, 0.28, 0.012, "stone_dark")
	kit.floor_inset(architecture, "garden_floor_inset", Rect2(-12.8, -22.0, 25.6, 14.6), 0.0, 0.28, 0.012, "stone_dark")
	# 2026-12-20：正殿地面完成面是抬高 0.15 m 的石台（main_hall_platform），
	# 中央石道保留为浅色甬路，两侧不再加深色压边。
	kit.box(architecture, "central_path", Vector3(0.0, 0.06, 8.5), Vector3(3.4, 0.12, 9.0), "stone_limestone", false)
	# Steps up to the hall portico; the platform is a decorative low step.
	kit.box(architecture, "hall_threshold_step", Vector3(0.0, 0.12, 3.92), Vector3(8.2, 0.24, 0.7), "stone_limestone", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "threshold_side", Vector3(side * 4.2, 0.12, 3.92), Vector3(0.8, 0.24, 0.9), "stone_dark", false)


func _build_lighting() -> void:
	# Daylight is the key; warm lanterns and exhibit accents layer on top.
	add_omni("gate_fill", Vector3(0.0, 3.4, 14.0), 1.8, 12.0, Color(1.0, 0.92, 0.82), true)
	# 入口/南轴补光：降低橙色补光，让粉墙与青石回到中性日光色。
	add_omni("approach_bounce", Vector3(0.0, 3.6, 17.6), 0.8, 11.0, Color(1.0, 0.94, 0.86), false)
	add_omni("south_gate_fill", Vector3(0.0, 3.2, 24.0), 1.0, 9.0, Color(1.0, 0.92, 0.82), false)
	add_omni("south_gate_lantern_pool", Vector3(0.0, 2.6, 25.0), 0.8, 6.0, Color(1.0, 0.72, 0.46), false)
	add_omni("gate_eave_fill", Vector3(0.0, 3.5, 14.6), 0.4, 5.5, Color(1.0, 0.92, 0.82), false)
	add_omni("courtyard_fill", Vector3(0.0, 3.8, 8.6), 2.2, 16.0, Color(1.0, 0.93, 0.84), true)
	add_omni("hall_fill", Vector3(0.0, 4.6, -1.0), 3.4, 21.0, Color(1.0, 0.90, 0.80), true)
	add_omni("hall_fill_south", Vector3(0.0, 5.9, 1.8), 2.0, 14.0, Color(1.0, 0.92, 0.82), false)
	# 2026-12-20：阁楼删除后原 loft_fill 改名 rear_bay_fill，继续给正殿后部高空间补光。
	add_omni("rear_bay_fill", Vector3(0.0, 6.3, -5.1), 2.0, 13.0, Color(1.0, 0.91, 0.82), true)
	add_omni("garden_fill", Vector3(0.0, 3.6, -14.6), 2.6, 21.0, Color(1.0, 0.94, 0.86), true)
	add_omni("garden_rear_fill", Vector3(0.0, 3.3, -20.0), 1.3, 11.0, Color(1.0, 0.93, 0.85), false)
	for side: float in [-1.0, 1.0]:
		add_omni("corridor_fill", Vector3(side * 10.8, 2.75, 6.5), 0.7, 6.5, Color(1.0, 0.92, 0.82), false)
		add_omni("corridor_fill", Vector3(side * 10.8, 2.75, 10.7), 0.7, 6.5, Color(1.0, 0.92, 0.82), false)
	# Lantern fixtures with actual warm light, kept low so the courtyard stays
	# readable in daylight. All bodies are batched into a handful of draws.
	var lantern_positions: Array[Vector3] = []
	for spot in [
		Vector3(-1.30, 3.25, 13.75), Vector3(1.30, 3.25, 13.75),
		Vector3(-1.30, 3.25, 14.65), Vector3(1.30, 3.25, 14.65),
		Vector3(-8.7, 2.7, 5.4), Vector3(8.7, 2.7, 5.4),
		Vector3(-8.7, 2.7, 11.9), Vector3(8.7, 2.7, 11.9),
		Vector3(-6.5, 6.3, 0.0), Vector3(6.5, 6.3, 0.0),
		Vector3(-4.6, 6.1, 4.7), Vector3(4.6, 6.1, 4.7),
		Vector3(-3.4, 6.2, -1.0), Vector3(3.4, 6.2, -1.0),
		Vector3(0.0, 6.0, -4.8),
		# 2026-12-20：山门中间这对原在 y=3.85、z=14.20，正好埋进 gate_lintel
		# （y 3.57~3.93 / z 13.79~14.21）与朱红枋（下沿 3.41）里，只露出半截灯底。
		# 下挂到 y=3.05（灯顶 3.25，离红枋下沿 0.16 m），与前后两对同列成一组。
		Vector3(-1.30, 3.05, 14.20), Vector3(1.30, 3.05, 14.20),
		Vector3(-10.8, 2.78, 6.5), Vector3(10.8, 2.78, 6.5),
		Vector3(-10.8, 2.78, 10.7), Vector3(10.8, 2.78, 10.7),
		Vector3(-3.4, 2.45, -10.8), Vector3(3.8, 2.45, -15.3),
		Vector3(-3.8, 2.45, -20.0), Vector3(0.0, 3.0, -18.1),
		# 檐下宫灯: hangs under the deep front eave instead of a modern tube.
		Vector3(-6.4, 6.45, 4.78), Vector3(6.4, 6.45, 4.78),
	]:
		lantern_positions.append(spot)
	# Gate 9 hero: the six gate cluster lanterns become authored
	# lantern_chinese_01 fixtures (hang pivot, body 0.634 m tall). Their legacy
	# batched bodies are skipped in _hanging_lantern_batch but the timber cords
	# are kept, so the authored lamps hang from the same points. Two of them
	# carry the authored warm omni (light=true); the pooled gate lantern omni is
	# hidden in exchange, keeping the light count change at +1.
	var gate_hero_lanterns: Array[Vector3] = [
		Vector3(-1.30, 3.25, 13.75), Vector3(1.30, 3.25, 13.75),
		Vector3(-1.30, 3.25, 14.65), Vector3(1.30, 3.25, 14.65),
		Vector3(-1.30, 3.05, 14.20), Vector3(1.30, 3.05, 14.20),
	]
	_hanging_lantern_batch(lantern_positions, gate_hero_lanterns)
	var hero_lantern_count := 0
	for lantern_index in range(gate_hero_lanterns.size()):
		var lantern_spot: Vector3 = gate_hero_lanterns[lantern_index]
		var lantern_hero := _spawn_hero("lantern_chinese_01",
			lantern_spot + Vector3(0.0, 0.3238 * 0.62, 0.0), 0.0,
			Vector3(0.62, 0.62, 0.62),
			{"name": "hero_gate_lantern_%d" % lantern_index, "light": lantern_index < 2})
		if lantern_hero != null:
			hero_lantern_count += 1
	# 2026-12-20：回廊壁灯（corridor_sconce）与其余小壁灯按要求整组删除，
	# 只保留展示照明补光（corridor_art_wash / corridor_fill）。
	# Eave wash: a warm grazing light behind the eave lanterns gives the front
	# facade its upper-layer detail. Gate 8 S3: the glow now has a visible body
	# (a small steel downlight seated on the eave board).
	for side: float in [-1.0, 1.0]:
		add_omni("eave_wash", Vector3(side * 6.4, 6.62, 4.92), 0.34, 3.2, Color(1.0, 0.90, 0.78), false)
		kit.light_fixture(theme_props, "eave_wash_downlight",
			Vector3(side * 6.4, 7.12, 4.95), "downlight", "dark_timber", "lens_warm", 0.0, 0.9)
	# Gate 8 S3: the hall step risers read black from the courtyard; one low
	# grazing fill (no shadow) lifts the front faces without touching the look.
	add_omni("hall_step_wash", Vector3(0.0, 0.95, 4.75), 0.30, 3.4, Color(1.0, 0.91, 0.82), false)
	# Passage soffit fill: the hanging 宫灯 in the gate are the visible fixtures,
	# so the soffit only needs a soft warm bounce.
	add_omni("gate_soffit_fill", Vector3(0.0, 3.7, 14.0), 0.28, 2.4, Color(1.0, 0.82, 0.60), false)
	# Tree uplights: visible fixture bodies plus a low grazing light so the
	# garden canopy reads at night instead of going flat. 2026-12-20：东侧松树、
	# 西侧松树与芭蕉均已按要求删除，补光与灯具一并移除。
	# Consolidated warm lantern pools instead of one omni per fixture.
	add_omni("gate_lantern_pool", Vector3(0.0, 3.0, 14.0), 1.2, 7.0, Color(1.0, 0.66, 0.40), false)
	# The pooled gate lantern omni is replaced by the two authored lantern omnis
	# above; hiding it keeps the gate at the Gate 8 brightness instead of adding
	# a third warm source in the passage.
	if hero_lantern_count >= 2:
		_hide_light("gate_lantern_pool")
	add_omni("hall_lantern_pool", Vector3(0.0, 4.4, -1.0), 1.4, 12.0, Color(1.0, 0.68, 0.42), false)
	add_omni("rear_bay_lantern_pool", Vector3(0.0, 6.0, -5.0), 1.2, 9.0, Color(1.0, 0.68, 0.44), false)
	for side: float in [-1.0, 1.0]:
		add_omni("corridor_art_wash", Vector3(side * 11.8, 2.85, 8.7), 0.55, 4.0, Color(1.0, 0.86, 0.68), false)
	add_omni("garden_lantern_pool", Vector3(0.0, 2.5, -16.2), 2.0, 13.0, Color(1.0, 0.74, 0.48), false)
	# 远景不用补光灯直射：两盏 3–4 能量的近景补光曾把远处深灰屋面和檐底
	# 直接打白（灯笼/自发光材质本身已足够提亮轮廓）。远景只用天光与少量
	# 自发光材质。
	# One anti-shadow spot per exhibit anchor; no shadows keeps the frame budget
	# predictable while the picture light geometry remains visible.
	# Gate 8 S2: the gate-side wall pieces were washed out to white and the
	# corridor 挂轴 clipped as well (Gate 7 evidence 01-approach/18-corridor-light).
	# Those anchors get a lower, narrower and further-backed spot, symmetric on
	# both sides, so the paper texture stays readable instead of clipping.
	for marker in anchors:
		var forward := -marker.global_transform.basis.z
		var anchor_id := String(marker.name)
		var energy := 2.0
		var range_m := 4.6
		var angle := 32.0
		var stand_off := 1.4
		var light_height := 3.0
		if anchor_id.begins_with("gate_wall"):
			energy = 1.0
			range_m = 4.2
			angle = 26.0
			stand_off = 1.9
			light_height = 2.85
		elif anchor_id == "corridor_east_wall" or anchor_id == "corridor_west_wall":
			energy = 1.3
			range_m = 4.4
			angle = 28.0
			stand_off = 1.7
			light_height = 2.9
		var light_position := marker.global_position + Vector3(0.0, light_height, 0.0) + forward * stand_off
		var target := marker.global_position + Vector3(0.0, 1.5, 0.0)
		add_spot("exhibit_spot", light_position, target, energy, range_m, angle, Color(1.0, 0.93, 0.84), false, true)


func _build_props() -> void:
	# 2026-12-20：竹盆栽石池原先在 (±7.9, 4.9)，西/东边缘（1.56 m 宽石脚外沿
	# 到 ±8.68）正好撞上回廊角柱柱础（±8.75, 5.0，柱础宽 0.56 m），在墙角
	# 叠成一块；现在沿正殿前墙向西/东让开，贴墙落在墙角位置 (±7.15, 4.85)：
	# 石脚后沿距墙面 4.25 只有 3 cm，外沿 7.94 距前檐柱础（8.72 起）0.78 m，
	# 距前庭展台线（x=±5.3，台座外沿 6.08）0.28 m，四周都不再碰任何构件。
	const PLANTER_X := 7.15
	const PLANTER_Z := 4.85
	# 2026-12-20 资产优化：石池保留，池内低模竹丛/地被换成 grab3d CC0 真实
	# 竹丛扫描（bamboo_stalk_01，2.14 m 原高，按 1.25 缩放到 2.7 m 盆栽尺度）。
	for pos in [Vector3(-PLANTER_X, 0.0, PLANTER_Z), Vector3(PLANTER_X, 0.0, PLANTER_Z)]:
		kit.chamfer_box(theme_props, "bamboo_planter_foot", Vector3(pos.x, 0.05, pos.z),
			Vector3(1.56, 0.10, 1.16), "stone_base", 0.014, false, Vector3.ZERO, false)
		kit.chamfer_box(theme_props, "bamboo_planter", Vector3(pos.x, 0.24, pos.z),
			Vector3(1.42, 0.34, 1.02), "stone_dark", 0.026, false, Vector3.ZERO, false)
		kit.chamfer_box(theme_props, "bamboo_planter_rim", Vector3(pos.x, 0.425, pos.z),
			Vector3(1.58, 0.09, 1.18), "stone_trim", 0.016, false, Vector3.ZERO, false)
		kit.box(theme_props, "bamboo_soil", Vector3(pos.x, 0.455, pos.z), Vector3(1.3, 0.04, 0.9), "soil", false)
		var bamboo := add_hero_asset("bamboo_stalk_01",
			pos + Vector3(-0.22, 0.44, -0.12), -28.0 if pos.x < 0.0 else 152.0,
			{"name": "hero_planter_bamboo"})
		if bamboo != null:
			bamboo.scale = Vector3.ONE * 1.25
		var bamboo_b := add_hero_asset("bamboo_clump_01",
			pos + Vector3(0.30, 0.44, 0.16), 64.0 if pos.x < 0.0 else -116.0,
			{"name": "hero_planter_bamboo_b"})
		if bamboo_b != null:
			bamboo_b.scale = Vector3.ONE * 0.62
	# Vertical banners at the courtyard entrance.
	for side: float in [-1.0, 1.0]:
		var banner := Node3D.new()
		banner.name = "banner_%s" % side
		banner.position = Vector3(side * 5.6, 0.0, 12.5)
		theme_props.add_child(banner)
		kit.box(banner, "banner_post", Vector3(0.0, 1.9, 0.0), Vector3(0.08, 3.8, 0.08), TIMBER, false)
		kit.box(banner, "banner_cloth", Vector3(0.0, 2.6, -0.03), Vector3(0.9, 2.2, 0.03), CH_CLOTH, false)
		kit.box(banner, "banner_hem", Vector3(0.0, 1.52, -0.03), Vector3(0.94, 0.08, 0.04), "brass_dark", false)
		kit.box(banner, "banner_rod", Vector3(0.0, 3.72, 0.0), Vector3(1.06, 0.08, 0.08), "brass_dark", false)
	# The courtyard axis stays clear; seating lives in the covered corridors.
	# A pair of standing palace lanterns frames the gate approach, pushed out
	# to the side walls so they no longer crowd the pedestal line.
	for side: float in [-1.0, 1.0]:
		_standing_palace_lantern(Vector3(side * 7.9, 0.0, 16.2))


func _build_cultural_details() -> void:
	# Decorative detailing is small-scale: turning its shadow casting off keeps
	# the sun shadow pass from doubling dozens of tiny draw calls.
	var arch_start := architecture.get_child_count()
	var props_start := theme_props.get_child_count()
	# Gate forecourt: a pair of guardian lions and inscribed steles turn the
	# paved courtyard into a proper Chinese processional court.
	# Guardian lions flank the gate outside, leaving the courtyard circulation
	# and the exhibit tour points clear.
	# Gate 9 final pass: the two stacked-primitive guardian lions were removed
	# for the same reason (their mane curls read as a pile of discs up close).
	# 2026-12-20：正殿阶前一对绿色铜鼎（_bronze_ding ×2）按要求删除，前庭中轴
	# 只保留两侧石灯。御路石（imperial_way 整组：浮雕板+深石压边+12 块纹样）
	# 也按用户要求删除——前庭地面统一为方砖贴图，不再放对比色拼石。
	# Hall: caisson ceiling, scholar's furniture. Gate 8 removed the two couplet
	# boards and their calligraphy (text whitelist: exhibit labels plus one
	# entrance identity plate per venue only).
	# 2026-12-20：正殿两侧四座博古架（_bogu_shelf，书架）按要求整组删除，
	# 侧墙只留粉墙、红墙裙与两扇格扇窗。
	_caisson_ceiling(Vector3(0.0, 6.62, -1.5))
	_build_joinery()
	# 2026-12-20：旧木柱木枋门景（_moon_gate_portal）已随月洞门重建删除。
	# 2026-12-20 资产优化：程序化明式圈椅/条案换成 Poly Haven 中式罗汉榻
	# （chinese_sofa）与屏风（chinese_screen_panels）真实扫描件；条柜换为
	# 门厅同款白瓷盆栽（potted_plant_b），东西两侧对称；铜铃保留。
	# 2026-12-20 正殿净场：东西次间四件屏风/罗汉榻（属软装小装饰）撤出，给台座
	# 排位线让出完整侧间；只保留两角盆栽与铜钟。
	add_hero_asset("potted_plant_b_01", Vector3(-11.9, 0.0, -5.85), 0.0, {"name": "hero_hall_plant_w"})
	add_hero_asset("potted_plant_b_01", Vector3(11.9, 0.0, -5.85), 0.0, {"name": "hero_hall_plant_e"})
	_bronze_bell(Vector3(11.7, 0.0, 3.0))
	# 2026-12-20：正殿两壁的写意水墨挂轴（程序生成的“低质量字画”）连同阁楼上的
	# 五幅挂轴/横披全部删除；挂轴绘制函数一并移除，馆内不再生成任何假字画。
	# 2026-12-20：阁楼上的茶席、古琴、书架（_tea_table / _guqin / _bookcase×2）、
	# 阁楼书案与长凳随观景阁阁楼一并删除；月门前祭台上的香炉/烛台/花瓶组合也删除。
	# 后园水景、竹、石、亭与铺装全部由 _build_rear_garden 统一布置；
	# 这里不再重复摆放旧版的池、蕉、竹篱、碑与汀步。
	_disable_decor_shadows(architecture, arch_start)
	_disable_decor_shadows(theme_props, props_start)


## Casings, transoms, 挂落 and plaques: the pieces that make openings read as
## joinery rather than holes, and stop the large plaster fields from staying
## blank. Everything here is decor (shadow casting stays off).
func _build_joinery() -> void:
	# Stone architrave around the great hall opening + a lattice transom above.
	kit.door_frame(architecture, "hall_great_door", Vector3(0.0, 0.0, 4.0), 7.6, 6.0, 0.5,
		"dark_timber", 0.0, "stone_trim")
	_lattice_panel(Vector3(0.0, 5.58, 3.98), 7.2, 0.72, 0.0, "walnut")
	# 挂落 fascia under the portico lintel, one panel per bay.
	for bay in [[-9.2, -3.5], [-3.5, 3.5], [3.5, 9.2]]:
		var x0: float = bay[0]
		var x1: float = bay[1]
		var centre := (x0 + x1) * 0.5
		var span := (x1 - x0) - 0.42
		kit.slat_panel(architecture, "portico_fascia", Vector3(centre, 6.02, 4.52),
			Vector3(span, 0.34, 0.05), 0.05, 0.075, TIMBER, 0.0, true, false)
		kit.chamfer_box(architecture, "portico_fascia_rail", Vector3(centre, 6.22, 4.52),
			Vector3(span + 0.30, 0.10, 0.10), TIMBER, 0.012, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "portico_fascia_rail", Vector3(centre, 5.82, 4.52),
			Vector3(span + 0.30, 0.07, 0.08), "brass_dark", 0.008, false, Vector3.ZERO, false)
	# 正殿檐口由闭合屋面自有连续封檐与檐底；旧木挂落板（已在墙外浮空）删除。
	# Stone string course across the two plaster fields of the front wall.
	for side: float in [-1.0, 1.0]:
		var x0 := -13.0 if side < 0.0 else 3.9
		var x1 := -3.9 if side < 0.0 else 13.0
		kit.molding_run(architecture, "front_wall_course",
			Vector3(x0, 0.0, 4.26), Vector3(x1, 0.0, 4.26), 0.13, 0.05, "stone_trim", 4.28)
		# 横披窗 above the big wall screens.
		_lattice_panel(Vector3(side * 8.7, 5.35, 4.03), 3.3, 0.86, 0.0, "walnut")
	# 2026-12-20：山门「山水之间」馆名门牌（venue.json signs 的 gate_sign）连同
	# 木框、门簪、横档整组删除，山门只保留建筑本体，不再放馆名文字/牌子。
	# 2026-12-20：正殿/回廊墙上的小壁灯（射灯）按要求全部删除：hall_front_sconce
	# 原先卡在正殿大窗石套里、hall_side_sconce 悬在博古架上方、corridor_sconce
	# 压进回廊纸窗窗心、corridor_end_sconce 被章节牌盖住。只保留窗台石。
	# Side-wall window sills in the main hall.
	for side: float in [-1.0, 1.0]:
		for z: float in [-4.9, 1.5]:
			kit.chamfer_box(architecture, "hall_window_sill", Vector3(side * 12.63, 1.30, z),
				Vector3(0.16, 0.07, 2.14), "stone_trim", 0.008, false, Vector3.ZERO, false)
	# 门槛 stone threshold at the gate doorway.
	kit.chamfer_box(architecture, "gate_threshold", Vector3(0.0, 0.045, 13.12),
		Vector3(3.6, 0.09, 0.34), "stone_dark", 0.012, false, Vector3.ZERO, false)


func _disable_decor_shadows(root: Node3D, from_index: int) -> void:
	var children := root.get_children()
	for index in range(from_index, children.size()):
		_disable_mesh_shadows(children[index])


func _disable_mesh_shadows(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node: MeshInstance3D = node
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_mesh_shadows(child)

func _caisson_ceiling(center: Vector3) -> void:
	# 藻井: four stepped coffers that rise INTO the ceiling (叠涩入顶). The outer
	# and lowest ring hangs about a metre below the ceiling, each inner ring is
	# smaller and higher, and vertical fascia boards close every step so no
	# plaster shows through. Gilt edges, corner 斗拱, warm cove strips, an
	# octagonal top panel, a jade jewel and a hanging pendant finish it.
	var widths: Array[float] = [5.6, 4.2, 2.9, 1.8]
	var ring_height := 0.20
	var drop := 0.26
	var base_y := center.y - 1.00
	for index in range(widths.size()):
		var w := widths[index]
		var y := base_y + float(index) * drop
		var material := "dark_timber" if index % 2 == 0 else "walnut"
		kit.chamfer_box(architecture, "caisson_beam_n", Vector3(center.x, y, center.z - w * 0.5),
			Vector3(w + 0.24, ring_height, 0.24), material, 0.02, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "caisson_beam_s", Vector3(center.x, y, center.z + w * 0.5),
			Vector3(w + 0.24, ring_height, 0.24), material, 0.02, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "caisson_beam_w", Vector3(center.x - w * 0.5, y, center.z),
			Vector3(0.24, ring_height, w), material, 0.02, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "caisson_beam_e", Vector3(center.x + w * 0.5, y, center.z),
			Vector3(0.24, ring_height, w), material, 0.02, false, Vector3.ZERO, false)
		# Vertical riser boards between this ring and the next smaller one.
		if index < widths.size() - 1:
			var riser_half := w * 0.5 - 0.12
			var riser_h := drop + ring_height * 0.6
			var riser_y := y + riser_h * 0.5 - ring_height * 0.2
			for side: float in [-1.0, 1.0]:
				kit.chamfer_box(architecture, "caisson_riser",
					Vector3(center.x, riser_y, center.z + side * riser_half),
					Vector3(w - 0.24, riser_h, 0.05), "dark_timber", 0.008, false, Vector3.ZERO, false)
				kit.chamfer_box(architecture, "caisson_riser",
					Vector3(center.x + side * riser_half, riser_y, center.z),
					Vector3(0.05, riser_h, w - 0.24), "dark_timber", 0.008, false, Vector3.ZERO, false)
		if index < 2:
			# Warm cove strips recessed under the outer two rings: a dim amber
			# seam that reads as hidden 灯带 without a Light3D per ring.
			var cove_y := y - ring_height * 0.5 - 0.004
			for side: float in [-1.0, 1.0]:
				_box_material(architecture, "caisson_cove",
					Vector3(center.x, cove_y, center.z + side * (w * 0.5 - 0.17)),
					Vector3(w - 0.46, 0.008, 0.022), _cove_material())
				_box_material(architecture, "caisson_cove",
					Vector3(center.x + side * (w * 0.5 - 0.17), cove_y, center.z),
					Vector3(0.022, 0.008, w - 0.46), _cove_material())
			# Gilt line outside the cove on the two lowest rings.
			if index < 2:
				for side: float in [-1.0, 1.0]:
					kit.chamfer_box(architecture, "caisson_gilt",
						Vector3(center.x, cove_y - 0.012, center.z + side * (w * 0.5 - 0.08)),
						Vector3(w - 0.10, 0.024, 0.028), "brass_dark", 0.006, false, Vector3.ZERO, false)
					kit.chamfer_box(architecture, "caisson_gilt",
						Vector3(center.x + side * (w * 0.5 - 0.08), cove_y - 0.012, center.z),
						Vector3(0.028, 0.024, w - 0.10), "brass_dark", 0.006, false, Vector3.ZERO, false)
			# 斗拱 blocks in the four corners of the coffer.
			for corner_x: float in [-1.0, 1.0]:
				for corner_z: float in [-1.0, 1.0]:
					kit.chamfer_box(architecture, "caisson_bracket",
						Vector3(center.x + corner_x * w * 0.5, y - 0.17, center.z + corner_z * w * 0.5),
						Vector3(0.30, 0.18, 0.30), "brass_dark", 0.012, false, Vector3.ZERO, false)
	# Octagonal top panel, gilt ring, jewel and the hanging pendant.
	var top_y := base_y + float(widths.size() - 1) * drop + 0.12
	kit.detail_cylinder(architecture, "caisson_top", Vector3(center.x, top_y, center.z),
		1.02, 1.02, 0.10, "dark_timber", Vector3.ZERO, false, 8)
	kit.detail_cylinder(architecture, "caisson_top_gilt", Vector3(center.x, top_y - 0.06, center.z),
		0.92, 0.92, 0.014, "brass_dark", Vector3.ZERO, false, 24)
	var jewel := MeshInstance3D.new()
	jewel.name = "caisson_jewel"
	var jewel_mesh := SphereMesh.new()
	jewel_mesh.radius = 0.17
	jewel_mesh.height = 0.34
	jewel_mesh.radial_segments = 16
	jewel_mesh.rings = 8
	jewel.mesh = jewel_mesh
	jewel.material_override = kit.detail_material("jade_tile")
	jewel.position = Vector3(center.x, top_y - 0.24, center.z)
	jewel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(jewel)
	kit.detail_cylinder(architecture, "caisson_jewel_ring", Vector3(center.x, top_y - 0.12, center.z),
		0.24, 0.24, 0.03, "brass_dark", Vector3.ZERO, false, 16)
	kit.detail_cylinder(architecture, "caisson_pendant_cord", Vector3(center.x, top_y - 0.44, center.z),
		0.012, 0.012, 0.36, "red_lacquer", Vector3.ZERO, false, 6)
	for index in range(3):
		kit.detail_cylinder(architecture, "caisson_pendant_disc",
			Vector3(center.x, top_y - 0.64 - 0.055 * float(index), center.z),
			0.10 - 0.018 * float(index), 0.10 - 0.018 * float(index), 0.03, "brass_dark", Vector3.ZERO, false, 12)
	kit.detail_cylinder(architecture, "caisson_pendant_tassel", Vector3(center.x, top_y - 0.88, center.z),
		0.012, 0.045, 0.16, "red_lacquer", Vector3.ZERO, false, 6)
	# Four red cords with gilt beads hang from the outer ring.
	for side: float in [-1.0, 1.0]:
		kit.detail_cylinder(architecture, "caisson_cord",
			Vector3(center.x + side * 0.95, base_y - 0.24, center.z), 0.012, 0.012, 0.34,
			"red_lacquer", Vector3.ZERO, false, 6)
		kit.sphere(architecture, "caisson_bead", Vector3(center.x + side * 0.95, base_y - 0.43, center.z),
			0.045, "brass_dark")
	# Small warm fill inside the coffer so the stepped rings never go black.
	add_omni("caisson_fill", Vector3(center.x, base_y + 0.18, center.z), 0.50, 2.0, Color(1.0, 0.70, 0.42), false, false)


## 2026-12-20：参照苏州园林“地穴 / 砖细门套 / 内樘”做法重建月洞门：
##  · 3.8 m 方洞由四角补墙收成 r=1.90 的满月洞，补墙与墙身同厚（0.5 m）、同面；
##  · 洞口两面各嵌一圈 72 块放射楔形门套（4 mm 灰缝），截面起线：内圈圆珠阳线
##    （最高凸出 7.4 cm）→ 阴线凹槽 → 宽平带 → 外倒角，嵌进墙身 1.6 cm 收口；
##  · 墙厚洞壁（内樘）用青石圆筒包满，贯通前后门套；底部青石门槛（顶面比正殿
##    石台高 1.2 cm）＋园侧一级踏步；后墙两面墙脚加青砖勒脚（顶部压青石线）。
## 原“方形洞口 + 悬空 TorusMesh 石环 + 木柱木枋门景”整套删除。
const MOON_GATE_Z := -7.0
const MOON_GATE_R := 1.90
const MOON_GATE_WALL := 0.50
const MOON_GATE_RING_INNER := 1.878
const MOON_GATE_RING_BLOCKS := 72


func _build_moon_gate() -> void:
	var radius := MOON_GATE_R
	var center := Vector3(0.0, radius, MOON_GATE_Z)
	# 四角补墙（粉墙）：把方洞收成正圆，前后两面与墙身齐平。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 24
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner := Vector3(sx * radius, sy * radius, 0.0)
			var prev := Vector3(sx * radius, 0.0, 0.0)
			for i in range(1, steps + 1):
				var theta := (PI * 0.5) * float(i) / float(steps)
				var cur := Vector3(sx * radius * cos(theta), sy * radius * sin(theta), 0.0)
				for face in [1.0, -1.0]:
					var a := Vector3(corner.x, corner.y, face * MOON_GATE_WALL * 0.5)
					var b := Vector3(prev.x, prev.y, face * MOON_GATE_WALL * 0.5)
					var c := Vector3(cur.x, cur.y, face * MOON_GATE_WALL * 0.5)
					_add_moon_screen_tri(st, a, b, c, face)
				prev = cur
	var screen := MeshInstance3D.new()
	screen.name = "moon_gate_screen"
	screen.mesh = st.commit()
	screen.material_override = materials[PLASTER]
	screen.position = center
	architecture.add_child(screen)
	# 内樘圆筒 + 两面门套。
	_build_moon_reveal()
	_build_moon_ring_face(1.0, MOON_GATE_Z + MOON_GATE_WALL * 0.5)
	_build_moon_ring_face(-1.0, MOON_GATE_Z - MOON_GATE_WALL * 0.5)
	# 青石门槛：顶面 0.162（正殿石台 0.15 之上 1.2 cm），南北各探出墙身；园侧一级踏步。
	kit.chamfer_box(architecture, "moon_gate_sill", Vector3(0.0, 0.081, -7.035),
		Vector3(3.30, 0.162, 0.67), "stone_limestone", 0.016, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "moon_gate_step", Vector3(0.0, 0.052, -7.52),
		Vector3(2.92, 0.104, 0.30), "stone_limestone", 0.012, false, Vector3.ZERO, false)
	# 后墙青砖勒脚（两面）：高 0.34 m，顶部压一道青石起线；正殿侧从台面 0.15 起，
	# 后园侧从地面 0.0 起。
	for side: float in [1.0, -1.0]:
		var face_z := MOON_GATE_Z + side * MOON_GATE_WALL * 0.5
		var base_y := 0.15 if side > 0.0 else 0.0
		var zc := face_z + side * 0.022
		# 门洞两侧各一段（|x| 2.22..12.95），不横穿月洞门开口。
		for xside: float in [-1.0, 1.0]:
			kit.chamfer_box(architecture, "rear_wall_plinth", Vector3(xside * 7.585, base_y + 0.17, zc),
				Vector3(10.73, 0.34, 0.046), "ch_qingbrick", 0.008, false, Vector3.ZERO, false)
			kit.chamfer_box(architecture, "rear_wall_plinth_line", Vector3(xside * 7.585, base_y + 0.354, zc + side * 0.012),
				Vector3(10.73, 0.040, 0.064), "ch_qingshi", 0.006, false, Vector3.ZERO, false)


func _moon_ring_profile() -> Array:
	# 门套截面：Vector2(半径, 凸出墙面的高度)，从内缘到外缘；负值表示嵌进墙身。
	var inner := MOON_GATE_RING_INNER
	return [
		Vector2(inner + 0.000, 0.062), Vector2(inner + 0.012, 0.074),
		Vector2(inner + 0.044, 0.071), Vector2(inner + 0.064, 0.047),
		Vector2(inner + 0.076, 0.034), Vector2(inner + 0.090, 0.050),
		Vector2(inner + 0.102, 0.058), Vector2(inner + 0.252, 0.056),
		Vector2(inner + 0.270, 0.043), Vector2(inner + 0.286, 0.018),
		Vector2(inner + 0.292, -0.016),
	]


func _moon_profile_normals(profile: Array) -> Array:
	var normals: Array = []
	var count := profile.size()
	for i in range(count):
		var prev: Vector2 = profile[maxi(i - 1, 0)]
		var next: Vector2 = profile[mini(i + 1, count - 1)]
		var tangent := (next - prev).normalized()
		var n := Vector2(-tangent.y, tangent.x)
		if n.length() < 0.01:
			n = Vector2(0.0, 1.0)
		normals.append(n.normalized())
	return normals


func _build_moon_ring_face(face_sign: float, z_wall: float) -> void:
	var profile := _moon_ring_profile()
	var pnormals := _moon_profile_normals(profile)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cy := MOON_GATE_R
	var block_step := TAU / float(MOON_GATE_RING_BLOCKS)
	var half_gap := 0.0011  # ≈4 mm 灰缝
	for k in range(MOON_GATE_RING_BLOCKS):
		var a0 := float(k) * block_step + half_gap
		var a1 := float(k + 1) * block_step - half_gap
		# 正立面：线脚截面沿圆弧扫掠。
		for i in range(profile.size() - 1):
			var q0: Vector2 = profile[i]
			var q1: Vector2 = profile[i + 1]
			var n0: Vector2 = pnormals[i]
			var n1: Vector2 = pnormals[i + 1]
			var p00 := Vector3(cos(a0) * q0.x, cy + sin(a0) * q0.x, z_wall + face_sign * q0.y)
			var p10 := Vector3(cos(a1) * q0.x, cy + sin(a1) * q0.x, z_wall + face_sign * q0.y)
			var p01 := Vector3(cos(a0) * q1.x, cy + sin(a0) * q1.x, z_wall + face_sign * q1.y)
			var p11 := Vector3(cos(a1) * q1.x, cy + sin(a1) * q1.x, z_wall + face_sign * q1.y)
			var n00 := Vector3(cos(a0) * n0.x, sin(a0) * n0.x, face_sign * n0.y).normalized()
			var n10 := Vector3(cos(a1) * n0.x, sin(a1) * n0.x, face_sign * n0.y).normalized()
			var n01 := Vector3(cos(a0) * n1.x, sin(a0) * n1.x, face_sign * n1.y).normalized()
			var n11 := Vector3(cos(a1) * n1.x, sin(a1) * n1.x, face_sign * n1.y).normalized()
			var want := (n00 + n10 + n01 + n11).normalized()
			_add_moon_quad(st, p00, p10, p11, p01, n00, n10, n11, n01, want)
		# 两端放射状切面（灰缝侧壁）：从墙面起沿截面收口。
		for end_index in range(2):
			var ang := a0 if end_index == 0 else a1
			var want_side := Vector3(-sin(ang), cos(ang), 0.0) * (-1.0 if end_index == 0 else 1.0)
			for i in range(profile.size() - 1):
				var q0: Vector2 = profile[i]
				var q1: Vector2 = profile[i + 1]
				var p0 := Vector3(cos(ang) * q0.x, cy + sin(ang) * q0.x, z_wall + face_sign * maxf(q0.y, 0.0))
				var p1 := Vector3(cos(ang) * q1.x, cy + sin(ang) * q1.x, z_wall + face_sign * maxf(q1.y, 0.0))
				var b0 := Vector3(cos(ang) * q0.x, cy + sin(ang) * q0.x, z_wall)
				var b1 := Vector3(cos(ang) * q1.x, cy + sin(ang) * q1.x, z_wall)
				_add_moon_quad(st, b0, p0, p1, b1, want_side, want_side, want_side, want_side, want_side)
	var instance := MeshInstance3D.new()
	instance.name = kit._unique_name("moon_gate_ring")
	instance.mesh = st.commit()
	instance.material_override = materials["ch_qingshi"]
	architecture.add_child(instance)


func _build_moon_reveal() -> void:
	# 墙厚洞壁（内樘）：半径 1.88 的青石圆筒，贯通前后门套，法线朝圆洞中心。
	var r := MOON_GATE_RING_INNER + 0.002
	var z0 := MOON_GATE_Z + MOON_GATE_WALL * 0.5 + 0.074
	var z1 := MOON_GATE_Z - MOON_GATE_WALL * 0.5 - 0.074
	var cy := MOON_GATE_R
	var segs := 96
	var rows := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(segs):
		var a0 := TAU * float(k) / float(segs)
		var a1 := TAU * float(k + 1) / float(segs)
		var n0 := Vector3(-cos(a0), -sin(a0), 0.0)
		var n1 := Vector3(-cos(a1), -sin(a1), 0.0)
		for row in range(rows):
			var za := lerpf(z0, z1, float(row) / float(rows))
			var zb := lerpf(z0, z1, float(row + 1) / float(rows))
			var p00 := Vector3(cos(a0) * r, cy + sin(a0) * r, za)
			var p10 := Vector3(cos(a1) * r, cy + sin(a1) * r, za)
			var p01 := Vector3(cos(a0) * r, cy + sin(a0) * r, zb)
			var p11 := Vector3(cos(a1) * r, cy + sin(a1) * r, zb)
			var want := (n0 + n1).normalized()
			_add_moon_quad(st, p00, p10, p11, p01, n0, n1, n1, n0, want)
	var instance := MeshInstance3D.new()
	instance.name = "moon_gate_reveal"
	instance.mesh = st.commit()
	instance.material_override = materials["ch_qingshi_dark"]
	architecture.add_child(instance)


func _add_moon_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, want: Vector3) -> void:
	var face := (b - a).cross(c - a)
	if face.length() < 0.0000001:
		face = (c - a).cross(d - a)
	# Godot 的正面是顺时针：叉积应背向观察者（dot(want) < 0），否则翻转。
	if face.dot(want) > 0.0:
		var tmp_p := b
		b = d
		d = tmp_p
		var tmp_n := nb
		nb = nd
		nd = tmp_n
	_add_moon_smooth_tri(st, a, b, c, na, nb, nc, want)
	_add_moon_smooth_tri(st, a, c, d, na, nc, nd, want)


func _add_moon_smooth_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, want: Vector3) -> void:
	var face := (b - a).cross(c - a)
	if face.dot(want) > 0.0:
		var tmp_p := b
		b = c
		c = tmp_p
		var tmp_n := nb
		nb = nc
		nc = tmp_n
		face = -face
	if face.length() < 0.0000001:
		return
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.add_vertex(c)


func _add_moon_screen_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, face: float) -> void:
	# 粉墙补墙四面朝外；Godot 正面为顺时针，叉积法线应与朝向相反。
	var cross := (b - a).cross(c - a)
	if cross.z * face > 0.0:
		var tmp := b
		b = c
		c = tmp
	var normal := Vector3(0.0, 0.0, face)
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)



func _ming_chair(position: Vector3, yaw: float) -> void:
	var group := Node3D.new()
	group.name = "ming_chair"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	# 2026-12-20：明式灯挂椅重做——座面倒角、束腰、坐垫、四腿、前后枨、
	# 扶手立柱、靠背三段、搭脑与扶手都分开建，不再是八个方盒拼的凳子。
	kit.chamfer_box(group, "chair_seat", Vector3(0.0, 0.455, 0.0), Vector3(0.54, 0.075, 0.52), "walnut", 0.022, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "chair_cushion", Vector3(0.0, 0.503, 0.0), Vector3(0.40, 0.03, 0.38), CH_CLOTH, 0.014, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "chair_apron_z", Vector3(0.0, 0.385, side * 0.235), Vector3(0.49, 0.06, 0.03), "walnut", 0.008, false, Vector3.ZERO, false)
		kit.chamfer_box(group, "chair_apron_x", Vector3(side * 0.25, 0.385, 0.0), Vector3(0.03, 0.06, 0.44), "walnut", 0.008, false, Vector3.ZERO, false)
		for sz: float in [-1.0, 1.0]:
			kit.chamfer_box(group, "chair_leg", Vector3(side * 0.225, 0.22, sz * 0.21), Vector3(0.055, 0.44, 0.055), "walnut", 0.012, false, Vector3.ZERO, false)
			kit.chamfer_box(group, "chair_foot", Vector3(side * 0.225, 0.026, sz * 0.21), Vector3(0.068, 0.05, 0.068), "walnut", 0.012, false, Vector3.ZERO, false)
			kit.chamfer_box(group, "chair_side_stretcher", Vector3(0.0, 0.15, sz * 0.21), Vector3(0.45, 0.042, 0.032), "walnut", 0.01, false, Vector3.ZERO, false)
		kit.chamfer_box(group, "chair_stretcher", Vector3(side * 0.225, 0.19, 0.0), Vector3(0.032, 0.042, 0.42), "walnut", 0.01, false, Vector3.ZERO, false)
		# 扶手与三根立柱
		kit.chamfer_box(group, "chair_arm_post_front", Vector3(side * 0.25, 0.575, -0.19), Vector3(0.052, 0.26, 0.052), "walnut", 0.012, false, Vector3.ZERO, false)
		kit.chamfer_box(group, "chair_arm_post_back", Vector3(side * 0.24, 0.76, 0.235), Vector3(0.055, 0.62, 0.055), "walnut", 0.012, false, Vector3.ZERO, false)
		kit.chamfer_box(group, "chair_arm", Vector3(side * 0.25, 0.69, 0.02), Vector3(0.052, 0.05, 0.46), "walnut", 0.016, false, Vector3.ZERO, false)
		kit.chamfer_box(group, "chair_back_spindle", Vector3(side * 0.125, 0.86, 0.238), Vector3(0.032, 0.38, 0.028), "walnut", 0.008, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "chair_back_splat", Vector3(0.0, 0.88, 0.236), Vector3(0.20, 0.46, 0.034), "walnut_light", 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "chair_back_rail", Vector3(0.0, 1.105, 0.236), Vector3(0.47, 0.075, 0.055), "walnut", 0.022, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "chair_crest", Vector3(0.0, 1.16, 0.236), Vector3(0.25, 0.055, 0.058), "walnut", 0.018, false, Vector3.ZERO, false)


func _ming_table(position: Vector3) -> void:
	# 2026-12-20：明式夹头榫条案重做。原先 0.48 m 高的矮台加四条细腿，
	# 现在按坐具高度回到 0.72 m，有束腰、牙条、侧枨、管脚枨和托泥。
	kit.chamfer_box(theme_props, "tea_table_top", position + Vector3(0.0, 0.72, 0.0), Vector3(0.66, 0.06, 1.18), "walnut", 0.018, false, Vector3.ZERO, false)
	kit.box(theme_props, "tea_table_waist", position + Vector3(0.0, 0.675, 0.0), Vector3(0.60, 0.035, 1.10), "walnut", false)
	kit.chamfer_box(theme_props, "tea_table_apron_front", position + Vector3(0.0, 0.61, -0.54), Vector3(0.56, 0.10, 0.035), "walnut", 0.01, false, Vector3.ZERO, false)
	kit.chamfer_box(theme_props, "tea_table_apron_back", position + Vector3(0.0, 0.61, 0.54), Vector3(0.56, 0.10, 0.035), "walnut", 0.01, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(theme_props, "tea_table_apron_side", position + Vector3(side * 0.30, 0.61, 0.0), Vector3(0.035, 0.10, 1.04), "walnut", 0.01, false, Vector3.ZERO, false)
		for sz: float in [-1.0, 1.0]:
			kit.chamfer_box(theme_props, "tea_table_leg", position + Vector3(side * 0.265, 0.325, sz * 0.50), Vector3(0.06, 0.63, 0.06), "walnut", 0.012, false, Vector3.ZERO, false)
			kit.chamfer_box(theme_props, "tea_table_foot", position + Vector3(side * 0.265, 0.035, sz * 0.50), Vector3(0.075, 0.06, 0.075), "walnut", 0.01, false, Vector3.ZERO, false)
		kit.chamfer_box(theme_props, "tea_table_long_stretcher", position + Vector3(side * 0.265, 0.16, 0.0), Vector3(0.032, 0.04, 0.98), "walnut", 0.01, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(theme_props, "tea_table_cross_stretcher", position + Vector3(0.0, 0.23, side * 0.50), Vector3(0.52, 0.04, 0.032), "walnut", 0.01, false, Vector3.ZERO, false)
	# 案面茶具：小茶盘、紫砂壶、三个白瓷杯
	kit.chamfer_box(theme_props, "tea_tray", position + Vector3(0.0, 0.758, 0.04), Vector3(0.44, 0.02, 0.30), CH_WEATHER_WOOD, 0.008, false, Vector3.ZERO, false)
	kit.sphere(theme_props, "tea_pot", position + Vector3(0.02, 0.82, -0.02), 0.085, "bronze_green")
	kit.cylinder(theme_props, "tea_pot_neck", position + Vector3(0.02, 0.90, -0.02), 0.032, 0.04, "bronze_green", false, Vector3.ZERO, false, 10)
	kit.sphere(theme_props, "tea_pot_lid", position + Vector3(0.02, 0.93, -0.02), 0.026, "bronze_green")
	for cup in [Vector3(-0.20, 0.80, 0.12), Vector3(-0.08, 0.80, 0.20), Vector3(0.21, 0.80, 0.10)]:
		kit.cylinder(theme_props, "tea_cup", position + cup, 0.042, 0.06, "plinth_white", false, Vector3.ZERO, false, 12)


func _bronze_bell(base: Vector3) -> void:
	var group := Node3D.new()
	group.name = "bronze_bell"
	group.position = base
	architecture.add_child(group)
	kit.box(group, "bell_base", Vector3(0.0, 0.14, 0.0), Vector3(0.9, 0.28, 0.7), "stone_dark", false)
	kit.add_collision_transform(base + Vector3(0.0, 0.14, 0.0), Basis(), Vector3(0.9, 0.28, 0.7), "bell_base")
	for side: float in [-1.0, 1.0]:
		kit.box(group, "bell_post", Vector3(side * 0.36, 1.25, 0.0), Vector3(0.12, 2.2, 0.12), "dark_timber", false)
	kit.box(group, "bell_beam", Vector3(0.0, 2.32, 0.0), Vector3(0.98, 0.16, 0.16), "dark_timber", false)
	kit.cylinder(group, "bell_body", Vector3(0.0, 1.8, 0.0), 0.3, 0.72, "bronze_green", false, Vector3.ZERO, true, 16)
	kit.cylinder(group, "bell_mouth", Vector3(0.0, 1.44, 0.0), 0.36, 0.08, "brass_dark", false, Vector3.ZERO, true, 16)
	kit.sphere(group, "bell_handle", Vector3(0.0, 2.2, 0.0), 0.12, "bronze_green")


func _bamboo_fence(z: float, x_start: float, x_end: float) -> void:
	# Low bamboo fence along the garden wall base, one MultiMesh draw.
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.032
	post_mesh.bottom_radius = 0.038
	post_mesh.height = 1.0
	post_mesh.radial_segments = 6
	post_mesh.rings = 1
	var transforms: Array[Transform3D] = []
	var count := int(absf(x_end - x_start) / 0.24)
	for index in range(count):
		var x := x_start + 0.24 * float(index) + 0.12
		var height := 0.78 + 0.06 * sin(float(index) * 1.7)
		transforms.append(Transform3D(Basis.from_scale(Vector3(1.0, height, 1.0)), Vector3(x, height * 0.5, z)))
	kit.multimesh("garden_fence_posts", post_mesh, "tree_bark_light", transforms, false)
	for level in range(2):
		kit.beam_between("garden_fence_rail", Vector3(x_start, 0.34 + float(level) * 0.28, z), Vector3(x_end, 0.34 + float(level) * 0.28, z), 0.035, "tree_bark_light", false, 0.04)


# ---------------------------------------------------------------------------
# Chinese detail helpers.
# ---------------------------------------------------------------------------


## 2026-12-20：带凹曲坡面、檐角起翘、戗脊和檐椽的中式四坡顶。
## 取代原来的 kit.hip_roof（四个三角面、无起翘、无檐下结构）。只生成屋面
## 壳体与檐口/戗脊/椽尾，不生成正脊，调用点原有的正脊、脊饰和脊端构件保留。
func _chinese_roof(
	node_name: String,
	center: Vector3,
	width: float,
	depth: float,
	height: float,
	ridge_ratio: float = 0.52,
	yaw: float = 0.0,
	eave_lift: float = 0.38,
	ornate: bool = true,
	material_key: String = ROOF,
	back_rafters: bool = true
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 14
	var nt := 6
	var half_w := width * 0.5
	var half_d := depth * 0.5
	var ridge_half := clampf(ridge_ratio, 0.12, 0.88) * half_w
	var thickness := clampf(height * 0.065, 0.11, 0.22)
	for zsign: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				var p00 := _ch_roof_slope_point(u0, t0, zsign, half_w, half_d, ridge_half, height, eave_lift)
				var p10 := _ch_roof_slope_point(u1, t0, zsign, half_w, half_d, ridge_half, height, eave_lift)
				var p01 := _ch_roof_slope_point(u0, t1, zsign, half_w, half_d, ridge_half, height, eave_lift)
				var p11 := _ch_roof_slope_point(u1, t1, zsign, half_w, half_d, ridge_half, height, eave_lift)
				_ch_roof_quad(st, p00, p10, p01, p11)
	for xside: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				var p00 := _ch_roof_hip_point(u0, t0, xside, half_w, half_d, ridge_half, height, eave_lift)
				var p10 := _ch_roof_hip_point(u1, t0, xside, half_w, half_d, ridge_half, height, eave_lift)
				var p01 := _ch_roof_hip_point(u0, t1, xside, half_w, half_d, ridge_half, height, eave_lift)
				var p11 := _ch_roof_hip_point(u1, t1, xside, half_w, half_d, ridge_half, height, eave_lift)
				_ch_roof_quad(st, p00, p10, p01, p11)
	# 檐口封边：沿真实檐口曲线从瓦面边缘闭合到板底，转角不断开。
	for zsign: float in [-1.0, 1.0]:
		for iu in range(nu):
			var u0 := float(iu) / float(nu)
			var u1 := float(iu + 1) / float(nu)
			var a := _ch_roof_slope_point(u0, 0.0, zsign, half_w, half_d, ridge_half, height, eave_lift)
			var b := _ch_roof_slope_point(u1, 0.0, zsign, half_w, half_d, ridge_half, height, eave_lift)
			var c := b - Vector3(0.0, thickness, 0.0)
			var d := a - Vector3(0.0, thickness, 0.0)
			_ch_roof_eave_quad(st, a, b, c, d, Vector3(0.0, 0.0, zsign))
	for xside: float in [-1.0, 1.0]:
		for iu in range(nu):
			var u0 := float(iu) / float(nu)
			var u1 := float(iu + 1) / float(nu)
			var a := _ch_roof_hip_point(u0, 0.0, xside, half_w, half_d, ridge_half, height, eave_lift)
			var b := _ch_roof_hip_point(u1, 0.0, xside, half_w, half_d, ridge_half, height, eave_lift)
			var c := b - Vector3(0.0, thickness, 0.0)
			var d := a - Vector3(0.0, thickness, 0.0)
			_ch_roof_eave_quad(st, a, b, c, d, Vector3(xside, 0.0, 0.0))
	var mesh := st.commit()
	var instance := MeshInstance3D.new()
	instance.name = kit._unique_name(node_name)
	instance.mesh = mesh
	instance.material_override = materials.get(material_key)
	instance.position = center
	instance.rotation.y = yaw
	architecture.add_child(instance)
	# 屋面板底：与瓦面同形，整体下移一个板厚，双面木望板把檐下彻底封闭。
	var under_st := SurfaceTool.new()
	under_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zsign: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				var p00 := _ch_roof_slope_point(u0, t0, zsign, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				var p10 := _ch_roof_slope_point(u1, t0, zsign, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				var p01 := _ch_roof_slope_point(u0, t1, zsign, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				var p11 := _ch_roof_slope_point(u1, t1, zsign, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				_ch_roof_quad_down(under_st, p00, p10, p01, p11)
	for xside: float in [-1.0, 1.0]:
		for iu in range(nu):
			for it in range(nt):
				var u0 := float(iu) / float(nu)
				var u1 := float(iu + 1) / float(nu)
				var t0 := float(it) / float(nt)
				var t1 := float(it + 1) / float(nt)
				var p00 := _ch_roof_hip_point(u0, t0, xside, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				var p10 := _ch_roof_hip_point(u1, t0, xside, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				var p01 := _ch_roof_hip_point(u0, t1, xside, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				var p11 := _ch_roof_hip_point(u1, t1, xside, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, thickness, 0.0)
				_ch_roof_quad_down(under_st, p00, p10, p01, p11)
	var under_mesh := under_st.commit()
	var under := MeshInstance3D.new()
	under.name = kit._unique_name(node_name + "_soffit")
	under.mesh = under_mesh
	# 远景屋面从地面或园内仰看时主要看到板底；远景不再用浅木色檐底，
	# 否则一整片浅色仰视面会被读成“白屋顶”，改用同一块深灰瓦色。
	under.material_override = materials.get(CH_FAR_ROOF if material_key == CH_FAR_ROOF else ("vista_soffit" if material_key == "vista_roof" else CH_SOFFIT))
	under.position = center
	under.rotation.y = yaw
	architecture.add_child(under)
	if not ornate:
		return instance
	var basis := Basis(Vector3.UP, yaw)
	# 戗脊沿真实戗脊曲线分段贴在瓦面上；不再另加悬空翘角杆和正脊细杆。
	var hip_segments := 4
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var u_corner := 0.0 if sz < 0.0 else 1.0
			var prev := _ch_roof_hip_point(u_corner, 0.0, sx, half_w, half_d, ridge_half, height, eave_lift) + Vector3(0.0, 0.06, 0.0)
			for seg in range(1, hip_segments + 1):
				var t := float(seg) / float(hip_segments)
				var cur := _ch_roof_hip_point(u_corner, t, sx, half_w, half_d, ridge_half, height, eave_lift) + Vector3(0.0, 0.06, 0.0)
				kit.beam_between(node_name + "_hip_ridge", center + basis * prev, center + basis * cur, 0.11, material_key, false, 0.12)
				prev = cur
	# 檐椽贴在已闭合的檐底板下：外端随檐口起翘，内端沿坡面抬高，不再悬空。
	if half_d > 1.0 and half_w > 1.4:
		var off := thickness + 0.032
		var t_out := clampf(0.14 / half_d, 0.02, 0.25)
		var t_in := clampf(1.0 - 1.0 / half_d, t_out + 0.05, 0.90)
		var count_x := maxi(3, int(ceil(width / 0.88)))
		for zsign: float in [-1.0, 1.0]:
			if zsign < 0.0 and not back_rafters:
				continue
			for i in range(count_x):
				var ux := lerpf(0.07, 0.93, (float(i) + 0.5) / float(count_x))
				var po_x := _ch_roof_slope_point(ux, t_out, zsign, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, off, 0.0)
				var pi_x := _ch_roof_slope_point(ux, t_in, zsign, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, off, 0.0)
				kit.beam_between(node_name + "_rafter_tail", center + basis * po_x, center + basis * pi_x, 0.058, CH_WEATHER_WOOD, false, 0.06)
		var count_z := maxi(2, int(ceil(depth / 0.95)))
		for xside: float in [-1.0, 1.0]:
			for i in range(count_z):
				var uz := lerpf(0.07, 0.93, (float(i) + 0.5) / float(count_z))
				var po_z := _ch_roof_hip_point(uz, t_out, xside, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, off, 0.0)
				var pi_z := _ch_roof_hip_point(uz, t_in, xside, half_w, half_d, ridge_half, height, eave_lift) - Vector3(0.0, off, 0.0)
				kit.beam_between(node_name + "_rafter_tail_side", center + basis * po_z, center + basis * pi_z, 0.058, CH_WEATHER_WOOD, false, 0.06)
	return instance


func _ch_roof_slope_point(u: float, t: float, zsign: float, half_w: float, half_d: float, ridge_half: float, height: float, eave_lift: float) -> Vector3:
	var x_eave := lerpf(-half_w, half_w, u)
	var x_ridge := lerpf(-ridge_half, ridge_half, u)
	var x := lerpf(x_eave, x_ridge, t)
	var z := zsign * half_d * (1.0 - t)
	var y := height * pow(t, 1.55) + eave_lift * pow(absf(2.0 * u - 1.0), 6.0) * pow(1.0 - t, 2.5)
	return Vector3(x, y, z)


func _ch_roof_hip_point(u: float, t: float, xside: float, half_w: float, half_d: float, ridge_half: float, height: float, eave_lift: float) -> Vector3:
	var z_eave := lerpf(-half_d, half_d, u)
	var x := xside * lerpf(half_w, ridge_half, t)
	var z := z_eave * (1.0 - t)
	var y := height * pow(t, 1.55) + eave_lift * pow(absf(2.0 * u - 1.0), 6.0) * pow(1.0 - t, 2.5)
	return Vector3(x, y, z)


func _ch_roof_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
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


func _ch_roof_quad_down(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.y > 0.0:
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


func _ch_roof_eave_quad(st: SurfaceTool, top0: Vector3, top1: Vector3, bot0: Vector3, bot1: Vector3, normal: Vector3) -> void:
	# top0/top1 = top edge pair; bot0/bot1 = matching underside edge pair.
	st.set_normal(normal)
	st.add_vertex(top0)
	st.set_normal(normal)
	st.add_vertex(top1)
	st.set_normal(normal)
	st.add_vertex(bot1)
	st.set_normal(normal)
	st.add_vertex(top0)
	st.set_normal(normal)
	st.add_vertex(bot1)
	st.set_normal(normal)
	st.add_vertex(bot0)


func _hip_ridges(center: Vector3, width: float, depth: float, height: float, ridge_ratio: float, rotation_y: float, material_key: String) -> void:
	var basis := Basis(Vector3.UP, rotation_y)
	var half_w := width * 0.5
	var half_d := depth * 0.5
	var ridge_x := half_w * clampf(ridge_ratio, 0.0, 0.95)
	var top_y := height
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var eave := center + basis * Vector3(sx * half_w, 0.02, sz * half_d)
			var ridge := center + basis * Vector3(sx * ridge_x, top_y, 0.0)
			kit.beam_between("hip_ridge", eave, ridge, 0.15, material_key, false, 0.18)
	# Eave fascia strips along the four edges.
	kit.beam_between("roof_eave", center + basis * Vector3(-half_w, 0.04, half_d), center + basis * Vector3(half_w, 0.04, half_d), 0.18, material_key, false, 0.24)
	kit.beam_between("roof_eave", center + basis * Vector3(-half_w, 0.04, -half_d), center + basis * Vector3(half_w, 0.04, -half_d), 0.18, material_key, false, 0.24)


func _lattice_panel(position: Vector3, width: float, height: float, yaw: float, material_key: String) -> Node3D:
	# 隔扇/槛窗: timber stiles and rails, a translucent paper sheet recessed
	# behind them and real batched lattice bars. This replaces the former
	# "dark board with pale rectangles" stand-in on every wall.
	var group := Node3D.new()
	group.name = "lattice_screen"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	architecture.add_child(group)
	var frame := 0.075
	var depth := 0.10
	for side_x: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "lattice_stile", Vector3(side_x * (width * 0.5 - frame * 0.5), 0.0, 0.0),
			Vector3(frame, height, depth), TIMBER, 0.012, false, Vector3.ZERO, false)
	for side_y: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "lattice_rail", Vector3(0.0, side_y * (height * 0.5 - frame * 0.5), 0.0),
			Vector3(width - frame * 2.0, frame, depth), TIMBER, 0.012, false, Vector3.ZERO, false)
	var inner_width := width - frame * 2.0
	var inner_height := height - frame * 2.0
	_screen_paper(group, Vector3(0.0, 0.0, -0.018), inner_width, inner_height)
	var kick_height := height * 0.22 if height > 2.4 else 0.0
	var lattice_height := inner_height - kick_height
	var cell_size := clampf(inner_width / 4.2, 0.18, 0.32)
	kit.lattice_panel(group, "lattice_bars", Vector3(0.0, kick_height * 0.5, 0.03),
		Vector3(inner_width, lattice_height, 0.03), Vector2(cell_size, cell_size * 1.15), 0.026, 0.03,
		material_key, 0.0, false)
	# 裙板: the solid lower panel of a tall 隔扇, framed by a bead moulding.
	if kick_height > 0.01:
		kit.chamfer_box(group, "lattice_kick", Vector3(0.0, -height * 0.5 + frame + kick_height * 0.5, 0.022),
			Vector3(inner_width, kick_height, 0.05), "dark_timber", 0.010, false, Vector3.ZERO, false)
		kit.chamfer_box(group, "lattice_kick_bead", Vector3(0.0, -height * 0.5 + frame + kick_height, 0.048),
			Vector3(inner_width, 0.035, 0.02), "brass_dark", 0.006, false, Vector3.ZERO, false)
	return group

func _bamboo_cluster(position: Vector3, stalk_count: int, height: float) -> void:
	var trunk_transforms: Array[Transform3D] = []
	var node_transforms: Array[Transform3D] = []
	var leaf_transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(position.x * 97.0 + position.z * 131.0 + stalk_count)
	for index in range(stalk_count):
		var offset := Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.7, 0.7))
		var h := height * rng.randf_range(0.75, 1.15)
		var scale := Vector3(1.0, h / 3.2, 1.0)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(scale)
		trunk_transforms.append(Transform3D(basis, position + offset + Vector3(0.0, h * 0.5, 0.0)))
		for node_index in range(4):
			var node_y := h * (0.22 + 0.19 * float(node_index))
			node_transforms.append(Transform3D(Basis(Vector3.UP, 0.0), position + offset + Vector3(0.0, node_y, 0.0)))
		for leaf in range(52):
			var lpos := position + offset + Vector3(rng.randf_range(-0.75, 0.75), h * rng.randf_range(0.50, 1.02), rng.randf_range(-0.75, 0.75))
			var ls := rng.randf_range(0.42, 0.78)
			var leaf_basis := Basis.from_euler(Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(0.0, TAU), rng.randf_range(-0.8, 0.8))).scaled(Vector3(ls, ls, ls))
			leaf_transforms.append(Transform3D(leaf_basis, lpos))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.045
	trunk.bottom_radius = 0.065
	trunk.height = 3.2
	trunk.radial_segments = 6
	kit.multimesh("bamboo_trunks", trunk, BARK, trunk_transforms)
	var node_mesh := CylinderMesh.new()
	node_mesh.top_radius = 0.075
	node_mesh.bottom_radius = 0.075
	node_mesh.height = 0.028
	node_mesh.radial_segments = 8
	if not node_transforms.is_empty():
		kit.multimesh("bamboo_nodes", node_mesh, "dark_timber", node_transforms)
	# Hundreds of small leaf cards read as bamboo foliage close to the camera.
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.14, 0.30)
	var light_transforms: Array[Transform3D] = []
	for index in range(leaf_transforms.size()):
		if rng.randf() < 0.35:
			light_transforms.append(leaf_transforms[index])
	kit.multimesh("bamboo_leaves", leaf_mesh, "leaf_card", leaf_transforms)
	if not light_transforms.is_empty():
		kit.multimesh("bamboo_leaves_light", leaf_mesh, "leaf_card_light", light_transforms)


func _stone_lantern(base: Vector3) -> void:
	# 石灯笼: plinth, shaft with a shoulder ring, fire box on four posts, layered
	# stone roof and a carved finial.
	kit.chamfer_box(architecture, "garden_lantern_base", base + Vector3(0.0, 0.09, 0.0),
		Vector3(0.72, 0.18, 0.72), "stone_base", 0.016, false, Vector3.ZERO, false)
	kit.detail_cylinder(architecture, "garden_lantern_shaft", base + Vector3(0.0, 0.58, 0.0),
		0.13, 0.17, 0.80, "stone_limestone", Vector3.ZERO, false, 8)
	kit.chamfer_box(architecture, "garden_lantern_platform", base + Vector3(0.0, 1.02, 0.0),
		Vector3(0.66, 0.10, 0.66), "stone_dark", 0.012, false, Vector3.ZERO, false)
	_cylinder_material(architecture, "garden_lantern_glow", base + Vector3(0.0, 1.33, 0.0),
		0.20, 0.20, 0.44, _lamp_paper_material(), Vector3.ZERO, 6)
	for index in range(4):
		var angle := TAU * float(index) / 4.0 + PI * 0.25
		kit.chamfer_box(architecture, "garden_lantern_post",
			base + Vector3(cos(angle) * 0.23, 1.33, sin(angle) * 0.23),
			Vector3(0.07, 0.50, 0.07), "dark_timber", 0.006, false, Vector3.ZERO, false)
	kit.detail_cylinder(architecture, "garden_lantern_roof", base + Vector3(0.0, 1.62, 0.0),
		0.02, 0.46, 0.20, ROOF, Vector3.ZERO, false, 6)
	kit.detail_cylinder(architecture, "garden_lantern_roof_band", base + Vector3(0.0, 1.52, 0.0),
		0.48, 0.48, 0.05, "stone_dark", Vector3.ZERO, false, 6)
	kit.sphere(architecture, "garden_lantern_finial", base + Vector3(0.0, 1.78, 0.0), 0.09, "stone_limestone")
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "garden_lantern_wing",
			base + Vector3(side * 0.48, 1.58, 0.0), Vector3(0.20, 0.05, 0.24), "stone_limestone", 0.008, false, Vector3.ZERO, false)


# ---------------------------------------------------------------------------
# Batched lanterns, paper screens and joinery helpers.
# ---------------------------------------------------------------------------

func _screen_paper_material() -> StandardMaterial3D:
	if _paper_material_cache.has("screen"):
		return _paper_material_cache["screen"] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(CH_TEX_ROOT + "ch_paper/albedo.jpg") as Texture2D
	material.albedo_color = Color(0.92, 0.87, 0.76)
	material.roughness = 0.96
	material.metallic = 0.0
	material.normal_enabled = true
	material.normal_texture = load(CH_TEX_ROOT + "ch_paper/normal.jpg") as Texture2D
	material.normal_scale = 0.35
	material.uv1_scale = Vector3(1.6, 1.6, 1.6)
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paper_material_cache["screen"] = material
	return material


## Amber lamp paper: emissive enough to read as a lit 宫灯 at dusk, warm enough
## not to clip into a white lightbox.
func _lamp_paper_material() -> StandardMaterial3D:
	if _paper_material_cache.has("lamp"):
		return _paper_material_cache["lamp"] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(CH_TEX_ROOT + "ch_paper/albedo.jpg") as Texture2D
	material.albedo_color = Color(0.97, 0.86, 0.68)
	material.roughness = 0.86
	material.metallic = 0.0
	material.normal_enabled = true
	material.normal_texture = load(CH_TEX_ROOT + "ch_paper/normal.jpg") as Texture2D
	material.normal_scale = 0.30
	material.uv1_scale = Vector3(1.4, 1.4, 1.4)
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = true
	material.emission = Color(1.0, 0.68, 0.38)
	material.emission_energy_multiplier = 0.36
	_paper_material_cache["lamp"] = material
	return material


## MultiMesh child with a theme-local Material (the kit batch helper only takes
## library keys; the lamp and screen paper materials live in this script).
func _multimesh_material(parent: Node3D, node_name: String, mesh: Mesh, material: Material,
		transforms: Array[Transform3D], cast_shadow: bool = false) -> void:
	if transforms.is_empty() or mesh == null:
		return
	var instance := MultiMeshInstance3D.new()
	instance.name = kit._unique_name(node_name)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _cove_material() -> StandardMaterial3D:
	if _paper_material_cache.has("cove"):
		return _paper_material_cache["cove"] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.92, 0.70, 0.44)
	material.roughness = 0.62
	material.emission_enabled = true
	material.emission = Color(1.0, 0.52, 0.20)
	material.emission_energy_multiplier = 0.10
	_paper_material_cache["cove"] = material
	return material


## Plain box with a theme-local Material (used for cove light strips).
func _box_material(parent: Node3D, node_name: String, position: Vector3, size: Vector3,
		material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = kit._unique_name(node_name)
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	instance.mesh = box_mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Single cylinder with a theme-local Material.
func _cylinder_material(parent: Node3D, node_name: String, position: Vector3,
		top_radius: float, bottom_radius: float, height: float, material: Material,
		rotation: Vector3 = Vector3.ZERO, segments: int = 16, cast_shadow: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = kit._unique_name(node_name)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = maxf(top_radius, 0.001)
	cylinder.bottom_radius = maxf(bottom_radius, 0.001)
	cylinder.height = maxf(height, 0.002)
	cylinder.radial_segments = clampi(segments, 6, 32)
	cylinder.rings = 1
	instance.mesh = cylinder
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## One quad of translucent paper, used as the backing sheet of a lattice screen.
func _screen_paper(parent: Node3D, center: Vector3, width: float, height: float, material: Material = null) -> void:
	var instance := MeshInstance3D.new()
	instance.name = kit._unique_name("screen_paper")
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	instance.mesh = quad
	instance.material_override = material if material != null else _screen_paper_material()
	instance.position = center
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


## All hanging lanterns are built as five MultiMesh parts: 宫灯 paper body,
## timber caps, six ribs, cord and tassel/finial. That keeps ~26 lanterns at
## six draw calls instead of six meshes each, and every lit lantern pool in the
## venue now has a visible fixture above it.
func _hanging_lantern_batch(positions: Array, body_skip: Array = []) -> void:
	if positions.is_empty():
		return
	var body_transforms: Array[Transform3D] = []
	var cap_transforms: Array[Transform3D] = []
	var rib_transforms: Array[Transform3D] = []
	var cord_transforms: Array[Transform3D] = []
	var tassel_transforms: Array[Transform3D] = []
	var finial_transforms: Array[Transform3D] = []
	for raw in positions:
		var point: Vector3 = raw
		# The cord always stays: Gate 9 hero lanterns reuse the procedural cord
		# so the authored fixture hangs from the same point instead of floating.
		cord_transforms.append(Transform3D(Basis.IDENTITY, point + Vector3(0.0, 0.50, 0.0)))
		if body_skip.has(point):
			continue
		body_transforms.append(Transform3D(Basis.IDENTITY, point))
		cap_transforms.append(Transform3D(Basis.IDENTITY, point + Vector3(0.0, 0.185, 0.0)))
		cap_transforms.append(Transform3D(Basis.IDENTITY, point + Vector3(0.0, -0.185, 0.0)))
		tassel_transforms.append(Transform3D(Basis.IDENTITY, point + Vector3(0.0, -0.275, 0.0)))
		finial_transforms.append(Transform3D(Basis.IDENTITY, point + Vector3(0.0, 0.235, 0.0)))
		for index in range(6):
			var angle := TAU * float(index) / 6.0 + PI / 6.0
			rib_transforms.append(Transform3D(Basis(Vector3.UP, -angle),
				point + Vector3(cos(angle) * 0.152, 0.0, sin(angle) * 0.152)))
	var body := CylinderMesh.new()
	body.top_radius = 0.165
	body.bottom_radius = 0.165
	body.height = 0.35
	body.radial_segments = 6
	body.rings = 1
	_multimesh_material(theme_props, "lantern_body", body, _lamp_paper_material(), body_transforms)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.105
	cap.bottom_radius = 0.118
	cap.height = 0.05
	cap.radial_segments = 6
	cap.rings = 1
	kit._detail_multimesh(theme_props, "lantern_cap", cap, "dark_timber", cap_transforms, false)
	var rib := BoxMesh.new()
	rib.size = Vector3(0.016, 0.36, 0.022)
	kit._detail_multimesh(theme_props, "lantern_rib", rib, "dark_timber", rib_transforms, false)
	var cord := CylinderMesh.new()
	cord.top_radius = 0.006
	cord.bottom_radius = 0.006
	cord.height = 1.2
	cord.radial_segments = 4
	kit._detail_multimesh(theme_props, "lantern_cord", cord, "dark_timber", cord_transforms, false)
	var tassel := CylinderMesh.new()
	tassel.top_radius = 0.012
	tassel.bottom_radius = 0.03
	tassel.height = 0.17
	tassel.radial_segments = 6
	kit._detail_multimesh(theme_props, "lantern_tassel", tassel, RED, tassel_transforms, false)
	var finial := SphereMesh.new()
	finial.radius = 0.034
	finial.height = 0.068
	finial.radial_segments = 8
	finial.rings = 4
	kit._detail_multimesh(theme_props, "lantern_finial", finial, "brass_dark", finial_transforms, false)


## Standing palace lantern on a stone pier: the giant bare emissive cubes of the
## old approach are replaced by a lamp with a base, shaft, paper body, roof and
## brass finial.
func _standing_palace_lantern(base: Vector3) -> void:
	var group := Node3D.new()
	group.name = "palace_lantern"
	group.position = base
	theme_props.add_child(group)
	kit.chamfer_box(group, "lamp_base", Vector3(0.0, 0.09, 0.0), Vector3(0.66, 0.18, 0.66), "stone_base", 0.02, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "lamp_base_step", Vector3(0.0, 0.22, 0.0), Vector3(0.52, 0.10, 0.52), "stone_dark", 0.012, false, Vector3.ZERO, false)
	kit.detail_cylinder(group, "lamp_shaft", Vector3(0.0, 0.86, 0.0), 0.095, 0.135, 1.18, "stone_trim", Vector3.ZERO, false, 8)
	kit.chamfer_box(group, "lamp_platform", Vector3(0.0, 1.50, 0.0), Vector3(0.56, 0.10, 0.56), "stone_dark", 0.014, false, Vector3.ZERO, false)
	# Paper hexagon body with a warm diffuser surface and six dark ribs.
	kit.detail_cylinder(group, "lamp_cap_bottom", Vector3(0.0, 1.585, 0.0), 0.155, 0.17, 0.06, "dark_timber", Vector3.ZERO, false, 6)
	_cylinder_material(group, "lamp_paper", Vector3(0.0, 1.82, 0.0), 0.235, 0.235, 0.44, _lamp_paper_material(), Vector3.ZERO, 6)
	for index in range(6):
		var angle := TAU * float(index) / 6.0
		kit.chamfer_box(group, "lamp_rib", Vector3(cos(angle) * 0.21, 1.82, sin(angle) * 0.21),
			Vector3(0.02, 0.45, 0.026), "dark_timber", 0.004, false, Vector3(0.0, -angle, 0.0), false)
	kit.detail_cylinder(group, "lamp_cap_top", Vector3(0.0, 2.075, 0.0), 0.17, 0.15, 0.06, "dark_timber", Vector3.ZERO, false, 6)
	# 攒尖 roof, brass finial and a red tassel under the lamp.
	kit.detail_cylinder(group, "lamp_roof", Vector3(0.0, 2.20, 0.0), 0.035, 0.40, 0.21, ROOF, Vector3.ZERO, false, 6)
	kit.detail_cylinder(group, "lamp_roof_band", Vector3(0.0, 2.10, 0.0), 0.405, 0.405, 0.035, "stone_dark", Vector3.ZERO, false, 6)
	kit.sphere(group, "lamp_finial", Vector3(0.0, 2.36, 0.0), 0.055, "brass_dark")
	kit.detail_cylinder(group, "lamp_tassel", Vector3(0.0, 1.44, 0.0), 0.012, 0.035, 0.20, RED, Vector3.ZERO, false, 6)


## Round 漏窗 (lattice window) with a stone ring, ice-crack bars and a dim lit
## paper behind: replaces the flat green medallions on the gate facade.
func _round_lattice_window(center: Vector3, radius: float, yaw: float) -> void:
	var group := Node3D.new()
	group.name = "round_lattice"
	group.position = center
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	var ring := MeshInstance3D.new()
	ring.name = "window_ring"
	var torus := TorusMesh.new()
	torus.inner_radius = radius
	torus.outer_radius = radius + 0.10
	torus.rings = 36
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = kit.detail_material("stone_trim")
	ring.rotation.x = PI * 0.5
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(ring)
	kit.detail_cylinder(group, "window_recess", Vector3(0.0, 0.0, -0.18), radius * 0.99, radius * 0.99, 0.14, "black", Vector3(PI * 0.5, 0.0, 0.0), false, 24)
	_cylinder_material(group, "window_paper", Vector3(0.0, 0.0, -0.07), radius * 0.94, radius * 0.94, 0.02, _lamp_paper_material(), Vector3(PI * 0.5, 0.0, 0.0), 24)
	# 2026-12-20：原来的七根随机弦杆换成有秩序的圆形井字格：
	# 一圈细内环 + 等距竖棂、横棂，全部按圆内净宽裁切，左右两扇完全同形。
	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "window_inner_ring"
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = radius * 0.63
	inner_torus.outer_radius = radius * 0.69
	inner_torus.rings = 40
	inner_torus.ring_segments = 6
	inner_ring.mesh = inner_torus
	inner_ring.material_override = kit.detail_material(TIMBER)
	inner_ring.rotation.x = PI * 0.5
	inner_ring.position = Vector3(0.0, 0.0, 0.004)
	inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(inner_ring)
	var clip := radius * 0.90
	var spacing := radius * 0.34
	var bar_w := maxf(0.022, radius * 0.045)
	for offset_index in range(-2, 3):
		var offset := spacing * float(offset_index)
		var half := sqrt(maxf(clip * clip - offset * offset, 0.0)) - bar_w * 0.5
		if half <= bar_w:
			continue
		kit.chamfer_box(group, "window_bar_v", Vector3(offset, 0.0, 0.010),
			Vector3(bar_w, half * 2.0, 0.026), TIMBER, 0.006, false, Vector3.ZERO, false)
		kit.chamfer_box(group, "window_bar_h", Vector3(0.0, offset, 0.014),
			Vector3(half * 2.0, bar_w, 0.026), TIMBER, 0.006, false, Vector3.ZERO, false)
	kit.detail_cylinder(group, "window_boss", Vector3(0.0, 0.0, 0.030), 0.07, 0.09, 0.022, "brass_dark", Vector3(PI * 0.5, 0.0, 0.0), false, 12)


## 石鼓柱础: square plinth, carved drum and a collar ring under a timber column.
## Gate 9: the authored stone column base (column_base_stone_01, 0.5 x 0.4 x 0.5,
## floor pivot) replaces the three procedural parts; on a successful spawn the
## legacy plinth/drum/collar are hidden (they stay in the tree for fallback).
func _column_base(base: Vector3, radius: float) -> void:
	var plinth: MeshInstance3D = kit.chamfer_box(architecture, "column_base_plinth", base + Vector3(0.0, 0.075, 0.0),
		Vector3(radius * 3.0, 0.15, radius * 3.0), "stone_base", 0.018, false, Vector3.ZERO, false)
	var drum: MeshInstance3D = kit.detail_cylinder(architecture, "column_base_drum", base + Vector3(0.0, 0.225, 0.0),
		radius * 1.18, radius * 1.30, 0.16, "stone_trim", Vector3.ZERO, false, 14)
	var collar: MeshInstance3D = kit.chamfer_box(architecture, "column_base_collar", base + Vector3(0.0, 0.335, 0.0),
		Vector3(radius * 2.5, 0.07, radius * 2.5), "stone_dark", 0.010, false, Vector3.ZERO, false)
	var hero := _spawn_hero("column_base_stone_01", base, 0.0,
		Vector3(radius * 6.0, 0.95, radius * 6.0), {"name": "hero_column_base"})
	if hero != null:
		plinth.visible = false
		drum.visible = false
		collar.visible = false


## 雀替 spandrel bracket: stepped cantilever under a beam, pointing along local X.
func _corner_brace(base: Vector3, yaw: float, top_y: float, direction: float, material_key: String) -> void:
	var group := Node3D.new()
	group.name = "corner_brace"
	group.position = base
	group.rotation.y = deg_to_rad(yaw)
	architecture.add_child(group)
	kit.chamfer_box(group, "brace_arm", Vector3(direction * 0.30, top_y - 0.11, 0.0),
		Vector3(0.62, 0.10, 0.16), material_key, 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "brace_arm_low", Vector3(direction * 0.22, top_y - 0.27, 0.0),
		Vector3(0.42, 0.08, 0.14), material_key, 0.010, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "brace_web", Vector3(direction * 0.10, top_y - 0.40, 0.0),
		Vector3(0.13, 0.30, 0.12), material_key, 0.008, false, Vector3.ZERO, false)


## A row of rafter ends under a roof eave, batched into one MultiMesh. Chinese
## roofs read as woven timber from below; this is the cheapest way to show it.
func _eave_rafters(center: Vector3, length: float, yaw_degrees: float, count: int) -> void:
	if count < 2 or length < 0.4:
		return
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	var transforms: Array[Transform3D] = []
	var spacing := length / float(count - 1)
	var ram = 0
	for index in range(count):
		var offset := -length * 0.5 + spacing * float(index)
		var local := Vector3(offset, 0.0, 0.0)
		transforms.append(Transform3D(basis, center + basis * local))
	var rafter: ArrayMesh = kit._chamfer_mesh(Vector3(0.075, 0.085, 0.34), 0.012)
	kit._detail_multimesh(architecture, "eave_rafter", rafter, "dark_timber", transforms, false)


## 斗拱 bracket sets: bearing block, cantilever arm and two gilded 升 blocks,
## batched into three MultiMeshes for any number of column heads.
func _bracket_batch(points: Array, yaw_degrees: float) -> void:
	if points.is_empty():
		return
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	var block_transforms: Array[Transform3D] = []
	var arm_transforms: Array[Transform3D] = []
	var small_transforms: Array[Transform3D] = []
	for raw in points:
		var point: Vector3 = raw
		block_transforms.append(Transform3D(basis, point))
		arm_transforms.append(Transform3D(basis, point + basis * Vector3(0.0, 0.13, 0.0)))
		for side: float in [-1.0, 1.0]:
			small_transforms.append(Transform3D(basis, point + basis * Vector3(side * 0.19, 0.205, 0.0)))
	var block: ArrayMesh = kit._chamfer_mesh(Vector3(0.26, 0.16, 0.22), 0.012)
	kit._detail_multimesh(architecture, "bracket_dou", block, TIMBER, block_transforms, false)
	var arm: ArrayMesh = kit._chamfer_mesh(Vector3(0.62, 0.10, 0.16), 0.012)
	kit._detail_multimesh(architecture, "bracket_gong", arm, "walnut", arm_transforms, false)
	var small: ArrayMesh = kit._chamfer_mesh(Vector3(0.14, 0.09, 0.16), 0.010)
	kit._detail_multimesh(architecture, "bracket_sheng", small, "brass_dark", small_transforms, false)


# ---------------------------------------------------------------------------
# Gate 9 hero assets
# ---------------------------------------------------------------------------
# Shared GLB library hooks (asset_library.gd). A site first builds its Gate 8
# procedural object, then spawns the authored hero and only then hides the
# legacy meshes; a missing/unimported asset therefore falls back to the exact
# Gate 8 look with no visual gap. Collision bodies are never created or moved
# here (the library spawns with collision disabled by default).


func _spawn_hero(
	asset_id: String,
	position: Vector3,
	yaw_degrees: float,
	scale_value: Vector3,
	options: Dictionary = {}
) -> Node3D:
	var node: Node3D = add_hero_asset(asset_id, position, yaw_degrees, options)
	if node == null:
		return null
	node.scale = scale_value
	return node


func _hide_legacy(prefixes: Array, parent: Node3D = null) -> int:
	var root: Node3D = parent if parent != null else architecture
	var hidden := 0
	for child in root.get_children():
		var child_name := String(child.name)
		for prefix in prefixes:
			if child_name.begins_with(String(prefix)):
				if child is Node3D:
					(child as Node3D).visible = false
					hidden += 1
				break
	return hidden


func _hide_light(light_name: String) -> bool:
	if lighting == null:
		return false
	var node := lighting.get_node_or_null(light_name)
	if node is Light3D:
		(node as Light3D).visible = false
		return true
	return false
