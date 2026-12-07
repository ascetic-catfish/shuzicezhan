extends RefCounted
class_name Gate3LightmapUV
## Builds a lightmap-compatible ArrayMesh with a UV2 channel for runtime-generated
## primitive meshes. The same helper is used to generate the bake source scene and
## again at runtime, so the UV2 layout baked into museum.lmbake matches the runtime
## geometry exactly.
##
## BoxMesh gets a non-overlapping 3x2 face atlas. Other primitive meshes already
## have a usable unwrap in UV1; if a mesh has no UV at all we fall back to a
## dominant-axis planar projection. All surfaces must carry normals, as required
## by Godot's LightmapGI.

static func apply_to_subtree(root: Node) -> int:
	var count := 0
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var baked_mesh := build_mesh(mesh_instance.mesh)
		if baked_mesh == null:
			continue
		mesh_instance.mesh = baked_mesh
		mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		count += 1
	return count


static func build_mesh(source: Mesh) -> ArrayMesh:
	if source == null or source.get_surface_count() == 0:
		return null
	var output := ArrayMesh.new()
	for surface in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(surface)
		if arrays.is_empty():
			return null
		var vertices = arrays[Mesh.ARRAY_VERTEX]
		if vertices == null or (vertices as PackedVector3Array).is_empty():
			return null
		var normals = arrays[Mesh.ARRAY_NORMAL]
		if normals == null or (normals as PackedVector3Array).size() != (vertices as PackedVector3Array).size():
			return null
		var uv2 := _uv2_for_surface(source, surface, arrays)
		if uv2.is_empty():
			return null
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := source.surface_get_material(surface)
		if material != null:
			output.surface_set_material(surface, material)
	output.set_meta("gate3_lightmap_uv2", true)
	return output


static func _uv2_for_surface(source: Mesh, surface: int, arrays: Array) -> PackedVector2Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv_value = arrays[Mesh.ARRAY_TEX_UV]
	if source is BoxMesh and uv_value is PackedVector2Array:
		var box_uv: PackedVector2Array = uv_value
		# BoxMesh emits 24 vertices as six groups of four (one quad per face).
		if box_uv.size() == vertices.size() and vertices.size() % 4 == 0:
			var box_uv2 := PackedVector2Array()
			box_uv2.resize(box_uv.size())
			for i in range(box_uv.size()):
				var face := int(i / 4)
				var local := box_uv[i]
				box_uv2[i] = Vector2(
					(float(face % 3) + clampf(local.x, 0.0, 1.0)) / 3.0,
					(float(int(face / 3.0)) + clampf(local.y, 0.0, 1.0)) / 2.0
				)
			return box_uv2
	if uv_value is PackedVector2Array:
		var uv: PackedVector2Array = uv_value
		if uv.size() == vertices.size():
			return uv
	# No usable UV1: dominant-axis planar projection over the surface bounds.
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for vertex in vertices:
		bounds = bounds.expand(vertex)
	var size := bounds.size
	size.x = maxf(size.x, 0.001)
	size.y = maxf(size.y, 0.001)
	size.z = maxf(size.z, 0.001)
	var projected := PackedVector2Array()
	projected.resize(vertices.size())
	for i in range(vertices.size()):
		var normal := normals[i].abs()
		var vertex := vertices[i]
		var uv_point: Vector2
		if normal.x >= normal.y and normal.x >= normal.z:
			uv_point = Vector2((vertex.z - bounds.position.z) / size.z, (vertex.y - bounds.position.y) / size.y)
		elif normal.y >= normal.z:
			uv_point = Vector2((vertex.x - bounds.position.x) / size.x, (vertex.z - bounds.position.z) / size.z)
		else:
			uv_point = Vector2((vertex.x - bounds.position.x) / size.x, (vertex.y - bounds.position.y) / size.y)
		projected[i] = uv_point
	return projected
