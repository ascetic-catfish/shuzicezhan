extends "res://scripts/venue_base.gd"
## 科技沉浸· 圆环序列（Gate 5 视觉整改版）
##
## 空间结构完全独立于博物馆 / 中华传统 / 现代 / 画廊 / 校园场馆##   下沉光门广场 媒体隧道 环形门厅（中央媒体核+ 下沉媒体坑）
##   连接圆形沉浸厅（上下两段环幕 + 星空穹顶 + 中央全息基座##   东侧设备楼梯上层环厅 跨厅天桥 环幕环廊##
## Gate 5 美术方向：深蓝星空环+ 青色科技点缀 + 暖白重点光三层光## 大面积深色只用金属板/磨砂面过渡，避免纯黑；灯带只保留结构性的少量线，
## 环幕使用分段媒体+ 柔和内容块；圆形大厅顶部开星空玻璃天窗## 所有圆环仍只用共享 kit 的基本体组合，不复制其他场馆
const TECH := "tech_panel"
const FLOOR := "tech_floor"
const METAL := "black_metal"
const STEEL := "black_steel"
const IRON := "cast_iron"
const MICRO := "microcement"
const SCREEN := "screen_dark"
const PANEL := "accent_blue"
const WALL := "tech_wall"
const SLATE := "accent_slate"
const GLASS_KEY := "glass"
const LED_CYAN := "led_cyan"
const LED_MAGENTA := "led_magenta"
const LED_WHITE := "led_white"
const WARM := "emissive_warm"
const SOFT := "emissive_soft"
# Gate 7 detail palette. Emitters are always seated inside a housing so no bare
# emissive strip is ever visible: `diffuser` is the lit cover, `lens_warm` the
# brighter spot lens, `dark_steel` the channel / bezel.
const DARKSTEEL := "dark_steel"
const BRASS := "brushed_brass"
const PATINA := "patina_bronze"
const DIFF := "diffuser"
const LENS := "lens_warm"
const DISPLAY_GLASS := "display_glass"
const DARK_CONCRETE := "dark_concrete"
const TERRAZZO := "terrazzo_fine"
const FELT := "acoustic_felt"
const SLAT := "acoustic_slat"
const STONE_BASE := "stone_base"
const STONE_TRIM := "stone_trim"
const TechElevatorScript = preload("res://scripts/tech_elevator.gd")

const FOYER := Vector3(0.0, 0.0, 12.0)
const HALL := Vector3(0.0, 0.0, -8.5)
const UPPER_Y := 4.2

const FY_WALL_R := 8.0
const FY_WALL_T := 0.4
const FY_FLOOR_R := 8.25
const FY_PIT_R := 3.2
const FY_UP_IN := 4.4
const FY_H := 9.0

const HALL_WALL_R := 10.2
const HALL_WALL_T := 0.5
const HALL_FLOOR_R := 10.45
const CATWALK_IN := 7.4
const SCREEN_R := 9.9
const HALL_H := 10.6

# Gate 10 hero ring screens (screen_ring_panel_01, pivot panel_center, true arc
# R = 2.63 m). The authored module measures 1.9389 x 1.24 x 0.3628 m: its screen
# face points local -Z, the screen centre sits 0.14 m in front of the pivot on
# that axis and the steel shell runs out to +0.29 m on the wall side. The module
# is seated with that screen centre 25 mm proud of the (chord-approximated) band
# face so the two curved surfaces never fight or bury the centre of the dish;
# its tighter arc leaves the rim and end posts ~0.23 m proud, while the shell
# back beds into the band / wall and anchors it.
const RING_PANEL_SCREEN_Z := 0.14
const RING_PANEL_PROUD := 0.025
# A module is 1.94 m wide and the band panels are 4.64-5.18 m wide, so it always
# clears the seams. On the lower band the four ring-wall exhibit anchors sit in
# the same vertical slot (art spans y 1.3-3.0 m, ~1.8 m in front of the wall), so
# modules are only seated where they clear the authored wall art: exhibits are
# bound at runtime by the bundle, long after the theme is built, so the layout
# has to reserve that space up front.
const RING_PANEL_ANCHOR_CLEARANCE := 0.26

const TUN_HW := 2.6
const TUN_Z0 := 19.4
const TUN_Z1 := 26.0
const TUN_H := 4.2

const ANNEX_X0 := 8.25
const ANNEX_X1 := 18.4
const ANNEX_Z0 := 9.2
const ANNEX_Z1 := 15.0
const ANNEX_IN_Z0 := 9.6
const ANNEX_IN_Z1 := 14.6
const ANNEX_H := 8.4
const STAIR_BOTTOM_X := 16.6
const STAIR_TOP_X := 10.2
const STAIR_Z := 12.0
const STAIR_W := 2.2

const FY_DOOR_TUNNEL := PI * 0.5
const FY_TUNNEL_HALF := 0.3425
const FY_DOOR_ANNEX := 0.0
const FY_ANNEX_HALF := 0.3319
const FY_DOOR_CONNECTOR := PI * 1.5
const FY_CONNECTOR_HALF := 0.2407
const FY_BRIDGE_HALF := 0.1826
const HALL_DOOR := PI * 0.5
const HALL_DOOR_HALF := 0.1876
const HALL_BRIDGE_HALF := 0.1428

const BRIDGE_HW := 1.35
const BRIDGE_Z0 := 2.05
const BRIDGE_Z1 := 3.65


func _init() -> void:
	venue_id = "tech"


# ---------------------------------------------------------------------------
# Gate 7 material pass: retune the shared world-space PBR shader so the large
# dark surfaces read as bolted metal plate work (panel joints + light base grime
# + macro variation) instead of flat colour fields. The shared material library
# is per-venue, so these overrides never leak into the other halls.
# ---------------------------------------------------------------------------


func _theme_materials(library: Dictionary) -> void:
	# Panel joints are big plate seams on a tech shell, not brickwork: keep the
	# grid coarse and the seam darkening subtle.
	_tune_surface(library, "tech_wall", 1.15, 2.6, 1.45, 0.10, 0.14, 0.14)
	_tune_surface(library, "tech_panel", 1.0, 1.9, 1.25, 0.05, 0.10, 0.16)
	_tune_surface(library, "accent_slate", 1.4, 2.2, 1.4, 0.08, 0.12, 0.14)
	_tune_surface(library, "microcement", 2.4, 2.4, 1.0, 0.04, 0.08, 0.10)
	_tune_surface(library, "dark_concrete", 1.6, 1.6, 1.0, 0.0, 0.10, 0.12)
	_tune_surface(library, "terrazzo_fine", 2.0, 1.6, 1.0, 0.0, 0.06, 0.10)
	_tune_surface(library, "dark_steel", 0.75, 1.2, 1.2, 0.0, 0.10, 0.12)
	_tune_surface(library, "black_metal", 0.9, 1.4, 1.3, 0.0, 0.10, 0.12)
	_tune_surface(library, "cast_iron", 1.1, 0.0, 1.0, 0.0, 0.10, 0.0)
	_tune_surface(library, "acoustic_slat", 0.8, 0.0, 1.0, 0.0, 0.10, 0.0)
	_tune_surface(library, "stone_base", 0.8, 0.0, 1.0, 0.0, 0.06, 0.0)
	# The shared metal sets are authored near-black with high metalness. Under
	# this venue's night profile that kills the diffuse term and the room reads
	# as a black box, so the venue retints them to blue-grey plate with moderate
	# metalness: still reflective, but with a readable mid tone.
	library["tech_wall"] = Materials.with_tint(library.get("tech_wall"), Color(0.27, 0.31, 0.37), 0.55, 0.20)
	library["tech_panel"] = Materials.with_tint(library.get("tech_panel"), Color(0.135, 0.150, 0.175), 0.42, 0.45)
	library["accent_slate"] = Materials.with_tint(library.get("accent_slate"), Color(0.24, 0.29, 0.35), 0.55, 0.10)
	library["dark_steel"] = Materials.with_tint(library.get("dark_steel"), Color(0.205, 0.220, 0.240), 0.38, 0.65)
	library["black_metal"] = Materials.with_tint(library.get("black_metal"), Color(0.125, 0.130, 0.140), 0.44, 0.55)
	library["cast_iron"] = Materials.with_tint(library.get("cast_iron"), Color(0.20, 0.20, 0.20), 0.55, 0.35)
	# The shared walls emit their own stone skirting; in a dark tech shell the
	# base should be a dark steel shadow gap, not warm stone.
	var stone: Variant = library.get("stone_base")
	if stone is Material:
		library["stone_base"] = Materials.with_tint(stone, Color(0.19, 0.20, 0.22), 0.45, 0.45)


func _tune_surface(
	library: Dictionary,
	key: String,
	world_size: float,
	panel_size: float,
	panel_aspect: float,
	grime: float,
	macro: float,
	panel_darken: float
) -> void:
	var material: Variant = library.get(key)
	if material == null:
		return
	if material is ShaderMaterial:
		var shader_material := material as ShaderMaterial
		if panel_size > 0.0:
			shader_material.set_shader_parameter("panel_size", panel_size)
			shader_material.set_shader_parameter("panel_wall_aspect", maxf(panel_aspect, 1.0))
			shader_material.set_shader_parameter("panel_seam", 0.004)
			shader_material.set_shader_parameter("panel_darken", clampf(panel_darken, 0.0, 0.8))
			shader_material.set_shader_parameter("panel_roughness", 0.10)
			shader_material.set_shader_parameter("panel_normal", 0.14)
		if grime > 0.0:
			shader_material.set_shader_parameter("grime_amount", grime)
			shader_material.set_shader_parameter("grime_height", 1.1)
			shader_material.set_shader_parameter("grime_color", Color(0.075, 0.085, 0.100))
		shader_material.set_shader_parameter("macro_variation", macro)
	Materials.apply_world_size(material, world_size)


func _build_theme() -> void:
	_build_approach()
	_build_tunnel()
	_build_foyer()
	_build_connector()
	_build_hall()
	_build_annex()
	_build_bridge()
	_build_light_thresholds()


# ---------------------------------------------------------------------------
# 0. 下沉光门广场：夜间门+ 下行坡道，抬头可见星空# ---------------------------------------------------------------------------


func _build_approach() -> void:
	# Plaza floor: warm terrazzo with a dark stone inlay band, fine joints and a
	# recessed guide light leading down to the tunnel mouth.
	kit.floor_rect("plaza_floor", Rect2(-8.4, TUN_Z1, 16.8, 6.6), 0.35, 0.4, TERRAZZO)
	kit.floor_inset(architecture, "plaza_inlay", Rect2(-7.7, 26.9, 15.4, 5.3), 0.35, 0.18, 0.014, DARK_CONCRETE)
	for index in range(3):
		var z: float = 27.4 + float(index) * 1.6
		kit.chamfer_box(architecture, "plaza_floor_seam", Vector3(0.0, 0.356, z), Vector3(15.2, 0.008, 0.026), DARKSTEEL, 0.003, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "plaza_guide_tray", Vector3(0.0, 0.352, 29.2), Vector3(0.24, 0.022, 6.1), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
	kit.box(theme_props, "plaza_guide_light", Vector3(0.0, 0.364, 29.2), Vector3(0.075, 0.006, 5.9), DIFF, false, Vector3.ZERO, false)
	# Low plaza enclosure walls: dark metal base, light metal panels with 4 cm
	# joints and a shaded warm cove above the panel line.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("plaza_wall_west", side * 8.4, 26.2, 32.6, 0.35, 1.3, 0.4, WALL, true)
		for index in range(4):
			var panel_z: float = 27.15 + float(index) * 1.42
			kit.chamfer_box(architecture, "plaza_wall_panel", Vector3(side * 8.185, 0.98, panel_z), Vector3(0.026, 0.78, 1.32), MICRO, 0.004, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "plaza_wall_cove_tray", Vector3(side * 8.19, 1.48, 29.4), Vector3(0.10, 0.09, 6.1), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "plaza_wall_cove_light", Vector3(side * 8.19, 1.425, 29.4), Vector3(0.03, 0.026, 5.95), DIFF, false, Vector3.ZERO, false)
	kit.wall_x("plaza_wall_south_w", 32.6, -8.4, -2.7, 0.35, 1.3, 0.4, WALL, true)
	kit.wall_x("plaza_wall_south_e", 32.6, 2.7, 8.4, 0.35, 1.3, 0.4, WALL, true)
	# 2026-12-20：南墙中央改常开门楼（5.4 m 洞口，与立面隧道门同款钢语言），
	# 配合"走出南门楼=离馆"动线；门内两侧 panel 只保留不被洞口截断的两块。
	for keep_x: float in [-6.3, 6.3]:
		kit.chamfer_box(architecture, "plaza_wall_panel", Vector3(keep_x, 0.98, 32.385), Vector3(4.06, 0.78, 0.026), MICRO, 0.004, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "plaza_wall_cove_tray", Vector3(side * 5.6, 1.48, 32.39), Vector3(5.5, 0.09, 0.10), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "plaza_wall_cove_light", Vector3(side * 5.6, 1.425, 32.39), Vector3(5.35, 0.026, 0.03), DIFF, false, Vector3.ZERO, false)
	# 南门楼：钢柱 + 横楣 + 楣下光带，洞内全高通透。
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "south_gate_jamb", Vector3(side * 2.896, 1.3, 32.6), Vector3(0.4, 2.6, 0.52), METAL, 0.012, true, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "south_gate_jamb_face", Vector3(side * 2.9, 1.3, 32.66), Vector3(0.48, 2.7, 0.06), DARKSTEEL, 0.01, false, Vector3.ZERO, false)
		kit.box(theme_props, "south_gate_jamb_light", Vector3(side * 2.655, 1.3, 32.68), Vector3(0.03, 2.3, 0.02), DIFF, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "south_gate_lintel", Vector3(0.0, 2.85, 32.6), Vector3(6.2, 0.35, 0.55), METAL, 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "south_gate_lintel_soffit", Vector3(0.0, 2.62, 32.6), Vector3(5.8, 0.08, 0.42), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
	kit.box(theme_props, "south_gate_lintel_light", Vector3(0.0, 2.575, 32.6), Vector3(5.4, 0.012, 0.28), LENS, false, Vector3.ZERO, false)
	# 门外石板过渡：踏出门楼仍有 3 m 地面，随后交给 HDRI 远景。
	kit.floor_rect("plaza_south_apron", Rect2(-5.5, 32.6, 11.0, 3.0), 0.35, 0.4, TERRAZZO)
	kit.chamfer_box(architecture, "plaza_south_apron_edge", Vector3(0.0, 0.335, 35.62), Vector3(11.0, 0.06, 0.24), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
	# Entry ramp: surface flush with plaza and tunnel floor, dark concrete with a
	# recessed threshold light in a steel tray.
	_flat_ramp("entry_ramp", Vector3(0.0, 0.35, TUN_Z1), Vector3(0.0, 0.0, 24.2), 5.2, DARK_CONCRETE)
	kit.chamfer_box(architecture, "ramp_threshold_tray", Vector3(0.0, 0.354, TUN_Z1 + 0.02), Vector3(5.5, 0.026, 0.22), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
	kit.box(theme_props, "ramp_threshold_light", Vector3(0.0, 0.369, TUN_Z1 + 0.02), Vector3(5.2, 0.008, 0.09), DIFF, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "ramp_bottom_tray", Vector3(0.0, 0.012, 24.24), Vector3(5.4, 0.024, 0.16), DARKSTEEL, 0.005, false, Vector3.ZERO, false)
	kit.box(theme_props, "ramp_bottom_light", Vector3(0.0, 0.005, 24.24), Vector3(5.1, 0.008, 0.07), LENS, false, Vector3.ZERO, false)
	# Facade: a dark metal volume with a fin-screened base, a louvred crown and
	# framed media faces. Every light sits in a tray or behind a bezel.
	for side: float in [-1.0, 1.0]:
		kit.wall_x("facade_wing", 26.0, side * 8.4, side * 2.7, 0.35, 3.85, 0.7, WALL, true)
	kit.wall_x("facade_crown", 26.0, -8.4, 8.4, 4.2, 4.4, 0.7, WALL, false)
	for side: float in [-1.0, 1.0]:
		var wing_x: float = side * 5.55
		kit.slat_panel(architecture, "facade_fins", Vector3(wing_x, 2.28, 26.33), Vector3(5.5, 3.42, 0.10), 0.06, 0.13, TECH, 0.0, true, false)
		kit.chamfer_box(architecture, "facade_fin_base", Vector3(wing_x, 0.52, 26.31), Vector3(5.6, 0.18, 0.18), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "facade_fin_cap", Vector3(wing_x, 4.02, 26.31), Vector3(5.6, 0.14, 0.18), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
		_wall_light_slot("facade_wing_slot", Vector3(side * 7.92, 2.3, 26.22), 0.14, 3.3, 0.14, 180.0)
	# Crown service band under the media screens, plus a crown cap that shades a
	# continuous cove.
	kit.chamfer_box(architecture, "facade_service_band", Vector3(0.0, 4.52, 26.39), Vector3(16.2, 0.34, 0.12), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	for index in range(4):
		kit.box(theme_props, "facade_service_light", Vector3(-6.0 + float(index) * 4.0, 4.52, 26.452), Vector3(1.4, 0.05, 0.012), DIFF, false, Vector3.ZERO, false)
	kit.slat_panel(architecture, "facade_crown_louvre", Vector3(0.0, 8.02, 26.36), Vector3(16.0, 0.86, 0.12), 0.07, 0.10, TECH, 0.0, false, false)
	kit.chamfer_box(architecture, "facade_crown_cap", Vector3(0.0, 8.62, 26.32), Vector3(17.0, 0.18, 0.86), DARKSTEEL, 0.012, false, Vector3.ZERO, false)
	kit.box(theme_props, "facade_crown_cove", Vector3(0.0, 8.44, 26.30), Vector3(16.6, 0.03, 0.06), DIFF, false, Vector3.ZERO, false)
	# Tunnel portal: steel jambs with inner light slots, a lintel soffit light and
	# a flush threshold tray.
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "portal_jamb", Vector3(side * 2.8, 2.1, 26.1), Vector3(0.36, TUN_H, 0.52), METAL, 0.012, true, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "portal_jamb_face", Vector3(side * 2.8, 2.1, 26.38), Vector3(0.48, TUN_H + 0.1, 0.06), DARKSTEEL, 0.01, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "portal_jamb_tray", Vector3(side * 2.62, 2.1, 26.42), Vector3(0.08, TUN_H - 0.15, 0.08), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "portal_jamb_light", Vector3(side * 2.615, 2.1, 26.465), Vector3(0.03, TUN_H - 0.3, 0.02), DIFF, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "portal_lintel", Vector3(0.0, 4.24, 26.1), Vector3(6.0, 0.3, 0.52), METAL, 0.012, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "portal_lintel_soffit", Vector3(0.0, 4.06, 26.36), Vector3(5.6, 0.08, 0.4), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
	kit.box(theme_props, "portal_lintel_light", Vector3(0.0, 4.015, 26.36), Vector3(5.2, 0.012, 0.26), LENS, false, Vector3.ZERO, false)
	# Entrance light gate: a steel ring housing with a diffuser ring seated in
	# front of it, two support posts and a small warm inner accent ring.
	var halo_y: float = 2.68
	var halo_z: float = 26.62
	_torus_ring(architecture, "entrance_halo_housing", Vector3(0.0, halo_y, halo_z), 2.3, 0.105, DARKSTEEL, true)
	_torus_ring(theme_props, "entrance_halo_light", Vector3(0.0, halo_y, halo_z + 0.075), 2.3, 0.032, DIFF, true)
	_torus_ring(theme_props, "entrance_halo_accent", Vector3(0.0, halo_y, halo_z + 0.06), 1.68, 0.016, LENS, true)
	for side: float in [-1.0, 1.0]:
		var foot_x: float = side * 1.99
		kit.chamfer_box(architecture, "halo_post", Vector3(foot_x, 0.95, halo_z), Vector3(0.075, 1.16, 0.075), METAL, 0.008, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "halo_post_base", Vector3(foot_x, 0.372, halo_z), Vector3(0.34, 0.05, 0.34), DARKSTEEL, 0.01, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "halo_post_collar", Vector3(foot_x, 1.52, halo_z), Vector3(0.12, 0.1, 0.12), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	# Two media faces: framed dark screens with a service hood above and a small
	# editorial content grid (soft hero block, data line, scan line).
	for side: float in [-1.0, 1.0]:
		var screen_x: float = side * 5.45
		kit.frame(architecture, "facade_media_frame", Vector3(screen_x, 5.2, 26.39), Vector2(4.6, 2.2), 0.16, 0.10, DARKSTEEL, 180.0, "")
		kit.box(architecture, "facade_media", Vector3(screen_x, 5.2, 26.44), Vector3(4.4, 2.0, 0.03), PANEL, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "facade_media_hood", Vector3(screen_x, 6.42, 26.42), Vector3(4.8, 0.12, 0.22), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "facade_media_service", Vector3(screen_x, 4.06, 26.42), Vector3(4.8, 0.14, 0.18), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
		# Gate 8 S2: the white content rectangles used to glow straight out of the
		# dark media face with no fixture. Each hero block now sits in a dark steel
		# bezel plate and runs at the soft emitter level; the data line drops from
		# lens to diffuser brightness so it stops clipping to white.
		kit.chamfer_box(architecture, "facade_media_hero_bezel", Vector3(screen_x - side * 0.7, 5.38, 26.457), Vector3(1.45, 0.50, 0.016), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
		var hero_block: MeshInstance3D = kit.box(theme_props, "facade_media_hero", Vector3(screen_x - side * 0.7, 5.38, 26.470), Vector3(1.35, 0.40, 0.012), SOFT, false, Vector3.ZERO, false)
		# Gate 9 hero: swap each white facade rectangle for the authored
		# lightbox_frame_01 (0.9 x 0.6 wall box, pivot = wall centre, body +Z).
		# Legacy bezel + emissive block are hidden only on a successful spawn.
		var lightbox_hero := _spawn_hero("lightbox_frame_01",
			Vector3(screen_x - side * 0.7, 5.38, 26.36), 0.0,
			Vector3(1.35 / 0.9, 0.40 / 0.6, 1.0),
			{"name": "hero_facade_lightbox_%d" % int(side)})
		if lightbox_hero != null:
			_hide_legacy(["facade_media_hero_bezel"], architecture)
			hero_block.visible = false
		kit.box(theme_props, "facade_media_data", Vector3(screen_x + side * 1.2, 5.62, 26.462), Vector3(1.3, 0.05, 0.008), DIFF, false, Vector3.ZERO, false)
		kit.box(theme_props, "facade_media_line", Vector3(screen_x + side * 1.2, 5.38, 26.462), Vector3(1.3, 0.03, 0.008), DIFF, false, Vector3.ZERO, false)
		kit.box(theme_props, "facade_media_line", Vector3(screen_x + side * 1.0, 5.14, 26.462), Vector3(0.9, 0.025, 0.008), DIFF, false, Vector3.ZERO, false)
		kit.box(theme_props, "facade_media_scan", Vector3(screen_x, 4.34, 26.462), Vector3(4.0, 0.014, 0.008), WARM, false, Vector3.ZERO, false)
	# Plaza light masts: two 6 m poles with twin heads that justify the plaza
	# fill light, plus bollard fixtures along the path.
	for side: float in [-1.0, 1.0]:
		var mast_x: float = side * 6.9
		kit.cylinder(theme_props, "plaza_mast", Vector3(mast_x, 3.15, 30.6), 0.075, 6.3, METAL, false, Vector3.ZERO, true, 10)
		kit.chamfer_box(theme_props, "plaza_mast_base", Vector3(mast_x, 0.39, 30.6), Vector3(0.4, 0.08, 0.4), DARKSTEEL, 0.01, false, Vector3.ZERO, true)
		kit.chamfer_box(theme_props, "plaza_mast_arm", Vector3(mast_x - side * 0.34, 6.12, 30.6), Vector3(0.9, 0.09, 0.12), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		for head in range(2):
			var head_x: float = mast_x - side * (0.2 + float(head) * 0.42)
			kit.chamfer_box(theme_props, "plaza_mast_head", Vector3(head_x, 6.02, 30.6), Vector3(0.34, 0.13, 0.24), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
			kit.box(theme_props, "plaza_mast_lens", Vector3(head_x, 5.94, 30.6), Vector3(0.26, 0.02, 0.17), LENS, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		for z: float in [27.6, 30.4]:
			kit.cylinder(theme_props, "bollard", Vector3(side * 6.6, 0.95, z), 0.12, 1.2, METAL, false, Vector3.ZERO, true, 12)
			kit.cylinder(theme_props, "bollard_base", Vector3(side * 6.6, 0.37, z), 0.2, 0.06, DARKSTEEL, false, Vector3.ZERO, false, 12)
			kit.cylinder(theme_props, "bollard_cap", Vector3(side * 6.6, 1.585, z), 0.145, 0.06, DARKSTEEL, false, Vector3.ZERO, false, 12)
			kit.cylinder(theme_props, "bollard_lens", Vector3(side * 6.6, 1.53, z), 0.118, 0.028, LENS, false, Vector3.ZERO, false, 12)
	# 广场长凳已移除：光之门广场南北两侧要摆导览装置，长凳正好压在展位上。


# ---------------------------------------------------------------------------
# 1. 媒体隧道：金属肋+ 浅色墙板 + 暖白灯槽# ---------------------------------------------------------------------------


func _build_tunnel() -> void:
	# Compressed media passage: dark concrete floor with steel inlays and a
	# guide line, fin-screened metal walls, rib light rhythm and an exposed but
	# ordered services layer above.
	kit.floor_rect("tunnel_floor", Rect2(-2.8, TUN_Z0, 5.6, TUN_Z1 - TUN_Z0 - 1.6), 0.0, 0.3, DARK_CONCRETE)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "tunnel_floor_band", Vector3(side * 2.02, 0.004, 22.7), Vector3(0.66, 0.012, 6.2), DARKSTEEL, 0.003, false, Vector3.ZERO, false)
	kit.floor_inset(architecture, "tunnel_floor_inset", Rect2(-1.55, TUN_Z0 + 0.4, 3.1, 5.6), 0.0, 0.06, 0.01, DARKSTEEL)
	kit.chamfer_box(architecture, "tunnel_ceiling", Vector3(0.0, TUN_H + 0.15, 22.8), Vector3(5.6, 0.3, TUN_Z1 - TUN_Z0 + 0.2), WALL, 0.0, false, Vector3.ZERO, false)
	kit.ceiling_rect("tunnel_ceiling_pan", Rect2(-2.77, TUN_Z0, 5.54, TUN_Z1 - TUN_Z0 + 0.2), TUN_H - 0.06, 0.05, TECH)
	# Wall base band + fin screen + shaded light coves.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("tunnel_wall", side * TUN_HW, TUN_Z0, TUN_Z1, 0.0, TUN_H, 0.4, WALL, true)
		kit.chamfer_box(architecture, "tunnel_wall_base", Vector3(side * 2.36, 0.45, 22.7), Vector3(0.08, 0.9, 6.4), TECH, 0.006, false, Vector3.ZERO, false)
		kit.slat_panel(architecture, "tunnel_fins", Vector3(side * 2.34, 2.2, 22.7), Vector3(6.2, 2.5, 0.08), 0.055, 0.115, SLAT, 90.0, true, false)
		kit.chamfer_box(architecture, "tunnel_fin_cap", Vector3(side * 2.34, 3.5, 22.7), Vector3(0.12, 0.10, 6.3), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "tunnel_cove_tray_low", Vector3(side * 2.30, 0.98, 22.7), Vector3(0.12, 0.10, 6.2), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "tunnel_cove_light_low", Vector3(side * 2.245, 0.925, 22.7), Vector3(0.028, 0.03, 6.05), DIFF, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "tunnel_cove_tray_high", Vector3(side * 2.30, 3.78, 22.7), Vector3(0.14, 0.10, 6.2), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "tunnel_cove_light_high", Vector3(side * 2.245, 3.845, 22.7), Vector3(0.028, 0.03, 6.05), DIFF, false, Vector3.ZERO, false)
	# Rib frames every metre: structural rhythm, each rib carries a recessed
	# diffuser line on its inner face instead of a bare emissive bar.
	for index in range(6):
		var z: float = 20.2 + float(index) * 1.0
		for side: float in [-1.0, 1.0]:
			kit.chamfer_box(architecture, "tunnel_rib", Vector3(side * 2.40, 2.1, z), Vector3(0.2, TUN_H, 0.24), METAL, 0.008, false, Vector3.ZERO, false)
			kit.chamfer_box(architecture, "tunnel_rib_tray", Vector3(side * 2.29, 2.1, z), Vector3(0.06, 3.2, 0.05), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
			kit.box(theme_props, "tunnel_rib_light", Vector3(side * 2.262, 2.1, z), Vector3(0.012, 3.0, 0.026), LENS, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "tunnel_rib_lintel", Vector3(0.0, 4.06, z), Vector3(5.24, 0.24, 0.24), METAL, 0.008, false, Vector3.ZERO, false)
	# Services layer: cable trays on hangers, fire-main duct, and recessed cove
	# light washing the ceiling.
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "tunnel_cable_tray", Vector3(side * 1.05, 4.02, 22.7), Vector3(0.18, 0.09, 6.3), METAL, 0.004, false, Vector3.ZERO, false)
		for index in range(4):
			kit.chamfer_box(architecture, "tunnel_tray_hanger", Vector3(side * 1.05, 4.09, 20.4 + float(index) * 1.6), Vector3(0.03, 0.16, 0.03), METAL, 0.004, false, Vector3.ZERO, false)
		kit.cylinder(architecture, "tunnel_duct", Vector3(side * 2.06, 3.92, 22.7), 0.14, 6.3, IRON, false, Vector3(PI * 0.5, 0.0, 0.0), false)
		kit.chamfer_box(architecture, "tunnel_duct_bracket", Vector3(side * 2.06, 4.03, 22.7), Vector3(0.06, 0.05, 6.2), METAL, 0.004, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "tunnel_cove_tray", Vector3(side * 1.5, 4.13, 22.6), Vector3(0.16, 0.05, 6.0), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
		kit.box(theme_props, "tunnel_ceiling_cove_light", Vector3(side * 1.5, 4.105, 22.6), Vector3(0.10, 0.012, 5.9), DIFF, false, Vector3.ZERO, false)
	for index in range(6):
		kit.chamfer_box(architecture, "tunnel_tray_rung", Vector3(0.0, 4.02, 20.3 + float(index) * 1.0), Vector3(2.3, 0.05, 0.07), METAL, 0.004, false, Vector3.ZERO, false)
	# Visible linear luminaires between the ribs (aligned with the tunnel rig).
	for index in range(3):
		var light_z: float = 20.7 + float(index) * 2.0
		_linear_light("tunnel_luminaire", Vector3(0.0, TUN_H - 0.14, light_z), Vector3(1.9, 0.09, 0.22), 0.0)
	# Floor guide light in a steel tray.
	kit.chamfer_box(architecture, "tunnel_floor_tray", Vector3(0.0, 0.012, 22.6), Vector3(0.22, 0.024, 6.2), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
	kit.box(theme_props, "tunnel_floor_light", Vector3(0.0, 0.005, 22.6), Vector3(0.075, 0.008, 6.05), DIFF, false, Vector3.ZERO, false)
	# Door surrounds at both ends: steel architraves mark the compressed passage.
	kit.door_frame(architecture, "tunnel_door_north", Vector3(0.0, 0.0, TUN_Z0), 5.4, TUN_H - 0.1, 0.42, DARKSTEEL, 0.0, DARKSTEEL)
	kit.door_frame(architecture, "tunnel_door_south", Vector3(0.0, 0.0, TUN_Z1 - 0.05), 5.4, TUN_H - 0.1, 0.62, DARKSTEEL, 180.0, DARKSTEEL)
	# Gate 8 text whitelist: the tunnel wayfinding plates (环形门厅 / 出口) were
	# removed. The only in-world text left here is the exhibit labels and the
	# facade identity unit.


# ---------------------------------------------------------------------------
# 2. 环形门厅：环形楼+ 中央下沉媒体+ 悬挂媒体核心# ---------------------------------------------------------------------------


func _build_foyer() -> void:
	# Ring floor plates, sunken media pit and the suspended media core.
	kit.annulus_floor("foyer_ground_floor", FOYER, FY_PIT_R, FY_FLOOR_R, 0.3, MICRO, 32)
	kit.annulus_floor("foyer_upper_floor", Vector3(FOYER.x, UPPER_Y, FOYER.z), FY_UP_IN, FY_FLOOR_R, 0.3, MICRO, 32)
	kit.annulus_floor("foyer_ceiling", Vector3(FOYER.x, FY_H + 0.05, FOYER.z), 3.6, FY_FLOOR_R, 0.3, MICRO, 32)
	kit.annulus_floor("foyer_pit_floor", Vector3(FOYER.x, -0.9, FOYER.z), 0.02, FY_PIT_R, 0.3, MICRO, 24)
	kit.curved_wall("foyer_pit_wall", Vector3(FOYER.x, -0.95, FOYER.z), FY_PIT_R, 0.0, TAU, 0.93, 0.3, WALL, 24, true, [])
	# Pit wall ribs, rim light in a flush steel tray and a detailed pedestal.
	for index in range(12):
		var angle: float = TAU * float(index) / 12.0
		var rib: Vector3 = _ring_point(Vector3(FOYER.x, -0.5, FOYER.z), FY_PIT_R - 0.15, angle)
		kit.chamfer_box(architecture, "foyer_pit_rib", Vector3(rib.x, -0.52, rib.z), Vector3(0.07, 0.84, 0.12), DARKSTEEL, 0.006, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
	_floor_led_ring("foyer_pit_rim_light", Vector3(FOYER.x, 0.0, FOYER.z), FY_PIT_R - 0.22, 0.0, LENS)
	# Pit media pedestal: stepped steel drum, stone cap and a diffuser collar;
	# four radial light lines sit inside steel trays on the pit floor.
	kit.cylinder(architecture, "pit_pedestal", Vector3(FOYER.x, -0.62, FOYER.z), 1.48, 0.56, METAL, false, Vector3.ZERO, true)
	kit.cylinder(architecture, "pit_pedestal_top", Vector3(FOYER.x, -0.31, FOYER.z), 1.26, 0.06, MICRO, false, Vector3.ZERO, false)
	_torus_ring(architecture, "pit_pedestal_lip", Vector3(FOYER.x, -0.36, FOYER.z), 1.50, 0.04, DARKSTEEL)
	_torus_ring(theme_props, "pit_pedestal_light", Vector3(FOYER.x, -0.40, FOYER.z), 1.42, 0.02, DIFF)
	for index in range(4):
		var angle: float = TAU * float(index) / 4.0 + PI * 0.25
		var from: Vector3 = _ring_point(Vector3(FOYER.x, 0.0, FOYER.z), 0.7, angle, -0.884)
		var to: Vector3 = _ring_point(Vector3(FOYER.x, 0.0, FOYER.z), 2.9, angle, -0.884)
		kit.chamfer_beam_between(architecture, "pit_led_tray", from, to, 0.16, 0.024, DARKSTEEL, 0.005, false)
		var line_from: Vector3 = _ring_point(Vector3(FOYER.x, 0.0, FOYER.z), 0.78, angle, -0.868)
		var line_to: Vector3 = _ring_point(Vector3(FOYER.x, 0.0, FOYER.z), 2.84, angle, -0.868)
		kit.chamfer_beam_between(theme_props, "pit_led_line", line_from, line_to, 0.05, 0.008, DIFF, 0.002, false)
	# Ring outer walls: lower (three doorways), upper (annex + bridge) and top.
	var lower_skips: Array = _skip_spans([
		{"angle": FY_DOOR_TUNNEL, "half": FY_TUNNEL_HALF},
		{"angle": FY_DOOR_ANNEX, "half": FY_ANNEX_HALF},
		{"angle": FY_DOOR_CONNECTOR, "half": FY_CONNECTOR_HALF},
	])
	var upper_skips: Array = _skip_spans([
		{"angle": FY_DOOR_ANNEX, "half": FY_ANNEX_HALF},
		{"angle": FY_DOOR_CONNECTOR, "half": FY_BRIDGE_HALF},
	])
	kit.curved_wall("foyer_wall_lower", Vector3(FOYER.x, 0.0, FOYER.z), FY_WALL_R, 0.0, TAU, UPPER_Y, FY_WALL_T, WALL, 32, true, lower_skips)
	kit.curved_wall("foyer_wall_upper", Vector3(FOYER.x, UPPER_Y, FOYER.z), FY_WALL_R, 0.0, TAU, 2.4, FY_WALL_T, WALL, 32, true, upper_skips)
	kit.curved_wall("foyer_wall_top", Vector3(FOYER.x, 6.6, FOYER.z), FY_WALL_R, 0.0, TAU, 2.4, FY_WALL_T, WALL, 32, true, [])
	# Dark steel base band, light metal panel field and vertical pilasters with a
	# recessed light slot; the shader panel joints carry the fine plate grid.
	_ring_strip("foyer_base_band", FOYER, 7.785, 0.0, 0.44, 0.05, DARKSTEEL, 30, lower_skips)
	for index in range(6):
		var angle: float = 0.62 + TAU * float(index) / 6.0
		if _near_angle(angle, [FY_DOOR_TUNNEL, FY_DOOR_ANNEX, FY_DOOR_CONNECTOR], 0.56):
			continue
		var pilaster: Vector3 = _ring_point(FOYER, 7.72, angle)
		kit.chamfer_box(architecture, "foyer_pilaster", Vector3(pilaster.x, 2.1, pilaster.z), Vector3(0.2, 4.0, 0.16), DARKSTEEL, 0.008, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		var slot: Vector3 = _ring_point(FOYER, 7.63, angle)
		kit.chamfer_box(theme_props, "foyer_pilaster_light", Vector3(slot.x, 2.1, slot.z), Vector3(0.05, 3.6, 0.02), DIFF, 0.004, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		kit.chamfer_box(architecture, "foyer_pilaster_cheek", Vector3(_ring_point(FOYER, 7.6, angle).x, 2.1, _ring_point(FOYER, 7.6, angle).z), Vector3(0.08, 3.7, 0.05), DARKSTEEL, 0.005, false, Vector3(0.0, _tangent_yaw(angle) + PI * 0.5, 0.0), false)
	for index in range(8):
		var angle: float = TAU * float(index) / 8.0 + 0.38
		if _near_angle(angle, [FY_DOOR_TUNNEL, FY_DOOR_ANNEX, FY_DOOR_CONNECTOR], 0.5):
			continue
		_ring_box(architecture, "foyer_wall_panel", FOYER, 7.76, angle, 2.4, 2.5, 1.9, 0.05, TECH, false, false)
	for index in range(10):
		var angle: float = TAU * float(index) / 10.0 + 0.18
		if _near_angle(angle, [FY_DOOR_ANNEX, FY_DOOR_CONNECTOR], 0.48):
			continue
		_ring_box(architecture, "foyer_wall_panel_upper", FOYER, 7.77, angle, 5.45, 2.2, 1.8, 0.04, TECH, false, false)
	# Floor and ceiling light coves: smooth tori seated in steel trays, plus a
	# shadow gap where the upper deck meets the wall.
	_floor_led_ring("foyer_floor_led_outer", Vector3(FOYER.x, 0.0, FOYER.z), 7.42, 0.0, DIFF)
	_floor_led_ring("foyer_floor_led_inner", Vector3(FOYER.x, 0.0, FOYER.z), 4.72, 0.0, DIFF)
	_ring_cove("foyer_ceiling_cove", FOYER, 6.55, FY_H - 0.34, 0.018, DIFF)
	_ring_cove("foyer_ceiling_cove_inner", FOYER, 4.25, FY_H - 0.34, 0.015, DIFF)
	_ring_cove("foyer_deck_cove", FOYER, FY_UP_IN + 0.06, UPPER_Y - 0.06, 0.015, LENS, false)
	# Safety balustrades: glass infill with torus handrails (batched posts).
	_ring_railing("foyer_pit_rail", FOYER, FY_PIT_R + 0.18, 0.0, 1.02, 16, METAL, [], true)
	_ring_railing("foyer_upper_rail", FOYER, FY_UP_IN + 0.08, UPPER_Y, 1.05, 18, METAL, [], true)
	# Suspended media core: ribbed metal drum, diffuser bands behind steel lips,
	# glass fins and a hanging rod frame.
	kit.cylinder(architecture, "media_core", Vector3(FOYER.x, 5.2, FOYER.z), 1.35, 7.2, MICRO, false, Vector3.ZERO, false)
	for index in range(12):
		var angle: float = TAU * float(index) / 12.0
		kit.chamfer_box(architecture, "media_core_rib",
			Vector3(FOYER.x + cos(angle) * 1.37, 5.2, FOYER.z + sin(angle) * 1.37),
			Vector3(0.06, 7.1, 0.12), DARKSTEEL, 0.006, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
	for index in range(4):
		var band_y: float = 2.5 + float(index) * 1.6
		kit.cylinder(theme_props, "media_core_band", Vector3(FOYER.x, band_y, FOYER.z), 1.40, 0.06, DIFF, false, Vector3.ZERO, false)
		for lip: float in [-1.0, 1.0]:
			kit.cylinder(architecture, "media_core_lip", Vector3(FOYER.x, band_y + lip * 0.075, FOYER.z), 1.42, 0.03, DARKSTEEL, false, Vector3.ZERO, false)
	for index in range(6):
		var angle: float = TAU * float(index) / 6.0
		kit.detail_box(architecture, "media_core_glass",
			Vector3(FOYER.x + cos(angle) * 1.36, 5.1, FOYER.z + sin(angle) * 1.36),
			Vector3(0.05, 6.6, 0.30), DISPLAY_GLASS, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
	kit.cylinder(architecture, "media_core_cap_top", Vector3(FOYER.x, 8.78, FOYER.z), 1.55, 0.12, DARKSTEEL, false, Vector3.ZERO, false)
	kit.cylinder(architecture, "media_core_cap_bottom", Vector3(FOYER.x, 1.58, FOYER.z), 1.55, 0.12, DARKSTEEL, false, Vector3.ZERO, false)
	for index in range(3):
		var angle: float = TAU * float(index) / 3.0 + 0.5
		var anchor: Vector3 = _ring_point(Vector3(FOYER.x, 0.0, FOYER.z), 1.5, angle, 8.9)
		kit.chamfer_box(architecture, "media_core_rod", Vector3(anchor.x, anchor.y, anchor.z), Vector3(0.05, 0.45, 0.05), METAL, 0.006, false, Vector3.ZERO, false)
	# Oculus rim: steel housing with a diffuser ring inside it.
	_torus_ring(architecture, "ceiling_oculus_rim", Vector3(FOYER.x, 8.72, FOYER.z), 3.62, 0.11, DARKSTEEL)
	_torus_ring(theme_props, "ceiling_oculus_light", Vector3(FOYER.x, 8.62, FOYER.z), 3.56, 0.022, DIFF)
	# Pendant luminaires under the ring ceiling (visible bodies aligned with the
	# foyer fill lights).
	for index in range(6):
		var angle: float = TAU * float(index) / 6.0 + PI / 6.0
		var pos: Vector3 = _ring_point(Vector3(FOYER.x, 0.0, FOYER.z), 5.6, angle)
		kit.light_fixture(theme_props, "foyer_pendant", Vector3(pos.x, FY_H - 0.06, pos.z), "pendant", DARKSTEEL, DIFF, 0.0, 1.25)
	# Data screens on the ring wall: steel frame, dark panel, small content grid.
	# Gate 8 S2: the frame/panel sat 5 cm inside the ring face and the content
	# bars floated another 7 cm in front of the panel; both are now seated on the
	# wall panels (frame back embedded, bars recessed 1 cm into the screen face).
	for index in range(6):
		var angle: float = TAU * float(index) / 6.0 + 0.5
		if _near_angle(angle, [FY_DOOR_TUNNEL, FY_DOOR_CONNECTOR, FY_DOOR_ANNEX], 0.5):
			continue
		var yaw: float = rad_to_deg(PI * 0.5 - angle)
		var screen_pos: Vector3 = _ring_point(FOYER, 7.75, angle)
		kit.frame(architecture, "foyer_data_frame", Vector3(screen_pos.x, 1.92, screen_pos.z), Vector2(1.5, 1.0), 0.10, 0.06, DARKSTEEL, yaw, "")
		var legacy_panel: MeshInstance3D = kit.chamfer_box(architecture, "foyer_data_panel", Vector3(screen_pos.x, 1.92, screen_pos.z), Vector3(1.42, 0.92, 0.03), SCREEN, 0.0, false, Vector3(0.0, deg_to_rad(yaw), 0.0), false)
		var legacy_line_a := _ring_box(theme_props, "foyer_data_line_a", FOYER, 7.731, angle, 2.12, 0.92, 0.035, 0.012, DIFF, false, false)
		var legacy_line_b := _ring_box(theme_props, "foyer_data_line_b", FOYER, 7.731, angle, 1.74, 0.64, 0.05, 0.012, LENS, false, false)
		# Gate 9 hero: the authored media panel is seated inside the steel frame
		# (panel pivot = panel centre, screen faces local +Z = ring interior).
		var panel_hero := _spawn_hero("media_panel_01",
			screen_pos + Vector3(-cos(angle), 0.0, -sin(angle)) * 0.035,
			rad_to_deg(_tangent_yaw(angle)),
			Vector3(1.15, 1.073, 1.0),
			{"name": "hero_foyer_data_panel_%d" % index})
		if panel_hero != null:
			legacy_panel.visible = false
			legacy_line_a.visible = false
			legacy_line_b.visible = false
	# 门厅长凳已移除：环廊 r=6.35 一圈全部留给展台。


# ---------------------------------------------------------------------------
# 3. 连接廊：压缩段，两侧发光门框# ---------------------------------------------------------------------------


func _build_connector() -> void:
	kit.floor_rect("connector_floor", Rect2(-1.8, BRIDGE_Z0, 3.6, BRIDGE_Z1 - BRIDGE_Z0), 0.0, 0.3, DARK_CONCRETE)
	kit.floor_inset(architecture, "connector_inlay", Rect2(-1.35, BRIDGE_Z0 + 0.12, 2.7, BRIDGE_Z1 - BRIDGE_Z0 - 0.24), 0.0, 0.06, 0.01, DARKSTEEL)
	kit.ceiling_rect("connector_ceiling", Rect2(-1.95, 1.72, 3.9, 2.18), 6.4, 0.2, TECH)
	for side: float in [-1.0, 1.0]:
		kit.wall_z("connector_wall", side * 1.8, 1.7, 4.15, 0.0, 6.56, 0.32, WALL, true)
		kit.slat_panel(architecture, "connector_fins", Vector3(side * 1.62, 3.6, 2.85), Vector3(2.2, 2.4, 0.07), 0.05, 0.11, SLAT, 90.0, true, false)
		kit.chamfer_box(architecture, "connector_panel_base", Vector3(side * 1.62, 0.42, 2.85), Vector3(0.06, 0.84, 2.2), TECH, 0.006, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "connector_panel_cap", Vector3(side * 1.62, 4.94, 2.85), Vector3(0.06, 0.12, 2.2), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "connector_cove_tray_low", Vector3(side * 1.60, 1.06, 2.85), Vector3(0.08, 0.09, 2.1), DARKSTEEL, 0.005, false, Vector3.ZERO, false)
		kit.box(theme_props, "connector_cove_light_low", Vector3(side * 1.565, 1.0, 2.85), Vector3(0.02, 0.026, 2.0), DIFF, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "connector_cove_tray_high", Vector3(side * 1.60, 4.86, 2.85), Vector3(0.08, 0.09, 2.1), DARKSTEEL, 0.005, false, Vector3.ZERO, false)
		kit.box(theme_props, "connector_cove_light_high", Vector3(side * 1.565, 4.92, 2.85), Vector3(0.02, 0.026, 2.0), DIFF, false, Vector3.ZERO, false)
	# Recessed ceiling coffer instead of a floating emissive slab.
	kit.chamfer_box(architecture, "connector_ceiling_coffer", Vector3(0.0, 6.34, 2.85), Vector3(1.45, 0.14, 2.0), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	kit.box(theme_props, "connector_ceiling_light", Vector3(0.0, 6.262, 2.85), Vector3(1.16, 0.012, 1.7), DIFF, false, Vector3.ZERO, false)
	# Steel door surrounds at both ends (the corridor reads as a real threshold).
	# 2026-12-19: the frame height was 5.6 m, so its casing head sat at y≈5.6 —
	# right across the 2F bridge deck (4.2 m) at 1.4 m above the floor and read
	# as a black bar blocking the way into the hall / foyer. 6.32 m puts the
	# head flush against the connector ceiling (6.4 m) and leaves 2.1 m of clear
	# headroom over the bridge, while the ground-floor portal keeps its full-
	# height steel surround.
	kit.door_frame(architecture, "connector_door_north", Vector3(0.0, 0.0, BRIDGE_Z0 + 0.02), 3.4, 6.32, 0.3, DARKSTEEL, 0.0, DARKSTEEL)
	kit.door_frame(architecture, "connector_door_south", Vector3(0.0, 0.0, BRIDGE_Z1 - 0.02), 3.4, 6.32, 0.3, DARKSTEEL, 180.0, DARKSTEEL)


# ---------------------------------------------------------------------------
# 4. 沉浸厅：双段环幕 + 星空穹顶 + 上层环廊 + 中央全息# ---------------------------------------------------------------------------


func _build_hall() -> void:
	# Invisible safety slab under the annulus seams (Gate 4 fix, keeps the
	# radial floor joints from opening a fall-through).
	kit.add_collision_transform(Vector3(HALL.x, -0.15, HALL.z + 0.7), Basis.IDENTITY, Vector3(18.0, 0.3, 21.0), "hall_safety_slab")
	# Floor: slightly reflective microcement bowl with steel inlay rings, flush
	# LED rings and four radial light lines seated in steel trays.
	kit.annulus_floor("hall_floor", HALL, 0.05, HALL_FLOOR_R, 0.3, MICRO, 32)
	var door_skips: Array = _skip_spans([{"angle": HALL_DOOR, "half": HALL_DOOR_HALF}])
	var bridge_skips: Array = _skip_spans([{"angle": HALL_DOOR, "half": HALL_BRIDGE_HALF}])
	for radius_value: float in [6.3, 8.9]:
		_torus_ring(architecture, "hall_floor_inlay", Vector3(HALL.x, 0.004, HALL.z), radius_value, 0.05, DARKSTEEL)
	for radius_value: float in [3.15, 5.1]:
		_floor_led_ring("hall_floor_light", Vector3(HALL.x, 0.0, HALL.z), radius_value, 0.0, DIFF)
	for index in range(4):
		var angle: float = TAU * float(index) / 4.0 + PI * 0.25
		var tray_from: Vector3 = _ring_point(Vector3(HALL.x, 0.012, HALL.z), 1.4, angle)
		var tray_to: Vector3 = _ring_point(Vector3(HALL.x, 0.012, HALL.z), 8.75, angle)
		kit.chamfer_beam_between(architecture, "hall_floor_tray", tray_from, tray_to, 0.15, 0.02, DARKSTEEL, 0.004, false)
		var line_from: Vector3 = _ring_point(Vector3(HALL.x, 0.022, HALL.z), 1.55, angle)
		var line_to: Vector3 = _ring_point(Vector3(HALL.x, 0.022, HALL.z), 8.62, angle)
		kit.chamfer_beam_between(theme_props, "hall_floor_line", line_from, line_to, 0.045, 0.006, DIFF, 0.002, false)
		# Gate 8 S3: the central light band had no guide channel. Two steel lips
		# flanking the diffuser make it a recessed floor slot instead of a stripe
		# painted on the floor.
		var line_dir := line_to - line_from
		var perp := Vector3(-line_dir.z, 0.0, line_dir.x).normalized()
		for side_lip: float in [-1.0, 1.0]:
			var lip_offset: Vector3 = perp * side_lip * 0.05 + Vector3(0.0, 0.008, 0.0)
			kit.chamfer_beam_between(architecture, "hall_floor_channel_lip",
				line_from + lip_offset, line_to + lip_offset, 0.028, 0.024, DARKSTEEL, 0.004, false)
	# Outer wall: three storey bands (door / bridge / solid top) plus modelled
	# base band, string courses and pilaster ribs between the screen panels.
	kit.curved_wall("hall_wall_lower", Vector3(HALL.x, 0.0, HALL.z), HALL_WALL_R, 0.0, TAU, UPPER_Y, HALL_WALL_T, WALL, 32, true, door_skips)
	kit.curved_wall("hall_wall_mid", Vector3(HALL.x, UPPER_Y, HALL.z), HALL_WALL_R, 0.0, TAU, 2.4, HALL_WALL_T, WALL, 32, true, bridge_skips)
	kit.curved_wall("hall_wall_top", Vector3(HALL.x, 6.6, HALL.z), HALL_WALL_R, 0.0, TAU, 4.0, HALL_WALL_T, WALL, 32, true, [])
	_ring_strip("hall_wall_base", HALL, HALL_WALL_R - 0.18, 0.0, 0.5, 0.12, DARKSTEEL, 28, door_skips)
	_ring_strip("hall_wall_string", HALL, HALL_WALL_R - 0.18, UPPER_Y - 0.10, 0.18, 0.14, DARKSTEEL, 24, door_skips)
	_torus_ring(architecture, "hall_wall_string_top", Vector3(HALL.x, 6.56, HALL.z), HALL_WALL_R - 0.18, 0.07, DARKSTEEL)
	for index in range(12):
		var angle: float = TAU * float(index) / 12.0 + PI / 12.0
		if _near_angle(angle, [HALL_DOOR], 0.24):
			continue
		var rib: Vector3 = _ring_point(HALL, HALL_WALL_R - 0.19, angle)
		kit.chamfer_box(architecture, "hall_wall_rib", Vector3(rib.x, 5.30, rib.z), Vector3(0.16, 10.2, 0.14), DARKSTEEL, 0.008, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
	# Media wall: lower band (12 panels, doorway gap) and upper band (full ring).
	_screen_band("ring_screen_lower", HALL, SCREEN_R, 0.55, 3.3, HALL_DOOR + 0.22, TAU - 0.44, 12, 2, SCREEN)
	_screen_band("ring_screen_upper", HALL, SCREEN_R, 6.9, 2.5, 0.0, TAU, 12, 2, SCREEN)
	_screen_seams("ring_screen_seam_lower", HALL, SCREEN_R - 0.015, 0.55, 3.3, HALL_DOOR + 0.22, TAU - 0.44, 12, DARKSTEEL)
	_screen_seams("ring_screen_seam_upper", HALL, SCREEN_R - 0.015, 6.9, 2.5, 0.0, TAU, 12, DARKSTEEL)
	# The hero_samples lists ([5,6] lower / [7,8,9] upper) remain the GATE9 media
	# panel fallback, but ring_hero=true supersedes them: every replaceable slot on
	# both bands now carries the same authored ring screen module.
	var ring_wall_avoid: Array = _ring_wall_anchor_angles()
	_screen_content("ring_screen_media_lower", HALL, SCREEN_R - 0.12, 0.55, 3.3, HALL_DOOR + 0.22, TAU - 0.44, 12, [5, 6], true, ring_wall_avoid)
	_screen_content("ring_screen_media_upper", HALL, SCREEN_R - 0.12, 6.9, 2.5, 0.0, TAU, 12, [7, 8, 9], true)
	# Steel rails frame the upper media band; the lower band is framed by the
	# wall string course and its own mullions.
	_torus_ring(architecture, "ring_screen_rail_top", Vector3(HALL.x, 9.46, HALL.z), SCREEN_R - 0.03, 0.07, DARKSTEEL)
	_torus_ring(architecture, "ring_screen_rail_bottom", Vector3(HALL.x, 6.83, HALL.z), SCREEN_R - 0.03, 0.07, DARKSTEEL)
	_torus_ring(theme_props, "ring_screen_cove", Vector3(HALL.x, 6.76, HALL.z), SCREEN_R - 0.06, 0.016, DIFF)
	# Upper catwalk: annulus deck, glass balustrade, steel fascia with its own
	# shadow gap and downlights washing the screen wall.
	kit.annulus_floor("hall_catwalk", Vector3(HALL.x, UPPER_Y, HALL.z), CATWALK_IN, HALL_FLOOR_R, 0.3, MICRO, 32)
	var catwalk_skips: Array = [{"angle": HALL_DOOR, "half": 0.21}]
	_ring_railing("catwalk_rail", HALL, CATWALK_IN + 0.08, UPPER_Y, 1.05, 24, METAL, catwalk_skips, true)
	kit.curved_wall("catwalk_fascia", Vector3(HALL.x, UPPER_Y - 0.62, HALL.z), CATWALK_IN + 0.02, 0.0, TAU, 0.62, 0.12, WALL, 24, false, _skip_spans(catwalk_skips))
	_torus_ring(architecture, "catwalk_fascia_trim", Vector3(HALL.x, UPPER_Y - 0.08, HALL.z), CATWALK_IN + 0.02, 0.05, DARKSTEEL)
	_ring_cove("catwalk_cove", HALL, CATWALK_IN + 0.10, UPPER_Y - 0.58, 0.016, DIFF)
	for index in range(8):
		var angle: float = TAU * float(index) / 8.0 + PI * 0.125
		if _near_angle(angle, [HALL_DOOR], 0.30):
			continue
		var ring_down: Vector3 = _ring_point(HALL, CATWALK_IN + 0.55, angle)
		kit.light_fixture(theme_props, "hall_catwalk_downlight", Vector3(ring_down.x, UPPER_Y - 0.14, ring_down.z), "downlight", DARKSTEEL, LENS, 0.0, 1.1)
	# Catwalk support columns with steel collars and a shadow-gap light line in a
	# tray instead of a bare emissive strip; diagonal braces tie deck to wall.
	for index in range(8):
		var angle: float = TAU * float(index) / 8.0 + PI * 0.125
		var base: Vector3 = _ring_point(HALL, 8.6, angle)
		kit.chamfer_box(architecture, "catwalk_column", Vector3(base.x, 1.95, base.z), Vector3(0.3, 3.9, 0.3), WALL, 0.012, true, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		kit.chamfer_box(architecture, "catwalk_column_collar", Vector3(base.x, 3.82, base.z), Vector3(0.4, 0.16, 0.4), DARKSTEEL, 0.008, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		kit.chamfer_box(architecture, "catwalk_column_base", Vector3(base.x, 0.09, base.z), Vector3(0.42, 0.18, 0.42), DARKSTEEL, 0.008, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		var slot: Vector3 = _ring_point(HALL, 8.42, angle)
		kit.chamfer_box(architecture, "catwalk_column_tray", Vector3(slot.x, 1.95, slot.z), Vector3(0.06, 3.4, 0.10), DARKSTEEL, 0.005, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		kit.chamfer_box(theme_props, "catwalk_column_light", Vector3(slot.x, 1.95, slot.z), Vector3(0.02, 3.2, 0.03), DIFF, 0.002, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		# 2026-12-19：`_ring_point` 的 y 参数默认 0，这两处漏传导致斜撑平躺在
		# 沉浸厅地面（用户截图里贴地的黑色斜板）。补上 y 让斜撑回到
		# 「墙根 2.4 m → 夹层底 3.96 m」的设计位置。
		var brace_top: Vector3 = _ring_point(Vector3(HALL.x, UPPER_Y - 0.24, HALL.z), 7.9, angle, UPPER_Y - 0.24)
		var brace_wall: Vector3 = _ring_point(Vector3(HALL.x, 2.4, HALL.z), HALL_WALL_R - 0.35, angle, 2.4)
		kit.chamfer_beam_between(architecture, "catwalk_brace", brace_wall, brace_top, 0.11, 0.11, METAL, 0.008, false)
	# Dome: light metal ring ceiling, radial beams, coffer grid and a glass
	# oculus with its own frame (the stars stay but the opening is real).
	kit.annulus_floor("hall_ceiling_ring", Vector3(HALL.x, 10.75, HALL.z), 5.2, 10.5, 0.5, MICRO, 16)
	_torus_ring(architecture, "hall_oculus_housing", Vector3(HALL.x, 10.68, HALL.z), 5.26, 0.12, DARKSTEEL)
	_ring_cove("hall_oculus_cove", HALL, 5.62, 10.28, 0.018, DIFF)
	_ring_cove("hall_ceiling_cove", HALL, 8.9, 10.28, 0.02, DIFF)
	_ring_strip("hall_ceiling_coffer", HALL, 6.9, 10.2, 0.10, 0.22, DARKSTEEL, 12)
	for index in range(12):
		var angle: float = TAU * float(index) / 12.0 + PI / 12.0
		var inner: Vector3 = _ring_point(Vector3(HALL.x, 10.2, HALL.z), 5.3, angle)
		var outer: Vector3 = _ring_point(Vector3(HALL.x, 10.2, HALL.z), 10.3, angle)
		kit.chamfer_beam_between(architecture, "ceiling_beam", inner, outer, 0.18, 0.26, WALL, 0.008, false)
	for index in range(8):
		var angle: float = TAU * float(index) / 8.0
		var inner: Vector3 = _ring_point(Vector3(HALL.x, 10.92, HALL.z), 5.15, angle)
		var outer: Vector3 = _ring_point(Vector3(HALL.x, 10.92, HALL.z), 10.4, angle)
		kit.chamfer_beam_between(architecture, "oculus_mullion", inner, outer, 0.07, 0.08, DARKSTEEL, 0.004, false)
	kit.detail_box(architecture, "oculus_glazing", Vector3(HALL.x, 10.90, HALL.z), Vector3(10.4, 0.02, 10.4), DISPLAY_GLASS, Vector3.ZERO, false)
	# Suspended media ring + projector pods (with lens hoods and data cables).
	_torus_ring(architecture, "media_ring_housing", Vector3(HALL.x, 7.8, HALL.z), 2.7, 0.10, DARKSTEEL)
	_torus_ring(theme_props, "media_ring_light", Vector3(HALL.x, 7.86, HALL.z), 2.7, 0.022, DIFF)
	_torus_ring(architecture, "media_ring_inner_housing", Vector3(HALL.x, 8.3, HALL.z), 2.15, 0.07, DARKSTEEL)
	_torus_ring(theme_props, "media_ring_inner_light", Vector3(HALL.x, 8.36, HALL.z), 2.15, 0.02, LENS)
	for index in range(4):
		var angle: float = TAU * float(index) / 4.0 + PI * 0.25
		var from: Vector3 = _ring_point(Vector3(HALL.x, 10.28, HALL.z), 5.15, angle)
		var to: Vector3 = _ring_point(Vector3(HALL.x, 7.85, HALL.z), 2.6, angle)
		kit.chamfer_beam_between(architecture, "media_ring_cable", from, to, 0.05, 0.05, METAL, 0.004, false)
	# Gate 9 hero: the outer suspended media ring is replaced by the authored
	# ring chandelier. ring_light_01 is a 2.0 m ring lamp (pivot = hang point,
	# ring 0.74 m below it). A 2.7x literal match filled the dome view with a
	# blown white ring (the 5.4 m diffuser sits almost edge-on from the 3 m
	# camera), so the fixture is scaled 1.6x -> 3.2 m ring hung on the same
	# 7.8 m line; the legacy housing/light/cables stay in the tree (visible=false)
	# and the asset brings its own canopy, hangers and authored warm omni.
	var ring_hero := _spawn_hero("ring_light_01",
		Vector3(HALL.x, 7.8 + 0.74 * 1.6, HALL.z), 0.0, Vector3(1.6, 1.6, 1.6),
		{"name": "hero_media_ring_light", "light": true})
	if ring_hero != null:
		_hide_legacy(["media_ring_housing", "media_ring_cable"], architecture)
		_hide_legacy(["media_ring_light"], theme_props)
		# Calibrate the authored omni to the 5.4 m ring: the manifest default
		# (1.8 / 6.5 m) put a hot specular pool on the steel torus from the 3 m
		# view. The hero fill sits at the ring centre rather than at the source.
		for child in ring_hero.get_children():
			if child is OmniLight3D:
				var ring_light := child as OmniLight3D
				ring_light.light_energy = 1.1
				ring_light.omni_range = 5.5
	# 2026-12-19：同样漏传 y，六个投影吊舱（含 0.9 m 吊臂）全部落在展厅地面，
	# 吊臂成了用户截图里"突出地面的黑杆"。补 y=9.45 让吊舱挂回穹顶下方。
	for index in range(6):
		var angle: float = TAU * float(index) / 6.0 + PI / 6.0
		var pod: Vector3 = _ring_point(Vector3(HALL.x, 9.45, HALL.z), 6.2, angle, 9.45)
		kit.chamfer_box(architecture, "projector_pod", pod, Vector3(0.58, 0.32, 0.58), METAL, 0.01, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		kit.chamfer_box(architecture, "projector_hood", pod + Vector3(0.0, -0.21, 0.0), Vector3(0.34, 0.14, 0.34), DARKSTEEL, 0.006, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)
		kit.cylinder(theme_props, "projector_lens", pod + Vector3(0.0, -0.29, 0.0), 0.11, 0.02, LENS, false, Vector3.ZERO, false, 14)
		kit.cylinder(architecture, "projector_arm", pod + Vector3(0.0, 0.62, 0.0), 0.04, 0.9, METAL, false, Vector3.ZERO, false, 8)
	# Central holo plinth: stepped steel base, stone deck, diffuser collar and a
	# glass tube that contains the light beam.
	kit.cylinder(architecture, "holo_base", Vector3(HALL.x, 0.17, HALL.z), 1.25, 0.34, METAL, true, Vector3.ZERO, false, 28)
	kit.cylinder(architecture, "holo_base_step", Vector3(HALL.x, 0.37, HALL.z), 1.06, 0.06, DARKSTEEL, false, Vector3.ZERO, false, 28)
	kit.cylinder(architecture, "holo_base_deck", Vector3(HALL.x, 0.42, HALL.z), 0.98, 0.05, TERRAZZO, false, Vector3.ZERO, false, 28)
	_torus_ring(architecture, "holo_base_lip", Vector3(HALL.x, 0.45, HALL.z), 1.02, 0.03, DARKSTEEL)
	_torus_ring(theme_props, "holo_base_light", Vector3(HALL.x, 0.405, HALL.z), 1.08, 0.014, DIFF)
	# Gate 8 S3: the light beam used to stop 5 cm above the deck and the holo tube
	# floated with it, which made the central device read as pierced/unsupported.
	# Both now spring out of the stone deck so the relationship is explicit.
	kit.detail_cylinder(theme_props, "holo_beam", Vector3(HALL.x, 1.62, HALL.z), 0.06, 0.06, 2.4, LENS, Vector3.ZERO, false, 12)
	kit.detail_cylinder(architecture, "holo_tube", Vector3(HALL.x, 1.62, HALL.z), 0.34, 0.34, 2.4, DISPLAY_GLASS, Vector3.ZERO, false, 20)
	_torus_ring(theme_props, "holo_ring_a", Vector3(HALL.x, 1.35, HALL.z), 0.8, 0.025, DIFF)
	_torus_ring(theme_props, "holo_ring_b", Vector3(HALL.x, 1.95, HALL.z), 0.62, 0.02, LENS)
	_torus_ring(theme_props, "holo_ring_c", Vector3(HALL.x, 2.5, HALL.z), 0.92, 0.02, DIFF)
	_torus_ring(theme_props, "holo_ring_vertical", Vector3(HALL.x, 2.0, HALL.z), 0.9, 0.022, DIFF, true)
	# 观众座椅已移除：沉浸厅一层要整圈布展，十组长凳 + 八个圆凳正好压在
	# r=6.72 / 3.95 的展带上。环形展线本身给出观看节奏，不需要座椅。
	# 设备机柜放到环幕墙根：低矮贴墙，不挡展带。
	# Equipment cabinets under the media wall: real rack faces, vents, labels.
	for angle_deg: float in [60.0, 120.0, 240.0, 300.0]:
		var angle: float = deg_to_rad(angle_deg)
		var body: Vector3 = _ring_point(HALL, 9.05, angle)
		_equipment_rack(Vector3(body.x, 0.0, body.z), rad_to_deg(PI * 0.5 - angle))
	# Ring cable tray above the media wall, on hangers.
	_ring_strip("hall_cable_tray", HALL, HALL_WALL_R - 0.40, 9.52, 0.16, 0.22, METAL, 16, [])
	for index in range(8):
		var angle: float = TAU * float(index) / 8.0
		var hanger: Vector3 = _ring_point(HALL, HALL_WALL_R - 0.40, angle)
		kit.chamfer_box(architecture, "hall_tray_hanger", Vector3(hanger.x, 9.74, hanger.z), Vector3(0.04, 0.36, 0.04), METAL, 0.004, false, Vector3(0.0, _tangent_yaw(angle), 0.0), false)


func _equipment_rack(base: Vector3, yaw_degrees: float) -> void:
	var group := Node3D.new()
	group.name = "equipment_rack"
	group.position = base
	group.rotation.y = deg_to_rad(yaw_degrees)
	theme_props.add_child(group)
	kit.chamfer_box(group, "rack_plinth", Vector3(0.0, 0.06, 0.0), Vector3(1.34, 0.12, 0.78), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "rack_body", Vector3(0.0, 1.08, 0.0), Vector3(1.28, 2.0, 0.72), METAL, 0.01, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "rack_cap", Vector3(0.0, 2.12, 0.0), Vector3(1.36, 0.08, 0.8), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "rack_door_seam", Vector3(side * 0.32, 1.08, -0.365), Vector3(0.025, 1.9, 0.02), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "rack_panel", Vector3(0.0, 1.28, -0.37), Vector3(0.98, 1.28, 0.04), SCREEN, 0.004, false, Vector3.ZERO, false)
	kit.box(group, "rack_panel_line_a", Vector3(0.0, 1.78, -0.395), Vector3(0.82, 0.04, 0.012), DIFF, false, Vector3.ZERO, false)
	kit.box(group, "rack_panel_line_b", Vector3(-0.2, 1.62, -0.395), Vector3(0.4, 0.025, 0.012), LENS, false, Vector3.ZERO, false)
	for index in range(5):
		kit.box(group, "rack_vent", Vector3(0.0, 0.48 + float(index) * 0.06, -0.365), Vector3(0.86, 0.02, 0.02), DARKSTEEL, false, Vector3.ZERO, false)
	kit.box(group, "rack_handle", Vector3(0.4, 1.1, -0.40), Vector3(0.05, 0.3, 0.04), BRASS, false, Vector3.ZERO, false)
	# Gate 8 text whitelist: the 媒体设备机柜 nameplate was removed from all 8
	# cabinets (the rack faces still read through their status panels and vents).


# ---------------------------------------------------------------------------
# 5. 设备升降厅：悬浮电梯 + 上层平台 + 机柜阵列 + 东墙媒体墙# ---------------------------------------------------------------------------


func _build_annex() -> void:
	kit.floor_rect("annex_floor", Rect2(ANNEX_X0, ANNEX_Z0, ANNEX_X1 - ANNEX_X0, ANNEX_Z1 - ANNEX_Z0), 0.0, 0.3, DARK_CONCRETE)
	kit.floor_inset(architecture, "annex_floor_inlay", Rect2(8.6, 9.8, 9.2, 4.8), 0.0, 0.10, 0.012, DARKSTEEL)
	kit.ceiling_rect("annex_ceiling", Rect2(7.53, ANNEX_Z0 + 0.03, 10.84, ANNEX_Z1 - ANNEX_Z0 - 0.06),
		ANNEX_H - 0.2, 0.19, TECH)
	kit.wall_x("annex_wall_north", ANNEX_Z0 + 0.2, 7.5, ANNEX_X1, 0.0, ANNEX_H, 0.4, WALL, true)
	kit.wall_x("annex_wall_south", ANNEX_Z1 - 0.2, 7.5, ANNEX_X1, 0.0, ANNEX_H, 0.4, WALL, true)
	kit.wall_z("annex_wall_east", 18.2, ANNEX_Z0, ANNEX_Z1, 0.0, ANNEX_H, 0.4, WALL, true)
	# Clad the long walls with metal panels on a joint grid, a base band and a
	# shaded ceiling cove; the shader adds the fine plate seams.
	for index in range(3):
		var panel_x: float = 10.6 + float(index) * 2.5
		for panel_z: float in [9.64, 14.56]:
			kit.chamfer_box(architecture, "annex_wall_panel", Vector3(panel_x, 4.6, panel_z), Vector3(1.9, 4.2, 0.04), TECH, 0.006, false, Vector3.ZERO, false)
			kit.chamfer_box(architecture, "annex_wall_panel_trim", Vector3(panel_x, 2.46, panel_z), Vector3(1.94, 0.08, 0.06), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
	for index in range(3):
		var cx: float = 10.4 + float(index) * 2.6
		kit.chamfer_box(architecture, "annex_ceiling_coffer", Vector3(cx, 8.19, 12.0), Vector3(2.0, 0.06, 3.5), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "annex_ceiling_light", Vector3(cx, 8.155, 12.0), Vector3(1.72, 0.012, 3.2), DIFF, false, Vector3.ZERO, false)
		_linear_light("annex_luminaire", Vector3(cx, 8.34, 12.0), Vector3(1.8, 0.1, 0.24), 0.0)
	# Upper landing: steel-plate deck, glass balustrades and edge trim.
	kit.floor_rect("annex_landing", Rect2(ANNEX_X0, ANNEX_IN_Z0, STAIR_TOP_X - ANNEX_X0, ANNEX_IN_Z1 - ANNEX_IN_Z0), UPPER_Y, 0.3, TECH)
	for index in range(2):
		var z: float = 9.9 if index == 0 else 14.3
		kit.chamfer_box(architecture, "landing_column", Vector3(8.7, 1.95, z), Vector3(0.3, 3.9, 0.3), WALL, 0.012, true, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "landing_column_collar", Vector3(8.7, 3.82, z), Vector3(0.4, 0.16, 0.4), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	_railing_segment("annex_landing_rail_n", Vector3(STAIR_TOP_X, UPPER_Y, ANNEX_IN_Z0), Vector3(STAIR_TOP_X, UPPER_Y, STAIR_Z - STAIR_W * 0.5 - 0.05), 1.1, METAL, true)
	_railing_segment("annex_landing_rail_s", Vector3(STAIR_TOP_X, UPPER_Y, STAIR_Z + STAIR_W * 0.5 + 0.05), Vector3(STAIR_TOP_X, UPPER_Y, ANNEX_IN_Z1), 1.1, METAL, true)
	kit.chamfer_box(architecture, "landing_edge_trim", Vector3(STAIR_TOP_X + 0.02, UPPER_Y - 0.057, 12.0), Vector3(0.16, 0.12, 4.6), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
	kit.box(theme_props, "landing_edge_light", Vector3(STAIR_TOP_X + 0.10, UPPER_Y - 0.13, 12.0), Vector3(0.012, 0.03, 4.4), DIFF, false, Vector3.ZERO, false)
	# A short floating bridge meets the upper landing; the elevator carries visitors
	# across the remaining vertical distance.
	kit.chamfer_box(architecture, "lift_upper_bridge", Vector3(10.88, UPPER_Y - 0.10, STAIR_Z), Vector3(1.42, 0.20, 1.72), DARKSTEEL, 0.018, true)
	kit.box(theme_props, "lift_upper_bridge_light", Vector3(10.88, UPPER_Y + 0.006, STAIR_Z), Vector3(1.30, 0.018, 1.60), DIFF, false, Vector3.ZERO, false)
	_build_suspended_elevator()
	# Wall light coves in steel trays rather than bare strips.
	for side: float in [-1.0, 1.0]:
		var wall_z: float = 9.64 if side < 0.0 else 14.56
		kit.chamfer_box(architecture, "annex_wall_cove_tray_low", Vector3(13.3, 0.56, wall_z), Vector3(10.1, 0.09, 0.10), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "annex_wall_cove_light_low", Vector3(13.3, 0.50, wall_z), Vector3(9.95, 0.026, 0.03), DIFF, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "annex_wall_cove_tray_high", Vector3(13.3, 7.94, wall_z), Vector3(10.1, 0.09, 0.10), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
		kit.box(theme_props, "annex_wall_cove_light_high", Vector3(13.3, 8.0, wall_z), Vector3(9.95, 0.026, 0.03), DIFF, false, Vector3.ZERO, false)
	# Ceiling services: trays on hangers and a vertical conduit run.
	for index in range(2):
		var tray_z: float = 9.85 if index == 0 else 14.35
		kit.chamfer_box(architecture, "annex_cable_tray", Vector3(13.0, 8.0, tray_z), Vector3(10.6, 0.12, 0.16), METAL, 0.004, false, Vector3.ZERO, false)
		for hanger: float in [10.0, 12.4, 14.8, 17.2]:
			kit.chamfer_box(architecture, "annex_tray_hanger", Vector3(hanger, 8.09, tray_z), Vector3(0.03, 0.18, 0.03), METAL, 0.004, false, Vector3.ZERO, false)
	kit.chamfer_box(architecture, "annex_conduit", Vector3(8.45, 4.1, 14.5), Vector3(0.1, 8.2, 0.1), METAL, 0.004, false, Vector3.ZERO, false)
	for index in range(4):
		kit.chamfer_box(architecture, "annex_conduit_clamp", Vector3(8.45, 1.2 + float(index) * 1.9, 14.5), Vector3(0.18, 0.06, 0.18), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
	# East media wall: framed screens with bezels and a small content grid.
	kit.chamfer_box(architecture, "annex_media_back", Vector3(17.99, 3.2, STAIR_Z), Vector3(0.06, 3.4, 4.8), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	for index in range(3):
		var panel_z: float = STAIR_Z - 1.45 + float(index) * 1.45
		kit.chamfer_box(architecture, "annex_media_frame", Vector3(17.94, 3.2, panel_z), Vector3(0.08, 3.05, 1.36), METAL, 0.006, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "annex_media_screen", Vector3(17.89, 3.2, panel_z), Vector3(0.04, 2.8, 1.2), SCREEN, 0.003, false, Vector3.ZERO, false)
		kit.box(theme_props, "annex_media_line", Vector3(17.86, 3.2 + float(index % 2) * 0.5, panel_z), Vector3(0.012, 0.03, 0.9), DIFF, false, Vector3.ZERO, false)
	# Equipment racks on the south wall: real cabinets, vents and labels.
	for index in range(4):
		var x: float = 9.4 + float(index) * 1.75
		_equipment_rack(Vector3(x, 0.0, 14.20), 0.0)
	# Gate 8 text whitelist: the 设备重地 / 安全出口 plates were removed with the
	# other non-exhibit signage.


func _build_suspended_elevator() -> void:
	var lift := Node3D.new()
	lift.name = "suspended_lift_controller"
	lift.set_script(TechElevatorScript)
	var lift_glass := StandardMaterial3D.new()
	lift_glass.resource_name = "tech_lift_glass"
	lift_glass.albedo_color = Color(0.10, 0.38, 0.62, 0.18)
	lift_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lift_glass.roughness = 0.12
	lift_glass.metallic = 0.18
	lift_glass.emission_enabled = true
	lift_glass.emission = Color(0.025, 0.13, 0.28)
	lift_glass.emission_energy_multiplier = 0.55
	materials["tech_lift_glass"] = lift_glass
	var car := Node3D.new()
	car.name = "Car"
	car.set_meta("gate9_keep_separate", true)
	car.position = Vector3(12.8, 0.28, STAIR_Z)
	lift.add_child(car)
	# Layered levitation deck: visible separation, segmented inlays and a magnetic core.
	kit.chamfer_box(car, "lift_car_deck", Vector3(0.0, 0.0, 0.0), Vector3(2.36, 0.16, 1.86), DARKSTEEL, 0.035, false)
	kit.chamfer_box(car, "lift_car_lower_fascia", Vector3(0.0, -0.105, 0.0), Vector3(2.12, 0.07, 1.62), STEEL, 0.018, false)
	kit.box(car, "lift_car_deck_inlay", Vector3(0.0, 0.084, 0.0), Vector3(2.12, 0.018, 1.62), TECH, false, Vector3.ZERO, false)
	for index in range(5):
		var panel_x: float = -0.78 + float(index) * 0.39
		kit.box(car, "lift_deck_panel", Vector3(panel_x, 0.096, 0.0), Vector3(0.36, 0.008, 1.42), DARKSTEEL if index % 2 == 0 else TECH, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.box(car, "lift_car_edge_light", Vector3(side * 1.12, 0.015, 0.0), Vector3(0.035, 0.035, 1.64), DIFF, false, Vector3.ZERO, false)
		kit.box(car, "lift_car_edge_light", Vector3(0.0, 0.015, side * 0.86), Vector3(2.16, 0.035, 0.035), LED_CYAN, false, Vector3.ZERO, false)
		_torus_ring(car, "lift_levitation_coil", Vector3(0.0, -0.165, side * 0.56), 0.24, 0.045, LED_CYAN)
		kit.box(car, "lift_car_side_rail", Vector3(side * 1.08, 1.16, 0.0), Vector3(0.07, 0.08, 1.72), DARKSTEEL, false, Vector3.ZERO, false)
		kit.box(car, "lift_car_side_light", Vector3(side * 1.12, 1.16, 0.0), Vector3(0.016, 0.018, 1.42), DIFF, false, Vector3.ZERO, false)
	# Transparent enclosure with a clear east-side entry. The glass tint and metal
	# perimeter frame make the cabin read as a real elevator pod in the shaft.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.chamfer_box(car, "lift_shell_corner", Vector3(sx * 1.08, 1.20, sz * 0.82), Vector3(0.09, 2.34, 0.09), DARKSTEEL, 0.014, false)
			kit.box(car, "lift_shell_corner_light", Vector3(sx * 1.08 - sx * 0.055, 1.20, sz * 0.82), Vector3(0.016, 2.12, 0.025), LED_CYAN, false, Vector3.ZERO, false)
	kit.box(car, "lift_shell_glass_west", Vector3(-1.04, 1.20, 0.0), Vector3(0.026, 2.12, 1.55), "tech_lift_glass", false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.box(car, "lift_shell_glass_side", Vector3(0.0, 1.20, side * 0.79), Vector3(2.02, 2.12, 0.026), "tech_lift_glass", false, Vector3.ZERO, false)
		kit.box(car, "lift_shell_side_mullion", Vector3(0.0, 1.20, side * 0.81), Vector3(1.86, 0.035, 0.045), METAL, false, Vector3.ZERO, false)
	# Split glass door leaves stay retracted at the east corners, leaving a broad entry.
	for side: float in [-1.0, 1.0]:
		kit.box(car, "lift_door_glass", Vector3(1.035, 1.20, side * 0.575), Vector3(0.026, 2.02, 0.42), "tech_lift_glass", false, Vector3.ZERO, false)
		kit.chamfer_box(car, "lift_door_frame", Vector3(1.055, 1.20, side * 0.575), Vector3(0.055, 2.08, 0.47), DARKSTEEL, 0.008, false)
		kit.box(car, "lift_door_light", Vector3(1.087, 1.20, side * 0.575), Vector3(0.012, 1.85, 0.018), DIFF, false, Vector3.ZERO, false)
	# Crown rails and the inset overhead service canopy finish the glass pod.
	kit.box(car, "lift_shell_crown_west", Vector3(-1.08, 2.36, 0.0), Vector3(0.10, 0.10, 1.70), DARKSTEEL, false, Vector3.ZERO, false)
	kit.box(car, "lift_shell_crown_east", Vector3(1.08, 2.36, 0.0), Vector3(0.10, 0.10, 1.70), DARKSTEEL, false, Vector3.ZERO, false)
	kit.box(car, "lift_shell_crown_north", Vector3(0.0, 2.36, -0.82), Vector3(2.18, 0.10, 0.10), DARKSTEEL, false, Vector3.ZERO, false)
	kit.box(car, "lift_shell_crown_south", Vector3(0.0, 2.36, 0.82), Vector3(2.18, 0.10, 0.10), DARKSTEEL, false, Vector3.ZERO, false)
	kit.box(car, "lift_shell_canopy", Vector3(-0.56, 2.30, 0.0), Vector3(0.86, 0.075, 1.40), METAL, false, Vector3.ZERO, false)
	kit.box(car, "lift_shell_canopy_light", Vector3(-0.56, 2.255, 0.0), Vector3(0.62, 0.014, 1.12), DIFF, false, Vector3.ZERO, false)
	kit.label(car, "lift_shell_brand", "MAGLEV  /  LIFT", FONT, Vector3(0.0, 2.07, 0.845), 0.0, 28, 0.0030, Color(0.72, 0.93, 1.0), Color(0.01, 0.04, 0.08, 0.92), 5)
	# The moving platform has its own body; all fixed rails remain decorative.
	var body := StaticBody3D.new()
	body.name = "LiftPlatformCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	shape_node.name = "PlatformShape"
	var platform_shape := BoxShape3D.new()
	platform_shape.size = Vector3(2.28, 0.18, 1.78)
	shape_node.shape = platform_shape
	shape_node.position.y = -0.01
	body.add_child(shape_node)
	car.add_child(body)
	_add_lift_platform_interaction(car, lift)
	# Four magnetic guide rails and a ceiling anchor frame form a light shaft.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var rx: float = 12.8 + sx * 1.30
			var rz: float = STAIR_Z + sz * 1.10
			kit.chamfer_box(architecture, "lift_guide_housing", Vector3(rx, 4.12, rz), Vector3(0.20, 7.72, 0.20), DARKSTEEL, 0.02, false)
			kit.chamfer_box(architecture, "lift_guide_rail", Vector3(rx - sx * 0.13, 4.12, rz - sz * 0.13), Vector3(0.055, 7.42, 0.055), METAL, 0.009, false)
			kit.box(theme_props, "lift_guide_light", Vector3(rx - sx * 0.14, 4.12, rz - sz * 0.14), Vector3(0.018, 7.12, 0.018), LED_CYAN, false, Vector3.ZERO, false)
			for relay: float in [0.8, 2.2, 3.6, 5.0, 6.4, 7.6]:
				kit.chamfer_box(architecture, "lift_guide_relay", Vector3(rx, relay, rz), Vector3(0.28, 0.12, 0.28), STEEL, 0.015, false)
				kit.box(theme_props, "lift_relay_lens", Vector3(rx - sx * 0.15, relay, rz - sz * 0.15), Vector3(0.022, 0.045, 0.022), DIFF, false, Vector3.ZERO, false)
	# 端梁加长到 0.16：外端比 anchor_header 端面凸出 2cm 形成可见端帽。
	# 原先 0.12 厚的端梁整根被 header 吞掉，只剩外端面与 header 端面
	# 0.00mm 同向共面（METAL vs DARKSTEEL）来回闪。
	for end_x: float in [11.50, 14.10]:
		kit.chamfer_box(architecture, "lift_anchor_crossbeam", Vector3(end_x, 8.00, STAIR_Z), Vector3(0.16, 0.12, 2.20), METAL, 0.01, false)
	kit.chamfer_box(architecture, "lift_anchor_header", Vector3(12.80, 8.00, STAIR_Z), Vector3(2.72, 0.18, 2.32), DARKSTEEL, 0.025, false)
	kit.box(theme_props, "lift_anchor_light", Vector3(12.80, 7.89, STAIR_Z), Vector3(2.35, 0.018, 1.95), DIFF, false, Vector3.ZERO, false)
	for floor_y: float in [0.02, UPPER_Y + 0.02]:
		kit.chamfer_box(architecture, "lift_docking_frame_x", Vector3(12.8, floor_y, STAIR_Z - 1.14), Vector3(2.68, 0.045, 0.09), DARKSTEEL, 0.008, false)
		kit.chamfer_box(architecture, "lift_docking_frame_x", Vector3(12.8, floor_y, STAIR_Z + 1.14), Vector3(2.68, 0.045, 0.09), DARKSTEEL, 0.008, false)
		kit.box(theme_props, "lift_docking_light", Vector3(12.8, floor_y + 0.026, STAIR_Z - 1.14), Vector3(2.42, 0.012, 0.025), DIFF, false, Vector3.ZERO, false)
		kit.box(theme_props, "lift_docking_light", Vector3(12.8, floor_y + 0.026, STAIR_Z + 1.14), Vector3(2.42, 0.012, 0.025), LED_CYAN, false, Vector3.ZERO, false)
	# Approach panels at each floor and two compact in-car destination buttons.
	_add_lift_interaction(lift, Vector3(14.55, 1.10, STAIR_Z), 1, lift, true)
	_add_lift_interaction(lift, Vector3(14.55, UPPER_Y + 1.10, STAIR_Z), 0, lift, true)
	_add_lift_interaction(car, Vector3(0.86, 0.78, -0.35), 0, lift)
	_add_lift_interaction(car, Vector3(0.86, 0.78, 0.35), 1, lift)
	kit.chamfer_box(car, "lift_inside_panel", Vector3(1.02, 0.78, 0.0), Vector3(0.07, 0.52, 0.62), DARKSTEEL, 0.012, false)
	kit.box(car, "lift_inside_button", Vector3(0.975, 0.80, -0.17), Vector3(0.025, 0.12, 0.12), DIFF, false, Vector3.ZERO, false)
	kit.box(car, "lift_inside_button", Vector3(0.975, 0.80, 0.17), Vector3(0.025, 0.12, 0.12), LED_CYAN, false, Vector3.ZERO, false)
	for floor_y: float in [0.0, UPPER_Y]:
		kit.chamfer_box(architecture, "lift_call_panel", Vector3(14.48, floor_y + 1.10, STAIR_Z), Vector3(0.10, 0.66, 0.46), DARKSTEEL, 0.016, false)
		kit.chamfer_box(architecture, "lift_call_screen", Vector3(14.54, floor_y + 1.30, STAIR_Z), Vector3(0.018, 0.20, 0.31), SCREEN, 0.004, false)
		kit.box(theme_props, "lift_call_button", Vector3(14.55, floor_y + 0.99, STAIR_Z), Vector3(0.025, 0.15, 0.15), DIFF, false, Vector3.ZERO, false)
		var direction_text := "1  >  2" if floor_y < 1.0 else "2  >  1"
		kit.label(theme_props, "lift_floor_display", direction_text, FONT, Vector3(14.56, floor_y + 1.32, STAIR_Z), 90.0, 28, 0.0025, Color(0.66, 0.92, 1.0), Color(0.0, 0.02, 0.05, 0.96), 4)
	theme_props.add_child(lift)


func _add_lift_platform_interaction(car: Node3D, controller: Node) -> void:
	var area := Area3D.new()
	area.name = "LiftCabinClickTarget"
	area.collision_layer = 1 << 2
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("elevator_controller", controller)
	area.set_meta("elevator_platform", true)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.20, 2.26, 1.66)
	shape_node.shape = shape
	area.position = Vector3(0.0, 1.18, 0.0)
	area.add_child(shape_node)
	car.add_child(area)


func _add_lift_interaction(parent: Node3D, position: Vector3, stop: int, controller: Node = null, ride: bool = false) -> void:
	var area := Area3D.new()
	area.name = "LiftControl_%d" % stop
	area.collision_layer = 1 << 2
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("elevator_stop", stop)
	area.set_meta("elevator_controller", controller if controller != null else parent)
	area.set_meta("elevator_ride", ride)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42, 0.82, 0.62)
	shape_node.shape = shape
	area.position = position
	area.add_child(shape_node)
	parent.add_child(area)


# ---------------------------------------------------------------------------
# 6. 跨厅天桥：连接上层环厅与环幕环廊# ---------------------------------------------------------------------------


func _build_bridge() -> void:
	kit.floor_rect("bridge_deck", Rect2(-BRIDGE_HW, BRIDGE_Z0, BRIDGE_HW * 2.0, BRIDGE_Z1 - BRIDGE_Z0), UPPER_Y, 0.25, TECH)
	for side: float in [-1.0, 1.0]:
		var x: float = side * BRIDGE_HW
		_railing_segment("bridge_rail", Vector3(x, UPPER_Y, BRIDGE_Z0), Vector3(x, UPPER_Y, BRIDGE_Z1), 1.1, METAL, true)
		kit.chamfer_box(architecture, "bridge_deck_edge", Vector3(x * 0.985, UPPER_Y + 0.02, 2.85), Vector3(0.09, 0.05, 1.65), DARKSTEEL, 0.004, false, Vector3.ZERO, false)
		kit.box(theme_props, "bridge_deck_light", Vector3(x * 0.96, UPPER_Y + 0.012, 2.85), Vector3(0.03, 0.006, 1.4), DIFF, false, Vector3.ZERO, false)
	# Under-deck structure: box joists and a slatted soffit grille.
	for index in range(3):
		var z: float = 2.3 + float(index) * 0.6
		kit.chamfer_beam_between(architecture, "bridge_cross_beam", Vector3(-1.42, UPPER_Y - 0.26, z), Vector3(1.42, UPPER_Y - 0.26, z), 0.17, 0.17, WALL, 0.008, false)
	kit.slat_panel(architecture, "bridge_soffit_grille", Vector3(0.0, UPPER_Y - 0.17, 2.85), Vector3(2.7, 0.05, 1.5), 0.05, 0.09, DARKSTEEL, 0.0, false, false)
	# Bridge portals: steel door surrounds recessed into the two ring walls, with
	# a vertical light slot on each jamb.
	for portal_z: float in [1.87, 3.90]:
		kit.door_frame(architecture, "bridge_portal", Vector3(0.0, UPPER_Y, portal_z), 3.3, 2.5, 0.5, DARKSTEEL, 0.0, DARKSTEEL)
		for side: float in [-1.0, 1.0]:
			kit.chamfer_box(theme_props, "bridge_portal_light", Vector3(side * 1.72, UPPER_Y + 1.28, portal_z), Vector3(0.05, 2.2, 0.02), DIFF, 0.004, false, Vector3.ZERO, false)
			kit.chamfer_box(architecture, "bridge_portal_tray", Vector3(side * 1.70, UPPER_Y + 1.28, portal_z), Vector3(0.10, 2.3, 0.06), DARKSTEEL, 0.005, false, Vector3.ZERO, false)
	# Two linear luminaires wash the bridge deck from above.
	for index in range(2):
		_linear_light("bridge_luminaire", Vector3(0.0, UPPER_Y + 2.58, 2.35 + float(index) * 1.0), Vector3(1.7, 0.09, 0.2), 0.0)


# ---------------------------------------------------------------------------
# 7. 灯槽门槛：矩形楼板与圆形楼板交接处的可走发光门槛# ---------------------------------------------------------------------------


func _build_light_thresholds() -> void:
	_light_threshold("threshold_connector_hall", 0.0, 1.87, 0.0, Vector2(4.2, 0.62))
	_light_threshold("threshold_connector_foyer", 0.0, 3.9, 0.0, Vector2(4.2, 0.62))
	_light_threshold("threshold_bridge_hall", 0.0, 1.87, UPPER_Y, Vector2(3.4, 0.62))
	_light_threshold("threshold_bridge_foyer", 0.0, 3.9, UPPER_Y, Vector2(3.4, 0.62))
	_light_threshold("threshold_annex_ground", 8.1, 12.0, 0.0, Vector2(0.7, 5.6))
	_light_threshold("threshold_annex_upper", 8.1, 12.0, UPPER_Y, Vector2(0.7, 5.6))
	# Door surrounds for the foyer ring-wall openings (tunnel, annex, bridge).
	kit.door_frame(architecture, "foyer_door_tunnel", Vector3(0.0, 0.0, 19.92), 5.4, 4.10, 0.5, DARKSTEEL, 0.0, DARKSTEEL)
	kit.door_frame(architecture, "foyer_opening_annex", Vector3(7.94, 0.0, 12.0), 5.3, 4.10, 0.5, DARKSTEEL, 90.0, DARKSTEEL)
	kit.door_frame(architecture, "foyer_opening_annex_upper", Vector3(7.94, UPPER_Y, 12.0), 5.3, 2.4, 0.5, DARKSTEEL, 90.0, DARKSTEEL)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "foyer_tunnel_jamb_light_tray", Vector3(side * 2.72, 2.05, 19.88), Vector3(0.08, 3.9, 0.08), DARKSTEEL, 0.005, false, Vector3.ZERO, false)
		kit.box(theme_props, "foyer_tunnel_jamb_light", Vector3(side * 2.72, 2.05, 19.835), Vector3(0.028, 3.7, 0.02), DIFF, false, Vector3.ZERO, false)


# ---------------------------------------------------------------------------
# 灯光：深蓝底+ 青色科技点缀 + 暖白重点光（三层）# ---------------------------------------------------------------------------


func _build_lighting() -> void:
	var cool := Color(0.46, 0.68, 1.0)
	var cyan := Color(0.36, 0.82, 1.0)
	var warm_white := Color(1.0, 0.92, 0.8)
	var warm_soft := Color(1.0, 0.84, 0.64)
	# (comment)
	# Plaza: the two 6.3 m light masts are the visible source for this fill.
	add_omni("plaza_fill", Vector3(0.0, 6.0, 30.5), 3.4, 13.0, cool, true)
	add_omni("plaza_warm", Vector3(0.0, 3.2, 27.4), 2.0, 8.0, warm_soft, false)
	add_spot("facade_wash", Vector3(-5.0, 7.0, 28.6), Vector3(-2.6, 5.4, 26.2), 5.0, 17.0, 48.0, warm_white, false, true)
	add_spot("facade_wash", Vector3(5.0, 7.0, 28.6), Vector3(2.6, 5.4, 26.2), 5.0, 17.0, 48.0, warm_white, false, true)
	# (comment)
	add_omni("tunnel_fill", Vector3(0.0, 3.4, 24.2), 3.4, 7.5, warm_soft, true)
	add_omni("tunnel_fill", Vector3(0.0, 3.2, 21.4), 2.8, 6.5, cyan, false)
	# (comment)
	add_omni("foyer_atrium", Vector3(0.0, 6.6, 12.0), 5.6, 14.0, warm_white, true)
	add_omni("foyer_pit", Vector3(0.0, 1.6, 12.0), 2.6, 8.0, warm_soft, true)
	add_omni("foyer_ring", Vector3(-4.4, 3.4, 12.0), 2.0, 9.0, cool, false)
	add_omni("foyer_ring", Vector3(4.4, 3.4, 12.0), 2.0, 9.0, cool, false)
	add_omni("foyer_upper", Vector3(0.0, 6.0, 15.4), 1.8, 8.0, cyan, false)
	# (comment)
	add_omni("connector_fill", Vector3(0.0, 3.4, 2.85), 2.4, 6.0, warm_white, true)
	# (comment)
	add_omni("hall_crown", Vector3(0.0, 9.2, -8.5), 8.5, 21.0, warm_white, true)
	add_omni("hall_floor", Vector3(0.0, 2.8, -8.5), 5.6, 17.0, cool, true)
	add_omni("hall_air", Vector3(0.0, 6.4, -8.5), 4.0, 16.0, Color(0.55, 0.74, 1.0), false)
	add_omni("under_catwalk", Vector3(-6.6, 2.4, -8.5), 2.4, 9.5, warm_soft, false)
	add_omni("under_catwalk", Vector3(6.6, 2.4, -8.5), 2.4, 9.5, warm_soft, false)
	for index in range(2):
		var angle: float = PI * 0.75 + PI * float(index)
		# 同类 y 缺省 bug：洗幕灯的目标点本应在环幕 2.2 m 高度，漏传后照到地面。
		var target: Vector3 = _ring_point(Vector3(HALL.x, 2.2, HALL.z), 8.7, angle, 2.2)
		var inward: Vector3 = _ring_point(HALL, 7.0, angle)
		add_spot("hall_screen_wash", Vector3(inward.x, 9.6, inward.z), target, 3.0, 17.0, 40.0, warm_white, false, true)
	# (comment)
	add_omni("annex_ground", Vector3(12.6, 3.4, 12.0), 4.2, 10.0, warm_white, true)
	add_omni("annex_upper", Vector3(10.6, 6.2, 12.0), 2.2, 8.0, cyan, false)
	add_omni("annex_lift_glass_fill", Vector3(12.8, 3.6, 12.0), 1.8, 5.2, cyan, false)
	add_spot("annex_lift_spot", Vector3(12.8, 7.6, 12.0), Vector3(12.8, 1.3, 12.0), 2.4, 12.0, 34.0, cool, false, true)
	# (comment)
	add_omni("bridge_fill", Vector3(0.0, 5.2, 2.85), 3.2, 6.0, warm_white, false)
	add_omni("bridge_soffit", Vector3(0.0, 3.5, 2.7), 1.4, 5.0, cyan, false)
	# (comment)
	for marker in anchors:
		var kind := String(marker.get_meta("kind", "plinth"))
		var anchor_position: Vector3 = marker.global_position
		var forward: Vector3 = -marker.global_transform.basis.z
		if kind == "wall":
			add_spot(
				"anchor_wash",
				anchor_position + forward * 2.3 + Vector3(0.0, 2.4, 0.0),
				anchor_position + forward * 0.35 + Vector3(0.0, 1.5, 0.0),
				2.0, 6.0, 32.0, warm_white, false, true
			)
		elif kind == "floor":
			add_spot(
				"anchor_down",
				anchor_position + Vector3(0.7, 4.4, 0.5),
				anchor_position + Vector3(0.0, 0.9, 0.0),
				1.9, 6.0, 28.0, warm_white, false, true
			)
		else:
			add_spot(
				"anchor_down",
				anchor_position + Vector3(0.55, 3.4, 0.42),
				anchor_position + Vector3(0.0, 1.0, 0.0),
				2.1, 5.0, 28.0, warm_white, false, true
			)


# ---------------------------------------------------------------------------
# 细节道具：导览台# ---------------------------------------------------------------------------

func _build_props() -> void:
	# 2026-12-20：正门立面上的馆名招牌（facade_identity_plate + facade_title
	# "科技沉浸馆" + facade_subtitle）已按要求整组删除，正门只保留建筑本体与灯光，
	# 不再放馆名文字/牌子。
	# 科技导览台。2026-12-19：环形门厅近媒体隧道口那台 (-2.4, 17.2) 按用户
	# 要求删除（立式圆柱+斜屏，正好挡在门厅入口动线上）；另两台保留。
	_kiosk(Vector3(2.6, 0.0, -0.9), -25.0)
	_kiosk(Vector3(9.6, 0.0, 13.7), 90.0)
	# 2026-12-20 资产优化：环形门厅补真实扫描点睛件——角落一台咖啡车
	# （Poly Haven CoffeeCart_01 扫描）、媒体隧道口两侧盆栽、西北角一组
	# 复古科技藏品（老电视/摄影机/万用表）。全部登记 floor_obstacles。
	var cart := add_hero_asset("coffee_cart_01", Vector3(-6.05, 0.0, 9.85), 34.0, {"name": "hero_foyer_coffee_cart"})
	if cart != null:
		cart.scale = Vector3.ONE * 1.0
	for plant_spec: Array in [[Vector3(-2.75, 0.0, 17.6), 8.0, "potted_plant_a_01"], [Vector3(2.75, 0.0, 17.6), -8.0, "potted_plant_b_01"]]:
		add_hero_asset(String(plant_spec[2]), plant_spec[0], float(plant_spec[1]), {"name": "hero_foyer_plant"})
	var retro_origin := Vector3(-5.3, 0.0, 16.3)
	add_hero_asset("tv_vintage_01", retro_origin, 64.0, {"name": "hero_foyer_retro_tv"})
	add_hero_asset("video_cam_vintage_01", retro_origin + Vector3(0.62, 0.0, 0.18), 96.0, {"name": "hero_foyer_retro_cam"})
	add_hero_asset("multimeter_retro_01", retro_origin + Vector3(0.30, 0.0, -0.44), 140.0, {"name": "hero_foyer_retro_meter"})


func _kiosk(position: Vector3, yaw_degrees: float) -> void:
	var group := Node3D.new()
	group.name = "kiosk"
	group.position = position
	group.rotation.y = deg_to_rad(yaw_degrees)
	theme_props.add_child(group)
	# Multi-part information kiosk: cast steel column on a foot plate, a framed
	# touch screen with its own light slot, and a lit wayfinding ring.
	kit.chamfer_box(group, "kiosk_foot", Vector3(0.0, 0.02, 0.0), Vector3(0.56, 0.04, 0.46), DARKSTEEL, 0.008, false, Vector3.ZERO, false)
	kit.cylinder(group, "kiosk_column", Vector3(0.0, 0.55, 0.06), 0.26, 1.1, METAL, false, Vector3.ZERO, false, 18)
	kit.chamfer_box(group, "kiosk_neck", Vector3(0.0, 1.12, 0.0), Vector3(0.3, 0.14, 0.26), DARKSTEEL, 0.006, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "kiosk_screen_frame", Vector3(0.0, 1.32, -0.1), Vector3(0.92, 0.62, 0.09), DARKSTEEL, 0.008, false, Vector3(0.35, 0.0, 0.0), false)
	kit.chamfer_box(group, "kiosk_screen", Vector3(0.0, 1.32, -0.145), Vector3(0.82, 0.52, 0.03), SCREEN, 0.003, false, Vector3(0.35, 0.0, 0.0), false)
	kit.box(group, "kiosk_screen_line", Vector3(0.0, 1.45, -0.163), Vector3(0.6, 0.02, 0.01), DIFF, false, Vector3(0.35, 0.0, 0.0), false)
	_torus_ring(theme_props, "kiosk_ring_housing", position + Vector3(0.0, 1.02, 0.0), 0.34, 0.032, DARKSTEEL)
	_torus_ring(theme_props, "kiosk_ring_light", position + Vector3(0.0, 0.99, 0.0), 0.34, 0.012, DIFF)


# ---------------------------------------------------------------------------
# 圆环组合辅助# ---------------------------------------------------------------------------


func _ring_point(center: Vector3, radius: float, angle: float, y: float = 0.0) -> Vector3:
	return Vector3(center.x + cos(angle) * radius, y, center.z + sin(angle) * radius)


func _tangent_yaw(angle: float) -> float:
	return -angle - PI * 0.5


## Angles (radians, same convention as `_ring_point`) of the wall exhibit anchors
## that sit on the immersive hall's screen ring. The lower media band and the
## authored wall art share one vertical slot, so the ring screen modules keep
## clear of these angles: exhibits are bound at runtime by the bundle, after the
## theme has already been built.
func _ring_wall_anchor_angles() -> Array:
	var angles: Array = []
	for marker in anchors:
		if String(marker.get_meta("kind", "plinth")) != "wall":
			continue
		var position: Vector3 = marker.global_position
		var offset := Vector2(position.x - HALL.x, position.z - HALL.z)
		var radius := offset.length()
		if radius < HALL_WALL_R - 1.5 or radius > HALL_WALL_R + 0.5:
			continue
		angles.append(atan2(offset.y, offset.x))
	return angles


func _skip_spans(specs: Array) -> Array:
	var spans: Array = []
	for raw in specs:
		var spec: Dictionary = raw
		var center_angle: float = float(spec.get("angle", 0.0))
		var half: float = float(spec.get("half", 0.1))
		var from: float = center_angle - half
		var to: float = center_angle + half
		spans.append({"from": from, "to": to})
		if from < 0.0:
			spans.append({"from": from + TAU, "to": TAU + 0.001})
		if to > TAU:
			spans.append({"from": -0.001, "to": to - TAU})
	return spans


func _near_angle(angle: float, targets: Array, tolerance: float) -> bool:
	# 判断环形装饰是否落在门洞角度范围内，避免墙板/屏幕横在门洞上。
	for raw in targets:
		if absf(wrapf(angle - float(raw), -PI, PI)) <= tolerance:
			return true
	return false


func _ring_box(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	radius: float,
	angle: float,
	center_y: float,
	tangent_size: float,
	height: float,
	radial_size: float,
	material_key: String,
	collision: bool = false,
	cast_shadow: bool = true
) -> MeshInstance3D:
	return kit.box(
		parent,
		node_name,
		_ring_point(center, radius, angle, center_y),
		Vector3(tangent_size, height, radial_size),
		material_key,
		collision,
		Vector3(0.0, _tangent_yaw(angle), 0.0),
		cast_shadow
	)


func _ring_strip(
	node_name: String,
	center: Vector3,
	radius: float,
	base_y: float,
	height: float,
	thickness: float,
	material_key: String,
	segments: int = 32,
	skips: Array = [],
	collision: bool = false
) -> int:
	return kit.curved_wall(
		node_name,
		Vector3(center.x, base_y, center.z),
		radius, 0.0, TAU,
		height, thickness, material_key,
		segments, collision, skips
	)


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _ring_skipped(angle: float, spans: Array) -> bool:
	for raw in spans:
		var span: Dictionary = raw
		if angle >= float(span.get("from", 0.0)) and angle <= float(span.get("to", 0.0)):
			return true
	return false


## Complement of the skip spans on [0, TAU): used so rails and glass stop at a
## doorway instead of bridging it.
func _ring_arcs(spans: Array) -> Array:
	var sorted: Array = []
	for raw in spans:
		var span: Dictionary = raw
		var from: float = clampf(float(span.get("from", 0.0)), 0.0, TAU)
		var to: float = clampf(float(span.get("to", 0.0)), 0.0, TAU)
		if to - from > 0.001:
			sorted.append({"from": from, "to": to})
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["from"]) < float(b["from"])
	)
	var arcs: Array = []
	var cursor := 0.0
	for raw in sorted:
		var span: Dictionary = raw
		if float(span["from"]) > cursor + 0.001:
			arcs.append({"from": cursor, "to": float(span["from"])})
		cursor = maxf(cursor, float(span["to"]))
	if cursor < TAU - 0.001:
		arcs.append({"from": cursor, "to": TAU})
	if arcs.is_empty():
		arcs.append({"from": 0.0, "to": TAU})
	return arcs


## Circular balustrade: batched posts (one draw call), torus handrail + cap,
## glass infill band and a thin collision ring. Replaces the old per-segment
## kit.railing chain that cost ~9 draw calls per segment.
func _ring_railing(
	node_name: String,
	center: Vector3,
	radius: float,
	base_y: float,
	rail_height: float,
	count: int,
	material_key: String = METAL,
	skips: Array = [],
	glass: bool = true
) -> void:
	var post_transforms: Array[Transform3D] = []
	var plate_transforms: Array[Transform3D] = []
	for index in range(count):
		var angle: float = TAU * float(index) / float(count)
		if _ring_skipped(angle, skips):
			continue
		var point: Vector3 = _ring_point(center, radius, angle)
		post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(point.x, base_y + rail_height * 0.5, point.z)))
		plate_transforms.append(Transform3D(Basis.IDENTITY, Vector3(point.x, base_y + 0.007, point.z)))
	kit.multimesh(node_name + "_posts", _box_mesh(Vector3(0.058, rail_height, 0.058)), material_key, post_transforms)
	kit.multimesh(node_name + "_post_plates", _box_mesh(Vector3(0.098, 0.014, 0.098)), DARKSTEEL, plate_transforms, false)
	var handrail_y: float = base_y + rail_height
	if skips.is_empty():
		_torus_ring(architecture, node_name + "_handrail", Vector3(center.x, handrail_y, center.z), radius, 0.036, material_key)
		_torus_ring(architecture, node_name + "_handrail_cap", Vector3(center.x, handrail_y + 0.038, center.z), radius, 0.024, DARKSTEEL)
		_torus_ring(architecture, node_name + "_midrail", Vector3(center.x, base_y + rail_height * 0.55, center.z), radius, 0.016, DARKSTEEL)
	else:
		for raw_arc in _ring_arcs(skips):
			var arc: Dictionary = raw_arc
			var from: float = float(arc["from"])
			var to: float = float(arc["to"])
			var arc_segments: int = maxi(2, int(ceil((to - from) / TAU * 20.0)))
			kit.curved_wall(node_name + "_handrail", Vector3(center.x, handrail_y - 0.03, center.z), radius,
				from, to, 0.062, 0.07, material_key, arc_segments, false, [])
			kit.curved_wall(node_name + "_midrail", Vector3(center.x, base_y + rail_height * 0.55, center.z), radius,
				from, to, 0.032, 0.045, DARKSTEEL, arc_segments, false, [])
	if glass:
		for raw_arc in _ring_arcs(skips):
			var arc: Dictionary = raw_arc
			var from: float = float(arc["from"])
			var to: float = float(arc["to"])
			var arc_segments: int = maxi(4, int(ceil((to - from) / TAU * 24.0)))
			kit.curved_wall(node_name + "_glass", Vector3(center.x, base_y + 0.045, center.z), radius,
				from, to, rail_height * 0.52, 0.012, DISPLAY_GLASS, arc_segments, false, [])
	for index in range(count):
		var a0: float = TAU * float(index) / float(count)
		var a1: float = TAU * float(index + 1) / float(count)
		if _ring_skipped((a0 + a1) * 0.5, skips):
			continue
		var p0: Vector3 = _ring_point(center, radius, a0)
		var p1: Vector3 = _ring_point(center, radius, a1)
		var chord: Vector3 = p1 - p0
		kit.add_collision_transform(
			Vector3((p0.x + p1.x) * 0.5, base_y + rail_height * 0.5, (p0.z + p1.z) * 0.5),
			Basis(Vector3.UP, atan2(-chord.z, chord.x)),
			Vector3(chord.length() + 0.06, rail_height, 0.14), node_name + "_collision"
		)


func _railing_segment(
	node_name: String,
	start: Vector3,
	end: Vector3,
	rail_height: float,
	material_key: String,
	glass: bool = true
) -> void:
	kit.railing(
		node_name, Vector3(start.x, 0.0, start.z), Vector3(end.x, 0.0, end.z),
		rail_height, 1.6, material_key, start.y, true, glass
	)


## Recessed circular light cove: a dark steel shade above the diffuser ring, so
## the emitter never reads as a floating neon tube.
func _ring_cove(
	node_name: String,
	center: Vector3,
	radius: float,
	y: float,
	light_tube: float = 0.017,
	light_key: String = DIFF,
	shade: bool = true
) -> void:
	if shade:
		# The shade sits directly over the lit ring and overlaps it from above, so
		# the cove reads as light recessed under a metal lip, not a neon tube.
		_torus_ring(architecture, node_name + "_shade", Vector3(center.x, y + 0.042, center.z), radius - 0.012, 0.058, DARKSTEEL)
	_torus_ring(theme_props, node_name + "_light", Vector3(center.x, y, center.z), radius, light_tube, light_key)


## LED inlay flush with the floor: steel tray ring plus a thinner diffuser ring
## set inside it.
func _floor_led_ring(node_name: String, center: Vector3, radius: float, y: float, light_key: String = DIFF) -> void:
	_torus_ring(architecture, node_name + "_tray", Vector3(center.x, y + 0.002, center.z), radius, 0.032, DARKSTEEL)
	_torus_ring(theme_props, node_name + "_light", Vector3(center.x, y + 0.014, center.z), radius - 0.024, 0.013, light_key)


## Recessed linear luminaire: chamfered steel body with an inset diffuser strip.
## `size` is the housing (x = length, y = depth, z = width); the lit face points
## down (-Y) or along the yaw local -Z for wall runs.
func _linear_light(
	node_name: String,
	center: Vector3,
	size: Vector3,
	yaw_degrees: float,
	light_key: String = DIFF,
	body_key: String = DARKSTEEL
) -> void:
	var rotation := Vector3(0.0, deg_to_rad(yaw_degrees), 0.0)
	kit.chamfer_box(architecture, node_name + "_body", center, size, body_key, 0.006, false, rotation, false)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	var light_size := Vector3(maxf(size.x - 0.10, 0.05), 0.012, maxf(size.z - 0.026, 0.02))
	var light_center: Vector3 = center - basis * Vector3(0.0, size.y * 0.5 - 0.008, 0.0)
	kit.chamfer_box(theme_props, node_name + "_light", light_center, light_size, light_key, 0.003, false, rotation, false)


## Vertical light slot recessed into a wall: steel back plate, cheeks and a
## diffuser face, so the wall gets a modelled light element instead of a sticker.
func _wall_light_slot(
	node_name: String,
	center: Vector3,
	width: float,
	height: float,
	depth: float,
	yaw_degrees: float,
	light_key: String = DIFF
) -> void:
	var rotation := Vector3(0.0, deg_to_rad(yaw_degrees), 0.0)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	kit.chamfer_box(architecture, node_name + "_back",
		center + basis * Vector3(0.0, 0.0, depth * 0.5), Vector3(width + 0.10, height + 0.10, 0.03),
		DARKSTEEL, 0.008, false, rotation, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, node_name + "_cheek",
			center + basis * Vector3(side * (width * 0.5 + 0.02), 0.0, depth * 0.35),
			Vector3(0.035, height + 0.10, depth * 0.7), DARKSTEEL, 0.005, false, rotation, false)
	kit.chamfer_box(theme_props, node_name + "_light",
		center - basis * Vector3(0.0, 0.0, depth * 0.5 - 0.012), Vector3(width, height, 0.016),
		light_key, 0.004, false, rotation, false)


## Ring of visible downlight bodies under a circular ceiling (aligned with the
## venue's OmniLight rig so every light in the room has a fixture).
func _ring_downlights(
	node_name: String,
	center: Vector3,
	radius: float,
	y: float,
	count: int,
	angle_offset: float = 0.0,
	scale_value: float = 1.0
) -> void:
	for index in range(count):
		var angle: float = TAU * float(index) / float(count) + angle_offset
		var point: Vector3 = _ring_point(center, radius, angle)
		kit.light_fixture(theme_props, node_name, Vector3(point.x, y, point.z),
			"downlight", DARKSTEEL, LENS, 0.0, scale_value)


func _screen_band(
	node_name: String,
	center: Vector3,
	radius: float,
	base_y: float,
	height: float,
	start_angle: float,
	span: float,
	panels: int,
	segments_per_panel: int,
	material_key: String
) -> void:
	var step: float = span / float(panels)
	for index in range(panels):
		var a0: float = start_angle + step * float(index) + 0.010
		var a1: float = start_angle + step * float(index + 1) - 0.010
		# All panels share the dark screen substrate; brightness comes from the
		# small content grid, never from a whole panel turned into a light box.
		var panel_material: String = material_key
		kit.curved_wall(
			"%s_%02d" % [node_name, index],
			Vector3(center.x, base_y, center.z),
			radius, a0, a1,
			height, 0.08, panel_material,
			segments_per_panel, false, []
		)


func _screen_seams(
	node_name: String,
	center: Vector3,
	radius: float,
	base_y: float,
	height: float,
	start_angle: float,
	span: float,
	panels: int,
	material_key: String
) -> void:
	var step: float = span / float(panels)
	for index in range(panels):
		var angle: float = start_angle + step * float(index)
		# Gate 8 S2: the mullion used to hang 1.5 cm off the band with a 10 cm
		# protruding lip; it is now 3 cm proud and 8 cm embedded, so it fills the
		# V-groove between the chord-approximated panels instead of floating.
		_ring_box(architecture, node_name, center, radius, angle, base_y + height * 0.5, 0.07, height, 0.11, material_key, false, false)


func _screen_content(
	node_name: String,
	center: Vector3,
	radius: float,
	base_y: float,
	height: float,
	start_angle: float,
	span: float,
	panels: int,
	hero_samples: Array = [],
	ring_hero: bool = false,
	hero_avoid: Array = []
) -> void:
	# Editorial content grid. Gate 8 S2: the content tiles used to sit 7 cm proud
	# of the faceted screen band (the band is a chord approximation, so the tiles
	# floated over the V-groove at every panel seam). Every tile now gets a dark
	# steel housing plate whose back is embedded in the band and whose front
	# reaches in front of the shallowest chord; the tile is recessed 1 cm into it.
	# Emitters are dialled down (no WARM / LENS hero blocks) so the content reads
	# as a screen instead of white light boxes. Housings are batched into one
	# MultiMesh and content into one MultiMesh per emissive key, so the whole ring
	# costs 4 draw calls instead of 240.
	var step: float = span / float(panels)
	var housing_transforms: Array[Transform3D] = []
	var content_transforms: Dictionary = {}
	var housing_radius: float = radius + 0.055
	var content_radius: float = radius - 0.008
	# The band panels are chord boxes whose centre radius is SCREEN_R (the content
	# grid above is authored 0.12 m in front of that centre, i.e. at `radius`), so
	# the hall-facing band face sits 0.04 m inside `radius + 0.12`.
	var band_face: float = radius + 0.08
	var ring_seat: float = band_face - RING_PANEL_SCREEN_Z - RING_PANEL_PROUD
	for index in range(panels):
		var angle: float = start_angle + step * (float(index) + 0.5)
		var panel_width: float = step * radius * 0.80
		var sample_hero: bool = hero_samples.has(index)
		# Gate 10 hero: every replaceable panel carries the authored ring screen
		# module instead of the editorial tiles, including the five slots that
		# GATE9 had dressed with the smaller media_panel_01 (1.56 x 0.67 m): one
		# ring now uses one module size/language. The module's screen faces local
		# -Z, so the tangent yaw is flipped 180 deg to face the ring centre (the
		# media panel faces +Z and needs no flip). Its true arc is far tighter than
		# the 9.9 m hall ring: the screen centre sits on the band face, the rim/end
		# posts stand proud and the shell back beds into the band. All five legacy
		# tiles+housings for the panel are skipped from the batches (same skip
		# pattern as the GATE9 hero block) because the 1.94 x 1.24 m module would
		# otherwise clip through the floating editorial plates. Slots that sit on a
		# ring-wall exhibit anchor fall through to the procedural Gate 8/9 look.
		if ring_hero and not _near_angle(angle, hero_avoid, RING_PANEL_ANCHOR_CLEARANCE):
			var ring_panel := _spawn_hero("screen_ring_panel_01",
				_ring_point(center, ring_seat, angle, base_y + height * 0.60),
				rad_to_deg(_tangent_yaw(angle)) + 180.0, Vector3.ONE,
				{"name": "%s_ring_hero_%02d" % [node_name, index]})
			if ring_panel != null:
				continue
		var tiles: Array[Dictionary] = [
			{"w": panel_width * 0.42, "h": 0.40, "y": base_y + height * 0.60, "mat": SOFT, "offset": 0.0, "is_hero": true},
			{"w": panel_width * 0.22, "h": 0.045, "y": base_y + height * 0.34, "mat": SOFT, "offset": -step * 0.24},
			{"w": panel_width * 0.30, "h": 0.010, "y": base_y + height * 0.72, "mat": DIFF, "offset": step * 0.18},
			{"w": panel_width * 0.62, "h": 0.018, "y": base_y + height * 0.12, "mat": SOFT, "offset": step * 0.06},
			{"w": panel_width * 0.06, "h": 0.26, "y": base_y + height * 0.48, "mat": PANEL, "offset": step * 0.30},
		]
		for tile in tiles:
			var tile_angle: float = angle + float(tile["offset"])
			var basis := Basis(Vector3.UP, _tangent_yaw(tile_angle))
			# Gate 9 hero sample (fallback only when ring_hero is off): swap the
			# editorial hero block for the media panel GLB and drop both the legacy
			# tile and its housing from the batches, so nothing floats behind it.
			if bool(tile.get("is_hero", false)) and sample_hero:
				var panel_hero := _spawn_hero("media_panel_01",
					_ring_point(center, content_radius, tile_angle, float(tile["y"])),
					rad_to_deg(_tangent_yaw(tile_angle)),
					Vector3(float(tile["w"]) / 1.2, float(tile["h"]) / 0.82, 1.0),
					{"name": "%s_panel_hero_%02d" % [node_name, index]})
				if panel_hero != null:
					continue
			housing_transforms.append(Transform3D(
				basis * Basis.from_scale(Vector3(float(tile["w"]) + 0.07, float(tile["h"]) + 0.07, 0.13)),
				_ring_point(center, housing_radius, tile_angle, float(tile["y"]))))
			var key := String(tile["mat"])
			var transforms: Array = content_transforms.get(key, [])
			transforms.append(Transform3D(
				basis * Basis.from_scale(Vector3(float(tile["w"]), float(tile["h"]), 0.02)),
				_ring_point(center, content_radius, tile_angle, float(tile["y"]))))
			content_transforms[key] = transforms
	if not housing_transforms.is_empty():
		kit.multimesh(node_name + "_housing", _box_mesh(Vector3.ONE), DARKSTEEL, housing_transforms, false)
	for key in content_transforms.keys():
		var typed: Array[Transform3D] = []
		for item in content_transforms[key]:
			typed.append(item)
		kit.multimesh(node_name + "_" + String(key), _box_mesh(Vector3.ONE), String(key), typed, false)


func _torus_ring(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	radius: float,
	tube: float,
	material_key: String,
	vertical: bool = false
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = maxf(0.02, radius - tube)
	mesh.outer_radius = radius + tube
	mesh.rings = 48
	mesh.ring_segments = 10
	instance.mesh = mesh
	instance.material_override = materials[material_key]
	instance.position = position
	if vertical:
		instance.rotation.x = PI * 0.5
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


# ---------------------------------------------------------------------------
# 行走面辅助：无台沿的坡道、楼梯护栏、灯槽门槛# ---------------------------------------------------------------------------


func _flat_ramp(node_name: String, start: Vector3, end: Vector3, width: float, material_key: String) -> void:
	# thickness 0.125 时 kit.ramp 的碰撞面与可视面共面；
	# 再把中心线沿坡面法线偏移半个厚度，使上下端与楼板完全齐平。
	var delta: Vector3 = end - start
	var direction: Vector3 = delta.normalized()
	var up_axis: Vector3 = (Vector3.UP - direction * direction.dot(Vector3.UP)).normalized()
	var offset: Vector3 = up_axis * 0.0625
	kit.ramp(node_name, start - offset, end - offset, width, 0.125, material_key, true)


func _stair_side_guards(bottom: Vector3, top: Vector3, sides: Array) -> void:
	var segments := 5
	for side_value: float in sides:
		for index in range(segments):
			var t0: float = float(index) / float(segments)
			var t1: float = float(index + 1) / float(segments)
			var p0: Vector3 = bottom.lerp(top, t0) + Vector3(0.0, 0.0, side_value)
			var p1: Vector3 = bottom.lerp(top, t1) + Vector3(0.0, 0.0, side_value)
			var delta: Vector3 = p1 - p0
			if delta.length() < 0.05:
				continue
			var basis := Basis.looking_at(delta, Vector3.UP)
			var middle: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, 0.55, 0.0)
			kit.add_collision_transform(middle, basis, Vector3(0.08, 1.05, delta.length() + 0.12), "stair_guard")


func _light_threshold(node_name: String, center_x: float, center_z: float, floor_y: float, size: Vector2) -> void:
	# 碰撞面齐平：唯一让脚感连续、又不会出现台沿的做法。
	kit.add_collision_box(
		Vector3(center_x, floor_y - 0.15, center_z),
		Vector3(size.x, 0.3, size.y),
		Vector3.ZERO,
		node_name + "_fill"
	)
	# 视觉上是下沉的发光门槛槽：钢槽 + 收进去的柔光条。
	kit.chamfer_box(
		theme_props, node_name + "_tray",
		Vector3(center_x, floor_y - 0.3, center_z),
		Vector3(size.x + 0.12, 0.26, size.y + 0.12),
		DARKSTEEL, 0.006, false, Vector3.ZERO, false
	)
	var led_y: float = floor_y - 0.155
	if size.y > size.x:
		for side: float in [-1.0, 1.0]:
			kit.box(
				theme_props, node_name + "_led",
				Vector3(center_x + side * size.x * 0.24, led_y, center_z),
				Vector3(0.045, 0.012, size.y - 0.14),
				DIFF, false, Vector3.ZERO, false
			)
	else:
		for side: float in [-1.0, 1.0]:
			kit.box(
				theme_props, node_name + "_led",
				Vector3(center_x, led_y, center_z + side * size.y * 0.24),
				Vector3(size.x - 0.14, 0.012, 0.045),
				DIFF, false, Vector3.ZERO, false
			)


# ---------------------------------------------------------------------------
# Gate 9 hero assets
# ---------------------------------------------------------------------------
# The shared GLB library (asset_library.gd) supplies authored hero objects. The
# procedural legacy object stays in the tree and is hidden only after the GLB
# actually spawned, so a missing/unimported asset silently falls back to the
# Gate 8 look. Collision layouts are untouched: hero assets spawn with the
# library default (collision disabled) unless a site explicitly asks for it.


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
