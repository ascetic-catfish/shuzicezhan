extends "res://scripts/venue_base.gd"
## 现代简约 · 光与体量
##
## Plan: two staggered white volumes hold a double-height atrium between them.
## The west bar (A) is the low two-storey gallery with a double-height north
## hall; the east bar (B) is taller and its upper hall rises to 10.8 m. A sky
## bridge crosses the atrium between the east upper floor and the west
## mezzanine, where a stair drops into the tall north hall. Linear skylights
## run the length of the atrium roof and two more slot the east hall.
## A tiny courtyard closes the north end of the axis. Every room is a display
## room, so the halls carry no benches, planters or planting: only the volumes,
## the circulation, the display fixtures and the lighting are built.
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

# Site / street context around the forecourt (the museum stands on a street
# block instead of floating over the skybox).
const SITE_PAVE := "modern_site_pave"
const SITE_ROAD := "modern_site_road"
const SITE_GROUND := "modern_site_ground"
const SITE_PAINT := "modern_site_paint"
const CONTEXT_WHITE := "modern_context_white"
const CONTEXT_GRAY := "modern_context_gray"
const CONTEXT_WARM := "modern_context_warm"
const CONTEXT_GLASS := "modern_context_glass"
const SOFFIT_LIT := "modern_soffit_lit"
const SOFFIT_EMISSION := 1.95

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
	# Site and street-context materials: paving a touch greyer than the plaza
	# stone, dark asphalt, and soft off-white / grey / warm neighbours.
	library[SITE_PAVE] = Materials.with_tint(library["limestone_light"], Color(0.765, 0.755, 0.732), 0.78)
	library[SITE_ROAD] = Materials.with_tint(library["microcement"], Color(0.240, 0.247, 0.262), 0.90)
	library[SITE_GROUND] = Materials.with_tint(library["microcement"], Color(0.550, 0.545, 0.530), 0.92)
	library[SITE_PAINT] = Materials.with_tint(library["plaster"], Color(0.850, 0.842, 0.815), 0.84)
	library[CONTEXT_WHITE] = Materials.with_tint(library["bright_concrete"], Color(0.885, 0.878, 0.860), 0.90)
	library[CONTEXT_GRAY] = Materials.with_tint(library["gallery_concrete"], Color(0.640, 0.632, 0.615), 0.90)
	library[CONTEXT_WARM] = Materials.with_tint(library["limestone_light"], Color(0.790, 0.755, 0.700), 0.80)
	library[CONTEXT_GLASS] = Materials.with_tint(library["black_metal"], Color(0.205, 0.235, 0.285), 0.14, 0.35)
	# Evenly lit soffit for the two low ground-floor halls (east gallery 3.66 m and
	# the west mezzanine underside): low diffuse albedo + a warm self-lit term.
	# The Web renderer limits each mesh to 8 lights, so the old pure-lit soffit
	# showed bright pools under the fills and went black between them; the
	# emission floor plus the dimmed albedo keeps the whole ceiling within a
	# narrow brightness band while still letting nearby lamps add soft gradients.
	library[SOFFIT_LIT] = Materials.with_tint(library[WHITE], Color(0.42, 0.415, 0.40), 0.88)
	if library[SOFFIT_LIT] is ShaderMaterial:
		var soffit_mat := library[SOFFIT_LIT] as ShaderMaterial
		soffit_mat.set_shader_parameter("emission_energy", SOFFIT_EMISSION)
		soffit_mat.set_shader_parameter("emission_tint", Color(1.0, 0.955, 0.90))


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
	_build_site()
	_build_ground()
	_build_volume_a()
	_build_volume_b()
	_build_atrium()
	_build_north_court()
	_build_bridge()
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
# visible luminaires and wall-art dressing.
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


## Thin dark-metal lining on a wall opening: 22 mm edge seated inside the
## reveal (jamb/head bodies overlap the opening edge by their full thickness)
## so the lining hides the wall cut faces. The previous flush-mounted version
## put the lining inner faces exactly on the opening edges, which z-fought
## with the wall_with_openings reveals (audit: 91 coplanar slots incl. a
## 1.02 m2 door conflict at x=5.8..6.2, y=0..3.2).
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
	# 门套座进洞口一个 edge（与 gallery_venue 同修法），消除与洞口切面的共面。
	for side: float in [-1.0, 1.0]:
		kit.chamfer_box(group, "lining_jamb",
			Vector3(side * (width * 0.5 - edge * 0.5), height * 0.5, 0.0),
			Vector3(edge, height, depth), DARK_STEEL, 0.004, false, Vector3.ZERO, false)
	kit.chamfer_box(group, "lining_head", Vector3(0.0, height - edge * 0.5, 0.0),
		Vector3(maxf(width - edge * 2.0, 0.01), edge, depth), DARK_STEEL, 0.004, false, Vector3.ZERO, false)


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
	# entry plaza, plus the two long brass axis inlays down the atrium.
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
	# The stair drops from the mezzanine's north edge into the tall hall. It is
	# now an open steel-and-oak flight: two slim black stringers carry oak treads
	# over white risers, so the white concrete wedge that used to fill the whole
	# side is gone. The space under the flight is genuinely open; the walk ramp
	# still follows the tread line, and the glass balustrades guard both sides.
	var stair_bottom := Vector3(-9.5, 0.02, -5.2)
	kit.stair("a_mezz_stair", stair_bottom, Vector3(0.0, 0.0, 1.0), 2.2, 5.2, 4.0, 20, WHITE, true, "", {
		"tread_material": OAK,
		"riser_material": WHITE,
		"stringer_material": DARK_STEEL,
		"nosing_material": BRASS,
		"stringer_width": 0.11,
		"stringer_depth": 0.30,
		"stringer_inset": 0.018,
		"tread_thickness": 0.062,
		"riser_thickness": 0.030,
		"nosing_overhang": 0.028,
	})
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
	# 钢板通道口只保留两处：地面门厅门与空中连桥口；原坡道平台那个
	# 1.8×2.8 m 的楼上门洞已封成整面白墙（坡道已拆，蓝框出口封堵）。
	kit.wall_with_openings(
		"b_west_low", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X0, 0.0, AT_Z1), 7.0, 0.32, WHITE,
		[
			{"offset": 10.0, "width": 3.0, "bottom": 0.0, "top": 3.2},
			# Sky bridge portal: sill lowered under the deck so the oak bridge
			# never shares a plane with the wall.
			{"offset": 16.0, "width": 2.8, "bottom": 3.88, "top": 6.8},
		],
		true, "stone_base", ""
	)
	_line_opening("b_west_door_trim", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X0, 0.0, AT_Z1), 10.0, 3.0, 0.0, 3.2, 0.32)
	_line_opening("b_west_bridge_trim", Vector3(B_X0, 0.0, B_Z0), Vector3(B_X0, 0.0, AT_Z1), 16.0, 2.8, 3.88, 6.8, 0.32)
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
	kit.floor_rect("b_upper_slab", Rect2(B_X0 + 0.16, B_Z0, B_X1 - B_X0 - 0.16, AT_Z1 - B_Z0), L1, 0.3, STONE)
	_level_rail("b_mezz_rail", Vector3(B_X0 + 0.18, 0.0, AT_Z1 - 0.12), Vector3(B_X1 - 0.18, 0.0, AT_Z1 - 0.12), L1, 1.04, 1.5, true, true, false)
	kit.beam_between("b_mezz_edge", Vector3(B_X0, L1 - 0.16, AT_Z1 - 0.03), Vector3(B_X1, L1 - 0.16, AT_Z1 - 0.03), 0.2, METAL, false, 0.1)


# ---------------------------------------------------------------------------
# Atrium: full-height north opening to the court, a nine-metre south glass
# facade, and the shallow dark reveal lines that give the white field scale.
# ---------------------------------------------------------------------------


func _build_atrium() -> void:
	# North end: two white piers frame a 5 m picture opening to the north court.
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
	_detail("court_portal_head", Vector3(-2.0, 9.185, AT_Z0), Vector3(5.03, 0.03, 0.5), DARK_STEEL)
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
# The tiny north court: 12 x 6 m of paving, low white walls, a relief back wall.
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
	# the wall reads as architecture instead of a blank field.
	var relief_x0 := -4.6
	for index in range(9):
		var x := relief_x0 + float(index) * 0.62
		var fin_height := 2.2 + 0.55 * absf(sin(float(index) * 1.1))
		_champher_relief_fin(x, fin_height, index)
	_detail("court_relief_shadow", Vector3(-2.2, 0.035, z0 + 0.17), Vector3(5.4, 0.02, 0.05), JOINT)
	# This court is a display room as well, so the planting ring, the tree, the
	# shrubs, the kerb uplights, the benches and the concrete seats that used to
	# dress the gravel are all gone. The relief wall, the low white walls, the
	# paving and the court fill light are what remains.


## One staggered relief fin on the courtyard back wall.
func _champher_relief_fin(x: float, height: float, index: int) -> void:
	var depth := 0.10 + 0.05 * float(index % 3)
	_chamfer("court_relief_fin", Vector3(x, height * 0.5 + 0.04, -17.82 - depth * 0.5),
		Vector3(0.20, height, depth), WHITE, 0.014)


# ---------------------------------------------------------------------------
# Sky bridge. The oak ramp, its landing, guard rails and support columns that
# used to climb the atrium were removed: the landing's upper doorway in the
# east wall is now a solid wall, so the bridge is reached through the west
# mezzanine stair instead.
# ---------------------------------------------------------------------------


func _build_bridge() -> void:
	# Bridge deck stops at the two wall faces (no 5 cm coplanar overlap with the
	# mezzanine slab) and gets a steel nosing at each end to hide the joint.
	kit.floor_rect("sky_bridge", Rect2(-6.0, BRIDGE_Z0, 12.0, BRIDGE_Z1 - BRIDGE_Z0), L1, 0.22, OAK)
	for x_end: float in [-6.0, 6.0]:
		_box("bridge_nosing", Vector3(x_end, L1 + 0.012, (BRIDGE_Z0 + BRIDGE_Z1) * 0.5), Vector3(0.24, 0.024, BRIDGE_Z1 - BRIDGE_Z0 + 0.06), METAL)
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
# Entrance: floating canopy and paved forecourt.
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
	# The entrance plaza is a display room too, so the benches along the canopy
	# edge, the two stone planters with their multi-stem trees and the tree-pit
	# uplights that only served that planting were removed. The canopy, its
	# columns, the soffit downlights and the paved forecourt stay.


# ---------------------------------------------------------------------------
# Site: the museum stands on a street block. A large ground plane replaces
# the void around the floating slabs; in front (south) a flush sidewalk, a
# shared-surface street and the opposite building row close the view in every
# direction. Every walking surface is exactly y = 0.0 so the visitor never
# meets a step.
# ---------------------------------------------------------------------------


func _build_site() -> void:
	var half := 26.0
	var front_z := 31.6
	var road_z0 := 20.6
	var road_z1 := 28.4
	# Street-plane ground continues to the horizon under everything.
	_box("site_base_ground", Vector3(0.0, -0.20, 22.0), Vector3(240.0, 0.30, 220.0), SITE_GROUND, false, 0.0, false)
	# Sidewalk / shared-surface street / opposite sidewalk (all flush, y=0).
	kit.floor_rect("site_sidewalk_south", Rect2(-59.0, 17.2, 118.0, road_z0 - 17.2), 0.0, 0.3, SITE_PAVE)
	kit.floor_rect("site_road", Rect2(-59.0, road_z0, 118.0, road_z1 - road_z0), 0.0, 0.3, SITE_ROAD)
	kit.floor_rect("site_sidewalk_north", Rect2(-59.0, road_z1, 118.0, 33.42 - road_z1), 0.0, 0.3, SITE_PAVE)
	# Gravel side courts beside the forecourt and the south terrace: a stone
	# apron against the slabs, then gravel out to the boundary walls.
	kit.floor_rect("site_court_west_path", Rect2(-7.8, 8.2, 1.8, 9.0), 0.0, 0.3, STONE)
	kit.floor_rect("site_court_west", Rect2(-half, 8.2, half - 7.8, 9.0), 0.0, 0.3, GRAVEL)
	kit.floor_rect("site_court_east_path", Rect2(19.0, 14.2, 1.2, 3.0), 0.0, 0.3, STONE)
	kit.floor_rect("site_court_east", Rect2(20.2, 14.2, half - 20.2, 3.0), 0.0, 0.3, GRAVEL)
	# Flush gutter slots separate paving from asphalt (no raised kerb).
	_paving_joint("site_gutter_south", Vector3(0.0, 0.0, road_z0), Vector3(118.0, 0.0, 0.24), DARK_STEEL)
	_paving_joint("site_gutter_north", Vector3(0.0, 0.0, road_z1), Vector3(118.0, 0.0, 0.24), DARK_STEEL)
	# Paving joints on the two sidewalks.
	for z: float in [18.9, 30.9]:
		_paving_joint("site_pave_joint", Vector3(0.0, 0.0, z), Vector3(118.0, 0.0, 0.024))
	for x: float in [-56.0, -52.0, -48.0, -44.0, -40.0, -36.0, -32.0, -28.0, -24.0, -20.0, -16.0, -12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0, 48.0, 52.0, 56.0]:
		_paving_joint("site_pave_joint", Vector3(x, 0.0, 18.9), Vector3(0.024, 0.0, 3.4))
	# Zebra crossing on the forecourt axis: seven horizontal bars 3.6 m long
	# (east-west across the 3.6 m crossing band) and 0.45 m deep, stepping
	# across the road from z = 21.3 to 27.3 so the crossing reads as a ladder
	# laid from the forecourt to the opposite building.
	for z: float in [21.3, 22.3, 23.3, 24.3, 25.3, 26.3, 27.3]:
		_detail("site_crosswalk", Vector3(0.0, 0.003, z), Vector3(3.6, 0.007, 0.45), SITE_PAINT)
	for x: float in [-57.9, -51.9, -45.9, -39.9, -33.9, -27.9, -21.9, -15.9, -9.9, -3.9, 3.9, 9.9, 15.9, 21.9, 27.9, 33.9, 39.9, 45.9, 51.9, 57.9]:
		_detail("site_lane_dash", Vector3(x, 0.003, 24.5), Vector3(2.6, 0.007, 0.14), SITE_PAINT)
	# Gravel-court edging.
	_paving_joint("site_court_edge_w", Vector3(-7.8, 0.0, 12.7), Vector3(0.03, 0.0, 9.0), DARK_STEEL)
	_paving_joint("site_court_edge_e", Vector3(20.2, 0.0, 15.7), Vector3(0.03, 0.0, 3.0), DARK_STEEL)
	# Boundary walls: white site walls with a dark metal coping close both
	# side courts and return to the two museum volumes.
	_site_wall("site_wall_west", Vector3(-half, 0.0, 8.05), Vector3(-half, 0.0, front_z), 2.6, true)
	_site_wall("site_wall_west_return", Vector3(-half, 0.0, 8.05), Vector3(A_X0, 0.0, 8.05), 2.6, false)
	_site_wall("site_wall_east", Vector3(half, 0.0, 14.05), Vector3(half, 0.0, front_z), 2.6, true)
	_site_wall("site_wall_east_return", Vector3(B_X1, 0.0, 14.05), Vector3(half, 0.0, 14.05), 2.6, false)
	_recess_line("site_wall_west_joint", Vector3(-half + 0.156, 0.0, 8.05), Vector3(-half + 0.156, 0.0, front_z), 1.2)
	_recess_line("site_wall_east_joint", Vector3(half - 0.156, 0.0, 14.05), Vector3(half - 0.156, 0.0, front_z), 1.2)
	_recess_line("site_wall_west_return_joint", Vector3(-half + 0.2, 0.0, 8.206), Vector3(A_X0 + 0.1, 0.0, 8.206), 1.2)
	_recess_line("site_wall_east_return_joint", Vector3(B_X1 + 0.1, 0.0, 13.894), Vector3(half - 0.2, 0.0, 13.894), 1.2)
	# Glass balustrade on the south terrace, now that paving lies outside it.
	_level_rail("terrace_rail_south", Vector3(6.08, 0.0, 17.12), Vector3(18.9, 0.0, 17.12), 0.0, 1.04, 1.55, true, false, true)
	_level_rail("terrace_rail_east", Vector3(18.9, 0.0, 14.3), Vector3(18.9, 0.0, 17.12), 0.0, 1.04, 1.5, true, false, true)
	# Street trees: a row in the west gravel court, one in the east court and
	# a loose row along the sidewalk (also beyond the walls for continuity).
	_site_tree("site_tree_w1", Vector3(-9.1, 0.0, 10.6), 6.2, 1.9, 311)
	_site_tree("site_tree_w2", Vector3(-9.1, 0.0, 13.2), 6.9, 2.05, 312)
	_site_tree("site_tree_w3", Vector3(-9.1, 0.0, 15.8), 6.3, 1.85, 313)
	_site_tree("site_tree_e1", Vector3(22.6, 0.0, 15.7), 6.4, 1.95, 321)
	_site_tree("site_tree_s1", Vector3(-30.5, 0.0, 19.3), 6.8, 2.1, 331)
	_site_tree("site_tree_s2", Vector3(-13.6, 0.0, 19.3), 6.5, 1.95, 332)
	_site_tree("site_tree_s3", Vector3(13.6, 0.0, 19.3), 6.9, 2.1, 333)
	_site_tree("site_tree_s4", Vector3(30.5, 0.0, 19.3), 6.6, 2.0, 334)
	# Two street lamps on the sidewalk edge.
	for x: float in [-9.5, 9.5]:
		kit.cylinder(architecture, "site_lamp_post", Vector3(x, 2.6, 20.15), 0.065, 5.2, DARK_STEEL, true, Vector3.ZERO, true, 12)
		kit.cylinder(architecture, "site_lamp_base", Vector3(x, 0.22, 20.15), 0.12, 0.44, DARK_STEEL, false, Vector3.ZERO, true, 12)
		_box("site_lamp_arm", Vector3(x, 5.16, 20.75), Vector3(0.07, 0.07, 1.2), DARK_STEEL)
		_box("site_lamp_head", Vector3(x, 5.12, 21.32), Vector3(0.34, 0.07, 0.62), DARK_STEEL)
		_box("site_lamp_lens", Vector3(x, 5.078, 21.32), Vector3(0.26, 0.024, 0.5), LENS, false, 0.0, false)
	# Opposite building row and distant skyline.
	_build_context_row()


func _site_wall(node_name: String, start: Vector3, end: Vector3, height: float, trim: bool) -> void:
	kit.wall_segment(node_name, start, end, height, 0.3, WHITE, true, trim)
	var dx := end.x - start.x
	var dz := end.z - start.z
	var length := sqrt(dx * dx + dz * dz)
	var yaw := rad_to_deg(atan2(-dz, dx))
	_box(node_name + "_cap", Vector3((start.x + end.x) * 0.5, height + 0.05, (start.z + end.z) * 0.5),
		Vector3(length + 0.14, 0.10, 0.42), JOINT, false, yaw)


func _site_tree(tag: String, base: Vector3, height: float, crown_radius: float, seed: int) -> void:
	# Square tree pit: soil field, dark-steel edging, a leaf-card tree (same
	# family as the planting in the other themed venues) and a trunk collider.
	_detail(tag + "_pit_soil", base + Vector3(0.0, 0.012, 0.0), Vector3(1.25, 0.024, 1.25), SOIL)
	for offset: Vector3 in [Vector3(0.0, 0.0, -0.66), Vector3(0.0, 0.0, 0.66), Vector3(-0.66, 0.0, 0.0), Vector3(0.66, 0.0, 0.0)]:
		var along_x := absf(offset.x) > 0.01
		_detail(tag + "_pit_edge", base + Vector3(offset.x, 0.006, offset.z),
			Vector3(0.05 if along_x else 1.42, 0.012, 1.42 if along_x else 0.05), DARK_STEEL)
	# 2026-12-20 资产优化：叶卡树换成 Poly Haven island_tree_01 真实扫描
	# （约 5 m 冠幅，按 1.3 缩放对齐旧 6.5 m 行道树轮廓）。
	var tree := add_hero_asset("tree_island_01", base, 137.0 + float(seed % 40), {"name": "hero_" + tag})
	if tree != null:
		tree.scale = Vector3.ONE * 1.3
	else:
		push_warning("Modern: site tree asset missing")
	kit.add_collision_cylinder(base + Vector3(0.0, 1.2, 0.0), 0.2, 2.4, Vector3.ZERO, tag + "_trunk")


func _context_block(
	tag: String,
	x0: float,
	x1: float,
	front_z: float,
	back_z: float,
	height: float,
	material_key: String,
	collision: bool = true
) -> void:
	var cx := (x0 + x1) * 0.5
	var cz := (front_z + back_z) * 0.5
	var w := x1 - x0
	var d := back_z - front_z
	_box(tag, Vector3(cx, height * 0.5, cz), Vector3(w, height, d), material_key, collision)
	# Parapet cap and a shadow reveal under it give the mass a clear cornice.
	_box(tag + "_cap", Vector3(cx, height + 0.11, cz), Vector3(w + 0.22, 0.22, d + 0.22), material_key)
	_detail(tag + "_reveal", Vector3(cx, height - 0.38, front_z - 0.01), Vector3(w, 0.035, 0.02), JOINT)


func _context_band(
	tag: String,
	cx: float,
	y0: float,
	y1: float,
	width: float,
	z_front: float,
	bays: int,
	with_sill: bool = true
) -> void:
	# Dark glazing panel 6 cm proud of the facade, with metal mullions and
	# slim top/bottom frame lines. Purely decorative, never adds collision.
	var cy := (y0 + y1) * 0.5
	var h := y1 - y0
	_box(tag + "_glass", Vector3(cx, cy, z_front - 0.03), Vector3(width - 0.06, h - 0.04, 0.06), CONTEXT_GLASS, false, 0.0, false)
	for index in range(bays + 1):
		var x := cx - width * 0.5 + width * float(index) / float(bays)
		_box(tag + "_mullion", Vector3(x, cy, z_front - 0.045), Vector3(0.07, h, 0.09), METAL, false, 0.0, false)
	if with_sill:
		for y: float in [y0, y1]:
			_detail(tag + "_frame", Vector3(cx, y, z_front - 0.05), Vector3(width + 0.14, 0.09, 0.1), METAL)


func _build_context_row() -> void:
	var front := 31.6
	# C1: long grey concrete block west of the axis.
	_context_block("context_c1", -38.0, -10.6, front, 43.0, 8.6, CONTEXT_GRAY)
	_context_band("context_c1_shop", -25.2, 0.45, 2.95, 20.8, front, 8)
	_box("context_c1_shop_canopy", Vector3(-25.2, 3.22, 30.92), Vector3(13.6, 0.14, 1.36), DARK_STEEL)
	_context_band("context_c1_ribbon_a", -25.2, 5.0, 6.1, 21.6, front, 8)
	_context_band("context_c1_ribbon_b", -25.2, 6.9, 7.4, 21.6, front, 8, false)
	_box("context_c1_bulkhead", Vector3(-29.5, 9.82, 37.4), Vector3(4.2, 2.0, 3.4), CONTEXT_GRAY)
	_box("context_c1_bulkhead_b", Vector3(-15.5, 9.42, 36.8), Vector3(3.0, 1.4, 2.8), CONTEXT_GRAY)
	# C2: white civic block set back on the axis, tall glazed slot + canopy.
	_context_block("context_c2", -10.2, 6.6, 33.4, 46.0, 11.2, CONTEXT_WHITE)
	_box("context_c2_slot", Vector3(-1.3, 3.9, 33.37), Vector3(3.6, 7.6, 0.06), CONTEXT_GLASS, false, 0.0, false)
	_box("context_c2_slot_jamb_w", Vector3(-3.32, 4.0, 33.32), Vector3(0.24, 7.9, 0.22), CONTEXT_GRAY)
	_box("context_c2_slot_jamb_e", Vector3(0.72, 4.0, 33.32), Vector3(0.24, 7.9, 0.22), CONTEXT_GRAY)
	_box("context_c2_slot_lintel", Vector3(-1.3, 7.82, 33.32), Vector3(4.28, 0.24, 0.22), CONTEXT_GRAY)
	_box("context_c2_canopy", Vector3(-1.3, 3.42, 32.48), Vector3(6.0, 0.16, 1.84), CONTEXT_GRAY)
	for x: float in [-2.4, -0.2]:
		_box("context_c2_slot_mullion", Vector3(x, 3.9, 33.32), Vector3(0.08, 7.6, 0.12), METAL, false, 0.0, false)
	for y: float in [2.55, 5.15]:
		_box("context_c2_slot_transom", Vector3(-1.3, y, 33.32), Vector3(3.6, 0.08, 0.12), METAL, false, 0.0, false)
	_context_band("context_c2_ribbon_a", -1.8, 8.4, 9.1, 13.2, 33.4, 6)
	_context_band("context_c2_ribbon_b", -1.8, 9.7, 10.2, 13.2, 33.4, 6, false)
	for index in range(6):
		_box("context_c2_fin", Vector3(1.5 + float(index) * 1.0, 9.6, 33.15), Vector3(0.16, 2.6, 0.5), CONTEXT_WHITE)
	_box("context_c2_bulkhead", Vector3(-6.2, 12.52, 40.5), Vector3(3.8, 2.2, 4.2), CONTEXT_WHITE)
	# C3: warm stone block east of the axis, pilasters over a glazed ground floor.
	_context_block("context_c3", 9.2, 27.0, front, 42.5, 7.2, CONTEXT_WARM)
	_context_band("context_c3_shop", 18.1, 0.45, 2.85, 14.2, front, 6)
	_context_band("context_c3_ribbon", 18.1, 4.6, 5.8, 14.2, front, 6)
	_box("context_c3_canopy", Vector3(18.1, 3.18, 30.95), Vector3(4.4, 0.14, 1.3), DARK_STEEL)
	for x: float in [12.4, 18.1, 23.8]:
		_box("context_c3_pilaster", Vector3(x, 3.6, 31.54), Vector3(0.42, 7.2, 0.2), CONTEXT_WARM)
	_box("context_c3_bulkhead", Vector3(13.0, 8.22, 37.2), Vector3(3.4, 1.8, 3.0), CONTEXT_WARM)
	# Flanking far blocks + end-of-street backdrop volumes.
	_context_block("context_c0", -48.0, -40.4, 30.6, 41.0, 10.2, CONTEXT_WHITE, false)
	_context_band("context_c0_ribbon_a", -44.2, 4.8, 5.8, 6.4, 30.6, 3)
	_context_band("context_c0_ribbon_b", -44.2, 7.3, 8.2, 6.4, 30.6, 3, false)
	_context_block("context_c4", 29.4, 40.5, 32.4, 43.0, 11.8, CONTEXT_GRAY, false)
	_context_band("context_c4_ribbon_a", 34.9, 5.6, 6.8, 9.6, 32.4, 4)
	_context_band("context_c4_ribbon_b", 34.9, 8.4, 9.4, 9.6, 32.4, 4, false)
	_context_block("context_end_w", -58.0, -47.4, 15.0, 27.0, 9.6, CONTEXT_WARM, false)
	_box("context_end_w_band_a", Vector3(-47.37, 5.6, 21.0), Vector3(0.06, 1.2, 8.8), CONTEXT_GLASS, false, 0.0, false)
	_box("context_end_w_band_b", Vector3(-47.37, 7.9, 21.0), Vector3(0.06, 0.7, 8.8), CONTEXT_GLASS, false, 0.0, false)
	_context_block("context_end_e", 45.0, 56.0, 16.0, 28.5, 8.6, CONTEXT_WHITE, false)
	_box("context_end_e_band_a", Vector3(44.97, 5.0, 22.2), Vector3(0.06, 1.1, 9.4), CONTEXT_GLASS, false, 0.0, false)
	_box("context_end_e_band_b", Vector3(44.97, 7.0, 22.2), Vector3(0.06, 0.7, 9.4), CONTEXT_GLASS, false, 0.0, false)
	# Alleys between the blocks are closed with 3 m gate walls (plus a darker
	# volume behind so nothing shows sky through the slot).
	_box("context_reveal_w", Vector3(-10.4, 4.3, 32.5), Vector3(0.6, 8.6, 1.8), CONTEXT_GRAY)
	kit.wall_segment("context_alley_e_wall", Vector3(6.6, -0.05, 32.6), Vector3(9.2, -0.05, 32.6), 3.05, 0.3, CONTEXT_GRAY, true, false)
	_box("context_alley_e_cap", Vector3(7.9, 3.05, 32.6), Vector3(2.74, 0.12, 0.42), JOINT)
	_detail("context_alley_e_gate", Vector3(7.9, 1.34, 32.43), Vector3(1.9, 2.5, 0.04), DARK_STEEL)
	_box("context_alley_e_back", Vector3(7.9, 4.6, 38.2), Vector3(2.2, 9.2, 8.4), CONTEXT_WHITE)
	kit.wall_segment("context_alley_ee_wall", Vector3(27.0, -0.05, 32.2), Vector3(29.4, -0.05, 32.2), 3.15, 0.3, CONTEXT_GRAY, true, false)
	_box("context_alley_ee_cap", Vector3(28.2, 3.15, 32.2), Vector3(2.54, 0.12, 0.42), JOINT)
	_detail("context_alley_ee_gate", Vector3(28.2, 1.4, 32.03), Vector3(1.8, 2.6, 0.04), DARK_STEEL)
	_box("context_alley_ee_back", Vector3(28.2, 5.6, 38.2), Vector3(2.2, 11.2, 8.4), CONTEXT_GRAY)
	kit.wall_segment("context_alley_ww_wall", Vector3(-40.4, -0.05, 31.1), Vector3(-38.0, -0.05, 31.1), 3.05, 0.3, CONTEXT_GRAY, true, false)
	_box("context_alley_ww_cap", Vector3(-39.2, 3.05, 31.1), Vector3(2.54, 0.12, 0.42), JOINT)
	_box("context_alley_ww_back", Vector3(-39.2, 4.2, 37.0), Vector3(2.2, 8.4, 8.0), CONTEXT_WHITE)
	# Distant skyline blocks north and north-west / north-east so the horizon
	# behind the museum is never a bare plane either.
	_context_block("context_n_back", -18.0, 18.0, -45.0, -33.0, 13.6, CONTEXT_WHITE, false)
	_box("context_n_back_band_a", Vector3(0.0, 9.4, -32.96), Vector3(30.0, 1.2, 0.06), CONTEXT_GLASS, false, 0.0, false)
	_box("context_n_back_band_b", Vector3(0.0, 11.4, -32.96), Vector3(30.0, 0.7, 0.06), CONTEXT_GLASS, false, 0.0, false)
	_context_block("context_nw", -54.0, -38.0, -28.0, -12.0, 11.2, CONTEXT_GRAY, false)
	_context_block("context_ne", 36.0, 50.0, -24.0, -8.0, 9.8, CONTEXT_WARM, false)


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
	# 低矮厅的吊顶用带均匀底光的专用材质（见 _theme_materials 的 SOFFIT_LIT）
	_soffit("b_ground_soffit", Rect2(6.1, -11.85, 12.7, 19.75), 3.66, SOFFIT_LIT)
	_soffit("a_mezz_soffit", Rect2(-19.25, 0.22, 13.05, 7.62), 3.66, SOFFIT_LIT)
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
	# Lobby downlights over the reception desk.
	for x: float in [7.4, 10.4, 13.4, 16.4]:
		kit.light_fixture(theme_props, "lobby_downlight", Vector3(x, 10.55, 11.0), "downlight", DARK_STEEL, LENS, 0.0, 1.4)


# ---------------------------------------------------------------------------
# Reception furniture (all under ThemeProps so graybox studies hide it).
# ---------------------------------------------------------------------------


func _build_props() -> void:
	# 2026-12-20 资产优化：旧家具整体退场后，按极简馆主题补一组真实扫描陈设
	# （Poly Haven CC0），不恢复旧的长凳群。中庭休闲角登记 floor_obstacles。
	# 入口前庭：门廊两侧真实盆栽（service 厅不参与布展，无需禁区）。
	add_hero_asset("potted_plant_b_01", Vector3(-4.9, 0.0, 12.6), -14.0, {"name": "hero_entry_plant"})
	add_hero_asset("potted_plant_a_01", Vector3(4.9, 0.0, 12.6), 14.0, {"name": "hero_entry_plant_b"})
	# 中庭东北角：两把中世纪休闲椅 + 现代茶几 + 竹芋（极简会客角）。
	add_hero_asset("lounge_chair_midcentury_01", Vector3(-4.9, 0.0, 6.4), 36.0, {"name": "hero_atrium_lounge_a"})
	add_hero_asset("lounge_chair_midcentury_01", Vector3(-4.4, 0.0, 4.9), 96.0, {"name": "hero_atrium_lounge_b"})
	add_hero_asset("coffee_table_modern_01", Vector3(-3.4, 0.0, 5.9), 18.0, {"name": "hero_atrium_coffee_table"})
	var atrium_plant := add_hero_asset("potted_calathea_01", Vector3(-5.5, 0.0, 3.6), 0.0, {"name": "hero_atrium_plant"})
	if atrium_plant != null:
		# calathea 原生 2.49 m 宽，×0.55 → 1.37 m 盆栽尺度。
		atrium_plant.scale = Vector3.ONE * 0.55
	# 南侧平台：两只 Poly Haven 种植箱 + 真灌木 + 草丛，台面西侧留出走道。
	add_hero_asset("planter_box_a_01", Vector3(8.2, 0.0, 16.4), 0.0, {"name": "hero_terrace_planter_a"})
	add_hero_asset("planter_box_b_01", Vector3(10.6, 0.0, 16.4), 0.0, {"name": "hero_terrace_planter_b"})
	add_hero_asset("shrub_c_01", Vector3(12.9, 0.0, 16.4), 42.0, {"name": "hero_terrace_shrub"})
	var terrace_grass_a := add_hero_asset("grass_tuft_01", Vector3(14.4, 0.0, 16.5), 90.0, {"name": "hero_terrace_grass"})
	if terrace_grass_a != null:
		# grass_tuft_01 原生 5.6 m 宽草浪，×0.25 → 1.4 m 一丛。
		terrace_grass_a.scale = Vector3.ONE * 0.25
	add_hero_asset("grass_tuft_02", Vector3(17.6, 0.0, 16.4), 200.0, {"name": "hero_terrace_grass_b"})


## Spawns an authored module under Architecture. The guardrails in
## _hero_level_railing are its only caller since the benches and stone planters
## left the halls; the venue no longer places any furniture hero asset.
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
	# Formerly under_ramp_fill: the ramp is gone, the fill stays to keep the
	# east half of the atrium floor as bright as the rest of the hall.
	add_omni("atrium_floor_fill_e", Vector3(3.8, 1.6, 2.0), 1.7, 9.0, lamp_warm, false)
	add_omni("north_court_fill", Vector3(0.0, 3.4, -15.0), 1.7, 11.0, sky_cool, false)
	# Street fill: the opposite row faces north and never sees the sun, so
	# shadowless fills over the road lift its facades out of the navy ambient.
	add_omni("site_street_fill_w", Vector3(-19.0, 7.6, 26.4), 3.2, 22.0, sky_warm, false)
	add_omni("site_street_fill_c", Vector3(0.0, 8.0, 27.2), 3.6, 23.0, sky_warm, false)
	add_omni("site_street_fill_e", Vector3(19.5, 7.6, 26.4), 3.2, 22.0, sky_warm, false)
	add_omni("site_court_fill_w", Vector3(-15.0, 3.6, 13.0), 1.5, 15.0, sky_cool, false)
	add_omni("site_court_fill_e", Vector3(22.6, 3.2, 15.6), 1.2, 10.0, sky_cool, false)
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
	# One accent per exhibit. Wall items get a shadowed spot aimed at the
	# canvas centre. The visible track bar / track-head meshes that used to
	# accompany it were removed: they read as black sticks on the white walls
	# and on the exterior glass, and carried no light of their own (the
	# SpotLight below is the only emitter, so the illumination is unchanged).
	for marker in anchors:
		var forward := -marker.global_transform.basis.z
		var base := marker.global_position
		if String(marker.get_meta("kind", "")) == "wall":
			var art_center := base + Vector3(0.0, 2.17, 0.0) + forward * 0.12
			var head := base + Vector3(0.0, 3.52, 0.0) + forward * 0.16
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
