extends Node3D
class_name VenueBase
## Shared runtime contract for the Gate 4 themed venues.
##
## Each venue scene is a tiny Node3D with a theme script extending this class.
## The base owns the common contract (nodes, anchors, rooms, tour, metrics,
## placeholders, lighting helpers, environment profile, graybox mode) and calls
## the theme hooks to build its own architecture. No venue copies another
## venue's builder.
##
## BundleLoader, Main, ExhibitBuilder, Gate3Quality and MuseumAudio only rely on
## this public API, so the same local bundle format works for all six venues.

signal built

const Materials = preload("res://scripts/materials.gd")
const Kit = preload("res://scripts/venue_build_kit.gd")
const AssetLibraryScript = preload("res://scripts/asset_library.gd")
const StaticBatcherScript = preload("res://scripts/static_batcher.gd")
const GISupportsScript = preload("res://scripts/gi_supports.gd")
const CompatWebLightingScript = preload("res://scripts/compat_web_lighting.gd")
const FONT: FontVariation = preload("res://ui/font_signage.tres")
const DEFAULT_HDRI := "res://assets/gate3/hdri/kloppenheim_06_puresky_2k.hdr"

var venue_id := ""
var venue: Dictionary = {}
var materials: Dictionary = {}
var kit
var architecture: Node3D
var collision_body: StaticBody3D
var anchors_root: Node3D
var anchors: Array[Marker3D] = []
var lighting: Node3D
var placeholders: Node3D
var venue_signs: Node3D
var theme_props: Node3D
var anchor_debug_root: Node3D

var _rooms: Array[Dictionary] = []
var _tour_points: Array[Vector3] = []
var _tour_labels: Array[String] = []
var _tour_length := 0.0
var _build_time_ms := 0.0
var _mesh_metrics: Dictionary = {}
var _anchor_validation: Dictionary = {}
var _debug_visible := false
var _capture_views: Array[Dictionary] = []
var _environment_profile: Dictionary = {}
var _spawn_point := Vector3.ZERO
var _spawn_yaw := 0.0
var _safe_bounds := Rect2(-44.0, -34.0, 88.0, 72.0)
var _graybox_applied := false
var _hero_assets: Array = []
var _batch_stats: Dictionary = {}
var _gi_stats: Dictionary = {}
var _compat_web_stats: Dictionary = {}


func _ready() -> void:
	var started := Time.get_ticks_usec()
	_load_venue()
	materials = Materials.get_library()
	_theme_materials(materials)
	_setup_nodes()
	kit = Kit.new(architecture, collision_body, materials)
	_build_anchors()
	_build_theme()
	_build_lighting()
	_build_props()
	_build_signage()
	_build_placeholders()
	_build_anchor_debug()
	_apply_static_batching()
	# Gate 10: structural GI support pass (reflection probes + room fills).
	# Runs after static batching so the merged static meshes are what the
	# probes capture; the probes/omnis themselves are not batch candidates.
	_gi_stats = GISupportsScript.build(self, venue, lighting)
	_compat_web_stats = CompatWebLightingScript.apply(self, venue, lighting)
	_validate_venue()
	_mesh_metrics = _measure_meshes()
	_build_time_ms = float(Time.get_ticks_usec() - started) / 1000.0
	print("[Venue] %s built meshes=%d collisions=%d triangles=%d anchors=%d build_ms=%.2f batches=%d placeholders=%d placeholder_meshes=%d" % [
		venue_id,
		_mesh_metrics.get("mesh_instances", 0),
		_mesh_metrics.get("collision_shapes", 0),
		_mesh_metrics.get("triangles", 0),
		anchors.size(),
		_build_time_ms,
		int(_batch_stats.get("batches", 0)),
		placeholders.get_child_count(),
		placeholders.find_children("*", "MeshInstance3D", true, false).size(),
	])
	built.emit()


# ---------------------------------------------------------------------------
# Theme hooks. A theme must implement _build_theme and should implement the
# other three for a complete venue.
# ---------------------------------------------------------------------------


func _build_theme() -> void:
	push_error("VenueBase._build_theme must be implemented by " + venue_id)


func _build_lighting() -> void:
	# A safe fallback for a theme that has not added its own lights yet.
	add_omni("fallback_fill", Vector3(0.0, 5.0, 0.0), 1.3, 14.0, Color(1.0, 0.9, 0.8), true)


func _build_props() -> void:
	pass


func _build_signage() -> void:
	for raw in venue.get("signs", []):
		if not raw is Dictionary:
			continue
		var sign_spec: Dictionary = raw
		var pos := _vec3(sign_spec.get("position", []))
		kit.label_plate(
			String(sign_spec.get("id", "sign")),
			pos,
			float(sign_spec.get("yaw", 0.0)),
			Vector2(float(sign_spec.get("width", 2.4)), float(sign_spec.get("height", 0.8))),
			String(sign_spec.get("title", venue.get("name", ""))),
			String(sign_spec.get("subtitle", venue.get("name_en", ""))),
			String(sign_spec.get("material", "plinth_dark")),
			Color(0.94, 0.89, 0.79)
		)


func _theme_materials(_library: Dictionary) -> void:
	pass


# ---------------------------------------------------------------------------
# Public API used by Main, BundleLoader, ExhibitBuilder, audio and quality.
# ---------------------------------------------------------------------------


func get_venue_id() -> String:
	return venue_id


func get_display_vitrine() -> bool:
	## One display style per venue (like the retired web hall presets): an
	## exhibit's glass case / open plinth treatment is a venue-level art choice,
	## not a per-anchor accident. The anchor kind still decides placement.
	var display: Dictionary = venue.get("display", {})
	return bool(display.get("vitrine", false))


func get_display_style() -> String:
	## Optional venue-specific display construction preset. It only changes the
	## plinth / case craft; exhibit transforms and interactive IDs stay stable.
	var display: Dictionary = venue.get("display", {})
	return String(display.get("style", "standard"))


func get_venue_name() -> String:
	return String(venue.get("name", venue_id))


func get_venue_name_en() -> String:
	return String(venue.get("name_en", venue_id))


func get_anchor_count() -> int:
	return anchors.size()


func get_anchor_specs() -> Array:
	return venue.get("anchors", []).duplicate(true)


func get_materials() -> Dictionary:
	return materials


func get_kit() -> RefCounted:
	return kit


func hide_all_placeholders() -> void:
	for child in placeholders.get_children():
		child.visible = false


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


func get_room_info(world_position: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := INF
	for room in _rooms:
		var rect: Rect2 = room.get("_rect", Rect2())
		if rect.has_point(Vector2(world_position.x, world_position.z)):
			return {
				"id": room.get("id", ""),
				"name": room.get("name", ""),
				"english": room.get("english", ""),
			}
		var center: Vector2 = rect.get_center()
		var distance := center.distance_squared_to(Vector2(world_position.x, world_position.z))
		if distance < best_distance:
			best_distance = distance
			best = room
	if best.is_empty():
		return {"id": venue_id, "name": get_venue_name(), "english": get_venue_name_en()}
	return {
		"id": best.get("id", venue_id),
		"name": best.get("name", get_venue_name()),
		"english": best.get("english", get_venue_name_en()),
	}


func is_anchor_debug_visible() -> bool:
	return _debug_visible


func set_anchor_debug_visible(is_visible: bool) -> void:
	_debug_visible = is_visible
	if anchor_debug_root != null:
		anchor_debug_root.visible = is_visible


func get_spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _spawn_yaw), _spawn_point)


func get_safe_bounds() -> Rect2:
	return _safe_bounds


func get_exit_gate() -> Dictionary:
	## "走出展馆"判定数据：优先读 venue.json 的 exit_gate（最外围远景大门，
	## 如牌楼/校门/南门楼/对街门廊），没有该字段时回落到门厅(foyer)正门 entry
	## （museum 只有馆内大门，走回落）。
	## 返回 {origin: Vector3(门洞内侧点), outward: Vector3(单位向量，门外方向)}。
	var gate: Dictionary = venue.get("exit_gate", {}) if venue.get("exit_gate", {}) is Dictionary else {}
	if not gate.is_empty():
		var point := _vec3(gate.get("point", []))
		var inward := _gate_dir(gate.get("inward", []))
		if inward.length_squared() >= 0.5:
			return {"origin": point, "outward": -inward.normalized()}
	for room in _rooms:
		if String(room.get("role", "")) != "foyer":
			continue
		var entry: Dictionary = room.get("entry", {})
		if entry.is_empty():
			continue
		var entry_point := _vec3(entry.get("point", []))
		var inward2 := _gate_dir(entry.get("inward", []))
		if inward2.length_squared() < 0.0001:
			continue
		return {"origin": entry_point, "outward": -inward2.normalized()}
	return {}


func _gate_dir(raw: Variant) -> Vector3:
	## 方向向量解析：兼容 [x,z]（y 补 0）与 [x,y,z]，y 一律压平到水平面。
	var dir := Vector3.ZERO
	if raw is Array:
		var components: Array = raw
		if components.size() >= 3:
			dir = Vector3(float(components[0]), float(components[1]), float(components[2]))
		elif components.size() == 2:
			dir = Vector3(float(components[0]), 0.0, float(components[1]))
	dir.y = 0.0
	return dir


func get_capture_views() -> Array[Dictionary]:
	return _capture_views.duplicate(true)


func get_environment_profile() -> Dictionary:
	return _environment_profile.duplicate(true)


func apply_graybox() -> void:
	if _graybox_applied:
		return
	_graybox_applied = true
	for path in ["ThemeProps", "VenueSigns", "Placeholders", "BoundExhibits"]:
		var node := get_node_or_null(path)
		if node != null:
			node.visible = false
	var gray := StandardMaterial3D.new()
	gray.albedo_color = Color(0.48, 0.47, 0.44)
	gray.roughness = 0.9
	for node in architecture.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance != null:
			mesh_instance.material_override = gray
	for node in architecture.find_children("*", "Label3D", true, false):
		var label_node := node as Label3D
		if label_node != null:
			label_node.visible = false


func get_lightmap_info() -> Dictionary:
	return {"applied": false, "uv2_meshes": 0, "users": 0, "data_path": ""}


# ---------------------------------------------------------------------------
# Construction helpers available to themes.
# ---------------------------------------------------------------------------


func _apply_static_batching() -> void:
	## Gate 9 draw-call reduction. Opt-in per venue (``static_batch`` in
	## venue.json) so the museum lightmap baseline can stay untouched.
	## Diagnostics (tools/venue_prop_audit.gd) pass --audit-no-batch so every
	## prop mesh keeps its own identity for the overlap report.
	if "--audit-no-batch" in OS.get_cmdline_user_args():
		return
	if not bool(venue.get("static_batch", false)):
		return
	var cell := float(venue.get("static_batch_cell_m", 14.0))
	_batch_stats = StaticBatcherScript.bake(self, cell, [architecture, theme_props])


func get_static_batch_stats() -> Dictionary:
	return _batch_stats


func get_gi_stats() -> Dictionary:
	return _gi_stats.duplicate(true)


func add_omni(
	node_name: String,
	position: Vector3,
	energy: float,
	range_m: float,
	color: Color,
	essential: bool = false,
	shadow: bool = false
) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name + "_%03d" % lighting.get_child_count()
	light.position = position
	light.light_energy = energy
	light.omni_range = range_m
	light.omni_attenuation = 1.2
	light.light_color = color
	light.light_specular = 0.2
	light.shadow_enabled = shadow
	lighting.add_child(light)
	light.add_to_group("gate3_fill_light")
	light.set_meta("gate3_essential", essential)
	light.set_meta("gate3_default_shadow", false)
	return light


func add_spot(
	node_name: String,
	position: Vector3,
	target: Vector3,
	energy: float,
	range_m: float,
	angle_degrees: float,
	color: Color,
	shadow: bool = false,
	accent: bool = true
) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = node_name + "_%03d" % lighting.get_child_count()
	light.position = position
	light.light_energy = energy
	light.spot_range = range_m
	light.spot_angle = angle_degrees
	light.spot_angle_attenuation = 1.3
	light.spot_attenuation = 1.1
	light.light_color = color
	light.light_specular = 0.45
	light.shadow_enabled = shadow
	lighting.add_child(light)
	light.global_position = position
	light.look_at(target, Vector3.UP)
	if accent:
		light.add_to_group("gate3_accent_light")
	else:
		light.add_to_group("gate3_key_light")
	light.set_meta("gate3_default_shadow", shadow)
	return light


func add_emissive_fixture(position: Vector3, size: Vector3, material_key: String = "emissive_warm", cast_shadow: bool = false) -> MeshInstance3D:
	return kit.box(theme_props, "fixture", position, size, material_key, false, Vector3.ZERO, cast_shadow)


## Gate 9: spawn an authored hero asset from the shared GLB library.
## Returns null when the asset is not in the (imported) library yet so a venue
## can keep its procedural fallback while the library is being filled in.
func add_hero_asset(
	asset_id: String,
	position: Vector3,
	yaw_degrees: float = 0.0,
	options: Dictionary = {},
	parent: Node3D = null
) -> Node3D:
	if not AssetLibraryScript.has_asset(asset_id):
		push_warning("VenueBase: hero asset not available: " + asset_id)
		return null
	var target_parent: Node3D = parent if parent != null else architecture
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	var node := AssetLibraryScript.spawn(asset_id, target_parent, Transform3D(basis, position), options)
	if node != null:
		_hero_assets.append({"asset_id": asset_id, "node": node})
		node.set_meta("gate9_hero_asset", true)
	return node


# ---------------------------------------------------------------------------
# Internal construction.
# ---------------------------------------------------------------------------


func _load_venue() -> void:
	var path := "res://venues/%s/venue.json" % venue_id
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Venue spec missing: " + path)
		venue = {"venue_id": venue_id, "name": venue_id, "name_en": venue_id, "anchors": [], "tour": []}
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("Venue spec is not JSON: " + path)
		venue = {"venue_id": venue_id, "name": venue_id, "name_en": venue_id, "anchors": [], "tour": []}
		return
	venue = parsed
	if String(venue.get("venue_id", "")) != venue_id:
		push_warning("[Venue] venue_id mismatch: spec=%s scene=%s" % [venue.get("venue_id", ""), venue_id])
	_spawn_point = _vec3(venue.get("spawn", {}).get("position", [0.0, 0.05, 0.0])) if venue.get("spawn", {}) is Dictionary else Vector3(0.0, 0.05, 0.0)
	if venue.get("spawn", {}) is Dictionary:
		_spawn_yaw = deg_to_rad(float(venue.get("spawn", {}).get("yaw", 0.0)))
	var safe = venue.get("safe_bounds", [])
	if safe is Array and safe.size() == 4:
		_safe_bounds = Rect2(float(safe[0]), float(safe[1]), float(safe[2]) - float(safe[0]), float(safe[3]) - float(safe[1]))
	for raw in venue.get("rooms", []):
		if raw is Dictionary and (raw as Dictionary).get("bounds", []) is Array and (raw as Dictionary).get("bounds", []).size() == 4:
			var room: Dictionary = (raw as Dictionary).duplicate(true)
			var b: Array = room.get("bounds", [0, 0, 0, 0])
			room["_rect"] = Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
			_rooms.append(room)
	for raw in venue.get("tour", []):
		if raw is Dictionary:
			_tour_points.append(_vec3((raw as Dictionary).get("position", [])))
			_tour_labels.append(String((raw as Dictionary).get("label", "")))
	for index in range(1, _tour_points.size()):
		_tour_length += _tour_points[index - 1].distance_to(_tour_points[index])
	for raw in venue.get("capture_views", []):
		if raw is Dictionary:
			_capture_views.append((raw as Dictionary).duplicate(true))
	_environment_profile = venue.get("environment", {}).duplicate(true) if venue.get("environment", {}) is Dictionary else {}


func _setup_nodes() -> void:
	architecture = Node3D.new()
	architecture.name = "Architecture"
	add_child(architecture)
	collision_body = StaticBody3D.new()
	collision_body.name = "Collision"
	add_child(collision_body)
	anchors_root = Node3D.new()
	anchors_root.name = "Anchors"
	add_child(anchors_root)
	lighting = Node3D.new()
	lighting.name = "Lighting"
	add_child(lighting)
	placeholders = Node3D.new()
	placeholders.name = "Placeholders"
	add_child(placeholders)
	venue_signs = Node3D.new()
	venue_signs.name = "VenueSigns"
	add_child(venue_signs)
	theme_props = Node3D.new()
	theme_props.name = "ThemeProps"
	add_child(theme_props)
	anchor_debug_root = Node3D.new()
	anchor_debug_root.name = "AnchorDebug"
	anchor_debug_root.visible = false
	add_child(anchor_debug_root)


func _build_anchors() -> void:
	var used: Dictionary = {}
	var anchor_specs: Array = venue.get("anchors", [])
	for index in range(anchor_specs.size()):
		var raw: Variant = anchor_specs[index]
		if not raw is Dictionary:
			continue
		var spec: Dictionary = raw
		var anchor_id := String(spec.get("id", "anchor_%02d" % index))
		if used.has(anchor_id):
			push_error("[Venue] duplicate anchor id: " + anchor_id)
			continue
		used[anchor_id] = true
		var marker := Marker3D.new()
		marker.name = anchor_id
		marker.position = _vec3(spec.get("position", []))
		marker.rotation.y = deg_to_rad(float(spec.get("rotation_y_deg", 0.0)))
		marker.set_meta("kind", String(spec.get("kind", "plinth")))
		marker.set_meta("room", String(spec.get("room", "")))
		anchors_root.add_child(marker)
		anchors.append(marker)
	# Extra slots extend the authored anchors up to the 30-slot layout budget.
	# They live only in venue.json (markers are built here, not in the scene)
	# and are flagged "extra" so validation and tools can tell them apart.
	for raw in venue.get("extra_slots", []):
		if not raw is Dictionary:
			continue
		var spec: Dictionary = raw
		var slot_id := String(spec.get("id", ""))
		if slot_id.is_empty() or used.has(slot_id):
			push_error("[Venue] invalid/duplicate extra slot id: " + slot_id)
			continue
		used[slot_id] = true
		var marker := Marker3D.new()
		marker.name = slot_id
		marker.position = _vec3(spec.get("position", []))
		marker.rotation.y = deg_to_rad(float(spec.get("rotation_y_deg", 0.0)))
		marker.set_meta("kind", String(spec.get("kind", "plinth")))
		marker.set_meta("room", String(spec.get("room", "")))
		marker.set_meta("extra", true)
		anchors_root.add_child(marker)
		anchors.append(marker)


func _build_placeholders() -> void:
	for marker in anchors:
		var group := Node3D.new()
		group.name = "Placeholder_" + String(marker.name)
		# Static batting must never absorb the greybox: hide_all_placeholders()
		# can only switch nodes that are still in this container.
		group.set_meta("gate9_keep_separate", true)
		group.position = marker.position
		group.rotation = marker.rotation
		placeholders.add_child(group)
		var kind := String(marker.get_meta("kind", "plinth"))
		if kind == "wall":
			kit.box(group, "placeholder_panel", Vector3(0.0, 1.55, 0.04), Vector3(1.5, 1.1, 0.08), "canvas_light", false)
			kit.box(group, "placeholder_frame_top", Vector3(0.0, 2.12, 0.04), Vector3(1.66, 0.08, 0.12), "walnut", false)
			kit.box(group, "placeholder_frame_bottom", Vector3(0.0, 0.98, 0.04), Vector3(1.66, 0.08, 0.12), "walnut", false)
			kit.label(group, "placeholder_label", "展品", FONT, Vector3(0.0, 0.72, -0.03), 0.0, 42, 0.004, Color(0.9, 0.84, 0.72))
		elif kind == "vitrine":
			kit.box(group, "placeholder_base", Vector3(0.0, 0.45, 0.0), Vector3(1.2, 0.9, 1.2), "plinth_dark", false)
			kit.box(group, "placeholder_glass", Vector3(0.0, 1.65, 0.0), Vector3(1.15, 1.4, 1.15), "glass", false)
		else:
			kit.box(group, "placeholder_base", Vector3(0.0, 0.45, 0.0), Vector3(1.15, 0.9, 1.15), "plinth_white", false)
			kit.box(group, "placeholder_top", Vector3(0.0, 1.55, 0.0), Vector3(0.72, 1.3, 0.72), "canvas_light", false)
			kit.label(group, "placeholder_label", "展品", FONT, Vector3(0.0, 1.58, -0.38), 0.0, 42, 0.004, Color(0.2, 0.16, 0.12))


func _build_anchor_debug() -> void:
	for marker in anchors:
		var debug := Node3D.new()
		debug.name = "Debug_" + String(marker.name)
		debug.position = marker.position
		anchor_debug_root.add_child(debug)
		kit.box(debug, "marker", Vector3(0.0, 0.1, 0.0), Vector3(0.25, 0.2, 0.25), "emissive_soft", false)
		kit.label(debug, "label", String(marker.name), FONT, Vector3(0.0, 0.6, 0.0), 0.0, 28, 0.0035, Color(0.4, 0.9, 1.0))


func _validate_venue() -> void:
	var errors: Array[String] = []
	# Core authored anchors stay in the 10–15 quality band; extra slots raise
	# the total placement budget to 30 without weakening that gate.
	var extra_count := 0
	for marker in anchors:
		if marker.get_meta("extra", false):
			extra_count += 1
	var core_count := anchors.size() - extra_count
	if core_count < 10 or core_count > 15:
		errors.append("核心锚点数量必须 10–15，当前 %d" % core_count)
	if anchors.size() > 30:
		errors.append("锚点+扩展槽位总数不得超过 30，当前 %d" % anchors.size())
	var used: Dictionary = {}
	for marker in anchors:
		if used.has(String(marker.name)):
			errors.append("锚点重复：%s" % marker.name)
		used[String(marker.name)] = true
		if not _safe_bounds.has_point(Vector2(marker.position.x, marker.position.z)):
			errors.append("锚点超出安全范围：%s" % marker.name)
	if _tour_points.size() < 2:
		errors.append("动线少于 2 个点")
	if _capture_views.size() < 3:
		errors.append("验收相机少于 3 个")
	_anchor_validation = {
		"count": anchors.size(),
		"errors": errors,
		"tour_points": _tour_points.size(),
		"tour_length_m": _tour_length,
		"rooms": _rooms.size(),
	}
	for message in errors:
		push_error("[Venue] %s validation: %s" % [venue_id, message])


func _measure_meshes() -> Dictionary:
	var mesh_instances := 0
	var triangles := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		mesh_instances += 1
		var mesh := mesh_instance.mesh
		for surface_index in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index_value = arrays[Mesh.ARRAY_INDEX]
			var indices: PackedInt32Array = index_value if index_value is PackedInt32Array else PackedInt32Array()
			triangles += int((indices.size() if indices.size() > 0 else vertices.size()) / 3)
	return {
		"mesh_instances": mesh_instances,
		"triangles": triangles,
		"collision_shapes": collision_body.get_child_count(),
		"lights": lighting.get_child_count(),
		"lightmap": false,
		"lightmap_uv_meshes": 0,
		"lightmap_users": 0,
	}


func _vec3(raw: Variant) -> Vector3:
	if raw is Array and (raw as Array).size() >= 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO
