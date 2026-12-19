extends "res://scripts/venue_base.gd"
## 校园文化馆 · 红砖庭院 (Campus Culture Hall)
##
## A red-brick, U-shaped, two-storey campus culture building around a central
## courtyard. The plan is specific to this venue and is not shared with the
## museum / Chinese courtyard / modern / tech / gallery venues:
##
##   south forecourt -> double-height entrance hall -> central courtyard
##   west wing  : ground-floor honor corridor + upper honor gallery (interior stair)
##   east wing  : ground-floor club gallery + upper reading gallery (bookshelves)
##   north bar  : full-height auditorium, raised stage at the west end, theater
##                seats facing west, courtyard-side glazed entrance
##   upper level: open loggias around the courtyard joined by a bridge across it,
##                plus an external courtyard stair up to the bridge deck.
##
## All architecture is composed from the shared venue_build_kit primitives.
##
## 展示策略：8 个可摆放展品的展厅（forecourt / entry_hall / courtyard /
## honor_corridor / club_gallery / auditorium / honor_gallery / reading_gallery）
## 内只保留建筑与构筑、展陈家具、灯具与导视——厅内不再摆放装饰（坐具、绿化、
## 园林小品、休闲桌椅组一律不放），地面留白全部让给展台、展品与观众动线。
## 例外：前庭旗杆/校旗属入口轴线地标构筑，不算装饰，保留不动。

const BRICK := "brick_red"
const PAVING := "courtyard"
const STONE := "terrazzo_warm"
const WOOD := "school_wood"
const OAK := "oak"
const METAL := "black_metal"
const GLASS := "glass"
const CHALK := "chalkboard"
const GREEN := "school_green"
const CAMPUS_GROUND := "campus_ground"
const CAMPUS_ROAD := "campus_road"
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
## 前庭校旗布面（与砖红同色，单独命名以便旗面换料）。
const RED_CLOTH := "campus_red_cloth"
const SEAT := "theater_seat"
const SEAT_LIGHT := "theater_seat_light"
const SEAT_SHELL := "aud_seat_shell"
## 礼堂观众席从第几排开始（0 = 原第一排）。7 之后舞台前留出 8 m 展区。
const SEAT_ROW_FIRST := 7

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
	# Campus uses the authored Gate 9 material sets for actual brick, paving,
	# timber and roof tile. These are venue-local resources, so the museum and
	# other halls retain their existing calibrated palettes.
	library["brick_red"] = Materials.library_pbr("wall_brick_red", 1.85, Color(0.84, 0.76, 0.70), 0.90, 0.0, true, 0.62, 0.15)
	library["courtyard"] = Materials.library_pbr("floor_stone_paving", 2.5, Color(0.88, 0.84, 0.77), 0.92, 0.0, true, 0.62, 0.08)
	library["terrazzo_warm"] = Materials.library_pbr("floor_terrazzo_speckle", 2.2, Color(0.82, 0.75, 0.65), 0.76, 0.0, true, 0.55, 0.08)
	library["school_wood"] = Materials.library_pbr("wood_oak_plank", 1.35, Color(0.67, 0.48, 0.31), 0.78, 0.0, true, 0.58, 0.08)
	library["oak"] = Materials.library_pbr("wood_oak_plank", 0.95, Color(0.76, 0.60, 0.41), 0.72, 0.0, true, 0.50, 0.05)
	library["charcoal_tile"] = Materials.library_pbr("roof_clay_tile", 2.0, Color(0.66, 0.47, 0.34), 0.84, 0.0, true, 0.60, 0.10)
	library["red_lacquer"] = Materials.with_tint(library["red_lacquer"], Color(0.30, 0.085, 0.055), 0.56, 0.0)
	library[CAMPUS_GROUND] = Materials.pbr_from_texture_root(
		"campus_grass", "res://assets/gate3/materials/campus_grass/",
		4.6, Color(0.92, 0.95, 0.88), 0.98, 0.0, true, 0.74, 0.10
	)
	library[CAMPUS_ROAD] = Materials.library_pbr("floor_granite_dark", 3.2, Color(0.56, 0.53, 0.48), 0.94, 0.0, true, 0.42, 0.06)
	# The generated lawn shader is intentionally rough and low-sheen; its hue is
	# carried by the texture so wide shots keep natural variation rather than a
	# single saturated green block.
	_set_shader_params(library[CAMPUS_GROUND], {
		"macro_variation": 0.14,
		"macro_scale": 0.075,
		"specular_base": 0.12,
	})
	library["theater_seat"] = Materials.with_tint(library["theater_seat"], Color(0.34, 0.075, 0.055), 0.78)
	library["theater_seat_light"] = Materials.with_tint(library["theater_seat_light"], Color(0.46, 0.12, 0.085), 0.82)
	library[SEAT_SHELL] = Materials.with_tint(library["black_metal"], Color(0.10, 0.10, 0.11), 0.56, 0.32)
	_set_shader_params(library["brick_red"], {
		"macro_variation": 0.13,
		"macro_scale": 0.16,
	})
	_set_shader_params(library["school_wood"], {
		"specular_base": 0.18,
		"macro_variation": 0.10,
	})
	_set_shader_params(library["oak"], {
		"specular_base": 0.22,
	})
	_set_shader_params(library[SEAT_SHELL], {
		"specular_base": 0.30,
	})
	# World-space texel density is authored per venue: brick courses resolve at a
	# real brick scale, paving slabs stay broad, and timber grain does not stripe.
	_set_world_size(library, "brick_red", 1.85)
	_set_world_size(library, "school_wood", 1.35)
	_set_world_size(library, "oak", 0.95)
	_set_world_size(library, "courtyard", 2.5)
	_set_world_size(library, "terrazzo_warm", 2.2)
	_set_world_size(library, CAMPUS_GROUND, 4.6)
	_set_world_size(library, CAMPUS_ROAD, 3.2)
	_set_world_size(library, "stone_dark", 1.1)
	_set_world_size(library, "ceiling", 3.0)
	_set_world_size(library, "ceiling_dark", 2.2)
	_set_world_size(library, "theater_seat", 0.62)
	_set_world_size(library, "theater_seat_light", 0.58)
	library["campus_red_cloth"] = Materials.with_tint(library["canvas_light"], Color(0.50, 0.08, 0.055), 0.94)


func _set_shader_params(material: Material, values: Dictionary) -> void:
	# Venue-local shader tuning: the shared architecture shader exposes these as
	# uniforms, so overriding them on a duplicated material is enough.
	if material is ShaderMaterial:
		var shader_material := material as ShaderMaterial
		for key in values.keys():
			shader_material.set_shader_parameter(String(key), values[key])


func _set_world_size(library: Dictionary, key: String, world_size: float) -> void:
	# Gate 7: the shared helper retunes the shader world_size or the
	# StandardMaterial3D uv1_scale without this theme knowing the type.
	Materials.apply_world_size(library.get(key), world_size)


func _build_theme() -> void:
	_build_ground()
	_build_perimeter_wall()
	_build_west_wing()
	_build_east_wing()
	_build_entry_hall()
	_build_auditorium()
	_build_upper_levels()
	_build_bridge()
	_build_stairs()
	_build_courtyard_hardscape()
	_build_campus_context()


# ---------------------------------------------------------------------------
# Site: forecourt paving, aprons and campus wall.
# ---------------------------------------------------------------------------


func _build_ground() -> void:
	# Every walkable top surface is exactly y=0 so the CharacterBody has no
	# hidden steps between forecourt, courtyard, wings and entrance hall.
	kit.floor_rect("forecourt_west", Rect2(-20.0, 12.0, 11.0, 15.0), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_west_passage", Rect2(-9.0, 12.0, 3.0, 7.0), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_west_front", Rect2(-9.0, 19.0, 5.6, 8.0), 0.0, 0.4, PAVING)
	kit.floor_rect("forecourt_path", Rect2(-3.4, 19.0, 6.8, 8.0), 0.0, 0.4, STONE)
	kit.floor_rect("forecourt_east_front", Rect2(3.4, 19.0, 5.6, 8.0), 0.0, 0.4, PAVING)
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
	# Continuous campus terrain under the hall and the distant approach. Its PBR
	# grass breakup keeps the view through the entry from collapsing into a flat
	# green plane.
	kit.box(architecture, "campus_grounds", Vector3(0.0, -0.17, 62.0), Vector3(420.0, 0.3, 420.0), CAMPUS_GROUND, true)
	# The path beyond the gate widens into a forecourt and then meets the campus
	# avenue. Slab borders make the approach legible at a distance.
	kit.box(architecture, "campus_approach_walk", Vector3(0.0, 0.012, 36.0), Vector3(4.2, 0.04, 17.8), PAVING, false)
	kit.box(architecture, "campus_forecourt_paving", Vector3(0.0, 0.012, 53.0), Vector3(34.0, 0.04, 15.0), PAVING, false)
	kit.box(architecture, "campus_avenue", Vector3(0.0, 0.008, 69.0), Vector3(128.0, 0.035, 8.0), CAMPUS_ROAD, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "campus_walkway", Vector3(side * 7.0, 0.01, 93.0), Vector3(2.4, 0.035, 39.0), PAVING, false)
		kit.box(architecture, "campus_avenue_edge", Vector3(side * 7.2, 0.01, 69.0), Vector3(0.12, 0.04, 8.2), "stone_trim", false)
	# Courtyard paving threshold bands (kept light for the frame budget).
	for x in [-8.2, -2.2, 2.2, 8.2]:
		kit.box(architecture, "courtyard_joint", Vector3(x, 0.0015, 5.0), Vector3(0.06, 0.003, 13.6), DARK, false)


func _build_perimeter_wall() -> void:
	kit.wall_z("perimeter_west", -20.0, -19.0, 27.0, -0.3, 2.5, 0.4, BRICK, true)
	kit.wall_z("perimeter_east", 20.0, -19.0, 27.0, -0.3, 2.5, 0.4, BRICK, true)
	kit.wall_x("perimeter_north", -19.0, -20.0, 20.0, -0.3, 2.5, 0.4, BRICK, true)
	kit.wall_with_openings(
		"perimeter_south", Vector3(-20.0, -0.3, 27.0), Vector3(20.0, -0.3, 27.0),
		2.5, 0.4, BRICK, [{"offset": 16.6, "width": 6.8, "bottom": 0.0, "top": 2.5}]
	)
	for marker_z: float in [-19.0, 27.0]:
		kit.box(architecture, "perimeter_cap", Vector3(0.0, 2.22, marker_z), Vector3(40.2, 0.14, 0.56), DARK, false)
	for marker_x: float in [-20.0, 20.0]:
		kit.box(architecture, "perimeter_cap", Vector3(marker_x, 2.22, 4.0), Vector3(0.56, 0.14, 46.2), DARK, false)
	# Gate piers, lintel and the campus gate plaque.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "gate_pier", Vector3(side * 3.9, 1.25, 27.0), Vector3(1.0, 3.1, 1.0), BRICK, true)
		kit.box(architecture, "gate_pier_cap", Vector3(side * 3.9, 2.9, 27.0), Vector3(1.2, 0.2, 1.2), DARK, false)
		kit.cylinder(architecture, "gate_lamp_post", Vector3(side * 3.9, 3.55, 27.0), 0.07, 1.1, METAL, false, Vector3.ZERO, true, 10)
		kit.box(architecture, "gate_lamp_head", Vector3(side * 3.9, 4.18, 27.0), Vector3(0.32, 0.42, 0.32), GLOW, false, Vector3.ZERO, false)
	kit.beam_between("gate_lintel", Vector3(-3.4, 2.55, 27.0), Vector3(3.4, 2.55, 27.0), 0.5, BRICK, true, 0.7)
	kit.wall_z("perimeter_west_plinth", -19.96, -19.0, 27.0, -0.3, 0.42, 0.5, DARK, false)
	kit.wall_z("perimeter_east_plinth", 19.96, -19.0, 27.0, -0.3, 0.42, 0.5, DARK, false)
	kit.wall_x("perimeter_north_plinth", -18.96, -20.0, 20.0, -0.3, 0.42, 0.5, DARK, false)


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
	for z: float in [2.9, 7.7]:
		kit.box(architecture, "west_window_sill", Vector3(-17.62, 1.05, z), Vector3(0.55, 0.1, 1.7), DARK, false)
		kit.box(architecture, "west_window_head", Vector3(-17.62, 2.95, z), Vector3(0.5, 0.12, 1.7), DARK, false)
	kit.wall_z("west_plinth_course", -17.94, AUD_SOUTH, WING_SOUTH, 0.0, 0.6, 0.62, DARK, false)
	kit.wall_z("west_string_course", -17.92, AUD_SOUTH, WING_SOUTH, L1 - 0.16, 0.2, 0.66, DARK, false)
	# Courtyard side: open brick colonnade on the ground floor.
	for z: float in [-1.75, 1.6, 5.2, 8.4, 11.75]:
		kit.box(architecture, "west_pier", Vector3(-WING_IN, 1.9, z), Vector3(0.5, 3.8, 0.5), BRICK, true)
		kit.box(architecture, "west_pier_base", Vector3(-WING_IN, 0.18, z), Vector3(0.66, 0.36, 0.66), DARK, false)
		kit.box(architecture, "west_pier_cap", Vector3(-WING_IN, 3.62, z), Vector3(0.62, 0.14, 0.62), DARK, false)
	kit.beam_between("west_colonnade_lintel", Vector3(-WING_IN, 3.32, -1.75), Vector3(-WING_IN, 3.32, 11.75), 0.36, BRICK, false, 0.56)
	kit.wall_with_openings(
		"west_south_wall", Vector3(-WING_OUT, 0.0, WING_SOUTH), Vector3(-WING_IN, 0.0, WING_SOUTH),
		EAVE, 0.5, BRICK, [{"offset": 4.0, "width": 2.4, "bottom": 0.0, "top": 3.0}]
	)
	kit.box(architecture, "west_south_door_frame", Vector3(-12.8, 1.5, 12.28), Vector3(2.7, 3.1, 0.12), WOOD, false)
	kit.box(architecture, "west_south_door_panel", Vector3(-12.8, 1.45, 12.2), Vector3(2.3, 2.9, 0.08), GLASS, false)
	_add_facade_band("west_south", Vector3(-13.5, 3.62, 12.3), 9.0)
	kit.ceiling_rect("west_ceiling", Rect2(-WING_OUT, AUD_SOUTH, 9.0, 14.0), CEIL, 0.16, CEILING)
	for z in [-1.0, 1.8, 4.6, 7.4, 10.2, 11.4]:
		kit.box(architecture, "west_roof_beam", Vector3(-13.5, CEIL - 0.12, z), Vector3(8.9, 0.24, 0.18), WOOD, false)
	kit.box(architecture, "west_ridge_beam", Vector3(-13.5, CEIL - 0.14, 5.0), Vector3(0.2, 0.22, 13.8), WOOD, false)
	kit.gable_roof("west_roof", Vector3(-13.5, EAVE, 5.0), 14.8, 9.8, 1.55, 0.22, ROOF, PI * 0.5)


func _build_east_wing() -> void:
	kit.wall_with_openings(
		"east_outer_wall", Vector3(WING_OUT, 0.0, AUD_SOUTH), Vector3(WING_OUT, 0.0, WING_SOUTH),
		EAVE, 0.5, BRICK, _window_openings()
	)
	_add_windows(WING_OUT, [2.9, 7.7], 2.0)
	_add_windows(WING_OUT, [2.9, 7.7], 5.8)
	for z: float in [2.9, 7.7]:
		kit.box(architecture, "east_window_sill", Vector3(17.62, 1.05, z), Vector3(0.55, 0.1, 1.7), DARK, false)
		kit.box(architecture, "east_window_head", Vector3(17.62, 2.95, z), Vector3(0.5, 0.12, 1.7), DARK, false)
	kit.wall_z("east_plinth_course", 17.94, AUD_SOUTH, WING_SOUTH, 0.0, 0.6, 0.62, DARK, false)
	kit.wall_z("east_string_course", 17.92, AUD_SOUTH, WING_SOUTH, L1 - 0.16, 0.2, 0.66, DARK, false)
	for z: float in [-1.75, 1.6, 5.2, 8.4, 11.75]:
		kit.box(architecture, "east_pier", Vector3(WING_IN, 1.9, z), Vector3(0.5, 3.8, 0.5), BRICK, true)
		kit.box(architecture, "east_pier_base", Vector3(WING_IN, 0.18, z), Vector3(0.66, 0.36, 0.66), DARK, false)
		kit.box(architecture, "east_pier_cap", Vector3(WING_IN, 3.62, z), Vector3(0.62, 0.14, 0.62), DARK, false)
	kit.beam_between("east_colonnade_lintel", Vector3(WING_IN, 3.32, -1.75), Vector3(WING_IN, 3.32, 11.75), 0.36, BRICK, false, 0.56)
	kit.wall_with_openings(
		"east_south_wall", Vector3(WING_IN, 0.0, WING_SOUTH), Vector3(WING_OUT, 0.0, WING_SOUTH),
		EAVE, 0.5, BRICK, [{"offset": 4.0, "width": 2.4, "bottom": 0.0, "top": 3.0}]
	)
	kit.box(architecture, "east_south_door_frame", Vector3(14.2, 1.5, 12.28), Vector3(2.7, 3.1, 0.12), WOOD, false)
	kit.box(architecture, "east_south_door_panel", Vector3(14.2, 1.45, 12.2), Vector3(2.3, 2.9, 0.08), GLASS, false)
	_add_facade_band("east_south", Vector3(13.5, 3.62, 12.3), 9.0)
	kit.ceiling_rect("east_ceiling", Rect2(WING_IN, AUD_SOUTH, 9.0, 14.0), CEIL, 0.16, CEILING)
	for z in [-1.0, 1.8, 4.6, 7.4, 10.2, 11.4]:
		kit.box(architecture, "east_roof_beam", Vector3(13.5, CEIL - 0.12, z), Vector3(8.9, 0.24, 0.18), WOOD, false)
	kit.box(architecture, "east_ridge_beam", Vector3(13.5, CEIL - 0.14, 5.0), Vector3(0.2, 0.22, 13.8), WOOD, false)
	kit.gable_roof("east_roof", Vector3(13.5, EAVE, 5.0), 14.8, 9.8, 1.55, 0.22, ROOF, PI * 0.5)


# ---------------------------------------------------------------------------
# Entrance hall: double-height brick pavilion with skylight and glazed front.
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
	# Porch canopy with tension rods.
	kit.box(architecture, "entry_canopy", Vector3(0.0, 4.5, 20.0), Vector3(7.0, 0.24, 1.9), BRICK, false)
	kit.box(architecture, "entry_canopy_fascia", Vector3(0.0, 4.36, 20.92), Vector3(7.1, 0.14, 0.14), DARK, false)
	# Gate 8: the brick underside of the canopy went dead black when the visitor
	# stood in the forecourt. A light plaster soffit with two recessed warm light
	# slots and three visible downlights gives the porch a lit soffit instead of a
	# black ceiling. No new canopy form is introduced; only the underside lining.
	kit.box(architecture, "entry_canopy_soffit", Vector3(0.0, 4.365, 20.0), Vector3(6.7, 0.03, 1.72), "white_paint", false)
	for soffit_z: float in [19.55, 20.45]:
		kit.box(architecture, "entry_soffit_slot", Vector3(0.0, 4.346, soffit_z), Vector3(5.4, 0.006, 0.10), GLOW, false, Vector3.ZERO, false)
	for soffit_x: float in [-2.4, 0.0, 2.4]:
		kit.light_fixture(architecture, "entry_soffit_downlight", Vector3(soffit_x, 4.35, 20.0), "downlight", METAL, "lens_warm", 0.0, 1.1)
	for side: float in [-1.0, 1.0]:
		kit.beam_between("entry_canopy_rod", Vector3(side * 3.3, 4.4, 20.7), Vector3(side * 3.3, 5.9, 19.2), 0.06, METAL, false)
		kit.box(architecture, "entry_canopy_bracket", Vector3(side * 3.35, 4.9, 19.5), Vector3(0.1, 0.1, 1.4), METAL, false)
	# Roof slabs leave a 6.4 x 3.2 m opening for the skylight.
	kit.box(architecture, "entry_roof_north", Vector3(0.0, ENTRY_H - 0.12, 12.7), Vector3(12.4, 0.24, 1.4), STONE, false)
	kit.box(architecture, "entry_roof_south", Vector3(0.0, ENTRY_H - 0.12, 17.8), Vector3(12.4, 0.24, 2.4), STONE, false)
	kit.box(architecture, "entry_roof_west", Vector3(-4.6, ENTRY_H - 0.12, 15.0), Vector3(2.8, 0.24, 3.2), STONE, false)
	kit.box(architecture, "entry_roof_east", Vector3(4.6, ENTRY_H - 0.12, 15.0), Vector3(2.8, 0.24, 3.2), STONE, false)
	# Gate 8: light plaster soffits under the roof slabs keep the 8.6 m ceiling
	# from ending in a raw stone slab edge (the hard dark line over the hall).
	# Inset clear of the timber skylight reveal so neither face overlaps.
	kit.box(architecture, "entry_roof_soffit_n", Vector3(0.0, ENTRY_H - 0.245, 12.6), Vector3(12.28, 0.03, 1.16), CEILING, false)
	kit.box(architecture, "entry_roof_soffit_s", Vector3(0.0, ENTRY_H - 0.245, 17.9), Vector3(12.28, 0.03, 2.16), CEILING, false)
	kit.box(architecture, "entry_roof_soffit_w", Vector3(-4.68, ENTRY_H - 0.245, 15.0), Vector3(2.6, 0.03, 3.16), CEILING, false)
	kit.box(architecture, "entry_roof_soffit_e", Vector3(4.68, ENTRY_H - 0.245, 15.0), Vector3(2.6, 0.03, 3.16), CEILING, false)
	# Skylight reveal: a deep timber-lined upstand hides the roof-slab edge.
	kit.box(architecture, "entry_skylight_reveal_n", Vector3(0.0, ENTRY_H - 0.36, 13.28), Vector3(6.6, 0.5, 0.16), WOOD, false)
	kit.box(architecture, "entry_skylight_reveal_s", Vector3(0.0, ENTRY_H - 0.36, 16.72), Vector3(6.6, 0.5, 0.16), WOOD, false)
	kit.box(architecture, "entry_skylight_reveal_w", Vector3(-3.28, ENTRY_H - 0.36, 15.0), Vector3(0.16, 0.5, 3.6), WOOD, false)
	kit.box(architecture, "entry_skylight_reveal_e", Vector3(3.28, ENTRY_H - 0.36, 15.0), Vector3(0.16, 0.5, 3.6), WOOD, false)
	kit.skylight("entry_skylight", Vector3(0.0, ENTRY_H, 15.0), Vector2(6.4, 3.2), GLASS, "black_steel", 4)
	# Parapet.
	kit.box(architecture, "entry_parapet_n", Vector3(0.0, ENTRY_H + 0.25, 12.1), Vector3(12.4, 0.5, 0.22), BRICK, false)
	kit.box(architecture, "entry_parapet_s", Vector3(0.0, ENTRY_H + 0.25, 18.9), Vector3(12.4, 0.5, 0.22), BRICK, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "entry_parapet_side", Vector3(side * 5.9, ENTRY_H + 0.25, 15.5), Vector3(0.22, 0.5, 6.8), BRICK, false)
	# Interior cornice and pilaster caps frame the double-height volume.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("entry_cornice", side * 5.72, 12.25, 18.75, 7.96, 0.2, 0.14, DARK, false)
		kit.wall_z("entry_dado", side * 5.74, 12.25, 18.75, 0.0, 1.1, 0.08, DARK, false)
	kit.wall_x("entry_cornice_s", 18.72, -5.75, 5.75, 7.96, 0.2, 0.14, DARK, false)
	kit.wall_x("entry_cornice_n", 12.28, -5.75, 5.75, 7.96, 0.2, 0.14, DARK, false)
	# Clock above the courtyard portal: white face in front, metal rim behind so
	# the face is never covered by the ring disc. Gate 8 pulled the face 4.5 cm
	# back so it laps the rim instead of floating 3 cm in front of it.
	kit.cylinder(architecture, "entry_clock_face", Vector3(0.0, 7.2, 11.665), 0.82, 0.1, WHITE, false, Vector3(PI * 0.5, 0.0, 0.0), false, 28)
	kit.cylinder(architecture, "entry_clock_ring", Vector3(0.0, 7.2, 11.74), 0.92, 0.08, METAL, false, Vector3(PI * 0.5, 0.0, 0.0), false, 28)
	kit.box(architecture, "entry_clock_hand_h", Vector3(-0.16, 7.36, 11.605), Vector3(0.06, 0.42, 0.02), METAL, false, Vector3(0.0, 0.0, -0.85))
	kit.box(architecture, "entry_clock_hand_m", Vector3(0.1, 7.44, 11.605), Vector3(0.05, 0.6, 0.02), METAL, false, Vector3(0.0, 0.0, 0.3))
	# Floor medallion replaces a flat inlay so the room has a centre.
	kit.cylinder(architecture, "entry_medallion", Vector3(0.0, 0.007, 15.4), 1.2, 0.014, DARK, false, Vector3.ZERO, false, 32)
	kit.cylinder(architecture, "entry_medallion_ring", Vector3(0.0, 0.012, 15.4), 1.32, 0.012, BRASS, false, Vector3.ZERO, false, 32)
	kit.cylinder(architecture, "entry_medallion_centre", Vector3(0.0, 0.016, 15.4), 0.9, 0.012, STONE, false, Vector3.ZERO, false, 32)
	# Facade articulation: corner pilasters, a cornice band and a brick oculus
	# over the entrance sign so the tall south wall is not a blank brick field.
	var facade_out := ENTRY_SOUTH + 0.25
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "entry_pilaster", Vector3(side * 5.62, 4.3, facade_out + 0.15), Vector3(0.5, 8.6, 0.3), BRICK, false)
		kit.box(architecture, "entry_pilaster_cap", Vector3(side * 5.62, 8.42, facade_out + 0.15), Vector3(0.62, 0.22, 0.4), DARK, false)
	kit.box(architecture, "entry_cornice", Vector3(0.0, 8.16, facade_out + 0.15), Vector3(11.2, 0.24, 0.34), DARK, false)
	kit.box(architecture, "entry_soldier_band", Vector3(0.0, 7.8, facade_out + 0.08), Vector3(10.6, 0.28, 0.16), DARK, false)
	kit.cylinder(architecture, "entry_oculus_ring", Vector3(0.0, 6.85, facade_out + 0.02), 0.74, 0.08, DARK, false, Vector3(PI * 0.5, 0.0, 0.0), false, 24)
	kit.cylinder(architecture, "entry_oculus_glass", Vector3(0.0, 6.85, facade_out + 0.06), 0.62, 0.06, GLASS, false, Vector3(PI * 0.5, 0.0, 0.0), false, 24)


# ---------------------------------------------------------------------------
# North bar: full-height auditorium, proscenium stage, theater seats.
# ---------------------------------------------------------------------------


func _build_auditorium() -> void:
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
		kit.box(architecture, "aud_north_glass", Vector3(x, 6.0, AUD_NORTH), Vector3(2.4, 2.0, 0.06), GLASS, false, Vector3.ZERO, false)
	kit.wall_with_openings(
		"aud_east_wall", Vector3(WING_OUT, 0.0, AUD_NORTH), Vector3(WING_OUT, 0.0, AUD_SOUTH),
		AUD_EAVE, 0.5, BRICK, [
			{"offset": 4.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
			{"offset": 9.0, "width": 2.4, "bottom": 5.0, "top": 7.0},
		]
	)
	for z: float in [-11.8, -6.8]:
		kit.box(architecture, "aud_east_glass", Vector3(WING_OUT, 6.0, z), Vector3(0.06, 2.0, 2.4), GLASS, false, Vector3.ZERO, false)
	# Courtyard-side facade: glazed main entrance plus two wing doors.
	kit.wall_with_openings(
		"aud_south_wall", Vector3(-WING_OUT, 0.0, AUD_SOUTH), Vector3(WING_OUT, 0.0, AUD_SOUTH),
		AUD_EAVE, 0.5, BRICK, [
			{"offset": 3.4, "width": 2.4, "bottom": 0.0, "top": 3.0},
			{"offset": 14.5, "width": 7.0, "bottom": 0.0, "top": 4.6},
			{"offset": 32.2, "width": 2.4, "bottom": 0.0, "top": 3.0},
		]
	)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "aud_entrance_glass", Vector3(side * 2.4, 2.3, AUD_SOUTH), Vector3(2.2, 4.5, 0.06), GLASS, false, Vector3.ZERO, false)
	for x: float in [-3.5, -1.3, 1.3, 3.5]:
		kit.box(architecture, "aud_entrance_mullion", Vector3(x, 2.3, AUD_SOUTH), Vector3(0.1, 4.6, 0.16), METAL, false)
	kit.box(architecture, "aud_entrance_transom", Vector3(0.0, 3.5, AUD_SOUTH), Vector3(7.0, 0.1, 0.18), METAL, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "aud_side_door", Vector3(side * 14.4, 1.45, AUD_SOUTH - 0.03), Vector3(2.3, 2.9, 0.1), WOOD, false)
		kit.box(architecture, "aud_side_door_frame", Vector3(side * 14.4, 1.45, AUD_SOUTH + 0.04), Vector3(2.5, 3.0, 0.08), DARK, false)
	# Entrance canopy with tie rods.
	kit.box(architecture, "aud_canopy", Vector3(0.0, 4.95, -1.2), Vector3(8.4, 0.24, 1.6), BRICK, false)
	kit.box(architecture, "aud_canopy_fascia", Vector3(0.0, 4.82, -0.42), Vector3(8.5, 0.12, 0.12), DARK, false)
	# Gate 8: same dead-black underside as the south porch. A light soffit with a
	# warm light slot and three visible downlights reads as a lit canopy from the
	# courtyard instead of a black brick slab.
	kit.box(architecture, "aud_canopy_soffit", Vector3(0.0, 4.815, -1.2), Vector3(8.2, 0.03, 1.55), "white_paint", false)
	for soffit_z: float in [-1.55, -0.85]:
		kit.box(architecture, "aud_soffit_slot", Vector3(0.0, 4.796, soffit_z), Vector3(7.4, 0.006, 0.10), GLOW, false, Vector3.ZERO, false)
	for soffit_x: float in [-2.6, 0.0, 2.6]:
		kit.light_fixture(architecture, "aud_soffit_downlight", Vector3(soffit_x, 4.80, -1.2), "downlight", METAL, "lens_warm", 0.0, 1.1)
	for side: float in [-1.0, 1.0]:
		kit.beam_between("aud_canopy_rod", Vector3(side * 3.6, 4.85, -0.5), Vector3(side * 3.6, 5.9, -1.9), 0.06, METAL, false)
	# Ceiling, trusses, purlins, acoustic slat panels and roof.
	kit.ceiling_rect("aud_ceiling", Rect2(-WING_OUT, AUD_NORTH, 36.0, 15.0), AUD_CEIL, 0.18, CEILING_DARK)
	for z in [-15.0, -12.0, -9.0, -6.0, -3.0]:
		kit.box(architecture, "aud_truss", Vector3(0.0, AUD_CEIL - 0.2, z), Vector3(36.2, 0.32, 0.22), WOOD, false)
	for x in [-14.0, -9.0, -4.0, 1.0, 6.0, 11.0, 16.0]:
		kit.box(architecture, "aud_purlin", Vector3(x, AUD_CEIL - 0.18, -9.5), Vector3(0.2, 0.26, 15.2), WOOD, false)
	# Gate 7 wall treatment: the old seven floating slat bars sat almost flush in
	# the brick (17.72 vs the 17.75 interior face) and read as bare wall. Replace
	# them with felt-backed acoustic timber slat panels, a dark dado and a stone
	# string course, so the side walls gain depth and absorb the light instead of
	# staying flat red planes. Sconces wash the brick between the panels.
	kit.box(architecture, "aud_east_felt", Vector3(17.72, 4.15, -9.5), Vector3(0.06, 3.3, 12.9), "acoustic_felt", false)
	kit.slat_panel(architecture, "aud_east_acoustic", Vector3(17.65, 4.15, -9.5), Vector3(12.7, 3.2, 0.14), 0.075, 0.055, OAK, 90.0, true, false)
	kit.frame(architecture, "aud_east_acoustic_frame", Vector3(17.66, 4.15, -9.5), Vector2(12.8, 3.3), 0.2, 0.09, "stone_trim", 90.0, "")
	kit.box(architecture, "aud_north_felt", Vector3(0.0, 4.15, AUD_NORTH + 0.30), Vector3(14.2, 3.3, 0.06), "acoustic_felt", false)
	kit.slat_panel(architecture, "aud_north_acoustic", Vector3(0.0, 4.15, AUD_NORTH + 0.33), Vector3(14.0, 3.2, 0.14), 0.075, 0.055, OAK, 0.0, true, false)
	kit.frame(architecture, "aud_north_acoustic_frame", Vector3(0.0, 4.15, AUD_NORTH + 0.34), Vector2(14.1, 3.3), 0.2, 0.09, "stone_trim", 0.0, "")
	kit.box(architecture, "aud_east_dado", Vector3(17.72, 0.86, -9.5), Vector3(0.1, 1.52, 12.9), "dark_steel", false)
	kit.box(architecture, "aud_east_string", Vector3(17.70, 2.62, -9.5), Vector3(0.12, 0.16, 12.9), "stone_trim", false)
	kit.box(architecture, "aud_north_string", Vector3(0.0, 2.62, AUD_NORTH + 0.30), Vector3(14.2, 0.16, 0.12), "stone_trim", false)
	for sconce_z: float in [-13.9, -11.2, -8.5, -5.8]:
		kit.light_fixture(architecture, "aud_wall_sconce", Vector3(17.54, 3.15, sconce_z), "sconce", "dark_steel", "lens_warm", -90.0, 1.15)
	# Gate 7 ceiling layer: linear pendants under the exposed trusses light the
	# house volume; the downlight grid is kept for the rear bays.
	for linear_x: float in [-4.0, 2.0, 8.0]:
		for linear_z: float in [-13.5, -9.0, -4.5]:
			kit.light_fixture(architecture, "aud_linear", Vector3(linear_x, 7.42, linear_z), "linear", "dark_steel", "diffuser")
	kit.gable_roof("aud_roof", Vector3(0.0, AUD_EAVE, -9.5), 36.8, 15.8, 2.6, 0.24, ROOF, 0.0)
	kit.wall_x("aud_north_plinth", AUD_NORTH + 0.02, -WING_OUT, WING_OUT, 0.0, 0.6, 0.62, DARK, false)
	kit.wall_x("aud_north_string", AUD_NORTH + 0.03, -WING_OUT, WING_OUT, 5.0, 0.2, 0.6, DARK, false)
	_build_stage()
	_build_auditorium_seats()


func _build_stage() -> void:
	# Stage platform with steps, timber apron and plank seams.
	kit.box(architecture, "stage_platform", Vector3(-13.8, 0.375, -9.5), Vector3(7.4, 0.75, 12.0), WOOD, true)
	kit.box(architecture, "stage_apron", Vector3(-10.18, 0.75, -9.5), Vector3(0.22, 0.1, 12.0), OAK, false)
	kit.box(architecture, "stage_skirt", Vector3(-10.12, 0.34, -9.5), Vector3(0.06, 0.68, 12.0), DARK, false)
	for index in range(9):
		var z := -14.9 + float(index) * 1.35
		kit.box(architecture, "stage_plank_seam", Vector3(-13.8, 0.752, z), Vector3(7.3, 0.006, 0.04), DARK, false)
	kit.stair("stage_steps", Vector3(-8.9, 0.0, -9.5), Vector3(-1.0, 0.0, 0.0), 3.2, 1.2, 0.75, 4, WOOD, true, METAL)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "stage_step_cheek", Vector3(-8.9, 0.33, -9.5 + side * 1.67), Vector3(1.3, 0.66, 0.14), BRICK, true)
	# Proscenium towers, header and timber trim frame the stage opening.
	for z: float in [-15.35, -3.65]:
		kit.box(architecture, "proscenium_tower", Vector3(-10.45, 3.0, z), Vector3(0.8, 6.0, 1.0), BRICK, true)
		kit.box(architecture, "proscenium_tower_trim", Vector3(-10.05, 3.0, z), Vector3(0.12, 6.0, 1.06), WOOD, false)
	kit.box(architecture, "proscenium_header", Vector3(-10.45, 6.05, -9.5), Vector3(0.8, 1.0, 12.8), BRICK, false)
	kit.beam_between("proscenium_trim", Vector3(-10.02, 5.5, -15.0), Vector3(-10.02, 5.5, -4.0), 0.16, WOOD, false, 0.2)
	# Curtains: valance, legs, pleat strips and side tie-backs. Gate 7 uses the
	# saturated carpet red so the drape reads as theatre curtain, not dark brick.
	kit.box(architecture, "stage_valance", Vector3(-10.25, 5.32, -9.5), Vector3(0.26, 0.95, 12.4), "runner", false)
	for index in range(9):
		var pleat_z := -15.1 + float(index) * 1.4
		kit.box(architecture, "valance_pleat", Vector3(-10.08, 5.32, pleat_z), Vector3(0.06, 0.9, 0.2), DARK, false)
	for side: float in [-1.0, 1.0]:
		var curtain_z: float = -14.2 if side < 0.0 else -4.8
		kit.box(architecture, "stage_leg_curtain", Vector3(-10.34, 2.4, curtain_z), Vector3(0.22, 4.7, 2.4), "runner", false)
		for pleat in range(4):
			var z: float = curtain_z - 0.9 + float(pleat) * 0.6
			kit.box(architecture, "leg_curtain_pleat", Vector3(-10.18, 2.4, z), Vector3(0.06, 4.6, 0.16), DARK, false)
		kit.box(architecture, "curtain_tieback", Vector3(-10.12, 1.05, curtain_z), Vector3(0.14, 0.16, 2.4), BRASS, false)
	# Backdrop panelling (kept clear where the stage-wall anchor hangs).
	kit.box(architecture, "stage_backdrop", Vector3(-17.35, 3.45, -9.5), Vector3(0.28, 5.4, 12.6), WOOD, false)
	kit.box(architecture, "stage_backdrop_base", Vector3(-17.28, 0.86, -9.5), Vector3(0.42, 0.24, 12.8), DARK, false)
	for index in range(7):
		var batten_z := -15.0 + float(index) * 1.7
		if batten_z > -8.5 and batten_z < -5.5:
			continue
		kit.box(architecture, "backdrop_batten", Vector3(-17.16, 3.4, batten_z), Vector3(0.06, 5.2, 0.18), OAK, false)
	# Fly bar, lighting bar and fixtures.
	kit.beam_between("stage_fly_bar", Vector3(-10.4, 6.6, -15.0), Vector3(-10.4, 6.6, -4.0), 0.14, METAL, false, 0.14)
	kit.beam_between("stage_light_bar", Vector3(-9.3, 6.85, -15.0), Vector3(-9.3, 6.85, -4.0), 0.2, METAL, false, 0.22)
	for z: float in [-13.6, -11.6, -9.5, -7.4, -5.4]:
		# Real profile-spot bodies, canted down-stage instead of floating cans.
		var profile: Node3D = kit.light_fixture(architecture, "stage_spot_fixture", Vector3(-9.3, 6.78, z), "track_spot", "dark_steel", "lens_warm", 0.0, 1.6)
		profile.rotation = Vector3(0.0, 0.0, deg_to_rad(-32.0))
	# Backdrop uplights sit on the deck and graze the timber backdrop, so the
	# stage box no longer reads as a black void behind the proscenium.
	for uplight_z: float in [-14.0, -11.5, -9.0, -6.5, -4.0]:
		kit.light_fixture(architecture, "stage_uplight", Vector3(-16.9, 0.75, uplight_z), "uplight", "dark_steel", "lens_warm", 0.0, 1.3)
	# Red carpet band and brass nosing finish the apron lip.
	kit.box(architecture, "stage_carpet_edge", Vector3(-10.18, 0.806, -9.5), Vector3(0.21, 0.008, 11.9), "runner", false)
	kit.chamfer_box(architecture, "stage_nosing", Vector3(-10.295, 0.812, -9.5), Vector3(0.03, 0.026, 11.9), BRASS, 0.004, false, Vector3.ZERO, false)
	# Dark felt reveals square up the proscenium opening over the brick.
	for z: float in [-15.55, -3.45]:
		kit.box(architecture, "proscenium_reveal", Vector3(-10.05, 3.0, z), Vector3(0.14, 5.9, 0.5), "acoustic_felt", false)
	kit.box(architecture, "proscenium_header_reveal", Vector3(-10.05, 5.72, -9.5), Vector3(0.14, 0.5, 12.4), "acoustic_felt", false)
	# Footlights along the stage edge.
	for index in range(6):
		kit.box(architecture, "stage_footlight", Vector3(-10.28, 0.8, -14.6 + float(index) * 1.9), Vector3(0.1, 0.06, 0.16), WARM, false)
	# Lectern and a small grand piano silhouette on stage.
	kit.box(architecture, "lectern_base", Vector3(-16.0, 1.2, -12.4), Vector3(0.8, 0.9, 0.55), WOOD, false)
	kit.box(architecture, "lectern_top", Vector3(-15.9, 1.72, -12.4), Vector3(1.0, 0.07, 0.7), DARK, false)
	kit.box(architecture, "piano_body", Vector3(-15.6, 1.35, -6.4), Vector3(1.6, 0.5, 1.2), DARK, false)
	kit.box(architecture, "piano_lid", Vector3(-15.55, 1.63, -6.4), Vector3(1.7, 0.08, 1.28), METAL, false)
	kit.box(architecture, "piano_keys", Vector3(-14.8, 1.45, -6.4), Vector3(0.22, 0.1, 1.0), WHITE, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "piano_leg", Vector3(-15.9, 0.9, -6.4 + side * 0.45), Vector3(0.12, 0.3, 0.12), METAL, false)


func _build_auditorium_seats() -> void:
	# Gate 9 阶段 2：**保留**程序化 MultiMesh 座椅阵列，不替换为 auditorium_seat_01。
	# 原因：这里 15 个 MultiMesh 批次（每排/每列变换矩阵见下）是 Gate 8 验收的
	# 阵列布局与座位密度判据，替换成 authored GLB 需要为每排重建实例布局或改成
	# 单件 mesh（会破坏批次数量/布局与碰撞边界），且 authored 座椅尺寸 0.55×1.13×
	# 0.63 m 与当前行距 1.05 m/列距 0.78 m 的阵列比例不同；按任务约定“不为替换
	# 而破坏阵列”，本馆座椅保持现状并在汇报中说明。
	# Real theater seats, not red boxes: cast foot, pedestal, tilted seat pan with
	# a front roll, a layered back (lower shell + reclined upper back), red back
	# pad, headrest cushion, armrests with brass caps and a row plate. Gate 8
	# narrowed the staggered back parts from 0.50 m to 0.38 m so neighbouring
	# seats no longer touch into one continuous wall, and split the back into a
	# -9° shell and a -15° upper panel to break the slab silhouette. The seat
	# array transforms themselves are unchanged (no layout / collision change);
	# every part still repeats, so the whole house stays at 15 MultiMesh batches.
	var feet: Array[Transform3D] = []
	var pedestals: Array[Transform3D] = []
	var pans: Array[Transform3D] = []
	var seat_tops: Array[Transform3D] = []
	var front_rolls: Array[Transform3D] = []
	var shells: Array[Transform3D] = []
	var back_pads: Array[Transform3D] = []
	var upper_backs: Array[Transform3D] = []
	var headrests: Array[Transform3D] = []
	var arms: Array[Transform3D] = []
	var arm_posts: Array[Transform3D] = []
	var arm_caps: Array[Transform3D] = []
	var row_plates: Array[Transform3D] = []
	var pan_basis := Basis(Vector3.BACK, deg_to_rad(-4.0))
	var back_basis := Basis(Vector3.BACK, deg_to_rad(-9.0))
	var head_basis := Basis(Vector3.BACK, deg_to_rad(-15.0))
	# 2026-12-05 展陈改造：舞台前 7 排座椅（x -8.4 ~ -2.1）整体移除，把台口到
	# 观众席之间的 8 m 进深让给展台；观众席仍有 16 排 200 余座，礼堂功能成立。
	for row in range(SEAT_ROW_FIRST, 23):
		var x := -8.4 + float(row) * 1.05
		row_plates.append(Transform3D(Basis.IDENTITY, Vector3(x + 0.16, 0.72, -8.62)))
		for col in range(14):
			var z := -14.6 + float(col) * 0.78
			if absf(z + 9.5) < 0.76:
				continue
			feet.append(Transform3D(Basis.IDENTITY, Vector3(x + 0.02, 0.022, z)))
			pedestals.append(Transform3D(Basis.IDENTITY, Vector3(x + 0.07, 0.19, z)))
			pans.append(Transform3D(pan_basis, Vector3(x, 0.43, z)))
			seat_tops.append(Transform3D(pan_basis, Vector3(x - 0.015, 0.485, z)))
			front_rolls.append(Transform3D(pan_basis, Vector3(x - 0.245, 0.45, z)))
			shells.append(Transform3D(back_basis, Vector3(x + 0.305, 0.73, z)))
			back_pads.append(Transform3D(back_basis, Vector3(x + 0.245, 0.75, z)))
			upper_backs.append(Transform3D(head_basis, Vector3(x + 0.345, 0.99, z)))
			headrests.append(Transform3D(head_basis, Vector3(x + 0.30, 1.155, z)))
			for side: float in [-1.0, 1.0]:
				arms.append(Transform3D(Basis.IDENTITY, Vector3(x + 0.02, 0.60, z + side * 0.255)))
				arm_posts.append(Transform3D(Basis.IDENTITY, Vector3(x + 0.16, 0.46, z + side * 0.255)))
				arm_caps.append(Transform3D(Basis.IDENTITY, Vector3(x + 0.02, 0.665, z + side * 0.255)))
	kit.multimesh("aud_seat_foot", _box_mesh(Vector3(0.42, 0.045, 0.36)), METAL, feet, false)
	kit.multimesh("aud_seat_pedestal", _box_mesh(Vector3(0.22, 0.34, 0.26)), METAL, pedestals)
	kit.multimesh("aud_seat_pan", _box_mesh(Vector3(0.50, 0.10, 0.46)), SEAT_LIGHT, pans)
	kit.multimesh("aud_seat_cushion", _box_mesh(Vector3(0.44, 0.055, 0.42)), SEAT, seat_tops)
	kit.multimesh("aud_seat_front", _box_mesh(Vector3(0.08, 0.08, 0.46)), SEAT_LIGHT, front_rolls)
	kit.multimesh("aud_seat_shell", _box_mesh(Vector3(0.12, 0.40, 0.38)), SEAT_SHELL, shells)
	kit.multimesh("aud_seat_back_pad", _box_mesh(Vector3(0.06, 0.30, 0.28)), SEAT, back_pads)
	kit.multimesh("aud_seat_upper_back", _box_mesh(Vector3(0.10, 0.26, 0.34)), SEAT_SHELL, upper_backs)
	kit.multimesh("aud_seat_headrest", _box_mesh(Vector3(0.075, 0.15, 0.30)), SEAT_LIGHT, headrests)
	kit.multimesh("aud_seat_arm", _box_mesh(Vector3(0.44, 0.05, 0.075)), METAL, arms)
	kit.multimesh("aud_seat_arm_post", _box_mesh(Vector3(0.05, 0.24, 0.05)), METAL, arm_posts)
	kit.multimesh("aud_seat_arm_cap", _box_mesh(Vector3(0.34, 0.028, 0.06)), BRASS, arm_caps, false)
	kit.multimesh("aud_seat_row_plate", _box_mesh(Vector3(0.02, 0.12, 0.14)), BRASS, row_plates, false)
	# Aisle runner with steel edge trims, plus recessed aisle lights in trays.
	kit.box(architecture, "aud_aisle_runner", Vector3(3.3, 0.006, -9.5), Vector3(23.4, 0.012, 1.0), "runner", false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "aud_aisle_trim", Vector3(3.3, 0.010, -9.5 + side * 0.52), Vector3(23.3, 0.012, 0.06), BRASS, 0.003, false, Vector3.ZERO, false)
	for index in range(8):
		var light_x := -8.2 + float(index) * 3.2
		kit.chamfer_box(architecture, "aud_aisle_tray", Vector3(light_x, 0.008, -9.9), Vector3(0.26, 0.014, 0.26), DARK, 0.003, false, Vector3.ZERO, false)
		kit.box(architecture, "aud_aisle_light", Vector3(light_x, 0.017, -9.9), Vector3(0.18, 0.006, 0.18), GLOW, false, Vector3.ZERO, false)
	# Visible ceiling downlights in every bay (aligned with the auditorium rig).
	for row_x: float in [-2.0, 4.0, 10.0]:
		for light_z: float in [-14.2, -11.0, -7.8, -4.6]:
			kit.light_fixture(architecture, "aud_downlight", Vector3(row_x, 7.44, light_z), "downlight", "black_metal", "lens_warm", 0.0, 1.0)
	# Rear truss with two follow-spot housings.
	kit.beam_between("aud_foh_truss", Vector3(15.6, 6.7, -15.0), Vector3(15.6, 6.7, -4.0), 0.18, METAL, false, 0.2)
	for z: float in [-12.5, -6.5]:
		kit.cylinder(architecture, "foh_housing", Vector3(15.6, 6.3, z), 0.18, 0.42, METAL, false, Vector3.ZERO, true, 10)
		kit.box(architecture, "foh_lens", Vector3(15.6, 6.05, z), Vector3(0.24, 0.06, 0.24), WARM, false)


# ---------------------------------------------------------------------------
# Upper level: slabs, loggia balustrades, stairwell guards, library fit-out.
# ---------------------------------------------------------------------------


func _build_upper_levels() -> void:
	# West gallery slab, built in strips around the interior stair well.
	kit.floor_rect("west_slab_east", Rect2(-12.3, AUD_SOUTH, 3.3, 14.0), L1, 0.32, WOOD)
	kit.floor_rect("west_slab_west", Rect2(-WING_OUT, AUD_SOUTH, 3.1, 14.0), L1, 0.32, WOOD)
	kit.floor_rect("west_slab_north", Rect2(-14.9, AUD_SOUTH, 2.6, 7.4), L1, 0.32, WOOD)
	kit.floor_rect("west_slab_south", Rect2(-14.9, 10.7, 2.6, 1.3), L1, 0.32, WOOD)
	kit.beam_between("west_slab_edge", Vector3(-WING_IN, 3.52, -1.75), Vector3(-WING_IN, 3.52, 11.75), 0.26, METAL, false, 0.12)
	# Gate 8: the gallery rails stopped exactly on the wall face, so the end post
	# was half buried in the brick. They now stop 8 cm clear of the wall and a
	# steel end plate bridges the gap (no more post embedded in the wall).
	_balustrade("west_gallery_rail_n", Vector3(-9.12, 0.0, -1.67), Vector3(-9.12, 0.0, 2.2), L1)
	_balustrade("west_gallery_rail_s", Vector3(-9.12, 0.0, 4.7), Vector3(-9.12, 0.0, 11.67), L1)
	for z: float in [-1.735, 11.735]:
		kit.box(architecture, "west_gallery_rail_endplate", Vector3(-9.12, L1 + 0.55, z), Vector3(0.05, 1.1, 0.07), METAL, false)
	# Stair-well fall protection.
	_balustrade("west_well_rail_east", Vector3(-12.3, 0.0, 5.5), Vector3(-12.3, 0.0, 10.7), L1)
	_balustrade("west_well_rail_west", Vector3(-14.9, 0.0, 5.5), Vector3(-14.9, 0.0, 10.7), L1)
	_balustrade("west_well_rail_south", Vector3(-14.9, 0.0, 10.7), Vector3(-12.3, 0.0, 10.7), L1)
	# East gallery: one continuous library floor.
	kit.floor_rect("east_slab", Rect2(WING_IN, AUD_SOUTH, 9.0, 14.0), L1, 0.32, WOOD)
	kit.beam_between("east_slab_edge", Vector3(WING_IN, 3.52, -1.75), Vector3(WING_IN, 3.52, 11.75), 0.26, METAL, false, 0.12)
	_balustrade("east_gallery_rail_n", Vector3(9.12, 0.0, -1.67), Vector3(9.12, 0.0, 2.2), L1)
	_balustrade("east_gallery_rail_s", Vector3(9.12, 0.0, 4.7), Vector3(9.12, 0.0, 11.67), L1)
	for z: float in [-1.735, 11.735]:
		kit.box(architecture, "east_gallery_rail_endplate", Vector3(9.12, L1 + 0.55, z), Vector3(0.05, 1.1, 0.07), METAL, false)
	# Bookshelves along the reading gallery's outer wall (two multimeshes).
	_build_library_shelves()
	# 展厅内不再摆放装饰：阅览桌（含绑在桌面的台灯）与配套圆凳、靠南墙的矮长凳
	# 全部移除；阅读画廊只留书架、书与阅览架，厅内地面不再有坐具与桌组占位。


func _build_library_shelves() -> void:
	var shelf_boards: Array[Transform3D] = []
	var uprights: Array[Transform3D] = []
	var book_red: Array[Transform3D] = []
	var book_green: Array[Transform3D] = []
	var book_oak: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4031
	for bay_z: float in [1.0, 9.9]:
		for level in range(5):
			var y := L1 + 0.14 + float(level) * 0.5
			shelf_boards.append(Transform3D(Basis.IDENTITY, Vector3(17.5, y, bay_z)))
			if level >= 4:
				continue
			var book_y := y + 0.16
			var cursor := bay_z - 1.24
			while cursor < bay_z + 1.2:
				var width := rng.randf_range(0.05, 0.11)
				var height := rng.randf_range(0.24, 0.32)
				var depth := rng.randf_range(0.24, 0.32)
				var basis := Basis.from_scale(Vector3(depth, height, width))
				var transform := Transform3D(basis, Vector3(17.42, book_y, cursor + width * 0.5))
				var roll := rng.randf()
				if roll < 0.34:
					book_red.append(transform)
				elif roll < 0.67:
					book_green.append(transform)
				else:
					book_oak.append(transform)
				cursor += width + rng.randf_range(0.004, 0.02)
		for edge: float in [-1.0, 0.0, 1.0]:
			uprights.append(Transform3D(Basis.IDENTITY, Vector3(17.5, L1 + 1.12, bay_z + edge * 1.4)))
	kit.multimesh("library_shelf_boards", _box_mesh(Vector3(0.42, 0.05, 2.84)), WOOD, shelf_boards)
	kit.multimesh("library_shelf_uprights", _box_mesh(Vector3(0.44, 2.24, 0.06)), WOOD, uprights)
	kit.multimesh("library_books_red", _box_mesh(Vector3(1.0, 1.0, 1.0)), BRICK, book_red)
	kit.multimesh("library_books_green", _box_mesh(Vector3(1.0, 1.0, 1.0)), GREEN, book_green)
	kit.multimesh("library_books_oak", _box_mesh(Vector3(1.0, 1.0, 1.0)), OAK, book_oak)
	# Two single-shelf carrels under the side windows.
	for z: float in [2.9, 7.7]:
		kit.box(architecture, "carrel_top", Vector3(16.9, L1 + 1.02, z), Vector3(0.7, 0.06, 1.3), OAK, false)
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, "carrel_leg", Vector3(16.9, L1 + 0.51, z + side * 0.55), Vector3(0.08, 1.02, 0.08), METAL, false)


# ---------------------------------------------------------------------------
# Courtyard bridge and stairs.
# ---------------------------------------------------------------------------


func _build_bridge() -> void:
	var bridge_begin := architecture.get_child_count()
	var deck: MeshInstance3D = kit.floor_rect("courtyard_bridge", Rect2(-WING_IN, 2.2, 18.0, 2.5), L1, 0.26, WOOD)
	# Steel box girders and joists under the deck.
	for z: float in [2.45, 4.45]:
		kit.beam_between("bridge_girder", Vector3(-9.0, 3.54, z), Vector3(9.0, 3.54, z), 0.3, METAL, false, 0.16)
	for index in range(9):
		var joist_x := -8.0 + float(index) * 2.0
		kit.box(architecture, "bridge_joist", Vector3(joist_x, 3.62, 3.45), Vector3(0.12, 0.18, 2.24), METAL, false)
	# Timber fascia hides the deck edge on both sides.
	for z: float in [2.24, 4.66]:
		kit.box(architecture, "bridge_fascia", Vector3(0.0, 3.7, z), Vector3(18.0, 0.16, 0.12), WOOD, false)
		kit.box(architecture, "bridge_fascia_trim", Vector3(0.0, 3.59, z), Vector3(18.0, 0.05, 0.14), DARK, false)
	var bridge_procedural_end := architecture.get_child_count()
	# Gate 9 阶段 2 hero 替换：authored 钢桥面（bridge_deck_steel_01，pivot 在桥面
	# 上表面、2.0 m 一段）按 9 段无缝铺满 18 m 跨度，顶面高度仍为 L1，所以行走
	# 高度/碰撞不变。旧木桥面 mesh 只隐藏不删除（碰撞体保留、静态合批跳过不可见
	# mesh）；旧桥面钢结构（钢梁/檩条/木封边）一并隐藏 —— authored 桥段自带工字
	# 边梁/横撑/封边，两套钢构叠在一起会让桥底看起来像“双层桁架”，故随旧桥面
	# 一起退场。隐藏后桥的碰撞代理（floor_rect 的碰撞盒）不变。
	var deck_heroes := 0
	for index in range(3):
		var deck_hero := add_hero_asset(
			"bridge_deck_steel_01",
			Vector3(-WING_IN + 6.0 * float(index), L1, 3.45),
			0.0,
			{"name": "hero_bridge_deck"}
		)
		if deck_hero != null:
			# 3 段 × 6 m：把 2 m 标准段沿 X 拉成 6 m 长跨，底部横撑/斜撑由
			# 每跨 2 组变成长跨对角支撑（避免 9 小段并排后桥底出现密集钢架网）。
			deck_hero.scale = Vector3(3.0, 1.0, 2.5 / 2.46)
			deck_heroes += 1
	if deck_heroes == 3 and deck != null:
		# 旧桥面 mesh/钢梁/檩条隐藏；旧木封边（bridge_fascia*）刻意保留 —— 作为
		# 桥侧暖色木质收边，给砖校园与钢桥面之间留过渡，也遮住桥段两端的拼接缝。
		for index in range(bridge_begin, bridge_procedural_end):
			var child := architecture.get_child(index)
			if not child is Node3D:
				continue
			if String(child.name).begins_with("bridge_fascia"):
				continue
			(child as Node3D).visible = false
	# 连桥两侧栏杆换成 authored 钢栏杆（railing_steel_01）：按原段长分 2 m 左右
	# 一段拼接，旧程序化栏杆节点隐藏、碰撞代理（add_collision_transform）保留。
	# 南侧 0.4 m 短段（楼梯口以东）保持程序化，避免把 2 m 栏杆压缩成细杆。
	_balustrade("bridge_rail_north", Vector3(-8.85, 0.0, 2.3), Vector3(8.85, 0.0, 2.3), L1, METAL, true)
	_balustrade("bridge_rail_south", Vector3(-8.85, 0.0, 4.6), Vector3(6.15, 0.0, 4.6), L1, METAL, true)
	_balustrade("bridge_rail_south_e", Vector3(8.45, 0.0, 4.6), Vector3(8.85, 0.0, 4.6), L1)
	# No decorative bridge placards: signage text was removed in Gate 6.


func _build_stairs() -> void:
	# Interior stair in the west wing, from honor corridor up to the gallery.
	# The walkable ramp collision is built in world space (the kit helper's ramp
	# is shifted on steep flights), so the Player can actually climb the flight.
	kit.stair("west_stair", Vector3(-13.6, 0.0, 10.6), Vector3(0.0, 0.0, -1.0), 2.4, 5.2, 3.8, 19, WOOD, false, METAL)
	_stair_ramp("west_stair_ramp", Vector3(-13.6, 0.0, 10.6), 0.0, 5.2, 3.8, 2.4)
	# External courtyard stair: ground up to the bridge deck, with closed steel
	# stringers, continuous sloped handrails, newels and side collision.
	var stair_start := Vector3(7.3, 0.0, 10.9)
	var stair_run := 6.2
	var stair_rise := 3.8
	var stair_width := 2.2
	var slope := atan2(stair_rise, stair_run)
	var rail_basis := Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, slope)
	kit.stair("courtyard_stair", stair_start, Vector3(0.0, 0.0, -1.0), stair_width, stair_run, stair_rise, 19, WOOD, false, "")
	_stair_ramp("courtyard_stair_ramp", stair_start, 0.0, stair_run, stair_rise, stair_width)
	for side: float in [-1.0, 1.0]:
		var side_x: float = stair_start.x + side * (stair_width * 0.5 - 0.04)
		kit.beam_between(
			"stair_stringer",
			Vector3(side_x, 0.1, stair_start.z + 0.1),
			Vector3(side_x, stair_rise + 0.16, stair_start.z - stair_run),
			0.24, METAL, false, 0.14
		)
		for index in range(6):
			var t := float(index) / 5.0
			var post_z: float = stair_start.z - stair_run * t
			var post_y: float = stair_rise * t
			kit.box(architecture, "stair_rail_post", Vector3(side_x, post_y + 0.5, post_z), Vector3(0.06, 1.0, 0.06), METAL, false)
		kit.beam_between(
			"stair_handrail",
			Vector3(side_x, 1.05, stair_start.z),
			Vector3(side_x, stair_rise + 1.05, stair_start.z - stair_run),
			0.07, METAL, false, 0.08
		)
		kit.beam_between(
			"stair_midrail",
			Vector3(side_x, 0.58, stair_start.z),
			Vector3(side_x, stair_rise + 0.58, stair_start.z - stair_run),
			0.045, METAL, false, 0.05
		)
		kit.box(architecture, "stair_newel_low", Vector3(side_x, 0.64, stair_start.z + 0.06), Vector3(0.11, 1.28, 0.11), METAL, false)
		kit.box(architecture, "stair_newel_high", Vector3(side_x, stair_rise + 0.64, stair_start.z - stair_run - 0.06), Vector3(0.11, 1.28, 0.11), METAL, false)
		# Sloped side collision so the Player cannot walk off the open stair.
		# The guard covers the upper flight only: the last metre of the stair
		# stays open so the courtyard walkway can reach the stair foot.
		var rail_length := 5.4
		var rail_center: Vector3 = stair_start + Vector3(
			side * (stair_width * 0.5),
			stair_rise * 0.5 + 0.45,
			-3.9
		)
		kit.add_collision_transform(rail_center, rail_basis, Vector3(0.12, 1.05, rail_length), "stair_rail")
	# Stone threshold at the stair foot.
	kit.box(architecture, "stair_threshold", Vector3(7.3, 0.03, 11.1), Vector3(2.4, 0.06, 0.5), DARK, false)


# ---------------------------------------------------------------------------
# Courtyard: notices, bollard lights, bin and threshold bands.
# 展厅内不再摆放装饰：草坪/花池/校训石碑/树池/园凳已全部移除。
# ---------------------------------------------------------------------------


func _build_courtyard_hardscape() -> void:
	# 展厅内不再摆放装饰（D3/D4）：抬升草坪、石砌花池与土壤、两排绿篱、校训石碑
	# 及其基座、两个树池全部移除。庭院铺装本身是完整的 courtyard_paving 地坪，
	# 拆除后不出现空洞，厅内地面整片留白给展台、展品与动线。
	# Two notices on the auditorium facade flanking the main entrance. Only the
	# pinned paper notices remain; decorative titles were removed (Gate 6).
	_bulletin_board(Vector3(-10.6, 0.95, -1.72), 0.0, "", "", 2.2, 1.25)
	_bulletin_board(Vector3(10.6, 0.95, -1.72), 0.0, "", "", 2.2, 1.25)
	# 展厅内不再摆放坐具：庭院南北对望的两张园凳已移除（详见 _build_props）。
	# Two bollard lights flank the portal; kept clear of the stair and paving.
	for position: Vector3 in [Vector3(-8.5, 0.0, 11.35), Vector3(8.5, 0.0, 11.35)]:
		kit.cylinder(architecture, "courtyard_bollard", position + Vector3(0.0, 0.42, 0.0), 0.09, 0.84, METAL, false, Vector3.ZERO, true, 10)
		kit.box(architecture, "courtyard_bollard_light", position + Vector3(0.0, 0.87, 0.0), Vector3(0.18, 0.14, 0.18), GLOW, false, Vector3.ZERO, false)
	# One bin, tucked in the shadow of the east colonnade, clear of the exhibit floor.
	for position: Vector3 in [Vector3(8.45, 0.0, -1.3)]:
		kit.cylinder(architecture, "bin", position + Vector3(0.0, 0.42, 0.0), 0.21, 0.8, METAL, false, Vector3.ZERO, true, 12)
		kit.cylinder(architecture, "bin_lid", position + Vector3(0.0, 0.86, 0.0), 0.23, 0.06, DARK, false, Vector3.ZERO, true, 12)
	# Threshold bands under the colonnades.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "colonnade_threshold", Vector3(side * 8.72, 0.0015, 5.0), Vector3(0.5, 0.003, 13.6), DARK, false)
	kit.box(architecture, "aud_threshold", Vector3(0.0, 0.0015, -1.68), Vector3(36.0, 0.003, 0.22), DARK, false)


# ---------------------------------------------------------------------------
# Beyond the gate: a small but legible campus, not an empty green horizon.
# ---------------------------------------------------------------------------


func _build_campus_context() -> void:
	# A red-brick library with a clock tower carries the eye beyond the forecourt;
	# two classroom wings and a deeper academic block build a real campus skyline.
	_context_building("campus_library", 0.0, 101.0, 48.0, 16.0, 10.0, 2, BRICK, ROOF, 1.9)
	_context_building("campus_west_classroom", -51.0, 108.0, 28.0, 14.0, 8.4, 2, PLASTER, ROOF, 1.4)
	_context_building("campus_east_classroom", 51.0, 108.0, 28.0, 14.0, 8.4, 2, BRICK, ROOF, 1.4)
	_context_building("campus_north_academy", 0.0, 164.0, 74.0, 18.0, 13.0, 3, PLASTER, ROOF, 2.3)
	_build_context_clock_tower(Vector3(0.0, 10.0, 101.0))
	# The trees sit in lawn pockets beside the walk and frame the buildings. Their
	# spacing leaves the central sightline and the approach completely open.
	for side: float in [-1.0, 1.0]:
		for index in range(4):
			var z := 35.0 + float(index) * 11.0
			_hero_tree("approach_tree", Vector3(side * (10.4 + float(index % 2) * 1.2), 0.0, z),
				7.1 + float(index % 3) * 0.4, 2.8 + float(index % 2) * 0.35, 150, 210 + index + int(side * 20.0))
		for index in range(3):
			var z := 82.0 + float(index) * 13.0
			_hero_tree("campus_tree", Vector3(side * 18.0, 0.0, z),
				7.4 + float(index % 2) * 0.5, 3.0, 170, 240 + index + int(side * 20.0))


func _context_building(
	node_name: String,
	center_x: float,
	center_z: float,
	width: float,
	depth: float,
	wall_height: float,
	floors: int,
	wall_material: String,
	roof_material: String,
	roof_height: float
) -> void:
	var center := Vector3(center_x, wall_height * 0.5, center_z)
	var front_z := center_z - depth * 0.5
	kit.box(architecture, node_name + "_shell", center, Vector3(width, wall_height, depth), wall_material, false)
	kit.box(architecture, node_name + "_stone_base", Vector3(center_x, 0.28, center_z), Vector3(width + 0.5, 0.56, depth + 0.36), "stone_base", false)
	kit.box(architecture, node_name + "_lower_string", Vector3(center_x, wall_height * 0.49, front_z - 0.10), Vector3(width + 0.18, 0.18, 0.24), "stone_trim", false)
	kit.box(architecture, node_name + "_cornice", Vector3(center_x, wall_height - 0.1, center_z), Vector3(width + 0.72, 0.26, depth + 0.45), "stone_trim", false)
	var floor_height := wall_height / float(maxi(floors, 1))
	var bay_count := maxi(5, int(round(width / 4.0)))
	var bay_step := width / float(bay_count)
	var window_width := minf(1.9, bay_step * 0.58)
	var window_height := minf(2.0, floor_height * 0.52)
	for floor_index in range(floors):
		var window_y := floor_height * (float(floor_index) + 0.54)
		for bay in range(bay_count):
			var x := center_x - width * 0.5 + bay_step * (float(bay) + 0.5)
			_context_window(node_name + "_window", x, window_y, front_z, window_width, window_height)
		# Slim vertical piers give the long facade a campus-era rhythm.
		for bay in range(bay_count + 1):
			var x := center_x - width * 0.5 + bay_step * float(bay)
			kit.box(architecture, node_name + "_pier", Vector3(x, floor_height * (float(floor_index) + 0.5), front_z - 0.11),
				Vector3(0.14, floor_height - 0.2, 0.22), "stone_trim", false)
	# Recessed main entry with a stone portal and a compact timber canopy.
	kit.box(architecture, node_name + "_entry_recess", Vector3(center_x, 1.62, front_z - 0.13), Vector3(3.6, 3.2, 0.12), "stone_dark", false)
	kit.box(architecture, node_name + "_entry_glass", Vector3(center_x, 1.62, front_z - 0.22), Vector3(2.75, 2.65, 0.06), GLASS, false)
	kit.box(architecture, node_name + "_entry_lintel", Vector3(center_x, 3.35, front_z - 0.28), Vector3(4.0, 0.28, 0.42), "stone_trim", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, node_name + "_entry_jamb", Vector3(center_x + side * 1.78, 1.72, front_z - 0.24), Vector3(0.24, 3.0, 0.42), "stone_trim", false)
	kit.gable_roof(node_name + "_roof", Vector3(center_x, wall_height + 0.06, center_z), width + 1.6, depth + 1.4, roof_height, 0.25, roof_material)


func _context_window(node_name: String, x: float, y: float, front_z: float, width: float, height: float) -> void:
	# Dark reveals sit behind glass; pale stone casings and a central mullion keep
	# the repeated windows readable instead of letting the brick show through.
	kit.box(architecture, node_name + "_reveal", Vector3(x, y, front_z - 0.045), Vector3(width + 0.12, height + 0.12, 0.08), DARK, false)
	kit.box(architecture, node_name + "_glass", Vector3(x, y, front_z - 0.11), Vector3(width, height, 0.035), GLASS, false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, node_name + "_jamb", Vector3(x + side * (width * 0.5 + 0.075), y, front_z - 0.15), Vector3(0.12, height + 0.24, 0.22), "stone_trim", false)
	kit.box(architecture, node_name + "_mullion", Vector3(x, y, front_z - 0.17), Vector3(0.055, height, 0.23), METAL, false)
	kit.box(architecture, node_name + "_transom", Vector3(x, y, front_z - 0.17), Vector3(width, 0.055, 0.23), METAL, false)
	kit.box(architecture, node_name + "_sill", Vector3(x, y - height * 0.5 - 0.10, front_z - 0.17), Vector3(width + 0.34, 0.15, 0.34), "stone_trim", false)
	kit.box(architecture, node_name + "_lintel", Vector3(x, y + height * 0.5 + 0.10, front_z - 0.13), Vector3(width + 0.28, 0.12, 0.30), "stone_trim", false)


func _build_context_clock_tower(base: Vector3) -> void:
	var center := base + Vector3(0.0, 4.0, 0.0)
	kit.box(architecture, "campus_clock_tower", center, Vector3(5.2, 8.0, 5.2), BRICK, false)
	kit.box(architecture, "campus_clock_band", base + Vector3(0.0, 7.5, 0.0), Vector3(5.8, 0.34, 5.8), "stone_trim", false)
	kit.box(architecture, "campus_clock_face_back", base + Vector3(0.0, 7.7, -2.72), Vector3(2.0, 2.0, 0.12), "stone_dark", false)
	kit.cylinder(architecture, "campus_clock_face", base + Vector3(0.0, 7.7, -2.82), 0.78, 0.08, "limestone_light", false, Vector3(-PI * 0.5, 0.0, 0.0), false, 32)
	kit.beam_between("campus_clock_hand", base + Vector3(0.0, 7.7, -2.88), base + Vector3(0.0, 8.22, -2.88), 0.055, METAL, false, 0.06)
	kit.beam_between("campus_clock_hand", base + Vector3(0.0, 7.7, -2.88), base + Vector3(0.38, 7.95, -2.88), 0.04, METAL, false, 0.05)
	kit.gable_roof("campus_clock_roof", base + Vector3(0.0, 8.2, 0.0), 6.4, 6.2, 2.4, 0.24, ROOF)


# ---------------------------------------------------------------------------
# Lighting: layered warm light, no dead-black orbs.
# ---------------------------------------------------------------------------


func _build_lighting() -> void:
	# Courtyard daylight fill (the directional sun comes from the environment).
	add_omni("courtyard_ambient", Vector3(0.0, 6.2, 5.6), 4.2, 23.0, Color(1.0, 0.90, 0.74), true)
	add_omni("courtyard_north", Vector3(0.0, 4.8, 0.2), 2.4, 14.0, Color(1.0, 0.87, 0.70), false)
	add_omni("bridge_light", Vector3(0.0, 5.2, 3.45), 1.0, 10.0, Color(1.0, 0.86, 0.68), false)
	# Courtyard-facing facade wash keeps the brick walls, clock and stone readable.
	add_spot("courtyard_clock_spot", Vector3(0.0, 2.6, 8.0), Vector3(0.0, 7.2, 11.6), 5.5, 13.0, 30.0, Color(1.0, 0.93, 0.82), false, true)
	# Entrance hall: high volume light, mid fill and porch.
	add_omni("lobby_high", Vector3(0.0, 7.5, 15.4), 4.6, 16.0, Color(1.0, 0.92, 0.80), true)
	add_omni("lobby_mid", Vector3(0.0, 4.2, 15.6), 2.4, 11.0, Color(1.0, 0.85, 0.68), false)
	# Gate 8: the porch and the auditorium canopy were dead black from below; the
	# fill now sits under each canopy, lifts the new light soffit and stops the
	# underside reading as a hole.
	add_omni("lobby_porch", Vector3(0.0, 3.4, 20.6), 2.6, 11.0, Color(1.0, 0.86, 0.70), false)
	add_omni("aud_canopy_fill", Vector3(0.0, 3.8, -1.2), 1.8, 7.0, Color(1.0, 0.88, 0.72), false)
	# Auditorium: ceiling wash, seat-row fill, aisle light and stage keys.
	for index in range(3):
		var wash_x := -2.0 + float(index) * 7.0
		add_omni("aud_ceil_wash", Vector3(wash_x, 6.85, -9.5), 9.5, 20.0, Color(1.0, 0.93, 0.83), index == 1)
	add_omni("aud_seat_fill_w", Vector3(-3.0, 4.2, -9.5), 4.4, 13.0, Color(1.0, 0.87, 0.72), false)
	add_omni("aud_seat_fill_e", Vector3(8.0, 4.2, -9.5), 4.4, 14.0, Color(1.0, 0.87, 0.72), false)
	# Gate 7: the stage was a black hole behind the proscenium. Strengthen the
	# two keys, add a straight-down deck key, a front wash from the house, a
	# second backdrop wash and a low backdrop glow, so curtains, deck and
	# backdrop all read while the exhibit spots stay restrained.
	add_spot("stage_key_1", Vector3(-8.6, 6.2, -12.8), Vector3(-15.4, 1.9, -11.6), 30.0, 24.0, 44.0, Color(1.0, 0.95, 0.86), false, false)
	add_spot("stage_key_2", Vector3(-8.6, 6.2, -6.2), Vector3(-15.4, 1.9, -7.4), 30.0, 24.0, 44.0, Color(1.0, 0.95, 0.86), false, false)
	add_spot("stage_floor_key", Vector3(-13.6, 7.3, -9.5), Vector3(-13.4, 0.85, -9.5), 20.0, 26.0, 48.0, Color(1.0, 0.93, 0.82), false, true)
	add_spot("stage_front_wash", Vector3(0.0, 6.95, -9.5), Vector3(-9.2, 1.5, -9.5), 12.0, 20.0, 42.0, Color(1.0, 0.94, 0.84), false, true)
	add_spot("stage_backdrop_wash", Vector3(-6.4, 6.8, -9.5), Vector3(-17.2, 3.0, -9.5), 15.0, 22.0, 46.0, Color(1.0, 0.90, 0.74), false, true)
	add_spot("stage_backdrop_wash_n", Vector3(-14.6, 6.6, -15.2), Vector3(-17.0, 2.6, -12.6), 8.0, 16.0, 40.0, Color(1.0, 0.88, 0.72), false, true)
	add_spot("stage_backdrop_wash_s", Vector3(-14.6, 6.6, -3.8), Vector3(-17.0, 2.6, -6.4), 8.0, 16.0, 40.0, Color(1.0, 0.88, 0.72), false, true)
	add_omni("stage_backdrop_glow", Vector3(-16.1, 1.35, -9.5), 3.0, 7.5, Color(1.0, 0.88, 0.72), false)
	add_spot("stage_curtain_wash", Vector3(-2.0, 5.4, -9.5), Vector3(-10.4, 4.2, -9.5), 8.0, 16.0, 40.0, Color(1.0, 0.86, 0.68), false, true)
	# Honor corridor (west, ground) and honor gallery (west, upper).
	add_omni("west_corridor_a", Vector3(-13.5, 3.0, 2.6), 3.2, 10.0, Color(1.0, 0.88, 0.70), false)
	add_omni("west_corridor_b", Vector3(-13.5, 3.0, 8.6), 3.2, 10.0, Color(1.0, 0.88, 0.70), false)
	add_omni("west_gallery_a", Vector3(-13.6, 6.0, 2.0), 3.4, 11.0, Color(1.0, 0.90, 0.74), false)
	add_omni("west_gallery_b", Vector3(-13.6, 6.0, 7.6), 3.4, 11.0, Color(1.0, 0.90, 0.74), false)
	# Club gallery (east, ground) and reading gallery (east, upper).
	add_omni("east_gallery_a", Vector3(13.5, 3.0, 2.6), 2.8, 10.0, Color(1.0, 0.88, 0.70), false)
	add_omni("east_gallery_b", Vector3(13.5, 3.0, 8.6), 2.8, 10.0, Color(1.0, 0.88, 0.70), false)
	add_omni("library_a", Vector3(13.4, 6.0, 1.6), 4.2, 11.0, Color(1.0, 0.92, 0.78), false)
	add_omni("library_b", Vector3(13.4, 6.0, 8.0), 4.2, 11.0, Color(1.0, 0.92, 0.78), false)
	# Forecourt and gate.
	add_omni("forecourt_lamp", Vector3(0.0, 4.0, 23.4), 2.4, 14.0, Color(1.0, 0.86, 0.68), false)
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
			1.3, 6.0, 34.0, Color(1.0, 0.86, 0.66), false, true
		)


# ---------------------------------------------------------------------------
# Props: signage, reception/library fit-out and the boundary tree line.
# 展厅内不再摆放装饰：前庭/门厅/走廊/两座画廊里的园凳、盆栽灌木、休闲桌椅组与
# 乔木全部移除，只留导视、展陈家具、灯具，以及馆墙之外的行道树。
# ---------------------------------------------------------------------------


func _build_props() -> void:
	_build_forecourt_props()
	_build_building_props()
	_build_trees()


func _build_forecourt_props() -> void:
	# 前庭地标：旗杆与校旗保留；园凳、花池、花槽等坐具与绿化撤除。
	# （旗杆是入口轴线的地标构筑，不属 D1 坐具 / D2 桌椅组 / D3 绿化 / D4 园林小品；
	#  D4 的"幡旗"指中式馆那种立幡布幔，不是旗杆。）
	kit.cylinder(theme_props, "flagpole", Vector3(-8.2, 4.5, 22.4), 0.09, 9.0, METAL, false, Vector3.ZERO, true, 12)
	kit.sphere(theme_props, "flagpole_top", Vector3(-8.2, 9.05, 22.4), 0.14, BRASS)
	kit.box(theme_props, "campus_flag", Vector3(-7.3, 8.35, 22.4), Vector3(1.8, 1.1, 0.04), RED_CLOTH, false)
	# 展厅内不再摆放装饰：前庭四张园凳（D1）、沿侧墙的四个砖砌花池与两处花槽
	# （D3，含池内土壤与灌木）全部移除；前庭只留铺装、告示牌与路边砖收边，
	# 中央通道整段留白给展台与动线。
	# Standing notice board (pinned notices only, no decorative title).
	_bulletin_board(Vector3(-9.0, 0.0, 20.8), 90.0, "", "", 2.0, 1.15)
	# Low brick edging along the forecourt path.
	for side: float in [-1.0, 1.0]:
		kit.box(theme_props, "path_edging", Vector3(side * 3.55, 0.06, 23.0), Vector3(0.28, 0.12, 7.6), BRICK, false)


func _build_building_props() -> void:
	# Entrance hall: reception desk, cabinets, sconces, pendants.
	# 展厅内不再摆放装饰：门厅两侧园凳已移除，接待台与吊灯保持原位。
	kit.box(theme_props, "reception_body", Vector3(-2.6, 0.48, 17.9), Vector3(3.2, 0.96, 0.85), WOOD, false)
	kit.box(theme_props, "reception_top", Vector3(-2.6, 1.0, 17.9), Vector3(3.45, 0.08, 1.0), STONE, false)
	kit.box(theme_props, "reception_plinth", Vector3(-2.6, 0.09, 17.9), Vector3(3.3, 0.18, 0.9), DARK, false)
	kit.box(theme_props, "reception_screen", Vector3(-3.4, 1.24, 17.9), Vector3(0.7, 0.42, 0.06), DARK, false)
	kit.box(theme_props, "reception_cabinet", Vector3(-5.45, 1.15, 17.85), Vector3(0.45, 2.3, 1.6), WOOD, false)
	for side: float in [-1.0, 1.0]:
		kit.box(theme_props, "sconce_arm", Vector3(side * 5.6, 4.6, 15.4), Vector3(0.24, 0.06, 0.06), METAL, false)
		kit.box(theme_props, "sconce_shade", Vector3(side * 5.44, 4.68, 15.4), Vector3(0.16, 0.34, 0.24), GLOW, false, Vector3.ZERO, false)
		kit.cylinder(theme_props, "lobby_pendant_cord", Vector3(side * 2.4, 7.3, 15.6), 0.018, 2.2, METAL, false, Vector3.ZERO, false, 6)
		kit.cylinder(theme_props, "lobby_pendant_shade", Vector3(side * 2.4, 6.1, 15.6), 0.34, 0.22, WARM, false, Vector3.ZERO, false, 16)
		kit.cylinder(theme_props, "lobby_pendant_cap", Vector3(side * 2.4, 6.28, 15.6), 0.14, 0.1, METAL, false, Vector3.ZERO, false, 12)
	# 展厅内不再摆放装饰：门洞两角的盆栽（盆 + 灌木）已移除，门厅保持净空。
	# Honor corridor: trophy case, honor frames and low spotlights.
	_trophy_case(Vector3(-15.7, 0.0, 2.6), 0.0)
	_wall_frame(Vector3(-17.7, 1.85, -0.6), 90.0, Vector2(1.9, 1.2))
	_wall_frame(Vector3(-16.2, 1.85, 11.7), 180.0, Vector2(1.9, 1.2))
	_wall_frame(Vector3(-10.4, 1.85, 11.7), 180.0, Vector2(1.9, 1.2))
	# Club gallery (east, ground).
	_bulletin_board(Vector3(17.7, 0.85, 5.2), 270.0, "", "", 2.4, 1.4)
	_chalkboard(Vector3(17.7, 1.7, 0.2), 270.0, 3.0, 1.7)
	_wall_frame(Vector3(10.2, 1.85, 11.7), 180.0, Vector2(1.7, 1.15))
	_wall_frame(Vector3(16.4, 1.85, 11.7), 180.0, Vector2(1.7, 1.15))
	# 展厅内不再摆放装饰（D2）：社团画廊的两张休闲桌（桌面 + 四条桌腿）与四条
	# 圆凳整组移除，厅内地面只留告示板、黑板与展台。
	# Upper honor gallery: display cases and a floor lamp（厅内不再摆长凳）.
	_showcase(Vector3(-17.15, L1, 3.9), 0.0)
	_showcase(Vector3(-17.15, L1, 10.2), 0.0)
	_floor_lamp(Vector3(-11.6, L1, 5.0))
	# Reading gallery: one floor lamp only —— 展厅内不再摆放装饰（D1/D2）：
	# 两张扶手椅（椅座 + 椅背）已移除，地面只留书架、阅览架与落地灯。
	_floor_lamp(Vector3(11.2, L1, 9.0))
	# Auditorium props: program stand and wall frames.
	kit.box(theme_props, "program_stand_base", Vector3(-3.6, 0.5, -2.6), Vector3(0.8, 1.0, 0.4), METAL, false)
	kit.box(theme_props, "program_stand_top", Vector3(-3.6, 1.03, -2.6), Vector3(0.9, 0.06, 0.5), WOOD, false)
	_wall_frame(Vector3(17.7, 2.4, -3.0), 270.0, Vector2(1.8, 1.1))
	_wall_frame(Vector3(17.7, 2.4, -15.5), 270.0, Vector2(1.8, 1.1))


## Shared campus tree placement. Prefer the authored hero tree and build the
## leaf-card version only if that asset is unavailable; avoid constructing a
## hidden procedural duplicate for every tree in the distance.
func _hero_tree(node_name: String, base: Vector3, height: float, crown_radius: float, leaf_count: int, seed: int) -> void:
	var hero := add_hero_asset("tree_lowpoly_01", base, 0.0, {"name": "hero_tree_%s_%d" % [node_name, seed]})
	if hero == null:
		kit.tree(node_name, base, height, crown_radius, leaf_count, FOLIAGE, FOLIAGE_LIGHT, BARK, seed)
		return
	var hero_scale := height / 2.58
	hero.scale = Vector3(hero_scale, hero_scale, hero_scale)
	hero.rotation.y = fposmod(float(seed) * 1.618, TAU)


func _build_trees() -> void:
	# 展厅内不再摆放装饰（D3）：庭院西侧两株乔木（_hero_tree courtyard_tree_w1/w2）
	# 与前庭两株校园树（forecourt_tree_w/e）连同树池、树冠一起移除，两个厅的地面
	# 不再有绿化占位。下面只剩馆墙外的行道树：它们全部在 8 个展厅之外（x = ±24
	# 以上、z = 32 一带），不参与厅内布展，因此按任务要求保持原样。
	# Mature trees at the wall and gate corners frame the building without
	# filling the exhibit floors. The longer approach rows are authored by
	# _build_campus_context above.
	var boundary := [
		Vector3(-24.0, 0.0, 22.0), Vector3(24.0, 0.0, 22.0),
		Vector3(14.0, 0.0, 32.0), Vector3(-14.0, 0.0, 32.0),
		Vector3(24.5, 0.0, -4.0), Vector3(-24.5, 0.0, -3.0),
	]
	for index in range(boundary.size()):
		_hero_tree(
			"boundary_tree", boundary[index],
			6.4 + float(index % 3) * 0.5, 2.5 + float(index % 2) * 0.35,
			150, 100 + index
		)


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
		kit.box(
			architecture, "window_glass", Vector3(wall_x, y_center, z),
			Vector3(0.06, 1.8, 1.4), GLASS, false, Vector3.ZERO, false
		)
		kit.box(
			architecture, "window_mullion", Vector3(wall_x, y_center, z),
			Vector3(0.1, 1.8, 0.07), METAL, false
		)


func _add_facade_band(node_name: String, position: Vector3, width: float) -> void:
	kit.box(architecture, node_name + "_band", position, Vector3(width, 0.2, 0.12), DARK, false)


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


func _trophy_case(position: Vector3, yaw: float) -> void:
	var group := Node3D.new()
	group.name = "trophy_case"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	kit.box(group, "base", Vector3(0.0, 0.45, 0.0), Vector3(1.2, 0.9, 1.2), DARK, false)
	kit.box(group, "shelf", Vector3(0.0, 1.0, 0.0), Vector3(1.1, 0.06, 1.1), WOOD, false)
	kit.box(group, "glass", Vector3(0.0, 1.62, 0.0), Vector3(1.08, 1.2, 1.08), GLASS, false, Vector3.ZERO, false)
	kit.box(group, "cap", Vector3(0.0, 2.26, 0.0), Vector3(1.2, 0.08, 1.2), METAL, false)
	for offset: Vector3 in [Vector3(-0.25, 0.0, -0.22), Vector3(0.27, 0.0, 0.1), Vector3(-0.02, 0.0, 0.3)]:
		kit.cylinder(group, "cup_stem", offset + Vector3(0.0, 1.16, 0.0), 0.04, 0.2, BRASS, false, Vector3.ZERO, true, 8)
		kit.cylinder(group, "cup_bowl", offset + Vector3(0.0, 1.34, 0.0), 0.12, 0.18, BRASS, false, Vector3.ZERO, true, 10)
		kit.box(group, "cup_plinth", offset + Vector3(0.0, 1.04, 0.0), Vector3(0.24, 0.06, 0.24), DARK, false)


func _showcase(position: Vector3, yaw: float) -> void:
	var group := Node3D.new()
	group.name = "showcase"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	kit.box(group, "base", Vector3(0.0, 0.44, 0.0), Vector3(1.0, 0.88, 1.0), DARK, false)
	kit.box(group, "glass", Vector3(0.0, 1.5, 0.0), Vector3(0.9, 1.0, 0.9), GLASS, false, Vector3.ZERO, false)
	kit.box(group, "cap", Vector3(0.0, 2.02, 0.0), Vector3(1.0, 0.06, 1.0), BRASS, false)
	kit.box(group, "artefact", Vector3(0.0, 1.18, 0.0), Vector3(0.34, 0.3, 0.34), BRASS, false)


func _floor_lamp(position: Vector3) -> void:
	kit.cylinder(theme_props, "floor_lamp_base", position + Vector3(0.0, 0.03, 0.0), 0.2, 0.06, METAL, false, Vector3.ZERO, false, 12)
	kit.cylinder(theme_props, "floor_lamp_stem", position + Vector3(0.0, 0.8, 0.0), 0.03, 1.55, METAL, false, Vector3.ZERO, false, 8)
	kit.cylinder(theme_props, "floor_lamp_shade", position + Vector3(0.0, 1.62, 0.0), 0.22, 0.26, WARM, false, Vector3.ZERO, false, 14)


func _bulletin_board(position: Vector3, yaw: float, _title: String, _subtitle: String, width: float, height: float) -> void:
	var group := Node3D.new()
	group.name = "bulletin_board"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	kit.box(group, "frame", Vector3(0.0, height * 0.5 + 0.55, 0.0), Vector3(width, height, 0.1), WOOD, false)
	kit.box(group, "cork", Vector3(0.0, height * 0.5 + 0.55, 0.06), Vector3(width - 0.16, height - 0.16, 0.04), OAK, false)
	for index in range(4):
		var note_x := -width * 0.5 + 0.42 + float(index) * (width - 0.9) / 3.0
		var note_y := height * 0.5 + 0.55 + (0.16 if index % 2 == 0 else -0.2)
		kit.box(group, "notice", Vector3(note_x, note_y, 0.1), Vector3(0.42, 0.34, 0.02), PAPER, false)
	kit.box(group, "back_panel", Vector3(0.0, height * 0.5 + 0.55, -0.06), Vector3(width, height, 0.04), WOOD, false)
	kit.box(group, "back_frame", Vector3(0.0, height * 0.5 + 0.55, -0.02), Vector3(width + 0.08, height + 0.08, 0.04), DARK, false)
	for side: float in [-1.0, 1.0]:
		kit.box(group, "post", Vector3(side * (width * 0.5 - 0.2), (height * 0.5 + 0.55) * 0.5, 0.0), Vector3(0.1, height * 0.5 + 0.55, 0.1), METAL, false)


func _chalkboard(position: Vector3, yaw: float, width: float, height: float) -> void:
	var group := Node3D.new()
	group.name = "chalkboard"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	kit.box(group, "board", Vector3(0.0, 0.0, 0.0), Vector3(width, height, 0.06), CHALK, false)
	kit.box(group, "frame_l", Vector3(-width * 0.5 - 0.05, 0.0, 0.0), Vector3(0.1, height + 0.16, 0.1), WOOD, false)
	kit.box(group, "frame_r", Vector3(width * 0.5 + 0.05, 0.0, 0.0), Vector3(0.1, height + 0.16, 0.1), WOOD, false)
	kit.box(group, "frame_t", Vector3(0.0, height * 0.5 + 0.05, 0.0), Vector3(width + 0.2, 0.1, 0.1), WOOD, false)
	kit.box(group, "tray", Vector3(0.0, -height * 0.5 - 0.06, 0.09), Vector3(width + 0.16, 0.08, 0.2), WOOD, false)
	for index in range(3):
		kit.box(group, "chalk", Vector3(-0.3 + float(index) * 0.3, -height * 0.5 - 0.01, 0.09), Vector3(0.16, 0.03, 0.03), WHITE, false)


func _wall_frame(position: Vector3, face_yaw: float, size: Vector2) -> void:
	# Gate 8 text whitelist: only the venue identity sign at the campus gate keeps
	# lettering, so the seven district titles (title + English subtitle Label3D)
	# were removed; the picture frame, canvas panel and brass plate stay as the
	# blank display frame they were mounted for.
	var group := Node3D.new()
	group.name = "wall_frame"
	group.position = position
	group.rotation.y = deg_to_rad(face_yaw)
	theme_props.add_child(group)
	kit.box(group, "frame", Vector3.ZERO, Vector3(size.x, size.y, 0.08), WOOD, false)
	kit.box(group, "panel", Vector3(0.0, 0.0, 0.05), Vector3(size.x - 0.14, size.y - 0.14, 0.02), CANVAS, false)
	kit.box(group, "plaque", Vector3(0.0, -size.y * 0.5 - 0.1, 0.03), Vector3(size.x * 0.6, 0.22, 0.03), BRASS, false)
