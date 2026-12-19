extends RefCounted
class_name StaticBatcher
## Gate 9 static batching: merges static MeshInstance3D nodes that share a
## material into one multi-surface ArrayMesh per spatial cell, cutting draw
## calls without touching layout, anchors or collision (collision bodies live
## in a separate StaticBody3D tree and are never modified here).
##
## Nodes that must stay individually addressable are skipped:
##   * MultiMeshInstance3D (already one draw per batch),
##   * Gate 9 hero assets (LOD visibility ranges must survive),
##   * nodes with visibility ranges set (LOD / culling),
##   * nodes under placeholders / anchors / signage / lighting / exhibits,
##   * collision proxies.

const SKIP_META := ["gate9_hero_asset", "gate9_keep_separate"]


static func bake(root: Node3D, cells_of: float = 14.0, source_nodes: Array = []) -> Dictionary:
    if root == null:
        return {"applied": false}
    var roots: Array[Node] = []
    for raw in source_nodes:
        if raw is Node:
            roots.append(raw)
    if roots.is_empty():
        roots.append(root)
    var root_inverse := root.global_transform.affine_inverse()
    var groups: Dictionary = {}
    var originals: Array[Node] = []
    var candidate_count := 0
    for source in roots:
        for raw in source.find_children("*", "MeshInstance3D", true, false):
            var mesh_instance := raw as MeshInstance3D
            if not _is_batchable(mesh_instance):
                continue
            candidate_count += 1
            originals.append(mesh_instance)
            var mesh := mesh_instance.mesh
            if mesh == null:
                continue
            var relative := root_inverse * mesh_instance.global_transform
            for surface in range(mesh.get_surface_count()):
                var material := _surface_material(mesh_instance, mesh, surface)
                if material == null:
                    continue
                var center: Vector3 = (relative * mesh.get_aabb().get_center())
                var cell := Vector2i(floori(center.x / cells_of), floori(center.z / cells_of))
                var key := "%d|%d|%d|%d,%d" % [
                    material.get_instance_id(),
                    surface,
                    int(mesh_instance.cast_shadow),
                    cell.x,
                    cell.y,
                ]
                if not groups.has(key):
                    groups[key] = {
                        "material": material,
                        "surface": surface,
                        "cast_shadow": mesh_instance.cast_shadow,
                        "mesh_key": material.get_instance_id(),
                        "vertices": PackedVector3Array(),
                        "normals": PackedVector3Array(),
                        "uvs": PackedVector2Array(),
                        "uv2s": PackedVector2Array(),
                        "indices": PackedInt32Array(),
                        "has_uv2": false,
                    }
                _append_surface(mesh, surface, relative, groups[key])

    if groups.is_empty():
        return {"applied": false, "candidate_meshes": candidate_count, "groups": 0}

    var batch_root := Node3D.new()
    batch_root.name = "StaticBatches"
    root.add_child(batch_root)
    var triangles := 0
    for key in groups.keys():
        var group: Dictionary = groups[key]
        if group["vertices"].is_empty() or group["indices"].is_empty():
            continue
        var mesh := ArrayMesh.new()
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = group["vertices"]
        arrays[Mesh.ARRAY_NORMAL] = group["normals"]
        arrays[Mesh.ARRAY_INDEX] = group["indices"]
        if group["uvs"].size() == group["vertices"].size():
            arrays[Mesh.ARRAY_TEX_UV] = group["uvs"]
        if group["has_uv2"] and group["uv2s"].size() == group["vertices"].size():
            arrays[Mesh.ARRAY_TEX_UV2] = group["uv2s"]
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        var material: Material = group["material"]
        mesh.surface_set_material(0, material)
        var instance := MeshInstance3D.new()
        instance.name = "batch_%d" % batch_root.get_child_count()
        instance.mesh = mesh
        instance.cast_shadow = group["cast_shadow"]
        instance.set_meta("gate9_static_batch", true)
        batch_root.add_child(instance)
        triangles += int(group["indices"].size() / 3)

    for node in originals:
        if is_instance_valid(node):
            var parent := node.get_parent()
            if parent != null:
                parent.remove_child(node)
            node.free()

    return {
        "applied": true,
        "candidate_meshes": candidate_count,
        "batches": groups.size(),
        "triangles": triangles,
    }


static func _is_batchable(mesh_instance: MeshInstance3D) -> bool:
    if mesh_instance.mesh == null:
        return false
    if not mesh_instance.is_visible_in_tree():
        return false
    for meta in SKIP_META:
        if mesh_instance.has_meta(meta):
            return false
    var ancestor: Node = mesh_instance
    while ancestor != null:
        for meta in SKIP_META:
            if ancestor.has_meta(meta):
                return false
        ancestor = ancestor.get_parent()
    if mesh_instance.visibility_range_begin > 0.0 or mesh_instance.visibility_range_end > 0.0:
        return false
    var node: Node = mesh_instance
    while node != null:
        # Compare lowercased: the authored containers are Placeholders /
        # Anchors / RoomSigns / Lighting (capitalised), and the old lowercase
        # literals matched none of them, so a whole-root bake quietly consumed
        # the greybox placeholder geometry it was supposed to leave alone.
        var node_name := String(node.name).to_lower()
        if node_name.begins_with("-col") \
                or node_name.begins_with("anchor") \
                or node_name.begins_with("placeholder") \
                or node_name.begins_with("exhibit") \
                or node_name.begins_with("staticbatches"):
            return false
        if node_name in ["venue_signs", "roomsigns", "lighting", "anchor_debug"]:
            return false
        node = node.get_parent()
    return true


static func _surface_material(mesh_instance: MeshInstance3D, mesh: Mesh, surface: int) -> Material:
    if mesh_instance.material_override != null:
        return mesh_instance.material_override
    return mesh.surface_get_material(surface)


static func _append_surface(mesh: Mesh, surface: int, relative: Transform3D, group: Dictionary) -> void:
    var arrays := mesh.surface_get_arrays(surface)
    if arrays.is_empty():
        return
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var uvs := PackedVector2Array()
    var uv2s := PackedVector2Array()
    var indices := PackedInt32Array()
    if arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
        vertices = arrays[Mesh.ARRAY_VERTEX]
    if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
        normals = arrays[Mesh.ARRAY_NORMAL]
    if arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
        uvs = arrays[Mesh.ARRAY_TEX_UV]
    if arrays[Mesh.ARRAY_TEX_UV2] is PackedVector2Array:
        uv2s = arrays[Mesh.ARRAY_TEX_UV2]
    if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
        indices = arrays[Mesh.ARRAY_INDEX]
    if vertices.is_empty():
        return
    var normal_matrix := relative.basis.inverse().transposed()
    var out_vertices: PackedVector3Array = group["vertices"]
    var out_normals: PackedVector3Array = group["normals"]
    var out_uvs: PackedVector2Array = group["uvs"]
    var out_uv2s: PackedVector2Array = group["uv2s"]
    var out_indices: PackedInt32Array = group["indices"]
    var normal_count := normals.size()
    var uv_count := uvs.size()
    var uv2_count := uv2s.size()
    var offset: int = out_vertices.size()
    for index in range(vertices.size()):
        out_vertices.append(relative * vertices[index])
        if normal_count == vertices.size():
            out_normals.append((normal_matrix * normals[index]).normalized())
        else:
            out_normals.append(Vector3.UP)
        if uv_count == vertices.size():
            out_uvs.append(uvs[index])
        if uv2_count == vertices.size():
            out_uv2s.append(uv2s[index])
            group["has_uv2"] = true
    if indices.is_empty():
        for index in range(0, vertices.size(), 3):
            out_indices.append(offset + index)
            out_indices.append(offset + index + 1)
            out_indices.append(offset + index + 2)
    else:
        for value in indices:
            out_indices.append(offset + int(value))
    group["vertices"] = out_vertices
    group["normals"] = out_normals
    group["uvs"] = out_uvs
    group["uv2s"] = out_uv2s
    group["indices"] = out_indices