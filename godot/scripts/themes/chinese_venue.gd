extends "res://scripts/venue_base.gd"
## 中华传统 · 山水庭院
##
## Axial sequence: mountain gate -> paved courtyard -> covered corridors ->
## raised timber main hall -> upper viewing loft -> moon-gate rear garden.
## Structure is specific to this venue: a walled courtyard complex, not the
## museum's stair-and-wings plan.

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

# Gate 7 art-pass caches. Procedural ink-wash paintings are generated once and
# reused by every 挂轴 in the venue; materials stay theme-local so the frozen
# material library is never touched.
var _ink_texture_cache: Dictionary = {}
var _ink_material_cache: Dictionary = {}
var _paper_material_cache: Dictionary = {}


func _init() -> void:
	venue_id = "chinese"


func _build_theme() -> void:
	_build_ground()
	_build_approach_court()
	_build_perimeter()
	_build_gatehouse()
	_build_corridors()
	_build_main_hall()
	_build_upper_loft()
	_build_rear_garden()
	_build_paths_and_borders()
	_build_cultural_details()


func _build_ground() -> void:
	kit.floor_rect("approach_plaza", Rect2(-9.0, 15.5, 18.0, 6.0), 0.0, 0.35, STONE)
	kit.floor_rect("gatehouse_floor", Rect2(-6.6, 13.0, 13.2, 2.5), 0.0, 0.35, STONE)
	kit.floor_rect("courtyard_floor", Rect2(-8.75, 4.0, 17.5, 9.0), 0.0, 0.35, STONE)
	# Corridor floors use a mid-dark stone so the warm corridor lights read as
	# pools instead of blowing the pale limestone out into a white void.
	kit.floor_rect("west_corridor_floor", Rect2(-13.0, 4.0, 4.25, 9.0), 0.0, 0.35, "stone_floor_dark")
	kit.floor_rect("east_corridor_floor", Rect2(8.75, 4.0, 4.25, 9.0), 0.0, 0.35, "stone_floor_dark")
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "corridor_runner", Vector3(side * 10.85, 0.018, 8.5), Vector3(1.35, 0.035, 8.7), "stone_floor", false)
		kit.box(architecture, "corridor_runner_edge", Vector3(side * 10.85, 0.02, 4.2), Vector3(1.55, 0.04, 0.12), "stone_dark", false)
	kit.floor_rect("main_hall_floor", Rect2(-13.0, -7.0, 26.0, 11.0), 0.0, 0.35, "stone_floor")
	kit.floor_rect("rear_garden_floor", Rect2(-11.0, -14.5, 22.0, 7.5), 0.0, 0.35, STONE)
	# A low stone platform makes the main hall read as a raised hall, while the
	# walking surface stays flat enough for the CharacterBody capsule.
	kit.box(architecture, "main_hall_platform", Vector3(0.0, 0.075, -1.5), Vector3(25.0, 0.15, 10.0), "stone_limestone", false)
	kit.box(architecture, "main_hall_platform_edge", Vector3(0.0, 0.16, 3.55), Vector3(25.4, 0.18, 0.28), "stone_dark", false)


func _build_approach_court() -> void:
	# Walled forecourt outside the gate: two side walls, a spirit screen
	# (照壁) closing the axis and planted trees break up the empty sky.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("approach_side_wall", side * 9.4, 15.6, 21.6, 0.0, 2.7, 0.4, WALL_RED, true)
		kit.wall_z("approach_side_cap", side * 9.4, 15.6, 21.6, 2.7, 0.14, 0.56, ROOF, false)
		kit.wall_z("approach_side_plinth", side * 9.22, 15.6, 21.6, 0.0, 0.42, 0.5, "stone_dark", false)
		# The west lattice was removed so the chapter board can hang on the
		# clear stretch of wall beside the entrance.
		if side > 0.0:
			_lattice_panel(Vector3(side * 9.2, 1.55, 18.2), 2.2, 1.2, -90.0, TIMBER)
	kit.wall_x("approach_rear_wall", 21.7, -9.6, 9.6, 0.0, 2.7, 0.4, WALL_RED, true)
	kit.wall_x("approach_rear_cap", 21.7, -9.6, 9.6, 2.7, 0.14, 0.56, ROOF, false)
	# 照壁 screen in front of the rear wall.
	kit.box(architecture, "spirit_wall_base", Vector3(0.0, 0.22, 21.3), Vector3(7.4, 0.44, 0.5), "stone_dark", true)
	kit.box(architecture, "spirit_wall_body", Vector3(0.0, 1.55, 21.3), Vector3(7.0, 2.2, 0.42), WALL_RED, true)
	kit.box(architecture, "spirit_wall_cap", Vector3(0.0, 2.72, 21.3), Vector3(7.6, 0.22, 0.72), ROOF, false)
	kit.box(architecture, "spirit_wall_frame", Vector3(0.0, 1.5, 21.06), Vector3(3.4, 1.5, 0.06), "plaster_warm", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "spirit_wall_frame_edge", Vector3(side * 1.76, 1.5, 21.03), Vector3(0.12, 1.62, 0.08), "stone_dark", false)
		kit.box(architecture, "spirit_wall_corner", Vector3(side * 2.9, 2.32, 21.06), Vector3(0.5, 0.24, 0.1), "stone_dark", false)
	kit.box(architecture, "spirit_wall_frame_top", Vector3(0.0, 2.30, 21.03), Vector3(3.6, 0.12, 0.08), "stone_dark", false)
	kit.cylinder(architecture, "spirit_wall_medallion_ring", Vector3(0.0, 1.5, 21.0), 0.62, 0.05, "stone_dark", false, Vector3(PI * 0.5, 0.0, 0.0), false, 32)
	kit.cylinder(architecture, "spirit_wall_medallion", Vector3(0.0, 1.5, 20.96), 0.52, 0.05, "jade_tile", false, Vector3(PI * 0.5, 0.0, 0.0), false, 32)
	kit.box(architecture, "spirit_wall_ridge", Vector3(0.0, 2.86, 21.3), Vector3(7.8, 0.1, 0.2), "stone_dark", false)
	kit.tree("approach_tree_west", Vector3(-10.6, 0.0, 18.4), 5.6, 2.1, 280, "leaf_card_dark", "leaf_card", "tree_bark", 63)
	kit.tree("approach_tree_east", Vector3(10.6, 0.0, 18.4), 5.6, 2.1, 280, "leaf_card", "leaf_card_light", "tree_bark", 64)
	kit.tree("approach_tree_rear", Vector3(-10.4, 0.0, 21.0), 4.6, 1.7, 220, "leaf_card", "leaf_card_light", "tree_bark", 65)
	# Paved approach with a central processional band. 6 mm proud like every
	# other paving joint; a 40 mm slab read as a loose stone plate on the bricks.
	for z: float in [16.2, 17.4, 18.6, 19.8, 21.0]:
		kit.detail_box(architecture, "approach_band", Vector3(0.0, 0.003, z),
			Vector3(1.6, 0.006, 0.24), "stone_limestone", Vector3.ZERO, false, false)


func _build_perimeter() -> void:
	# Outer compound wall; the gatehouse interrupts the south side.
	kit.wall_z("west_compound_wall", -15.0, -15.0, 15.0, 0.0, 3.3, 0.5, WALL_RED, true)
	kit.wall_z("east_compound_wall", 15.0, -15.0, 15.0, 0.0, 3.3, 0.5, WALL_RED, true)
	kit.wall_x("rear_compound_wall", -15.0, -15.0, 15.0, 0.0, 3.3, 0.5, WALL_RED, true)
	kit.wall_x("front_wall_west", 15.0, -15.0, -6.5, 0.0, 3.0, 0.5, WALL_RED, true)
	kit.wall_x("front_wall_east", 15.0, 6.5, 15.0, 0.0, 3.0, 0.5, WALL_RED, true)
	# Dark plinth course and a continuous tile cap close the wall silhouette.
	for side: float in [-1.0, 1.0]:
		kit.wall_z("compound_plinth", side * 14.82, -15.0, 15.0, 0.0, 0.48, 0.58, "stone_dark", false)
		kit.wall_z("compound_wall_cap", side * 15.0, -15.0, 15.0, 3.30, 0.16, 0.70, ROOF, false)
	kit.wall_x("rear_wall_cap", -15.0, -15.0, 15.0, 3.30, 0.16, 0.70, ROOF, false)
	kit.wall_x("front_wall_cap_west", 15.0, -15.0, -6.5, 3.00, 0.14, 0.70, ROOF, false)
	kit.wall_x("front_wall_cap_east", 15.0, 6.5, 15.0, 3.00, 0.14, 0.70, ROOF, false)


func _build_gatehouse() -> void:
	# Two solid side chambers leave a 3.6 m passage; deep eaves frame the view
	# into the courtyard before it is revealed.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "gate_side_chamber", Vector3(side * 4.25, 2.1, 14.0), Vector3(4.6, 4.2, 2.4), WALL_RED, true)
		kit.box(architecture, "gate_chamber_base", Vector3(side * 4.25, 0.22, 14.0), Vector3(4.8, 0.44, 2.6), "stone_dark", false)
		kit.box(architecture, "gate_side_beam", Vector3(side * 4.25, 4.05, 14.0), Vector3(4.8, 0.22, 2.5), TIMBER, false)
		for z: float in [13.0, 15.0]:
			kit.cylinder(architecture, "gate_column", Vector3(side * 1.9, 1.9, z), 0.18, 3.8, RED, false)
		# 石鼓柱础: layered plinth, drum and collar under every gate column.
		_column_base(Vector3(side * 1.9, 0.0, 13.0), 0.20)
		_column_base(Vector3(side * 1.9, 0.0, 15.0), 0.20)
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
	kit.hip_roof("gate_roof", Vector3(0.0, 4.25, 14.0), 12.4, 4.9, 1.55, ROOF, 0.45, 0.0)
	kit.box(architecture, "gate_roof_ridge", Vector3(0.0, 5.82, 14.0), Vector3(5.6, 0.18, 0.2), TIMBER, false)
	# Gate 9 note: roof_ridge_01 was A/B-tested on this ridge. Shared-library
	# slate/sandstone beds read as a pale carved band at 4 m viewing distance in
	# the gate view, so the gate keeps its Gate 8 timber ridge; the authored
	# ridge is used on the far main-hall ridge instead (see _build_main_hall).
	_hip_ridges(Vector3(0.0, 4.25, 14.0), 12.4, 4.9, 1.55, 0.45, 0.0, TIMBER)
	# Rafter ends under the deep south eave: the dark overhang finally has a
	# woven timber underside instead of a plain shadow slab.
	_eave_rafters(Vector3(0.0, 4.14, 16.16), 11.4, 0.0, 32)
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
		# Round 漏窗 with ice-crack bars and a dim paper glow inside: the gate
		# facade reads as a built wall with lit rooms behind it.
		_round_lattice_window(Vector3(side * 4.25, 2.42, 15.32), 0.5, 0.0)
	# Gate side-chamber eave boards close the transition into the gate roof.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "gate_side_eave", Vector3(side * 4.25, 4.06, 15.18), Vector3(4.9, 0.22, 0.34), TIMBER, false)
		kit.box(architecture, "gate_side_eave_tile", Vector3(side * 4.25, 4.18, 15.18), Vector3(5.05, 0.10, 0.46), ROOF, false)


func _build_corridors() -> void:
	for side: float in [-1.0, 1.0]:
		var x_outer := side * 13.0
		var x_inner := side * 8.75
		# The outer wall is now full height: it carries the wall exhibits and
		# closes the former open-sky gap above the corridor.
		kit.wall_z("corridor_back_wall", x_outer - side * 0.12, 4.0, 13.0, 0.0, 3.2, 0.3, WALL_RED, true)
		kit.wall_z("corridor_back_plinth", x_outer - side * 0.28, 4.0, 13.0, 0.0, 0.38, 0.12, "stone_dark", false)
		kit.wall_z("corridor_back_cap", x_outer - side * 0.12, 4.0, 13.0, 3.2, 0.14, 0.44, ROOF, false)
		# Dark timber studs visually divide the long red wall into bays.
		for z: float in [4.35, 6.9, 9.55, 12.85]:
			kit.box(architecture, "corridor_wall_stud", Vector3(x_outer - side * 0.30, 1.75, z), Vector3(0.12, 3.1, 0.18), TIMBER, false)
		for z: float in [5.0, 7.65, 10.3, 12.95]:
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
		for z: float in [5.25, 12.0]:
			# Gate 8 S3: seat the lattice screen on the wall face instead of
			# floating it 5 cm into the walk.
			_lattice_panel(Vector3(x_outer - side * 0.30, 2.55, z), 1.5, 1.1, -90.0 if side > 0.0 else 90.0, TIMBER)
		# Hanging lattice fascia (挂落) under the corridor beam and a carved
		# inscription band on the outer wall give the long walk its rhythm.
		for z: float in [5.6, 7.4, 9.2, 11.0]:
			kit.box(architecture, "corridor_fascia", Vector3(side * 8.75, 2.92, z), Vector3(0.08, 0.34, 1.5), TIMBER, false)
			for bar in range(4):
				kit.box(architecture, "corridor_fascia_bar", Vector3(side * 8.75, 2.80, z - 0.6 + float(bar) * 0.4), Vector3(0.06, 0.22, 0.06), "dark_timber", false)
		# Tiled lean-to roof; ridge along the corridor length.
		kit.gable_roof("corridor_roof", Vector3(side * 11.0, 3.40, 8.6), 9.2, 4.8, 1.18, 0.17, ROOF, PI * 0.5)
		# Timber bench facing the courtyard.
		_bench(Vector3(side * 10.85, 0.0, 8.6), 90.0 if side < 0.0 else -90.0, RED, "stone_limestone")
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
		kit.wall_x("corridor_south_end_wall", end_z, x_low, x_high, 0.0, 3.2, 0.36, WALL_RED, true)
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
		for window_x: float in [side * 9.70, side * 11.90]:
			var lattice := _lattice_panel(Vector3(window_x, 1.75, 12.757), 1.4, 1.9, 180.0, TIMBER)
			# Gate 9 hero: the two inner corridor-end paper lattice windows become
			# the authored lattice_panel_01 (1.5 x 1.96 x 0.16, sill pivot). The
			# timber kick plates stay procedural; the legacy screen is hidden.
			if is_equal_approx(absf(window_x), 9.70):
				var lattice_hero := _spawn_hero("lattice_panel_01",
					Vector3(window_x, 0.80, 12.78), 180.0,
					Vector3(1.4 / 1.5, 1.9 / 1.96, 1.0), {"name": "hero_corridor_lattice"})
				if lattice_hero != null and lattice != null:
					lattice.visible = false
		# A sconce and a soft local fill make the termination read as a lit
		# corridor end instead of a black shutter.
		kit.light_fixture(theme_props, "corridor_end_sconce",
			Vector3(side * 10.85, 2.55, 12.775), "sconce", "dark_timber", "lens_warm", 180.0, 1.0)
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
	kit.wall_with_openings(
		"hall_rear_wall", Vector3(-13.0, 0.0, -7.0), Vector3(13.0, 0.0, -7.0),
		7.4, 0.5, PLASTER, [{"offset": 11.7, "width": 2.6, "bottom": 0.0, "top": 3.2}]
	)
	# Portico columns.
	for x: float in [-9.2, -3.5, 3.5, 9.2]:
		kit.cylinder(architecture, "hall_portico_column", Vector3(x, 3.1, 4.55), 0.24, 6.2, RED, true)
		_column_base(Vector3(x, 0.0, 4.55), 0.25)
		kit.box(architecture, "hall_portico_cap", Vector3(x, 6.16, 4.55), Vector3(0.62, 0.22, 0.62), TIMBER, false)
	# 斗拱 bracket sets under the portico lintel: one MultiMesh batch per part.
	var portico_bracket_points: Array[Vector3] = []
	for x: float in [-11.5, -6.3, -3.5, 0.0, 3.5, 6.3, 11.5]:
		portico_bracket_points.append(Vector3(x, 6.30, 4.55))
	_bracket_batch(portico_bracket_points, 0.0)
	# Lattice infill flanking the great opening, visible from the courtyard.
	for side: float in [-1.0, 1.0]:
		_lattice_panel(Vector3(side * 8.7, 2.7, 4.28), 3.4, 3.2, 0.0, TIMBER)
	# Deep eave board and hanging front lanterns.
	kit.box(architecture, "front_eave_board", Vector3(0.0, 7.28, 4.95), Vector3(28.0, 0.34, 0.3), TIMBER, false)
	kit.box(architecture, "front_eave_shadow", Vector3(0.0, 7.08, 4.72), Vector3(27.0, 0.12, 0.5), ROOF, false)
	_eave_rafters(Vector3(0.0, 7.14, 5.34), 26.0, 0.0, 52)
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
	# Interior columns frame the central bay and carry the loft.
	for side: float in [-1.0, 1.0]:
		for z: float in [1.5, -1.0, -3.5]:
			kit.cylinder(architecture, "hall_inner_column", Vector3(side * 7.4, 3.55, z), 0.22, 7.1, RED, true)
			_column_base(Vector3(side * 7.4, 0.0, z), 0.225)
			_bracket_batch([Vector3(side * 7.4, 6.92, z)], 0.0)
	# Exposed timber ceiling and transverse beams.
	kit.ceiling_rect("hall_ceiling", Rect2(-13.0, -7.0, 26.0, 11.0), 7.18, 0.18, "ceiling")
	for z: float in [-5.5, -3.0, -0.5, 2.0]:
		kit.box(architecture, "hall_roof_beam", Vector3(0.0, 7.0, z), Vector3(26.2, 0.24, 0.3), TIMBER, false)
	for x: float in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		kit.box(architecture, "hall_purlin", Vector3(x, 7.08, -1.5), Vector3(0.18, 0.16, 11.2), TIMBER, false)
	# Main hipped roof with deep eaves.
	kit.hip_roof("main_roof", Vector3(0.0, 7.45, -1.5), 29.0, 14.5, 3.05, ROOF, 0.48, 0.0)
	var main_ridge: MeshInstance3D = kit.box(architecture, "main_roof_ridge", Vector3(0.0, 10.45, -1.5), Vector3(14.2, 0.24, 0.3), TIMBER, false)
	# Gate 9 hero: authored main ridge over the hall (14.2 m, segment pivot).
	var main_ridge_hero := _spawn_hero("roof_ridge_01", Vector3(-7.1, 10.44, -1.5), 0.0,
		Vector3(14.2 / 2.03, 1.0, 1.0), {"name": "hero_main_ridge"})
	if main_ridge_hero != null:
		main_ridge.visible = false
	_hip_ridges(Vector3(0.0, 7.45, -1.5), 29.0, 14.5, 3.05, 0.48, 0.0, TIMBER)
	for x: float in [-12.0, -7.0, 0.0, 7.0, 12.0]:
		kit.box(architecture, "main_roof_ornament", Vector3(x, 10.5, -1.5), Vector3(0.28, 0.55, 0.28), BRONZE, false)
	# Moon gate ring at the rear opening.
	var moon := MeshInstance3D.new()
	moon.name = "moon_gate_ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.30
	torus.outer_radius = 1.52
	torus.rings = 48
	torus.ring_segments = 10
	moon.mesh = torus
	moon.material_override = materials["stone_limestone"]
	moon.position = Vector3(0.0, 1.65, -6.72)
	moon.rotation.x = PI * 0.5
	architecture.add_child(moon)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "moon_gate_jamb", Vector3(side * 1.55, 1.60, -6.70), Vector3(0.30, 3.2, 0.30), "stone_limestone", true)
	kit.box(architecture, "moon_gate_head", Vector3(0.0, 3.20, -6.70), Vector3(3.4, 0.25, 0.30), "stone_limestone", false)
	kit.box(architecture, "moon_gate_threshold", Vector3(0.0, 0.08, -6.70), Vector3(3.2, 0.16, 0.55), "stone_limestone", false)
	# Gate 10 hero: the authored moon gate replaces the procedural stone surround
	# (ring + jambs + head + threshold) inside the existing 2.6 x 3.2 rear-wall
	# opening. moon_gate_01 is a 2.6 x 2.8 wall body carrying a raised 1.6 m
	# circular aperture (hole bottom 0.5 m) plus a 0.1 m tile cap; a uniform
	# 3.2/2.9 scale fills the opening exactly and keeps the aperture circular.
	# The wall pieces and the 67-shape collision layout are untouched, and the
	# hero spawns without collision like the other Gate 9/10 additions, so the
	# hall-to-garden route stays walkable. A failed spawn keeps the procedural
	# surround visible for the Gate 8 fallback look.
	var moon_hero := _spawn_hero("moon_gate_01", Vector3(0.0, 0.0, -7.0), 0.0,
		Vector3.ONE * (3.2 / 2.9), {"name": "hero_moon_gate"})
	if moon_hero != null:
		_hide_legacy(["moon_gate_ring", "moon_gate_jamb", "moon_gate_head", "moon_gate_threshold"])

	# Lattice screens on the interior side walls.
	for side: float in [-1.0, 1.0]:
		for z: float in [-4.9, 1.5]:
			_lattice_panel(Vector3(side * 12.58, 2.55, z), 2.0, 2.4, 90.0 if side < 0.0 else -90.0, TIMBER)
	# Timber architrave across the rear wall at loft level: it hides the strip
	# of shadowed plaster that used to read as a blue band behind the railing.
	kit.box(architecture, "rear_architrave", Vector3(0.0, 3.44, -6.70), Vector3(25.0, 0.42, 0.2), TIMBER, false)
	kit.box(architecture, "rear_architrave_trim", Vector3(0.0, 3.22, -6.62), Vector3(25.0, 0.06, 0.12), "brass_dark", false)
	kit.box(architecture, "rear_architrave_cap", Vector3(0.0, 3.68, -6.66), Vector3(25.0, 0.08, 0.26), "dark_timber", false)
	# A low altar table beneath the rear moon gate.
	kit.box(architecture, "altar_table", Vector3(0.0, 0.42, -4.7), Vector3(3.4, 0.84, 1.2), TIMBER, false)
	kit.box(architecture, "altar_top", Vector3(0.0, 0.88, -4.7), Vector3(3.8, 0.08, 1.4), "stone_dark", false)


func _build_upper_loft() -> void:
	# Timber loft across the rear bay, reached by the east stair. A proper
	# coffered soffit hides the bare slab underside that used to read as a
	# blue band above the moon gate.
	kit.floor_rect("upper_loft_floor", Rect2(-11.5, -6.8, 23.0, 3.8), 3.8, 0.28, "oak")
	kit.ceiling_rect("loft_soffit", Rect2(-11.4, -6.75, 22.8, 3.7), 3.60, 0.05, "ceiling")
	for x: float in [-9.6, -7.2, -4.8, -2.4, 0.0, 2.4, 4.8, 7.2, 9.6]:
		kit.box(architecture, "loft_soffit_beam", Vector3(x, 3.58, -4.9), Vector3(0.16, 0.18, 3.7), TIMBER, false)
	for z: float in [-6.4, -5.4, -4.4, -3.4]:
		kit.box(architecture, "loft_soffit_joist", Vector3(0.0, 3.58, z), Vector3(22.8, 0.14, 0.14), "dark_timber", false)
	add_omni("under_loft_fill", Vector3(0.0, 2.9, -5.0), 3.4, 10.0, Color(1.0, 0.84, 0.62), false)
	# Loft fascia and front railing.
	kit.box(architecture, "loft_fascia", Vector3(0.0, 3.55, -3.0), Vector3(23.0, 0.5, 0.26), RED, false)
	_wood_railing("loft_rail_west", Vector3(-11.4, 3.8, -3.05), Vector3(8.55, 3.8, -3.05), 1.05, true)
	_wood_railing("loft_rail_east", Vector3(11.0, 3.8, -3.05), Vector3(11.4, 3.8, -3.05), 1.05, true)
	# Side rails to guard the loft edges.
	for side: float in [-1.0, 1.0]:
		_wood_railing("loft_side_rail", Vector3(side * 11.4, 3.8, -6.7), Vector3(side * 11.4, 3.8, -3.0), 1.0, true)
	# Stair, landing and balustrade.
	kit.stair("loft_stair", Vector3(10.0, 0.02, 2.3), Vector3(0.0, 0.0, -1.0), 2.1, 5.3, 3.8, 21, TIMBER, true, "walnut")
	_wood_railing("stair_top_rail", Vector3(8.9, 3.8, -2.85), Vector3(8.9, 3.8, -3.4), 1.0, true)
	# Loft benches and a reading table.
	_bench(Vector3(-5.5, 3.8, -5.5), 0.0, RED, "stone_limestone")
	_bench(Vector3(5.5, 3.8, -5.5), 180.0, RED, "stone_limestone")
	kit.box(architecture, "loft_table", Vector3(0.0, 4.2, -5.2), Vector3(2.2, 0.08, 1.0), TIMBER, false)
	for x: float in [-0.9, 0.9]:
		kit.box(architecture, "loft_table_leg", Vector3(x, 4.0, -5.2), Vector3(0.12, 0.4, 0.8), TIMBER, false)


func _build_rear_garden() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261115
	# Low garden walls and a small pavilion behind the moon gate.
	kit.wall_z("garden_west_wall", -11.0, -14.5, -7.0, 0.0, 2.3, 0.4, WALL_RED, true)
	kit.wall_z("garden_east_wall", 11.0, -14.5, -7.0, 0.0, 2.3, 0.4, WALL_RED, true)
	kit.wall_x("garden_rear_wall", -14.5, -11.0, 11.0, 0.0, 2.3, 0.4, WALL_RED, true)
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


func _build_paths_and_borders() -> void:
	# 方砖收边: inset stone borders divide the large paving fields into a real
	# courtyard grid instead of one blown-up texture tile. `top_y` is the paving
	# surface (0.0); passing the 0.35 m slab thickness lifted every border frame
	# 35 cm into the air, where it read as a set of floating stone plates.
	kit.floor_inset(architecture, "courtyard_inset", Rect2(-8.4, 4.3, 16.8, 8.4), 0.0, 0.30, 0.014, "stone_dark")
	kit.floor_inset(architecture, "hall_floor_inset", Rect2(-12.5, -6.5, 25.0, 10.0), 0.0, 0.30, 0.014, "stone_trim")
	kit.floor_inset(architecture, "approach_inset", Rect2(-8.6, 15.8, 17.2, 5.4), 0.0, 0.28, 0.012, "stone_dark")
	kit.floor_inset(architecture, "garden_floor_inset", Rect2(-10.6, -14.1, 21.2, 6.6), 0.0, 0.28, 0.012, "stone_dark")
	# 金砖 joint bands across the hall floor.
	for row in range(2):
		var band_z := -3.9 + float(row) * 5.0
		kit.chamfer_beam_between(architecture, "hall_floor_band", Vector3(-12.4, 0.004, band_z),
			Vector3(12.4, 0.004, band_z), 0.10, 0.008, "stone_dark", 0.003, false)
	for column in range(3):
		var band_x := -8.4 + float(column) * 8.4
		kit.chamfer_beam_between(architecture, "hall_floor_band", Vector3(band_x, 0.004, -6.4),
			Vector3(band_x, 0.004, 3.4), 0.10, 0.008, "stone_dark", 0.003, false)
	# Central stone path and dark border bands.
	kit.box(architecture, "central_path", Vector3(0.0, 0.06, 8.5), Vector3(3.4, 0.12, 9.0), "stone_limestone", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "path_border", Vector3(side * 1.9, 0.08, 8.5), Vector3(0.2, 0.16, 9.0), "stone_dark", false)
		kit.box(architecture, "path_border", Vector3(side * 1.9, 0.08, 1.0), Vector3(0.2, 0.16, 6.0), "stone_dark", false)
	# Steps up to the hall portico; the platform is a decorative low step.
	kit.box(architecture, "hall_threshold_step", Vector3(0.0, 0.12, 3.92), Vector3(8.2, 0.24, 0.7), "stone_limestone", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "threshold_side", Vector3(side * 4.2, 0.12, 3.92), Vector3(0.8, 0.24, 0.9), "stone_dark", false)


func _build_lighting() -> void:
	# Daylight is the key; warm lanterns and exhibit accents layer on top.
	add_omni("gate_fill", Vector3(0.0, 3.4, 14.0), 3.4, 12.0, Color(1.0, 0.82, 0.58), true)
	# Gate 9 final lighting pass: soft bounce for the approach court / eave
	# undersides. Shadowless and low energy; the courtyard was reading as a
	# black band under the gate roof in the close-up views.
	add_omni("approach_bounce", Vector3(0.0, 3.6, 17.6), 1.5, 11.0, Color(1.0, 0.87, 0.70), false)
	add_omni("gate_eave_fill", Vector3(0.0, 3.5, 14.6), 0.7, 5.5, Color(1.0, 0.86, 0.68), false)
	add_omni("courtyard_fill", Vector3(0.0, 3.8, 8.6), 3.9, 16.0, Color(1.0, 0.89, 0.72), true)
	add_omni("hall_fill", Vector3(0.0, 4.6, -1.0), 7.0, 21.0, Color(1.0, 0.82, 0.60), true)
	add_omni("hall_fill_south", Vector3(0.0, 5.9, 1.8), 4.2, 14.0, Color(1.0, 0.84, 0.62), false)
	add_omni("loft_fill", Vector3(0.0, 6.3, -5.1), 3.8, 13.0, Color(1.0, 0.82, 0.58), true)
	add_omni("garden_fill", Vector3(0.0, 3.4, -10.2), 4.6, 14.0, Color(1.0, 0.90, 0.74), true)
	for side: float in [-1.0, 1.0]:
		add_omni("corridor_fill", Vector3(side * 10.8, 2.75, 6.5), 1.25, 6.5, Color(1.0, 0.86, 0.68), false)
		add_omni("corridor_fill", Vector3(side * 10.8, 2.75, 10.7), 1.25, 6.5, Color(1.0, 0.86, 0.68), false)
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
		Vector3(-1.30, 3.85, 14.20), Vector3(1.30, 3.85, 14.20),
		Vector3(-10.8, 2.78, 6.5), Vector3(10.8, 2.78, 6.5),
		Vector3(-10.8, 2.78, 10.7), Vector3(10.8, 2.78, 10.7),
		Vector3(-3.2, 2.65, -8.5), Vector3(3.2, 2.65, -8.5),
		Vector3(0.0, 2.95, -11.2),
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
		Vector3(-1.30, 3.85, 14.20), Vector3(1.30, 3.85, 14.20),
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
	# Wall sconces under the corridor art wash: the light pools finally have a
	# visible bracket lamp above them.
	for side: float in [-1.0, 1.0]:
		for z: float in [8.7]:
			kit.light_fixture(theme_props, "corridor_sconce",
				Vector3(side * 12.72, 2.62, z), "sconce", "dark_timber", "lens_warm",
				90.0 if side < 0.0 else -90.0, 1.15)
	# Eave wash: a warm grazing light behind the eave lanterns gives the front
	# facade its upper-layer detail. Gate 8 S3: the glow now has a visible body
	# (a small steel downlight seated on the eave board).
	for side: float in [-1.0, 1.0]:
		add_omni("eave_wash", Vector3(side * 6.4, 6.62, 4.92), 0.55, 3.2, Color(1.0, 0.82, 0.58), false)
		kit.light_fixture(theme_props, "eave_wash_downlight",
			Vector3(side * 6.4, 7.12, 4.95), "downlight", "dark_timber", "lens_warm", 0.0, 0.9)
	# Gate 8 S3: the hall step risers read black from the courtyard; one low
	# grazing fill (no shadow) lifts the front faces without touching the look.
	add_omni("hall_step_wash", Vector3(0.0, 0.95, 4.75), 0.5, 3.4, Color(1.0, 0.84, 0.62), false)
	# Passage soffit fill: the hanging 宫灯 in the gate are the visible fixtures,
	# so the soffit only needs a soft warm bounce.
	add_omni("gate_soffit_fill", Vector3(0.0, 3.7, 14.0), 0.42, 2.4, Color(1.0, 0.76, 0.48), false)
	# Tree uplights: visible fixture bodies plus a low grazing light so the
	# garden canopies read at night instead of going flat.
	_tree_uplight(Vector3(-7.8, 0.0, -10.45), 20.0)
	_tree_uplight(Vector3(7.2, 0.0, -11.65), -25.0)
	# Consolidated warm lantern pools instead of one omni per fixture.
	add_omni("gate_lantern_pool", Vector3(0.0, 3.0, 14.0), 1.9, 7.0, Color(1.0, 0.52, 0.24), false)
	# The pooled gate lantern omni is replaced by the two authored lantern omnis
	# above; hiding it keeps the gate at the Gate 8 brightness instead of adding
	# a third warm source in the passage.
	if hero_lantern_count >= 2:
		_hide_light("gate_lantern_pool")
	add_omni("hall_lantern_pool", Vector3(0.0, 4.4, -1.0), 2.6, 12.0, Color(1.0, 0.56, 0.28), false)
	add_omni("loft_lantern_pool", Vector3(0.0, 6.0, -5.0), 2.4, 9.0, Color(1.0, 0.58, 0.30), false)
	for side: float in [-1.0, 1.0]:
		add_omni("corridor_art_wash", Vector3(side * 11.8, 2.85, 8.7), 0.85, 4.0, Color(1.0, 0.80, 0.56), false)
	add_omni("garden_lantern_pool", Vector3(0.0, 2.2, -10.8), 3.4, 9.0, Color(1.0, 0.65, 0.38), false)
	# One anti-shadow spot per exhibit anchor; no shadows keeps the frame budget
	# predictable while the picture light geometry remains visible.
	# Gate 8 S2: the gate-side wall pieces were washed out to white and the
	# corridor 挂轴 clipped as well (Gate 7 evidence 01-approach/18-corridor-light).
	# Those anchors get a lower, narrower and further-backed spot, symmetric on
	# both sides, so the paper texture stays readable instead of clipping.
	for marker in anchors:
		var forward := -marker.global_transform.basis.z
		var anchor_id := String(marker.name)
		var energy := 3.2
		var range_m := 4.6
		var angle := 32.0
		var stand_off := 1.4
		var light_height := 3.0
		if anchor_id.begins_with("gate_wall"):
			energy = 1.3
			range_m = 4.2
			angle = 26.0
			stand_off = 1.9
			light_height = 2.85
		elif anchor_id == "corridor_east_wall" or anchor_id == "corridor_west_wall":
			energy = 1.7
			range_m = 4.4
			angle = 28.0
			stand_off = 1.7
			light_height = 2.9
		var light_position := marker.global_position + Vector3(0.0, light_height, 0.0) + forward * stand_off
		var target := marker.global_position + Vector3(0.0, 1.5, 0.0)
		add_spot("exhibit_spot", light_position, target, energy, range_m, angle, Color(1.0, 0.84, 0.64), false, true)


func _build_props() -> void:
	# Only two shrunk bamboo planters survive, tucked into the rear corners.
	# The old gate-side pair stood between the visitor and the east/west
	# pedestal lines and hid both the exhibits and the chapter board.
	_bamboo_cluster(Vector3(-7.9, 0.0, 4.9), 3, 1.7)
	_bamboo_cluster(Vector3(7.9, 0.0, 4.9), 3, 1.7)
	# Low stone planters under the bamboo: foot, tapered body, rim and soil.
	for pos in [Vector3(-7.9, 0.0, 4.9), Vector3(7.9, 0.0, 4.9)]:
		kit.chamfer_box(theme_props, "bamboo_planter_foot", Vector3(pos.x, 0.05, pos.z),
			Vector3(1.56, 0.10, 1.16), "stone_base", 0.014, false, Vector3.ZERO, false)
		kit.chamfer_box(theme_props, "bamboo_planter", Vector3(pos.x, 0.24, pos.z),
			Vector3(1.42, 0.34, 1.02), "stone_dark", 0.026, false, Vector3.ZERO, false)
		kit.chamfer_box(theme_props, "bamboo_planter_rim", Vector3(pos.x, 0.425, pos.z),
			Vector3(1.58, 0.09, 1.18), "stone_trim", 0.016, false, Vector3.ZERO, false)
		kit.box(theme_props, "bamboo_soil", Vector3(pos.x, 0.455, pos.z), Vector3(1.3, 0.04, 0.9), "soil", false)
		kit.shrub("planter_groundcover", pos, 0.55, 0.30, 28, "leaf_card_dark", 13)
	# Vertical banners at the courtyard entrance.
	for side: float in [-1.0, 1.0]:
		var banner := Node3D.new()
		banner.name = "banner_%s" % side
		banner.position = Vector3(side * 5.6, 0.0, 12.5)
		theme_props.add_child(banner)
		kit.box(banner, "banner_post", Vector3(0.0, 1.9, 0.0), Vector3(0.08, 3.8, 0.08), TIMBER, false)
		kit.box(banner, "banner_cloth", Vector3(0.0, 2.6, -0.03), Vector3(0.9, 2.2, 0.03), RED, false)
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
	# Bronze incense burners flank the hall steps.
	_bronze_ding(Vector3(-1.35, 0.0, 6.4))
	_bronze_ding(Vector3(1.35, 0.0, 6.4))
	# A carved imperial-way slab on the axis and an off-axis pair of stone
	# pillars (经幢) frame the walk without narrowing it.
	kit.box(architecture, "imperial_way", Vector3(0.0, 0.03, 6.55), Vector3(2.2, 0.07, 2.4), "stone_limestone", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "imperial_way_border", Vector3(side * 1.22, 0.05, 6.55), Vector3(0.24, 0.1, 2.4), "stone_dark", false)
	for row in range(4):
		for col in range(3):
			kit.box(architecture, "imperial_way_relief", Vector3(-0.62 + float(col) * 0.62, 0.078, 5.75 + float(row) * 0.52), Vector3(0.34, 0.012, 0.3), "stone_dark", false, Vector3.ZERO, false)
	# Hall: caisson ceiling, scholar's furniture, shelves. Gate 8 removed the two
	# couplet boards and their calligraphy (text whitelist: exhibit labels plus
	# one entrance identity plate per venue only).
	_caisson_ceiling(Vector3(0.0, 6.62, -1.5))
	_build_joinery()
	_hall_runner()
	_moon_gate_portal()
	_bogu_shelf(-12.18, -3.4)
	_bogu_shelf(-12.18, 0.6)
	_bogu_shelf(12.18, -3.4)
	_bogu_shelf(12.18, 0.6)
	_ming_chair(Vector3(-10.6, 0.0, 2.35), -90.0)
	_ming_chair(Vector3(-10.6, 0.0, 1.05), -90.0)
	_ming_table(Vector3(-10.6, 0.0, 1.7))
	_ming_chair(Vector3(10.6, 0.0, 2.35), 90.0)
	_ming_chair(Vector3(10.6, 0.0, 1.05), 90.0)
	_ming_table(Vector3(10.6, 0.0, 1.7))
	_bronze_bell(Vector3(11.7, 0.0, 3.0))
	_hanging_scroll(Vector3(-12.72, 3.55, -1.4), 90.0)
	_hanging_scroll(Vector3(12.72, 3.55, -1.4), -90.0)
	# Altar still life under the moon gate.
	_altar_still_life(Vector3(0.0, 0.92, -4.72))
	# Loft: tea table, cushions, guqin, bookcases, scrolls. All scrolls sit
	# 2 cm off their wall face and carry a timber rod and brass caps, so they
	# read as hung objects instead of floating white rectangles.
	_tea_table(Vector3(-1.5, 3.8, -4.85))
	_guqin(Vector3(1.7, 3.8, -4.95))
	_bookcase(Vector3(-6.9, 3.8, -6.58), 0.0)
	_bookcase(Vector3(6.9, 3.8, -6.58), 0.0)
	_hanging_scroll(Vector3(-2.35, 5.0, -6.73), 0.0)
	_hanging_scroll(Vector3(2.35, 5.0, -6.73), 0.0)
	_horizontal_scroll(Vector3(0.0, 5.25, -6.73))
	_hanging_scroll(Vector3(-4.3, 2.45, -6.73), 0.0)
	_hanging_scroll(Vector3(4.3, 2.45, -6.73), 0.0)
	# Rear garden: a real pond with a stone bridge, banana plants, bamboo
	# fence and a garden stele. The banana clusters moved inward, away from
	# the two pedestal lines that run along the side walls.
	_garden_pond()
	_banana_cluster(Vector3(-4.2, 0.0, -8.9), 1.4)
	_banana_cluster(Vector3(5.8, 0.0, -7.9), 1.2)
	_bamboo_fence(-14.2, -8.6, 8.6)
	_garden_stele(Vector3(-6.4, 0.0, -9.4))
	# Stepping stones from the moon gate to the pavilion.
	for index in range(7):
		var t := float(index) / 6.0
		kit.box(architecture, "garden_step", Vector3(0.0, 0.035, -7.2 - t * 3.1), Vector3(1.15, 0.07, 0.5), "stone_limestone", false, Vector3(0.0, 0.08 * sin(t * PI), 0.0))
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
	# Eave fascia board (檐下挂落板) with a gilt edge under the front eave.
	kit.slat_panel(architecture, "eave_fascia", Vector3(0.0, 7.02, 4.80),
		Vector3(25.8, 0.30, 0.06), 0.055, 0.10, TIMBER, 0.0, true, false)
	kit.chamfer_box(architecture, "eave_fascia_edge", Vector3(0.0, 6.84, 4.80),
		Vector3(26.0, 0.06, 0.10), "brass_dark", 0.008, false, Vector3.ZERO, false)
	# Stone string course across the two plaster fields of the front wall.
	for side: float in [-1.0, 1.0]:
		var x0 := -13.0 if side < 0.0 else 3.9
		var x1 := -3.9 if side < 0.0 else 13.0
		kit.molding_run(architecture, "front_wall_course",
			Vector3(x0, 0.0, 4.26), Vector3(x1, 0.0, 4.26), 0.13, 0.05, "stone_trim", 4.28)
		# 横披窗 above the big wall screens.
		_lattice_panel(Vector3(side * 8.7, 5.35, 4.03), 3.3, 0.86, 0.0, "walnut")
		# Bracket sconces on the plaster field.
		kit.light_fixture(architecture, "hall_front_sconce", Vector3(side * 7.2, 3.55, 4.27),
			"sconce", "dark_timber", "lens_warm", 0.0, 1.05)
	# 山水之间 plaque on the gate: frame and two 门簪 pins. (Gate 8: this is the
	# single entrance identity plate that stays; the hall plaque and both couplet
	# boards were removed with their calligraphy.)
	for side_x: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "gate_plaque_stile", Vector3(side_x * 1.36, 3.25, 13.10),
			Vector3(0.12, 0.98, 0.12), "walnut", 0.010, false, Vector3.ZERO, false)
		kit.detail_cylinder(architecture, "gate_plaque_pin", Vector3(side_x * 1.55, 3.62, 13.10),
			0.045, 0.055, 0.14, "brass_dark", Vector3(PI * 0.5, 0.0, 0.0), false, 6)
	for side_y: float in [-1.0, 1.0]:
		kit.chamfer_box(architecture, "gate_plaque_rail", Vector3(0.0, 3.25 + side_y * 0.43, 13.10),
			Vector3(2.84, 0.11, 0.12), "walnut", 0.010, false, Vector3.ZERO, false)
	# Side-wall sconces and window sills in the main hall.
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.95, 0.05]:
			kit.light_fixture(architecture, "hall_side_sconce", Vector3(side * 12.73, 2.72, z),
				"sconce", "dark_timber", "lens_warm", 90.0 if side < 0.0 else -90.0, 1.0)
		for z: float in [-4.9, 1.5]:
			kit.chamfer_box(architecture, "hall_window_sill", Vector3(side * 12.63, 1.30, z),
				Vector3(0.16, 0.07, 2.14), "stone_trim", 0.008, false, Vector3.ZERO, false)
	# Corridor sconces beyond the single art wash bay keep the long wall rhythmic.
	for side: float in [-1.0, 1.0]:
		for z: float in [5.6, 11.7]:
			kit.light_fixture(architecture, "corridor_sconce", Vector3(side * 12.72, 2.62, z),
				"sconce", "dark_timber", "lens_warm", 90.0 if side < 0.0 else -90.0, 1.05)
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


func _bronze_ding(base: Vector3) -> void:
	# 三足圆鼎: three cast legs, a ringed body, two upright ears, a domed lid with
	# a lotus knob and a dull ember inside. Built from patina parts, not one
	# stacked cylinder.
	var group := Node3D.new()
	group.name = "bronze_ding"
	group.position = base
	architecture.add_child(group)
	kit.add_collision_box(base + Vector3(0.0, 0.55, 0.0), Vector3(0.94, 1.1, 0.94), Vector3.ZERO, "bronze_ding")
	# 石座 + three legs with a slight outward splay.
	kit.detail_cylinder(group, "ding_base", Vector3(0.0, 0.05, 0.0), 0.44, 0.46, 0.10, "stone_dark", Vector3.ZERO, false, 20)
	for index in range(3):
		var angle := TAU * float(index) / 3.0 + PI * 0.5
		kit.detail_cylinder(group, "ding_leg", Vector3(cos(angle) * 0.27, 0.26, sin(angle) * 0.27),
			0.055, 0.085, 0.34, "patina_bronze",
			Vector3(cos(angle) * 0.10, 0.0, -sin(angle) * 0.10), false, 10)
	# Body, rim and two cast bands.
	kit.detail_cylinder(group, "ding_body", Vector3(0.0, 0.66, 0.0), 0.42, 0.33, 0.46, "patina_bronze", Vector3.ZERO, false, 20)
	kit.detail_cylinder(group, "ding_rim", Vector3(0.0, 0.91, 0.0), 0.455, 0.445, 0.07, "bronze_green", Vector3.ZERO, false, 20)
	for band_y: float in [0.55, 0.72]:
		kit.detail_cylinder(group, "ding_band", Vector3(0.0, band_y, 0.0), 0.415, 0.40, 0.022, "brass_dark", Vector3.ZERO, false, 20)
	# Upright ears.
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "ding_ear", Vector3(side * 0.36, 1.04, 0.0), Vector3(0.075, 0.22, 0.13), "patina_bronze", 0.012, false, Vector3(0.0, 0.0, side * -0.15), false)
		kit.chamfer_box(group, "ding_ear_top", Vector3(side * 0.30, 1.15, 0.0), Vector3(0.18, 0.07, 0.11), "patina_bronze", 0.010, false, Vector3.ZERO, false)
	# Domed lid with a lotus knob.
	kit.detail_cylinder(group, "ding_lid", Vector3(0.0, 0.99, 0.0), 0.30, 0.37, 0.10, "patina_bronze", Vector3.ZERO, false, 20)
	kit.detail_cylinder(group, "ding_lid_top", Vector3(0.0, 1.06, 0.0), 0.20, 0.28, 0.05, "patina_bronze", Vector3.ZERO, false, 16)
	kit.sphere(group, "ding_knob", Vector3(0.0, 1.14, 0.0), 0.07, "brass_dark")
	# Ember inside the rim: burning incense is the only light in the vessel.
	_box_material(group, "ding_ember", Vector3(0.0, 0.945, 0.0), Vector3(0.10, 0.02, 0.10), _cove_material())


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


func _hall_runner() -> void:
	kit.box(architecture, "hall_runner", Vector3(0.0, 0.024, 0.4), Vector3(2.6, 0.03, 6.6), "runner", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "hall_runner_border", Vector3(side * 1.36, 0.03, 0.4), Vector3(0.16, 0.032, 6.6), "walnut", false)
	kit.box(architecture, "hall_runner_end", Vector3(0.0, 0.03, 3.68), Vector3(2.75, 0.032, 0.18), "walnut", false)


func _moon_gate_portal() -> void:
	# 落地罩 timber portal around the moon gate: posts, lintel, brackets and
	# lattice spandrels turn the opening into a piece of joinery.
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "portal_post", Vector3(side * 1.95, 1.62, -6.66), Vector3(0.24, 3.24, 0.3), TIMBER, true)
		kit.box(architecture, "portal_post_base", Vector3(side * 1.95, 0.18, -6.66), Vector3(0.4, 0.36, 0.42), "stone_dark", false)
		kit.box(architecture, "portal_spandrel", Vector3(side * 1.55, 2.92, -6.66), Vector3(0.56, 0.72, 0.1), "dark_timber", false)
		kit.box(architecture, "portal_spandrel_bar", Vector3(side * 1.55, 2.92, -6.6), Vector3(0.44, 0.06, 0.06), "brass_dark", false)
	kit.box(architecture, "portal_lintel", Vector3(0.0, 3.16, -6.66), Vector3(4.2, 0.24, 0.32), TIMBER, false)
	kit.box(architecture, "portal_lintel_cap", Vector3(0.0, 3.32, -6.66), Vector3(4.6, 0.1, 0.44), "brass_dark", false)
	for x: float in [-1.2, -0.4, 0.4, 1.2]:
		kit.box(architecture, "portal_bracket", Vector3(x, 3.02, -6.66), Vector3(0.16, 0.26, 0.36), TIMBER, false)


func _bogu_shelf(x: float, z: float) -> void:
	var yaw := 90.0 if x < 0.0 else -90.0
	var group := Node3D.new()
	group.name = "bogu_shelf"
	group.position = Vector3(x, 0.0, z)
	group.rotation.y = deg_to_rad(yaw)
	architecture.add_child(group)
	kit.box(group, "shelf_back", Vector3(0.0, 1.25, 0.12), Vector3(2.0, 2.4, 0.08), "dark_timber", false)
	for side: float in [-1.0, 1.0]:
		kit.box(group, "shelf_side", Vector3(side * 0.98, 1.25, 0.0), Vector3(0.1, 2.4, 0.36), TIMBER, false)
	for level in range(4):
		kit.box(group, "shelf_board", Vector3(0.0, 0.42 + float(level) * 0.62, 0.02), Vector3(1.96, 0.08, 0.34), TIMBER, false)
	# Porcelain and bronze objects on two shelves only: enough to read as a
	# collector's cabinet without filling the room with tiny meshes.
	kit.cylinder(group, "shelf_vase", Vector3(-0.55, 0.72, 0.02), 0.13, 0.5, "jade_tile", false, Vector3.ZERO, false, 12)
	kit.cylinder(group, "shelf_vase", Vector3(0.1, 0.7, 0.02), 0.11, 0.46, "plinth_white", false, Vector3.ZERO, false, 12)
	kit.sphere(group, "shelf_orb", Vector3(0.66, 0.62, 0.02), 0.14, "bronze_green")
	kit.cylinder(group, "shelf_plate", Vector3(-0.4, 1.96, 0.02), 0.2, 0.05, "brass_dark", false, Vector3.ZERO, false, 14)
	kit.cylinder(group, "shelf_cup", Vector3(0.35, 2.02, 0.02), 0.1, 0.18, "plinth_white", false, Vector3.ZERO, false, 12)
	kit.box(group, "shelf_book", Vector3(-0.15, 1.4, 0.02), Vector3(0.42, 0.16, 0.26), "paper", false)
	kit.box(group, "shelf_book", Vector3(0.25, 1.48, 0.02), Vector3(0.36, 0.12, 0.24), "accent_rust", false)


func _ming_chair(position: Vector3, yaw: float) -> void:
	var group := Node3D.new()
	group.name = "ming_chair"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	kit.box(group, "chair_seat", Vector3(0.0, 0.46, 0.0), Vector3(0.52, 0.07, 0.5), "walnut", false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(group, "chair_leg", Vector3(sx * 0.21, 0.23, sz * 0.2), Vector3(0.06, 0.46, 0.06), "walnut", false)
	for sx: float in [-1.0, 1.0]:
		kit.box(group, "chair_back_post", Vector3(sx * 0.22, 0.78, 0.24), Vector3(0.06, 0.66, 0.06), "walnut", false)
		kit.box(group, "chair_arm", Vector3(sx * 0.24, 0.66, 0.02), Vector3(0.06, 0.06, 0.44), "walnut", false)
	kit.box(group, "chair_back_splat", Vector3(0.0, 0.85, 0.25), Vector3(0.4, 0.4, 0.04), "walnut_light", false)
	kit.box(group, "chair_back_rail", Vector3(0.0, 1.08, 0.25), Vector3(0.46, 0.08, 0.05), "walnut", false)


func _ming_table(position: Vector3) -> void:
	kit.box(theme_props, "tea_table_top", position + Vector3(0.0, 0.48, 0.0), Vector3(0.62, 0.07, 1.15), "walnut", false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(theme_props, "tea_table_leg", position + Vector3(sx * 0.24, 0.23, sz * 0.5), Vector3(0.06, 0.46, 0.06), "walnut", false)
	kit.cylinder(theme_props, "tea_cup", position + Vector3(-0.1, 0.54, -0.2), 0.05, 0.08, "plinth_white", false, Vector3.ZERO, false, 10)
	kit.cylinder(theme_props, "tea_cup", position + Vector3(0.1, 0.54, 0.15), 0.05, 0.08, "plinth_white", false, Vector3.ZERO, false, 10)
	kit.sphere(theme_props, "tea_pot", position + Vector3(0.02, 0.57, -0.02), 0.09, "bronze_green")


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


func _hanging_scroll(position: Vector3, yaw: float) -> void:
	# A framed 立轴: procedural ink-wash landscape on paper, silk mounting,
	# timber rods with brass caps. No glyphs are ever drawn.
	_scroll(position, yaw, 0.86, 1.72, false)


func _horizontal_scroll(position: Vector3) -> void:
	_scroll(position, 0.0, 2.06, 0.80, true)


func _altar_still_life(top: Vector3) -> void:
	kit.cylinder(architecture, "altar_incense", top + Vector3(0.0, 0.18, 0.0), 0.18, 0.36, "bronze_green", false, Vector3.ZERO, true, 12)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(architecture, "altar_candle", top + Vector3(side * 0.9, 0.2, 0.0), 0.05, 0.4, "brass_dark", false, Vector3.ZERO, false, 8)
		kit.cylinder(architecture, "altar_vase", top + Vector3(side * 1.5, 0.26, 0.0), 0.12, 0.52, "jade_tile", false, Vector3.ZERO, false, 12)


func _tea_table(base: Vector3) -> void:
	kit.box(theme_props, "tea_table_low", base + Vector3(0.0, 0.2, 0.0), Vector3(1.45, 0.08, 0.82), "oak", false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(theme_props, "tea_table_low_leg", base + Vector3(sx * 0.62, 0.1, sz * 0.32), Vector3(0.07, 0.2, 0.07), "walnut", false)
	for side: float in [-1.0, 1.0]:
		kit.box(theme_props, "tea_cushion", base + Vector3(0.0, 0.06, side * 0.78), Vector3(0.62, 0.12, 0.62), "red_lacquer", false)
	kit.cylinder(theme_props, "tea_set_pot", base + Vector3(-0.25, 0.3, 0.05), 0.09, 0.14, "bronze_green", false, Vector3.ZERO, false, 12)
	kit.cylinder(theme_props, "tea_set_cup", base + Vector3(0.2, 0.27, -0.1), 0.05, 0.08, "plinth_white", false, Vector3.ZERO, false, 10)
	kit.cylinder(theme_props, "tea_set_cup", base + Vector3(0.36, 0.27, 0.12), 0.05, 0.08, "plinth_white", false, Vector3.ZERO, false, 10)


func _guqin(base: Vector3) -> void:
	kit.box(theme_props, "guqin_table", base + Vector3(0.0, 0.32, 0.0), Vector3(1.7, 0.08, 0.5), "walnut", false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(theme_props, "guqin_table_leg", base + Vector3(sx * 0.72, 0.16, sz * 0.18), Vector3(0.07, 0.32, 0.07), "walnut", false)
	kit.box(theme_props, "guqin_body", base + Vector3(0.0, 0.4, 0.0), Vector3(1.45, 0.06, 0.22), "dark_timber", false)
	for index in range(7):
		kit.box(theme_props, "guqin_string", base + Vector3(0.0, 0.435, -0.08 + float(index) * 0.027), Vector3(1.36, 0.004, 0.006), "brass_dark", false, Vector3.ZERO, false)
	kit.box(theme_props, "guqin_bridge", base + Vector3(0.55, 0.44, 0.0), Vector3(0.03, 0.03, 0.2), "brass_dark", false)


func _bookcase(base: Vector3, yaw: float) -> void:
	var group := Node3D.new()
	group.name = "bookcase"
	group.position = base
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	kit.box(group, "case_back", Vector3(0.0, 1.0, -0.14), Vector3(1.6, 2.0, 0.05), "dark_timber", false)
	for side: float in [-1.0, 1.0]:
		kit.box(group, "case_side", Vector3(side * 0.78, 1.0, 0.0), Vector3(0.08, 2.0, 0.3), "walnut", false)
	for level in range(4):
		kit.box(group, "case_shelf", Vector3(0.0, 0.24 + float(level) * 0.56, 0.0), Vector3(1.56, 0.06, 0.3), "walnut", false)
	var book_colors: Array[String] = ["accent_rust", "school_green", "paper", "accent_ochre", "accent_slate"]
	for level in range(3):
		for index in range(4):
			var color_key: String = book_colors[(level * 4 + index) % book_colors.size()]
			kit.box(group, "book", Vector3(-0.54 + float(index) * 0.34, 0.4 + float(level) * 0.56, 0.02), Vector3(0.2, 0.3, 0.22), color_key, false)


func _garden_pond() -> void:
	# Rectangular lily pond with a rim course and a low stone bridge: a proper
	# 曲池/石桥 instead of the former single basin.
	var center := Vector2(4.6, -10.3)
	kit.box(architecture, "pond_liner", Vector3(center.x, 0.06, center.y), Vector3(5.0, 0.12, 3.4), "stone_dark", false)
	kit.box(architecture, "pond_water", Vector3(center.x, 0.2, center.y), Vector3(4.6, 0.05, 3.0), "water", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "pond_rim_x", Vector3(center.x, 0.24, center.y + side * 1.62), Vector3(5.3, 0.22, 0.3), "stone_limestone", false)
		kit.box(architecture, "pond_rim_z", Vector3(center.x + side * 2.42, 0.24, center.y), Vector3(0.3, 0.22, 3.4), "stone_limestone", false)
	# The bridge crosses the pond along Z, with slab steps and low rails.
	for index in range(3):
		kit.box(architecture, "pond_bridge_slab", Vector3(center.x, 0.52 + 0.03 * float(index % 2), center.y - 0.24 + float(index) * 0.5), Vector3(1.1, 0.14, 0.62), "stone_limestone", false)
	for side: float in [-1.0, 1.0]:
		kit.box(architecture, "pond_bridge_rail", Vector3(center.x + side * 0.5, 0.72, center.y), Vector3(0.08, 0.3, 1.5), "stone_dark", false)
	# Rocks and a clump of reeds frame the water.
	for index in range(4):
		var angle := TAU * float(index) / 4.0 + 0.5
		var rock_key := "stone_dark" if index % 2 == 0 else "stone_limestone"
		var rock := MeshInstance3D.new()
		rock.name = "pond_rock"
		var slab := BoxMesh.new()
		slab.size = Vector3(0.62, 0.42, 0.5)
		rock.mesh = slab
		rock.material_override = materials[rock_key]
		rock.position = Vector3(center.x + cos(angle) * 2.95, 0.2, center.y + sin(angle) * 2.15)
		rock.rotation = Vector3(0.1, angle, 0.12)
		architecture.add_child(rock)
	kit.shrub("pond_reeds", Vector3(center.x - 2.0, 0.1, center.y + 1.2), 0.6, 0.9, 60, "leaf_card", 31)


func _banana_cluster(base: Vector3, scale: float) -> void:
	# 芭蕉: a short trunk with a fan of large leaf cards. The cards use the
	# shared leaf material so the silhouette stays organic at close range.
	kit.cylinder(architecture, "banana_trunk", base + Vector3(0.0, 0.7 * scale, 0.0), 0.11 * scale, 1.4 * scale, "bamboo_culm", false, Vector3.ZERO, true, 8)
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(1.15 * scale, 0.42 * scale)
	var transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base.x * 37.0 + base.z * 53.0)
	for index in range(9):
		var angle := TAU * float(index) / 9.0 + rng.randf_range(-0.18, 0.18)
		var tilt := rng.randf_range(-0.55, 0.2)
		var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, tilt)
		var offset := Vector3(cos(angle) * 0.32 * scale, (1.35 + rng.randf_range(-0.1, 0.35)) * scale, sin(angle) * 0.32 * scale)
		transforms.append(Transform3D(basis, base + offset))
	kit.multimesh("banana_leaves", leaf_mesh, "leaf_card_dark", transforms, false)
	for index in range(6):
		var angle := TAU * float(index) / 6.0 + 0.3
		var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.35))
		var offset := Vector3(cos(angle) * 0.28 * scale, (0.95 + rng.randf_range(-0.15, 0.3)) * scale, sin(angle) * 0.28 * scale)
		transforms.append(Transform3D(basis, base + offset))
	kit.multimesh("banana_leaves_light", leaf_mesh, "leaf_card", transforms, false)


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


func _garden_stele(base: Vector3) -> void:
	# A 无字碑: a blank carved stone with a recessed panel and a bronze stud.
	# No fake inscription strokes are ever drawn.
	var group := Node3D.new()
	group.name = "garden_stele"
	group.position = base
	group.rotation.y = deg_to_rad(90.0)
	architecture.add_child(group)
	kit.box(group, "garden_stele_base", Vector3(0.0, 0.14, 0.0), Vector3(1.0, 0.28, 0.55), "stone_dark", false)
	kit.box(group, "garden_stele_slab", Vector3(0.0, 0.98, 0.0), Vector3(0.78, 1.4, 0.2), "stone_limestone", false)
	kit.box(group, "garden_stele_cap", Vector3(0.0, 1.72, 0.0), Vector3(0.9, 0.12, 0.3), "stone_limestone", false)
	kit.chamfer_box(group, "garden_stele_panel", Vector3(0.0, 1.0, -0.108), Vector3(0.54, 0.98, 0.016), "stone_trim", 0.006, false, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "garden_stele_rail", Vector3(side * 0.31, 1.0, -0.118), Vector3(0.06, 1.08, 0.02), "stone_dark", 0.006, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "garden_stele_rail", Vector3(0.0, 1.52, -0.118), Vector3(0.70, 0.06, 0.02), "stone_dark", 0.006, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "garden_stele_rail", Vector3(0.0, 0.48, -0.118), Vector3(0.70, 0.06, 0.02), "stone_dark", 0.006, false, Vector3.ZERO, false)
	kit.detail_cylinder(group, "garden_stele_stud", Vector3(0.0, 1.28, -0.126), 0.05, 0.06, 0.03, "brass_dark", Vector3(PI * 0.5, 0.0, 0.0), false, 10)


# ---------------------------------------------------------------------------
# Chinese detail helpers.
# ---------------------------------------------------------------------------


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


func _bench(position: Vector3, yaw: float, leg_material: String, seat_material: String) -> void:
	var group := Node3D.new()
	group.name = "bench"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	architecture.add_child(group)
	kit.box(group, "bench_seat", Vector3(0.0, 0.48, 0.0), Vector3(2.4, 0.13, 0.6), seat_material, false)
	for side in [-0.9, 0.9]:
		kit.box(group, "bench_leg", Vector3(side, 0.24, 0.0), Vector3(0.18, 0.48, 0.5), leg_material, false)
	kit.box(group, "bench_brace", Vector3(0.0, 0.12, 0.0), Vector3(2.0, 0.1, 0.12), leg_material, false)
	# Gate 9 hero: authored walnut bench (bench_walnut_01, 1.8 x 0.46 x 0.53,
	# floor pivot) at the same 2.4 m footprint; legacy bench hidden on success.
	var bench_hero := _spawn_hero("bench_walnut_01", position, yaw,
		Vector3(2.4 / 1.8, 1.0, 1.0), {"name": "hero_bench"})
	if bench_hero != null:
		group.visible = false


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
# Gate 7 art-pass helpers: procedural ink wash, batched lanterns, joinery.
# ---------------------------------------------------------------------------


## Cheap deterministic grain in [0.42, 1.0], used for ink texture only.
func _ink_grain(x: int, y: int, salt: float) -> float:
	var raw := sin(float(x) * 12.9898 + float(y) * 78.233 + salt) * 43758.5453
	return 0.42 + 0.58 * (raw - floor(raw))


## Ridgeline for one ink-wash range: a low-frequency swell plus a detail wave.
func _ridge_profile(width: int, variant: int, base: float, swell: float, freq: float, phase: float) -> Array[float]:
	var profile: Array[float] = []
	for x in range(width):
		var u := float(x) / float(width)
		var value := base + swell * (0.5 + 0.5 * sin(u * freq + phase + float(variant) * 0.9))
		value += swell * 0.22 * (0.5 + 0.5 * sin(u * freq * 2.7 + phase * 1.9))
		profile.append(clampf(value, 0.04, 0.98))
	return profile


## Generates a misty 山水 painting (three ink ranges, cloud bands, water, seals).
## The image is baked as albedo so a scroll costs a single quad, and there is no
## text or fake brush glyph anywhere in it.
func _ink_texture(variant: int, horizontal: bool) -> ImageTexture:
	var cache_key := "%d|%s" % [variant, horizontal]
	if _ink_texture_cache.has(cache_key):
		return _ink_texture_cache[cache_key] as ImageTexture
	var width := 208 if horizontal else 124
	var height := 124 if horizontal else 200
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var distant := _ridge_profile(width, variant, 0.20, 0.14, 5.5, 0.7)
	var middle := _ridge_profile(width, variant, 0.34, 0.18, 7.9, 2.1)
	var near := _ridge_profile(width, variant, 0.64, -0.12, 3.4, 4.2)
	var paper := Color(0.885, 0.850, 0.782)
	var distant_ink := Color(0.40, 0.395, 0.375)
	var middle_ink := Color(0.205, 0.198, 0.182)
	var near_ink := Color(0.085, 0.081, 0.074)
	for y in range(height):
		var v := (float(y) + 0.5) / float(height)
		for x in range(width):
			var colour := paper * (0.972 + 0.028 * _ink_grain(x, y, 3.1))
			var d := float(distant[x])
			if v > d:
				var depth := clampf((v - d) * 2.2, 0.0, 1.0)
				var alpha := (0.30 + 0.34 * depth) * _ink_grain(x, y, 1.7)
				colour = colour.lerp(distant_ink, alpha)
			var m := float(middle[x])
			if v > m:
				var depth := clampf((v - m) * 2.6, 0.0, 1.0)
				var streak := 0.55 + 0.45 * _ink_grain(x, y, 7.3)
				var alpha := (0.56 + 0.36 * depth) * streak
				colour = colour.lerp(middle_ink, alpha)
			var n := float(near[x])
			if v > n:
				var alpha := 0.90 * (0.62 + 0.38 * _ink_grain(x, y, 4.9))
				colour = colour.lerp(near_ink, alpha)
			# 云气 mist bands separate the three ranges like a real hanging scroll.
			for band in [0.47, 0.61]:
				var mist := exp(-pow((v - float(band)) / 0.032, 2.0))
				colour = colour.lerp(paper, mist * 0.55)
			if v > 0.90:
				var ripple := absf(sin((v - 0.90) * 96.0 + float(x) * 0.055))
				colour = colour.lerp(Color(0.38, 0.365, 0.34), 0.28 * ripple)
			image.set_pixel(x, y, colour)
	# Red seals are the only saturated note; they are impressions, not glyphs.
	var seal := Color(0.52, 0.115, 0.085)
	_stamp_seal(image, int(float(width) * 0.80), int(float(height) * 0.16), 9, seal)
	_stamp_seal(image, int(float(width) * 0.845), int(float(height) * 0.255), 6, seal)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_ink_texture_cache[cache_key] = texture
	return texture


func _stamp_seal(image: Image, origin_x: int, origin_y: int, size: int, colour: Color) -> void:
	for y in range(size):
		for x in range(size):
			var px := origin_x + x
			var py := origin_y + y
			if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
				continue
			var cut := absf(float(x) - float(y)) < 1.0
			if cut:
				image.set_pixel(px, py, image.get_pixel(px, py).lerp(colour, 0.18))
			else:
				image.set_pixel(px, py, image.get_pixel(px, py).lerp(colour, 0.82))


func _ink_scroll_material(variant: int, horizontal: bool) -> StandardMaterial3D:
	var cache_key := "%d|%s" % [variant, horizontal]
	if _ink_material_cache.has(cache_key):
		return _ink_material_cache[cache_key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_texture = _ink_texture(variant, horizontal)
	material.albedo_color = Color.WHITE
	material.roughness = 0.94
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink_material_cache[cache_key] = material
	return material


## 挂轴: ink painting, silk mounting, timber rods with brass caps and a hook.
## `yaw` follows the label convention: local +Z is the viewing side.
func _scroll(position: Vector3, yaw: float, width: float, height: float, horizontal: bool) -> void:
	var variant := int(absf(position.x * 7.0 + position.z * 13.0 + position.y * 5.0)) % 3
	var group := Node3D.new()
	group.name = "ink_scroll"
	group.position = position
	group.rotation.y = deg_to_rad(yaw)
	theme_props.add_child(group)
	var canvas := MeshInstance3D.new()
	canvas.name = "ink_painting"
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	canvas.mesh = quad
	canvas.material_override = _ink_scroll_material(variant, horizontal)
	canvas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(canvas)
	var edge := 0.075
	for side_x: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "scroll_silk_side", Vector3(side_x * (width * 0.5 + edge * 0.5), 0.0, -0.006),
			Vector3(edge, height + edge * 2.0, 0.016), "warm_paint", 0.005, false, Vector3.ZERO, false)
	for side_y: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "scroll_silk_end", Vector3(0.0, side_y * (height * 0.5 + edge * 0.5), -0.006),
			Vector3(width + edge * 2.0 + 0.02, edge, 0.016), "warm_paint", 0.005, false, Vector3.ZERO, false)
	if horizontal:
		for side_x: float in [-1.0, 1.0]:
			kit.chamfer_box(group, "scroll_rod", Vector3(side_x * (width * 0.5 + edge + 0.045), 0.0, -0.002),
				Vector3(0.042, height + edge * 2.0 + 0.22, 0.042), "walnut", 0.008, false, Vector3.ZERO, false)
			for side_y: float in [-1.0, 1.0]:
				kit.detail_cylinder(group, "scroll_cap",
					Vector3(side_x * (width * 0.5 + edge + 0.045), side_y * (height * 0.5 + edge + 0.11), -0.002),
					0.03, 0.036, 0.05, "brass_dark", Vector3.ZERO, false, 10)
		kit.detail_cylinder(group, "scroll_hook", Vector3(0.0, height * 0.5 + edge + 0.20, -0.012),
			0.012, 0.012, 0.06, "brass_dark", Vector3.ZERO, false, 8)
	else:
		for side_y: float in [-1.0, 1.0]:
			kit.chamfer_box(group, "scroll_rod", Vector3(0.0, side_y * (height * 0.5 + edge + 0.045), -0.002),
				Vector3(width + edge * 2.0 + 0.22, 0.042, 0.042), "walnut", 0.008, false, Vector3.ZERO, false)
			for side_x: float in [-1.0, 1.0]:
				kit.detail_cylinder(group, "scroll_cap",
					Vector3(side_x * (width * 0.5 + edge + 0.11), side_y * (height * 0.5 + edge + 0.045), -0.002),
					0.03, 0.036, 0.05, "brass_dark", Vector3(0.0, 0.0, PI * 0.5), false, 10)
		kit.detail_cylinder(group, "scroll_hook", Vector3(0.0, height * 0.5 + edge + 0.12, -0.012),
			0.012, 0.012, 0.06, "brass_dark", Vector3.ZERO, false, 8)


## Warm paper material used behind lattice screens: shaded, translucent and
## slightly backlit so a lit room reads through the sheet without glowing.
func _screen_paper_material() -> StandardMaterial3D:
	if _paper_material_cache.has("screen"):
		return _paper_material_cache["screen"] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.66, 0.60, 0.49)
	material.roughness = 0.98
	material.metallic = 0.0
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
	material.albedo_color = Color(0.92, 0.78, 0.56)
	material.roughness = 0.84
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = true
	material.emission = Color(1.0, 0.62, 0.30)
	material.emission_energy_multiplier = 0.62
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


## Matte lacquered timber for handrails and balusters. Deliberately a local
## StandardMaterial3D: the PBR stone/wood sets pick up screen-space indirect
## reflections on horizontal top faces and read as peeling paint, so the rail
## uses a flat, rough surface with no normal map.
func _rail_material() -> StandardMaterial3D:
	if _paper_material_cache.has("rail"):
		return _paper_material_cache["rail"] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.205, 0.088, 0.058)
	material.roughness = 0.88
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_paper_material_cache["rail"] = material
	return material


## Box beam between two points with a theme-local Material.
func _beam_material(parent: Node3D, node_name: String, from: Vector3, to: Vector3,
		width: float, height: float, material: Material) -> MeshInstance3D:
	var delta := to - from
	var length := delta.length()
	if length < 0.005:
		return null
	var instance := MeshInstance3D.new()
	instance.name = kit._unique_name(node_name)
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(maxf(width, 0.004), maxf(height, 0.004), length)
	instance.mesh = box_mesh
	instance.material_override = material
	instance.transform = Transform3D(Basis.looking_at(delta, Vector3.UP), (from + to) * 0.5)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## 直棂木栏杆: posts with 望柱头, a chamfered matte top rail, mid and bottom rails
## and one MultiMesh of vertical 棂条. Replaces the generic kit railing on the
## viewing loft, where the glossy PBR cap used to break up under SSIL.
func _wood_railing(node_name: String, start: Vector3, end: Vector3, height: float, collision: bool = true) -> void:
	var delta := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := delta.length()
	if length < 0.2:
		return
	var base_y := start.y
	var material := _rail_material()
	var posts := maxi(2, int(ceil(length / 1.55)) + 1)
	for index in range(posts):
		var t := float(index) / float(posts - 1)
		var point := start.lerp(end, t)
		kit.chamfer_box(architecture, node_name + "_post",
			Vector3(point.x, base_y + height * 0.5, point.z), Vector3(0.085, height, 0.085),
			"dark_timber", 0.008, false, Vector3.ZERO, false)
		_box_material(architecture, node_name + "_post_shoe",
			Vector3(point.x, base_y + 0.006, point.z), Vector3(0.13, 0.012, 0.13), material)
		var cap := MeshInstance3D.new()
		cap.name = kit._unique_name(node_name + "_post_cap")
		var cap_mesh := SphereMesh.new()
		cap_mesh.radius = 0.058
		cap_mesh.height = 0.10
		cap_mesh.radial_segments = 12
		cap_mesh.rings = 6
		cap.mesh = cap_mesh
		cap.material_override = material
		cap.position = Vector3(point.x, base_y + height + 0.03, point.z)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		architecture.add_child(cap)
	var top_core := Vector3(0.0, base_y + height - 0.018, 0.0)
	_beam_material(architecture, node_name + "_top_core",
		Vector3(start.x, top_core.y, start.z), Vector3(end.x, top_core.y, end.z), 0.070, 0.040, material)
	_beam_material(architecture, node_name + "_top_cap",
		Vector3(start.x, base_y + height + 0.012, start.z), Vector3(end.x, base_y + height + 0.012, end.z), 0.098, 0.030, material)
	_beam_material(architecture, node_name + "_mid",
		Vector3(start.x, base_y + height * 0.52, start.z), Vector3(end.x, base_y + height * 0.52, end.z), 0.036, 0.036, material)
	_beam_material(architecture, node_name + "_bottom",
		Vector3(start.x, base_y + 0.12, start.z), Vector3(end.x, base_y + 0.12, end.z), 0.048, 0.048, material)
	var baluster_transforms: Array[Transform3D] = []
	var count := maxi(2, int(floor(length / 0.17)))
	for index in range(1, count):
		var t := float(index) / float(count)
		var point := start.lerp(end, t)
		baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(point.x, base_y + height * 0.53, point.z)))
	var baluster: ArrayMesh = kit._chamfer_mesh(Vector3(0.026, height - 0.16, 0.026), 0.004)
	_multimesh_material(architecture, node_name + "_balusters", baluster, material, baluster_transforms)
	if collision:
		var centre := (start + end) * 0.5 + Vector3(0.0, base_y + height * 0.5, 0.0)
		kit.add_collision_box(centre, Vector3(0.16, height, length), Vector3(0.0, atan2(delta.x, delta.z), 0.0), node_name + "_collision")


## Dim warm cove / hidden 灯带 material: reads as an amber lit seam rather than
## a white lightbox.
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
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(center.x * 131.0 + center.y * 17.0 + center.z * 41.0))
	for index in range(7):
		var angle := rng.randf_range(0.0, PI)
		var offset := rng.randf_range(-0.52, 0.52) * radius
		var half := sqrt(maxf(radius * radius - offset * offset, 0.0)) - 0.015
		var direction := Vector3(cos(angle), sin(angle), 0.0)
		var perpendicular := Vector3(-direction.y, direction.x, 0.0)
		kit.chamfer_box(group, "window_bar", perpendicular * offset + Vector3(0.0, 0.0, 0.012),
			Vector3(2.0 * half, 0.032, 0.026), TIMBER, 0.006, false, Vector3(0.0, 0.0, angle), false)
	kit.detail_cylinder(group, "window_boss", Vector3(0.0, 0.0, 0.026), 0.07, 0.09, 0.022, "brass_dark", Vector3(PI * 0.5, 0.0, 0.0), false, 12)


## Garden tree uplight: a visible in-ground can fixture plus a small grazing
## light into the canopy trunk.
func _tree_uplight(base: Vector3, yaw_degrees: float) -> void:
	kit.light_fixture(theme_props, "tree_uplight", base + Vector3(0.0, 0.01, 0.0),
		"uplight", "dark_steel", "lens_warm", yaw_degrees, 1.5)
	add_omni("tree_uplight_pool", base + Vector3(0.0, 0.55, 0.0), 0.55, 3.4, Color(1.0, 0.76, 0.48), false)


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
