extends RefCounted
## Small mesh/collision construction kit shared by the museum builder.

var architecture_root: Node3D
var collision_body: StaticBody3D
var materials: Dictionary
var mesh_count := 0
var collision_count := 0
var _serial := 0


func _init(root: Node3D, collision: StaticBody3D, material_library: Dictionary) -> void:
	architecture_root = root
	collision_body = collision
	materials = material_library


func box(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	material_key: String,
	collision: bool = false,
	rotation: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = materials[material_key]
	mesh_instance.position = position
	mesh_instance.rotation = rotation
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	mesh_count += 1
	if collision:
		add_collision_box(position, size, rotation, node_name)
	return mesh_instance


func cylinder(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	radius: float,
	height: float,
	material_key: String,
	collision: bool = false,
	rotation: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true,
	segments: int = 24
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	var cylinder_mesh := CylinderMesh.new()
	cylinder_mesh.top_radius = radius
	cylinder_mesh.bottom_radius = radius
	cylinder_mesh.height = height
	cylinder_mesh.radial_segments = segments
	cylinder_mesh.rings = 2
	mesh_instance.mesh = cylinder_mesh
	mesh_instance.material_override = materials[material_key]
	mesh_instance.position = position
	mesh_instance.rotation = rotation
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	mesh_count += 1
	if collision:
		add_collision_cylinder(position, radius, height, rotation, node_name)
	return mesh_instance


func sphere(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	radius: float,
	material_key: String,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = radius
	sphere_mesh.height = radius * 2.0
	sphere_mesh.radial_segments = 24
	sphere_mesh.rings = 12
	mesh_instance.mesh = sphere_mesh
	mesh_instance.material_override = materials[material_key]
	mesh_instance.position = position
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	mesh_count += 1
	return mesh_instance


func add_collision_box(position: Vector3, size: Vector3, rotation: Vector3 = Vector3.ZERO, node_name: String = "collision") -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.name = _unique_name("col_" + node_name)
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = position
	collider.rotation = rotation
	collision_body.add_child(collider)
	collision_count += 1
	return collider


func add_collision_cylinder(position: Vector3, radius: float, height: float, rotation: Vector3 = Vector3.ZERO, node_name: String = "collision") -> void:
	var collider := CollisionShape3D.new()
	collider.name = _unique_name("col_" + node_name)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collider.shape = shape
	collider.position = position
	collider.rotation = rotation
	collision_body.add_child(collider)
	collision_count += 1


func label(
	parent: Node3D,
	node_name: String,
	text: String,
	font: Font,
	position: Vector3,
	yaw_degrees: float,
	font_size: int,
	pixel_size: float,
	color: Color,
	outline_color: Color = Color(0.03, 0.025, 0.02, 0.88),
	outline_size: int = 10,
	horizontal_alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
) -> Label3D:
	var label_node := Label3D.new()
	label_node.name = _unique_name(node_name)
	label_node.text = text
	label_node.font = font
	label_node.font_size = font_size
	label_node.pixel_size = pixel_size
	label_node.modulate = color
	label_node.outline_modulate = outline_color
	label_node.outline_size = outline_size
	label_node.horizontal_alignment = horizontal_alignment
	label_node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_node.position = position
	label_node.rotation_degrees.y = yaw_degrees
	label_node.shaded = false
	label_node.double_sided = false
	label_node.no_depth_test = false
	label_node.render_priority = 2
	parent.add_child(label_node)
	return label_node


func _unique_name(base_name: String) -> String:
	if base_name.is_empty():
		base_name = "piece"
	_serial += 1
	return "%s_%04d" % [base_name, _serial]


# ---------------------------------------------------------------------------
# Gate 7 architectural detail layer.
#
# The helpers below turn single boxes into building parts with real edges:
# chamfered volumes, frame surrounds, slat/lattice screens, tiered mouldings,
# skirting, door/window casings, furniture, planters and light fixtures.
#
# Rules for this section:
# - Only `material_override` is written; a library material may be a
#   ShaderMaterial (the PBR library is being ported), never assume
#   StandardMaterial3D.
# - Material keys are resolved through `detail_material()` so a key that the
#   material library does not have yet falls back instead of crashing.
# - Attachment details default to `cast_shadow = false`; furniture opts in.
# ---------------------------------------------------------------------------

const DETAIL_CHAMFER_CACHE_LIMIT := 256

## Fallback chain for material keys owned by the parallel material workstream.
## `materials.get(key, fallback)` order: requested key -> table fallback ->
## generic plaster. Keeping this in one place means the detail layer never
## hard-codes a material class or throws on an unknown key.
const DETAIL_MATERIAL_FALLBACKS := {
	"stone_base": "stone_dark",
	"stone_trim": "limestone",
	"white_paint": "gallery_white",
	"warm_paint": "plaster_warm",
	"dark_steel": "black_metal",
	"brushed_brass": "brass",
	"patina_bronze": "bronze_green",
	"acoustic_felt": "special_wall",
	"acoustic_slat": "walnut",
	"dark_concrete": "gallery_concrete",
	"terrazzo_fine": "terrazzo",
	"ink_paper": "paper",
	"display_glass": "glass",
	"lens_warm": "emissive_soft",
	"diffuser": "emissive_soft",
	"bamboo_green": "bamboo_culm",
	"leaf_card": "foliage",
	"leaf_card_light": "foliage_light",
	"black": "black",
}

var _chamfer_cache: Dictionary = {}


## Resolve a detail material with a safe fallback chain. Never assumes the
## material type, only that the result can be assigned to material_override.
func detail_material(material_key: String) -> Material:
	var candidate: Variant = materials.get(material_key)
	if candidate is Material:
		var material := candidate as Material
		# 惰性把键名写进 resource_name：共面/z-fighting 审计报告里能直接
		# 看到材质名，而不是空的。venue 库不与 asset_library 共享实例，安全。
		if material.resource_name.is_empty():
			material.resource_name = material_key
		return material
	var fallback_key: String = String(DETAIL_MATERIAL_FALLBACKS.get(material_key, "plaster"))
	candidate = materials.get(fallback_key)
	if candidate is Material:
		return candidate as Material
	candidate = materials.get("plaster")
	if candidate is Material:
		return candidate as Material
	# Last-resort neutral so a half-built material library still renders.
	return StandardMaterial3D.new()


## Cached procedural chamfered box mesh. The mesh has 6 faces, 12 edge
## chamfers and 8 corner triangles; chamfer normals use the averaged adjacent
## face normals so light slides over the edge instead of showing a hard step.
func _chamfer_mesh(size: Vector3, chamfer: float) -> ArrayMesh:
	var sx := maxf(size.x, 0.001)
	var sy := maxf(size.y, 0.001)
	var sz := maxf(size.z, 0.001)
	var limit := minf(sx, minf(sy, sz))
	var c := clampf(chamfer, 0.0, limit * 0.45)
	var key := "%d|%d|%d|%d" % [
		roundi(sx * 1000.0), roundi(sy * 1000.0), roundi(sz * 1000.0), roundi(c * 1000.0)
	]
	if _chamfer_cache.has(key):
		return _chamfer_cache[key] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if c < 0.0005:
		_add_box_triangles(st, Vector3(sx, sy, sz))
	else:
		_add_chamfer_triangles(st, Vector3(sx, sy, sz), c)
	var mesh := st.commit()
	if mesh == null:
		return null
	if _chamfer_cache.size() < DETAIL_CHAMFER_CACHE_LIMIT:
		_chamfer_cache[key] = mesh
	return mesh


## Plain box fallback used by the chamfer mesh builder (no cache needed).
func _add_box_triangles(st: SurfaceTool, size: Vector3) -> void:
	var half := size * 0.5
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
			p0[axis] = half[axis] * sign_value
			p1[axis] = half[axis] * sign_value
			p2[axis] = half[axis] * sign_value
			p3[axis] = half[axis] * sign_value
			p0[other_a] = -half[other_a]; p0[other_b] = -half[other_b]
			p1[other_a] = half[other_a]; p1[other_b] = -half[other_b]
			p2[other_a] = half[other_a]; p2[other_b] = half[other_b]
			p3[other_a] = -half[other_a]; p3[other_b] = half[other_b]
			_add_quad_vertices(st, p0, p1, p2, p3, normal)


## Builds the 6 + 12 + 8 topology of a chamfered box.
func _add_chamfer_triangles(st: SurfaceTool, size: Vector3, c: float) -> void:
	var half := size * 0.5
	var inner := half - Vector3(c, c, c)
	var axes: Array[int] = [0, 1, 2]
	# Six flat faces, inset by the chamfer along both in-plane axes.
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
			p0[axis] = half[axis] * sign_value
			p1[axis] = half[axis] * sign_value
			p2[axis] = half[axis] * sign_value
			p3[axis] = half[axis] * sign_value
			p0[other_a] = -inner[other_a]; p0[other_b] = -inner[other_b]
			p1[other_a] = inner[other_a]; p1[other_b] = -inner[other_b]
			p2[other_a] = inner[other_a]; p2[other_b] = inner[other_b]
			p3[other_a] = -inner[other_a]; p3[other_b] = inner[other_b]
			_add_quad_vertices(st, p0, p1, p2, p3, normal)
	# Twelve 45 degree edge chamfers, normal = averaged face normals.
	for axis_a in range(3):
		var axis_b := (axis_a + 1) % 3
		var axis_edge := (axis_a + 2) % 3
		for sign_a: float in [-1.0, 1.0]:
			for sign_b: float in [-1.0, 1.0]:
				var normal := Vector3.ZERO
				normal[axis_a] = sign_a
				normal[axis_b] = sign_b
				normal = normal.normalized()
				var p0 := Vector3.ZERO
				var p1 := Vector3.ZERO
				var p2 := Vector3.ZERO
				var p3 := Vector3.ZERO
				p0[axis_a] = half[axis_a] * sign_a
				p0[axis_b] = inner[axis_b] * sign_b
				p1[axis_a] = half[axis_a] * sign_a
				p1[axis_b] = inner[axis_b] * sign_b
				p2[axis_a] = inner[axis_a] * sign_a
				p2[axis_b] = half[axis_b] * sign_b
				p3[axis_a] = inner[axis_a] * sign_a
				p3[axis_b] = half[axis_b] * sign_b
				p0[axis_edge] = inner[axis_edge]
				p1[axis_edge] = -inner[axis_edge]
				p2[axis_edge] = -inner[axis_edge]
				p3[axis_edge] = inner[axis_edge]
				_add_quad_vertices(st, p0, p1, p2, p3, normal)
	# Eight corner triangles with the averaged three-face normal.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var normal := Vector3(sx, sy, sz).normalized()
				var p0 := Vector3(half.x * sx, inner.y * sy, inner.z * sz)
				var p1 := Vector3(inner.x * sx, half.y * sy, inner.z * sz)
				var p2 := Vector3(inner.x * sx, inner.y * sy, half.z * sz)
				_add_tri_vertices(st, p0, p1, p2, normal)


func _add_quad_vertices(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	# 四边形按传入顺序拆成两个三角；绕序统一交给 _add_tri_vertices 校正。
	_add_tri_vertices(st, a, b, c, normal)
	_add_tri_vertices(st, a, c, d, normal)


func _add_tri_vertices(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	# Godot 以【顺时针】为正面（与 BoxMesh 一致：从法线一侧看，(b-a)×(c-a)
	# 指向法线反向）。这里若算出逆时针（叉积与法线同向）就交换 b/c。
	# 2026-12-20 修正：此前写反成"逆时针为正面"，导致所有用 _add_quad_vertices /
	# _add_tri_vertices 生成的网格（chamfer_box、踢脚线、檐口线脚等）整批被背面
	# 剔除：近侧面看不见，只能看到盒体背面的内表面，深度整体后退一个盒厚，
	# 与后方墙面/地面共面或相交 → 行走时一条条 z-fighting 闪带（gallery 门廊
	# 柱墩与南立面在 z=12.25 共面即典型）。
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var swap := b
		b = c
		c = swap
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)


## Procedural chamfered box (6 faces + 12 edge chamfers + 8 corner triangles).
## Collision stays a plain BoxShape3D of the original size.
func chamfer_box(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	material_key: String,
	chamfer: float = 0.02,
	collision: bool = false,
	rotation: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	mesh_instance.mesh = _chamfer_mesh(size, chamfer)
	mesh_instance.material_override = detail_material(material_key)
	mesh_instance.position = position
	mesh_instance.rotation = rotation
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	mesh_count += 1
	if collision:
		add_collision_box(position, size, rotation, node_name)
	return mesh_instance


## Plain (unchamfered) detail box with resolved material; used for glass,
## shadow gaps and thin inlays where a chamfer would break the 3 mm profile.
func detail_box(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	material_key: String,
	rotation: Vector3 = Vector3.ZERO,
	cast_shadow: bool = false,
	collision: bool = false
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = detail_material(material_key)
	mesh_instance.position = position
	mesh_instance.rotation = rotation
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	mesh_count += 1
	if collision:
		add_collision_box(position, size, rotation, node_name)
	return mesh_instance


## Cylinder detail primitive with resolved material (tapered when the radii
## differ); keeps round parts like lamp stems and pot bodies cheap.
func detail_cylinder(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	top_radius: float,
	bottom_radius: float,
	height: float,
	material_key: String,
	rotation: Vector3 = Vector3.ZERO,
	cast_shadow: bool = false,
	segments: int = 16
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _unique_name(node_name)
	var cylinder_mesh := CylinderMesh.new()
	cylinder_mesh.top_radius = maxf(top_radius, 0.001)
	cylinder_mesh.bottom_radius = maxf(bottom_radius, 0.001)
	cylinder_mesh.height = maxf(height, 0.002)
	cylinder_mesh.radial_segments = clampi(segments, 6, 32)
	cylinder_mesh.rings = 1
	mesh_instance.mesh = cylinder_mesh
	mesh_instance.material_override = detail_material(material_key)
	mesh_instance.position = position
	mesh_instance.rotation = rotation
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)
	mesh_count += 1
	return mesh_instance


## Cached unit-length chamfered beam. The cross-section (local X = depth,
## local Y = height) is chamfered on its four long edges and extruded along
## local Z with flat end caps, so an instance may scale local Z to the run
## length without smearing the chamfer. Used by the batched wall skirtings.
func _trim_beam_mesh(depth: float, height: float, chamfer: float) -> ArrayMesh:
	var d := maxf(depth, 0.004)
	var h := maxf(height, 0.006)
	var c := clampf(chamfer, 0.0, minf(d, h) * 0.24)
	var key := "beam|%d|%d|%d" % [roundi(d * 1000.0), roundi(h * 1000.0), roundi(c * 1000.0)]
	if _chamfer_cache.has(key):
		return _chamfer_cache[key] as ArrayMesh
	var half_d := d * 0.5
	var half_h := h * 0.5
	var inner_d := half_d - c
	var inner_h := half_h - c
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Counter-clockwise octagonal cross-section seen from +Z.
	var polygon: Array[Vector2] = [
		Vector2(half_d, -inner_h), Vector2(half_d, inner_h),
		Vector2(inner_d, half_h), Vector2(-inner_d, half_h),
		Vector2(-half_d, inner_h), Vector2(-half_d, -inner_h),
		Vector2(-inner_d, -half_h), Vector2(inner_d, -half_h),
	]
	var count := polygon.size()
	for index in range(count):
		var a: Vector2 = polygon[index]
		var b: Vector2 = polygon[(index + 1) % count]
		var edge := b - a
		var normal_2d := Vector2(edge.y, -edge.x).normalized()
		var normal := Vector3(normal_2d.x, normal_2d.y, 0.0)
		var p0 := Vector3(a.x, a.y, -0.5)
		var p1 := Vector3(b.x, b.y, -0.5)
		var p2 := Vector3(b.x, b.y, 0.5)
		var p3 := Vector3(a.x, a.y, 0.5)
		_add_quad_vertices(st, p0, p1, p2, p3, normal)
	for sign_z: float in [-1.0, 1.0]:
		var normal := Vector3(0.0, 0.0, sign_z)
		var origin := Vector3(polygon[0].x, polygon[0].y, 0.5 * sign_z)
		for index in range(1, count - 1):
			var b := Vector3(polygon[index].x, polygon[index].y, 0.5 * sign_z)
			var c2 := Vector3(polygon[index + 1].x, polygon[index + 1].y, 0.5 * sign_z)
			_add_tri_vertices(st, origin, b, c2, normal)
	var mesh := st.commit()
	if mesh == null:
		return null
	if _chamfer_cache.size() < DETAIL_CHAMFER_CACHE_LIMIT:
		_chamfer_cache[key] = mesh
	return mesh


## Cached 1 m box mesh for MultiMesh parts that are cheap enough to scale.
func _unit_box_mesh() -> BoxMesh:
	if not _chamfer_cache.has("unit_box"):
		var box_mesh := BoxMesh.new()
		box_mesh.size = Vector3.ONE
		_chamfer_cache["unit_box"] = box_mesh
	return _chamfer_cache["unit_box"] as BoxMesh


## MultiMesh child that keeps its transforms in parent space; one draw call for
## repeated small parts (slats, lattice bars, leaf cards, batched trims).
func _detail_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material_key: String,
	transforms: Array[Transform3D],
	cast_shadow: bool = false
) -> MultiMeshInstance3D:
	if transforms.is_empty() or mesh == null:
		return null
	var instance := MultiMeshInstance3D.new()
	instance.name = _unique_name(node_name)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	instance.multimesh = multi
	instance.material_override = detail_material(material_key)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	mesh_count += 1
	return instance


## A chamfered bar between two world points; the box length runs along local Z
## like `beam_between` so call sites can be swapped one-for-one.
func chamfer_beam_between(
	parent: Node3D,
	node_name: String,
	from: Vector3,
	to: Vector3,
	width: float,
	height: float,
	material_key: String,
	chamfer: float = 0.008,
	cast_shadow: bool = false
) -> MeshInstance3D:
	var delta := to - from
	var length := delta.length()
	if length < 0.005:
		return null
	var width_m := maxf(width, 0.002)
	var height_m := maxf(height, 0.002)
	var instance := MeshInstance3D.new()
	instance.name = _unique_name(node_name)
	instance.mesh = _chamfer_mesh(Vector3(width_m, height_m, length), minf(chamfer, minf(width_m, height_m) * 0.45))
	instance.material_override = detail_material(material_key)
	instance.transform = Transform3D(Basis.looking_at(delta, Vector3.UP), (from + to) * 0.5)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	mesh_count += 1
	return instance

## Picture / door / window frame: four chamfered border bars plus an optional
## inner panel recessed half the frame depth. Local -Z is the viewing side.
func frame(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector2,
	depth: float,
	frame_width: float,
	material_key: String,
	yaw_degrees: float = 0.0,
	inner_material: String = ""
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = center
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var width := maxf(size.x, 0.02)
	var height := maxf(size.y, 0.02)
	var depth_m := maxf(depth, 0.008)
	var bar := clampf(frame_width, 0.008, minf(width, height) * 0.45)
	var chamfer := clampf(bar * 0.22, 0.002, 0.012)
	for side: float in [-1.0, 1.0]:
		chamfer_box(group, "frame_rail", Vector3(0.0, side * (height * 0.5 - bar * 0.5), 0.0),
			Vector3(width, bar, depth_m), material_key, chamfer, false, Vector3.ZERO, false)
		chamfer_box(group, "frame_stile", Vector3(side * (width * 0.5 - bar * 0.5), 0.0, 0.0),
			Vector3(bar, maxf(height - bar * 2.0, 0.01), depth_m), material_key, chamfer, false, Vector3.ZERO, false)
	if not inner_material.is_empty():
		# Panel front sits half a depth behind the frame front: the rebate is
		# what makes a frame read as a frame instead of a painted slab.
		detail_box(group, "frame_panel", Vector3(0.0, 0.0, -depth_m * 0.25),
			Vector3(maxf(width - bar * 2.0, 0.01), maxf(height - bar * 2.0, 0.01), depth_m * 0.5),
			inner_material, Vector3.ZERO, false)
	return group


## Vertical or horizontal slat screen. Identical slats are batched into one
## MultiMesh so a 3 m acoustic screen costs one draw call.
func slat_panel(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	slat_width: float,
	gap: float,
	material_key: String,
	yaw_degrees: float = 0.0,
	vertical: bool = true,
	cast_shadow: bool = false
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = center
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var width := maxf(size.x, 0.02)
	var height := maxf(size.y, 0.02)
	var depth := maxf(size.z, 0.008)
	var slat := clampf(slat_width, 0.012, 0.20)
	var spacing := slat + clampf(gap, 0.004, 0.20)
	var transforms: Array[Transform3D] = []
	if vertical:
		var count := maxi(1, int(floor((width - slat) / spacing)) + 1)
		var span := (float(count) - 1.0) * spacing + slat
		var start := -span * 0.5 + slat * 0.5
		var mesh := _chamfer_mesh(Vector3(slat, height, depth), minf(slat * 0.16, 0.006))
		for index in range(count):
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(start + spacing * float(index), 0.0, 0.0)))
		_detail_multimesh(group, "slats", mesh, material_key, transforms, cast_shadow)
	else:
		var count := maxi(1, int(floor((height - slat) / spacing)) + 1)
		var span := (float(count) - 1.0) * spacing + slat
		var start := -span * 0.5 + slat * 0.5
		var mesh := _chamfer_mesh(Vector3(width, slat, depth), minf(slat * 0.16, 0.006))
		for index in range(count):
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, start + spacing * float(index), 0.0)))
		_detail_multimesh(group, "slats", mesh, material_key, transforms, cast_shadow)
	return group


## Rectangular lattice / grid panel; bars batched into two MultiMeshes.
func lattice_panel(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	cell: Vector2,
	bar: float,
	depth: float,
	material_key: String,
	yaw_degrees: float = 0.0,
	cast_shadow: bool = false
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = center
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var width := maxf(size.x, 0.02)
	var height := maxf(size.y, 0.02)
	var depth_m := maxf(depth, 0.008)
	var bar_m := clampf(bar, 0.006, 0.10)
	var cell_x := maxf(cell.x, bar_m * 2.0 + 0.02)
	var cell_y := maxf(cell.y, bar_m * 2.0 + 0.02)
	var chamfer := minf(bar_m * 0.22, 0.005)
	var vertical_transforms: Array[Transform3D] = []
	var count_v := maxi(2, int(floor((width - bar_m) / cell_x)) + 1)
	for index in range(count_v):
		var x := -width * 0.5 + bar_m * 0.5 + float(index) * cell_x
		vertical_transforms.append(Transform3D(Basis.IDENTITY, Vector3(minf(x, width * 0.5 - bar_m * 0.5), 0.0, 0.0)))
	_detail_multimesh(group, "bars_v", _chamfer_mesh(Vector3(bar_m, height, depth_m), chamfer),
		material_key, vertical_transforms, cast_shadow)
	var horizontal_transforms: Array[Transform3D] = []
	var count_h := maxi(2, int(floor((height - bar_m) / cell_y)) + 1)
	for index in range(count_h):
		var y := -height * 0.5 + bar_m * 0.5 + float(index) * cell_y
		horizontal_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, minf(y, height * 0.5 - bar_m * 0.5), 0.0)))
	_detail_multimesh(group, "bars_h", _chamfer_mesh(Vector3(width, bar_m, depth_m), chamfer),
		material_key, horizontal_transforms, cast_shadow)
	return group


## Wall-face direction helper: returns the yaw for a horizontal run and the
## world-space outward normal of the first face (local +Z).
func _run_frame(start: Vector3, end: Vector3) -> Dictionary:
	var horizontal := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := horizontal.length()
	if length < 0.001:
		return {}
	var yaw := atan2(-horizontal.z, horizontal.x)
	var normal := Vector3(-horizontal.z / length, 0.0, horizontal.x / length)
	return {"length": length, "yaw": yaw, "normal": normal, "center": (start + end) * 0.5}


## Tiered wall moulding (cornice / string course / dado cap): three stacked
## chamfered bars stepping out from the wall face line, 2-3 visible profiles.
## `start`/`end` sit on the wall face and `base_y` is the bottom of the profile.
func molding_run(
	parent: Node3D,
	node_name: String,
	start: Vector3,
	end: Vector3,
	height: float,
	depth: float,
	material_key: String,
	base_y: float = 0.0
) -> void:
	var run := _run_frame(start, end)
	if run.is_empty():
		return
	var length := float(run["length"])
	if length < 0.15:
		return
	var yaw := float(run["yaw"])
	var center: Vector3 = run["center"]
	var normal: Vector3 = run["normal"]
	var total_h := maxf(height, 0.02)
	var total_d := maxf(depth, 0.008)
	var tiers: Array[Dictionary] = [
		{"h": total_h * 0.24, "d": total_d * 0.55, "y": 0.12},
		{"h": total_h * 0.46, "d": total_d * 1.00, "y": 0.47},
		{"h": total_h * 0.30, "d": total_d * 0.78, "y": 0.78},
	]
	for index in range(tiers.size()):
		var tier: Dictionary = tiers[index]
		var tier_h := float(tier["h"])
		var tier_d := float(tier["d"])
		if tier_h < 0.004 or tier_d < 0.004:
			continue
		var y := base_y + total_h * float(tier["y"])
		var position := Vector3(center.x, y, center.z) + normal * (tier_d * 0.5 - 0.002)
		chamfer_box(parent, "%s_%02d" % [node_name, index], position,
			Vector3(length, tier_h, tier_d), material_key,
			minf(tier_h * 0.3, 0.008), false, Vector3(0.0, yaw, 0.0), false)


## Skirting board with a 3 mm shadow groove above it. `start`/`end` are the run
## endpoints on the wall face; `base_y` is the finished floor level and the board
## projects outwards along the horizontal normal.
func skirting_run(
	parent: Node3D,
	node_name: String,
	start: Vector3,
	end: Vector3,
	height: float,
	depth: float,
	material_key: String,
	base_y: float = 0.0
) -> void:
	var run := _run_frame(start, end)
	if run.is_empty():
		return
	var length := float(run["length"])
	if length < 0.20:
		return
	var yaw := float(run["yaw"])
	var center: Vector3 = run["center"]
	var normal: Vector3 = run["normal"]
	var board_h := maxf(height, 0.03)
	var board_d := maxf(depth, 0.008)
	# Board: embed 2 mm into the wall so the back face never z-fights, then let
	# the chamfer read as a soft bullnose under grazing light.
	var board_position := Vector3(center.x, base_y + board_h * 0.5, center.z) + normal * (board_d * 0.5 - 0.002)
	chamfer_box(parent, node_name + "_board", board_position, Vector3(length, board_h, board_d),
		material_key, minf(board_d * 0.35, 0.008), false, Vector3(0.0, yaw, 0.0), false)
	# Shadow groove: a 3 mm dark line above the board, recessed against it.
	var groove_h := 0.003
	var groove_position := Vector3(center.x, base_y + board_h + groove_h * 0.5, center.z) + normal * 0.005
	detail_box(parent, node_name + "_groove", groove_position, Vector3(length, groove_h, 0.010),
		"black", Vector3(0.0, yaw, 0.0), false)


## Door surround: a pair of architrave plates on both wall faces (jambs + head)
## plus a dark metal threshold strip. The opening reveal itself is left to the
## wall material so the casing reads as a surface-applied architrave, not a
## tunnel lined with a second material. `position` is the bottom centre of the
## opening on the wall centreline; local X runs across the opening, local Z
## through the wall.
func door_frame(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	width: float,
	height: float,
	wall_thickness: float,
	material_key: String,
	yaw_degrees: float = 0.0,
	casing_material: String = "stone_trim"
) -> void:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = position
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var opening_w := maxf(width, 0.4)
	var opening_h := maxf(height, 1.2)
	var wall_t := maxf(wall_thickness, 0.06)
	var frame_material := casing_material if not casing_material.is_empty() else material_key
	var casing_w := clampf(opening_w * 0.035, 0.05, 0.10)
	var plate_d := 0.035
	# 10 mm embedded into the wall, 25 mm proud: a 35 mm architrave plate.
	var plate_offset := wall_t * 0.5 + plate_d * 0.5 - 0.010
	var chamfer := minf(casing_w * 0.24, 0.012)
	for side: float in [-1.0, 1.0]:
		for face: float in [-1.0, 1.0]:
			chamfer_box(group, "door_casing_jamb",
				Vector3(side * (opening_w * 0.5 + casing_w * 0.5 - 0.002), opening_h * 0.5, face * plate_offset),
				Vector3(casing_w, opening_h, plate_d), frame_material, chamfer, false, Vector3.ZERO, false)
	for face: float in [-1.0, 1.0]:
		chamfer_box(group, "door_casing_head",
			Vector3(0.0, opening_h + casing_w * 0.5 - 0.002, face * plate_offset),
			Vector3(opening_w + casing_w * 2.0 - 0.004, casing_w, plate_d), frame_material, chamfer, false, Vector3.ZERO, false)
	detail_box(group, "door_threshold", Vector3(0.0, 0.008, 0.0),
		Vector3(opening_w + 0.02, 0.016, wall_t + 0.05), "dark_steel", Vector3.ZERO, false)


## Window surround: architrave plates on both faces plus a through-wall stone
## sill projecting 4 cm on each side and a shadow reveal under it. `position` is
## the bottom centre of the opening on the wall centreline.
func window_frame(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	width: float,
	height: float,
	wall_thickness: float,
	material_key: String,
	yaw_degrees: float = 0.0,
	casing_material: String = "stone_trim"
) -> void:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = position
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var opening_w := maxf(width, 0.3)
	var opening_h := maxf(height, 0.3)
	var wall_t := maxf(wall_thickness, 0.06)
	var frame_material := casing_material if not casing_material.is_empty() else material_key
	var casing_w := clampf(opening_w * 0.035, 0.045, 0.09)
	var plate_d := 0.032
	var plate_offset := wall_t * 0.5 + plate_d * 0.5 - 0.010
	var chamfer := minf(casing_w * 0.24, 0.010)
	var sill_h := 0.045
	for side: float in [-1.0, 1.0]:
		for face: float in [-1.0, 1.0]:
			chamfer_box(group, "window_casing_jamb",
				Vector3(side * (opening_w * 0.5 + casing_w * 0.5 - 0.002), opening_h * 0.5, face * plate_offset),
				Vector3(casing_w, opening_h, plate_d), frame_material, chamfer, false, Vector3.ZERO, false)
	for face: float in [-1.0, 1.0]:
		chamfer_box(group, "window_casing_head",
			Vector3(0.0, opening_h + casing_w * 0.5 - 0.002, face * plate_offset),
			Vector3(opening_w + casing_w * 2.0 - 0.004, casing_w, plate_d), frame_material, chamfer, false, Vector3.ZERO, false)
	# Sill: passes through the wall and projects 4 cm each side; the dark reveal
	# below it keeps the 4.5 cm plate from reading as a painted line.
	chamfer_box(group, "window_sill", Vector3(0.0, -sill_h * 0.5 + 0.004, 0.0),
		Vector3(opening_w + casing_w * 2.0 + 0.04, sill_h, wall_t + 0.08),
		frame_material, 0.008, false, Vector3.ZERO, false)
	detail_box(group, "window_sill_reveal", Vector3(0.0, -sill_h - 0.006, 0.0),
		Vector3(opening_w + casing_w * 2.0, 0.014, wall_t + 0.02), "black", Vector3.ZERO, false)


## Display case: chamfered plinth, stone cap, glass box on corner posts, deck
## and a warm light slot under the top cap. `center` is the floor centre.
func display_case(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	base_material: String,
	frame_material: String,
	glass_material: String,
	yaw_degrees: float = 0.0
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = center
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var width := maxf(size.x, 0.4)
	var depth := maxf(size.z, 0.4)
	var total_h := maxf(size.y, 0.9)
	var base_h := clampf(total_h * 0.30, 0.50, 0.92)
	var top_h := 0.075
	var deck_h := 0.03
	var glass_h := total_h - base_h - top_h - deck_h
	if glass_h < 0.35:
		glass_h = 0.35
		base_h = maxf(0.40, total_h - glass_h - top_h - deck_h)
	# Plinth: chamfered stone base + a proud cap so the base never reads as a
	# plain extruded cube.
	chamfer_box(group, "case_base", Vector3(0.0, base_h * 0.5, 0.0),
		Vector3(width, base_h, depth), base_material, 0.014, false, Vector3.ZERO, true)
	chamfer_box(group, "case_base_cap", Vector3(0.0, base_h + 0.0125, 0.0),
		Vector3(width + 0.03, 0.025, depth + 0.03), frame_material, 0.006, false, Vector3.ZERO, false)
	var deck_y := base_h + 0.025
	detail_box(group, "case_deck", Vector3(0.0, deck_y + 0.009, 0.0),
		Vector3(width - 0.07, 0.018, depth - 0.07), base_material, Vector3.ZERO, false)
	# Glass box: four thin panes inside corner posts instead of a glass cube.
	var glass_center_y := deck_y + 0.018 + glass_h * 0.5
	detail_box(group, "case_glass_x", Vector3(0.0, glass_center_y, -(depth * 0.5 - 0.02)),
		Vector3(width - 0.06, glass_h, 0.012), glass_material, Vector3.ZERO, false)
	detail_box(group, "case_glass_x", Vector3(0.0, glass_center_y, depth * 0.5 - 0.02),
		Vector3(width - 0.06, glass_h, 0.012), glass_material, Vector3.ZERO, false)
	detail_box(group, "case_glass_z", Vector3(-(width * 0.5 - 0.02), glass_center_y, 0.0),
		Vector3(0.012, glass_h, depth - 0.06), glass_material, Vector3.ZERO, false)
	detail_box(group, "case_glass_z", Vector3(width * 0.5 - 0.02, glass_center_y, 0.0),
		Vector3(0.012, glass_h, depth - 0.06), glass_material, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			chamfer_box(group, "case_post", Vector3(sx * (width * 0.5 - 0.016), glass_center_y, sz * (depth * 0.5 - 0.016)),
				Vector3(0.036, glass_h, 0.036), frame_material, 0.006, false, Vector3.ZERO, true)
	var top_y := deck_y + 0.018 + glass_h
	chamfer_box(group, "case_top", Vector3(0.0, top_y + top_h * 0.5, 0.0),
		Vector3(width + 0.035, top_h, depth + 0.035), base_material, 0.012, false, Vector3.ZERO, true)
	detail_box(group, "case_light_slot", Vector3(0.0, top_y - 0.006, 0.0),
		Vector3(width * 0.72, 0.012, depth * 0.72), "lens_warm", Vector3.ZERO, false)
	return group


## Slatted bench: three to six seat slats over a metal frame with legs, rails,
## stretchers and brass foot pads. `base` is the floor point at the bench centre.
func bench_detailed(
	parent: Node3D,
	node_name: String,
	base: Vector3,
	length: float,
	width: float,
	seat_height: float,
	seat_material: String,
	frame_material: String,
	yaw_degrees: float = 0.0
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = base
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var bench_length := maxf(length, 0.7)
	var bench_width := clampf(width, 0.32, 0.90)
	var seat_h := clampf(seat_height, 0.36, 0.56)
	var slat_count := clampi(roundi(bench_width / 0.095), 3, 6)
	var gap := 0.012
	var slat_w := (bench_width - gap * float(slat_count - 1)) / float(slat_count)
	for index in range(slat_count):
		var z := -bench_width * 0.5 + slat_w * 0.5 + float(index) * (slat_w + gap)
		chamfer_box(group, "bench_slat", Vector3(0.0, seat_h - 0.016, z),
			Vector3(bench_length, 0.032, slat_w), seat_material, 0.005, false, Vector3.ZERO, true)
	var leg_x := bench_length * 0.5 - 0.16
	var leg_z := bench_width * 0.5 - 0.045
	for side_x: float in [-1.0, 1.0]:
		for side_z: float in [-1.0, 1.0]:
			chamfer_box(group, "bench_leg", Vector3(side_x * leg_x, (seat_h - 0.06) * 0.5, side_z * leg_z),
				Vector3(0.045, seat_h - 0.06, 0.05), frame_material, 0.006, false, Vector3.ZERO, true)
			chamfer_box(group, "bench_foot", Vector3(side_x * leg_x, 0.006, side_z * leg_z),
				Vector3(0.058, 0.012, 0.062), "brushed_brass", 0.003, false, Vector3.ZERO, false)
		# Cross rails and a low stretcher tie the four legs together.
		chamfer_box(group, "bench_rail", Vector3(side_x * leg_x, seat_h - 0.085, 0.0),
			Vector3(0.038, 0.045, bench_width - 0.06), frame_material, 0.006, false, Vector3.ZERO, false)
		chamfer_box(group, "bench_stretcher", Vector3(side_x * leg_x, 0.14, 0.0),
			Vector3(0.028, 0.028, bench_width - 0.08), frame_material, 0.005, false, Vector3.ZERO, false)
	for side_z: float in [-1.0, 1.0]:
		chamfer_box(group, "bench_apron", Vector3(0.0, seat_h - 0.045, side_z * (bench_width * 0.5 - 0.03)),
			Vector3(bench_length - 0.10, 0.045, 0.028), frame_material, 0.006, false, Vector3.ZERO, true)
	return group


## Table: chamfered top, apron frame, four legs and a low stretcher frame.
## `base` is the floor point under the table centre; `height` is the 0.75 m top.
func table_detailed(
	parent: Node3D,
	node_name: String,
	base: Vector3,
	length: float,
	width: float,
	height: float,
	top_material: String,
	frame_material: String,
	yaw_degrees: float = 0.0
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = base
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var table_length := maxf(length, 0.7)
	var table_width := clampf(width, 0.5, 1.8)
	var top_h := clampf(height, 0.60, 0.95)
	chamfer_box(group, "table_top", Vector3(0.0, top_h - 0.02, 0.0),
		Vector3(table_length, 0.04, table_width), top_material, 0.008, false, Vector3.ZERO, true)
	# Apron: four inset rails reading as a real table frame under the top.
	for side_z: float in [-1.0, 1.0]:
		chamfer_box(group, "table_apron", Vector3(0.0, top_h - 0.075, side_z * (table_width * 0.5 - 0.07)),
			Vector3(table_length - 0.14, 0.06, 0.03), frame_material, 0.005, false, Vector3.ZERO, false)
	for side_x: float in [-1.0, 1.0]:
		chamfer_box(group, "table_apron_side", Vector3(side_x * (table_length * 0.5 - 0.07), top_h - 0.075, 0.0),
			Vector3(0.03, 0.06, table_width - 0.14), frame_material, 0.005, false, Vector3.ZERO, false)
	var leg_h := top_h - 0.04
	for side_x: float in [-1.0, 1.0]:
		for side_z: float in [-1.0, 1.0]:
			chamfer_box(group, "table_leg", Vector3(side_x * (table_length * 0.5 - 0.09), leg_h * 0.5, side_z * (table_width * 0.5 - 0.09)),
				Vector3(0.052, leg_h, 0.052), frame_material, 0.007, false, Vector3.ZERO, true)
			chamfer_box(group, "table_foot", Vector3(side_x * (table_length * 0.5 - 0.09), 0.006, side_z * (table_width * 0.5 - 0.09)),
				Vector3(0.064, 0.012, 0.064), "brushed_brass", 0.003, false, Vector3.ZERO, false)
	chamfer_box(group, "table_stretcher", Vector3(0.0, 0.18, 0.0),
		Vector3(table_length - 0.28, 0.028, 0.028), frame_material, 0.005, false, Vector3.ZERO, false)
	return group


## Stool: layered seat disc, apron, four tapered splayed legs and a stretcher
## ring; seat height is the call-site 0.44 m contract.
func stool_detailed(
	parent: Node3D,
	node_name: String,
	base: Vector3,
	radius: float,
	seat_height: float,
	seat_material: String,
	frame_material: String,
	yaw_degrees: float = 0.0
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = base
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var seat_r := clampf(radius, 0.16, 0.30)
	var seat_h := clampf(seat_height, 0.40, 0.56)
	# Seat: a soft cushion disc on a thin frame disc, so the top edge is not a
	# single cylinder cut.
	detail_cylinder(group, "stool_cushion", Vector3(0.0, seat_h - 0.028, 0.0),
		seat_r * 0.96, seat_r * 0.96, 0.055, seat_material, Vector3.ZERO, true, 24)
	detail_cylinder(group, "stool_seat_frame", Vector3(0.0, seat_h - 0.062, 0.0),
		seat_r, seat_r * 0.97, 0.024, frame_material, Vector3.ZERO, true, 24)
	detail_cylinder(group, "stool_apron", Vector3(0.0, seat_h - 0.092, 0.0),
		seat_r * 0.9, seat_r * 0.86, 0.038, frame_material, Vector3.ZERO, false, 20)
	var leg_h := seat_h - 0.10
	for index in range(4):
		var angle := TAU * float(index) / 4.0 + PI * 0.25
		var leg_r := seat_r * 0.62
		var position := Vector3(cos(angle) * leg_r, leg_h * 0.5, sin(angle) * leg_r)
		# A 3 degree outward splay keeps the legs from reading as straight posts.
		var tilt := Vector3(cos(angle) * 0.05, 0.0, -sin(angle) * 0.05)
		detail_cylinder(group, "stool_leg", position, 0.013, 0.019, leg_h,
			frame_material, tilt, true, 10)
		detail_cylinder(group, "stool_foot", Vector3(cos(angle) * leg_r, 0.004, sin(angle) * leg_r),
			0.021, 0.022, 0.008, "brushed_brass", Vector3.ZERO, false, 10)
	var ring := MeshInstance3D.new()
	ring.name = _unique_name("stool_ring")
	var torus := TorusMesh.new()
	torus.inner_radius = seat_r * 0.52
	torus.outer_radius = seat_r * 0.58
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = detail_material(frame_material)
	ring.position = Vector3(0.0, 0.14, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(ring)
	mesh_count += 1
	return group


## Chair: cushion seat, four legs (rear pair continues into the back), back slats
## and stretchers. Seat height matches the same 0.44-0.46 m human scale.
func chair_detailed(
	parent: Node3D,
	node_name: String,
	base: Vector3,
	seat_material: String,
	frame_material: String,
	yaw_degrees: float = 0.0,
	seat_height: float = 0.45
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = base
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var seat_h := clampf(seat_height, 0.40, 0.52)
	var seat_w := 0.46
	var seat_d := 0.44
	chamfer_box(group, "chair_seat", Vector3(0.0, seat_h - 0.022, 0.0),
		Vector3(seat_w, 0.044, seat_d), seat_material, 0.006, false, Vector3.ZERO, true)
	for side_z: float in [-1.0, 1.0]:
		chamfer_box(group, "chair_apron", Vector3(0.0, seat_h - 0.062, side_z * (seat_d * 0.5 - 0.03)),
			Vector3(seat_w - 0.06, 0.038, 0.024), frame_material, 0.004, false, Vector3.ZERO, false)
	for side_x: float in [-1.0, 1.0]:
		chamfer_box(group, "chair_apron_side", Vector3(side_x * (seat_w * 0.5 - 0.03), seat_h - 0.062, 0.0),
			Vector3(0.024, 0.038, seat_d - 0.06), frame_material, 0.004, false, Vector3.ZERO, false)
	var front_leg_h := seat_h - 0.04
	for side_x: float in [-1.0, 1.0]:
		chamfer_box(group, "chair_leg_front", Vector3(side_x * (seat_w * 0.5 - 0.035), front_leg_h * 0.5, seat_d * 0.5 - 0.035),
			Vector3(0.038, front_leg_h, 0.038), frame_material, 0.005, false, Vector3.ZERO, true)
		chamfer_box(group, "chair_leg_rear", Vector3(side_x * (seat_w * 0.5 - 0.035), 0.43, -(seat_d * 0.5 - 0.035)),
			Vector3(0.038, 0.86, 0.038), frame_material, 0.005, false, Vector3.ZERO, true)
		chamfer_box(group, "chair_stretcher_side", Vector3(side_x * (seat_w * 0.5 - 0.035), 0.16, 0.0),
			Vector3(0.022, 0.022, seat_d - 0.08), frame_material, 0.003, false, Vector3.ZERO, false)
	for side_z: float in [-1.0, 1.0]:
		chamfer_box(group, "chair_stretcher", Vector3(0.0, 0.16, side_z * (seat_d * 0.5 - 0.035)),
			Vector3(seat_w - 0.08, 0.022, 0.022), frame_material, 0.003, false, Vector3.ZERO, false)
	# Back: a wide top rail, two slats and the rear legs as posts.
	chamfer_box(group, "chair_back_top", Vector3(0.0, 0.83, -(seat_d * 0.5 - 0.035)),
		Vector3(seat_w, 0.075, 0.032), seat_material, 0.007, false, Vector3.ZERO, true)
	for index in range(2):
		chamfer_box(group, "chair_back_slat", Vector3(0.0, 0.62 + 0.09 * float(index), -(seat_d * 0.5 - 0.035)),
			Vector3(seat_w - 0.08, 0.05, 0.024), frame_material, 0.004, false, Vector3.ZERO, false)
	return group


## Planter: foot ring, tapered pot body, rim, soil surface and a leaf-card
## shrub dome; `height` is the pot height, the foliage grows above it.
func planter_detailed(
	parent: Node3D,
	node_name: String,
	base: Vector3,
	radius: float,
	height: float,
	pot_material: String,
	soil_material: String,
	seed: int = 1
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = base
	parent.add_child(group)
	var pot_r := clampf(radius, 0.15, 0.95)
	var pot_h := clampf(height, 0.26, 0.95)
	detail_cylinder(group, "pot_foot", Vector3(0.0, 0.022, 0.0),
		pot_r * 0.62, pot_r * 0.62, 0.044, pot_material, Vector3.ZERO, false, 20)
	var body_h := pot_h - 0.10
	detail_cylinder(group, "pot_body", Vector3(0.0, 0.044 + body_h * 0.5, 0.0),
		pot_r * 0.98, pot_r * 0.78, body_h, pot_material, Vector3.ZERO, true, 24)
	detail_cylinder(group, "pot_rim", Vector3(0.0, pot_h - 0.028, 0.0),
		pot_r * 1.04, pot_r * 1.06, 0.056, pot_material, Vector3.ZERO, false, 24)
	detail_cylinder(group, "pot_soil", Vector3(0.0, pot_h - 0.058, 0.0),
		pot_r * 0.93, pot_r * 0.93, 0.024, soil_material, Vector3.ZERO, false, 20)
	var foliage_h := pot_h * 1.05 + 0.32
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# Stems first, so the leaf cards always sit on something.
	for index in range(4):
		var angle := TAU * float(index) / 4.0 + rng.randf_range(-0.4, 0.4)
		var reach := pot_r * rng.randf_range(0.35, 0.72)
		var stem_h := foliage_h * rng.randf_range(0.45, 0.70)
		detail_cylinder(group, "plant_stem",
			Vector3(cos(angle) * reach * 0.5, pot_h + stem_h * 0.5, sin(angle) * reach * 0.5),
			0.009, 0.014, stem_h, "bamboo_green", Vector3(0.10 * cos(angle), 0.0, -0.10 * sin(angle)),
			false, 6)
	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.26, 0.32)
	var dark_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	var leaf_count := clampi(int(120.0 * pot_r), 56, 150)
	for index in range(leaf_count):
		var angle := rng.randf_range(0.0, TAU)
		var distance := pot_r * 1.35 * sqrt(rng.randf())
		var y := pot_h + foliage_h * pow(rng.randf(), 0.7) * 0.92
		var scale := rng.randf_range(0.55, 1.05)
		var basis := Basis.from_euler(Vector3(
			rng.randf_range(-1.2, 1.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.9, 0.9)
		)).scaled(Vector3(scale, scale, scale))
		var transform := Transform3D(basis, Vector3(cos(angle) * distance, y, sin(angle) * distance))
		if rng.randf() < 0.34:
			light_transforms.append(transform)
		else:
			dark_transforms.append(transform)
	_detail_multimesh(group, "plant_leaves", leaf_mesh, "leaf_card", dark_transforms, false)
	_detail_multimesh(group, "plant_leaves_light", leaf_mesh, "leaf_card_light", light_transforms, false)
	return group


## Visible light fixture body + emissive surface; intentionally never adds a
## Light3D, so venues keep owning their lighting rigs. `position` is the
## mounting point (ceiling for downlight/track/pendant/linear/lantern, wall
## surface for sconce, floor for uplight). `kind` selects the body build.
func light_fixture(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	kind: String,
	body_material: String,
	emissive_material: String,
	yaw_degrees: float = 0.0,
	scale: float = 1.0
) -> Node3D:
	var group := Node3D.new()
	group.name = _unique_name(node_name)
	group.position = position
	group.rotation.y = deg_to_rad(yaw_degrees)
	parent.add_child(group)
	var s := clampf(scale, 0.25, 4.0)
	match kind:
		"track_spot":
			detail_cylinder(group, "spot_stem", Vector3(0.0, -0.02 * s, 0.0), 0.012 * s, 0.012 * s, 0.04 * s, body_material, Vector3.ZERO, false, 8)
			detail_cylinder(group, "spot_can", Vector3(0.0, -0.13 * s, 0.0), 0.038 * s, 0.052 * s, 0.15 * s, body_material, Vector3.ZERO, false, 14)
			for index in range(2):
				detail_cylinder(group, "spot_fin", Vector3(0.0, -(0.17 + 0.018 * float(index)) * s, 0.0),
					(0.054 - 0.004 * float(index)) * s, (0.054 - 0.004 * float(index)) * s,
					0.006 * s, body_material, Vector3.ZERO, false, 14)
			detail_cylinder(group, "spot_lens", Vector3(0.0, -0.212 * s, 0.0), 0.042 * s, 0.042 * s, 0.012 * s, emissive_material, Vector3.ZERO, false, 14)
		"pendant":
			detail_cylinder(group, "pendant_canopy", Vector3(0.0, -0.01 * s, 0.0), 0.055 * s, 0.062 * s, 0.02 * s, body_material, Vector3.ZERO, false, 16)
			detail_cylinder(group, "pendant_rod", Vector3(0.0, -0.32 * s, 0.0), 0.007 * s, 0.007 * s, 0.62 * s, body_material, Vector3.ZERO, false, 6)
			detail_cylinder(group, "pendant_shade", Vector3(0.0, -0.66 * s, 0.0), 0.035 * s, 0.155 * s, 0.16 * s, body_material, Vector3.ZERO, false, 20)
			detail_cylinder(group, "pendant_diffuser", Vector3(0.0, -0.75 * s, 0.0), 0.145 * s, 0.145 * s, 0.014 * s, emissive_material, Vector3.ZERO, false, 20)
		"linear":
			detail_box(group, "linear_body", Vector3(0.0, -0.025 * s, 0.0), Vector3(1.15 * s, 0.05 * s, 0.07 * s), body_material, Vector3.ZERO, false)
			detail_box(group, "linear_diffuser", Vector3(0.0, -0.055 * s, 0.0), Vector3(1.10 * s, 0.014 * s, 0.05 * s), emissive_material, Vector3.ZERO, false)
			for side: float in [-1.0, 1.0]:
				detail_box(group, "linear_end_cap", Vector3(side * 0.575 * s, -0.027 * s, 0.0), Vector3(0.025 * s, 0.056 * s, 0.075 * s), body_material, Vector3.ZERO, false)
			for side: float in [-1.0, 1.0]:
				detail_cylinder(group, "linear_suspension", Vector3(side * 0.40 * s, -0.012 * s, 0.0), 0.005 * s, 0.005 * s, 0.024 * s, body_material, Vector3.ZERO, false, 6)
		"lantern":
			detail_cylinder(group, "lantern_cord", Vector3(0.0, -0.14 * s, 0.0), 0.006 * s, 0.006 * s, 0.28 * s, body_material, Vector3.ZERO, false, 6)
			detail_cylinder(group, "lantern_cap_top", Vector3(0.0, -0.285 * s, 0.0), 0.05 * s, 0.045 * s, 0.03 * s, body_material, Vector3.ZERO, false, 12)
			detail_cylinder(group, "lantern_paper", Vector3(0.0, -0.44 * s, 0.0), 0.13 * s, 0.13 * s, 0.26 * s, emissive_material, Vector3.ZERO, false, 20)
			detail_cylinder(group, "lantern_cap_bottom", Vector3(0.0, -0.585 * s, 0.0), 0.045 * s, 0.05 * s, 0.03 * s, body_material, Vector3.ZERO, false, 12)
			detail_cylinder(group, "lantern_tassel", Vector3(0.0, -0.625 * s, 0.0), 0.010 * s, 0.014 * s, 0.05 * s, body_material, Vector3.ZERO, false, 8)
		"sconce":
			detail_box(group, "sconce_backplate", Vector3(0.0, 0.0, 0.011 * s), Vector3(0.12 * s, 0.18 * s, 0.022 * s), body_material, Vector3.ZERO, false)
			detail_box(group, "sconce_arm", Vector3(0.0, 0.02 * s, 0.08 * s), Vector3(0.028 * s, 0.028 * s, 0.14 * s), body_material, Vector3.ZERO, false)
			detail_cylinder(group, "sconce_shade", Vector3(0.0, -0.03 * s, 0.16 * s), 0.05 * s, 0.085 * s, 0.11 * s, body_material, Vector3.ZERO, false, 16)
			detail_cylinder(group, "sconce_diffuser", Vector3(0.0, -0.09 * s, 0.16 * s), 0.082 * s, 0.082 * s, 0.012 * s, emissive_material, Vector3.ZERO, false, 16)
		"uplight":
			detail_cylinder(group, "uplight_base", Vector3(0.0, 0.01 * s, 0.0), 0.062 * s, 0.07 * s, 0.02 * s, body_material, Vector3.ZERO, false, 16)
			detail_cylinder(group, "uplight_body", Vector3(0.0, 0.10 * s, 0.0), 0.042 * s, 0.048 * s, 0.16 * s, body_material, Vector3.ZERO, false, 16)
			detail_cylinder(group, "uplight_ring", Vector3(0.0, 0.172 * s, 0.0), 0.05 * s, 0.05 * s, 0.008 * s, body_material, Vector3.ZERO, false, 16)
			detail_cylinder(group, "uplight_lens", Vector3(0.0, 0.185 * s, 0.0), 0.043 * s, 0.043 * s, 0.012 * s, emissive_material, Vector3.ZERO, false, 16)
		"downlight":
			detail_cylinder(group, "downlight_can", Vector3(0.0, -0.014 * s, 0.0), 0.085 * s, 0.085 * s, 0.028 * s, body_material, Vector3.ZERO, false, 20)
			detail_cylinder(group, "downlight_baffle", Vector3(0.0, -0.03 * s, 0.0), 0.062 * s, 0.058 * s, 0.012 * s, body_material, Vector3.ZERO, false, 20)
			detail_cylinder(group, "downlight_lens", Vector3(0.0, -0.038 * s, 0.0), 0.052 * s, 0.052 * s, 0.008 * s, emissive_material, Vector3.ZERO, false, 20)
		_:
			# Unknown kind: still emit a small downlight instead of nothing.
			detail_cylinder(group, "fixture_can", Vector3(0.0, -0.014 * s, 0.0), 0.08 * s, 0.08 * s, 0.028 * s, body_material, Vector3.ZERO, false, 16)
			detail_cylinder(group, "fixture_lens", Vector3(0.0, -0.034 * s, 0.0), 0.052 * s, 0.052 * s, 0.01 * s, emissive_material, Vector3.ZERO, false, 16)
	return group


## Coffered ceiling: recessed panels above a grid of down-standing beams.
## `rect` is in world XZ; `underside_y` is the finished ceiling plane.
func ceiling_coffer(
	parent: Node3D,
	node_name: String,
	rect: Rect2,
	underside_y: float,
	beam_material: String,
	panel_material: String,
	cell: float = 1.2,
	beam_width: float = 0.12,
	drop: float = 0.10
) -> void:
	var size_x := maxf(rect.size.x, 0.4)
	var size_z := maxf(rect.size.y, 0.4)
	var cell_m := clampf(cell, 0.4, 3.0)
	var beam_w := clampf(beam_width, 0.04, 0.30)
	var drop_m := clampf(drop, 0.04, 0.40)
	var center_x := rect.position.x + size_x * 0.5
	var center_z := rect.position.y + size_z * 0.5
	# Panel sits recessed above the beam soffit, so the grid casts its own
	# shallow shadow instead of reading as painted lines.
	detail_box(parent, node_name + "_panel", Vector3(center_x, underside_y - drop_m * 0.45 + 0.016, center_z),
		Vector3(size_x - beam_w, 0.032, size_z - beam_w), panel_material, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		detail_box(parent, node_name + "_beam_x", Vector3(center_x, underside_y - drop_m * 0.5, center_z + side * (size_z * 0.5 - beam_w * 0.5)),
			Vector3(size_x, drop_m, beam_w), beam_material, Vector3.ZERO, false)
		detail_box(parent, node_name + "_beam_z", Vector3(center_x + side * (size_x * 0.5 - beam_w * 0.5), underside_y - drop_m * 0.5, center_z),
			Vector3(beam_w, drop_m, size_z - beam_w * 2.0), beam_material, Vector3.ZERO, false)
	var columns := maxi(1, int(floor(size_x / cell_m)))
	for index in range(1, columns):
		var x := center_x - size_x * 0.5 + cell_m * float(index)
		if x > center_x + size_x * 0.5 - beam_w:
			continue
		detail_box(parent, node_name + "_beam_z", Vector3(x, underside_y - drop_m * 0.5, center_z),
			Vector3(beam_w, drop_m, size_z - beam_w * 2.0), beam_material, Vector3.ZERO, false)
	var rows := maxi(1, int(floor(size_z / cell_m)))
	for index in range(1, rows):
		var z := center_z - size_z * 0.5 + cell_m * float(index)
		if z > center_z + size_z * 0.5 - beam_w:
			continue
		detail_box(parent, node_name + "_beam_x", Vector3(center_x, underside_y - drop_m * 0.5, z),
			Vector3(size_x, drop_m, beam_w), beam_material, Vector3.ZERO, false)


## Floor inset border (stone band / parquet frame). Strips sit 4 mm proud of the
## floor so the inlay edge catches light instead of z-fighting the slab.
func floor_inset(
	parent: Node3D,
	node_name: String,
	rect: Rect2,
	top_y: float,
	border_width: float,
	depth: float,
	material_key: String
) -> void:
	var size_x := maxf(rect.size.x, 0.2)
	var size_z := maxf(rect.size.y, 0.2)
	var band := clampf(border_width, 0.012, minf(size_x, size_z) * 0.30)
	var inset_h := clampf(depth, 0.004, 0.08)
	var chamfer := minf(inset_h * 0.3, 0.004)
	var center_y := top_y + 0.004 - inset_h * 0.5
	var center_x := rect.position.x + size_x * 0.5
	var center_z := rect.position.y + size_z * 0.5
	for side: float in [-1.0, 1.0]:
		chamfer_box(parent, node_name + "_band_x", Vector3(center_x, center_y, center_z + side * (size_z * 0.5 - band * 0.5)),
			Vector3(size_x, inset_h, band), material_key, chamfer, false, Vector3.ZERO, false)
		chamfer_box(parent, node_name + "_band_z", Vector3(center_x + side * (size_x * 0.5 - band * 0.5), center_y, center_z),
			Vector3(band, inset_h, size_z - band * 2.0), material_key, chamfer, false, Vector3.ZERO, false)

