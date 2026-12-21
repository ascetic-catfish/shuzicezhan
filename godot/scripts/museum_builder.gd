extends Node3D
class_name MuseumVenue
## Builds the Museum of Memory greybox from code for the Godot visitor.
##
## Design intent:
##   * two independent levels and six distinct rooms;
##   * a 10 m run / 6.6 m rise ceremonial stair as the only vertical link;
##   * U-shaped upper gallery so the central void reads from every side;
##   * no sightline from the entrance through to the rear or special hall;
##   * all walkable surfaces, walls, balustrades and the stair have collision;
##   * 14 named Marker3D anchors, validated against venues/museum/venue.json;
##   * simple placeholder display blocks rather than pretending to show art.
##
## The visible stair steps do not carry collision. A single invisible ramp is
## the stair collider, which is the standard game-production solution for
## smooth CharacterBody stair traversal without step catching.

signal built

const Materials = preload("res://scripts/materials.gd")
const GeometryKit = preload("res://scripts/geometry_kit.gd")
const LightmapUV = preload("res://scripts/gate3_lightmap_uv.gd")
const AssetLibraryScript = preload("res://scripts/asset_library.gd")
const CompatWebLightingScript = preload("res://scripts/compat_web_lighting.gd")
const StaticBatcherScript = preload("res://scripts/static_batcher.gd")
const GISupportsScript = preload("res://scripts/gi_supports.gd")
const VENUE_PATH := "res://venues/museum/venue.json"
const FONT: FontVariation = preload("res://ui/font_signage.tres")
const LIGHTMAP_DATA_PATH := "res://venues/museum/baked/museum.lmbake"
const LIGHTMAP_UV_SUBTREES := ["Architecture", "RoomSigns", "Gate3Props"]

const GROUND := 0.0
const UPPER := 6.6
const CENTRAL_CEILING := 13.2
const FOYER_CEILING := 6.6
const WING_CEILING := 6.6
const REAR_CEILING := 6.3
const WALL_THICKNESS := 0.36

# Gate 11 hero assets (shared GLB library) that replace greybox furniture.
# Sizes/pivots come from assets/library/assets/manifest.json.
const HERO_RAILING_ASSET := "railing_stone_01"
const HERO_RAILING_SEGMENT_M := 2.24  # authored module length along +X
const HERO_VITRINE_ASSET := "vitrine_glass_01"
const HERO_VITRINE_X_SCALE := 1.45  # old vitrine frontage was 1.42-1.5 m

const STAIR_WIDTH := 5.0
const STAIR_BOTTOM_Z := 12.0
const STAIR_TOP_Z := 2.0
const STAIR_RUN := 10.0
const STAIR_RISE := 6.6
const STAIR_STEPS := 24
const STAIR_TREAD := STAIR_RUN / STAIR_STEPS
const STAIR_RISER := STAIR_RISE / STAIR_STEPS

const WARM := Color(1.0, 0.9, 0.8)
const WARM_SOFT := Color(1.0, 0.96, 0.9)
const COOL_FILL := Color(0.72, 0.82, 0.9)

@onready var architecture: Node3D = $Architecture
@onready var placeholders: Node3D = $Placeholders
@onready var lighting: Node3D = $Lighting
@onready var room_signs: Node3D = $RoomSigns
@onready var anchor_debug_root: Node3D = $AnchorDebug
@onready var collision_body: StaticBody3D = $Collision
@onready var anchors_root: Node3D = $Anchors

var venue: Dictionary = {}
var materials: Dictionary = {}
var kit: GeometryKit
var anchors: Array[Marker3D] = []
var _anchor_specs: Dictionary = {}
var _tour_points: Array[Vector3] = []
var _tour_labels: Array[String] = []
var _tour_length := 0.0
var _build_time_ms := 0.0
var _mesh_metrics: Dictionary = {}
var _anchor_validation: Dictionary = {}
var _debug_visible := false
var _debug_material: StandardMaterial3D
var _lightmap_applied := false
var _lightmap_uv_meshes := 0
var _lightmap_user_count := 0
var _normalized_names := 0
var _gi_stats: Dictionary = {}
var _batch_stats: Dictionary = {}
var _exhibit_placeholder_collisions: Array[CollisionShape3D] = []


func _ready() -> void:
	var started := Time.get_ticks_usec()
	_load_venue()
	materials = Materials.get_library()
	# Gate 8: tame the museum-local sheen before any geometry is built. The
	# override clones live only in this venue's material dictionary, so the
	# shared library and the baked LightmapGI data are untouched.
	_apply_material_sheen_overrides()
	kit = GeometryKit.new(architecture, collision_body, materials)
	_collect_anchors()
	_build_floors()
	_build_exterior()
	_build_walls()
	_build_ceilings()
	_build_windows_and_doors()
	_build_staircase()
	_build_gallery_rails()
	_build_architectural_trim()
	_build_furniture()
	_build_placeholders()
	_build_lighting()
	_build_signage()
	_build_gate3_props()
	# Several builder helpers add sibling groups with the same display name
	# ("Sconce", "Sign"). Godot would then assign internal @-names whose spelling
	# can change after PackedScene save/load, which breaks LightmapGI's node-path
	# user records. Normalize every sibling set to explicit, stable names before
	# the bake source or the baked lightmap data is applied.
	_normalized_names = _normalize_unique_names(self)
	_apply_baked_lightmap()
	# Gate 10: structural GI support pass (reflection probes + room fills),
	# same shared helper as the themed venues. The museum keeps its Gate 3
	# LightmapGI bounce; these fills only lift surfaces the bake left black
	# (west wing, stair cheeks, under-gallery) without touching the lightmap.
	_gi_stats = GISupportsScript.build(self, venue, lighting, {"probe_scale": 0.95})
	_apply_compatibility_lighting()
	# The museum is built from ~1250 individual MeshInstance3D nodes, and the
	# Compatibility renderer submits one draw call per surface: 1548 in the Web
	# build. The themed venues already batch their static architecture; the
	# museum never did. Batch after the lights exist and before the metrics pass.
	# 30 m cells instead of 14 m: batching groups are (material x cell), and the
	# museum walks 30+ materials across ~20 cells, which left 800+ draw calls
	# even after batching. Coarser cells cut the group count ~4x; indoor views
	# do not lose much to per-cell culling.
	#
	# Batch the architecture subtree only. A whole-root bake (the pre-2026-12-16
	# call) also swallowed Placeholders / Anchors / Lighting / RoomSigns: the
	# batcher removes each source MeshInstance3D from its parent and bakes the
	# vertices into StaticBatches, so the later hide_all_placeholders() only
	# blanked empty group shells while the greybox frames and plinths kept
	# rendering at every anchor. Themed venues never hit this because they always
	# passed [architecture, theme_props]; the museum is the only venue that baked
	# its whole root.
	# 2026-12-20：与 VenueBase._apply_static_batching 同口径尊重 --audit-no-batch，
	# 否则审计看到的是横跨全屋的 batch AABB，制造几百条假冲突。
	if "--audit-no-batch" in OS.get_cmdline_user_args():
		_batch_stats = {}
	else:
		_batch_stats = StaticBatcherScript.bake(self, 30.0, [architecture])
	_build_anchor_debug()
	_validate_venue()
	_mesh_metrics = _measure_meshes()
	_build_time_ms = (Time.get_ticks_usec() - started) / 1000.0
	print("[Venue] museum_built meshes=%d collisions=%d triangles=%d build_ms=%.2f batches=%d batch_tris=%d placeholders=%d placeholder_meshes=%d" % [
		_mesh_metrics["mesh_instances"],
		_mesh_metrics["collision_shapes"],
		_mesh_metrics["triangles"],
		_build_time_ms,
		int(_batch_stats.get("batches", 0)),
		int(_batch_stats.get("triangles", 0)),
		placeholders.get_child_count(),
		placeholders.find_children("*", "MeshInstance3D", true, false).size(),
	])
	built.emit()


# ---------------------------------------------------------------------------
# Public API used by Main, the bundle loader, capture tools and test runners.
# ---------------------------------------------------------------------------


func get_anchor_count() -> int:
	return anchors.size()


func get_materials() -> Dictionary:
	return materials


func _apply_material_sheen_overrides() -> void:
	## Gate 8 S2/S3, museum side. The venue is a Gate 3 LightmapGI baseline, so
	## the fix must not touch the bake or the shared material library: only the
	## museum-local copies of the shader parameters change. Diffuse/lightmap
	## data is untouched, so the baked look of the room stays the same.
	##   * wing parquet + hall/foyer stone: higher roughness + lower specular so
	##     the polished floors stop mirroring the windows as vertical screen-
	##     space streaks (Gate 8 S2 #6, "西翼地板镜面反射/竖向拖影").
	##   * limestone_light / plinth_white: the display caps and plinth tops no
	##     longer catch a blown-out specular hotspot (Gate 8 S3 "展台顶面高光").
	## Both the placeholder plinths built here and the bundle display caps built
	## by exhibit_builder.gd read these dictionary entries, so one override
	## covers every pedestal in the venue.
	_override_sheen("wood_floor", 1.0, 0.12)
	_override_sheen("stone_floor", 0.98, 0.22)
	_override_sheen("limestone_light", 0.84, 0.20)
	_override_sheen("plinth_white", 0.80, 0.20)


func _override_sheen(material_key: String, roughness_value: float, specular_value: float) -> void:
	var base: Material = materials.get(material_key)
	if base == null:
		return
	var tuned := base.duplicate() as Material
	if tuned is ShaderMaterial:
		var shader_material := tuned as ShaderMaterial
		shader_material.set_shader_parameter("roughness_base", clampf(roughness_value, 0.0, 1.0))
		shader_material.set_shader_parameter("specular_base", clampf(specular_value, 0.0, 1.0))
		shader_material.set_shader_parameter("metallic_base", 0.0)
	elif tuned is StandardMaterial3D:
		# Fallback path used when the Gate 7 architecture shader is unavailable.
		var standard := tuned as StandardMaterial3D
		standard.roughness = clampf(roughness_value, 0.0, 1.0)
		standard.metallic_specular = clampf(specular_value, 0.0, 1.0)
		standard.metallic = 0.0
	materials[material_key] = tuned


func hide_all_placeholders() -> void:
	## Bundle mode hides the greybox placeholders. Their collision boxes were
	## added to the shared collision body (not parented to the groups), so
	## hiding the visuals alone used to leave invisible blockers at every
	## unbound slot. Exhibit-placeholder collision is tracked and freed here;
	## architecture pieces like plinths and vitrines keep their collision untouched.
	for child in placeholders.get_children():
		child.visible = false
	for collider in _exhibit_placeholder_collisions:
		if is_instance_valid(collider):
			collider.queue_free()
	_exhibit_placeholder_collisions.clear()


func get_tour_points() -> Array[Vector3]:
	return _tour_points.duplicate()


func get_tour_labels() -> Array[String]:
	return _tour_labels.duplicate()


func get_tour_length() -> float:
	return _tour_length


func get_build_time_ms() -> float:
	return _build_time_ms


func get_mesh_metrics() -> Dictionary:
	return _mesh_metrics.duplicate()


func get_anchor_validation() -> Dictionary:
	return _anchor_validation.duplicate()


func set_anchor_debug_visible(is_visible: bool) -> void:
	_debug_visible = is_visible
	anchor_debug_root.visible = is_visible


func is_anchor_debug_visible() -> bool:
	return _debug_visible


func get_room_info(world_position: Vector3) -> Dictionary:
	var y := world_position.y
	var x := world_position.x
	var z := world_position.z
	if y >= UPPER - 0.22:
		if z < -2.0:
			return {"id": "special_exhibition", "name": "特展厅", "english": "SPECIAL EXHIBITION"}
		return {"id": "upper_gallery", "name": "二层回廊", "english": "UPPER GALLERY"}
	if y > 0.6 and z > STAIR_TOP_Z - 0.4 and z < STAIR_BOTTOM_Z + 0.6 and absf(x) < STAIR_WIDTH * 0.5 + 0.2:
		return {"id": "central_stair", "name": "中央大厅 · 大楼梯", "english": "GRAND STAIRCASE"}
	if z >= 18.0:
		return {"id": "entrance_foyer", "name": "入口门厅", "english": "ENTRANCE FOYER"}
	if z < -2.0:
		return {"id": "rear_hall", "name": "后厅", "english": "REAR HALL"}
	if x < -13.0:
		return {"id": "west_wing", "name": "西翼展厅", "english": "WEST WING"}
	if x > 13.0:
		return {"id": "east_wing", "name": "东翼展厅", "english": "EAST WING"}
	return {"id": "central_hall", "name": "中央大厅", "english": "GRAND HALL"}


# ---------------------------------------------------------------------------
# Data + validation
# ---------------------------------------------------------------------------


func _load_venue() -> void:
	if not FileAccess.file_exists(VENUE_PATH):
		push_error("Missing venue contract: %s" % VENUE_PATH)
		return
	var file := FileAccess.open(VENUE_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("venue.json is not valid JSON")
		return
	venue = parsed
	_anchor_specs.clear()
	for spec in venue.get("anchors", []):
		_anchor_specs[String(spec.get("id", ""))] = spec
	# Extra slots extend the authored 14 anchors to the 30-slot layout budget.
	# They carry an "extra" flag so validation can keep the core 10–15 gate.
	for spec in venue.get("extra_slots", []):
		if spec is Dictionary:
			var slot_spec: Dictionary = spec
			slot_spec = slot_spec.duplicate(true)
			slot_spec["extra"] = true
			_anchor_specs[String(slot_spec.get("id", ""))] = slot_spec
	var tour: Dictionary = venue.get("tour", {})
	var points: Array = tour.get("points", [])
	_tour_points.clear()
	_tour_labels.clear()
	_tour_length = 0.0
	for point in points:
		var p := Vector3(float(point.get("x", 0.0)), float(point.get("y", 0.0)), float(point.get("z", 0.0)))
		if not _tour_points.is_empty():
			_tour_length += Vector2(p.x - _tour_points[-1].x, p.z - _tour_points[-1].z).length()
		_tour_points.append(p)
		_tour_labels.append(String(point.get("label", "")))


func get_display_vitrine() -> bool:
	## One display style per venue (mirrors venue_base): every model exhibit in
	## this hall gets the glass case, driven by venue.json "display.vitrine".
	return bool(venue.get("display", {}).get("vitrine", false))


func _collect_anchors() -> void:
	anchors.clear()
	for child in anchors_root.get_children():
		if child is Marker3D:
			anchors.append(child)
	_spawn_extra_slot_markers()


func _spawn_extra_slot_markers() -> void:
	## Extra slots live only in venue.json; the scene keeps its authored 14
	## markers, so build a Marker3D for every extra slot the scene is missing.
	for spec_id in _anchor_specs:
		var spec: Dictionary = _anchor_specs[spec_id]
		if not bool(spec.get("extra", false)):
			continue
		if anchors_root.get_node_or_null(spec_id) != null:
			continue
		var marker := Marker3D.new()
		marker.name = spec_id
		var position: Array = spec.get("position", [])
		if position.size() == 3:
			marker.position = Vector3(float(position[0]), float(position[1]), float(position[2]))
		marker.rotation.y = deg_to_rad(float(spec.get("rotation_y_deg", 0.0)))
		marker.set_meta("kind", String(spec.get("kind", "plinth")))
		marker.set_meta("room", String(spec.get("room", "")))
		marker.set_meta("extra", true)
		anchors_root.add_child(marker)
		anchors.append(marker)


func _validate_venue() -> void:
	var errors: Array[String] = []
	var ids: Dictionary = {}
	# Core authored anchors stay in the 10–15 band; extra slots are mount markers
	# only (positions come from the curation plan), so they are not a capacity budget.
	var extra_count := 0
	for marker in anchors:
		if marker.get_meta("extra", false):
			extra_count += 1
	var core_count := anchors.size() - extra_count
	if core_count < 10 or core_count > 15:
		errors.append("核心锚点数量必须 10–15 之间，实际 %d" % core_count)
	if anchors.size() > 90:
		errors.append("锚点+扩展槽位总数不得超过 90，实际 %d" % anchors.size())
	for marker in anchors:
		if ids.has(marker.name):
			errors.append("锚点重名：%s" % marker.name)
		ids[marker.name] = true
		var spec: Dictionary = _anchor_specs.get(String(marker.name), {})
		if spec.is_empty():
			errors.append("venue.json 缺少锚点：%s" % marker.name)
			continue
		var pos := marker.position
		var expected := Vector3(
			float(spec["position"][0]),
			float(spec["position"][1]),
			float(spec["position"][2])
		)
		if pos.distance_to(expected) > 0.02:
			errors.append("锚点位置不一致：%s" % marker.name)
		var expected_yaw := deg_to_rad(float(spec.get("rotation_y_deg", 0.0)))
		if absf(angle_difference(marker.rotation.y, expected_yaw)) > deg_to_rad(0.35):
			errors.append("锚点旋转不一致：%s" % marker.name)
		var kind := String(marker.get_meta("kind", ""))
		if kind != String(spec.get("kind", "")):
			errors.append("锚点类型不一致：%s" % marker.name)
		if not kind in ["wall", "plinth", "vitrine", "floor"]:
			errors.append("未知锚点类型：%s=%s" % [marker.name, kind])
		var room := String(marker.get_meta("room", ""))
		if room != String(spec.get("room", "")):
			errors.append("锚点房间不一致：%s" % marker.name)
	var tour_targets: Array = venue.get("tour", {}).get("target_length_m", [120.0, 180.0])
	if _tour_length < float(tour_targets[0]) - 0.1 or _tour_length > float(tour_targets[1]) + 0.1:
		push_warning("[Venue] tour length %.2f m is outside the 120–180 m target" % _tour_length)
	_anchor_validation = {
		"ok": errors.is_empty(),
		"count": anchors.size(),
		"ids": ids.keys(),
		"errors": errors,
		"tour_length_m": _tour_length,
		"venue_schema": venue.get("schema_version", ""),
	}
	if not errors.is_empty():
		for message in errors:
			push_error("[Venue] venue validation: " + message)


func _normalize_unique_names(node: Node) -> int:
	var renamed := 0
	var used: Dictionary = {}
	for child in node.get_children():
		var original := String(child.name)
		var base := original.strip_edges()
		if base.begins_with("@"):
			base = String(child.get_class())
		if base.is_empty():
			base = "Node"
		var candidate := base
		var suffix := 2
		while used.has(candidate):
			candidate = "%s_%d" % [base, suffix]
			suffix += 1
		used[candidate] = true
		if candidate != original:
			child.name = candidate
			renamed += 1
		renamed += _normalize_unique_names(child)
	return renamed


func _uses_gl_compatibility() -> bool:
	## The Compatibility renderer is what the Web export runs on.
	return String(RenderingServer.get_current_rendering_method()) == "gl_compatibility"


func _apply_baked_lightmap() -> void:
	if _uses_gl_compatibility():
		# Compatibility (Web) cannot use LightmapGI. Attaching the baked data
		# there did not just fail silently: the GLES3 path sampled the atlas
		# wrongly and painted bright noise patches on the stairs and gallery,
		# while the bounce light it is meant to provide never appeared. Skip the
		# node entirely and let _apply_compatibility_lighting() stand in for it.
		_lightmap_applied = false
		print("[Venue] lightmap_skipped renderer=gl_compatibility")
		return
	if not FileAccess.file_exists(LIGHTMAP_DATA_PATH):
		return
	var data := load(LIGHTMAP_DATA_PATH) as LightmapGIData
	if data == null:
		push_error("[Venue] baked lightmap exists but could not be loaded")
		return
	for subtree_name in LIGHTMAP_UV_SUBTREES:
		var subtree := get_node_or_null(subtree_name)
		if subtree != null:
			_lightmap_uv_meshes += LightmapUV.apply_to_subtree(subtree)
	var lightmap := LightmapGI.new()
	lightmap.name = "LightmapGI"
	add_child(lightmap)
	lightmap.light_data = data
	_lightmap_user_count = data.get_user_count()
	_lightmap_applied = true
	print("[Venue] lightmap_applied users=%d uv2_meshes=%d" % [_lightmap_user_count, _lightmap_uv_meshes])


#: Compatibility (Web) fallback: the baked bounce is unavailable there, so the
#: shadowless fill lights carry the room and a low "floor bounce" omni per space
#: restores the ambient gradient the lightmap used to provide. No shadow maps.
const COMPAT_FILL_GAIN := 1.85
const COMPAT_BOUNCE_LIGHTS := [
	{"name": "compat_bounce_foyer", "pos": Vector3(0.0, 1.7, 22.0), "energy": 2.1, "range": 13.5, "color": Color(1.0, 0.88, 0.72)},
	{"name": "compat_bounce_central_w", "pos": Vector3(-5.5, 1.8, 8.0), "energy": 2.6, "range": 15.5, "color": Color(1.0, 0.89, 0.75)},
	{"name": "compat_bounce_central_e", "pos": Vector3(5.5, 1.8, 8.0), "energy": 2.6, "range": 15.5, "color": Color(1.0, 0.89, 0.75)},
	{"name": "compat_bounce_courtyard", "pos": Vector3(0.0, 2.2, 29.0), "energy": 2.4, "range": 24.0, "color": Color(0.94, 0.97, 1.0)},
	{"name": "compat_bounce_west", "pos": Vector3(-21.0, 1.8, 9.0), "energy": 2.2, "range": 14.0, "color": Color(1.0, 0.89, 0.75)},
	{"name": "compat_bounce_east", "pos": Vector3(21.0, 1.8, 9.0), "energy": 2.2, "range": 14.0, "color": Color(1.0, 0.89, 0.75)},
	{"name": "compat_bounce_rear", "pos": Vector3(0.0, 1.7, -9.0), "energy": 1.9, "range": 13.5, "color": Color(1.0, 0.87, 0.71)},
	{"name": "compat_bounce_special", "pos": Vector3(0.0, 8.4, -9.0), "energy": 2.0, "range": 13.5, "color": Color(1.0, 0.88, 0.72)},
]


func _apply_compatibility_lighting() -> void:
	## Web / Compatibility replacement for the baked LightmapGI bounce.
	##
	## The shared helper owns the probe removal, the fill boost and the bounce
	## lights; the museum hands it the per-room bounce positions that were tuned
	## against the Forward+ baseline (the courtyard bounce is museum-specific).
	var stats: Dictionary = CompatWebLightingScript.apply(
		self,
		venue,
		lighting,
		{"bounce_points": COMPAT_BOUNCE_LIGHTS, "fill_groups": ["gate3_fill_light"]}
	)
	if int(stats.get("bounces", 0)) == 0 and int(stats.get("fills_boosted", 0)) == 0:
		return
	print("[Venue] compatibility_lighting fills=%d bounces=%d probes_removed=%d" % [
		int(stats.get("fills_boosted", 0)),
		int(stats.get("bounces", 0)),
		int(stats.get("probes_removed", 0)),
	])


func get_lightmap_info() -> Dictionary:
	return {
		"applied": _lightmap_applied,
		"uv2_meshes": _lightmap_uv_meshes,
		"users": _lightmap_user_count,
		"data_path": LIGHTMAP_DATA_PATH,
	}


func _measure_meshes() -> Dictionary:
	var mesh_instances := 0
	var triangles := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		mesh_instances += 1
		var mesh := mesh_instance.mesh
		for surface_index in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += int((indices.size() if indices.size() > 0 else vertices.size()) / 3)
	return {
		"mesh_instances": mesh_instances,
		"triangles": triangles,
		"collision_shapes": collision_body.get_child_count(),
		"lights": lighting.get_child_count(),
		"lightmap": _lightmap_applied,
		"lightmap_uv_meshes": _lightmap_uv_meshes,
		"lightmap_users": _lightmap_user_count,
		"normalized_names": _normalized_names,
	}


# ---------------------------------------------------------------------------
# Floors and room shells
# ---------------------------------------------------------------------------


func _build_floors() -> void:
	_slab(-7.0, 18.0, 7.0, 26.0, GROUND, 0.3, "stone_floor", true, "floor_foyer")
	_slab(-13.0, -2.0, 13.0, 18.0, GROUND, 0.3, "stone_floor", true, "floor_central")
	_slab(-30.0, 2.0, -13.0, 17.0, GROUND, 0.3, "wood_floor", true, "floor_west")
	_slab(13.0, 2.0, 30.0, 17.0, GROUND, 0.3, "wood_floor", true, "floor_east")
	_slab(-13.0, -16.0, 13.0, -2.0, GROUND, 0.3, "stone_floor_dark", true, "floor_rear")

	# Special exhibition sits directly over the rear hall.
	_slab(-13.0, -16.0, 13.0, -2.0, UPPER, 0.3, "stone_floor_dark", true, "floor_special")
	# U-shaped gallery, deliberately interrupted at the stair mouth.
	_slab(-13.0, -2.0, -9.5, 18.0, UPPER, 0.3, "stone_floor", true, "floor_gallery_w")
	_slab(9.5, -2.0, 13.0, 18.0, UPPER, 0.3, "stone_floor", true, "floor_gallery_e")
	_slab(-9.5, -2.0, 9.5, 2.0, UPPER, 0.3, "stone_floor", true, "floor_gallery_n")

	# Acoustic lining beneath the special exhibition floor in the rear hall.
	kit.box(architecture, "rear_acoustic_ceiling", Vector3(0, 6.26, -9.0), Vector3(25.4, 0.05, 13.4), "ceiling_dark", false)

	# Central floor medallion: two thin discs, no collision so the walking
	# surface stays perfectly flat.
	kit.cylinder(architecture, "medallion_outer", Vector3(0, 0.012, 15.0), 3.0, 0.018, "stone_dark", false, Vector3.ZERO, false, 64)
	kit.cylinder(architecture, "medallion_inner", Vector3(0, 0.025, 15.0), 2.72, 0.018, "stone_floor", false, Vector3.ZERO, false, 64)

	# Brass threshold strips at room changes.
	_threshold_z(18.0, -5.5, 5.5, "threshold_foyer")
	_threshold_x(-13.0, 3.5, 6.5, "threshold_west_n")
	_threshold_x(-13.0, 12.5, 15.5, "threshold_west_s")
	_threshold_x(13.0, 3.5, 6.5, "threshold_east_n")
	_threshold_x(13.0, 12.5, 15.5, "threshold_east_s")
	_threshold_z(-2.0, 5.5, 10.0, "threshold_rear_e")
	_threshold_z(-2.0, -10.0, -5.5, "threshold_rear_w")
	_threshold_z(-2.0, -3.5, 3.5, "threshold_special", UPPER)


func _build_exterior() -> void:
	# A sunlit forecourt gives the south windows their depth and makes the
	# daylight source legible instead of showing an abstract sky void.
	kit.box(architecture, "courtyard_ground", Vector3(0, -0.26, 29.0), Vector3(92.0, 0.4, 23.0), "courtyard", false)
	# 2026-12-20：走出正门=离馆。前庭地面只是视觉面（无碰撞），门前加一块不可见
	# 踏板（顶面 -0.06 与前庭地面一致），保证越线前 1.2 m 仍是实地、不先踩空下坠。
	kit.add_collision_box(Vector3(0.0, -0.21, 27.2), Vector3(8.0, 0.30, 2.4), Vector3.ZERO, "entrance_apron")
	for x in [-42.0, -21.0, 0.0, 21.0, 42.0]:
		kit.box(architecture, "courtyard_paving", Vector3(x, -0.045, 28.6), Vector3(0.08, 0.02, 21.0), "stone_dark", false)
	for z in [19.5, 23.5, 27.5, 31.5]:
		kit.box(architecture, "courtyard_paving_z", Vector3(0, -0.044, z), Vector3(88.0, 0.02, 0.08), "stone_dark", false)
	kit.box(architecture, "courtyard_far_wall", Vector3(0, 1.15, 38.5), Vector3(92.0, 2.5, 0.55), "stone_limestone", false)
	kit.box(architecture, "courtyard_far_cap", Vector3(0, 2.42, 38.5), Vector3(92.2, 0.1, 0.7), "stone_dark", false)
	# 装饰削减（2026-12-17）：室外前庭的 4 棵程序化球形树（每棵 = 1 根圆柱树干
	# + 14 个 8 段球体冠层）和南窗外 6 段纯色绿篱方块全部删除。它们在门厅任何
	# 正常视点都看不全（树在 x=±29 之外，门洞视野只覆盖前庭中部），却是建筑
	# 子树里最显眼的"低模玩具"资产；前庭只保留铺地、铜条与远处围墙，靠太阳
	# 投影和天空建立纵深。相关材质键（foliage/foliage_light/bark）仍留在
	# materials.gd，供其它场馆继续使用。
	# Floor inlays in the foyer guide the eye from the doors to the hall.
	kit.box(architecture, "foyer_inlay_w", Vector3(-4.3, 0.014, 22.0), Vector3(0.13, 0.022, 7.4), "brass_dark", false, Vector3.ZERO, false)
	kit.box(architecture, "foyer_inlay_e", Vector3(4.3, 0.014, 22.0), Vector3(0.13, 0.022, 7.4), "brass_dark", false, Vector3.ZERO, false)
	kit.box(architecture, "foyer_inlay_border_w", Vector3(-6.45, 0.012, 22.0), Vector3(0.45, 0.02, 7.7), "stone_dark", false, Vector3.ZERO, false)
	kit.box(architecture, "foyer_inlay_border_e", Vector3(6.45, 0.012, 22.0), Vector3(0.45, 0.02, 7.7), "stone_dark", false, Vector3.ZERO, false)


func _build_walls() -> void:
	# Foyer -----------------------------------------------------------------
	_wall_z(-7.0, 18.0, 26.0, GROUND, FOYER_CEILING, [], "plaster_warm", WALL_THICKNESS, "wall_foyer_w")
	_wall_z(7.0, 18.0, 26.0, GROUND, FOYER_CEILING, [], "plaster_warm", WALL_THICKNESS, "wall_foyer_e")
	_wall_x(26.0, -7.0, 7.0, GROUND, FOYER_CEILING, [[-2.3, 2.3, 3.9]], "plaster_warm", 0.42, "wall_foyer_s")
	# South wall of the tall central hall, with the foyer portal.
	_wall_x(18.0, -13.0, 13.0, GROUND, CENTRAL_CEILING, [[-5.5, 5.5, 5.8]], "plaster", 0.45, "wall_central_s")

	# Central hall ----------------------------------------------------------
	_wall_z(-13.0, -2.0, 18.0, GROUND, CENTRAL_CEILING, [[3.5, 6.5, 4.6], [12.5, 15.5, 4.6]], "plaster", WALL_THICKNESS, "wall_central_w")
	_wall_z(13.0, -2.0, 18.0, GROUND, CENTRAL_CEILING, [[3.5, 6.5, 4.6], [12.5, 15.5, 4.6]], "plaster", WALL_THICKNESS, "wall_central_e")
	# Rear wall split into the ground door band and the upper special portal.
	_wall_x(-2.0, -13.0, 13.0, GROUND, REAR_CEILING, [[-10.0, -5.5, 4.8], [5.5, 10.0, 4.8]], "plaster_deep", WALL_THICKNESS, "wall_central_n_ground")
	_wall_x(-2.0, -13.0, 13.0, REAR_CEILING, CENTRAL_CEILING, [[-3.5, 3.5, 10.8]], "plaster", WALL_THICKNESS, "wall_central_n_upper")

	# West wing -------------------------------------------------------------
	_wall_z(-30.0, 2.0, 17.0, GROUND, WING_CEILING, [], "plaster_warm", WALL_THICKNESS, "wall_west_outer")
	_wall_x(2.0, -30.0, -13.0, GROUND, WING_CEILING, [], "plaster_warm", WALL_THICKNESS, "wall_west_n")
	_wall_x(17.0, -30.0, -13.0, GROUND, 1.0, [], "plaster_warm", WALL_THICKNESS, "wall_west_s_sill")
	_wall_x(17.0, -30.0, -13.0, 1.0, WING_CEILING,
		[[-27.4, -24.4, 5.0], [-22.4, -19.4, 5.0], [-17.4, -14.4, 5.0]],
		"plaster_warm", WALL_THICKNESS, "wall_west_s")

	# East wing (mirrored) --------------------------------------------------
	_wall_z(30.0, 2.0, 17.0, GROUND, WING_CEILING, [], "plaster_warm", WALL_THICKNESS, "wall_east_outer")
	_wall_x(2.0, 13.0, 30.0, GROUND, WING_CEILING, [], "plaster_warm", WALL_THICKNESS, "wall_east_n")
	_wall_x(17.0, 13.0, 30.0, GROUND, 1.0, [], "plaster_warm", WALL_THICKNESS, "wall_east_s_sill")
	_wall_x(17.0, 13.0, 30.0, 1.0, WING_CEILING,
		[[14.4, 17.4, 5.0], [19.4, 22.4, 5.0], [24.4, 27.4, 5.0]],
		"plaster_warm", WALL_THICKNESS, "wall_east_s")

	# Rear hall and special exhibition share an exterior shell.
	_wall_z(-13.0, -16.0, -2.0, GROUND, CENTRAL_CEILING, [], "plaster_deep", WALL_THICKNESS, "wall_rear_w")
	_wall_z(13.0, -16.0, -2.0, GROUND, CENTRAL_CEILING, [], "plaster_deep", WALL_THICKNESS, "wall_rear_e")
	_wall_x(-16.0, -13.0, 13.0, GROUND, CENTRAL_CEILING, [], "plaster_deep", 0.42, "wall_rear_n")

	# Terrazzo / stone door frames make changes of room legible even in a greybox.
	for z in [3.5, 12.5]:
		_portal_at_x(-13.0, z, z + 3.0, GROUND, 4.6, "west")
		_portal_at_x(13.0, z, z + 3.0, GROUND, 4.6, "east")
	for x in [-10.0, 5.5]:
		_portal_at_z(-2.0, x, x + 4.5, GROUND, 4.8, "rear")
	_portal_at_z(18.0, -5.5, 5.5, GROUND, 5.8, "foyer")
	_portal_at_z(-2.0, -3.5, 3.5, REAR_CEILING, 10.8, "special", true)
	_portal_at_z(26.0, -2.3, 2.3, GROUND, 3.9, "entrance", true)


func _build_ceilings() -> void:
	_ceiling_with_aperture(
		-7.0, 18.0, 7.0, 26.0, FOYER_CEILING,
		-2.2, 20.8, 2.2, 23.8, "foyer", "ceiling"
	)
	_ceiling_with_aperture(
		-13.0, -2.0, 13.0, 18.0, CENTRAL_CEILING,
		-5.0, 3.5, 5.0, 11.5, "central", "ceiling"
	)
	_ceiling_with_aperture(
		-30.0, 2.0, -13.0, 17.0, WING_CEILING,
		-27.4, 6.4, -18.6, 13.6, "west_wing", "ceiling"
	)
	_ceiling_with_aperture(
		13.0, 2.0, 30.0, 17.0, WING_CEILING,
		18.6, 6.4, 27.4, 13.6, "east_wing", "ceiling"
	)
	# Flat special-exhibition ceiling with a recessed light slot.
	_ceiling_block(-13.0, -16.0, 13.0, -2.0, CENTRAL_CEILING, "ceiling", "special_ceiling")
	kit.box(architecture, "special_light_slot", Vector3(0, CENTRAL_CEILING - 0.08, -9.0), Vector3(12.0, 0.05, 0.25), "emissive_soft", false, Vector3.ZERO, false)
	for x in [-8.4, -4.2, 0.0, 4.2, 8.4]:
		kit.box(architecture, "special_slot_rib", Vector3(x, CENTRAL_CEILING - 0.12, -9.0), Vector3(0.06, 0.1, 0.5), "brass_dark", false, Vector3.ZERO, false)

	# Timber beams across the two side wings; they also break up the sun path.
	for z in [3.1, 9.5, 15.9]:
		kit.box(architecture, "west_beam", Vector3(-21.5, WING_CEILING - 0.18, z), Vector3(16.4, 0.34, 0.32), "walnut", false)
		kit.box(architecture, "east_beam", Vector3(21.5, WING_CEILING - 0.18, z), Vector3(16.4, 0.34, 0.32), "walnut", false)
	for z in [4.8, 8.0, 11.2]:
		kit.box(architecture, "central_roof_beam", Vector3(0, CENTRAL_CEILING - 0.28, z), Vector3(26.0, 0.24, 0.22), "walnut", false)

	# Rear hall dark ceiling ribs.
	for z in [-14.0, -11.0, -8.0, -5.0]:
		kit.box(architecture, "rear_ceiling_rib", Vector3(0, 6.18, z), Vector3(25.3, 0.12, 0.18), "black_steel", false)


func _build_windows_and_doors() -> void:
	_add_wing_windows(-27.4, 17.0, "west_window_1", true)
	_add_wing_windows(-22.4, 17.0, "west_window_2", true)
	_add_wing_windows(-17.4, 17.0, "west_window_3", true)
	_add_wing_windows(14.4, 17.0, "east_window_1", false)
	_add_wing_windows(19.4, 17.0, "east_window_2", false)
	_add_wing_windows(24.4, 17.0, "east_window_3", false)
	_add_entrance_doors()


func _build_staircase() -> void:
	var steps: Array[Dictionary] = []
	var nosings: Array[Dictionary] = []
	for index in range(STAIR_STEPS):
		var height := (index + 1) * STAIR_RISER
		var center_z := STAIR_BOTTOM_Z - (index + 0.5) * STAIR_TREAD
		steps.append({
			"position": Vector3(0, height * 0.5, center_z),
			"size": Vector3(STAIR_WIDTH, height, STAIR_TREAD + 0.015),
		})
		nosings.append({
			"position": Vector3(0, height + 0.012, center_z + STAIR_TREAD * 0.5 - 0.035),
			"size": Vector3(STAIR_WIDTH + 0.04, 0.025, 0.07),
		})
	_add_merged_boxes("grand_stair_steps", steps, "limestone_light")
	_add_merged_boxes("grand_stair_nosings", nosings, "brass")

	# Invisible ramp collider, 0.36 m thick, aligned with the visible treads.
	var slope := atan2(STAIR_RISE, STAIR_RUN)
	var slope_normal := Vector3(0.0, cos(slope), sin(slope))
	var midpoint := Vector3(0.0, STAIR_RISE * 0.5, (STAIR_BOTTOM_Z + STAIR_TOP_Z) * 0.5)
	var ramp_length := sqrt(STAIR_RUN * STAIR_RUN + STAIR_RISE * STAIR_RISE)
	kit.add_collision_box(midpoint - slope_normal * 0.2, Vector3(STAIR_WIDTH, 0.4, ramp_length), Vector3(slope, 0, 0), "stair_ramp")
	# Bridge the bottom seam only. A raised collider at the top would catch the
	# capsule before its feet clear the gallery slab; the ramp itself meets the
	# floor top exactly at z = STAIR_TOP_Z instead.
	kit.add_collision_box(Vector3(0, -0.04, STAIR_BOTTOM_Z + 0.12), Vector3(STAIR_WIDTH, 0.08, 0.5), Vector3.ZERO, "stair_bottom")

	# 2026-12-18：楼梯实体侧向碰撞。可见台阶每一级都是落地实体（侧面是一整块
	# 石墙），但原有碰撞只有贴坡度的一块 0.4 m 薄坡板 + 两侧护栏，从大厅地面
	# 横着撞进楼梯侧面会直接穿进楼梯肚子里。这里补一个与可见石材三角体完全
	# 重合的静态凸棱柱（6 个顶点：底边 z=2→12、y=0，顶边 y=6.6@z=2），只当
	# 静止障碍物，行走面仍是上面的坡板。静态凸体只在宽相位参与一次 AABB
	# 相交测试，不增加逐帧脚本或片元开销，对 60fps 没有影响。
	var half_stair := STAIR_WIDTH * 0.5
	var stair_mass := ConvexPolygonShape3D.new()
	stair_mass.points = PackedVector3Array([
		Vector3(-half_stair, 0.0, STAIR_TOP_Z),
		Vector3(half_stair, 0.0, STAIR_TOP_Z),
		Vector3(-half_stair, 0.0, STAIR_BOTTOM_Z),
		Vector3(half_stair, 0.0, STAIR_BOTTOM_Z),
		Vector3(-half_stair, STAIR_RISE, STAIR_TOP_Z),
		Vector3(half_stair, STAIR_RISE, STAIR_TOP_Z),
	])
	var stair_mass_shape := CollisionShape3D.new()
	stair_mass_shape.name = "col_stair_body"
	stair_mass_shape.shape = stair_mass
	collision_body.add_child(stair_mass_shape)
	kit.collision_count += 1

	for side: float in [-1.0, 1.0]:
		var x: float = side * (STAIR_WIDTH * 0.5 + 0.13)
		var base_center := midpoint + slope_normal * 0.58
		kit.box(
			architecture, "stair_parapet",
			Vector3(x, base_center.y, base_center.z),
			Vector3(0.22, 1.16, ramp_length + 0.28),
			"limestone", true, Vector3(slope, 0, 0)
		)
		var handrail_center := midpoint + slope_normal * 1.2
		kit.box(
			architecture, "stair_handrail",
			Vector3(x, handrail_center.y, handrail_center.z),
			Vector3(0.13, 0.07, ramp_length + 0.3),
			"brass_dark", false, Vector3(slope, 0, 0)
		)
		var lower := Vector3(x, 0.58, STAIR_BOTTOM_Z + 0.16)
		var upper := Vector3(x, UPPER + 0.58, STAIR_TOP_Z - 0.16)
		kit.box(architecture, "stair_newel_low", lower, Vector3(0.38, 1.16, 0.38), "stone_dark", false)
		kit.box(architecture, "stair_newel_up", upper, Vector3(0.38, 1.16, 0.38), "stone_dark", false)
		kit.add_collision_box(lower, Vector3(0.38, 1.16, 0.38), Vector3.ZERO, "stair_newel_low")
		kit.add_collision_box(upper, Vector3(0.38, 1.16, 0.38), Vector3.ZERO, "stair_newel_up")
		kit.sphere(architecture, "stair_newel_cap", lower + Vector3(0, 0.64, 0), 0.2, "brass_dark")
		kit.sphere(architecture, "stair_newel_cap", upper + Vector3(0, 0.64, 0), 0.2, "brass_dark")

	# Side stringer face visible from the hall.
	for side: float in [-1.0, 1.0]:
		var x: float = side * (STAIR_WIDTH * 0.5 + 0.3)
		var center := Vector3(x, STAIR_RISE * 0.5 - 0.22, midpoint.z)
		kit.box(architecture, "stair_stringer", center, Vector3(0.28, 0.36, ramp_length), "limestone", false, Vector3(slope, 0, 0))

	# Wall-mounted sconces reinforce the ascent without putting props in the
	# accessible stair width. Only the pier between the two east/west doorways
	# (z=8.1) carries a pair; the old z=4.2 pair sat inside the door opening
	# (3.5–6.5) so it floated in mid-air and was deleted.
	for wall_x in [-12.82, 12.82]:
		_add_sconce(Vector3(wall_x, 3.1, 8.1), 90.0 if wall_x < 0.0 else -90.0)


func _build_gallery_rails() -> void:
	# The long east/west guards start at the stair mouth, not at the north wall.
	_add_parapet(Vector3(-9.5, UPPER + 0.54, 10.0), Vector3(0.22, 1.08, 16.0), true, "gallery_guard_w")
	_add_parapet(Vector3(9.5, UPPER + 0.54, 10.0), Vector3(0.22, 1.08, 16.0), true, "gallery_guard_e")
	_add_parapet(Vector3(-6.0, UPPER + 0.54, 2.0), Vector3(7.0, 1.08, 0.22), true, "gallery_guard_n_w")
	_add_parapet(Vector3(6.0, UPPER + 0.54, 2.0), Vector3(7.0, 1.08, 0.22), true, "gallery_guard_n_e")
	for point in [Vector3(-9.5, UPPER, 2.0), Vector3(9.5, UPPER, 2.0), Vector3(-2.5, UPPER, 2.0), Vector3(2.5, UPPER, 2.0)]:
		_add_newel(point)
	# Slender gallery fascia makes the slab read as a structure from below.
	kit.box(architecture, "gallery_fascia_w", Vector3(-9.51, UPPER - 0.23, 10.0), Vector3(0.12, 0.38, 16.0), "walnut", false)
	kit.box(architecture, "gallery_fascia_e", Vector3(9.51, UPPER - 0.23, 10.0), Vector3(0.12, 0.38, 16.0), "walnut", false)
	kit.box(architecture, "gallery_fascia_n_w", Vector3(-6.0, UPPER - 0.23, 1.99), Vector3(7.0, 0.38, 0.12), "walnut", false)
	kit.box(architecture, "gallery_fascia_n_e", Vector3(6.0, UPPER - 0.23, 1.99), Vector3(7.0, 0.38, 0.12), "walnut", false)
	# Floor nosing strips along the void.
	kit.box(architecture, "gallery_edge_brass_w", Vector3(-9.56, UPPER + 0.012, 10.0), Vector3(0.1, 0.024, 16.0), "brass_dark", false)
	kit.box(architecture, "gallery_edge_brass_e", Vector3(9.56, UPPER + 0.012, 10.0), Vector3(0.1, 0.024, 16.0), "brass_dark", false)
	# A dark wool runner gives the upper walkway a human scale and a direction.
	for x in [-11.25, 11.25]:
		kit.box(architecture, "gallery_runner", Vector3(x, UPPER + 0.008, 8.8), Vector3(1.72, 0.016, 15.0), "runner", false)
		kit.box(architecture, "gallery_runner_edge_w", Vector3(x - 0.9, UPPER + 0.012, 8.8), Vector3(0.035, 0.012, 15.0), "brass_dark", false)
		kit.box(architecture, "gallery_runner_edge_e", Vector3(x + 0.9, UPPER + 0.012, 8.8), Vector3(0.035, 0.012, 15.0), "brass_dark", false)
	# Gate 11: swap the four straight balcony guards for the authored stone
	# balustrade. The stair flights keep their procedural parapet (see the
	# comment inside the helper).
	_replace_gallery_guards_with_hero_rail()


func _replace_gallery_guards_with_hero_rail() -> void:
	## Gate 11 hero replacement for the second-floor gallery guards.
	##
	## `railing_stone_01` is a level 2.24 m module whose pivot sits on the floor
	## at the segment start, with +X = run. Each straight guard is split into
	## ~2.2 m segments, yawed along the run and stretched on X only, so the
	## carved newels of consecutive modules still line up with the handrail.
	##
	## The ceremonial stair flights (~33 deg) are deliberately NOT replaced: the
	## module is horizontal, so a sloped run would tilt its upright newels and
	## detach the plinth from the tread line. Their procedural stair_parapet,
	## handrail and corner newels stay.
	##
	## Only the legacy mesh is hidden (nodes are never deleted) and only after
	## every segment of every run spawned; any failure rolls the whole set back
	## to the procedural guard. Collision, anchors and the lightmap user paths
	## are untouched.
	if not AssetLibraryScript.has_asset(HERO_RAILING_ASSET):
		push_warning("[Museum] hero railing %s unavailable; keeping procedural gallery guards" % HERO_RAILING_ASSET)
		return
	# start -> end on the gallery floor top (UPPER). The east/west guards start
	# at the stair mouth (STAIR_TOP_Z) and run to the north wall.
	var runs := [
		{"tag": "gallery_guard_w", "start": Vector3(-9.5, UPPER, STAIR_TOP_Z), "end": Vector3(-9.5, UPPER, 18.0)},
		{"tag": "gallery_guard_e", "start": Vector3(9.5, UPPER, STAIR_TOP_Z), "end": Vector3(9.5, UPPER, 18.0)},
		{"tag": "gallery_guard_n_w", "start": Vector3(-9.5, UPPER, STAIR_TOP_Z), "end": Vector3(-2.5, UPPER, STAIR_TOP_Z)},
		{"tag": "gallery_guard_n_e", "start": Vector3(2.5, UPPER, STAIR_TOP_Z), "end": Vector3(9.5, UPPER, STAIR_TOP_Z)},
	]
	var spawned: Array[Node3D] = []
	var hidden_tags: Array = []
	for run in runs:
		var tag := String(run["tag"])
		var start: Vector3 = run["start"]
		var end: Vector3 = run["end"]
		var delta := end - start
		var length := delta.length()
		if length < 0.05:
			continue
		var direction := delta / length
		var segments := maxi(1, int(round(length / 2.2)))
		var spacing := length / float(segments)
		# +0.02 m of overlap keeps neighbouring newels touching instead of
		# leaving a hairline gap (same trick as campus_venue.gd).
		var segment_scale := (spacing + 0.02) / HERO_RAILING_SEGMENT_M
		var yaw_degrees := rad_to_deg(atan2(-direction.z, direction.x))
		for index in range(segments):
			var point := start + direction * (spacing * float(index))
			var rail := _spawn_hero_asset(HERO_RAILING_ASSET, point, yaw_degrees)
			if rail == null:
				# All-or-nothing: a partial run would leave holes in the guard.
				for done in spawned:
					done.visible = false
				push_warning("[Museum] hero railing spawn failed; keeping procedural gallery guards")
				return
			# Scale on the node itself (local X = run). _spawn_hero_asset applies
			# its scale argument in world axes, which would stretch the rail's
			# depth instead of its run on the north-south guards.
			rail.scale = Vector3(segment_scale, 1.0, 1.0)
			rail.name = "hero_gallery_rail_%s_%d" % [tag, index]
			_lock_gallery_rail_lod0(rail)
			spawned.append(rail)
		hidden_tags.append(tag)
	_hide_legacy_meshes(hidden_tags)
	print("[Museum] gallery_rail_hero runs=%d segments=%d hidden=%s" % [
		hidden_tags.size(), spawned.size(), ", ".join(PackedStringArray(hidden_tags))
	])


func _lock_gallery_rail_lod0(root: Node3D) -> void:
	## 石栏杆锁定 LOD0（2026-12-18）：Web 下资源库把 LOD 阈值压到 4 m / 11 m，
	## 走过阈值时雕花宝瓶（LOD0 1096 面）瞬间换成 396 / 114 面的白疙瘩，在地面
	## 仰视与回廊上走近走远来回切换，看着就是"远看一个样、近看一个样、闪来闪去"。
	## 全馆 4 段共 20 节 ×1096 面 ≈ 2.2 万面，锁 LOD0 的代价可忽略；LOD1/2 隐藏。
	for raw in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := raw as MeshInstance3D
		if mesh_instance == null:
			continue
		var group_name := ""
		var parent := mesh_instance.get_parent()
		while parent != null and parent != root:
			var name_text := String(parent.name)
			if name_text == "LOD0" or name_text == "LOD1" or name_text == "LOD2":
				group_name = name_text
				break
			parent = parent.get_parent()
		match group_name:
			"LOD0":
				mesh_instance.visibility_range_begin = 0.0
				mesh_instance.visibility_range_end = 0.0
				mesh_instance.visibility_range_end_margin = 0.0
				mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			"LOD1", "LOD2":
				mesh_instance.visible = false


func _build_architectural_trim() -> void:
	# Skirtings and chair rails use the same opening lists as the walls, so
	# the trim stops cleanly at every doorway.
	_wall_z(-7.0, 18.0, 26.0, GROUND, 0.24, [], "stone_dark", 0.38, "skirt_foyer_w", false)
	_wall_z(7.0, 18.0, 26.0, GROUND, 0.24, [], "stone_dark", 0.38, "skirt_foyer_e", false)
	_wall_x(26.0, -7.0, 7.0, GROUND, 0.24, [[-2.3, 2.3, 3.9]], "stone_dark", 0.46, "skirt_foyer_s", false)
	_wall_z(-13.0, -2.0, 18.0, GROUND, 0.24, [[3.5, 6.5, 4.6], [12.5, 15.5, 4.6]], "stone_dark", 0.38, "skirt_central_w", false)
	_wall_z(13.0, -2.0, 18.0, GROUND, 0.24, [[3.5, 6.5, 4.6], [12.5, 15.5, 4.6]], "stone_dark", 0.38, "skirt_central_e", false)
	_wall_x(18.0, -13.0, 13.0, GROUND, 0.24, [[-5.5, 5.5, 5.8]], "stone_dark", 0.49, "skirt_central_s", false)
	_wall_z(-30.0, 2.004, 16.996, GROUND, 0.24, [], "walnut", 0.38, "skirt_west_outer", false)
	_wall_z(30.0, 2.004, 16.996, GROUND, 0.24, [], "walnut", 0.38, "skirt_east_outer", false)
	_wall_x(2.0, -30.0, -13.0, GROUND, 0.24, [], "walnut", 0.38, "skirt_west_n", false)
	_wall_x(2.0, 13.0, 30.0, GROUND, 0.24, [], "walnut", 0.38, "skirt_east_n", false)
	_wall_x(-16.0, -13.0, 13.0, GROUND, 0.24, [], "stone_dark", 0.46, "skirt_rear_n", false)
	_wall_z(-13.0, -16.0, -2.0, GROUND, 0.24, [], "stone_dark", 0.38, "skirt_rear_w", false)
	_wall_z(13.0, -16.0, -2.0, GROUND, 0.24, [], "stone_dark", 0.38, "skirt_rear_e", false)

	# Foyer chair rail and panel moulding around the principal wall anchor.
	for y in [1.05, 1.16]:
		_wall_z(-7.0, 18.0, 26.0, y, y + 0.06, [], "walnut_light", 0.39, "foyer_rail", false)
	_wall_x(18.0, -13.0, 13.0, 1.05, 1.11, [[-5.5, 5.5, 5.8]], "walnut_light", 0.48, "foyer_chair", false)

	# Crown/cornice bands. They sit just below the ceiling and are decorative.
	# Per-side thickness args must match the bounding walls: s=z1 wall, n=z0
	# wall, w=x0 wall, e=x1 wall. Defaults are the 0.36 standard walls.
	_crown_box(-7.0, 18.0, 7.0, 26.0, FOYER_CEILING, "foyer_crown", 0.42, 0.45)  # s=wall_foyer_s, n=wall_central_s
	_crown_box(-13.0, -2.0, 13.0, 18.0, CENTRAL_CEILING, "central_crown", 0.45)  # s=wall_central_s
	_crown_box(-30.0, 2.0, -13.0, 17.0, WING_CEILING, "west_crown")
	_crown_box(13.0, 2.0, 30.0, 17.0, WING_CEILING, "east_crown")
	_crown_box(-13.0, -16.0, 13.0, -2.0, REAR_CEILING, "rear_crown", WALL_THICKNESS, 0.42)  # n=wall_rear_n
	_crown_box(-13.0, -16.0, 13.0, -2.0, CENTRAL_CEILING, "special_crown", WALL_THICKNESS, 0.42)  # n=wall_rear_n

	# Engaged pilasters give the greybox a museum rhythm without adding
	# freestanding columns to the main circulation route.
	for z in [0.6, 9.2, 17.1]:
		for side: float in [-1.0, 1.0]:
			var x: float = side * 12.78
			kit.box(architecture, "pilaster_shaft", Vector3(x, 3.1, z), Vector3(0.3, 6.2, 0.72), "limestone", false)
			kit.box(architecture, "pilaster_base", Vector3(x, 0.18, z), Vector3(0.42, 0.36, 0.92), "stone_dark", false)
			kit.box(architecture, "pilaster_cap", Vector3(x, 6.18, z), Vector3(0.42, 0.28, 0.96), "limestone_light", false)
	# Only two pilasters on the wing end walls leave the room-name field legible.
	for z in [3.8, 15.2]:
		for x in [-29.78, 29.78]:
			kit.box(architecture, "wing_pilaster", Vector3(x, 3.1, z), Vector3(0.26, 6.2, 0.62), "limestone", false)
			kit.box(architecture, "wing_pilaster_base", Vector3(x, 0.18, z), Vector3(0.38, 0.36, 0.82), "stone_dark", false)
			kit.box(architecture, "wing_pilaster_cap", Vector3(x, 6.18, z), Vector3(0.38, 0.28, 0.86), "limestone_light", false)

	# Dark fabric lining for the special exhibition interior.
	_add_special_lining()
	# Horizontal brass reveal around the central gallery.
	for side in [-1.0, 1.0]:
		kit.box(architecture, "gallery_reveal", Vector3(side * 12.78, 7.1, 8.0), Vector3(0.12, 0.06, 19.5), "brass_dark", false)
		kit.box(architecture, "gallery_reveal_high", Vector3(side * 12.78, 12.7, 8.0), Vector3(0.12, 0.06, 19.5), "brass_dark", false)

	# Wing-end focal walls. These are architectural reliefs, not artworks and
	# not anchors: a large blank field, brass reveals and the room name.
	_add_wing_end_panel(-29.8, 9.2, true)
	_add_wing_end_panel(29.8, 9.2, false)
	# Foyer sconces wash the entrance walls. Flush on the wall face (x=±6.82)
	# and aimed into the room (yaw ±90), flanking the preface wall.
	for x in [-6.82, 6.82]:
		for z in [20.4, 23.7]:
			_add_sconce(Vector3(x, 2.65, z), 90.0 if x < 0.0 else -90.0)
	# Gallery sconces define the long museum corridor and give the balcony
	# a second layer of scale beyond the guard rail.
	for x in [-12.82, 12.82]:
		for z in [4.2, 10.4, 16.3]:
			_add_sconce_shell(Vector3(x, 8.35, z), 90.0 if x < 0 else -90.0)
	_add_omni("gallery_corridor_light_w", Vector3(-11.5, 9.7, 12.0), 0.65, 7.0, WARM_SOFT)
	_add_omni("gallery_corridor_light_e", Vector3(11.5, 9.7, 12.0), 0.65, 7.0, WARM_SOFT)
	# A small luminous pendant inside the special hall makes the upper portal
	# read as an invitation from the central hall below. Rod length reaches the
	# disc top (10.99) so the shade no longer floats below a stub rod.
	kit.cylinder(architecture, "special_portal_pendant_rod", Vector3(0, 12.105, -3.6), 0.014, 2.21, "brass_dark", false)
	kit.cylinder(architecture, "special_portal_pendant_disc", Vector3(0, 10.95, -3.6), 0.42, 0.08, "brass", false)
	for offset in [Vector3(-0.24, 0, 0), Vector3(0.24, 0, 0)]:
		kit.sphere(architecture, "special_portal_bulb", Vector3(0, 10.82, -3.6) + offset, 0.1, "emissive_warm")


func _build_furniture() -> void:
	# 展厅装饰削减：厅内不再摆放坐具、桌椅组或园林小品。六个厅全部是"可摆放
	# 展品的展厅"，家具会与展台争夺动线与视线，因此本函数现在只剩导视骨架和
	# 灯具；真正的椅子要等策展方按动线自行安排。
	# Web 验收：门厅信息台整组删除。桌面版它在屏幕左侧形成一块浅色台面，
	# 观众反馈"多余结构"；展品台座优先，服务台不参与策展叙事。
	# (原 info_desk_body / info_desk_top / info_desk_plinth 三块)
	# Gate 8: the "问询 / INFORMATION" text and its board are deleted. The empty
	# "Sign" group skeleton stays because museum.lmbake bakes both the kit name
	# serials and the RoomSigns child order: the identity plate's baked node path
	# is RoomSigns/Node3D/..., which only stays stable while this first "Sign"
	# group exists. Only the visible children (3 boards + the label) are freed.
	var info_plate := _sign_plate(Vector3(-4.2, 0.78, 21.63), 0.0, 1.4, 0.3, "", "", 20, 0.0028, false)
	for info_child in info_plate.get_children():
		info_child.free()

	# 已删：bench_central / bench_west / bench_east / bench_rear 四张长凳，含
	# Gate 9 的 bench_walnut_01 hero 长凳，以及它们的座板/皮垫/支脚碰撞盒。

	# 2026-12-20 资产优化：门厅点睛三件（Poly Haven CC0 真实扫描）——东侧
	# 墙边落地老爷钟、入口内两侧各一盆真实盆栽。避开中轴动线与门洞
	# （z=26 墙洞 x ±2.3），位置已登记 floor_obstacles。
	_spawn_hero_asset("clock_grandfather_01", Vector3(6.4, 0.0, 19.6), -90.0)
	_spawn_hero_asset("potted_plant_a_01", Vector3(-5.9, 0.0, 24.4), 12.0)
	_spawn_hero_asset("potted_plant_b_01", Vector3(5.9, 0.0, 24.4), -24.0)

	# Chandeliers and pendant fixtures.
	_add_central_chandelier()
	_add_foyer_pendant()
	# 2026-12-18：东西两翼的吊灯（wing_pendant 程序化底灯 + hero pendant_museum_01）
	# 按要求整组删除。翼厅已有天窗、木梁与补光，那两盏小吊灯在天花下只是一团
	# 暗色剪影，删掉后 `_add_wing_pendant` 也一并移除。后厅线性灯保留 1 道。
	_add_rear_linear_light(-8.0)
	_add_special_track()


# ---------------------------------------------------------------------------
# Placeholder exhibit units
# ---------------------------------------------------------------------------


func _build_placeholders() -> void:
	var index := 0
	for marker in anchors:
		index += 1
		var spec: Dictionary = _anchor_specs.get(String(marker.name), {})
		if spec.is_empty():
			continue
		var kind := String(spec.get("kind", "plinth"))
		var group := Node3D.new()
		group.name = "Exhibit_" + String(marker.name)
		# Keep the greybox out of any future static batch: StaticBatcher honours
		# this meta on the node and on every ancestor, so hide_all_placeholders()
		# can always take the whole display out of the frame in bundle mode.
		group.set_meta("gate9_keep_separate", true)
		group.position = marker.position
		group.rotation.y = marker.rotation.y
		placeholders.add_child(group)
		match kind:
			"wall":
				_build_wall_placeholder(group, spec, index)
			"plinth":
				_build_plinth_placeholder(group, spec, index)
			"vitrine":
				_build_vitrine_placeholder(group, spec, index)
			"floor":
				_build_floor_placeholder(group, spec, index)
			_:
				_build_plinth_placeholder(group, spec, index)


func _build_wall_placeholder(group: Node3D, spec: Dictionary, index: int) -> void:
	var accent := _placeholder_accent(index)
	kit.box(group, "placeholder_frame", Vector3(0, 2.18, -0.14), Vector3(2.9, 1.96, 0.1), "walnut", false)
	kit.box(group, "placeholder_inner_frame", Vector3(0, 2.18, -0.195), Vector3(2.62, 1.68, 0.025), "brass_dark", false)
	kit.box(group, "placeholder_canvas", Vector3(0, 2.18, -0.215), Vector3(2.42, 1.48, 0.02), accent, false)
	kit.label(
		group, "placeholder_canvas_label", "占位展品\nNO ARTWORK LOADED",
		FONT, Vector3(0, 2.18, -0.23), 180.0, 46, 0.00225,
		Color(0.965, 0.93, 0.86, 0.95), Color(0.05, 0.04, 0.03, 0.9), 12
	)
	kit.box(group, "placeholder_plaque", Vector3(0, 1.12, -0.18), Vector3(0.96, 0.33, 0.035), "brass", false)
	kit.label(
		group, "placeholder_plaque_text", "%02d · %s" % [index, String(spec.get("id", ""))],
		FONT, Vector3(0, 1.12, -0.205), 180.0, 22, 0.0015,
		Color(0.12, 0.09, 0.055), Color(0.72, 0.62, 0.45, 0.4), 2
	)
	# A small picture light bar; the actual spot is added in _build_lighting.
	kit.box(group, "picture_light_bar", Vector3(0, 3.35, -0.39), Vector3(1.42, 0.08, 0.18), "brass_dark", false)
	kit.box(group, "picture_light_glow", Vector3(0, 3.29, -0.39), Vector3(1.2, 0.02, 0.12), "emissive_soft", false, Vector3.ZERO, false)


func _build_plinth_placeholder(group: Node3D, spec: Dictionary, index: int) -> void:
	var accent := _placeholder_accent(index)
	kit.box(group, "plinth_body", Vector3(0, 0.52, 0), Vector3(1.25, 1.04, 1.25), "plinth_white", false)
	kit.box(group, "plinth_foot", Vector3(0, 0.06, 0), Vector3(1.38, 0.12, 1.38), "stone_dark", false)
	kit.box(group, "plinth_cap", Vector3(0, 1.06, 0), Vector3(1.34, 0.06, 1.34), "limestone_light", false)
	_exhibit_placeholder_collision(group, Vector3(0, 0.59, 0), Vector3(1.4, 1.18, 1.4))
	kit.box(group, "placeholder_object", Vector3(0, 1.43, 0), Vector3(0.56, 0.68, 0.46), accent, false, Vector3(0, 0.32, 0))
	kit.box(group, "placeholder_object_neck", Vector3(0.02, 1.83, 0.02), Vector3(0.24, 0.2, 0.22), "brass_dark", false)
	kit.box(group, "placeholder_plaque", Vector3(0, 0.72, -0.646), Vector3(0.92, 0.28, 0.025), "brass", false)
	kit.label(
		group, "placeholder_plaque_text", "%02d · %s" % [index, String(spec.get("id", ""))],
		FONT, Vector3(0, 0.72, -0.668), 180.0, 22, 0.00135,
		Color(0.12, 0.09, 0.055), Color(0.72, 0.62, 0.45, 0.4), 2
	)
	kit.label(
		group, "placeholder_marker", "未绑定展品", FONT,
		Vector3(0, 2.18, 0), 0.0, 30, 0.0019,
		Color(0.15, 0.12, 0.08, 0.85), Color(0.95, 0.9, 0.8, 0.2), 2,
		HORIZONTAL_ALIGNMENT_CENTER
	)


func _build_vitrine_placeholder(group: Node3D, spec: Dictionary, index: int) -> void:
	var accent := _placeholder_accent(index)
	kit.box(group, "vitrine_base", Vector3(0, 0.45, 0), Vector3(1.42, 0.9, 1.42), "walnut", false)
	kit.box(group, "vitrine_base_top", Vector3(0, 0.92, 0), Vector3(1.5, 0.08, 1.5), "stone_dark", false)
	kit.box(group, "vitrine_object", Vector3(0, 1.32, 0), Vector3(0.38, 0.66, 0.3), accent, false, Vector3(0, 0.12, 0))
	kit.cylinder(group, "vitrine_object_foot", Vector3(0, 1.04, 0), 0.22, 0.08, "brass_dark", false)
	var glass := kit.box(group, "vitrine_glass", Vector3(0, 1.68, 0), Vector3(1.34, 1.4, 1.34), "glass", false, Vector3.ZERO, false)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Four bronze posts on the glass corners.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(group, "vitrine_post", Vector3(sx * 0.67, 1.68, sz * 0.67), Vector3(0.035, 1.42, 0.035), "brass_dark", false)
	_exhibit_placeholder_collision(group, Vector3(0, 1.05, 0), Vector3(1.55, 2.2, 1.55))
	kit.box(group, "vitrine_plaque", Vector3(0, 0.48, -0.722), Vector3(0.94, 0.28, 0.025), "brass", false)
	kit.label(
		group, "vitrine_plaque_text", "%02d · %s" % [index, String(spec.get("id", ""))],
		FONT, Vector3(0, 0.48, -0.744), 180.0, 22, 0.00135,
		Color(0.12, 0.09, 0.055), Color(0.72, 0.62, 0.45, 0.4), 2
	)
	# Gate 11: swap the greybox cabinet for the authored glass vitrine.
	_replace_vitrine_with_hero(group)


func _replace_vitrine_with_hero(group: Node3D) -> void:
	## Gate 11 hero replacement for the exhibit vitrines (west_vitrine_01,
	## rear_vitrine_01). The authored case is `vitrine_glass_01`
	## (0.97 x 1.911 x 0.57 m, pivot = floor centre), so it is anchored on the
	## placeholder group's floor position/yaw and stretched on X only to keep the
	## old ~1.42 m frontage. It is a child of the placeholder group, so bundle
	## mode still hides it via hide_all_placeholders() together with the greybox.
	## Only the old cabinet shell is hidden (nodes are kept for path stability);
	## the stand-in exhibit block + foot, the anchor and the group collision stay.
	var legacy: Array[Node3D] = []
	for raw in group.find_children("*", "", true, false):
		if raw is Node3D:
			var node_name := String(raw.name)
			for prefix in ["vitrine_base", "vitrine_glass", "vitrine_post", "vitrine_plaque"]:
				if node_name.begins_with(prefix):
					legacy.append(raw as Node3D)
					break
	var hero := _spawn_hero_asset(
		HERO_VITRINE_ASSET,
		group.global_position,
		rad_to_deg(group.global_rotation.y),
		Vector3.ONE,
		group
	)
	if hero == null:
		return
	hero.name = "hero_vitrine_glass"
	# Local X is the authored long axis; the node scale keeps its orientation
	# relative to the placeholder group (the helper's scale argument is applied
	# in world axes and would stretch the wrong side on rotated anchors).
	hero.scale = Vector3(HERO_VITRINE_X_SCALE, 1.0, 1.0)
	for old in legacy:
		old.visible = false
	print("[Museum] vitrine_hero anchor=%s legacy_hidden=%d scale=%s" % [
		String(group.name), legacy.size(), str(hero.scale)
	])


func _build_floor_placeholder(group: Node3D, spec: Dictionary, index: int) -> void:
	var accent := _placeholder_accent(index)
	kit.box(group, "floor_plinth", Vector3(0, 0.14, 0), Vector3(1.75, 0.28, 1.75), "stone_dark", false)
	kit.box(group, "floor_plinth_top", Vector3(0, 0.3, 0), Vector3(1.56, 0.025, 1.56), "brass_dark", false)
	kit.cylinder(group, "floor_piece_1", Vector3(-0.16, 0.78, 0.04), 0.22, 0.9, accent, false)
	kit.box(group, "floor_piece_2", Vector3(0.22, 1.2, -0.05), Vector3(0.5, 0.62, 0.38), "plinth_white", false, Vector3(0, 0.3, 0))
	kit.sphere(group, "floor_piece_3", Vector3(0.18, 1.6, -0.02), 0.2, "brass_dark")
	_exhibit_placeholder_collision(group, Vector3(0, 0.75, 0), Vector3(1.7, 1.5, 1.7))
	kit.box(group, "floor_plaque", Vector3(0, 0.18, -0.881), Vector3(0.96, 0.24, 0.02), "brass", false)
	kit.label(
		group, "floor_plaque_text", "%02d · %s" % [index, String(spec.get("id", ""))],
		FONT, Vector3(0, 0.18, -0.899), 180.0, 20, 0.00125,
		Color(0.12, 0.09, 0.055), Color(0.72, 0.62, 0.45, 0.4), 2
	)


func _placeholder_accent(index: int) -> String:
	var palette := ["accent_teal", "accent_rust", "accent_ochre", "accent_slate"]
	return palette[index % palette.size()]


func _placeholder_collision(group: Node3D, local_position: Vector3, size: Vector3) -> CollisionShape3D:
	var world_position := group.global_transform * local_position
	return kit.add_collision_box(world_position, size, Vector3(0, group.global_rotation.y, 0), "placeholder")


func _exhibit_placeholder_collision(group: Node3D, local_position: Vector3, size: Vector3) -> void:
	## Same as _placeholder_collision, but tracked so hide_all_placeholders()
	## can free the box when a real exhibition replaces the greybox. Plinths,
	## vitrines and other permanent architecture must NOT use this variant.
	var collider := _placeholder_collision(group, local_position, size)
	_exhibit_placeholder_collisions.append(collider)


# ---------------------------------------------------------------------------
# Lighting
# ---------------------------------------------------------------------------


func _build_lighting() -> void:
	# Room fill. All fill lights are shadowless; the sun and two key spots
	# carry real shadows, which keeps the light budget predictable.
	_add_omni("foyer_fill", Vector3(0, 4.4, 22.0), 2.4, 10.0, WARM)
	_add_omni("foyer_desk_fill", Vector3(-4.2, 3.8, 21.2), 0.8, 5.5, WARM_SOFT)

	_add_omni("central_chandelier", Vector3(0, 8.8, 8.0), 4.5, 19.0, WARM)
	_add_omni("central_south_fill", Vector3(0, 4.2, 14.0), 1.4, 12.0, WARM_SOFT)
	_add_omni("central_north_fill", Vector3(0, 3.4, 1.0), 1.2, 10.0, WARM_SOFT)
	_add_omni("gallery_west_fill", Vector3(-11.2, 10.3, 7.0), 2.0, 11.0, WARM_SOFT)
	_add_omni("gallery_east_fill", Vector3(11.2, 10.3, 7.0), 2.0, 11.0, WARM_SOFT)
	_add_omni("gallery_north_fill", Vector3(0, 9.2, -0.4), 1.4, 8.0, WARM_SOFT)

	for x in [-26.0, -21.0, -16.0]:
		_add_omni("west_wing_fill", Vector3(x, 4.5, 9.0), 3.0, 8.2, WARM_SOFT)
	for x in [16.0, 21.0, 26.0]:
		_add_omni("east_wing_fill", Vector3(x, 4.5, 9.0), 3.0, 8.2, WARM_SOFT)
	_add_omni("west_end_wash", Vector3(-28.2, 4.2, 9.0), 1.8, 6.5, WARM_SOFT)
	_add_omni("east_end_wash", Vector3(28.2, 4.2, 9.0), 1.8, 6.5, WARM_SOFT)
	for z in [-13.0, -8.0, -3.0]:
		_add_omni("rear_fill", Vector3(0, 4.9, z), 2.0, 8.0, WARM)
	_add_omni("special_fill_west", Vector3(-7.5, 10.4, -9.0), 3.8, 12.0, WARM)
	_add_omni("special_fill_east", Vector3(7.5, 10.4, -9.0), 3.8, 12.0, WARM)
	_add_omni("special_fill_south", Vector3(0, 10.2, -4.0), 2.0, 8.0, WARM_SOFT)
	_add_omni("special_portal_fill", Vector3(0, 9.4, -3.3), 1.8, 6.0, WARM_SOFT)
	_add_omni("special_entry_fill", Vector3(0, 8.0, -5.0), 1.6, 7.0, WARM)

	# Gate 9 hero fills: the authored pendants and vitrines are dynamic meshes and
	# do not receive the baked LightmapGI, so three shadowless low-energy fills
	# keep them from reading black in the shaded parts of the rooms.
	_add_omni("hero_fill_central", Vector3(0, 11.2, 8.0), 0.55, 5.0, WARM_SOFT)
	_add_omni("hero_fill_wing_w", Vector3(-21.0, 5.2, 9.0), 0.8, 9.0, WARM_SOFT)
	_add_omni("hero_fill_wing_e", Vector3(21.0, 5.2, 9.0), 0.8, 9.0, WARM_SOFT)

	# Key shadows: one central art spot and one special-exhibition spot.
	_add_spot(
		"key_spot_central", Vector3(4.5, 10.4, 4.8), Vector3(4.5, 2.0, -1.4),
		3.4, 7.0, 30.0, WARM_SOFT, true
	)
	_add_spot(
		"key_spot_special", Vector3(0, 12.2, -8.6), Vector3(0, 8.0, -15.2),
		3.2, 8.5, 32.0, WARM, true
	)

	# Every anchor gets a dedicated, shadowless accent light. Placeholder
	# units are therefore legible without creating a forest of shadow maps.
	for marker in anchors:
		var spec: Dictionary = _anchor_specs.get(String(marker.name), {})
		if spec.is_empty():
			continue
		var kind := String(spec.get("kind", "plinth"))
		var forward := -marker.global_transform.basis.z
		var floor_y := marker.position.y
		var room_id := String(spec.get("room", ""))
		var ceiling := 6.3
		if room_id in ["central_hall", "upper_gallery"]:
			ceiling = CENTRAL_CEILING if marker.position.z < 18.0 and marker.position.z > -2.0 else WING_CEILING
		elif room_id == "entrance_foyer":
			ceiling = FOYER_CEILING
		elif room_id in ["west_wing", "east_wing"]:
			ceiling = WING_CEILING
		elif room_id == "special_exhibition":
			ceiling = CENTRAL_CEILING
		if kind == "wall":
			var target := marker.position + Vector3.UP * 2.2 + forward * 0.16
			var light_position := marker.position + forward * 2.4 + Vector3.UP * minf(4.7, ceiling - floor_y - 0.45)
			_add_spot("anchor_spot", light_position, target, 2.5, 7.2, 27.0, WARM_SOFT, false)
		else:
			var target := marker.position + Vector3.UP * 1.25
			var light_position := marker.position + forward * 1.35 + Vector3.UP * minf(4.2, ceiling - floor_y - 0.5)
			_add_spot("anchor_spot", light_position, target, 2.3, 6.8, 30.0, WARM, false)


func _build_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.name = "CentralHallReflection"
	probe.position = Vector3(0, 6.2, 8.0)
	probe.size = Vector3(25.5, 12.5, 19.5)
	probe.box_projection = true
	probe.interior = true
	probe.max_distance = 50.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lighting.add_child(probe)


func _add_omni(node_name: String, position: Vector3, energy: float, range_m: float, color: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = position
	light.light_color = color
	light.light_energy = energy * 0.62
	light.omni_range = range_m
	light.omni_attenuation = 1.15
	light.shadow_enabled = false
	light.light_specular = 0.18
	lighting.add_child(light)
	light.add_to_group("gate3_fill_light")
	light.add_to_group("gate3_baked_light")
	light.set_meta("gate3_default_shadow", false)
	light.set_meta("gate3_essential", node_name in [
		"foyer_fill", "central_chandelier", "gallery_west_fill", "gallery_east_fill",
		"special_fill_west", "special_fill_east",
	])
	return light


func _add_spot(
	node_name: String, position: Vector3, target: Vector3, energy: float,
	range_m: float, angle_degrees: float, color: Color, shadow: bool
) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = node_name
	light.light_color = color
	light.light_energy = energy * (0.9 if node_name.begins_with("anchor_spot") else 0.7)
	light.spot_range = range_m
	light.spot_angle = angle_degrees
	light.spot_angle_attenuation = 1.4
	light.spot_attenuation = 1.1
	light.shadow_enabled = shadow
	light.light_specular = 0.5
	lighting.add_child(light)
	if node_name.begins_with("anchor_spot"):
		light.add_to_group("gate3_accent_light")
	else:
		light.add_to_group("gate3_key_light")
		light.add_to_group("gate3_baked_light")
	light.set_meta("gate3_default_shadow", shadow)
	light.global_position = position
	light.look_at(target, Vector3.UP)
	return light


func _add_sconce(position: Vector3, yaw_degrees: float) -> void:
	# The fixture itself is emissive. Do not add an extra omni per sconce in
	# Gate 3; the HDRI/room lights carry the wall wash and this removes 14
	# dynamic lights from the fragment budget. `position` is the point on the
	# wall face; yaw turns local +Z (the glowing side) into the room.
	_add_sconce_shell(position, yaw_degrees)


func _add_sconce_shell(position: Vector3, yaw_degrees: float) -> void:
	## 壁灯：局部 +Z 垂直墙面指向厅内，z=0 贴墙面。旧实现把薄/厚轴写反（背板
	## 7 cm 宽 20 cm 厚），且楼梯/门厅的调用都传 yaw=0，导致发光面顺墙而不是
	## 朝厅内，看起来像斜插在墙上的金块；此处统一按"背板贴墙(22×74×6 cm) +
	## 灯体前伸 18 cm + 发光条朝外"重建。
	var group := Node3D.new()
	group.name = "Sconce"
	group.position = position
	group.rotation.y = deg_to_rad(yaw_degrees)
	architecture.add_child(group)
	kit.box(group, "sconce_backplate", Vector3(0.0, 0.0, 0.03), Vector3(0.22, 0.74, 0.06), "brass_dark", false)
	kit.box(group, "sconce_body", Vector3(0.0, 0.04, 0.11), Vector3(0.12, 0.5, 0.14), "brass", false)
	kit.box(group, "sconce_glow", Vector3(0.0, 0.16, 0.2), Vector3(0.08, 0.26, 0.05), "emissive_warm", false, Vector3.ZERO, false)


func _add_central_chandelier() -> void:
	# Gate 9: the authored pendant replaces the torus chandelier. The legacy
	# meshes stay at their original node paths (only hidden) so museum.lmbake
	# keeps resolving the Gate 3 LightmapGI users.
	var center := Vector3(0, 9.2, 8.0)
	var torus := TorusMesh.new()
	torus.inner_radius = 1.38
	torus.outer_radius = 1.46
	torus.rings = 40
	torus.ring_segments = 10
	var ring := MeshInstance3D.new()
	ring.name = "central_chandelier_ring"
	ring.mesh = torus
	ring.material_override = materials["brass"]
	ring.position = center
	architecture.add_child(ring)
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.48
	inner_torus.outer_radius = 0.54
	inner_torus.rings = 32
	inner_torus.ring_segments = 8
	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "central_chandelier_inner"
	inner_ring.mesh = inner_torus
	inner_ring.material_override = materials["brass_dark"]
	inner_ring.position = center + Vector3(0, 0.28, 0)
	architecture.add_child(inner_ring)
	for index in range(10):
		var angle := TAU * float(index) / 10.0
		var p := center + Vector3(cos(angle) * 1.42, 0.14, sin(angle) * 1.42)
		kit.sphere(architecture, "chandelier_globe", p, 0.12, "emissive_warm")
		kit.cylinder(architecture, "chandelier_stem", center + Vector3(cos(angle) * 0.55, 0.72, sin(angle) * 0.55), 0.012, 1.05, "brass_dark", false, Vector3(PI * 0.5, angle, 0), false, 8)
	for corner in [Vector3(-1.1, 0, -1.1), Vector3(1.1, 0, -1.1), Vector3(-1.1, 0, 1.1), Vector3(1.1, 0, 1.1)]:
		kit.box(architecture, "chandelier_cable", center + Vector3(corner.x, 1.95, corner.z), Vector3(0.018, 3.8, 0.018), "black_steel", false)
	kit.sphere(architecture, "chandelier_center_globe", center + Vector3(0, 0.3, 0), 0.24, "emissive_soft")
	_hide_legacy_meshes(["central_chandelier_", "chandelier_"])
	_spawn_hero_asset("pendant_museum_01", Vector3(0.0, CENTRAL_CEILING + 0.16, 7.5), 0.0, Vector3(2.1, 2.1, 2.1))


func _add_foyer_pendant() -> void:
	var top := Vector3(0, FOYER_CEILING, 22.0)
	kit.box(architecture, "foyer_pendant_cable", top + Vector3(0, -0.8, 0), Vector3(0.03, 1.6, 0.03), "brass_dark", false)
	kit.cylinder(architecture, "foyer_pendant_disc", top + Vector3(0, -1.7, 0), 0.52, 0.12, "brass", false)
	for offset in [Vector3(-0.3, 0, 0), Vector3(0.3, 0, 0), Vector3(0, 0, 0.3)]:
		kit.sphere(architecture, "foyer_pendant_globe", top + Vector3(0, -1.94, 0) + offset, 0.12, "emissive_warm")
	_hide_legacy_meshes(["foyer_pendant_"])
	# 天窗中梃（foyer 天窗中心 z=22.3，横档底面 y=6.76）下方挂装：旧位置 (0,6.6,22.0)
	# 落在天窗洞口中间，吊点悬空且偏离中梃 0.3 m。
	_spawn_hero_asset("pendant_museum_01", Vector3(0.0, FOYER_CEILING + 0.16, 22.3), 0.0, Vector3(1.0, 1.0, 1.0))


func _hide_legacy_meshes(prefixes: Array) -> void:
	for raw in architecture.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := raw as MeshInstance3D
		var node_name := String(mesh_instance.name)
		for prefix in prefixes:
			if node_name.begins_with(String(prefix)):
				mesh_instance.visible = false
				break


func _add_rear_linear_light(z: float) -> void:
	kit.box(architecture, "rear_linear_housing", Vector3(0, 6.0, z), Vector3(3.8, 0.12, 0.24), "black_steel", false)
	kit.box(architecture, "rear_linear_glow", Vector3(0, 5.93, z), Vector3(3.5, 0.025, 0.15), "emissive_warm", false, Vector3.ZERO, false)


func _add_special_track() -> void:
	for x in [-7.0, -3.5, 0.0, 3.5, 7.0]:
		kit.box(architecture, "special_track_rail", Vector3(x, CENTRAL_CEILING - 0.2, -9.0), Vector3(0.08, 0.08, 12.0), "black_steel", false)
		for z in [-12.5, -9.0, -5.5]:
			kit.cylinder(architecture, "track_head", Vector3(x, CENTRAL_CEILING - 0.34, z), 0.1, 0.26, "black_steel", false)


# ---------------------------------------------------------------------------
# Signage + anchors debug
# ---------------------------------------------------------------------------


func _build_signage() -> void:
	# 2026-12-18：门厅上方悬吊的"博物馆纪实 / MUSEUM OF MEMORY"馆名吊牌按要求
	# 删除（原调用：_sign_plate(Vector3(4.25, 4.55, 19.9), 0.0, 2.9, 0.82, ...)）。
	# 它位于 _build_furniture 之后、_build_gate3_props 之前，后面没有任何 kit.box
	# 调用，删掉不会改变其它节点的序号；RoomSigns 只保留 _build_furniture 里那个
	# 空 "Sign" 骨架。_sign_plate 函数本身保留（空"问询"骨架仍用它创建）。
	pass


func _build_gate3_props() -> void:
	var props := Gate3Props.new(self, materials)
	props.build()


func _sign_plate(
	position: Vector3, yaw_degrees: float, width: float, height: float,
	title: String, subtitle: String, title_font_size: int, title_pixel_size: float,
	two_sided: bool = true
) -> Node3D:
	## Gate 8 whitelist: this helper now builds the museum's single in-world
	## identity plate ("博物馆纪实 / MUSEUM OF MEMORY"). All Gate 3 room, exit
	## and wayfinding plates were deleted, so the plate is double-sided and
	## always hangs from the foyer ceiling on two rods.
	## `two_sided = false` is only used for the information-desk plate that
	## _build_furniture builds and empties straight away to keep the kit serial
	## order stable for the frozen Gate 3 lightmap.
	var group := Node3D.new()
	group.name = "Sign"
	group.position = position
	group.rotation.y = deg_to_rad(yaw_degrees)
	room_signs.add_child(group)
	kit.box(group, "sign_board", Vector3.ZERO, Vector3(width, height, 0.065), "walnut", false)
	kit.box(group, "sign_frame_top", Vector3(0, height * 0.5 + 0.026, 0), Vector3(width + 0.1, 0.05, 0.085), "brass", false)
	kit.box(group, "sign_frame_bottom", Vector3(0, -height * 0.5 - 0.026, 0), Vector3(width + 0.1, 0.05, 0.085), "brass", false)
	# Gate 8 identity whitelist (sign_plate): front face title.
	kit.label(
		group, "sign_title", title, FONT, Vector3(0, 0.08, 0.038), 0.0,
		title_font_size, title_pixel_size, Color(0.925, 0.82, 0.63, 1.0),
		Color(0.04, 0.03, 0.02, 0.9), 8
	)
	if not subtitle.is_empty():
		var subtitle_pixel := clampf(height * 0.11 / 24.0, 0.0016, 0.0036)
		# Gate 8 identity whitelist (sign_plate): front face subtitle.
		kit.label(
			group, "sign_subtitle", subtitle, FONT, Vector3(0, -height * 0.26, 0.038), 0.0,
			24, subtitle_pixel, Color(0.7, 0.61, 0.47, 1.0), Color(0.04, 0.03, 0.02, 0.9), 5
		)
	if two_sided:
		# Gate 8 identity whitelist (sign_plate): the back face repeats the title
		# so the plate reads from the grand hall as well as from the entrance.
		kit.label(
			group, "sign_title_back", title, FONT, Vector3(0, 0.08, -0.038), 180.0,
			title_font_size, title_pixel_size, Color(0.925, 0.82, 0.63, 1.0),
			Color(0.04, 0.03, 0.02, 0.9), 8
		)
		# The suspended plate uses hangers. They reach the foyer ceiling instead
		# of floating above the board.
		for side in [-1.0, 1.0]:
			kit.box(group, "sign_hanger", Vector3(side * width * 0.36, 1.16, 0), Vector3(0.018, 1.78, 0.018), "black_steel", false)
	return group


func _build_anchor_debug() -> void:
	_debug_material = StandardMaterial3D.new()
	_debug_material.albedo_color = Color(0.35, 0.9, 0.73, 0.9)
	_debug_material.emission_enabled = true
	_debug_material.emission = Color(0.25, 0.95, 0.72)
	_debug_material.emission_energy_multiplier = 1.4
	_debug_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_debug_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for marker in anchors:
		var spec: Dictionary = _anchor_specs.get(String(marker.name), {})
		if spec.is_empty():
			continue
		var group := Node3D.new()
		group.name = "Debug_" + String(marker.name)
		group.position = marker.position
		anchor_debug_root.add_child(group)
		var ring := MeshInstance3D.new()
		var ring_mesh := CylinderMesh.new()
		ring_mesh.top_radius = 0.34
		ring_mesh.bottom_radius = 0.34
		ring_mesh.height = 0.012
		ring_mesh.radial_segments = 32
		ring.mesh = ring_mesh
		ring.material_override = _debug_material
		ring.position = Vector3(0, 0.03, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(ring)
		var mast := MeshInstance3D.new()
		var mast_mesh := CylinderMesh.new()
		mast_mesh.top_radius = 0.009
		mast_mesh.bottom_radius = 0.009
		mast_mesh.height = 2.0
		mast_mesh.radial_segments = 8
		mast.mesh = mast_mesh
		mast.material_override = _debug_material
		mast.position = Vector3(0, 1.02, 0)
		mast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(mast)
		# Debug anchor label: part of the hidden AnchorDebug overlay (F3), never
		# visible during the normal visit, so it is not in-world signage.
		var label_node := Label3D.new()
		label_node.name = "AnchorLabel"
		label_node.text = "%s\n%s · F%d" % [String(marker.name), String(spec.get("kind", "")), int(spec.get("floor", 0))]
		label_node.font = FONT
		label_node.font_size = 30
		label_node.pixel_size = 0.0019
		label_node.modulate = Color(0.56, 1.0, 0.84, 1.0)
		label_node.outline_modulate = Color(0.01, 0.03, 0.025, 0.95)
		label_node.outline_size = 8
		label_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_node.no_depth_test = false
		label_node.position = Vector3(0, 2.25, 0)
		label_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(label_node)
	anchor_debug_root.visible = false


# ---------------------------------------------------------------------------
# Low-level builders
# ---------------------------------------------------------------------------


func _slab(
	x0: float, z0: float, x1: float, z1: float, top_y: float,
	thickness: float, material_key: String, collision: bool, node_name: String
) -> MeshInstance3D:
	return kit.box(
		architecture, node_name,
		Vector3((x0 + x1) * 0.5, top_y - thickness * 0.5, (z0 + z1) * 0.5),
		Vector3(x1 - x0, thickness, z1 - z0),
		material_key, collision
	)


func _wall_x(
	z: float, x0: float, x1: float, y0: float, y1: float, openings: Array,
	material_key: String, thickness: float = WALL_THICKNESS, tag: String = "wall",
	with_collision: bool = true
) -> void:
	var sorted := openings.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var cursor := x0
	for opening in sorted:
		var a := float(opening[0])
		var b := float(opening[1])
		var top := float(opening[2])
		if a > cursor + 0.001:
			kit.box(architecture, tag, Vector3((cursor + a) * 0.5, (y0 + y1) * 0.5, z), Vector3(a - cursor, y1 - y0, thickness), material_key, with_collision)
		if top < y1 - 0.001:
			kit.box(architecture, tag + "_lintel", Vector3((a + b) * 0.5, (top + y1) * 0.5, z), Vector3(b - a, y1 - top, thickness), material_key, with_collision)
		cursor = maxf(cursor, b)
	if cursor < x1 - 0.001:
		kit.box(architecture, tag, Vector3((cursor + x1) * 0.5, (y0 + y1) * 0.5, z), Vector3(x1 - cursor, y1 - y0, thickness), material_key, with_collision)


func _wall_z(
	x: float, z0: float, z1: float, y0: float, y1: float, openings: Array,
	material_key: String, thickness: float = WALL_THICKNESS, tag: String = "wall",
	with_collision: bool = true
) -> void:
	var sorted := openings.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var cursor := z0
	for opening in sorted:
		var a := float(opening[0])
		var b := float(opening[1])
		var top := float(opening[2])
		if a > cursor + 0.001:
			kit.box(architecture, tag, Vector3(x, (y0 + y1) * 0.5, (cursor + a) * 0.5), Vector3(thickness, y1 - y0, a - cursor), material_key, with_collision)
		if top < y1 - 0.001:
			kit.box(architecture, tag + "_lintel", Vector3(x, (top + y1) * 0.5, (a + b) * 0.5), Vector3(thickness, y1 - top, b - a), material_key, with_collision)
		cursor = maxf(cursor, b)
	if cursor < z1 - 0.001:
		kit.box(architecture, tag, Vector3(x, (y0 + y1) * 0.5, (cursor + z1) * 0.5), Vector3(thickness, y1 - y0, z1 - cursor), material_key, with_collision)


func _threshold_z(z: float, x0: float, x1: float, tag: String, y: float = 0.012) -> void:
	kit.box(architecture, tag, Vector3((x0 + x1) * 0.5, y, z), Vector3(x1 - x0, 0.024, 0.3), "brass_dark", false, Vector3.ZERO, false)


func _threshold_x(x: float, z0: float, z1: float, tag: String, y: float = 0.012) -> void:
	kit.box(architecture, tag, Vector3(x, y, (z0 + z1) * 0.5), Vector3(0.3, 0.024, z1 - z0), "brass_dark", false, Vector3.ZERO, false)


func _portal_at_z(z: float, x0: float, x1: float, y0: float, top: float, tag: String, grand: bool = false) -> void:
	# Jambs/header/threshold carry a 5 mm stagger against the wall plane so no
	# face lands coplanar with the lintel bottom or the floor-slab underside
	# (those pairs shimmered while walking past the portals).
	var depth := 0.62 if grand else 0.56
	# Jambs sit just outside the opening; bottoms dip 5 mm below the slab line.
	for x in [x0 - 0.09, x1 + 0.09]:
		kit.box(architecture, tag + "_jamb", Vector3(x, (y0 + top) * 0.5 - 0.0025, z), Vector3(0.2, top - y0 + 0.005, depth), "limestone_light", false)
	kit.box(architecture, tag + "_header", Vector3((x0 + x1) * 0.5, top + 0.145, z), Vector3(x1 - x0 + 0.38, 0.28, depth), "limestone_light", false)
	kit.box(architecture, tag + "_keystone", Vector3((x0 + x1) * 0.5, top + 0.3, z), Vector3(0.36, 0.2, depth + 0.1), "brass_dark", false)
	kit.box(architecture, tag + "_threshold", Vector3((x0 + x1) * 0.5, y0 + 0.009, z), Vector3(x1 - x0, 0.028, depth), "brass_dark", false, Vector3.ZERO, false)


func _portal_at_x(x: float, z0: float, z1: float, y0: float, top: float, tag: String, grand: bool = false) -> void:
	var depth := 0.62 if grand else 0.56
	for z in [z0 - 0.09, z1 + 0.09]:
		kit.box(architecture, tag + "_jamb", Vector3(x, (y0 + top) * 0.5 - 0.0025, z), Vector3(depth, top - y0 + 0.005, 0.2), "limestone_light", false)
	kit.box(architecture, tag + "_header", Vector3(x, top + 0.145, (z0 + z1) * 0.5), Vector3(depth, 0.28, z1 - z0 + 0.38), "limestone_light", false)
	kit.box(architecture, tag + "_keystone", Vector3(x, top + 0.3, (z0 + z1) * 0.5), Vector3(depth + 0.1, 0.2, 0.36), "brass_dark", false)
	kit.box(architecture, tag + "_threshold", Vector3(x, y0 + 0.009, (z0 + z1) * 0.5), Vector3(depth, 0.028, z1 - z0), "brass_dark", false, Vector3.ZERO, false)


func _ceiling_block(x0: float, z0: float, x1: float, z1: float, y: float, material_key: String, tag: String) -> void:
	if x1 - x0 <= 0.01 or z1 - z0 <= 0.01:
		return
	kit.box(architecture, tag, Vector3((x0 + x1) * 0.5, y + 0.14, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.28, z1 - z0), material_key, false)


func _ceiling_with_aperture(
	x0: float, z0: float, x1: float, z1: float, y: float,
	ax0: float, az0: float, ax1: float, az1: float, tag: String, material_key: String
) -> void:
	_ceiling_block(x0, z0, ax0, z1, y, material_key, tag + "_w")
	_ceiling_block(ax1, z0, x1, z1, y, material_key, tag + "_e")
	_ceiling_block(ax0, z0, ax1, az0, y, material_key, tag + "_n")
	_ceiling_block(ax0, az1, ax1, z1, y, material_key, tag + "_s")
	# Glazed lantern with a dark metal grid.
	var glass_width := ax1 - ax0 - 0.08
	var glass_depth := az1 - az0 - 0.08
	kit.box(architecture, tag + "_glass", Vector3((ax0 + ax1) * 0.5, y + 0.33, (az0 + az1) * 0.5), Vector3(glass_width, 0.04, glass_depth), "exterior_glass", false, Vector3.ZERO, false)
	for x in [ax0 + 0.02, ax1 - 0.02, lerpf(ax0, ax1, 0.33), lerpf(ax0, ax1, 0.67)]:
		kit.box(architecture, tag + "_mullion", Vector3(x, y + 0.25, (az0 + az1) * 0.5), Vector3(0.085, 0.18, az1 - az0), "black_steel", false)
	for z in [az0 + 0.02, az1 - 0.02, (az0 + az1) * 0.5]:
		kit.box(architecture, tag + "_transom", Vector3((ax0 + ax1) * 0.5, y + 0.25, z), Vector3(ax1 - ax0, 0.18, 0.085), "black_steel", false)
	# Deep plaster reveal around the opening.
	for side in [-1.0, 1.0]:
		kit.box(architecture, tag + "_reveal_e", Vector3((ax0 + ax1) * 0.5 + side * (ax1 - ax0) * 0.5, y - 0.05, (az0 + az1) * 0.5), Vector3(0.16, 0.22, az1 - az0 + 0.2), "limestone", false)
		kit.box(architecture, tag + "_reveal_n", Vector3((ax0 + ax1) * 0.5, y - 0.05, (az0 + az1) * 0.5 + side * (az1 - az0) * 0.5), Vector3(ax1 - ax0 + 0.2, 0.22, 0.16), "limestone", false)


func _add_wing_windows(x0: float, z: float, tag: String, mirrored: bool) -> void:
	var width := 3.0
	var x1 := x0 + width
	var center_x := (x0 + x1) * 0.5
	# Glazing has collision; the shadow-casting flag is intentionally off.
	var pane := kit.box(architecture, tag + "_glass", Vector3(center_x, 3.0, z), Vector3(width - 0.12, 3.96, 0.08), "exterior_glass", true, Vector3.ZERO, false)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [x0, x0 + width * 0.5, x1]:
		kit.box(architecture, tag + "_mullion", Vector3(x, 3.0, z - 0.03), Vector3(0.08, 4.16, 0.16), "brass_dark", false)
	for y in [1.0, 3.0, 5.0]:
		kit.box(architecture, tag + "_transom", Vector3(center_x, y, z - 0.03), Vector3(width, 0.08, 0.16), "brass_dark", false)
	kit.box(architecture, tag + "_sill", Vector3(center_x, 0.94, z - 0.24), Vector3(width + 0.32, 0.13, 0.55), "limestone_light", false)
	if not mirrored:
		# A small inner reveal band makes the mirror symmetry intentional.
		kit.box(architecture, tag + "_reveal", Vector3(center_x, 5.65, z - 0.18), Vector3(width + 0.32, 0.12, 0.12), "limestone_light", false)


func _add_entrance_doors() -> void:
	# Fixed glazed entrance doors. They intentionally cannot open: this is a
	# contained museum visit and the exit is the lobby, not the street.
	var z := 26.0
	for x in [-1.14, 1.14]:
		var pane := kit.box(architecture, "entrance_door_glass", Vector3(x, 1.92, z), Vector3(1.1, 3.72, 0.09), "exterior_glass", true, Vector3.ZERO, false)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.box(architecture, "entrance_door_frame_w", Vector3(-2.34, 2.0, z), Vector3(0.14, 4.0, 0.22), "brass_dark", false)
	kit.box(architecture, "entrance_door_frame_e", Vector3(2.34, 2.0, z), Vector3(0.14, 4.0, 0.22), "brass_dark", false)
	kit.box(architecture, "entrance_door_frame_m", Vector3(0, 2.0, z), Vector3(0.09, 3.9, 0.2), "brass_dark", false)
	for x in [-1.14, 1.14]:
		kit.box(architecture, "entrance_push_bar", Vector3(x, 1.12, z - 0.1), Vector3(0.76, 0.055, 0.06), "brass", false)
	kit.box(architecture, "entrance_roundel", Vector3(0, 3.62, z - 0.1), Vector3(0.62, 0.62, 0.03), "brass_dark", false)


func _add_parapet(center: Vector3, size: Vector3, collision: bool, tag: String) -> void:
	kit.box(architecture, tag, center, size, "limestone", collision)
	kit.box(architecture, tag + "_cap", center + Vector3(0, size.y * 0.5 + 0.04, 0), Vector3(size.x + 0.11, 0.08, size.z + 0.11), "walnut", false)
	var reveal_size := Vector3(size.x + 0.012, 0.035, size.z + 0.012)
	kit.box(architecture, tag + "_brass", center + Vector3(0, 0.06, 0), reveal_size, "brass_dark", false)


func _add_newel(position: Vector3) -> void:
	kit.box(architecture, "gallery_newel", position + Vector3(0, 0.6, 0), Vector3(0.34, 1.2, 0.34), "stone_dark", true)
	kit.sphere(architecture, "gallery_newel_cap", position + Vector3(0, 1.24, 0), 0.18, "brass_dark")


func _spawn_hero_asset(
	asset_id: String,
	position: Vector3,
	yaw_degrees: float = 0.0,
	scale_vector: Vector3 = Vector3.ONE,
	parent: Node3D = null
) -> Node3D:
	if not AssetLibraryScript.has_asset(asset_id):
		return null
	var target: Node3D = parent if parent != null else architecture
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees)).scaled(scale_vector)
	var node := AssetLibraryScript.spawn(asset_id, target, Transform3D(basis, position), {"collision": false})
	if node != null:
		node.set_meta("gate9_hero_asset", true)
	return node


func _add_wall_panel_x(x: float, y: float, z: float, tag: String) -> void:
	# Thin applied moulding frame in a vertical wall plane.
	var width := 3.2
	var height := 3.0
	var frame := 0.045
	for offset in [Vector3(0, height * 0.5, 0), Vector3(0, -height * 0.5, 0)]:
		kit.box(architecture, tag, Vector3(x, y + offset.y, z), Vector3(0.055, frame, width), "brass_dark", false)
	for offset in [Vector3(0, 0, width * 0.5), Vector3(0, 0, -width * 0.5)]:
		kit.box(architecture, tag, Vector3(x, y + offset.y, z + offset.z), Vector3(0.055, height, frame), "brass_dark", false)


func _add_wing_end_panel(x: float, z: float, west: bool) -> void:
	var inward := 1.0 if west else -1.0
	var face_x := x + inward * 0.025
	kit.box(architecture, "wing_end_panel", Vector3(face_x, 3.15, z), Vector3(0.05, 3.4, 5.9), "special_wall", false)
	kit.box(architecture, "wing_end_panel_base", Vector3(face_x, 1.48, z), Vector3(0.12, 0.1, 6.1), "brass_dark", false)
	kit.box(architecture, "wing_end_panel_top", Vector3(face_x, 4.85, z), Vector3(0.12, 0.1, 6.1), "brass_dark", false)
	for offset in [-2.95, 2.95]:
		kit.box(architecture, "wing_end_reveal", Vector3(face_x, 3.15, z + offset), Vector3(0.11, 3.55, 0.1), "brass_dark", false)
	for index in range(7):
		var rib_z := z - 2.7 + index * 0.9
		kit.box(architecture, "wing_end_rib", Vector3(face_x - inward * 0.01, 3.25, rib_z), Vector3(0.035, 2.75, 0.045), "stone_dark", false)
	var yaw := 90.0 if west else -90.0
	# Gate 8: the oversized room-name text that used to sit on this field is
	# deleted ("西翼展厅 / WEST WING · DAYLIGHT GALLERY" and the east twin).
	# The two label calls stay as empty-string placeholder calls that are freed
	# at once: museum.lmbake records LightmapGI user paths that embed the kit's
	# name serials, so dropping them would renumber every later baked mesh and
	# silently lose its Gate 3 lightmap.
	# Placeholder call 1/2: no text is emitted.
	kit.label(
		architecture, "wing_end_title", "", FONT, Vector3(face_x + inward * 0.11, 4.12, z), yaw, 112, 0.0068,
		Color(0.94, 0.88, 0.76, 1.0), Color(0.04, 0.03, 0.02, 0.85), 9
	).free()
	# Placeholder call 2/2: no text is emitted.
	kit.label(
		architecture, "wing_end_sub", "", FONT, Vector3(face_x + inward * 0.11, 3.56, z), yaw, 28, 0.0044,
		Color(0.78, 0.64, 0.46, 1.0), Color(0.04, 0.03, 0.02, 0.85), 5
	).free()
	# The dark focal field, brass reveals and ribs stay as architectural relief;
	# two small picture lights above it keep it reading as a focal wall rather
	# than a hole in the room.
	for offset in [-1.4, 1.4]:
		kit.box(architecture, "wing_end_light_bar", Vector3(face_x + inward * 0.42, 4.66, z + offset), Vector3(0.14, 0.06, 0.84), "brass_dark", false)
		kit.box(architecture, "wing_end_light_glow", Vector3(face_x + inward * 0.42, 4.61, z + offset), Vector3(0.07, 0.02, 0.72), "emissive_soft", false, Vector3.ZERO, false)


func _add_special_lining() -> void:
	# Dark fabric panels cut by brass reveals; keeps the special hall clearly
	# different from the plaster galleries without any external art assets.
	kit.box(architecture, "special_north_lining", Vector3(0, 9.45, -15.755), Vector3(22.4, 5.2, 0.05), "special_wall", false)
	for x in [-10.9, -5.4, 0.0, 5.4, 10.9]:
		kit.box(architecture, "special_reveal", Vector3(x, 9.45, -15.715), Vector3(0.035, 5.15, 0.06), "brass_dark", false)
	kit.box(architecture, "special_bench_wall", Vector3(0, 7.15, -15.72), Vector3(20.0, 0.09, 0.06), "brass_dark", false)
	for side in [-1.0, 1.0]:
		kit.box(architecture, "special_side_lining", Vector3(side * 12.78, 9.45, -9.0), Vector3(0.05, 5.2, 12.0), "special_wall", false)
		kit.box(architecture, "special_side_reveal", Vector3(side * 12.74, 9.45, -9.0), Vector3(0.06, 5.15, 0.08), "brass_dark", false)


## Crown/cornice band ring for one room footprint. Each band is inset toward
## the room by `thickness * 0.5 - 0.06` from the wall centreline, so the front
## face always clears the finished wall face by 3 cm and the back face embeds
## 15 cm — no band can land flush (0 gap) with a thicker wall and z-fight
## (the old hardcoded 0.12 inset assumed 0.36 walls everywhere and landed
## exactly coplanar on the 0.42/0.45 walls: rear_n, foyer_s, central_s).
func _crown_box(
	x0: float, z0: float, x1: float, z1: float, y: float, tag: String,
	thickness_s: float = WALL_THICKNESS,
	thickness_n: float = WALL_THICKNESS,
	thickness_w: float = WALL_THICKNESS,
	thickness_e: float = WALL_THICKNESS
) -> void:
	var band_y := y - 0.22
	var size := 0.18
	var inset_s := thickness_s * 0.5 - 0.06
	var inset_n := thickness_n * 0.5 - 0.06
	var inset_w := thickness_w * 0.5 - 0.06
	var inset_e := thickness_e * 0.5 - 0.06
	kit.box(architecture, tag + "_s", Vector3((x0 + x1) * 0.5, band_y, z1 - inset_s), Vector3(x1 - x0, 0.28, size), "limestone_light", false)
	kit.box(architecture, tag + "_n", Vector3((x0 + x1) * 0.5, band_y, z0 + inset_n), Vector3(x1 - x0, 0.28, size), "limestone_light", false)
	kit.box(architecture, tag + "_w", Vector3(x0 + inset_w, band_y, (z0 + z1) * 0.5), Vector3(size, 0.28, z1 - z0), "limestone_light", false)
	kit.box(architecture, tag + "_e", Vector3(x1 - inset_e, band_y, (z0 + z1) * 0.5), Vector3(size, 0.28, z1 - z0), "limestone_light", false)


func _add_merged_boxes(tag: String, boxes: Array[Dictionary], material_key: String) -> void:
	if boxes.is_empty():
		return
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for entry in boxes:
		var size: Vector3 = entry["size"]
		var position: Vector3 = entry["position"]
		var transform := Transform3D(Basis.IDENTITY.scaled(size), position)
		surface_tool.append_from(unit, 0, transform)
	var mesh := surface_tool.commit()
	if mesh == null:
		push_error("Failed to merge mesh: " + tag)
		return
	var instance := MeshInstance3D.new()
	instance.name = tag
	instance.mesh = mesh
	instance.material_override = materials[material_key]
	architecture.add_child(instance)
