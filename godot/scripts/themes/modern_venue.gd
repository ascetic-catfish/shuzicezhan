extends "res://scripts/venue_base.gd"
## 现代简约 · 光与体量
##
## Plan: two staggered white volumes hold a double-height atrium between them.
## The west bar (A) is the low two-storey gallery with a double-height north
## hall; the east bar (B) is taller and its upper hall rises to 10.8 m. A
## floating oak ramp climbs the atrium from the entrance, turns into a landing
## on the east wall, and a sky bridge crosses the void back into the west
## mezzanine, where a concrete stair drops into the tall north hall. Linear
## skylights run the length of the atrium roof and two more slot the east hall.
## A tiny courtyard with a single tree closes the north end of the axis.
##
## This builder is composed from VenueBuildKit primitives only; it does not
## reuse another venue's layout, colours or furniture.

const WHITE := "modern_white"
const PANEL := "modern_panel"
const CONCRETE := "gallery_concrete"
const STONE := "modern_stone"
const MICRO := "modern_micro"
const OAK := "modern_oak"
const OAK_FLOOR := "modern_oak_floor"
const METAL := "modern_steel"
const GLASS_KEY := "glass"
const LIGHT := "emissive_soft"
const LEAF := "modern_leaf"
const LEAF_LIGHT := "modern_leaf_light"
const BARK := "tree_bark"
const GRAVEL := "modern_gravel"
const JOINT := "modern_joint"
const PLINTH := "plinth_white"
const PLINTH_DARK := "plinth_dark"
const LEAF_CARD := "leaf_card"
const LEAF_CARD_LIGHT := "leaf_card_light"
const SOIL := "soil"
const SOIL_LIGHT := "soil_light"

# Gate 7 shared detail palette. Resolved through the material library so a
# missing key degrades to the theme's own plaster instead of a pink error slab.
const STONE_TRIM := "stone_trim"
const STONE_BASE := "stone_base"
const DARK_STEEL := "dark_steel"
const BRASS := "brushed_brass"
const TERRAZZO_FINE := "terrazzo_fine"
const FELT := "acoustic_felt"
const SLAT := "acoustic_slat"
const CASE_GLASS := "display_glass"
const LENS := "lens_warm"
const DIFFUSER := "diffuser"
const WARM_PAINT := "warm_paint"
const WHITE_PAINT := "white_paint"
const DARK_CONCRETE := "dark_concrete"

const L1 := 4.0
const A_ROOF := 7.4
const ATRIUM_ROOF := 9.6
const B_ROOF := 10.8

const A_X0 := -19.5
const A_X1 := -6.0
const A_Z0 := -16.0
const A_Z1 := 8.0
const B_X0 := 6.0
const B_X1 := 19.0
const B_Z0 := -12.0
const B_Z1 := 14.0
const AT_X0 := -6.0
const AT_X1 := 6.0
const AT_Z0 := -12.0
const AT_Z1 := 8.0
const BRIDGE_Z0 := 3.8
const BRIDGE_Z1 := 7.0
const RAMP_X := 3.8
const RAMP_WIDTH := 2.9
const RAMP_Z_BOTTOM := 7.0
const RAMP_Z_TOP := -3.0
const RAMP_RISE := 4.0


func _init() -> void:
	venue_id = "modern"


func _ready() -> void:
	super._ready()
	# MuseumMain builds the bundle exhibits right after the venue instance, so
	# the art dressing has to wait one idle frame for BoundExhibits to exist.
	call_deferred("_dress_wall_art")


func _theme_materials(library: Dictionary) -> void:
	# Gate 5 palette: clean off-white volumes, warm light stone, pale oak and
	# charcoal steel. Nothing in the venue is allowed to be pure black any more
	# (the old black_metal read as holes in the screenshots).
	# Gate 7: Materials.with_tint() duplicates either a ShaderMaterial or a
	# StandardMaterial3D, so the theme no longer has to know which library keys
	# are shader-driven. Tint and roughness still carry the theme identity.
	library[WHITE] = Materials.with_tint(library["bright_concrete"], Color(0.905, 0.898, 0.882), 0.88)
	library[PANEL] = Materials.with_tint(library["plaster"], Color(0.862, 0.856, 0.842), 0.93)
	library[STONE] = Materials.with_tint(library["limestone_light"], Color(0.845, 0.838, 0.818), 0.5)
	library[MICRO] = Materials.with_tint(library["microcement"], Color(0.745, 0.738, 0.72), 0.6)
	library[OAK] = Materials.with_tint(library["oak"], Color(0.775, 0.70, 0.60), 0.52)
	library[OAK_FLOOR] = Materials.with_tint(library["oak_light"], Color(0.795, 0.72, 0.615), 0.62)
	library[GRAVEL] = Materials.with_tint(library["terrazzo"], Color(0.63, 0.612, 0.582), 0.94)
	library[JOINT] = Materials.with_tint(library["microcement"], Color(0.405, 0.398, 0.386), 0.80)
	library[METAL] = Materials.with_tint(library["black_metal"], Color(0.145, 0.148, 0.155), 0.36, 0.68)
	library[LEAF] = Materials.with_tint(library["foliage"], Color(0.13, 0.27, 0.10), 0.82)
	library[LEAF_LIGHT] = Materials.with_tint(library["foliage_light"], Color(0.215, 0.38, 0.155), 0.80)
	# Gate 7: the floor joints used to be 12 mm tall near-black boxes and read as
	# taped black lines. They are now 3 mm proud stone lines (see _paving_joint)
	# and the wall shadow reveals stay dark but thin.
	library[GRAVEL] = Materials.with_tint(library["terrazzo"], Color(0.665, 0.648, 0.618), 0.94)
	# Gate 8: one coherent panel grid across every white field. The old 1.2 m
	# grid faded in and out with the viewing distance and the grazing light, so
	# the joints read as isolated short lines; 1.6 x 2.4 m panels with an 8 mm
	# joint, a slightly stronger darkening and more macro variation keep the grid
	# continuous and give the big white planes some tonal depth. Both the plain
	# white and the concrete family are retuned so wall, pier and soffit joints
	# line up instead of stopping at a material change.
	library[CONCRETE] = Materials.with_tint(library[CONCRETE], Color(0.70, 0.69, 0.66), 0.88)
	_panel_grid(library[WHITE], 1.6, 1.5, 0.008, 0.12, 0.14, 0.06, 0.11)
	_panel_grid(library[CONCRETE], 1.6, 1.5, 0.008, 0.12, 0.14, 0.06, 0.10)


func _panel_grid(
	material: Material,
	panel_size: float,
	wall_aspect: float,
	seam: float,
	darken: float,
	panel_normal: float,
	panel_roughness: float,
	macro_variation: float
) -> void:
	# Venue-local shader tuning only: every material passed in is a duplicate
	# owned by this venue, the shared library is untouched.
	if not material is ShaderMaterial:
		return
	var shader_material := material as ShaderMaterial
	shader_material.set_shader_parameter("panel_size", panel_size)
	shader_material.set_shader_parameter("panel_wall_aspect", wall_aspect)
	shader_material.set_shader_parameter("panel_seam", seam)
	shader_material.set_shader_parameter("panel_darken", darken)
	shader_material.set_shader_parameter("panel_normal", panel_normal)
	shader_material.set_shader_parameter("panel_roughness", panel_roughness)
	shader_material.set_shader_parameter("macro_variation", macro_variation)


func _build_theme() -> void:
	_build_ground()
	_build_volume_a()
	_build_volume_b()
	_build_atrium()
	_build_north_court()
	_build_ramp_and_bridge()
	_build_roofs_and_skylights()
	_build_entry()
	_build_details()


# ---------------------------------------------------------------------------
# Small composition helpers.
# ---------------------------------------------------------------------------


func _box(
	node_name: String,
	position: Vector3,
	size: Vector3,
	material_key: String,
	collision: bool = false,
	yaw_deg: float = 0.0,
	cast_shadow: bool = true
) -> MeshInstance3D:
	return kit.box(architecture, node_name, position, size, material_key, collision, Vector3(0.0, deg_to_rad(yaw_deg), 0.0), cast_shadow)


func _glass_pane(
	node_name: String,
	position: Vector3,
	size: Vector3,
	yaw_deg: float = 0.0,
	collision: bool = true
) -> MeshInstance3D:
	return kit.box(architecture, node_name, position, size, GLASS_KEY, collision, Vector3(0.0, deg_to_rad(yaw_deg), 0.0), false)


func _glaze_x(
	node_name: String,
	z: float,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	bays: int = 4,
	rows: int = -1
) -> void:
	var width := x1 - x0
	var height := y1 - y0
	if width <= 0.02 or height <= 0.02:
		return
	var cx := (x0 + x1) * 0.5
	var cy := (y0 + y1) * 0.5
	_glass_pane(node_name + "_glass", Vector3(cx, cy, z), Vector3(maxf(width - 0.05, 0.04), maxf(height - 0.05, 0.04), 0.06))
	var count := maxi(1, bays)
	for index in range(count + 1):
		var x := x0 + width * float(index) / float(count)
		_box(node_name + "_mullion_v", Vector3(x, cy, z), Vector3(0.05, height, 0.1), METAL)
	var row_count := rows if rows > 0 else (2 if height > 3.0 else 1)
	for index in range(1, row_count + 1):
		var y := y0 + height * float(index) / float(row_count + 1)
		_box(node_name + "_mullion_h", Vector3(cx, y, z), Vector3(width, 0.05, 0.1), METAL)


func _glaze_z(
	node_name: String,
	x: float,
	z0: float,
	z1: float,
	y0: float,
	y1: float,
	bays: int = 4,
	rows: int = -1
) -> void:
	var length := z1 - z0
	var height := y1 - y0
	if length <= 0.02 or height <= 0.02:
		return
	var cz := (z0 + z1) * 0.5
	var cy := (y0 + y1) * 0.5
	_glass_pane(node_name + "_glass", Vector3(x, cy, cz), Vector3(0.06, maxf(height - 0.05, 0.04), maxf(length - 0.05, 0.04)))
	var count := maxi(1, bays)
	for index in range(count + 1):
		var z := z0 + length * float(index) / float(count)
		_box(node_name + "_mullion_v", Vector3(x, cy, z), Vector3(0.1, height, 0.05), METAL)
	var row_count := rows if rows > 0 else (2 if height > 3.0 else 1)
	for index in range(1, row_count + 1):
		var y := y0 + height * float(index) / float(row_count + 1)
		_box(node_name + "_mullion_h", Vector3(x, y, cz), Vector3(0.1, 0.05, length), METAL)


func _sloped_railing(
	node_name: String,
	start: Vector3,
	end: Vector3,
	height: float = 1.04,
	post_spacing: float = 1.6,
	collision: bool = true
) -> void:
	# Gate 7: round 26 mm handrail over 42 mm round posts on steel shoe plates,
	# with a laminated glass infill following the slope. The old square-bar
	# picket fence turned every circulation edge into a black outline.
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var run := horizontal.length()
	if run < 0.02:
		return
	var count := maxi(2, int(ceil(run / maxf(post_spacing, 0.4))) + 1)
	for index in range(count):
		var t := float(index) / float(count - 1)
		var point := start.lerp(end, t)
		kit.cylinder(theme_props, node_name + "_post",
			Vector3(point.x, point.y + height * 0.5, point.z), 0.021, height,
			DARK_STEEL, false, Vector3.ZERO, true, 10)
		_detail(node_name + "_post_base", Vector3(point.x, point.y + 0.008, point.z),
			Vector3(0.115, 0.016, 0.115), DARK_STEEL)
	_tube_between(node_name + "_handrail", start + Vector3(0.0, height, 0.0),
		end + Vector3(0.0, height, 0.0), 0.027, BRASS)
	# Glass infill: 10 mm gap at the deck, 60 mm clear under the handrail.
	var glass_low := 0.10
	var glass_high := height - 0.10
	_sloped_panel(node_name + "_glass", start + Vector3(0.0, glass_low, 0.0),
		end + Vector3(0.0, glass_low, 0.0), 0.012, glass_high - glass_low, CASE_GLASS,
		glass_high - glass_low, false)
	if collision:
		var slope := atan2(end.y - start.y, run)
		var yaw := atan2(-horizontal.x, -horizontal.z)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope)
		var length := start.distance_to(end)
		var mid := (start + end) * 0.5 + Vector3(0.0, height * 0.5, 0.0)
		kit.add_collision_transform(mid, basis, Vector3(0.08, height, length), node_name)


func _slope_collision(
	node_name: String,
	start: Vector3,
	end: Vector3,
	width: float,
	height: float
) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var run := horizontal.length()
	if run < 0.02:
		return
	var direction := horizontal / run
	var side := Vector3(direction.z, 0.0, -direction.x)
	var slope := atan2(end.y - start.y, run)
	var yaw := atan2(-direction.x, -direction.z)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope)
	var length := start.distance_to(end)
	for sign_value: float in [-1.0, 1.0]:
		var mid := (start + end) * 0.5 + side * (width * 0.5 * sign_value) + Vector3(0.0, height * 0.5, 0.0)
		kit.add_collision_transform(mid, basis, Vector3(0.08, height, length), node_name)


## A sloped slab following an incline: stair stringers, ramp fascias, parapets.
## `top_above_line` lifts the top edge above the start-end line so the panel
## finishes the treads instead of cutting into them.
func _sloped_panel(
	node_name: String,
	start: Vector3,
	end: Vector3,
	width: float,
	depth: float,
	material_key: String,
	top_above_line: float = 0.0,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var delta := end - start
	var horizontal := Vector3(delta.x, 0.0, delta.z)
	var run := horizontal.length()
	if run < 0.02:
		return null
	var slope := atan2(delta.y, run)
	var yaw := atan2(-horizontal.x, -horizontal.z)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope)
	var mid := (start + end) * 0.5 - basis * Vector3.UP * (depth * 0.5 - top_above_line)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(width, depth, delta.length())
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = _material(material_key)
	mesh_instance.transform = Transform3D(basis, mid)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture.add_child(mesh_instance)
	return mesh_instance


func _level_rail(
	node_name: String,
	start: Vector3,
	end: Vector3,
	base_y: float,
	height: float = 1.04,
	post_spacing: float = 1.5,
	collision: bool = true,
	hero: bool = false,
	glass_pane: bool = true
) -> void:
	# Gate 7 shared railing: chamfered top cap, base plates and a laminated glass
	# infill clamped at every post. The old black picket fence is gone.
	var procedural_begin := architecture.get_child_count()
	kit.railing(node_name, start, end, height, post_spacing, METAL, base_y, collision, glass_pane)
	# Gate 9: authored steel railing replaces the straight procedural runs.
	if hero:
		_hero_level_railing(node_name, start, end, base_y, procedural_begin)


## Gate 9 hero replacement for one straight level railing: authored steel
## railing segments (railing_steel_01, 2.14 m, pivot = segment start on the
## floor, +X = run). Segments tile the run end to end: every segment carries the
## asset's 70 mm rear overhang, so `spacing / 2.14` closes the panels flush with
## no gap and no doubled posts. Only when *every* segment spawned is the
## procedural railing hidden (index range recorded before kit.railing ran);
## a missing library asset leaves the procedural build visible as fallback.
## The collision box kit.railing() already placed in the venue StaticBody3D is
## untouched, so collision count / walkable path do not change. Very short
## return rails (< 1.6 m) keep the procedural railing: squeezing a 2.14 m panel
## to < 0.75 would bunch its balusters and read as a squashed fence.
func _hero_level_railing(
	_node_name: String,
	start: Vector3,
	end: Vector3,
	base_y: float,
	procedural_begin: int
) -> void:
	var procedural_end := architecture.get_child_count()
	var delta := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := delta.length()
	if length < 1.6:
		return
	var direction := delta / length
	var yaw := rad_to_deg(atan2(-direction.z, direction.x))
	var segments := maxi(1, int(round(length / 2.1)))
	var spacing := length / float(segments)
	var segment_scale := spacing / 2.14
	var spawned: Array = []
	for index in range(segments):
		# The authored module pivots at its segment START (manifest pivot:
		# segment_start, mesh runs -0.07..+2.07 on local X), so the run is tiled
		# from `start` forward. Centring the pivot on the segment midpoint (the
		# old `(index + 0.5) / segments` lerp) shifted every run by half a panel:
		# the first metre of each guard was missing and the last panel pushed
		# through the wall / across the stair mouth.
		var point := start + direction * (spacing * float(index))
		var rail := _spawn_hero_asset(
			"railing_steel_01",
			Vector3(point.x, base_y, point.z),
			yaw,
			Vector3(segment_scale, 1.0, 1.0)
		)
		spawned.append(rail)
		if rail == null:
			# Partial spawn: hide what was placed and keep the procedural rail.
			for placed in spawned:
				if placed != null:
					placed.visible = false
			return
	for index in range(procedural_begin, procedural_end):
		var child := architecture.get_child(index)
		if child is Node3D:
			(child as Node3D).visible = false


func _light_line(node_name: String, start: Vector3, end: Vector3, thickness: float = 0.05) -> void:
	# A recessed LED slot instead of a bare glowing bar: dark channel plus a
	# warm 8 mm diffuser set 15 mm inside it.
	_recessed_linear(node_name, start, end, maxf(thickness + 0.03, 0.06), METAL)


func _parapet(prefix: String, x0: float, z0: float, x1: float, z1: float, top_y: float, height: float = 0.46) -> void:
	var mid_x := (x0 + x1) * 0.5
	var mid_z := (z0 + z1) * 0.5
	_box(prefix + "_n", Vector3(mid_x, top_y + height * 0.5, z0), Vector3(x1 - x0, height, 0.16), WHITE)
	_box(prefix + "_s", Vector3(mid_x, top_y + height * 0.5, z1), Vector3(x1 - x0, height, 0.16), WHITE)
	_box(prefix + "_w", Vector3(x0, top_y + height * 0.5, mid_z), Vector3(0.16, height, z1 - z0), WHITE)
	_box(prefix + "_e", Vector3(x1, top_y + height * 0.5, mid_z), Vector3(0.16, height, z1 - z0), WHITE)


func _wall_cap(node_name: String, start: Vector3, end: Vector3, y: float, thickness: float = 0.09) -> void:
	kit.beam_between(node_name, Vector3(start.x, y + thickness * 0.5, start.z), Vector3(end.x, y + thickness * 0.5, end.z), thickness, JOINT, false, 0.1)


func _groove_lines_x(
	node_name: String,
	x: float,
	z0: float,
	z1: float,
	y0: float,
	y1: float,
	spacing: float,
	normal_x: float
) -> void:
	var length := z1 - z0
	if length <= 0.1:
		return
	var count := int(floor(length / maxf(spacing, 0.4)))
	for index in range(count + 1):
		var z := z0 + spacing * float(index)
		if z > z1:
			break
		_box(node_name, Vector3(x + normal_x * 0.008, (y0 + y1) * 0.5, z), Vector3(0.012, y1 - y0, 0.03), JOINT, false, 0.0, false)


func _groove_lines_z(
	node_name: String,
	z: float,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	spacing: float,
	normal_z: float
) -> void:
	var length := x1 - x0
	if length <= 0.1:
		return
	var count := int(floor(length / maxf(spacing, 0.4)))
	for index in range(count + 1):
		var x := x0 + spacing * float(index)
		if x > x1:
			break
		_box(node_name, Vector3(x, (y0 + y1) * 0.5, z + normal_z * 0.008), Vector3(0.03, y1 - y0, 0.012), JOINT, false, 0.0, false)


func _groove_line_h(node_name: String, start: Vector3, end: Vector3, y: float) -> void:
	kit.beam_between(node_name, Vector3(start.x, y, start.z), Vector3(end.x, y, end.z), 0.03, JOINT, false, 0.012)


func _oriented_beam(
	parent: Node3D,
	node_name: String,
	start: Vector3,
	end: Vector3,
	width: float,
	material_key: String
) -> MeshInstance3D:
	var delta := end - start
	var length := delta.length()
	if length < 0.01:
		return null
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(width, width, length)
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = materials[material_key]
	mesh_instance.transform = Transform3D(Basis.looking_at(delta, Vector3.UP), (start + end) * 0.5)
	parent.add_child(mesh_instance)
	return mesh_instance


## A trim run along a horizontal line: used for skirting boards, nosing strips
## and recessed shadow reveals. `y` is the vertical centre of the band.
func _trim_run(
	node_name: String,
	start: Vector3,
	end: Vector3,
	y: float,
	height: float,
	thickness: float,
	material_key: String,
	offset: Vector3 = Vector3.ZERO,
	collision: bool = false
) -> MeshInstance3D:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.01:
		return null
	var yaw := rad_to_deg(atan2(-horizontal.z, horizontal.x))
	var mid := (start + end) * 0.5 + offset
	return _box(node_name, Vector3(mid.x, y, mid.z), Vector3(length, height, thickness), material_key, collision, yaw, false)


## A recessed linear light: a slot between a lower plaster lip and the ceiling
## plane, so the fixture reads as a groove in the soffit rather than a floating
## glowing tube.
func _cove(node_name: String, start: Vector3, end: Vector3, y: float, ceiling_y: float) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.2:
		return
	var yaw := rad_to_deg(atan2(-horizontal.z, horizontal.x))
	var mid := (start + end) * 0.5
	var top_height := maxf(0.04, ceiling_y - y - 0.02)
	_box(node_name + "_light", Vector3(mid.x, y, mid.z), Vector3(length, 0.04, 0.05), LIGHT, false, yaw, false)
	_box(node_name + "_lip", Vector3(mid.x, y - 0.045, mid.z), Vector3(length, 0.09, 0.17), WHITE, false, yaw, false)
	_box(node_name + "_upper", Vector3(mid.x, y + 0.02 + top_height * 0.5, mid.z), Vector3(length, top_height, 0.17), WHITE, false, yaw, false)


## White soffit panel under a structural slab, inset from the slab edge so the
## concrete edge reads as a shadow reveal instead of a black line.
func _soffit(node_name: String, rect: Rect2, underside_y: float, material_key: String = WHITE) -> MeshInstance3D:
	return kit.ceiling_rect(node_name, rect, underside_y, 0.05, material_key)


func _skirting(node_name: String, start: Vector3, end: Vector3, y: float = 0.0) -> void:
	# 12 cm painted board with a 3 cm shadow gap at the floor; the board sits
	# 2.5 cm proud of the wall face so it catches the fill light. No collision:
	# a 12 cm board must never become a step the visitor can trip on.
	_trim_run(node_name + "_gap", start, end, y + 0.022, 0.044, 0.012, JOINT, Vector3.ZERO)
	_trim_run(node_name + "_board", start, end, y + 0.104, 0.12, 0.028, PANEL, Vector3.ZERO)


## Gate 8 near-human mouldings: a stone cap over the shared 9 cm skirting plus a
## slim waist moulding at 0.90 m on the two atrium walls. Every run sits on a
## finished wall face and is split at the ground-floor openings, so the profile
## never crosses a doorway. Built from the shared molding_run primitive.
func _add_wall_mouldings(material_key: String) -> void:
	var faces: Array = [
		# [wall face x, run start z, run end z]
		[-5.84, 7.85, -4.45],   # atrium west face, split at the wing door
		[-5.84, -7.55, -11.85],
		[5.84, 1.05, 7.85],     # atrium east face, split at the wing door
		[5.84, -11.85, -1.95],
		[6.16, 7.85, 1.05],     # east hall side of the same wall
		[6.16, -1.95, -11.85],
		[-6.16, -4.45, 7.85],   # west hall side of its east wall
		[-6.16, -11.85, -7.55],
	]
	for spec: Array in faces:
		var x := float(spec[0])
		var z0 := float(spec[1])
		var z1 := float(spec[2])
		kit.molding_run(architecture, "base_cap", Vector3(x, 0.0, z0), Vector3(x, 0.0, z1),
			0.07, 0.030, material_key, 0.09)
	for index in range(4):
		var waist: Array = faces[index]
		var waist_x := float(waist[0])
		var waist_z0 := float(waist[1])
		var waist_z1 := float(waist[2])
		kit.molding_run(architecture, "waist_moulding", Vector3(waist_x, 0.0, waist_z0), Vector3(waist_x, 0.0, waist_z1),
			0.06, 0.026, material_key, 0.90)



func _multimesh_props(
	node_name: String,
	mesh: Mesh,
	material_key: String,
	transforms: Array[Transform3D]
) -> MultiMeshInstance3D:
	var instance: MultiMeshInstance3D = kit.multimesh(node_name, mesh, material_key, transforms)
	architecture.remove_child(instance)
	theme_props.add_child(instance)
	return instance


# ---------------------------------------------------------------------------
# Gate 7 detail helpers: opening linings, paving inlays, round-tube rails,
# visible luminaires, wall-art dressing and planting.
# ---------------------------------------------------------------------------


## Material lookup that never returns null and never mutates the library.
func _material(material_key: String, fallback: String = WHITE) -> Material:
	var resolved: Material = materials.get(material_key, null)
	if resolved != null:
		return resolved
	return materials.get(fallback, materials.get("plaster"))


## Detail box with a resolved material (thin inlays where a chamfer would break
## the 3 mm profile: shadow gaps, lens strips, floor joints).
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


## Chamfered detail box parented to the given root (furniture reads better with
## a broken edge under grazing light).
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


## Horizontal round tube between two points: handrail. CylinderMesh points along
## +Y, so the basis first lays it on local +Z, then `looking_at` aims it.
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


## Thin horizontal recessed shadow gap on a wall face (dado datum line).
func _recess_line(node_name: String, start: Vector3, end: Vector3, y: float) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.2:
		return
	var yaw := rad_to_deg(atan2(-horizontal.z, horizontal.x))
	var mid := (start + end) * 0.5
	_detail(node_name, Vector3(mid.x, y, mid.z), Vector3(length, 0.016, 0.012), JOINT, yaw)


## Floor joint / inlay: 6 mm proud, 18-24 mm wide. The old joints were 12 mm
## tall boxes whose vertical faces went pure black and read as taped lines.
func _paving_joint(
	node_name: String,
	position: Vector3,
	size: Vector3,
	material_key: String = JOINT
) -> void:
	_detail(node_name, Vector3(position.x, 0.0028, position.z), Vector3(size.x, 0.006, size.z), material_key)


## Thin dark-metal lining on a wall opening: 22 mm edge on both wall faces plus
## a 20 mm return into the reveal. Replaces the thick painted black architrave.
##
## Gate 9 hero scope note: the authored casing_door_01 (1.108 x 2.185 m,
## opening_center) and casing_window_01 (1.708 x 1.415 m, sill_center) are
## deliberately NOT substituted here. This venue has no door_frame()/window_frame()
## call at all: every opening is either a 2.8-3.2 m portal or a 0.7-1.2 m full-
## height slot (a_east 3.0x3.2, a_south slot 0.9x6.3, b_west 3.0x3.2 / 1.8x2.8,
## atrium slots 0.7x7.4, cased west slots 1.2x3.2 and 1.2x1.6). Fitting the
## 1.1x2.2 door casing or the 1.7x1.4 window casing would need 1.8-3.2x
## non-uniform stretch (or a fake frame inside a 3.2 m portal) and would fight
## the 22 mm flush lining language, so the procedural lining stays.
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


## Lining helper that resolves an opening from the same run/offset contract as
## `wall_with_openings`, so the trim can never drift away from the hole.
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


## Visible recessed linear luminaire: aluminium channel with a warm diffuser
## slot. Replaces the bare glowing bar that used to float in the room.
func _recessed_linear(
	node_name: String,
	start: Vector3,
	end: Vector3,
	channel: float = 0.07,
	material_key: String = METAL
) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.2:
		return
	var yaw := atan2(-horizontal.z, horizontal.x)
	var mid := (start + end) * 0.5
	# Housing: a shallow metal channel flush with the soffit.
	kit.beam_between(node_name + "_body", start, end, channel * 0.72, material_key, false, channel)
	# Diffuser: 8 mm warm slot recessed 36 mm under the channel centre.
	kit.detail_box(theme_props, node_name + "_diffuser",
		Vector3(mid.x, mid.y - 0.036, mid.z), Vector3(length - 0.06, 0.008, channel * 0.46),
		DIFFUSER, Vector3(0.0, yaw, 0.0), false, false)


## Suspended linear luminaire: slim aluminium body, warm diffuser and two rod
## suspensions. Used where the fixture hangs into the space.
func _suspended_linear(
	node_name: String,
	start: Vector3,
	end: Vector3,
	drop: float = 0.9,
	body_scale: float = 1.0
) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.3:
		return
	var body_y := start.y - drop
	var from := Vector3(start.x, body_y, start.z)
	var to := Vector3(end.x, body_y, end.z)
	kit.beam_between(node_name + "_body", from, to, 0.05 * body_scale, WHITE_PAINT, false, 0.08 * body_scale)
	kit.detail_box(theme_props, node_name + "_diffuser",
		Vector3((from.x + to.x) * 0.5, body_y - 0.03 * body_scale, (from.z + to.z) * 0.5),
		Vector3(length - 0.08, 0.012, 0.045 * body_scale), DIFFUSER,
		Vector3(0.0, atan2(-horizontal.z, horizontal.x), 0.0), false, false)
	for t: float in [0.18, 0.82]:
		var point := start.lerp(end, t)
		kit.cylinder(theme_props, node_name + "_stem", Vector3(point.x, point.y - drop * 0.5, point.z),
			0.008, drop, DARK_STEEL, false, Vector3.ZERO, false, 6)


## Track run with aimed visible heads. The heads share the spot lights' aim so
## the fixture geometry always points where the light actually goes.
func _track_run(
	node_name: String,
	start: Vector3,
	end: Vector3,
	targets: Array[Vector3],
	track_material: String = DARK_STEEL
) -> void:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.3:
		return
	kit.beam_between(node_name + "_track", start, end, 0.038, track_material, false, 0.045)
	var count := maxi(1, targets.size())
	for index in range(count):
		var t := (float(index) + 0.5) / float(count)
		var point := start.lerp(end, t)
		var target: Vector3 = targets[clampi(index, 0, targets.size() - 1)]
		_aimed_track_head(node_name + "_head", point, target)


## One visible track head aimed from `position` at `target`.
func _aimed_track_head(node_name: String, position: Vector3, target: Vector3) -> void:
	var direction := (target - position)
	if direction.length() < 0.05:
		direction = Vector3.DOWN
	direction = direction.normalized()
	var head: Node3D = kit.light_fixture(theme_props, node_name, position, "track_spot", DARK_STEEL, LENS, 0.0, 1.0)
	head.transform = Transform3D(
		Basis.looking_at(direction, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), position)


## Ceiling grille / louvre: batched slats under a soffit (bridge underside).
func _ceiling_grille(
	node_name: String,
	rect: Rect2,
	underside_y: float,
	spacing: float = 0.16,
	slat_width: float = 0.07,
	material_key: String = SLAT
) -> void:
	var size_x := maxf(rect.size.x, 0.2)
	var size_z := maxf(rect.size.y, 0.2)
	var count := maxi(2, int(floor(size_z / maxf(spacing, 0.06))) + 1)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size_x, 0.018, slat_width)
	var transforms: Array[Transform3D] = []
	for index in range(count):
		var z := rect.position.y + slat_width * 0.5 + float(index) * (size_z - slat_width) / float(count - 1)
		transforms.append(Transform3D(Basis.IDENTITY,
			Vector3(rect.position.x + size_x * 0.5, underside_y - 0.012, z)))
	_multimesh_props(node_name, mesh, material_key, transforms)


## Rectangular stone planter: chamfered body, shadow-gap base, stone cap, soil
## and sparse leaf-card planting. Replaces the plain white box.
func _rect_planter(
	node_name: String,
	base: Vector3,
	size: Vector2,
	seed: int,
	pot_material: String = WHITE,
	cap_material: String = STONE_TRIM
) -> void:
	var height := 0.46
	# Body sits on a 30 mm recessed base, so the planter never meets the floor
	# with a raw edge.
	_chamfer(node_name + "_plinth", base + Vector3(0.0, 0.02, 0.0),
		Vector3(size.x - 0.10, 0.04, size.y - 0.10), STONE_BASE, 0.008)
	_chamfer(node_name + "_body", base + Vector3(0.0, height * 0.5 + 0.03, 0.0),
		Vector3(size.x, height - 0.06, size.y), pot_material, 0.012)
	# Cap is a rim, not a lid: four stone bands leave the soil recessed 40 mm, so
# the planter reads as a vessel and the planting can spill over the edge.
	var rim_w := 0.09
	for face: float in [-1.0, 1.0]:
		_chamfer(node_name + "_rim", base + Vector3(face * (size.x * 0.5 - rim_w * 0.5 + 0.03), height + 0.02, 0.0),
			Vector3(rim_w, 0.05, size.y + 0.06), cap_material, 0.006)
		_chamfer(node_name + "_rim", base + Vector3(0.0, height + 0.02, face * (size.y * 0.5 - rim_w * 0.5 + 0.03)),
			Vector3(size.x - rim_w * 2.0 + 0.06, 0.05, rim_w), cap_material, 0.006)
	_detail(node_name + "_soil", base + Vector3(0.0, height - 0.015, 0.0),
		Vector3(size.x - 0.20, 0.02, size.y - 0.20), SOIL)
	# Recessed warm LED slot under the rim: the mass reads as a lit planter
	# instead of a dark box standing in the tree's own shadow.
	for face: float in [-1.0, 1.0]:
		_detail(node_name + "_led", base + Vector3(0.0, height - 0.008, face * (size.y * 0.5 - 0.005)),
			Vector3(size.x - 0.08, 0.012, 0.012), LIGHT)
		_detail(node_name + "_led", base + Vector3(face * (size.x * 0.5 - 0.005), height - 0.008, 0.0),
			Vector3(0.012, 0.012, size.y - 0.08), DIFFUSER)
	# Sparse tufts instead of dense green blobs: three or four shrubs read as a
	# planted bed, one big sphere reads as a plastic bush.
	var tuft_count := 4 if size.x * size.y > 1.4 else 3
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for index in range(tuft_count):
		var angle := TAU * float(index) / float(tuft_count) + rng.randf_range(-0.35, 0.35)
		var radius := minf(size.x, size.y) * 0.28
		var tuft := Vector3(cos(angle) * radius, height + 0.03, sin(angle) * radius)
		kit.shrub(node_name + "_tuft", base + tuft, minf(size.x, size.y) * 0.26,
			0.42 + rng.randf_range(0.0, 0.16), 44,
			LEAF_CARD if index % 2 == 0 else LEAF_CARD_LIGHT, seed + index * 7)
	# Gate 9: authored stone planter replaces body/rim/soil/LED meshes; the
	# sparse shrub tufts stay (planting is not part of the planter asset).
	for suffix in ["_plinth", "_body", "_rim", "_soil", "_led"]:
		_hide_by_prefix(node_name + suffix)
	_spawn_hero_asset("planter_stone_01", base, 0.0, Vector3(size.x / 0.81, height / 0.53, size.y / 0.81))


## Slim indoor tree: tapered trunk, three tiers of thin branches and a layered,
## sparse leaf-card canopy. The shared `tree()` builds a round canopy on a bare
## stick which read as a lollipop in the north court.
func _slender_tree(node_name: String, base: Vector3, height: float, spread: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var trunk_height := height * 0.58
	kit.detail_cylinder(theme_props, node_name + "_trunk", base + Vector3(0.0, trunk_height * 0.5, 0.0),
		0.045, 0.10, trunk_height, BARK, Vector3.ZERO, true, 10)
	# Root flare: three short angled stems keep the base from looking cut off.
	for index in range(3):
		var angle := TAU * float(index) / 3.0 + rng.randf_range(-0.4, 0.4)
		var root_mid := base + Vector3(cos(angle) * 0.10, 0.045, sin(angle) * 0.10)
		_tube_between(node_name + "_root", root_mid,
			base + Vector3(cos(angle) * 0.24, 0.22, sin(angle) * 0.24), 0.032, BARK)
	# Branches in three tiers: lower/wide, middle, top/narrow.
	var cluster_centers: Array[Vector3] = []
	var tiers: Array[Dictionary] = [
		{"y": 0.60, "radius": 1.0, "count": 4, "lift": 0.10},
		{"y": 0.76, "radius": 0.78, "count": 4, "lift": 0.12},
		{"y": 0.91, "radius": 0.42, "count": 3, "lift": 0.06},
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
			_tube_between(node_name + "_branch", fork, tip, 0.022, BARK)
			cluster_centers.append(tip)
	# Leaf cards: two greens, size 0.20 x 0.28, hung sparsely around every branch
	# tip plus a soft interior fill so the crown has depth without a solid ball.
	var dark_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	var leaf_count := 190
	for index in range(leaf_count):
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
		_multimesh_props(node_name + "_leaves", leaf_mesh, LEAF_CARD, dark_transforms)
	if not light_transforms.is_empty():
		_multimesh_props(node_name + "_leaves_light", leaf_mesh, LEAF_CARD_LIGHT, light_transforms)


## Ground uplight fixture: visible body plus the warm wash light it feeds.
func _uplit_fixture(node_name: String, base: Vector3, energy: float, range_m: float, accent: bool = true) -> void:
	kit.light_fixture(theme_props, node_name, base, "uplight", DARK_STEEL, LENS, 0.0, 1.0)
	# Slight lean keeps look_at away from the degenerate straight-up axis.
	add_spot(node_name + "_wash", base + Vector3(0.0, 0.19, 0.0),
		base + Vector3(0.16, 3.6, -0.10), energy, range_m, 42.0,
		Color(1.0, 0.86, 0.66), false, accent)


## Deferred pass that dresses the shared exhibit displays: hide the thick walnut
## frame assembly the shared builder emits and replace it with a 45 mm frame, a
## recessed mounting box and a small label plate. Only this venue's instances are
## touched; anchors, collision and interaction boxes stay where they are.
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
		# The shared builder puts wall paintings at local z = -0.205 and
		# freestanding prints at z = -0.085; that offset is the reliable way to
		# tell the two display builds apart.
		var wall_mounted := plane.position.z < -0.15
		var art_center: Vector3 = plane.position
		var title := String(display.get_meta("exhibit_title", ""))
		# Hide the shared thick frame / brass bevel / wide walnut plaque. The
		# canvas plane itself stays: it carries the real artwork texture.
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
		var frame_z := -0.195 if wall_mounted else -0.095
		var frame_depth := 0.04
		var frame_back := frame_z + frame_depth * 0.5
		var mount_back := 0.02 if wall_mounted else 0.03
		# Mounting box: milled plaster shadow box that fills the gap between the
		# wall (or the base) and the artwork. Its face stops 10 mm behind the
		# frame, which is the rebate line the task asks for.
		var mount_front := frame_back + 0.010
		_chamfer("art_mount_box", Vector3(0.0, art_center.y, (mount_back + mount_front) * 0.5),
			Vector3(art_size.x + 0.16, art_size.y + 0.16, absf(mount_back - mount_front)),
			WHITE, 0.006, 0.0, group, false)
		# 45 mm fine frame, 40 mm deep, front 10 mm proud of the canvas so the
		# painting sits in a rebate instead of on a thick wood box.
		kit.frame(group, "art_frame", Vector3(0.0, art_center.y, frame_z),
			art_size + Vector2(0.09, 0.09), frame_depth, 0.045, DARK_STEEL, 0.0, "")
		# Label plate: small stone card with a brass edge, set under the frame's
		# lower right corner instead of a 1.5 m plaque under the whole painting.
		var plate_y: float = art_center.y - art_size.y * 0.5 - 0.20
		var plate_x: float = art_size.x * 0.5 - 0.25
		var plate_z := frame_z - 0.01
		_detail_plate(group, plate_x, plate_y, plate_z, title)
		# Picture light: slim dark bar on two arms over the frame's top rail.
		var light_y: float = art_center.y + art_size.y * 0.5 + 0.115
		var light_width: float = minf(art_size.x * 0.72, 1.25)
		_chamfer("art_light_bar", Vector3(0.0, light_y, frame_z - 0.05),
			Vector3(light_width, 0.038, 0.075), DARK_STEEL, 0.006, 0.0, group, false)
		_detail("art_light_lens", Vector3(0.0, light_y - 0.026, frame_z - 0.05),
			Vector3(light_width - 0.05, 0.01, 0.05), DIFFUSER, 0.0, group)
		for side: float in [-1.0, 1.0]:
			_detail("art_light_arm", Vector3(side * light_width * 0.42, light_y + 0.06, frame_z + 0.02),
				Vector3(0.028, 0.028, 0.16), DARK_STEEL, 0.0, group)


## Small stand-off label plate under a wall painting.
func _detail_plate(parent: Node3D, x: float, y: float, z: float, title: String) -> void:
	_chamfer("art_label_plate", Vector3(x, y, z), Vector3(0.44, 0.16, 0.022), STONE_TRIM, 0.004, 0.0, parent, false)
	_detail("art_label_edge", Vector3(x, y - 0.085, z - 0.002), Vector3(0.46, 0.012, 0.026), BRASS, 0.0, parent)
	if title.is_empty():
		return
	var label: Label3D = kit.label(parent, "art_label_text", title.left(14) if title.length() > 14 else title,
		FONT, Vector3(x, y + 0.012, z - 0.016), 180.0, 30, 0.0016,
		Color(0.16, 0.15, 0.135), Color(0.0, 0.0, 0.0, 0.0), 0)
	label.no_depth_test = false


# ---------------------------------------------------------------------------
# Ground: two slabs, the atrium and the open-air courts.
# ---------------------------------------------------------------------------


func _build_ground() -> void:
	kit.floor_rect("a_ground_slab", Rect2(A_X0, A_Z0, A_X1 - A_X0, A_Z1 - A_Z0), 0.0, 0.4, MICRO)
	kit.floor_rect("b_ground_slab", Rect2(B_X0, B_Z0, B_X1 - B_X0, B_Z1 - B_Z0), 0.0, 0.4, MICRO)
	kit.floor_rect("atrium_slab", Rect2(AT_X0, AT_Z0, AT_X1 - AT_X0, AT_Z1 - AT_Z0), 0.0, 0.4, STONE)
	kit.floor_rect("entry_plaza_slab", Rect2(AT_X0, AT_Z1, 12.0, 9.2), 0.0, 0.4, STONE)
	kit.floor_rect("south_terrace_slab", Rect2(B_X0, B_Z1, B_X1 - B_X0, 3.2), 0.0, 0.4, STONE)
	kit.floor_rect("north_court_slab", Rect2(AT_X0, -18.0, 12.0, 6.0), 0.02, 0.4, STONE)
	# Paving joints: thin 6 mm inlays instead of the old 12 mm tall near-black
	# boxes. Large terrazzo fields stay quiet; brass lines mark the main axis.
	for z: float in [-6.0, -2.0, 2.0, 6.0]:
		_paving_joint("atrium_paving_joint", Vector3(0.0, 0.0, z), Vector3(11.8, 0.0, 0.018))
	for x: float in [-3.0, 3.0]:
		_paving_joint("atrium_paving_joint", Vector3(x, 0.0, -2.0), Vector3(0.018, 0.0, 19.8))
	for z: float in [10.4, 12.6, 14.8]:
		_paving_joint("plaza_paving_joint", Vector3(0.0, 0.0, z), Vector3(11.8, 0.0, 0.022))
	for x: float in [-2.0, 2.0]:
		_paving_joint("plaza_paving_joint", Vector3(x, 0.0, 12.6), Vector3(0.022, 0.0, 9.0))
	_paving_joint("terrace_paving_joint", Vector3(12.5, 0.0, 15.2), Vector3(12.8, 0.0, 0.022))
	for x: float in [-4.0, 0.0, 4.0]:
		_paving_joint("court_paving_joint", Vector3(x, 0.012, -15.0), Vector3(0.018, 0.0, 5.9))
	# Brass axis inlays: two long lines down the atrium, a stone border around the
	# entry plaza and a dark inlay frame around the court tree bed.
	kit.floor_inset(architecture, "atrium_floor_border", Rect2(-5.86, -11.86, 11.72, 19.72), 0.0, 0.10, 0.012, STONE_TRIM)
	kit.floor_inset(architecture, "plaza_floor_border", Rect2(-5.86, 8.06, 11.72, 9.0), 0.0, 0.09, 0.012, STONE_TRIM)
	for x: float in [-3.0, 3.0]:
		_detail("atrium_brass_axis", Vector3(x, 0.004, -2.0), Vector3(0.014, 0.008, 19.6), BRASS)
	# Thresholds at the big openings.
	_box("atrium_south_threshold", Vector3(0.0, 0.012, AT_Z1), Vector3(9.2, 0.024, 0.26), DARK_STEEL)
	_box("atrium_north_threshold", Vector3(-2.0, 0.024, AT_Z0), Vector3(5.0, 0.024, 0.4), WHITE)
	_box("a_door_threshold", Vector3(-6.0, 0.012, -6.0), Vector3(0.32, 0.024, 2.9), DARK_STEEL)
	_box("b_door_threshold", Vector3(6.0, 0.012, -0.5), Vector3(0.32, 0.024, 2.9), DARK_STEEL)


# ---------------------------------------------------------------------------
# Volume A: the low white bar (west), with a double-height north hall and an
# oak mezzanine over its southern half.
# ---------------------------------------------------------------------------


func _build_volume_a() -> void:
	# North facade: one long ribbon window in a blank white field.
	kit.wall_with_openings(
		"a_north_wall", Vector3(A_X0, 0.0, A_Z0), Vector3(A_X1, 0.0, A_Z0), A_ROOF, 0.4, WHITE,
		[{"offset": 3.0, "width": 7.0, "bottom": 4.6, "top": 6.2}]
	)
	_glaze_x("a_north_window", A_Z0, -16.5, -9.5, 4.6, 6.2, 4)
	# West facade: two full-height slots, one at ground and one at mezzanine.
	kit.wall_with_openings(
		"a_west_wall", Vector3(A_X0, 0.0, A_Z0), Vector3(A_X0, 0.0, A_Z1), A_ROOF, 0.4, WHITE,
		[
			{"offset": 4.0, "width": 1.2, "bottom": 0.8, "top": 4.0},
			{"offset": 18.0, "width": 1.2, "bottom": 4.8, "top": 6.4},
		]
	)
	_glaze_z("a_west_slot_low", A_X0, -12.0, -10.8, 0.8, 4.0, 1, 2)
	_glaze_z("a_west_slot_up", A_X0, 2.0, 3.2, 4.8, 6.4, 1, 2)
	# South facade: a wide ribbon window over the mezzanine plus a full-height
	# slot at the east corner that peeks into the double-height hall.
	kit.wall_with_openings(
		"a_south_wall", Vector3(A_X0, 0.0, A_Z1), Vector3(A_X1, 0.0, A_Z1), A_ROOF, 0.4, WHITE,
		[
			{"offset": 1.0, "width": 11.0, "bottom": 5.4, "top": 6.4},
			{"offset": 12.3, "width": 0.9, "bottom": 0.3, "top": 6.6},
		]
	)
	_line_opening("a_south_slot_trim", Vector3(A_X0, 0.0, A_Z1), Vector3(A_X1, 0.0, A_Z1), 12.3, 0.9, 0.3, 6.6, 0.4)
	_glaze_x("a_south_window", A_Z1, -18.5, -7.5, 5.4, 6.4, 5, 1)
	_glaze_x("a_south_slot", A_Z1, -7.2, -6.3, 0.3, 6.6, 1, 3)
	# East wall: the tall face that draws the atrium section. Two layers plus a
	# clerestory band above the lower roof.
	kit.wall_segment("a_east_wall_court", Vector3(A_X1, 0.0, A_Z0), Vector3(A_X1, 0.0, AT_Z0), A_ROOF, 0.32, WHITE, true)
	kit.wall_with_openings(
		"a_east_wall_low", Vector3(A_X1, 0.0, AT_Z0), Vector3(A_X1, 0.0, A_Z1), 7.0, 0.32, WHITE,
		[
			{"offset": 4.5, "width": 3.0, "bottom": 0.0, "top": 3.2},
			{"offset": 12.5, "width": 3.0, "bottom": 4.9, "top": 6.4},
			# The bridge portal stops 12 cm *below* the deck: two coplanar faces
			# at 4.0 m used to z-fight along the whole bridge threshold.
			{"offset": 16.0, "width": 2.8, "bottom": 3.88, "top": 6.8},
		],
		true, "stone_base", ""
	)
	# 22 mm dark-steel linings give the door and the bridge portal a crisp edge
	# instead of the thick painted black architrave the reviewer flagged.
	_line_opening("a_east_door_trim", Vector3(A_X1, 0.0, AT_Z0), Vector3(A_X1, 0.0, A_Z1), 4.5, 3.0, 0.0, 3.2, 0.32)
	_line_opening("a_east_window_trim", Vector3(A_X1, 0.0, AT_Z0), Vector3(A_X1, 0.0, A_Z1), 12.5, 3.0, 4.9, 6.4, 0.32)
	_line_opening("a_east_bridge_trim", Vector3(A_X1, 0.0, AT_Z0), Vector3(A_X1, 0.0, A_Z1), 16.0, 2.8, 3.88, 6.8, 0.32)
	_glaze_z("a_east_window", A_X1, 0.5, 3.5, 4.9, 6.4, 1, 1)
	kit.wall_segment("a_east_wall_mid", Vector3(A_X1, 7.0, AT_Z0), Vector3(A_X1, 7.0, AT_Z1), 0.8, 0.32, WHITE, true)
	kit.wall_with_openings(
		"a_east_clerestory", Vector3(A_X1, 7.8, AT_Z0), Vector3(A_X1, 7.8, AT_Z1), 1.8, 0.32, WHITE,
		[{"offset": 1.0, "width": 17.0, "bottom": 0.25, "top": 1.55}]
	)
	_glaze_z("a_east_clerestory_glazing", A_X1, -11.0, 6.0, 8.05, 9.35, 8, 1)
	# Oak mezzanine slab over the southern half.
	kit.floor_rect("a_upper_slab", Rect2(A_X0, 0.0, A_X1 - A_X0, 8.0), L1, 0.3, OAK_FLOOR)
	# Gate 9: authored steel railing (railing_steel_01) replaces the mezzanine
	# pickets. The procedural build (posts, mid rail) is hidden when every hero
	# segment spawns; collision still comes from the same kit call.
	_level_rail("a_upper_rail_west", Vector3(A_X0 + 0.18, 0.0, 0.12), Vector3(-10.6, 0.0, 0.12), L1, 1.04, 1.5, true, true, false)
	_level_rail("a_upper_rail_east", Vector3(-8.4, 0.0, 0.12), Vector3(A_X1 - 0.18, 0.0, 0.12), L1, 1.04, 1.5, true, true, false)
	# The stair drops from the mezzanine's north edge into the tall hall. The
	# structural mass is white concrete; oak tread caps and a low stringer wall
	# finish the sides so the stack of step boxes no longer reads as raw blocks.
	var stair_bottom := Vector3(-9.5, 0.02, -5.2)
	var stair_top := Vector3(-9.5, L1 + 0.02, 0.0)
	var stair_tread := 5.2 / 20.0
	var stair_riser := 4.0 / 20.0
	kit.stair("a_mezz_stair", stair_bottom, Vector3(0.0, 0.0, 1.0), 2.2, 5.2, 4.0, 20, WHITE, true, "")
	for index in range(20):
		var tread_y: float = stair_bottom.y + stair_riser * float(index + 1)
		# Oak tread cap stops 40 mm short of the riser so the kit's 12 mm dark
		# anti-slip nosing stays visible as a real strip instead of z-fighting
		# the cap.
		_box(
			"stair_tread_cap",
			Vector3(-9.5, tread_y - 0.013, stair_bottom.z + stair_tread * (float(index) + 0.5) + 0.02),
			Vector3(2.24, 0.03, stair_tread - 0.04), OAK, false, 0.0, false
		)
		# 8 mm brass edge band on the exposed tread end.
		_detail("stair_tread_band",
			Vector3(-8.373, tread_y + 0.001, stair_bottom.z + stair_tread * (float(index) + 0.5) + 0.02),
			Vector3(0.010, 0.008, stair_tread - 0.04), BRASS)
	# Low stringer walls close the stepped sides (踢面收边) and carry the rail.
	for side: float in [-1.0, 1.0]:
		_sloped_panel(
			"stair_stringer", stair_bottom + Vector3(side * 1.19, 0.0, 0.0), stair_top + Vector3(side * 1.19, 0.0, 0.0),
			0.16, 0.62, WHITE, 0.05
		)
		# Dark steel stringer edge: the stacked step boxes used to die into a
		# black wedge on the open side.
		_sloped_panel(
			"stair_stringer_edge", stair_bottom + Vector3(side * 1.13, 0.0, 0.0), stair_top + Vector3(side * 1.13, 0.0, 0.0),
			0.035, 0.07, DARK_STEEL, 0.02, false
		)
	_sloped_railing("stair_rail_w", Vector3(-10.6, 0.0, -5.2), Vector3(-10.6, 4.0, 0.0), 1.02, 1.3, true)
	_sloped_railing("stair_rail_e", Vector3(-8.4, 0.0, -5.2), Vector3(-8.4, 4.0, 0.0), 1.02, 1.3, true)
	# Metal nosing where the stair meets the mezzanine slab.
	_box("stair_top_nosing", Vector3(-9.5, L1 + 0.021, 0.0), Vector3(2.24, 0.022, 0.1), DARK_STEEL)
	# A black steel balustrade line along the mezzanine slab edge, split at the
	# stair mouth so no beam runs through the top step. The fascia is slim and
	# carries a recessed light slot instead of a 20 cm black band.
	kit.beam_between("a_upper_slab_edge_w", Vector3(A_X0, L1 - 0.10, -0.03), Vector3(-10.72, L1 - 0.10, -0.03), 0.10, DARK_STEEL, false, 0.08)
	kit.beam_between("a_upper_slab_edge_e", Vector3(-8.28, L1 - 0.10, -0.03), Vector3(A_X1, L1 - 0.10, -0.03), 0.10, DARK_STEEL, false, 0.08)
	_light_line("a_mezz_edge_light_w", Vector3(A_X0 + 0.4, L1 - 0.19, 0.14), Vector3(-10.8, L1 - 0.19, 0.14), 0.03)
	_light_line("a_mezz_edge_light_e", Vector3(-8.2, L1 - 0.19, 0.14), Vector3(A_X1 - 0.4, L1 - 0.19, 0.14), 0.03)


# ---------------------------------------------------------------------------
# Volume B: the tall white bar (east), double-height south lobby and a 6.4 m
# upper hall that carries the bridge and two linear skylights.
# ---------------------------------------------------------------------------


func _build_volume_b() -> void:
	# North facade: a tall window into the upper hall, plus a ground slot.
	kit.wall_with_openings(
		"b_north_wall", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X1, 0.0, B_Z0), B_ROOF, 0.4, WHITE,
		[
			{"offset": 3.0, "width": 7.0, "bottom": 5.6, "top": 8.6},
			{"offset": 12.0, "width": 0.9, "bottom": 0.8, "top": 3.6},
		]
	)
	_glaze_x("b_north_window", B_Z0, 9.0, 16.0, 5.6, 8.6, 5, 2)
	_glaze_x("b_north_slot", B_Z0, 18.0, 18.9, 0.8, 3.6, 1, 2)
	# East facade: high window, two ground slots.
	kit.wall_with_openings(
		"b_east_wall", Vector3(B_X1, 0.0, B_Z0), Vector3(B_X1, 0.0, B_Z1), B_ROOF, 0.4, WHITE,
		[
			{"offset": 2.0, "width": 8.0, "bottom": 6.0, "top": 8.4},
			{"offset": 12.0, "width": 0.9, "bottom": 0.6, "top": 3.4},
			{"offset": 17.0, "width": 0.9, "bottom": 0.6, "top": 3.4},
		]
	)
	_glaze_z("b_east_window", B_X1, -10.0, -2.0, 6.0, 8.4, 6, 2)
	_glaze_z("b_east_slot_a", B_X1, 0.0, 0.9, 0.6, 3.4, 1, 2)
	_glaze_z("b_east_slot_b", B_X1, 5.0, 5.9, 0.6, 3.4, 1, 2)
	# South facade: a full-height glazed lobby wall.
	_box("b_south_sill", Vector3(12.5, 0.08, B_Z1), Vector3(B_X1 - B_X0, 0.16, 0.4), WHITE)
	_box("b_south_head", Vector3(12.5, B_ROOF - 0.3, B_Z1), Vector3(B_X1 - B_X0, 0.6, 0.4), WHITE)
	_box("b_south_pier_w", Vector3(6.5, B_ROOF * 0.5, B_Z1), Vector3(1.0, B_ROOF, 0.4), WHITE, true)
	_box("b_south_pier_e", Vector3(18.6, B_ROOF * 0.5, B_Z1), Vector3(0.8, B_ROOF, 0.4), WHITE, true)
	_glass_pane("b_south_glass", Vector3(12.55, 5.2, B_Z1), Vector3(11.1, 10.0, 0.06))
	for index in range(7):
		var x := 7.0 + 11.1 * float(index) / 6.0
		_box("b_south_mullion", Vector3(x, 5.2, B_Z1), Vector3(0.06, 10.0, 0.1), METAL)
	for y: float in [3.3, 6.4, 9.2]:
		_box("b_south_mullion_h", Vector3(12.55, y, B_Z1), Vector3(11.1, 0.05, 0.1), METAL)
	# Two deep white fins break the glass wall into a shaded, layered facade.
	# Offset 0.48 (not 0.42): the old 0.9 m fin depth put the fin back face
	# exactly on the glass back plane (B_Z1 - 0.03), so a 0.4 x 10 m band
	# shimmered on the glass behind every fin while walking the plaza.
	for x: float in [9.2, 14.6]:
		_box("b_south_fin", Vector3(x, B_ROOF * 0.5, B_Z1 + 0.48), Vector3(0.4, B_ROOF, 0.9), WHITE, false)
	# West facade, atrium side: low wall with three openings, glazed upper band.
	kit.wall_with_openings(
		"b_west_low", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X0, 0.0, AT_Z1), 7.0, 0.32, WHITE,
		[
			{"offset": 7.0, "width": 1.8, "bottom": 4.0, "top": 6.8},
			{"offset": 10.0, "width": 3.0, "bottom": 0.0, "top": 3.2},
			# Ramp landing portal: sill lowered under the landing slab so the oak
			# deck never shares a plane with the wall.
			{"offset": 16.0, "width": 2.8, "bottom": 3.88, "top": 6.8},
		],
		true, "stone_base", ""
	)
	_line_opening("b_west_window_trim", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X0, 0.0, AT_Z1), 7.0, 1.8, 4.0, 6.8, 0.32)
	_line_opening("b_west_door_trim", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X0, 0.0, AT_Z1), 10.0, 3.0, 0.0, 3.2, 0.32)
	_line_opening("b_west_ramp_trim", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X0, 0.0, AT_Z1), 16.0, 2.8, 3.88, 6.8, 0.32)
	kit.wall_with_openings(
		"b_west_upper", Vector3(B_X0, 7.0, B_Z0), Vector3(B_X0, 7.0, AT_Z1), 3.8, 0.32, WHITE,
		[{"offset": 0.5, "width": 17.5, "bottom": 0.3, "top": 3.5}]
	)
	_glaze_z("b_west_upper_glazing", B_X0, -11.5, 6.0, 7.3, 10.5, 8, 1)
	# Lobby's west facade towards the entrance plaza.
	_box("b_lobby_sill", Vector3(B_X0, 0.08, 11.0), Vector3(0.4, 0.16, 6.0), WHITE)
	_box("b_lobby_head", Vector3(B_X0, B_ROOF - 0.3, 11.0), Vector3(0.4, 0.6, 6.0), WHITE)
	_box("b_lobby_pier_s", Vector3(B_X0, B_ROOF * 0.5, 13.7), Vector3(0.4, B_ROOF, 0.6), WHITE, true)
	_glass_pane("b_lobby_glass", Vector3(B_X0, 5.2, 10.75), Vector3(0.06, 10.0, 5.1))
	for index in range(5):
		var z := 8.2 + 5.1 * float(index) / 4.0
		_box("b_lobby_mullion", Vector3(B_X0, 5.2, z), Vector3(0.1, 10.0, 0.06), METAL)
	for y: float in [3.3, 6.4, 9.2]:
		_box("b_lobby_mullion_h", Vector3(B_X0, y, 10.75), Vector3(0.1, 0.05, 5.1), METAL)
	# Upper slab over the northern half; the southern half stays open to 10.8 m.
	kit.floor_rect("b_upper_slab", Rect2(B_X0, B_Z0, B_X1 - B_X0, AT_Z1 - B_Z0), L1, 0.3, STONE)
	_level_rail("b_mezz_rail", Vector3(B_X0 + 0.18, 0.0, AT_Z1 - 0.12), Vector3(B_X1 - 0.18, 0.0, AT_Z1 - 0.12), L1, 1.04, 1.5, true, true, false)
	kit.beam_between("b_mezz_edge", Vector3(B_X0, L1 - 0.16, AT_Z1 - 0.03), Vector3(B_X1, L1 - 0.16, AT_Z1 - 0.03), 0.2, METAL, false, 0.1)


# ---------------------------------------------------------------------------
# Atrium: full-height north opening to the court, a nine-metre south glass
# facade, and the shallow dark reveal lines that give the white field scale.
# ---------------------------------------------------------------------------


func _build_atrium() -> void:
	# North end: two white piers frame a 5 m picture opening to the tree court.
	_box("atrium_north_pier_w", Vector3(-5.25, ATRIUM_ROOF * 0.5, AT_Z0), Vector3(1.5, ATRIUM_ROOF, 0.4), WHITE, true)
	kit.wall_with_openings(
		"atrium_north_pier_e", Vector3(0.5, 0.0, AT_Z0), Vector3(AT_X1, 0.0, AT_Z0), ATRIUM_ROOF, 0.4, WHITE,
		[{"offset": 4.1, "width": 0.7, "bottom": 1.0, "top": 8.4}]
	)
	_glaze_x("atrium_north_slot", AT_Z0, 4.6, 5.3, 1.0, 8.4, 1, 3)
	_line_opening("atrium_north_slot_trim", Vector3(0.5, 0.0, AT_Z0), Vector3(AT_X1, 0.0, AT_Z0), 4.1, 0.7, 1.0, 8.4, 0.4)
	# The 5 m picture opening to the court gets a 30 mm dark-steel edge on both
	# jambs and under the head beam: the white piers stop reading as cut plaster.
	for side: float in [-4.5, 0.5]:
		_detail("court_portal_edge", Vector3(side, 4.62, AT_Z0), Vector3(0.03, 9.24, 0.5), DARK_STEEL)
	_detail("court_portal_head", Vector3(-2.0, 9.22, AT_Z0), Vector3(5.03, 0.03, 0.5), DARK_STEEL)
	_box("atrium_north_beam", Vector3(-2.0, ATRIUM_ROOF - 0.2, AT_Z0), Vector3(5.2, 0.4, 0.5), WHITE)
	# South end: the nine-metre glazed entrance wall.
	_box("atrium_south_pier_w", Vector3(-5.3, ATRIUM_ROOF * 0.5, AT_Z1), Vector3(1.4, ATRIUM_ROOF, 0.4), WHITE, true)
	_box("atrium_south_pier_e", Vector3(5.3, ATRIUM_ROOF * 0.5, AT_Z1), Vector3(1.4, ATRIUM_ROOF, 0.4), WHITE, true)
	_box("atrium_south_lintel", Vector3(0.0, 4.55, AT_Z1), Vector3(9.2, 0.7, 0.4), WHITE, true)
	_glass_pane("atrium_south_glass", Vector3(0.0, 7.15, AT_Z1), Vector3(9.15, 4.45, 0.06))
	for index in range(5):
		var x := -4.575 + 9.15 * float(index) / 4.0
		_box("atrium_south_mullion", Vector3(x, 7.15, AT_Z1), Vector3(0.06, 4.45, 0.1), METAL)
	for y: float in [6.2, 7.9]:
		_box("atrium_south_mullion_h", Vector3(0.0, y, AT_Z1), Vector3(9.15, 0.05, 0.1), METAL)
	# Head beam closing the gap between the glazing and the skylight roof.
	_box("atrium_south_head", Vector3(0.0, 9.5, AT_Z1), Vector3(12.0, 0.2, 0.4), WHITE)
	# An open glass door leaf held against each pier.
	_glass_pane("atrium_door_leaf_w", Vector3(-4.25, 1.6, 7.35), Vector3(0.05, 3.2, 1.3), 22.0)
	_glass_pane("atrium_door_leaf_e", Vector3(4.25, 1.6, 7.35), Vector3(0.05, 3.2, 1.3), -22.0)
	# Recessed shadow reveals along the base of the two great walls.
	_box("atrium_base_reveal_w", Vector3(A_X1 + 0.17, 0.06, -2.0), Vector3(0.02, 0.12, 19.5), JOINT)
	_box("atrium_base_reveal_e", Vector3(B_X0 - 0.17, 0.06, -2.0), Vector3(0.02, 0.12, 19.5), JOINT)


# ---------------------------------------------------------------------------
# The tiny north court: 12 x 6 m of gravel, low white walls and one tree.
# ---------------------------------------------------------------------------


func _build_north_court() -> void:
	var z0 := -18.0
	kit.wall_segment("court_west_wall", Vector3(AT_X0, 0.0, z0), Vector3(AT_X0, 0.0, A_Z0), 3.4, 0.3, WHITE, true)
	kit.wall_segment("court_north_wall", Vector3(AT_X0, 0.0, z0), Vector3(AT_X1, 0.0, z0), 3.4, 0.3, WHITE, true)
	kit.wall_segment("court_east_wall", Vector3(AT_X1, 0.0, z0), Vector3(AT_X1, 0.0, AT_Z0), 3.4, 0.3, WHITE, true)
	_wall_cap("court_cap_w", Vector3(AT_X0, 0.0, z0), Vector3(AT_X0, 0.0, A_Z0), 3.4)
	_wall_cap("court_cap_n", Vector3(AT_X0, 0.0, z0), Vector3(AT_X1, 0.0, z0), 3.4)
	_wall_cap("court_cap_e", Vector3(AT_X1, 0.0, z0), Vector3(AT_X1, 0.0, AT_Z0), 3.4)
	# Board-marked joints give the low walls the scale of a courtyard. Gate 8 put
	# the 16 mm slots exactly on the finished faces (they used to float 2 mm off).
	_recess_line("court_wall_joint_w", Vector3(AT_X0 + 0.156, 0.0, z0), Vector3(AT_X0 + 0.156, 0.0, A_Z0), 1.1)
	_recess_line("court_wall_joint_w", Vector3(AT_X0 + 0.156, 0.0, z0), Vector3(AT_X0 + 0.156, 0.0, A_Z0), 2.2)
	_recess_line("court_wall_joint_n", Vector3(AT_X0, 0.0, z0 + 0.156), Vector3(AT_X1, 0.0, z0 + 0.156), 1.1)
	_recess_line("court_wall_joint_n", Vector3(AT_X0, 0.0, z0 + 0.156), Vector3(AT_X1, 0.0, z0 + 0.156), 2.2)
	_recess_line("court_wall_joint_e", Vector3(AT_X1 - 0.156, 0.0, z0), Vector3(AT_X1 - 0.156, 0.0, A_Z0), 1.1)
	_recess_line("court_wall_joint_e", Vector3(AT_X1 - 0.156, 0.0, z0), Vector3(AT_X1 - 0.156, 0.0, A_Z0), 2.2)
	# The courtyard back wall gets a cast-concrete relief of staggered fins, so
	# the single tree stands in front of architecture instead of a blank field.
	var relief_x0 := -4.6
	for index in range(9):
		var x := relief_x0 + float(index) * 0.62
		var fin_height := 2.2 + 0.55 * absf(sin(float(index) * 1.1))
		_champher_relief_fin(x, fin_height, index)
	_detail("court_relief_shadow", Vector3(-2.2, 0.035, z0 + 0.17), Vector3(5.4, 0.02, 0.05), JOINT)
	# A small planting ring grounds the tree; the rest of the court is pale
	# gravel so the enclosed court does not read as a black pit from the atrium.
	kit.floor_rect("court_tree_bed", Rect2(-1.85, -16.15, 1.9, 1.9), 0.05, 0.06, GRAVEL)
	for spec: Array in [
		[Vector3(-0.9, 0.06, -16.18), Vector3(2.06, 0.12, 0.12)],
		[Vector3(-0.9, 0.06, -14.22), Vector3(2.06, 0.12, 0.12)],
		[Vector3(-1.88, 0.06, -15.2), Vector3(0.12, 0.12, 2.06)],
		[Vector3(0.08, 0.06, -15.2), Vector3(0.12, 0.12, 2.06)],
	]:
		_chamfer("court_bed_kerb", spec[0], spec[1], STONE_BASE, 0.018)
	# Warm LED slot set into the kerb top: the court is a deep shaded court, so
	# the tree bed needs its own light source to read at all.
	_detail("court_bed_led_n", Vector3(-0.9, 0.125, -16.17), Vector3(1.9, 0.012, 0.018), DIFFUSER)
	_detail("court_bed_led_s", Vector3(-0.9, 0.125, -14.23), Vector3(1.9, 0.012, 0.018), DIFFUSER)
	# Tree: slender three-tier canopy instead of the shared lollipop tree().
	_slender_tree("court_tree", Vector3(-0.9, 0.06, -15.2), 5.6, 1.35, 17)
	# Two uplights in the tree bed light the trunk; the fixtures are visible.
	_uplit_fixture("court_tree_uplight", Vector3(-1.45, 0.12, -15.6), 2.4, 7.5)
	_uplit_fixture("court_tree_uplight", Vector3(-0.35, 0.12, -14.8), 2.2, 7.0)
	kit.shrub("court_shrub_w", Vector3(-2.35, 0.06, -14.15), 0.58, 0.66, 70, LEAF_CARD, 21)
	kit.shrub("court_shrub_e", Vector3(0.55, 0.06, -16.05), 0.46, 0.54, 58, LEAF_CARD_LIGHT, 22)
	# A slim slatted bench sits against the east wall of the court.
	_bench(Vector3(4.9, 0.02, -15.0), 90.0, 2.4)
	_bench(Vector3(-4.6, 0.02, -14.4), 0.0, 1.9)
	# Low concrete seats keep the gravel field from reading as an empty tray.
	_box_prop("court_seat_b", Vector3(-4.4, 0.21, -16.4), Vector3(0.52, 0.42, 1.5), CONCRETE)


## One staggered relief fin on the courtyard back wall.
func _champher_relief_fin(x: float, height: float, index: int) -> void:
	var depth := 0.10 + 0.05 * float(index % 3)
	_chamfer("court_relief_fin", Vector3(x, height * 0.5 + 0.04, -17.82 - depth * 0.5),
		Vector3(0.20, height, depth), WHITE, 0.014)


# ---------------------------------------------------------------------------
# Ramp, landing and sky bridge.
# ---------------------------------------------------------------------------


func _build_ramp_and_bridge() -> void:
	var ramp_bottom := Vector3(RAMP_X, -0.045, RAMP_Z_BOTTOM)
	# -0.045 keeps the *collision* deck exactly level with the 4.0 m landing; the
	# ramp deck is then finished with a nosing plate instead of an open lip.
	var ramp_top := Vector3(RAMP_X, RAMP_RISE - 0.045, RAMP_Z_TOP - 0.02)
	kit.ramp("atrium_ramp", ramp_bottom, ramp_top, RAMP_WIDTH, 0.16, OAK, true)
	kit.floor_rect("ramp_landing", Rect2(2.35, -5.2, 3.65, 2.2), L1, 0.22, OAK)
	# Bridge deck stops at the two wall faces (no 5 cm coplanar overlap with the
	# mezzanine slab) and gets a steel nosing at each end to hide the joint.
	kit.floor_rect("sky_bridge", Rect2(-6.0, BRIDGE_Z0, 12.0, BRIDGE_Z1 - BRIDGE_Z0), L1, 0.22, OAK)
	for x_end: float in [-6.0, 6.0]:
		_box("bridge_nosing", Vector3(x_end, L1 + 0.012, (BRIDGE_Z0 + BRIDGE_Z1) * 0.5), Vector3(0.24, 0.024, BRIDGE_Z1 - BRIDGE_Z0 + 0.06), METAL)
	# Ramp nose plate bridges the ramp/landing joint. Visual only: the ramp's own
	# slope collider already ends level with the landing at 4.0 m, and giving the
	# 3 cm nosing its own box would block the player at the top of the ramp.
	_box("ramp_landing_nose", Vector3(RAMP_X, 3.995, -3.1), Vector3(RAMP_WIDTH + 0.06, 0.07, 0.26), OAK)
	var left_bottom := Vector3(RAMP_X - RAMP_WIDTH * 0.5, 0.0, RAMP_Z_BOTTOM)
	var left_top := Vector3(RAMP_X - RAMP_WIDTH * 0.5, RAMP_RISE, RAMP_Z_TOP)
	var right_bottom := Vector3(RAMP_X + RAMP_WIDTH * 0.5, 0.0, RAMP_Z_BOTTOM)
	var right_top := Vector3(RAMP_X + RAMP_WIDTH * 0.5, RAMP_RISE, RAMP_Z_TOP)
	_sloped_railing("ramp_rail_w", left_bottom, left_top, 1.04, 1.5, true)
	_sloped_railing("ramp_rail_e", right_bottom, right_top, 1.04, 1.5, true)
	# Oak fascia closes the deck edge so the soffit is not a floating black band
	# when seen from underneath. A dark steel trim + warm LED slot run under it.
	_sloped_panel("ramp_fascia_w", left_bottom + Vector3(-0.02, 0.0, 0.0), left_top + Vector3(-0.02, 0.0, 0.0), 0.06, 0.34, OAK, 0.08)
	_sloped_panel("ramp_fascia_e", right_bottom + Vector3(0.02, 0.0, 0.0), right_top + Vector3(0.02, 0.0, 0.0), 0.06, 0.34, OAK, 0.08)
	_sloped_panel("ramp_fascia_trim_w", left_bottom + Vector3(-0.052, 0.0, 0.0), left_top + Vector3(-0.052, 0.0, 0.0), 0.012, 0.05, DARK_STEEL, -0.33, false)
	_sloped_panel("ramp_fascia_trim_e", right_bottom + Vector3(0.052, 0.0, 0.0), right_top + Vector3(0.052, 0.0, 0.0), 0.012, 0.05, DARK_STEEL, -0.33, false)
	_sloped_panel("ramp_led", left_bottom + Vector3(0.07, 0.0, 0.0), left_top + Vector3(0.07, 0.0, 0.0), 0.018, 0.012, DIFFUSER, -0.26, false)
	# Slender black columns and cross ties keep the ramp reading as a floating
	# oak ribbon rather than a solid mass.
	for z: float in [4.9, 1.1, -2.5]:
		var t := (RAMP_Z_BOTTOM - z) / (RAMP_Z_BOTTOM - RAMP_Z_TOP)
		var surface: float = RAMP_RISE * t
		var column_height: float = maxf(0.22, surface - 0.18)
		for side: float in [-1.0, 1.0]:
			kit.cylinder(
				architecture, "ramp_column",
				Vector3(RAMP_X + side * (RAMP_WIDTH * 0.5 - 0.24), column_height * 0.5, z),
				0.075, column_height, DARK_STEEL, false, Vector3.ZERO, true, 12
			)
			# Cast steel shoe plate under each column, so no column grows out of
			# the floor without a base.
			_detail("ramp_column_base", Vector3(RAMP_X + side * (RAMP_WIDTH * 0.5 - 0.24), 0.012, z),
				Vector3(0.24, 0.024, 0.24), DARK_STEEL)
		kit.beam_between(
			"ramp_tie",
			Vector3(RAMP_X - RAMP_WIDTH * 0.5 + 0.2, column_height - 0.12, z),
			Vector3(RAMP_X + RAMP_WIDTH * 0.5 - 0.2, column_height - 0.12, z),
			0.06, DARK_STEEL, false
		)
	# The landing used to float with no visible support; two slim columns and a
	# perimeter fascia give it a legible edge.
	for x: float in [2.62, 5.66]:
		kit.cylinder(architecture, "landing_column", Vector3(x, 1.89, -4.86), 0.07, 3.78, DARK_STEEL, false, Vector3.ZERO, true, 12)
		_detail("landing_column_base", Vector3(x, 0.012, -4.86), Vector3(0.22, 0.024, 0.22), DARK_STEEL)
	_box("landing_fascia_n", Vector3(4.15, L1 - 0.10, -5.16), Vector3(3.72, 0.20, 0.075), OAK)
	_box("landing_fascia_w", Vector3(2.375, L1 - 0.10, -4.1), Vector3(0.075, 0.20, 2.26), OAK)
	_light_line("landing_fascia_light", Vector3(2.42, L1 - 0.215, -5.0), Vector3(2.42, L1 - 0.215, -3.2), 0.03)
	# Landing guardrails. Gate 9: authored steel railing, except the 0.65 m
	# return rail (landing_rail_s), which is too short for a 2.14 m segment and
	# stays procedural (see _hero_level_railing guard).
	_level_rail("landing_rail_w", Vector3(2.4, 0.0, -5.1), Vector3(2.4, 0.0, -3.05), L1, 1.04, 1.3, true, true)
	_level_rail("landing_rail_n", Vector3(2.4, 0.0, -5.1), Vector3(5.95, 0.0, -5.1), L1, 1.04, 1.3, true, true)
	_level_rail("landing_rail_s", Vector3(5.3, 0.0, -3.05), Vector3(5.95, 0.0, -3.05), L1, 1.04, 0.8, true, true)
	# Sky bridge railings and fascia: the old 22 cm black bands became a slim oak
	# fascia with a recessed LED slot and a steel shadow line. Gate 9: both bridge
	# rails are authored steel segments.
	_level_rail("bridge_rail_n", Vector3(-6.0, 0.0, BRIDGE_Z0 + 0.08), Vector3(6.0, 0.0, BRIDGE_Z0 + 0.08), L1, 1.04, 1.5, true, true)
	_level_rail("bridge_rail_s", Vector3(-6.0, 0.0, BRIDGE_Z1 - 0.08), Vector3(6.0, 0.0, BRIDGE_Z1 - 0.08), L1, 1.04, 1.5, true, true)
	kit.beam_between("bridge_fascia_n", Vector3(-6.0, L1 - 0.10, BRIDGE_Z0), Vector3(6.0, L1 - 0.10, BRIDGE_Z0), 0.20, OAK, false, 0.075)
	kit.beam_between("bridge_fascia_s", Vector3(-6.0, L1 - 0.10, BRIDGE_Z1), Vector3(6.0, L1 - 0.10, BRIDGE_Z1), 0.20, OAK, false, 0.075)
	kit.beam_between("bridge_fascia_trim_n", Vector3(-6.0, L1 - 0.215, BRIDGE_Z0), Vector3(6.0, L1 - 0.215, BRIDGE_Z0), 0.03, DARK_STEEL, false, 0.03)
	kit.beam_between("bridge_fascia_trim_s", Vector3(-6.0, L1 - 0.215, BRIDGE_Z1), Vector3(6.0, L1 - 0.215, BRIDGE_Z1), 0.03, DARK_STEEL, false, 0.03)
	# Bridge soffit: white plaster field with a central acoustic timber grille, so
# the underside reads as a designed ceiling instead of one big dark slab. Two
# recessed light slots run along the outer borders.
	_soffit("bridge_soffit_field", Rect2(-5.9, BRIDGE_Z0 + 0.14, 11.8, BRIDGE_Z1 - BRIDGE_Z0 - 0.28), L1 - 0.26, WHITE)
	_ceiling_grille("bridge_soffit_grille", Rect2(-5.55, BRIDGE_Z0 + 0.62, 11.1, BRIDGE_Z1 - BRIDGE_Z0 - 1.24), L1 - 0.285, 0.16, 0.055, OAK)
	for side: float in [-1.0, 1.0]:
		_box("bridge_soffit_border", Vector3(0.0, L1 - 0.255, (BRIDGE_Z0 + BRIDGE_Z1) * 0.5 + side * (BRIDGE_Z1 - BRIDGE_Z0) * 0.5 - side * 0.07),
			Vector3(11.8, 0.03, 0.14), WHITE, false, 0.0, false)
	# Two soft lines wash the underside of the bridge, recessed in the border.
	_recessed_linear("bridge_under_light_n", Vector3(-5.0, L1 - 0.30, 4.24), Vector3(5.0, L1 - 0.30, 4.24), 0.06)
	_recessed_linear("bridge_under_light_s", Vector3(-5.0, L1 - 0.30, 6.56), Vector3(5.0, L1 - 0.30, 6.56), 0.06)


# ---------------------------------------------------------------------------
# Roofs: flat white slabs, parapets, and the linear skylight system.
# ---------------------------------------------------------------------------


func _build_roofs_and_skylights() -> void:
	# West volume: flat roof below the atrium roof line.
	kit.floor_rect("a_roof_slab", Rect2(A_X0, A_Z0, A_X1 - A_X0, A_Z1 - A_Z0), A_ROOF, 0.35, WHITE, false)
	_parapet("a_roof_parapet", A_X0, A_Z0, A_X1, A_Z1, A_ROOF, 0.42)
	# East volume: three roof bands with two long skylight slots between them.
	kit.floor_rect("b_roof_band_a", Rect2(B_X0, B_Z0, 4.0, B_Z1 - B_Z0), B_ROOF, 0.4, WHITE, false)
	kit.floor_rect("b_roof_band_b", Rect2(10.9, B_Z0, 3.9, B_Z1 - B_Z0), B_ROOF, 0.4, WHITE, false)
	kit.floor_rect("b_roof_band_c", Rect2(15.7, B_Z0, 3.3, B_Z1 - B_Z0), B_ROOF, 0.4, WHITE, false)
	kit.floor_rect("b_roof_infill_nw", Rect2(10.0, B_Z0, 0.9, 2.0), B_ROOF, 0.4, WHITE, false)
	kit.floor_rect("b_roof_infill_ne", Rect2(14.8, B_Z0, 0.9, 2.0), B_ROOF, 0.4, WHITE, false)
	kit.floor_rect("b_roof_infill_sw", Rect2(10.0, 6.0, 0.9, 8.0), B_ROOF, 0.4, WHITE, false)
	kit.floor_rect("b_roof_infill_se", Rect2(14.8, 6.0, 0.9, 8.0), B_ROOF, 0.4, WHITE, false)
	_skylight_strip("b_skylight_west", Vector3(10.45, B_ROOF - 0.01, -2.0), 16.0, 0.9, 3.2)
	_skylight_strip("b_skylight_east", Vector3(15.25, B_ROOF - 0.01, -2.0), 16.0, 0.9, 3.2)
	_parapet("b_roof_parapet", B_X0, B_Z0, B_X1, B_Z1, B_ROOF, 0.44)
	# Atrium roof: four white bands hold three continuous skylight strips.
	var bands := [
		Rect2(-6.0, AT_Z0, 1.2, AT_Z1 - AT_Z0),
		Rect2(-3.2, AT_Z0, 2.4, AT_Z1 - AT_Z0),
		Rect2(0.8, AT_Z0, 2.4, AT_Z1 - AT_Z0),
		Rect2(4.8, AT_Z0, 1.2, AT_Z1 - AT_Z0),
	]
	for index in range(bands.size()):
		kit.floor_rect("atrium_roof_band_%d" % index, bands[index], ATRIUM_ROOF, 0.3, WHITE, false)
	for x: float in [-4.0, 0.0, 4.0]:
		_skylight_strip("atrium_skylight", Vector3(x, ATRIUM_ROOF - 0.01, -2.0), 18.8, 1.6, 3.4)
	for z: float in [-8.0, -2.0, 4.0]:
		_box("atrium_roof_beam", Vector3(0.0, ATRIUM_ROOF - 0.36, z), Vector3(12.0, 0.34, 0.22), WHITE)
	_box("atrium_roof_edge_w", Vector3(AT_X0 + 0.1, ATRIUM_ROOF - 0.22, -2.0), Vector3(0.2, 0.44, 20.0), WHITE)
	_box("atrium_roof_edge_e", Vector3(AT_X1 - 0.1, ATRIUM_ROOF - 0.22, -2.0), Vector3(0.2, 0.44, 20.0), WHITE)


## Gate 9 hero scope note: skylight_frame_01 (2.6 x 0.206 x 1.45 m) is NOT
## substituted for the linear strips below. The asset marks its glazing surface
## as `glass_placeholder` (runtime material floor_marble_gray), i.e. an opaque
## grey pane, and these three atrium strips plus the two east-hall strips are the
## venue's main daylight source seen against the sky from below. Replacing them
## would turn 18.8 m and 16 m of open glazing into solid stone panels; the east
## strips are also only 0.9 m wide (0.62x compression of the 1.45 m asset).
## The procedural glass + slim steel frame therefore stays.
func _skylight_strip(node_name: String, center: Vector3, length: float, width: float, mullion_spacing: float) -> void:
	_glass_pane(node_name + "_glass", center, Vector3(width - 0.1, 0.02, length - 0.1), 0.0, false)
	for side: float in [-1.0, 1.0]:
		_box(node_name + "_frame_long", center + Vector3(side * width * 0.5, 0.06, 0.0), Vector3(0.09, 0.13, length + 0.1), METAL)
		_box(node_name + "_frame_end", center + Vector3(0.0, 0.06, side * length * 0.5), Vector3(width + 0.1, 0.13, 0.09), METAL)
	var count := maxi(2, int(round(length / maxf(mullion_spacing, 1.0))))
	for index in range(1, count):
		var z := center.z - length * 0.5 + length * float(index) / float(count)
		_box(node_name + "_bar", Vector3(center.x, center.y + 0.055, z), Vector3(width, 0.06, 0.06), METAL)


# ---------------------------------------------------------------------------
# Entrance: floating canopy, paved forecourt, planters.
# ---------------------------------------------------------------------------


func _build_entry() -> void:
	_box("entry_canopy", Vector3(-0.7, 3.78, 9.9), Vector3(12.6, 0.24, 3.2), WHITE)
	_box("entry_canopy_fascia", Vector3(-0.7, 3.68, 11.46), Vector3(12.6, 0.34, 0.1), WHITE)
	_box("entry_canopy_shadow", Vector3(-0.7, 3.5, 11.46), Vector3(12.6, 0.012, 0.028), JOINT)
	for x: float in [-6.2, 4.8]:
		kit.cylinder(architecture, "canopy_column", Vector3(x, 1.83, 10.9), 0.085, 3.66, DARK_STEEL, true, Vector3.ZERO, true, 12)
		_detail("canopy_column_base", Vector3(x, 0.012, 10.9), Vector3(0.26, 0.024, 0.26), DARK_STEEL)
	_recessed_linear("canopy_light", Vector3(-5.2, 3.64, 9.7), Vector3(5.0, 3.64, 9.7), 0.08)
	# Recessed downlights in the canopy soffit, matching the fill light.
	for x: float in [-4.6, -1.7, 1.2, 4.1]:
		kit.light_fixture(theme_props, "canopy_downlight", Vector3(x, 3.655, 10.35), "downlight", DARK_STEEL, LENS, 0.0, 1.0)
	# Low benches along the canopy edge, pulled south of the planter pair.
	_bench(Vector3(-4.6, 0.0, 13.9), 0.0, 2.6)
	_bench(Vector3(3.6, 0.0, 13.9), 0.0, 2.2)
	# Two stone planters with slender multi-stem trees frame the entrance.
	_rect_planter("entry_planter_w", Vector3(-4.55, 0.0, 12.2), Vector2(1.7, 1.5), 31)
	_slender_tree("entry_tree_w", Vector3(-4.55, 0.48, 12.2), 2.6, 0.62, 41)
	_rect_planter("entry_planter_e", Vector3(4.55, 0.0, 12.2), Vector2(1.7, 1.5), 32)
	_slender_tree("entry_tree_e", Vector3(4.55, 0.48, 12.2), 2.4, 0.58, 42)
	# Tree-pit uplights: the entrance planters sit in the tree's own shadow, so
	# a warm wash from inside the bed lifts the canopy and the planter face.
	for spec: Array in [[Vector3(-4.55, 0.5, 12.2), 1.5], [Vector3(4.55, 0.5, 12.2), 1.5]]:
		add_spot("entry_planter_uplight", spec[0], spec[0] + Vector3(0.0, 3.0, 0.35),
			float(spec[1]), 4.0, 62.0, Color(1.0, 0.86, 0.66), false, false)


# ---------------------------------------------------------------------------
# Fine detail: facade joints, base reveals, ceiling light lines, the suspended
# atrium light and the east hall pendant.
# ---------------------------------------------------------------------------


func _build_details() -> void:
	# The 1.0-1.2 m panel grid now comes from the architecture shader itself.
	# The old 30 mm black joint strips stood 8 mm off the wall and read as
	# floating scratches, so only a few deliberate horizontal shadow gaps remain:
	# one 1.2 m datum per large hall, a 16 mm recessed line that gives the white
	# fields a human scale without drawing a black grid over them.
	# Gate 8: the 16 mm datum reveals were authored a few millimetres off the real
	# wall faces (some buried 5 cm inside the wall, some floating 5 cm off it),
	# which is why they read as isolated short dark lines. Every run now sits
	# flush on the finished face it belongs to, and every run stops at the
	# openings it used to cross: one 19 m strip carried straight across a doorway
	# or a full-height slot read as a stray wire hanging in the room (the three
	# lines the reviewer circled above the atrium). Segments match the wall
	# openings exactly, the same way `_add_wall_mouldings` splits its waist run.
	var datum_runs: Array = [
		# [node name, wall face x, run start z, run end z]
		["a_hall_datum_w_n", -19.294, -15.6, -12.0],   # a west wall, split at the low slot
		["a_hall_datum_w_s", -19.294, -10.8, 7.6],
		["a_hall_datum_e_n", -6.166, -15.6, -7.55],    # a hall side, split at the wing door
		["a_hall_datum_e_s", -6.166, -4.45, -0.3],
		["b_hall_datum_e_n", 18.794, -11.6, 0.0],      # b east wall, split at both slots
		["b_hall_datum_e_m", 18.794, 0.9, 5.0],
		["b_hall_datum_e_s", 18.794, 5.9, 13.6],
		["b_hall_datum_w_n", 6.166, -11.6, -1.95],     # b hall side, split at the wing door
		["b_hall_datum_w_s", 6.166, 0.95, 7.9],
		["atrium_datum_w_n", -5.834, -11.6, -7.55],    # atrium west face, split at the wing door
		["atrium_datum_w_s", -5.834, -4.45, 7.6],
		["atrium_datum_e_n", 5.834, -11.6, -1.95],     # atrium east face, split at the wing door
		["atrium_datum_e_s", 5.834, 1.05, 7.6],
	]
	for run: Array in datum_runs:
		var face_x := float(run[1])
		_recess_line(String(run[0]), Vector3(face_x, 0.0, float(run[2])), Vector3(face_x, 0.0, float(run[3])), 1.2)
	# Gate 8 near-human detail: the big white fields had a datum line but no
	# base or waist moulding, so they still read as flat plaster from eye height.
	# A stone cap over the shared skirting plus one slim waist moulding at 0.90 m
	# on the two atrium walls give the wall a human measure. Runs are split at the
	# ground-floor openings so nothing crosses a doorway.
	_add_wall_mouldings(STONE_TRIM)
	# White soffits hide the raw concrete slab undersides that used to read as
	# dead black ceilings over the east gallery and under the mezzanine.
	_soffit("b_ground_soffit", Rect2(6.1, -11.85, 12.7, 19.75), 3.66)
	_soffit("a_mezz_soffit", Rect2(-19.25, 0.22, 13.05, 7.62), 3.66)
	# Soffit panel joints: shallow 12 mm recessed lines on the white ceiling,
	# aligned to the wall panel grid.
	for x: float in [-17.5, -14.5, -11.5, -8.7]:
		_detail("a_mezz_soffit_joint", Vector3(x, 3.645, 4.0), Vector3(0.016, 0.006, 7.4), JOINT)
	for x: float in [8.6, 11.8, 15.0, 18.2]:
		_detail("b_ground_soffit_joint", Vector3(x, 3.645, -1.9), Vector3(0.016, 0.006, 19.5), JOINT)
	# Recessed light coves (灯槽): a slot between two plaster fins instead of a
	# bare glowing tube floating in the room.
	_cove("atrium_cove_w", Vector3(-5.62, 0.0, -9.4), Vector3(-5.62, 0.0, 7.4), 9.46, ATRIUM_ROOF)
	_cove("atrium_cove_e", Vector3(5.62, 0.0, -9.4), Vector3(5.62, 0.0, 7.4), 9.46, ATRIUM_ROOF)
	_cove("a_hall_cove_w", Vector3(-19.06, 0.0, -15.0), Vector3(-19.06, 0.0, 7.0), 7.0, A_ROOF)
	_cove("b_hall_cove_e", Vector3(18.56, 0.0, -11.0), Vector3(18.56, 0.0, 13.0), B_ROOF - 0.38, B_ROOF)
	_cove("b_hall_cove_w", Vector3(6.44, 0.0, -11.0), Vector3(6.44, 0.0, 7.0), B_ROOF - 0.38, B_ROOF)
	_cove("b_ground_cove_e", Vector3(18.56, 0.0, -11.0), Vector3(18.56, 0.0, 5.5), 3.5, 3.66)
	_cove("b_ground_cove_w", Vector3(6.44, 0.0, -11.0), Vector3(6.44, 0.0, 5.5), 3.5, 3.66)
	_cove("lobby_cove", Vector3(6.7, 0.0, 8.6), Vector3(6.7, 0.0, 13.2), 9.9, B_ROOF)
	_cove("a_mezz_cove", Vector3(-19.0, 0.0, 0.6), Vector3(-11.0, 0.0, 0.6), 6.95, A_ROOF)
	# Visible linear luminaires on the low gallery ceilings, aligned with the
	# fill lights in _build_lighting.
	_recessed_linear("a_south_linear_a", Vector3(-18.6, 3.62, 2.0), Vector3(-6.6, 3.62, 2.0), 0.08)
	_recessed_linear("a_south_linear_b", Vector3(-18.6, 3.62, 6.0), Vector3(-6.6, 3.62, 6.0), 0.08)
	_recessed_linear("b_ground_linear_n", Vector3(6.6, 3.62, -8.6), Vector3(18.4, 3.62, -8.6), 0.08)
	_recessed_linear("b_ground_linear_s", Vector3(6.6, 3.62, -1.2), Vector3(18.4, 3.62, -1.2), 0.08)
	# The former "a_ground_linear" ran at y=3.62 through z=-2.0, which is the
	# double-height north hall (the soffit only covers z >= 0.22). With no
	# ceiling to recess into it read as an 11 m black bar floating above the
	# stair head. That hall is lit by the 6.9 m high-bays instead.
	# The suspended light line in the atrium: two rods and one linear body.
	_suspended_linear("atrium_pendant", Vector3(0.0, ATRIUM_ROOF, -5.2), Vector3(0.0, ATRIUM_ROOF, 1.6), 1.32, 1.4)
	# East hall: a long pendant above the exhibition floor, and a wall-wash slot.
	_suspended_linear("b_hall_pendant", Vector3(12.9, B_ROOF, -8.6), Vector3(12.9, B_ROOF, -1.4), 1.22, 1.5)
	_recessed_linear("b_hall_slot_light", Vector3(18.72, 8.62, -9.6), Vector3(18.72, 8.62, -2.4), 0.07)
	# A long recessed light reveal crosses the tall east hall's blank west wall,
	# giving the 6.4 m-high room a horizontal datum at eye level. 12 mm proud of
	# the wall face so the fixture and its light slot actually sit in the room.
	_box("b_west_wall_reveal_top", Vector3(B_X0 + 0.172, 6.72, -3.6), Vector3(0.024, 0.024, 14.4), JOINT)
	_box("b_west_wall_reveal_bottom", Vector3(B_X0 + 0.172, 6.42, -3.6), Vector3(0.024, 0.024, 14.4), JOINT)
	kit.detail_box(theme_props, "b_west_wall_reveal_light",
		Vector3(B_X0 + 0.170, 6.57, -3.6), Vector3(0.02, 0.03, 14.2), LENS,
		Vector3(0.0, 0.0, 0.0), false, false)
	# Lobby: a second suspended line over the reception area.
	_suspended_linear("lobby_pendant", Vector3(8.5, B_ROOF, 11.0), Vector3(17.0, B_ROOF, 11.0), 1.5, 1.2)
	# Canopy soffit detail: a recessed downlight strip and a shadow reveal so the
	# entrance does not read as a black slab from below.
	_recessed_linear("canopy_soffit_light", Vector3(-4.6, 3.64, 10.4), Vector3(4.6, 3.64, 10.4), 0.08)
	_box("canopy_reveal", Vector3(-0.7, 3.66, 8.42), Vector3(12.4, 0.018, 0.03), JOINT)
	# High-bay downlights in the double-height west hall and the tall east hall:
	# the two 4-7 m rooms only had invisible omni fills.
	for z: float in [-13.6, -9.8, -6.0]:
		kit.light_fixture(theme_props, "a_hall_highbay", Vector3(-16.4, 6.9, z), "downlight", DARK_STEEL, LENS, 0.0, 1.9)
		kit.light_fixture(theme_props, "a_hall_highbay", Vector3(-9.6, 6.9, z), "downlight", DARK_STEEL, LENS, 0.0, 1.9)
	for z: float in [-9.6, -4.4, 0.8]:
		kit.light_fixture(theme_props, "b_upper_highbay", Vector3(9.4, 10.0, z), "downlight", DARK_STEEL, LENS, 0.0, 1.9)
		kit.light_fixture(theme_props, "b_upper_highbay", Vector3(16.0, 10.0, z), "downlight", DARK_STEEL, LENS, 0.0, 1.9)
	# Lobby downlights over the reception desk and the seating group.
	for x: float in [7.4, 10.4, 13.4, 16.4]:
		kit.light_fixture(theme_props, "lobby_downlight", Vector3(x, 10.55, 11.0), "downlight", DARK_STEEL, LENS, 0.0, 1.4)


# ---------------------------------------------------------------------------
# Furniture and planting (all under ThemeProps so graybox studies hide it).
# ---------------------------------------------------------------------------


func _build_props() -> void:
	# Slatted benches on steel frames with brass feet, not solid oak boxes.
	_bench(Vector3(-4.55, 0.0, 0.4), 90.0, 3.2)
	_bench(Vector3(-17.9, 4.0, 4.0), 90.0, 2.8)
	_bench(Vector3(16.6, 4.0, -1.6), 90.0, 3.2)
	_bench(Vector3(12.2, 0.0, 9.0), 0.0, 2.6)
	_bench(Vector3(-12.6, 0.0, -13.9), 180.0, 2.8)
	# Stone planters with chamfered bodies, caps and sparse planting.
	_rect_planter("atrium_planter_n", Vector3(4.5, 0.0, -9.7), Vector2(1.7, 1.0), 11)
	# The mezzanine planter sits against the north balustrade with clear gaps.
	_rect_planter("mezz_planter", Vector3(-17.9, 4.0, 1.1), Vector2(1.4, 1.0), 14)
	_rect_planter("lobby_planter", Vector3(8.2, 0.0, 12.6), Vector2(1.6, 1.1), 15)
	for spec: Array in [
		[Vector3(-17.9, 4.48, 1.1), 1.2, 0.48, 63],
	]:
		_slender_tree("planter_tree", spec[0], float(spec[1]), float(spec[2]), int(spec[3]))
	# Reception desk in the south lobby: chamfered body, stone plinth, oak top,
	# brass toe kick and a light slot washing the front panel.
	_chamfer("desk_body", Vector3(12.2, 0.47, 11.7), Vector3(3.0, 0.92, 0.68), WHITE, 0.012, 0.0, theme_props)
	_chamfer("desk_plinth", Vector3(12.2, 0.035, 11.7), Vector3(2.86, 0.07, 0.56), DARK_STEEL, 0.006, 0.0, theme_props, false)
	_chamfer("desk_top", Vector3(12.2, 0.945, 11.7), Vector3(3.3, 0.05, 0.86), OAK, 0.008, 0.0, theme_props)
	_detail("desk_light", Vector3(12.2, 0.83, 11.375), Vector3(2.8, 0.014, 0.03), DIFFUSER)
	_detail("desk_wall_panel", Vector3(12.2, 1.85, 12.02), Vector3(3.4, 2.6, 0.06), STONE_BASE)
	# Behind-desk display shelf: two oak boards on a dark steel frame.
	_chamfer("desk_shelf_a", Vector3(12.2, 1.72, 12.0), Vector3(3.2, 0.04, 0.3), OAK, 0.006, 0.0, theme_props)
	_chamfer("desk_shelf_b", Vector3(12.2, 2.22, 12.0), Vector3(3.2, 0.04, 0.3), OAK, 0.006, 0.0, theme_props)
	# Two stools and a monitor-free small task light keep the desk human scale.
	kit.stool_detailed(theme_props, "desk_stool", Vector3(10.4, 0.0, 11.1), 0.20, 0.45, FELT, DARK_STEEL)
	kit.stool_detailed(theme_props, "desk_stool", Vector3(11.3, 0.0, 11.1), 0.20, 0.45, FELT, DARK_STEEL)
	# Lobby lounge group: a low table and two chairs on the existing carpet area.
	kit.table_detailed(theme_props, "lobby_table", Vector3(15.6, 0.0, 9.2), 1.5, 0.85, 0.40, OAK, DARK_STEEL, 0.0)
	kit.chair_detailed(theme_props, "lobby_chair", Vector3(14.35, 0.0, 9.2), FELT, DARK_STEEL, 90.0)
	kit.chair_detailed(theme_props, "lobby_chair", Vector3(16.85, 0.0, 9.2), FELT, DARK_STEEL, -90.0)
	# A sculptural stone basin in the atrium void grounds the axis under the
	# skylights (no text, no fake signage; just one more layer of object).
	#
	# Built as an open trough (floor slab + four 12 cm walls) instead of one
	# solid chamfer box. The old solid block carried a 12 mm water slab at
	# y = 0.435, i.e. its top face landed 1 mm above the stone top at 0.44: the
	# two faces fought for the same pixels over the whole 1.32 x 0.54 m top, so
	# the basin shimmered and looked like a lifted lid while walking past it.
	# With the stone open, the water sits 3 cm inside a real rim and no two
	# faces are coincident.
	var basin_x := 1.25
	var basin_z := 1.6
	var basin_rim := 0.44
	var basin_wall := 0.12
	_chamfer("atrium_basin_floor", Vector3(basin_x, 0.055, basin_z), Vector3(1.5, 0.11, 0.7), STONE_BASE, 0.02, 0.0, theme_props)
	# Plain boxes, not chamfer boxes: bevels on all twelve edges left a V notch
	# at every rim corner where two walls met, and the notch opened straight into
	# the trough. Sharp walls butt cleanly, and the 20 mm bevel stays on the
	# floor slab where it reads against the paving.
	for offset: float in [-1.0, 1.0]:
		_box_prop(
			"atrium_basin_wall",
			Vector3(basin_x, basin_rim * 0.5 + 0.055, basin_z + offset * 0.29),
			Vector3(1.5, basin_rim - 0.11, basin_wall), STONE_BASE
		)
		_box_prop(
			"atrium_basin_wall",
			Vector3(basin_x + offset * 0.69, basin_rim * 0.5 + 0.055, basin_z),
			Vector3(basin_wall, basin_rim - 0.11, 0.7 - basin_wall * 2.0), STONE_BASE
		)
	_detail("atrium_basin_water", Vector3(basin_x, 0.40, basin_z), Vector3(1.24, 0.012, 0.44), "water")


func _box_prop(node_name: String, position: Vector3, size: Vector3, material_key: String) -> MeshInstance3D:
	return kit.box(theme_props, node_name, position, size, material_key, false, Vector3.ZERO, true)


func _bench(position: Vector3, yaw_deg: float, length: float) -> void:
	# Gate 9: authored steel/wood bench replaces the procedural slatted bench.
	# The procedural group stays in the tree (hidden) so its baked user paths /
	# material wiring stay intact; collision is handled by the kit below.
	var group = kit.bench_detailed(theme_props, "bench", position, length, 0.54, 0.455, OAK, DARK_STEEL, yaw_deg)
	if group != null:
		group.visible = false
	_spawn_hero_asset("bench_steel_wood_01", position, yaw_deg, Vector3(length / 1.6, 0.99, 1.04))


func _spawn_hero_asset(
	asset_id: String,
	position: Vector3,
	yaw_degrees: float = 0.0,
	scale_vector: Vector3 = Vector3.ONE
) -> Node3D:
	if not AssetLibraryScript.has_asset(asset_id):
		return null
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees)).scaled(scale_vector)
	var node := AssetLibraryScript.spawn(asset_id, architecture, Transform3D(basis, position), {"collision": false})
	if node != null:
		node.set_meta("gate9_hero_asset", true)
	return node


func _hide_by_prefix(prefix: String) -> void:
	for raw in architecture.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := raw as MeshInstance3D
		if String(mesh_instance.name).begins_with(prefix):
			mesh_instance.visible = false


# ---------------------------------------------------------------------------
# Lighting: overcast sky as the key, gentle interior fills and one accent spot
# per anchor.
# ---------------------------------------------------------------------------


func _build_lighting() -> void:
	# Three layers: cool skylight fills where daylight enters, warm ceiling
	# washes that lift the plaster soffits out of black, and one accent spot per
	# anchor. Every interior fill now has a visible fixture on the ceiling (see
	# _build_details / _build_entry), so no area light floats without a source.
	var sky_warm := Color(0.97, 0.96, 0.94)
	var sky_cool := Color(0.86, 0.92, 1.0)
	var lamp_warm := Color(1.0, 0.885, 0.755)
	add_omni("atrium_sky_fill", Vector3(0.0, 7.6, -2.0), 5.4, 22.0, sky_cool, true)
	add_omni("under_bridge_fill", Vector3(0.0, 2.4, 5.4), 2.6, 10.0, lamp_warm, false)
	add_omni("under_ramp_fill", Vector3(3.8, 1.6, 2.0), 1.7, 9.0, lamp_warm, false)
	add_omni("north_court_fill", Vector3(0.0, 3.4, -15.0), 1.7, 11.0, sky_cool, false)
	add_omni("a_hall_fill", Vector3(-12.6, 5.6, -7.5), 4.2, 19.0, sky_warm, true)
	add_omni("a_hall_ceiling_wash", Vector3(-12.6, 6.9, -9.0), 2.8, 14.0, lamp_warm, false)
	add_omni("a_south_fill", Vector3(-13.0, 2.9, 4.0), 1.5, 12.0, sky_warm, false)
	# The low gallery ceiling over A's south bay was a single hot spot with a
	# dark surround; a wide, dim upward spot washes it evenly instead.
	add_spot("a_south_ceiling_wash", Vector3(-13.3, 0.8, 3.2), Vector3(-12.8, L1 - 0.3, 5.0), 1.6, 6.0, 78.0, Color(0.98, 0.93, 0.85), false, false)
	add_omni("a_mezz_fill", Vector3(-12.5, 5.8, 4.0), 2.0, 12.0, lamp_warm, false)
	add_omni("b_ground_fill", Vector3(12.2, 2.75, 2.0), 2.2, 14.0, sky_warm, false)
	add_omni("b_ground_fill_north", Vector3(12.2, 2.85, -7.4), 1.9, 13.0, sky_warm, false)
	add_omni("b_upper_fill", Vector3(12.6, 7.8, -2.0), 4.6, 21.0, sky_cool, true)
	add_omni("b_upper_ceiling_wash", Vector3(12.4, 10.15, -4.6), 3.0, 16.0, lamp_warm, false)
	add_omni("b_lobby_fill", Vector3(12.5, 5.6, 11.2), 3.2, 16.0, sky_warm, true)
	add_omni("b_lobby_ceiling_wash", Vector3(12.6, 9.9, 11.0), 2.2, 13.0, lamp_warm, false)
	add_omni("stair_fill", Vector3(-9.5, 2.6, -2.6), 1.9, 9.0, lamp_warm, false)
	add_spot("stair_spot", Vector3(-9.4, 6.6, 0.4), Vector3(-9.5, 2.4, -2.8), 2.2, 13.0, 42.0, Color(0.94, 0.96, 1.0), false, true)
	# One accent per exhibit. Wall items get a visible track above the painting
	# and the spot is aimed at the canvas centre instead of the wall around it.
	for marker in anchors:
		var forward := -marker.global_transform.basis.z
		var right := marker.global_transform.basis.x
		var base := marker.global_position
		if String(marker.get_meta("kind", "")) == "wall":
			var art_center := base + Vector3(0.0, 2.17, 0.0) + forward * 0.12
			var head := base + Vector3(0.0, 3.52, 0.0) + forward * 0.16
			_track_run("wall_art_track", base + Vector3(0.0, 3.52, 0.0) + forward * 0.10 - right * 1.0,
				base + Vector3(0.0, 3.52, 0.0) + forward * 0.10 + right * 1.0, [head])
			add_spot("exhibit_spot", head, art_center, 2.3, 4.6, 30.0, Color(1.0, 0.945, 0.855), false, true)
			continue
		var light_position := base + Vector3(0.0, 3.0, 0.0) + forward * 1.4
		var target := base + Vector3(0.0, 1.5, 0.0)
		add_spot("exhibit_spot", light_position, target, 1.1, 6.5, 34.0, Color(0.96, 0.97, 1.0), false, true)


# ---------------------------------------------------------------------------
# Signage: same plate language as the base, but the labels face the local -Z
# side (the exhibition side) instead of the blank back of the plate.
# ---------------------------------------------------------------------------


func _build_signage() -> void:
	for raw in venue.get("signs", []):
		if not raw is Dictionary:
			continue
		var spec: Dictionary = raw
		var group := Node3D.new()
		group.name = "sign_" + String(spec.get("id", "sign"))
		group.position = _vec3(spec.get("position", []))
		group.rotation.y = deg_to_rad(float(spec.get("yaw", 0.0)))
		venue_signs.add_child(group)
		var width := float(spec.get("width", 2.4))
		var height := float(spec.get("height", 0.8))
		# Slim dark-steel plate with a brass shadow edge and a recessed light
		# slot above it: the old version was a 0.9 m black billboard.
		_chamfer("plate", Vector3.ZERO, Vector3(width, height, 0.055), DARK_STEEL, 0.008, 0.0, group, false)
		_detail("plate_brass_edge", Vector3(0.0, -height * 0.5 + 0.008, -0.032),
			Vector3(width + 0.02, 0.016, 0.012), BRASS, 0.0, group)
		_detail("plate_shadow", Vector3(0.0, height * 0.5 + 0.02, -0.02),
			Vector3(width * 0.96, 0.012, 0.05), JOINT, 0.0, group)
		kit.box(group, "plate_light", Vector3(0.0, -height * 0.5 - 0.02, -0.01), Vector3(width * 0.82, 0.02, 0.1), LIGHT, false)
		var title_label: Label3D = kit.label(
			group, "title", String(spec.get("title", venue.get("name", ""))), FONT,
			Vector3(0.0, height * 0.16, -0.055), 0.0, 58, 0.0036, Color(0.95, 0.93, 0.88), Color(0.02, 0.02, 0.02, 0.9), 8
		)
		title_label.rotation.y = PI
		var subtitle_label: Label3D = kit.label(
			group, "subtitle", String(spec.get("subtitle", venue.get("name_en", ""))), FONT,
			Vector3(0.0, -height * 0.24, -0.055), 0.0, 24, 0.0031, Color(0.7, 0.69, 0.66), Color(0.02, 0.02, 0.02, 0.9), 6
		)
		subtitle_label.rotation.y = PI
