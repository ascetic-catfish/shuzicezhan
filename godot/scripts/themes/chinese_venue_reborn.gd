extends "res://scripts/venue_base.gd"
## 中华文化馆 · 山水长卷
##
## A broad, walkable sequence of mountain forecourt, open gate, water court,
## double-height timber hall and rear garden. The north/south axis stays open
## through the building so the architecture frames distant landscape instead
## of ending the visitor's view at a nearby wall.

const RED := "chinese_red"
const WOOD := "chinese_wood"
const ROOF := "chinese_roof"
const WALL := "chinese_wall"
const STONE := "chinese_stone"
const TRIM := "chinese_trim"
const DARK_STONE := "chinese_dark_stone"
const BRONZE := "chinese_bronze"


func _init() -> void:
	venue_id = "chinese"


func _theme_materials(library: Dictionary) -> void:
	# Preserve the scanned PBR maps while making lacquer, timber and stone
	# deliberately matte. The former bright, glossy red blocks read as plastic.
	library[RED] = Materials.with_tint(library.get("red_lacquer"), Color(0.31, 0.045, 0.035), 0.64)
	library[WOOD] = Materials.with_tint(library.get("dark_timber"), Color(0.31, 0.22, 0.145), 0.72)
	library[ROOF] = Materials.with_tint(library.get("roof_tile"), Color(0.15, 0.205, 0.17), 0.78)
	library[WALL] = Materials.with_tint(library.get("plaster_warm"), Color(0.77, 0.70, 0.58), 0.93)
	library[STONE] = Materials.with_tint(library.get("stone_base"), Color(0.61, 0.56, 0.47), 0.86)
	library[TRIM] = Materials.with_tint(library.get("stone_trim"), Color(0.78, 0.72, 0.60), 0.72)
	library[DARK_STONE] = Materials.with_tint(library.get("stone_dark"), Color(0.25, 0.245, 0.22), 0.88)
	library[BRONZE] = Materials.with_tint(library.get("brass_dark"), Color(0.49, 0.36, 0.20), 0.62)


func _build_theme() -> void:
	_build_ground()
	_build_landscape_backdrop()
	_build_gate_and_forecourt()
	_build_courtyard()
	_build_side_galleries()
	_build_main_hall()
	_build_rear_garden()
	_build_scenic_planting()


func _build_ground() -> void:
	kit.floor_rect("arrival_forecourt", Rect2(-22.0, 40.0, 44.0, 28.0), 0.0, 0.42, "stone_court")
	kit.floor_rect("central_court", Rect2(-22.0, 5.0, 44.0, 34.0), 0.0, 0.42, "stone_court")
	kit.floor_rect("east_gallery_floor", Rect2(18.0, 5.0, 14.0, 34.0), 0.0, 0.42, "stone_floor_dark")
	kit.floor_rect("west_gallery_floor", Rect2(-32.0, 5.0, 14.0, 34.0), 0.0, 0.42, "stone_floor_dark")
	kit.floor_rect("main_hall_floor", Rect2(-22.0, -30.0, 44.0, 35.0), 0.0, 0.52, "stone_floor")
	kit.floor_rect("rear_garden_floor", Rect2(-20.0, -59.0, 40.0, 30.0), 0.0, 0.34, "stone_court")
	# A quiet, continuous slate inlay carries the visitor's eye from the gate to
	# the circular opening at the far end of the hall.
	kit.detail_box(architecture, "axial_stone_inlay", Vector3(0.0, 0.008, -10.0),
		Vector3(0.44, 0.012, 78.0), DARK_STONE, Vector3.ZERO, false, false)


func _build_landscape_backdrop() -> void:
	# Two atmospheric ridges at either end of the walk give both the entry and
	# garden a real horizon. They are continuous terrain silhouettes, not props.
	_build_ridge(104.0, 190.0, 3.5, 15.0, Color(0.34, 0.43, 0.39), 19)
	_build_ridge(132.0, 230.0, 7.0, 22.0, Color(0.24, 0.34, 0.34), 37)
	_build_ridge(-96.0, 190.0, 3.0, 13.0, Color(0.35, 0.44, 0.40), 53)
	_build_ridge(-132.0, 230.0, 6.0, 21.0, Color(0.24, 0.34, 0.34), 71)


func _build_ridge(z: float, width: float, base_y: float, peak: float, tint: Color, seed: int) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.98
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 60
	var previous_top := base_y + peak * rng.randf_range(0.28, 0.55)
	for index in range(segments):
		var x0 := -width * 0.5 + width * float(index) / float(segments)
		var x1 := -width * 0.5 + width * float(index + 1) / float(segments)
		var top0 := previous_top
		var top1 := base_y + peak * rng.randf_range(0.22, 0.90)
		previous_top = top1
		# Build the mesh in local space; the ridge node below supplies its world Z.
		var a := Vector3(x0, base_y - 4.0, 0.0)
		var b := Vector3(x0, top0, 0.0)
		var c := Vector3(x1, top1, 0.0)
		var d := Vector3(x1, base_y - 4.0, 0.0)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(d)
	st.generate_normals()
	var mesh := st.commit()
	var ridge := MeshInstance3D.new()
	ridge.name = "distant_mountain_ridge"
	ridge.mesh = mesh
	ridge.material_override = material
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ridge.position.z = z
	architecture.add_child(ridge)


func _build_gate_and_forecourt() -> void:
	# No wall closes the south side of the site. The broad gate is a threshold;
	# when visitors turn around, the path keeps running toward the landscape.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("forecourt_low_boundary", side * 22.0, 39.0, 68.0, 0.0, 1.20, 0.34, STONE, true)
		kit.box(architecture, "forecourt_wall_cap", Vector3(side * 22.0, 1.23, 53.5), Vector3(0.52, 0.10, 29.5), TRIM, false)
	# Broad, three-bay timber gate: open center, flanking bays and a deep tiled roof.
	for x: float in [-9.0, -3.0, 3.0, 9.0]:
		for z: float in [35.3, 38.7]:
			kit.cylinder(architecture, "gate_red_column", Vector3(x, 2.45, z), 0.31, 4.9, RED, true, Vector3.ZERO, true, 28)
			_column_foot(Vector3(x, 0.0, z), 0.45)
		kit.box(architecture, "gate_timber_lintel", Vector3(x, 5.03, 37.0), Vector3(0.50, 0.32, 4.2), WOOD, false)
	kit.beam_between("gate_front_beam", Vector3(-12.2, 5.08, 35.0), Vector3(12.2, 5.08, 35.0), 0.30, WOOD, false, 0.42)
	kit.beam_between("gate_rear_beam", Vector3(-12.2, 5.08, 39.0), Vector3(12.2, 5.08, 39.0), 0.30, WOOD, false, 0.42)
	for side: float in [-1.0, 1.0]:
		for x: float in [side * 3.0, side * 9.0]:
			kit.box(architecture, "gate_bracket_block", Vector3(x, 5.22, 37.0), Vector3(0.84, 0.32, 1.02), WOOD, false)
	kit.hip_roof("mountain_gate_roof", Vector3(0.0, 5.26, 37.0), 25.5, 8.6, 2.65, ROOF, 0.58, 0.0)
	for x: float in [-11.2, -5.6, 0.0, 5.6, 11.2]:
		kit.beam_between("gate_rafter", Vector3(x, 5.20, 32.8), Vector3(x, 6.32, 37.0), 0.10, WOOD, false, 0.12)
		kit.beam_between("gate_rafter", Vector3(x, 5.20, 41.2), Vector3(x, 6.32, 37.0), 0.10, WOOD, false, 0.12)
	# One framed inscription panel inside the east bay; it does not intrude into the axis.
	kit.box(architecture, "gate_inscription_back", Vector3(6.0, 2.95, 38.94), Vector3(3.35, 1.45, 0.12), WOOD, false)
	kit.box(architecture, "gate_inscription_paper", Vector3(6.0, 2.95, 38.85), Vector3(3.08, 1.18, 0.035), "ink_paper", false)
	kit.label(architecture, "gate_inscription", "器以载道\n礼 · 用 · 工艺", FONT, Vector3(6.0, 2.96, 38.81), 180.0, 34, 0.0021, Color(0.23, 0.16, 0.10))


func _build_courtyard() -> void:
	# Low stone screens and open colonnades bound the court without blocking the
	# long axial view. The pond stays beside the walk, not across the path.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("court_low_side_wall", side * 21.8, 5.0, 35.0, 0.0, 1.55, 0.42, STONE, true)
		kit.box(architecture, "court_side_coping", Vector3(side * 21.8, 1.60, 20.0), Vector3(0.58, 0.12, 30.0), TRIM, false)
	# A shallow reflecting pool on the west side; the dry stone path stays clear.
	kit.floor_rect("reflecting_pool", Rect2(-8.6, 14.5, 6.4, 10.4), 0.025, 0.05, "water", false)
	kit.box(architecture, "pool_long_edge_w", Vector3(-8.68, 0.09, 19.7), Vector3(0.24, 0.18, 10.8), STONE, false)
	kit.box(architecture, "pool_long_edge_e", Vector3(-2.12, 0.09, 19.7), Vector3(0.24, 0.18, 10.8), STONE, false)
	kit.box(architecture, "pool_end_edge_n", Vector3(-5.4, 0.09, 14.45), Vector3(6.6, 0.18, 0.24), STONE, false)
	kit.box(architecture, "pool_end_edge_s", Vector3(-5.4, 0.09, 24.95), Vector3(6.6, 0.18, 0.24), STONE, false)
	for side: float in [-1.0, 1.0]:
		var x := side * 17.4
		for z: float in [8.0, 15.0, 22.0, 29.0, 35.0]:
			kit.cylinder(architecture, "court_colonnade", Vector3(x, 2.05, z), 0.20, 4.1, RED, true, Vector3.ZERO, true, 24)
			_column_foot(Vector3(x, 0.0, z), 0.34)
		kit.beam_between("court_eave_beam", Vector3(x, 4.12, 7.0), Vector3(x, 4.12, 36.0), 0.20, WOOD, false, 0.24)
		for z: float in [10.0, 16.0, 22.0, 28.0, 34.0]:
			kit.box(architecture, "court_cross_beam", Vector3(side * 17.4, 3.98, z), Vector3(7.0, 0.15, 0.18), WOOD, false)
	# Stone path crossings over the pool are low and flush with the paving.
	for z: float in [16.4, 18.2, 20.0, 21.8, 23.6]:
		kit.chamfer_box(architecture, "pool_crossing_stone", Vector3(-5.4, 0.035, z), Vector3(1.8, 0.07, 1.1), TRIM, 0.035, false, Vector3.ZERO, false)


func _build_side_galleries() -> void:
	# Each wing is a genuine open pavilion: a textured plaster backing wall,
	# repeated timber structure, broad roof and a view back into the garden court.
	for side: float in [-1.0, 1.0]:
		var outer_x := side * 31.0
		var inner_x := side * 18.2
		kit.wall_z("gallery_outer_wall", outer_x, 5.2, 38.0, 0.0, 4.35, 0.42, WALL, true)
		kit.wall_z("gallery_outer_dado", outer_x - side * 0.22, 5.2, 38.0, 0.0, 0.95, 0.10, RED, false)
		kit.wall_z("gallery_outer_coping", outer_x, 5.2, 38.0, 4.35, 0.16, 0.58, ROOF, false)
		for z: float in [7.0, 14.0, 21.0, 28.0, 36.0]:
			kit.cylinder(architecture, "gallery_pavilion_column", Vector3(inner_x, 1.98, z), 0.18, 3.95, RED, true, Vector3.ZERO, true, 24)
			_column_foot(Vector3(inner_x, 0.0, z), 0.31)
		kit.beam_between("gallery_inner_eave", Vector3(inner_x, 4.02, 6.0), Vector3(inner_x, 4.02, 37.0), 0.22, WOOD, false, 0.24)
		for z: float in [8.0, 15.0, 22.0, 29.0, 36.0]:
			kit.box(architecture, "gallery_transverse_beam", Vector3(side * 24.6, 3.90, z), Vector3(13.0, 0.14, 0.18), WOOD, false)
		kit.gable_roof("gallery_pavilion_roof", Vector3(side * 24.6, 4.18, 21.4), 33.2, 13.5, 2.1, 0.18, ROOF, PI * 0.5)
		for z: float in [10.0, 18.0, 26.0, 34.0]:
			# Narrow timber reveals make calm wall bays for display, not a row of props.
			kit.box(architecture, "gallery_wall_pilaster", Vector3(outer_x - side * 0.27, 2.1, z), Vector3(0.12, 4.1, 0.20), WOOD, false)
		# Open balustrade toward the court, low enough to keep the building connected.
		kit.railing("gallery_open_rail", Vector3(inner_x, 0.0, 7.0), Vector3(inner_x, 0.0, 36.0), 0.86, 2.3, WOOD, 0.0, false, false)


func _build_main_hall() -> void:
	# The centre is almost twice the old hall width, with open south and north
	# ends. Continuous side walls read as lime plaster and timber, not red boxes.
	kit.wall_z("main_hall_west_wall", -21.2, -29.8, 5.3, 0.0, 8.0, 0.58, WALL, true)
	kit.wall_z("main_hall_east_wall", 21.2, -29.8, 5.3, 0.0, 8.0, 0.58, WALL, true)
	for side: float in [-1.0, 1.0]:
		kit.wall_z("main_hall_wainscot", side * 20.87, -29.5, 5.0, 0.0, 1.25, 0.10, RED, false)
		kit.wall_z("main_hall_wainscot_cap", side * 20.77, -29.5, 5.0, 1.25, 0.10, 0.16, WOOD, false)
		for z: float in [-25.0, -17.5, -10.0, -2.5, 4.5]:
			kit.box(architecture, "hall_wall_pilaster", Vector3(side * 20.62, 3.8, z), Vector3(0.16, 7.5, 0.22), WOOD, false)
	# The north wall is split around a nine-metre moon gate. The opening is the
	# view into the garden, not a blank end wall.
	kit.wall_with_openings("main_hall_rear_wall", Vector3(-21.2, 0.0, -29.5), Vector3(21.2, 0.0, -29.5),
		8.0, 0.58, WALL, [{"offset": 16.45, "width": 9.5, "bottom": 0.0, "top": 8.0}], false, "", "")
	_moon_gate(Vector3(0.0, 4.45, -29.84), 4.45)
	# South portico marks the entrance without closing the central axis.
	for x: float in [-18.0, -9.0, 0.0, 9.0, 18.0]:
		for z: float in [3.2, 5.0]:
			kit.cylinder(architecture, "hall_portico_column", Vector3(x, 3.08, z), 0.24, 6.15, RED, true, Vector3.ZERO, true, 24)
			_column_foot(Vector3(x, 0.0, z), 0.39)
	kit.beam_between("hall_south_lintel", Vector3(-21.0, 6.25, 4.1), Vector3(21.0, 6.25, 4.1), 0.34, WOOD, false, 0.44)
	# Broad roof, exposed rafters and a restrained ridge line give scale from the
	# court and from the upper viewing gallery.
	kit.hip_roof("main_hall_hip_roof", Vector3(0.0, 7.02, -12.0), 44.0, 38.5, 3.35, ROOF, 0.57)
	for z: float in [-27.0, -19.0, -11.0, -3.0, 4.0]:
		kit.box(architecture, "hall_cross_rafter", Vector3(0.0, 6.78, z), Vector3(42.0, 0.20, 0.30), WOOD, false)
	for x: float in [-17.0, -11.0, -5.0, 1.0, 7.0, 13.0, 19.0]:
		kit.beam_between("hall_purlin", Vector3(x, 6.80, -28.8), Vector3(x, 6.80, 4.4), 0.12, WOOD, false, 0.18)
	# A real upper promenade makes the room useful in section; the centre below it
	# remains visually open at normal eye height.
	kit.floor_rect("upper_viewing_bridge", Rect2(-16.5, -17.5, 33.0, 5.4), 4.25, 0.24, "oak")
	kit.railing("upper_bridge_front_rail", Vector3(-16.5, 0.0, -12.1), Vector3(16.5, 0.0, -12.1), 1.18, 1.5, WOOD, 4.25, true, false)
	kit.railing("upper_bridge_back_rail", Vector3(-16.5, 0.0, -17.4), Vector3(16.5, 0.0, -17.4), 1.18, 1.5, WOOD, 4.25, true, false)
	kit.stair("west_hall_stair", Vector3(-16.4, 0.0, -5.4), Vector3(0.0, 0.0, -1.0), 2.8, 9.2, 4.25, 16, "stone_floor_dark", true, WOOD)
	kit.stair("east_hall_stair", Vector3(16.4, 0.0, -5.4), Vector3(0.0, 0.0, -1.0), 2.8, 9.2, 4.25, 16, "stone_floor_dark", true, WOOD)
	# Timber ceiling grid is concentrated over the side galleries, leaving a clear
	# band of roof volume over the axial view.
	for side: float in [-1.0, 1.0]:
		for z: float in [-24.0, -16.0, -8.0, 0.0]:
			kit.box(architecture, "hall_side_ceiling_beam", Vector3(side * 13.0, 6.45, z), Vector3(13.0, 0.14, 0.18), WOOD, false)


func _build_rear_garden() -> void:
	# The garden has no far wall. A stone path, a second reflecting pool and a
	# quiet tea pavilion give the route a destination while preserving depth.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("rear_garden_low_edge", side * 20.0, -58.5, -30.0, 0.0, 1.05, 0.32, STONE, true)
		kit.box(architecture, "rear_garden_edge_cap", Vector3(side * 20.0, 1.08, -44.0), Vector3(0.48, 0.10, 28.0), TRIM, false)
	kit.floor_rect("rear_garden_pool", Rect2(6.0, -53.6, 7.2, 12.0), 0.028, 0.06, "water", false)
	kit.box(architecture, "garden_pool_west_edge", Vector3(5.9, 0.10, -47.6), Vector3(0.25, 0.20, 12.3), STONE, false)
	kit.box(architecture, "garden_pool_east_edge", Vector3(13.3, 0.10, -47.6), Vector3(0.25, 0.20, 12.3), STONE, false)
	for x: float in [-3.6, -1.2, 1.2, 3.6]:
		kit.chamfer_box(architecture, "garden_stepping_stone", Vector3(x, 0.055, -46.6 + absf(x) * 0.18), Vector3(1.8, 0.11, 1.1), TRIM, 0.045, false, Vector3.ZERO, false)
	# Small open tea pavilion, set off the direct route so it frames the garden.
	for x: float in [-7.0, 7.0]:
		for z: float in [-54.0, -40.5]:
			kit.cylinder(architecture, "garden_pavilion_column", Vector3(x, 1.72, z), 0.18, 3.45, WOOD, true, Vector3.ZERO, true, 20)
			_column_foot(Vector3(x, 0.0, z), 0.30)
	kit.beam_between("garden_pavilion_front", Vector3(-7.3, 3.48, -54.0), Vector3(7.3, 3.48, -54.0), 0.18, WOOD, false, 0.24)
	kit.beam_between("garden_pavilion_back", Vector3(-7.3, 3.48, -40.5), Vector3(7.3, 3.48, -40.5), 0.18, WOOD, false, 0.24)
	kit.hip_roof("garden_pavilion_roof", Vector3(0.0, 3.58, -47.25), 16.0, 15.0, 1.75, ROOF, 0.48)
	kit.box(architecture, "tea_table_top", Vector3(0.0, 0.82, -47.2), Vector3(2.6, 0.14, 1.2), WOOD, false)
	for x: float in [-0.95, 0.95]:
		kit.box(architecture, "tea_table_leg", Vector3(x, 0.42, -47.2), Vector3(0.16, 0.72, 0.94), WOOD, false)


func _build_scenic_planting() -> void:
	# A few mature trees frame the entry and pool edges while leaving the centre
	# of the axis deliberately uncluttered.
	kit.tree("forecourt_pine_west", Vector3(-19.2, 0.0, 62.0), 8.2, 3.2, 240, "leaf_card_dark", "leaf_card", "tree_bark", 7)
	kit.tree("forecourt_pine_east", Vector3(19.2, 0.0, 62.0), 8.2, 3.2, 240, "leaf_card", "leaf_card_light", "tree_bark", 11)
	kit.tree("court_tree_west", Vector3(-20.4, 0.0, 13.0), 7.1, 2.8, 210, "leaf_card_dark", "leaf_card", "tree_bark", 23)
	kit.tree("court_tree_east", Vector3(20.4, 0.0, 30.0), 7.1, 2.8, 210, "leaf_card", "leaf_card_light", "tree_bark", 29)
	kit.tree("garden_pine_west", Vector3(-19.0, 0.0, -51.0), 7.8, 3.0, 220, "leaf_card_dark", "leaf_card", "tree_bark", 31)
	kit.tree("garden_pine_east", Vector3(19.0, 0.0, -36.0), 7.2, 2.7, 210, "leaf_card", "leaf_card_light", "tree_bark", 41)
	# Simple stone seats are concentrated at the pool and gallery pauses.
	for point: Vector3 in [Vector3(-8.8, 0.0, 17.8), Vector3(-8.8, 0.0, 22.2), Vector3(14.5, 0.0, -42.0), Vector3(-14.5, 0.0, -42.0)]:
		kit.box(architecture, "rest_bench_seat", point + Vector3(0.0, 0.48, 0.0), Vector3(2.2, 0.12, 0.54), WOOD, false)
		for side: float in [-1.0, 1.0]:
			kit.box(architecture, "rest_bench_leg", point + Vector3(side * 0.80, 0.23, 0.0), Vector3(0.18, 0.46, 0.46), DARK_STONE, false)


func _column_foot(base: Vector3, width: float) -> void:
	kit.chamfer_box(architecture, "column_stone_foot", base + Vector3(0.0, 0.075, 0.0),
		Vector3(width * 2.0, 0.15, width * 2.0), STONE, 0.025, false, Vector3.ZERO, false)
	kit.detail_cylinder(architecture, "column_shoe", base + Vector3(0.0, 0.22, 0.0), width * 0.82, width * 0.88, 0.13, DARK_STONE, Vector3.ZERO, false, 20)
	kit.chamfer_box(architecture, "column_stone_collar", base + Vector3(0.0, 0.34, 0.0),
		Vector3(width * 1.7, 0.07, width * 1.7), TRIM, 0.012, false, Vector3.ZERO, false)


func _moon_gate(center: Vector3, radius: float) -> void:
	var ring := MeshInstance3D.new()
	ring.name = "stone_moon_gate"
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius
	mesh.outer_radius = radius + 0.30
	mesh.rings = 64
	mesh.ring_segments = 12
	ring.mesh = mesh
	ring.material_override = kit.detail_material(TRIM)
	ring.position = center
	ring.rotation.x = PI * 0.5
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	architecture.add_child(ring)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "moon_gate_pier", Vector3(side * radius, 2.0, -29.83),
			Vector3(0.38, 4.0, 0.40), STONE, 0.035, false, Vector3.ZERO, false)
		kit.chamfer_box(architecture, "moon_gate_pier_foot", Vector3(side * radius, 0.14, -29.83),
			Vector3(0.68, 0.28, 0.66), DARK_STONE, 0.04, false, Vector3.ZERO, false)


func _build_lighting() -> void:
	add_spot("gate_wash_west", Vector3(-10.5, 7.2, 35.0), Vector3(-8.0, 1.0, 37.0), 2.2, 16.0, 50.0, Color(1.0, 0.82, 0.62), false, false)
	add_spot("gate_wash_east", Vector3(10.5, 7.2, 35.0), Vector3(8.0, 1.0, 37.0), 2.2, 16.0, 50.0, Color(1.0, 0.82, 0.62), false, false)
	for z: float in [-25.0, -17.0, -9.0, -1.0]:
		for side: float in [-1.0, 1.0]:
			add_spot("hall_art_wash", Vector3(side * 14.0, 6.0, z), Vector3(side * 11.7, 1.0, z), 1.35, 10.0, 48.0, Color(1.0, 0.87, 0.70), false, true)
	for z: float in [-50.0, -43.0, -36.0]:
		for side: float in [-1.0, 1.0]:
			add_omni("garden_paper_lantern", Vector3(side * 11.5, 3.2, z), 0.42, 7.2, Color(1.0, 0.66, 0.36), false)
	# Soft reflected fill keeps the shaded galleries legible without a grid of
	# point lights or hard specular hotspots.
	for x: float in [-25.0, 25.0]:
		for z: float in [10.0, 23.0, 34.0]:
			add_omni("gallery_bounce", Vector3(x, 3.6, z), 0.46, 8.5, Color(1.0, 0.83, 0.64), false)


