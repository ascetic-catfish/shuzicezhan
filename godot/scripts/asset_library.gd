extends RefCounted
class_name AssetLibrary
## Gate 9 shared hero-asset runtime.
##
## Loads `godot/assets/library/assets/manifest.json` and the PBR material
## manifest, spawns authored GLB assets with:
##   * LOD0/LOD1/LOD2 visibility ranges (no per-frame script cost),
##   * runtime PBR material override (placeholder GLB materials are replaced by
##     the shared downloaded material sets; textures live once, not per GLB),
##   * `-col` collision proxy imported by Godot: collision disabled unless the
##     caller explicitly asks for it (venue collision layout must not change),
##   * optional Light3D creation for authored light fixtures (`light` metadata).
##
## The venues keep their existing collision bodies and layout; this helper only
## swaps visible hero objects.

const ASSET_MANIFEST_PATH := "res://assets/library/assets/manifest.json"
const MATERIAL_MANIFEST_PATH := "res://assets/library/materials/manifest.json"

#: Runtime-only helper materials (clear/frosted glass, warm diffuser emission,
#: blackout backing). They are not part of the 26 downloaded PBR sets.
const SPECIAL_MATERIAL_IDS := [
    "special_glass_clear",
    "special_glass_frosted",
    "special_diffuser_warm",
    "special_blackout",
    "special_foliage_green",
    "special_screen_lit",
    "special_ring_glow",
]

#: Calibration for a few downloaded sets whose 1K albedo is brighter than the
#: semantic name implies (e.g. the CC0 "blackened steel" set is a galvanised
#: sheet). These multiply the albedo texture and tune roughness; they are
#: per-set corrections, not a single tint reused across all venues.
const MATERIAL_CALIBRATION := {
    "metal_steel_blackened": {"albedo": Color(0.26, 0.27, 0.29), "roughness": 0.62, "metallic": 0.88},
    "metal_brass_brushed": {"albedo": Color(0.82, 0.64, 0.38), "roughness": 0.52, "metallic": 0.92},
    # Poly Haven fixture bodies share the lamp's white diff texture; tint the
    # metal parts to darkened steel so pendants/sconces read as black metal.
    "ph_pendant_metal": {"albedo": Color(0.30, 0.31, 0.34), "roughness": 0.45, "metallic": 0.9},
    # Whitewashed bookshelf scan reads too pale against beige walls; warm it.
    "ph_oak_bookshelf": {"albedo": Color(0.74, 0.70, 0.63), "roughness": 0.88, "metallic": 0.0},
    "ph_wall_lamp_metal": {"albedo": Color(0.30, 0.31, 0.34), "roughness": 0.5, "metallic": 0.85},
}

static var _assets: Dictionary = {}
static var _materials: Dictionary = {}
static var _materials_manifest: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _ready := false


static func release_exit_cache() -> void:
    ## 退出时清空静态缓存：静态变量默认会活到渲染服务器关闭之后，
    ## 会让导出模板退出时挂起十几秒并堆损坏崩溃（泄漏的 Mesh/Material/
    ## Shader RID 就是这里缓存的资源）。
    _assets.clear()
    _materials.clear()
    _materials_manifest.clear()
    _scene_cache.clear()
    _ready = false


static func ensure_loaded() -> void:
    if _ready:
        return
    _ready = true
    var asset_manifest := _load_json(ASSET_MANIFEST_PATH)
    if asset_manifest.get("assets") is Dictionary:
        _assets = asset_manifest["assets"]
    _materials_manifest = _load_json(MATERIAL_MANIFEST_PATH)
    var sets: Array = []
    if _materials_manifest.get("sets") is Array:
        sets = _materials_manifest["sets"]
    elif _materials_manifest.get("sets") is Dictionary:
        for set_id in _materials_manifest["sets"].keys():
            var raw: Dictionary = _materials_manifest["sets"][set_id]
            raw["set_id"] = String(set_id)
            sets.append(raw)
    for item in sets:
        if item is Dictionary and item.get("set_id") is String:
            _material_build(String(item["set_id"]), item)


static func _load_json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        push_warning("AssetLibrary: missing " + path)
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {}
    var parsed = JSON.parse_string(file.get_as_text())
    file.close()
    return parsed if parsed is Dictionary else {}


static func has_asset(asset_id: String) -> bool:
    ensure_loaded()
    return _assets.has(asset_id)


static func asset_entry(asset_id: String) -> Dictionary:
    ensure_loaded()
    return _assets.get(asset_id, {})


static func asset_ids() -> Array:
    ensure_loaded()
    return _assets.keys()


static func asset_count() -> int:
    ensure_loaded()
    return _assets.size()


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------


static func _material_build(set_id: String, entry: Dictionary) -> void:
    var material := StandardMaterial3D.new()
    material.resource_name = set_id
    var hint := String(entry.get("runtime_hint", ""))
    var default_metallic := 0.0
    if hint == "metal" or set_id.begins_with("metal_"):
        default_metallic = 1.0
    material.metallic = float(entry.get("metallic", default_metallic))
    material.roughness = float(entry.get("roughness", 0.7))
    material.metallic_specular = float(entry.get("specular", 0.5))
    var repeat := float(entry.get("world_repeat_m", 1.5))
    if repeat <= 0.0:
        repeat = 1.5
    # asset UVs are authored in metres; one texture repeat covers `repeat` m.
    material.uv1_scale = Vector3(1.0 / repeat, 1.0 / repeat, 1.0)
    material.uv1_triplanar = false
    var maps: Dictionary = entry.get("maps", {})
    var albedo := _texture_for(maps, "albedo", set_id)
    if albedo != null:
        material.albedo_texture = albedo
    var raw_color = entry.get("albedo_color")
    if raw_color is Array and (raw_color as Array).size() >= 3:
        material.albedo_color = Color(float(raw_color[0]), float(raw_color[1]), float(raw_color[2]))
    var normal := _texture_for(maps, "normal", set_id)
    if normal != null:
        material.normal_enabled = true
        material.normal_texture = normal
        material.normal_scale = float(entry.get("normal_scale", 1.0))
    var roughness := _texture_for(maps, "roughness", set_id)
    if roughness != null:
        material.roughness_texture = roughness
        material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
    var ao := _texture_for(maps, "ao", set_id)
    if ao != null:
        material.ao_enabled = true
        material.ao_texture = ao
        material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    if bool(entry.get("cull_disabled", false)):
        # Poly Haven source materials are double-sided (thin shelf boards, cloth,
        # ceramic interiors); keep both faces visible under the runtime override.
        material.cull_mode = BaseMaterial3D.CULL_DISABLED
    if bool(entry.get("alpha_scissor", false)):
        # Foliage / perforated scans: alpha-cut cards so leaf silhouettes read
        # correctly at distance without alpha-blend sorting cost.
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
        material.alpha_scissor_threshold = float(entry.get("alpha_scissor_threshold", 0.45))
        material.cull_mode = BaseMaterial3D.CULL_DISABLED
    if MATERIAL_CALIBRATION.has(set_id):
        var calibration: Dictionary = MATERIAL_CALIBRATION[set_id]
        if calibration.get("albedo") is Color:
            material.albedo_color = calibration["albedo"]
        material.roughness = float(calibration.get("roughness", material.roughness))
        material.metallic = float(calibration.get("metallic", material.metallic))
    _materials[set_id] = material


static func _imported_resource_available(path: String) -> bool:
    ## 导出成 PCK 后，带 .import 的资源（jpg/png → .ctex）不再以原始文件
    ## 形式存在于包内，FileAccess.file_exists() 对原始路径恒为 false，
    ## 会让所有贴图静默变 null（表现为 hero 资产白模）。必须用
    ## ResourceLoader.exists() 查导出包的 remap 路径数据库——与 GLB 场景
    ## 的加载检查同机制；FileAccess 仅作为桌面端未导入文件的兜底。
    if ResourceLoader.exists(path):
        return true
    return FileAccess.file_exists(path)


static func _texture_for(maps: Dictionary, key: String, set_id: String) -> Texture2D:
    var raw = maps.get(key)
    var path := ""
    if raw is Dictionary:
        var file := String(raw.get("file", key + ".jpg"))
        path = "res://assets/library/materials/%s/%s" % [set_id, file]
        if not _imported_resource_available(path):
            var manifest_path := String(raw.get("path", ""))
            if manifest_path.begins_with("res://"):
                path = manifest_path
    elif raw is String:
        path = String(raw)
    if path.is_empty() or not _imported_resource_available(path):
        return null
    var resource = load(path)
    if resource is Texture2D:
        return resource
    return null


static func material(set_id: String) -> StandardMaterial3D:
    ensure_loaded()
    if not _materials.has(set_id):
        _materials[set_id] = _special_material(set_id)
    return _materials[set_id]


static func _special_material(set_id: String) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.resource_name = set_id
    match set_id:
        "special_glass_clear":
            material.albedo_color = Color(0.82, 0.88, 0.9, 0.16)
            material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            material.metallic = 0.0
            material.roughness = 0.05
            material.cull_mode = BaseMaterial3D.CULL_DISABLED
        "special_glass_frosted":
            material.albedo_color = Color(0.86, 0.9, 0.92, 0.42)
            material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            material.metallic = 0.0
            material.roughness = 0.35
            material.cull_mode = BaseMaterial3D.CULL_DISABLED
        "special_diffuser_warm":
            material.albedo_color = Color(1.0, 0.9, 0.76)
            material.emission_enabled = true
            material.emission = Color(1.0, 0.82, 0.6)
            material.emission_energy_multiplier = 1.6
            material.roughness = 0.6
        "special_blackout":
            material.albedo_color = Color(0.025, 0.026, 0.028)
            material.roughness = 0.9
        "special_foliage_green":
            material.albedo_color = Color(0.17, 0.28, 0.13)
            material.roughness = 0.82
            material.metallic = 0.0
            material.cull_mode = BaseMaterial3D.CULL_DISABLED
        "special_screen_lit":
            # "Screen is on but idle": dark blue face with a low emission so a
            # hero media panel never reads as a dead black rectangle.
            material.albedo_color = Color(0.02, 0.028, 0.045)
            material.metallic = 0.0
            material.roughness = 0.28
            material.emission_enabled = true
            material.emission = Color(0.08, 0.16, 0.30)
            material.emission_energy_multiplier = 0.55
        "special_ring_glow":
            # Ring-light diffuser: warm but deliberately below the clipping
            # threshold so the 3.2 m fixture reads as a lit shade, not a white
            # blob at close range.
            material.albedo_color = Color(0.86, 0.82, 0.73)
            material.metallic = 0.0
            material.roughness = 0.45
            material.emission_enabled = true
            material.emission = Color(1.0, 0.85, 0.66)
            material.emission_energy_multiplier = 0.85
        _:
            material.albedo_color = Color(0.6, 0.6, 0.6)
    return material


# ---------------------------------------------------------------------------
# Spawning
# ---------------------------------------------------------------------------


static func spawn(asset_id: String, parent: Node, transform := Transform3D.IDENTITY, options: Dictionary = {}) -> Node3D:
    ensure_loaded()
    var entry: Dictionary = _assets.get(asset_id, {})
    if entry.is_empty():
        push_warning("AssetLibrary: unknown asset " + asset_id)
        return null
    var scene: PackedScene = _scene_cache.get(asset_id)
    if scene == null:
        var path := String(entry.get("path", ""))
        if path.is_empty() or not ResourceLoader.exists(path):
            push_warning("AssetLibrary: not imported yet: " + asset_id)
            return null
        scene = load(path) as PackedScene
        if scene == null:
            push_warning("AssetLibrary: not a packed scene: " + path)
            return null
        _scene_cache[asset_id] = scene
    var instance := scene.instantiate() as Node3D
    if instance == null:
        return null
    instance.name = String(options.get("name", asset_id))
    parent.add_child(instance)
    instance.global_transform = transform
    _apply_lod(instance, entry)
    _apply_materials(instance)
    _apply_collision(instance, bool(options.get("collision", false)))
    if bool(options.get("light", false)):
        _add_light(instance, entry, options)
    if options.has("cast_shadow"):
        var cast_shadow := bool(options["cast_shadow"])
        for node in instance.find_children("*", "MeshInstance3D", true, false):
            (node as MeshInstance3D).cast_shadow = (
                GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow
                else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            )
    return instance


static func _apply_lod(root: Node3D, entry: Dictionary) -> void:
    var lod: Dictionary = entry.get("lod", {})
    var lod1_begin := float(lod.get("lod1_begin", 7.0))
    var lod2_begin := float(lod.get("lod2_begin", 16.0))
    # Web (Compatibility): pull the LOD thresholds in. The hero assets are the
    # bulk of the museum's triangles (165 GLBs of furniture, vitrines, railings),
    # and keeping them on LOD0 across a whole room is what kept the Web build at
    # ~30 fps. 4 m / 11 m keeps LOD0 for what the visitor is standing next to.
    if String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
        lod1_begin = minf(lod1_begin, 4.0)
        lod2_begin = minf(lod2_begin, 11.0)
    for raw in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := raw as MeshInstance3D
        match _lod_group_name(mesh_instance):
            "LOD0":
                mesh_instance.visibility_range_end = lod1_begin
                # Zero margins: the 0.5-1.0 m crossfade bands rendered two LOD
                # variants of the same coplanar geometry at once, which read as
                # violent shimmer while walking past pendants and furniture.
                mesh_instance.visibility_range_end_margin = 0.0
            "LOD1":
                mesh_instance.visibility_range_begin = lod1_begin
                mesh_instance.visibility_range_begin_margin = 0.0
                mesh_instance.visibility_range_end = lod2_begin
                mesh_instance.visibility_range_end_margin = 0.0
                mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            "LOD2":
                mesh_instance.visibility_range_begin = lod2_begin
                mesh_instance.visibility_range_begin_margin = 0.0
                mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _lod_group_name(node: Node) -> String:
    # Imported GLB scenes have an extra root wrapper, so walk ancestors instead
    # of assuming LOD0/LOD1/LOD2 are direct children of the instance.
    var parent := node.get_parent()
    while parent != null:
        var name := String(parent.name)
        if name == "LOD0" or name == "LOD1" or name == "LOD2":
            return name
        parent = parent.get_parent()
    return ""


static func _apply_materials(root: Node3D) -> void:
    for raw in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := raw as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var set_id := _mesh_material_set(mesh_instance)
        if set_id.is_empty() or set_id == "collision_proxy":
            continue
        var pbr := material(set_id)
        if pbr != null:
            mesh_instance.material_override = pbr


static func _mesh_material_set(mesh_instance: MeshInstance3D) -> String:
    var node_name := String(mesh_instance.name)
    if node_name.begins_with("m_"):
        var candidate := node_name.substr(2)
        # Godot may append a de-duplication number to imported node names.
        while candidate.length() > 1 and candidate[candidate.length() - 1].is_valid_int():
            candidate = candidate.substr(0, candidate.length() - 1)
        if _materials.has(candidate) or candidate in SPECIAL_MATERIAL_IDS:
            return candidate
    for surface_index in range(mesh_instance.mesh.get_surface_count()):
        var surface_material := mesh_instance.mesh.surface_get_material(surface_index)
        if surface_material == null:
            continue
        var resource_name := String(surface_material.resource_name)
        if _materials.has(resource_name) or resource_name in SPECIAL_MATERIAL_IDS:
            return resource_name
    return ""


static func _apply_collision(root: Node3D, enabled: bool) -> void:
    var blockers: Array[Node] = []
    for raw in root.find_children("*", "CollisionShape3D", true, false):
        var shape := raw as CollisionShape3D
        var body := shape.get_parent() as StaticBody3D
        if body != null:
            blockers.append(body)
    for body in blockers:
        if enabled:
            body.collision_layer = 1
            body.collision_mask = 1
        else:
            body.queue_free()
    for raw in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := raw as MeshInstance3D
        if String(mesh_instance.name).begins_with("-col"):
            mesh_instance.visible = false


static func _add_light(root: Node3D, entry: Dictionary, options: Dictionary) -> Light3D:
    var spec: Dictionary = entry.get("light", {})
    if spec.is_empty():
        return null
    var offset := Vector3.ZERO
    var raw_offset = spec.get("offset_m", [0.0, 0.0, 0.0])
    if raw_offset is Array and raw_offset.size() >= 3:
        offset = Vector3(float(raw_offset[0]), float(raw_offset[1]), float(raw_offset[2]))
    var color := Color(1.0, 0.86, 0.68)
    var raw_color = spec.get("color", [])
    if raw_color is Array and raw_color.size() >= 3:
        color = Color(float(raw_color[0]), float(raw_color[1]), float(raw_color[2]))
    var kind := String(spec.get("kind", "omni"))
    var light: Light3D
    if kind == "spot":
        var spot := SpotLight3D.new()
        spot.spot_angle = float(spec.get("angle_deg", 35.0))
        spot.spot_range = float(spec.get("range_m", 8.0))
        light = spot
    else:
        var omni := OmniLight3D.new()
        omni.omni_range = float(spec.get("range_m", 6.0))
        light = omni
    light.name = "AssetLight"
    light.light_color = color
    light.light_energy = float(spec.get("energy", 1.0))
    light.shadow_enabled = bool(spec.get("shadows", false))
    light.position = offset
    root.add_child(light)
    return light