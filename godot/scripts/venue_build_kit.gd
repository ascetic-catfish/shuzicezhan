extends "res://scripts/geometry_kit.gd"
class_name VenueBuildKit
## Shared architectural primitives for the five Gate 4 venues.
##
## The kit is deliberately higher-level than GeometryKit: floors, walls with
## openings, stairs/ramps, railings, curved walls, roofs, skylights and labels.
## Each theme script composes these primitives differently; the shared kit is
## the reuse boundary, not a copied venue. All visible pieces also write their
## collision into the venue's single StaticBody3D.
##
## Gate 7 adds building detail at the shared layer: every wall segment that
## springs from a floor gets a stone skirting with a shadow groove, every wall
## opening gets a casing (or can opt out with `casing_material = ""`), stair
## treads get anti-slip nosings with chamfered handrail caps and railing posts
## get base plates. Those details are resolved through `detail_material()`, so
## they survive the parallel PBR -> ShaderMaterial port without assuming a
## material class.

const FONT: FontVariation = preload("res://ui/font_signage.tres")

const TRIM_MIN_HEIGHT := 1.6
const TRIM_MIN_THICKNESS := 0.1
const TRIM_BOARD_HEIGHT := 0.09
const TRIM_BOARD_DEPTH := 0.016
const CASING_MAX_WIDTH := 5.2
const CASING_MAX_HEIGHT := 3.8
const CASING_MIN_WIDTH := 0.5
const CASING_MIN_HEIGHT := 0.9


func _init(root: Node3D, collision: StaticBody3D, material_library: Dictionary) -> void:
	super._init(root, collision, material_library)


func floor_rect(
	node_name: String,
	rect: Rect2,
	top_y: float,
	thickness: float,
	material_key: String,
	collision: bool = true
) -> MeshInstance3D:
	var center := Vector3(rect.position.x + rect.size.x * 0.5, top_y - thickness * 0.5, rect.position.y + rect.size.y * 0.5)
	return box(architecture_root, node_name, center, Vector3(rect.size.x, thickness, rect.size.y), material_key, collision)


func ceiling_rect(
	node_name: String,
	rect: Rect2,
	underside_y: float,
	thickness: float,
	material_key: String
) -> MeshInstance3D:
	var center := Vector3(rect.position.x + rect.size.x * 0.5, underside_y + thickness * 0.5, rect.position.y + rect.size.y * 0.5)
	return box(architecture_root, node_name, center, Vector3(rect.size.x, thickness, rect.size.y), material_key, false)


func wall_segment(
	node_name: String,
	start: Vector3,
	end: Vector3,
	height: float,
	thickness: float,
	material_key: String,
	collision: bool = true,
	trim: bool = true,
	trim_material: String = "stone_base"
) -> MeshInstance3D:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.001:
		return null
	var yaw := atan2(-horizontal.z, horizontal.x)
	var center := (start + end) * 0.5 + Vector3(0.0, height * 0.5, 0.0)
	var instance := box(architecture_root, node_name, center, Vector3(length, height, thickness), material_key, collision, Vector3(0.0, yaw, 0.0))
	if trim and _trim_allowed(height, thickness, start.y):
		_add_wall_skirting(node_name + "_trim", [{"start": start, "end": end}], start.y, thickness, trim_material)
	return instance


## Wall base detail is allowed only for walls that stand on a finished floor:
## tall enough to take a 9 cm board, thick enough to carry a 1.6 cm projection
## and springing from the ground plane (buried or mezzanine-starting walls would
## otherwise show a band floating in mid air).
func _trim_allowed(height: float, thickness: float, base_y: float) -> bool:
	if height < TRIM_MIN_HEIGHT or thickness < TRIM_MIN_THICKNESS:
		return false
	return base_y >= -0.02 and base_y <= 0.08


## Wall skirting built as two merged meshes per wall: one mesh holds both faces'
## chamfered boards, one holds both shadow grooves. A facade split into ten
## pieces by ten openings still costs two draw calls for trim instead of forty
## meshes, while the result stays a plain MeshInstance3D (no MultiMesh instancing
## path, so nothing can be dropped by scaling edge cases).
## No collision is added: a 1.6 cm board must never become a step.
func _add_wall_skirting(
	node_name: String,
	runs: Array,
	base_y: float,
	thickness: float,
	trim_material: String
) -> void:
	if runs.is_empty():
		return
	var first: Dictionary = runs[0]
	var base: Vector3 = first.get("start", Vector3.ZERO)
	var first_end: Vector3 = first.get("end", Vector3.ZERO)
	var axis := Vector3(first_end.x - base.x, 0.0, first_end.z - base.z)
	if axis.length() < 0.001:
		return
	axis = axis.normalized()
	var yaw := atan2(-axis.z, axis.x)
	var board_st := SurfaceTool.new()
	board_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var groove_st := SurfaceTool.new()
	groove_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for raw in runs:
		if not raw is Dictionary:
			continue
		var run: Dictionary = raw
		var start: Vector3 = run.get("start", Vector3.ZERO)
		var end: Vector3 = run.get("end", Vector3.ZERO)
		var length := Vector3(end.x - start.x, 0.0, end.z - start.z).length()
		if length < 0.22:
			continue
		var x0 := (start - base).dot(axis)
		var x1 := x0 + length
		# 踢脚板两端内缩 2 mm：端面若与墙体端面同面，会沿墙端 0.016×0.09 m 的
		# 小截面来回闪（六馆审计里 west_garden_wall_trim_board 等成批出现）。
		var bx0 := x0 + 0.002
		var bx1 := x1 - 0.002
		for side: float in [-1.0, 1.0]:
			# Board: 2 mm embedded into the wall face, so the back never z-fights
			# and the chamfered profile reads as a soft bullnose under light.
			var board_z := side * (thickness * 0.5 + TRIM_BOARD_DEPTH * 0.5 - 0.002)
			_append_trim_beam(board_st, bx0, bx1, 0.0, TRIM_BOARD_HEIGHT, board_z, TRIM_BOARD_DEPTH, 0.006)
			# 3 mm shadow groove above the board, recessed against it.
			var groove_z := side * 0.005
			_append_trim_box(groove_st, bx0, bx1, TRIM_BOARD_HEIGHT, TRIM_BOARD_HEIGHT + 0.003,
				groove_z - 0.005, groove_z + 0.005)
	var wall_basis := Basis(Vector3.UP, yaw)
	_add_trim_mesh_instance(node_name + "_board", board_st, trim_material,
		Transform3D(wall_basis, Vector3(base.x, base_y, base.z)))
	_add_trim_mesh_instance(node_name + "_groove", groove_st, "black",
		Transform3D(wall_basis, Vector3(base.x, base_y, base.z)))


## Appends one octagonal, chamfered board to a wall-local SurfaceTool. Local X
## runs along the wall, Y is up and Z is the wall normal, so a whole wall of trim
## can be merged into a single mesh.
func _append_trim_beam(
	st: SurfaceTool,
	x0: float,
	x1: float,
	y0: float,
	height: float,
	z_center: float,
	depth: float,
	chamfer: float
) -> void:
	var half_d := depth * 0.5
	var half_h := height * 0.5
	var c := clampf(chamfer, 0.0, minf(depth, height) * 0.24)
	var inner_d := half_d - c
	var inner_h := half_h - c
	var y_center := y0 + half_h
	# Counter-clockwise octagonal cross-section in the (Z, Y) plane.
	var polygon: Array[Vector2] = [
		Vector2(z_center + half_d, y_center - inner_h),
		Vector2(z_center + half_d, y_center + inner_h),
		Vector2(z_center + inner_d, y_center + half_h),
		Vector2(z_center - inner_d, y_center + half_h),
		Vector2(z_center - half_d, y_center + inner_h),
		Vector2(z_center - half_d, y_center - inner_h),
		Vector2(z_center - inner_d, y_center - half_h),
		Vector2(z_center + inner_d, y_center - half_h),
	]
	var count := polygon.size()
	for index in range(count):
		var a: Vector2 = polygon[index]
		var b: Vector2 = polygon[(index + 1) % count]
		var dz := b.x - a.x
		var dy := b.y - a.y
		var normal := Vector3(0.0, -dz, dy).normalized()
		_add_quad_vertices(st, Vector3(x0, a.y, a.x), Vector3(x0, b.y, b.x),
			Vector3(x1, b.y, b.x), Vector3(x1, a.y, a.x), normal)
	for sign_x: float in [-1.0, 1.0]:
		var x := x0 if sign_x < 0.0 else x1
		var normal := Vector3(sign_x, 0.0, 0.0)
		var origin := Vector3(x, polygon[0].y, polygon[0].x)
		for index in range(1, count - 1):
			var b := Vector3(x, polygon[index].y, polygon[index].x)
			var c2 := Vector3(x, polygon[index + 1].y, polygon[index + 1].x)
			_add_tri_vertices(st, origin, b, c2, normal)


## Appends one axis-aligned box to a wall-local SurfaceTool.
func _append_trim_box(
	st: SurfaceTool,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z0: float,
	z1: float
) -> void:
	var min_v := Vector3(x0, y0, z0)
	var max_v := Vector3(x1, y1, z1)
	var axes: Array[int] = [0, 1, 2]
	for axis in axes:
		for sign_value: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = sign_value
			var other_a := (axis + 1) % 3
			var other_b := (axis + 2) % 3
			var p0 := Vector3.ZERO
			var p1 := Vector3.ZERO
			var p2 := Vector3.ZERO
			var p3 := Vector3.ZERO
			var plane := max_v[axis] if sign_value > 0.0 else min_v[axis]
			p0[axis] = plane; p1[axis] = plane; p2[axis] = plane; p3[axis] = plane
			p0[other_a] = min_v[other_a]; p0[other_b] = min_v[other_b]
			p1[other_a] = max_v[other_a]; p1[other_b] = min_v[other_b]
			p2[other_a] = max_v[other_a]; p2[other_b] = max_v[other_b]
			p3[other_a] = min_v[other_a]; p3[other_b] = max_v[other_b]
			_add_quad_vertices(st, p0, p1, p2, p3, normal)


## Commits a merged trim SurfaceTool into one MeshInstance3D under the venue.
func _add_trim_mesh_instance(
	node_name: String,
	st: SurfaceTool,
	material_key: String,
	transform: Transform3D
) -> void:
	var mesh := st.commit()
	if mesh == null:
		return
	var instance := MeshInstance3D.new()
	instance.name = _unique_name(node_name)
	instance.mesh = mesh
	instance.material_override = detail_material(material_key)
	instance.transform = transform
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture_root.add_child(instance)
	mesh_count += 1


## Door/window casing guarding: only human-scaled openings get a surround; a
## 17 m glazed ribbon or a 4 m+ portal reads better with its bespoke reveal.
func _casing_allowed(width: float, opening_height: float, bottom: float, wall_height: float) -> bool:
	if width < CASING_MIN_WIDTH or width > CASING_MAX_WIDTH:
		return false
	if opening_height < CASING_MIN_HEIGHT or opening_height > CASING_MAX_HEIGHT:
		return false
	if bottom < -0.02:
		return false
	return bottom + opening_height <= wall_height + 0.05


## Builds the door or window surround for one opening in a wall run.
func _opening_casing(
	start: Vector3,
	direction: Vector3,
	offset: float,
	width: float,
	bottom: float,
	top: float,
	wall_height: float,
	thickness: float,
	casing_material: String
) -> void:
	var opening_height := top - bottom
	if not _casing_allowed(width, opening_height, bottom, wall_height):
		return
	var yaw := atan2(-direction.z, direction.x)
	var center := start + direction * (offset + width * 0.5)
	if bottom <= 0.02:
		door_frame(architecture_root, "door_casing",
			Vector3(center.x, start.y, center.z), width, opening_height, thickness,
			casing_material, rad_to_deg(yaw), casing_material)
	else:
		window_frame(architecture_root, "window_casing",
			Vector3(center.x, start.y + bottom, center.z), width, opening_height, thickness,
			casing_material, rad_to_deg(yaw), casing_material)


func wall_x(
	node_name: String,
	z: float,
	x_start: float,
	x_end: float,
	base_y: float,
	height: float,
	thickness: float,
	material_key: String,
	collision: bool = true
) -> MeshInstance3D:
	return wall_segment(node_name, Vector3(x_start, base_y, z), Vector3(x_end, base_y, z), height, thickness, material_key, collision)


func wall_z(
	node_name: String,
	x: float,
	z_start: float,
	z_end: float,
	base_y: float,
	height: float,
	thickness: float,
	material_key: String,
	collision: bool = true
) -> MeshInstance3D:
	return wall_segment(node_name, Vector3(x, base_y, z_start), Vector3(x, base_y, z_end), height, thickness, material_key, collision)


func wall_with_openings(
	node_name: String,
	start: Vector3,
	end: Vector3,
	height: float,
	thickness: float,
	material_key: String,
	openings: Array,
	trim: bool = true,
	trim_material: String = "stone_base",
	casing_material: String = "stone_trim"
) -> int:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.001:
		return 0
	var direction := horizontal / length
	var yaw := atan2(-horizontal.z, horizontal.x)
	var pieces: Array[Dictionary] = []
	var sorted := openings.duplicate(true)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("offset", 0.0)) < float(b.get("offset", 0.0))
	)
	var cursor := 0.0
	for raw in sorted:
		if not raw is Dictionary:
			continue
		var opening: Dictionary = raw
		var offset := clampf(float(opening.get("offset", 0.0)), 0.0, length)
		var width := clampf(float(opening.get("width", 1.0)), 0.05, length)
		var bottom := clampf(float(opening.get("bottom", 0.0)), 0.0, height)
		var top := clampf(float(opening.get("top", height)), bottom + 0.05, height)
		if offset > cursor + 0.001:
			pieces.append({"from": cursor, "to": offset, "bottom": 0.0, "top": height})
		if bottom > 0.001:
			pieces.append({"from": offset, "to": minf(offset + width, length), "bottom": 0.0, "top": bottom})
		if top < height - 0.001:
			pieces.append({"from": offset, "to": minf(offset + width, length), "bottom": top, "top": height})
		cursor = maxf(cursor, offset + width)
	if cursor < length - 0.001:
		pieces.append({"from": cursor, "to": length, "bottom": 0.0, "top": height})
	var made := 0
	var skirt_runs: Array = []
	for piece in pieces:
		var from := float(piece["from"])
		var to := float(piece["to"])
		var bottom := float(piece["bottom"])
		var top := float(piece["top"])
		var seg_height := top - bottom
		var seg_length := to - from
		if seg_height <= 0.001 or seg_length <= 0.001:
			continue
		var center := start + direction * (from + seg_length * 0.5) + Vector3(0.0, bottom + seg_height * 0.5, 0.0)
		box(architecture_root, "%s_%02d" % [node_name, made], center, Vector3(seg_length, seg_height, thickness), material_key, true, Vector3(0.0, yaw, 0.0))
		# Skirting follows every grounded segment only, so it dies into the
		# opening jambs instead of bridging a door or a window sill.
		if bottom <= 0.001:
			skirt_runs.append({"start": start + direction * from, "end": start + direction * to})
		made += 1
	if trim and not skirt_runs.is_empty() and _trim_allowed(height, thickness, start.y):
		_add_wall_skirting(node_name + "_trim", skirt_runs, start.y, thickness, trim_material)
	if not casing_material.is_empty():
		for raw in sorted:
			if not raw is Dictionary:
				continue
			var opening: Dictionary = raw
			var offset := clampf(float(opening.get("offset", 0.0)), 0.0, length)
			var width := clampf(float(opening.get("width", 1.0)), 0.05, length)
			var bottom := clampf(float(opening.get("bottom", 0.0)), 0.0, height)
			var top := clampf(float(opening.get("top", height)), bottom + 0.05, height)
			_opening_casing(start, direction, offset, width, bottom, top, height, thickness, casing_material)
	return made


## Architectural stair: one flight of treads on two structural stringers.
##
## The old generator stacked full-height boxes, so every stair automatically
## grew a solid triangular side wall and a tall blank rectangle at the upper
## cut. That silhouette belongs to a poured concrete service stair, not to a
## gallery. This version keeps the walk surface as a separate invisible ramp
## (unchanged collision contract) and builds the visible stair as:
##   * a tread slab per step (with a small structural overhang),
##   * a riser per step, or an open slit when `open_riser` is set,
##   * two sloped stringers under the tread edges (the honest structure),
##   * optional handrails on both sides.
## Nothing fills the under-stair volume, so the back of the flight is an open
## structure that must meet a landing, wall or designed screen. Themes own that
## architectural closure (see campus / chinese / modern venue builders).
##
## `options` keys (all optional):
##   tread_material, riser_material, stringer_material, nosing_material,
##   tread_thickness, riser_thickness, nosing_overhang, open_riser,
##   stringers, stringer_width, stringer_depth, stringer_inset,
##   center_stringer, center_stringer_width, center_stringer_depth,
##   handrail_sides (Array of float in {-0.5, 0.5}), handrail_height.
func stair(
	node_name: String,
	start: Vector3,
	direction: Vector3,
	width: float,
	run: float,
	rise: float,
	steps: int,
	material_key: String,
	collision: bool = true,
	handrail_material: String = "",
	options: Dictionary = {}
) -> Node3D:
	steps = maxi(2, steps)
	var horizontal := Vector3(direction.x, 0.0, direction.z).normalized()
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = start
	# local -Z points up the stair.
	group.rotation.y = atan2(-horizontal.x, -horizontal.z)
	architecture_root.add_child(group)
	var tread := run / float(steps)
	var riser := rise / float(steps)
	var tread_material := String(options.get("tread_material", material_key))
	var riser_material := String(options.get("riser_material", material_key))
	var stringer_material := String(options.get("stringer_material", "dark_steel"))
	var nosing_material := String(options.get("nosing_material", ""))
	var tread_thickness := clampf(float(options.get("tread_thickness", 0.065)), 0.025, riser * 0.72)
	var riser_thickness := clampf(float(options.get("riser_thickness", 0.028)), 0.016, tread * 0.2)
	var nosing_overhang := clampf(float(options.get("nosing_overhang", 0.025)), 0.0, tread * 0.25)
	var open_riser := bool(options.get("open_riser", false))
	var show_stringers := bool(options.get("stringers", true))
	var stringer_width := clampf(float(options.get("stringer_width", 0.16)), 0.04, width * 0.3)
	var stringer_depth := clampf(float(options.get("stringer_depth", 0.34)), 0.12, 0.8)
	var stringer_inset := clampf(float(options.get("stringer_inset", 0.05)), 0.0, width * 0.2)
	var center_stringer := bool(options.get("center_stringer", false))
	var center_width := clampf(float(options.get("center_stringer_width", 0.11)), 0.04, width * 0.2)
	var center_depth := clampf(float(options.get("center_stringer_depth", 0.24)), 0.1, 0.6)

	for index in range(steps):
		var step_height := riser * float(index + 1)
		var z_front := -(tread * float(index))
		var tread_center_z := z_front - tread * 0.5 + nosing_overhang * 0.5
		# The slab overhangs the riser by `nosing_overhang`; it is a real
		# cantilevered tread, not the exposed top face of a solid block.
		box(group, "tread", Vector3(0.0, step_height - tread_thickness * 0.5, tread_center_z),
			Vector3(width, tread_thickness, tread + nosing_overhang), tread_material, false)
		if not open_riser:
			var riser_height := maxf(0.02, riser - tread_thickness)
			box(group, "riser",
				Vector3(0.0, step_height - tread_thickness - riser_height * 0.5, z_front - riser_thickness * 0.5),
				Vector3(width, riser_height, riser_thickness), riser_material, false)
		if not nosing_material.is_empty():
			# The strip is flush with the top of the tread so it reads as a fine
			# metal inlay rather than a second stair edge.
			detail_box(group, "tread_nosing",
				Vector3(0.0, step_height + 0.002, z_front + nosing_overhang - 0.018),
				Vector3(width + 0.004, 0.006, 0.026), nosing_material, Vector3.ZERO, false)

	if show_stringers:
		# The top edge of each stringer sits just below the tread slabs. Its
		# centreline is dropped by (depth / 2 + tread thickness), so the beam
		# depth hangs below the flight and leaves the steps visibly floating on
		# a pair of beams instead of growing out of a solid wedge.
		var drop := stringer_depth * 0.5 + tread_thickness - 0.012
		var profile_start := Vector3(0.0, 0.0, 0.02)
		var profile_end := Vector3(0.0, rise, -run - 0.02)
		for side: float in [-1.0, 1.0]:
			var x: float = side * (width * 0.5 - stringer_inset - stringer_width * 0.5)
			var from := profile_start + Vector3(x, -drop, 0.0)
			var to := profile_end + Vector3(x, -drop, 0.0)
			chamfer_beam_between(group, "stair_stringer", from, to,
				stringer_width, stringer_depth, stringer_material, 0.012, true)
		if center_stringer:
			var from_c := profile_start + Vector3(0.0, -(center_depth * 0.5 + tread_thickness - 0.012), 0.0)
			var to_c := profile_end + Vector3(0.0, -(center_depth * 0.5 + tread_thickness - 0.012), 0.0)
			chamfer_beam_between(group, "stair_spine", from_c, to_c,
				center_width, center_depth, stringer_material, 0.01, true)

	if collision:
		var slope := atan2(rise, run)
		var ramp_length := sqrt(run * run + rise * rise)
		# The collision box is centered on the *surface* midpoint and then sunk
		# by half its thickness along the slope normal. This keeps the top face
		# on the tread line instead of floating half a rise above the bottom.
		var surface_mid: Vector3 = start + horizontal * (run * 0.5) + Vector3.UP * (rise * 0.5)
		var basis: Basis = Basis(Vector3.UP, group.rotation.y) * Basis(Vector3.RIGHT, slope)
		add_collision_transform(surface_mid - basis * Vector3.UP * 0.18, basis, Vector3(width, 0.36, ramp_length), node_name + "_ramp")
	if not handrail_material.is_empty():
		var rail_sides: Array = options.get("handrail_sides", [-0.5, 0.5])
		var rail_height := clampf(float(options.get("handrail_height", 0.95)), 0.85, 1.1)
		for side_value: float in rail_sides:
			var rail_start: Vector3 = start + Vector3(horizontal.z, 0.0, -horizontal.x) * (width * side_value) + Vector3(0.0, rail_height, 0.0)
			var rail_end: Vector3 = start + horizontal * run + Vector3(horizontal.z, 0.0, -horizontal.x) * (width * side_value) + Vector3(0.0, rise + rail_height, 0.0)
			# Flat under-rail plus a wider chamfered top cap: the handrail now
			# has a profile instead of being one square bar.
			chamfer_beam_between(architecture_root, "stair_handrail_core", rail_start, rail_end,
				0.055, 0.04, handrail_material, 0.006, false)
			chamfer_beam_between(architecture_root, "stair_handrail_cap",
				rail_start + Vector3(0.0, 0.035, 0.0), rail_end + Vector3(0.0, 0.035, 0.0),
				0.09, 0.03, handrail_material, 0.010, false)
			var post_start: Vector3 = start + Vector3(horizontal.z, 0.0, -horizontal.x) * (width * side_value)
			var post_end: Vector3 = post_start + horizontal * run + Vector3(0.0, rise, 0.0)
			for t_value: float in [0.0, 0.5, 1.0]:
				var post_pos: Vector3 = post_start.lerp(post_end, t_value) + Vector3(0.0, 0.55, 0.0)
				chamfer_box(architecture_root, "stair_post", post_pos, Vector3(0.08, 1.1, 0.08),
					handrail_material, 0.008, false, Vector3.ZERO, false)
				# 60 x 12 mm base plate so the post lands on the tread instead of
				# floating on its square cut.
				detail_box(architecture_root, "stair_post_base",
					Vector3(post_pos.x, post_start.y + rise * t_value + 0.006, post_pos.z),
					Vector3(0.15, 0.012, 0.15), "dark_steel", Vector3.ZERO, false)
	return group


func ramp(
	node_name: String,
	start: Vector3,
	end: Vector3,
	width: float,
	thickness: float,
	material_key: String,
	collision: bool = true
) -> MeshInstance3D:
	var delta := end - start
	var length := delta.length()
	if length < 0.001:
		return null
	var mid := (start + end) * 0.5
	var basis := Basis.looking_at(delta, Vector3.UP)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(width, thickness, length)
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = materials[material_key]
	mesh_instance.transform = Transform3D(basis, mid)
	architecture_root.add_child(mesh_instance)
	mesh_count += 1
	if collision:
		add_collision_transform(mid - basis * Vector3.UP * thickness * 0.5, basis, Vector3(width, 0.25, length), node_name)
	return mesh_instance


func railing(
	node_name: String,
	start: Vector3,
	end: Vector3,
	height: float,
	post_spacing: float,
	material_key: String,
	base_y: float = 0.0,
	collision: bool = false,
	glass_pane: bool = false
) -> int:
	var delta := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := delta.length()
	if length < 0.01:
		return 0
	var direction := delta / length
	var posts := maxi(2, int(ceil(length / maxf(post_spacing, 0.3))) + 1)
	for index in range(posts):
		var t := float(index) / float(posts - 1)
		var pos := start.lerp(end, t)
		box(architecture_root, node_name + "_post", Vector3(pos.x, base_y + height * 0.5, pos.z), Vector3(0.07, height, 0.07), material_key, false)
		# 90 x 8 mm base plate (a touch wider than the 70 mm post) puts the post
		# on a real shoe plate instead of letting the square cut meet the floor.
		detail_box(architecture_root, node_name + "_post_base",
			Vector3(pos.x, base_y + 0.004, pos.z), Vector3(0.09, 0.008, 0.09), "dark_steel", Vector3.ZERO, false)
	# Top rail: flat bar under a 90 mm chamfered cap, so the handrail catches a
	# soft highlight instead of a 75 mm square edge.
	chamfer_beam_between(architecture_root, node_name + "_top_core",
		Vector3(start.x, base_y + height - 0.012, start.z), Vector3(end.x, base_y + height - 0.012, end.z),
		0.055, 0.032, material_key, 0.006, false)
	chamfer_beam_between(architecture_root, node_name + "_top_cap",
		Vector3(start.x, base_y + height + 0.018, start.z), Vector3(end.x, base_y + height + 0.018, end.z),
		0.09, 0.034, material_key, 0.010, false)
	if glass_pane:
		# Laminated glass infill clamped at every post; collision stays the
		# single thin box below so the visitor still cannot walk through.
		detail_box(architecture_root, node_name + "_glass",
			Vector3((start.x + end.x) * 0.5, base_y + height * 0.55, (start.z + end.z) * 0.5),
			Vector3(length - 0.08, height * 0.55, 0.012), "display_glass",
			Vector3(0.0, atan2(-direction.z, direction.x), 0.0), false)
		for index in range(posts):
			var t := float(index) / float(posts - 1)
			var pos := start.lerp(end, t)
			detail_box(architecture_root, node_name + "_glass_clamp",
				Vector3(pos.x, base_y + height * 0.55, pos.z), Vector3(0.062, 0.05, 0.035),
				"dark_steel", Vector3.ZERO, false)
	else:
		chamfer_beam_between(architecture_root, node_name + "_mid",
			Vector3(start.x, base_y + height * 0.55, start.z), Vector3(end.x, base_y + height * 0.55, end.z),
			0.035, 0.035, material_key, 0.004, false)
	if collision:
		var center := (start + end) * 0.5 + Vector3(0.0, base_y + height * 0.5, 0.0)
		var yaw := atan2(direction.x, direction.z)
		add_collision_box(center, Vector3(0.18, height, length), Vector3(0.0, yaw, 0.0), node_name + "_collision")
	return posts


func beam_between(
	node_name: String,
	start: Vector3,
	end: Vector3,
	thickness: float,
	material_key: String,
	collision: bool = false,
	width: float = -1.0
) -> MeshInstance3D:
	var delta := end - start
	var length := delta.length()
	if length < 0.001:
		return null
	var basis := Basis.looking_at(delta, Vector3.UP)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	var box_mesh := BoxMesh.new()
	var w := width if width > 0.0 else thickness
	box_mesh.size = Vector3(w, thickness, length)
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = materials[material_key]
	mesh_instance.transform = Transform3D(basis, (start + end) * 0.5)
	architecture_root.add_child(mesh_instance)
	mesh_count += 1
	if collision:
		add_collision_transform((start + end) * 0.5, basis, Vector3(w, thickness, length), node_name)
	return mesh_instance


func curved_wall(
	node_name: String,
	center: Vector3,
	radius: float,
	angle_from: float,
	angle_to: float,
	height: float,
	thickness: float,
	material_key: String,
	segments: int = 20,
	collision: bool = true,
	skip_angles: Array = []
) -> int:
	segments = maxi(4, segments)
	var made := 0
	for index in range(segments):
		var t0 := float(index) / float(segments)
		var t1 := float(index + 1) / float(segments)
		var a0 := lerpf(angle_from, angle_to, t0)
		var a1 := lerpf(angle_from, angle_to, t1)
		var am := (a0 + a1) * 0.5
		var skip := false
		for raw in skip_angles:
			var span: Dictionary = raw
			var from := float(span.get("from", 0.0))
			var to := float(span.get("to", 0.0))
			if am >= from and am <= to:
				skip = true
				break
		if skip:
			continue
		var p0 := center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var mid := (p0 + p1) * 0.5
		var direction := p1 - p0
		var length := direction.length()
		if length < 0.001:
			continue
		# The box's local X carries the chord length, so the yaw must map local X
		# onto the chord. atan2(direction.x, direction.z) would align local Z
		# instead, turning every ring segment into a radial fin with gaps.
		var yaw := atan2(-direction.z, direction.x)
		box(architecture_root, "%s_%02d" % [node_name, made], Vector3(mid.x, center.y + height * 0.5, mid.z), Vector3(length, height, thickness), material_key, collision, Vector3(0.0, yaw, 0.0))
		made += 1
	return made


func annulus_floor(
	node_name: String,
	center: Vector3,
	inner_radius: float,
	outer_radius: float,
	thickness: float,
	material_key: String,
	segments: int = 24
) -> int:
	segments = maxi(8, segments)
	var made := 0
	for index in range(segments):
		var a0 := TAU * float(index) / float(segments)
		var a1 := TAU * float(index + 1) / float(segments)
		var am := (a0 + a1) * 0.5
		var mid_radius := (inner_radius + outer_radius) * 0.5
		var length := (outer_radius - inner_radius) / cos(TAU / float(segments) * 0.5)
		var p0 := center + Vector3(cos(a0) * mid_radius, 0.0, sin(a0) * mid_radius)
		var p1 := center + Vector3(cos(a1) * mid_radius, 0.0, sin(a1) * mid_radius)
		var mid := (p0 + p1) * 0.5
		var direction := p1 - p0
		var arc_len := direction.length()
		if arc_len < 0.001:
			continue
		var yaw := atan2(direction.x, direction.z)
		# A radial box per segment; rotation aligns the radial thickness across
		# the ring, not along the arc.
		var radial := Vector3(cos(am), 0.0, sin(am))
		var tangent := Vector3(-sin(am), 0.0, cos(am))
		var seg_center := center + radial * mid_radius + Vector3(0.0, -thickness * 0.5, 0.0)
		# Local X is the arc length, local Z is the radial width; the yaw maps
		# local X onto the tangent so neighbouring ring segments meet cleanly.
		var seg_yaw := atan2(-tangent.z, tangent.x)
		box(architecture_root, "%s_%02d" % [node_name, made], seg_center, Vector3(arc_len, thickness, length), material_key, true, Vector3(0.0, seg_yaw, 0.0))
		made += 1
	return made


func skylight(
	node_name: String,
	center: Vector3,
	size: Vector2,
	material_key: String = "glass",
	frame_material: String = "black_steel",
	bar_count: int = 4
) -> void:
	var frame_height := 0.06
	box(architecture_root, node_name + "_glass", center, Vector3(size.x, 0.02, size.y), material_key, false)
	for side_value: float in [-0.5, 0.5]:
		box(architecture_root, node_name + "_frame_x", center + Vector3(side_value * size.x * 0.5, frame_height, 0.0), Vector3(0.07, frame_height, size.y + 0.08), frame_material, false)
		box(architecture_root, node_name + "_frame_z", center + Vector3(0.0, frame_height, side_value * size.y * 0.5), Vector3(size.x + 0.08, frame_height, 0.07), frame_material, false)
	for index in range(1, bar_count):
		var x := -size.x * 0.5 + size.x * float(index) / float(bar_count)
		box(architecture_root, node_name + "_bar", center + Vector3(x, frame_height * 0.8, 0.0), Vector3(0.035, frame_height, size.y), frame_material, false)


func hip_roof(
	node_name: String,
	center: Vector3,
	width: float,
	depth: float,
	height: float,
	material_key: String,
	ridge_ratio: float = 0.55,
	rotation_y: float = 0.0
) -> MeshInstance3D:
	var w := width * 0.5
	var d := depth * 0.5
	var rw := w * clampf(ridge_ratio, 0.0, 0.95)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e00 := Vector3(-w, 0.0, d)
	var e10 := Vector3(w, 0.0, d)
	var e11 := Vector3(w, 0.0, -d)
	var e01 := Vector3(-w, 0.0, -d)
	var r0 := Vector3(-rw, height, 0.0)
	var r1 := Vector3(rw, height, 0.0)
	_add_quad(st, e00, e10, r1, r0)
	_add_quad(st, e11, e01, r0, r1)
	_add_tri(st, e10, e11, r1)
	_add_tri(st, e01, e00, r0)
	st.generate_normals()
	var mesh := st.commit()
	if mesh == null:
		return null
	var instance := MeshInstance3D.new()
	instance.name = _unique_name(node_name)
	instance.mesh = mesh
	instance.material_override = _roof_material(material_key)
	instance.position = center
	instance.rotation.y = rotation_y
	architecture_root.add_child(instance)
	mesh_count += 1
	# Eave fascia and ridge make the silhouette read as a roof, not a tent.
	var basis := Basis(Vector3.UP, rotation_y)
	box(architecture_root, node_name + "_ridge", center + basis * Vector3(0.0, height, 0.0), Vector3(width * ridge_ratio * 2.05, 0.14, 0.16), material_key, false, Vector3(0.0, rotation_y, 0.0))
	for z in [-d, d]:
		box(architecture_root, node_name + "_eave", center + basis * Vector3(0.0, 0.02, z), Vector3(width + 0.15, 0.16, 0.14), material_key, false, Vector3(0.0, rotation_y, 0.0))
	return instance


func gable_roof(
	node_name: String,
	center: Vector3,
	width: float,
	depth: float,
	height: float,
	thickness: float,
	material_key: String,
	rotation_y: float = 0.0
) -> void:
	# Ridge runs along local X. Two slabs are easier to light and collide than a
	# custom mesh and read well in the art pass.
	var slope := atan2(height, depth * 0.5)
	var slab_length := sqrt(pow(depth * 0.5, 2.0) + height * height)
	for sign_value: float in [-1.0, 1.0]:
		var local_center: Vector3 = Vector3(0.0, height * 0.5, sign_value * depth * 0.25)
		var instance := MeshInstance3D.new()
		instance.name = _unique_name(node_name + "_slab")
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, thickness, slab_length)
		instance.mesh = mesh
		instance.material_override = materials[material_key]
		var xf := Basis(Vector3.UP, rotation_y) * Basis(Vector3.RIGHT, -slope * sign_value)
		instance.transform = Transform3D(xf, center + Basis(Vector3.UP, rotation_y) * local_center)
		architecture_root.add_child(instance)
		mesh_count += 1
	box(architecture_root, node_name + "_ridge", center + Basis(Vector3.UP, rotation_y) * Vector3(0.0, height + 0.03, 0.0), Vector3(width + 0.2, 0.12, 0.2), material_key, false, Vector3(0.0, rotation_y, 0.0))


func tree(
	node_name: String,
	base: Vector3,
	height: float,
	crown_radius: float,
	leaf_count: int = 300,
	leaf_material: String = "leaf_card",
	leaf_light_material: String = "leaf_card_light",
	bark_material: String = "tree_bark",
	seed: int = 1
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var trunk_height := height * 0.72
	var trunk := MeshInstance3D.new()
	trunk.name = _unique_name(node_name + "_trunk")
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.bottom_radius = maxf(0.12, height * 0.026)
	trunk_mesh.top_radius = maxf(0.055, height * 0.012)
	trunk_mesh.height = trunk_height
	trunk_mesh.radial_segments = 10
	trunk.mesh = trunk_mesh
	trunk.material_override = materials[bark_material]
	trunk.position = base + Vector3(0.0, trunk_height * 0.5, 0.0)
	architecture_root.add_child(trunk)
	mesh_count += 1
	# Root flares and a few low branches give the trunk a planted silhouette.
	for index in range(5):
		var angle := TAU * float(index) / 5.0 + rng.randf_range(-0.22, 0.22)
		var root_pos := base + Vector3(cos(angle) * 0.16, 0.13, sin(angle) * 0.16)
		var root_end := base + Vector3(cos(angle) * crown_radius * 0.16, -0.02, sin(angle) * crown_radius * 0.16)
		_beam("tree_root", root_pos, root_end, 0.15, bark_material)
	var cluster_centers: Array[Vector3] = []
	for index in range(7):
		var angle := TAU * float(index) / 7.0 + rng.randf_range(-0.5, 0.5)
		var radius := crown_radius * rng.randf_range(0.30, 0.86)
		var center := base + Vector3(
			cos(angle) * radius,
			height * rng.randf_range(0.58, 0.92),
			sin(angle) * radius
		)
		cluster_centers.append(center)
		var branch_start := base + Vector3(0.0, height * rng.randf_range(0.32, 0.56), 0.0)
		_beam("tree_branch", branch_start, center, 0.14, bark_material)
	# Two leaf-card MultiMeshes: a deep green base and a lighter sunlit layer.
	var dark_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	for index in range(leaf_count):
		var center := cluster_centers[index % cluster_centers.size()]
		var local := Vector3(
			rng.randf_range(-0.62, 0.62) * crown_radius * 0.52,
			rng.randf_range(-0.55, 0.55) * height * 0.16,
			rng.randf_range(-0.62, 0.62) * crown_radius * 0.52
		)
		var pos := center + local
		var scale := rng.randf_range(0.58, 1.18)
		var basis := Basis.from_euler(Vector3(
			rng.randf_range(-1.25, 1.25),
			rng.randf_range(0.0, TAU),
			rng.randf_range(-0.75, 0.75)
		)).scaled(Vector3(scale, scale, scale))
		var xf := Transform3D(basis, pos)
		if rng.randf() < 0.38:
			light_transforms.append(xf)
		else:
			dark_transforms.append(xf)
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.32, 0.46)
	if not dark_transforms.is_empty():
		multimesh(node_name + "_leaves", leaf_mesh, leaf_material, dark_transforms)
	if not light_transforms.is_empty():
		multimesh(node_name + "_leaves_light", leaf_mesh, leaf_light_material, light_transforms)


func shrub(
	node_name: String,
	base: Vector3,
	radius: float,
	height: float,
	leaf_count: int = 72,
	material_key: String = "leaf_card",
	seed: int = 2
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var transforms: Array[Transform3D] = []
	for index in range(leaf_count):
		var angle := rng.randf_range(0.0, TAU)
		var dist := radius * sqrt(rng.randf())
		var pos := base + Vector3(cos(angle) * dist, height * rng.randf_range(0.25, 1.0), sin(angle) * dist)
		var scale := rng.randf_range(0.42, 0.88)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(0.0, TAU), rng.randf_range(-0.8, 0.8))).scaled(Vector3(scale, scale, scale))
		transforms.append(Transform3D(basis, pos))
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.30, 0.22)
	multimesh(node_name, leaf_mesh, material_key, transforms)


func _beam(node_name: String, from: Vector3, to: Vector3, thickness: float, material_key: String) -> void:
	var delta := to - from
	if delta.length() < 0.01:
		return
	var mid := (from + to) * 0.5
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(thickness, thickness, delta.length())
	var instance := MeshInstance3D.new()
	instance.name = _unique_name(node_name)
	instance.mesh = box_mesh
	instance.material_override = materials[material_key]
	instance.transform = Transform3D(Basis.looking_at(delta, Vector3.UP), mid)
	architecture_root.add_child(instance)
	mesh_count += 1


func label_plate(
	node_name: String,
	position: Vector3,
	yaw_degrees: float,
	size: Vector2,
	title: String,
	subtitle: String,
	plate_material: String = "plinth_dark",
	text_color: Color = Color(0.94, 0.89, 0.79)
) -> Node3D:
	## Shared identity sign. The readable face is the plate's local -Z side: the
	## room/anchor contract is "local -Z points into the room", and every venue
	## sign is authored with a yaw that keeps that side toward the visitor.
	## Label3D's own front is +Z, so each text node is turned by PI inside the
	## group to end up facing the group-local -Z face instead of the plate back.
	## The depth offsets are derived from the plate thickness (not hard-coded) so
	## the text always sits just in front of that face, never inside or behind it.
	const PLATE_DEPTH := 0.09
	const TEXT_STANDOFF := 0.006
	const READABLE_FACE_YAW := 180.0
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = position
	group.rotation.y = deg_to_rad(yaw_degrees)
	architecture_root.add_child(group)
	box(group, "plate", Vector3.ZERO, Vector3(size.x, size.y, PLATE_DEPTH), plate_material, false)
	var text_z := -PLATE_DEPTH * 0.5 - TEXT_STANDOFF
	var title_label := label(
		group, "title", title, FONT, Vector3(0.0, size.y * 0.15, text_z),
		READABLE_FACE_YAW, 58, 0.0038, text_color, Color(0.03, 0.025, 0.02, 0.9), 8
	)
	title_label.no_depth_test = false
	var sub_label := label(
		group, "subtitle", subtitle, FONT, Vector3(0.0, -size.y * 0.25, text_z),
		READABLE_FACE_YAW, 26, 0.0035, text_color.darkened(0.2), Color(0.03, 0.025, 0.02, 0.9), 6
	)
	sub_label.no_depth_test = false
	return group


func multimesh(
	node_name: String,
	mesh: Mesh,
	material_key: String,
	transforms: Array[Transform3D],
	cast_shadow: bool = true
) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.name = _unique_name(node_name)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	instance.multimesh = multi
	instance.material_override = materials[material_key]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	architecture_root.add_child(instance)
	mesh_count += 1
	return instance


func add_collision_transform(position: Vector3, basis: Basis, size: Vector3, node_name: String = "collision") -> void:
	var collider := CollisionShape3D.new()
	collider.name = _unique_name("col_" + node_name)
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = Transform3D(basis, position)
	collision_body.add_child(collider)
	collision_count += 1


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_add_tri(st, a, b, c)
	_add_tri(st, a, c, d)


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)


func _roof_material(material_key: String) -> Material:
	var source := materials.get(material_key, materials["plaster"]) as StandardMaterial3D
	var copy := source.duplicate() as StandardMaterial3D
	copy.cull_mode = BaseMaterial3D.CULL_DISABLED
	return copy
