extends RefCounted
class_name GISupports
## Gate 10: venue-wide GI support pass (data-driven, no per-venue code).
##
## The Gate 9 venues were lit only by direct lamps + a flat ambient term. Every
## surface outside a lamp pool fell back to ambient, and metals/polished floors
## had no local reflection (the sky panorama is not visible indoors). This pass
## adds two structural light sources to each room at build time:
##
##   1) one box-projected ReflectionProbe per room (interior = true,
##      UPDATE_ONCE). This gives metallic / glossy / near-black PBR surfaces a
##      local environment term so they stop rendering as mathematically black.
##   2) one to three shadowless warm OmniLight3D room fills, placed at
##      mid-height so the SAME light reaches the floor AND the ceiling. Large
##      halls get 2-3 fills spread along the long axis so no lamp pool is more
##      than a few metres from the next one.
##
## Everything is derived from the venue.json "rooms" bounds. Rooms without an
## explicit ceiling_y get a height estimate from their floor area (the themed
## venues do not record ceiling heights); explicit floor_y / ceiling_y (campus,
## museum) win. This is intentionally a structural pass: it does not tune any
## exposure / ambient / sun value.
##
## Cost: probes update once at load; fills are shadowless omnis (the existing
## Gate 7 shadow budget is unchanged). Draw calls are unaffected.

const FILL_GROUP := "gate10_room_fill"
const WARM := Color(1.0, 0.93, 0.82)
const MIN_AREA := 6.0


static func build(
	venue_root: Node3D,
	venue: Dictionary,
	lighting: Node3D,
	options: Dictionary = {}
) -> Dictionary:
	var stats := {"rooms": 0, "probes": 0, "fills": 0}
	if venue_root == null or lighting == null:
		return stats
	var energy_scale := float(options.get("energy_scale", 1.0))
	var probe_scale := float(options.get("probe_scale", 1.0))
	# Per-venue multiplier from venue.json ("gi_supports"). Bright venues such
	# as gallery/modern need a smaller fill contribution than the night venues,
	# otherwise the added room fills clip the white walls.
	var per_venue: Dictionary = venue.get("gi_supports", {}) if venue.get("gi_supports", {}) is Dictionary else {}
	energy_scale *= float(per_venue.get("energy_scale", 1.0))
	probe_scale *= float(per_venue.get("probe_scale", 1.0))
	for raw in venue.get("rooms", []):
		if not raw is Dictionary:
			continue
		var room: Dictionary = raw
		var bounds: Array = room.get("bounds", [])
		if bounds.size() != 4:
			continue
		var x0 := float(bounds[0])
		var z0 := float(bounds[1])
		var x1 := float(bounds[2])
		var z1 := float(bounds[3])
		var width := absf(x1 - x0)
		var depth := absf(z1 - z0)
		var area := width * depth
		if width < 2.0 or depth < 2.0 or area < MIN_AREA:
			continue
		var floor_y := float(room.get("floor_y", 0.0))
		var ceiling_y := float(room.get("ceiling_y", 0.0))
		var explicit_ceiling := ceiling_y > floor_y + 1.2
		var height := (ceiling_y - floor_y) if explicit_ceiling else _estimate_height(area)
		height = clampf(height, 2.8, 14.0)
		var center := Vector3(
			(x0 + x1) * 0.5,
			floor_y + height * 0.55,
			(z0 + z1) * 0.5
		)
		var size := Vector3(width, height, depth)
		stats["rooms"] += 1
		_add_probe(venue_root, room, center, size, probe_scale, stats)
		_add_fills(lighting, room, center, size, energy_scale, stats)
	return stats


## Floor-area based ceiling estimate for venues without explicit ceiling_y.
static func _estimate_height(area: float) -> float:
	if area < 30.0:
		return 3.2
	if area < 80.0:
		return 3.8
	if area < 160.0:
		return 5.0
	if area < 320.0:
		return 7.0
	if area < 600.0:
		return 9.0
	return 11.0


static func _add_probe(
	venue_root: Node3D,
	room: Dictionary,
	center: Vector3,
	size: Vector3,
	scale_value: float,
	stats: Dictionary
) -> void:
	var probe := ReflectionProbe.new()
	probe.name = "gi_probe_" + String(room.get("id", "room"))
	probe.position = center
	probe.size = size * scale_value
	probe.interior = true
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.enable_shadows = false
	probe.max_distance = maxf(size.x, size.z) * 1.1
	probe.blend_distance = 0.5
	venue_root.add_child(probe)
	stats["probes"] += 1


static func _add_fills(
	lighting: Node3D,
	room: Dictionary,
	center: Vector3,
	size: Vector3,
	energy_scale: float,
	stats: Dictionary
) -> void:
	var room_id := String(room.get("id", "room"))
	var area := size.x * size.z
	var diagonal := Vector2(size.x, size.z).length()
	var count := 1
	if area > 250.0:
		count = 2
	if area > 600.0:
		count = 3
	var energy := clampf(1.9 + sqrt(area) * 0.23, 2.6, 7.6) * energy_scale
	var range_m := clampf(diagonal * 0.95, 8.0, 34.0)
	var long_axis := Vector3(size.x, 0.0, 0.0) if size.x >= size.z else Vector3(0.0, 0.0, size.z)
	for index in range(count):
		var offset := 0.0
		if count > 1:
			offset = (float(index) + 0.5) / float(count) - 0.5
		var light := OmniLight3D.new()
		light.name = "gi_fill_%s_%d" % [room_id, index]
		light.position = center + long_axis * (offset * 0.55)
		light.light_energy = energy
		light.omni_range = range_m
		light.omni_attenuation = 1.0
		light.light_color = WARM
		light.light_specular = 0.12
		light.shadow_enabled = false
		light.add_to_group(FILL_GROUP)
		lighting.add_child(light)
		stats["fills"] += 1
	# Tall rooms (double-height halls, atria, stair wells): the mid-height fill
	# is too far from the soffit/ring structure above, so their ceilings stayed
	# black. Add one dim ceiling fill near the top of the room.
	if size.y >= 5.5:
		var ceiling := OmniLight3D.new()
		ceiling.name = "gi_ceiling_fill_%s" % room_id
		var top_y := float(room.get("floor_y", 0.0)) + size.y * 0.90
		ceiling.position = Vector3(center.x, top_y, center.z)
		ceiling.light_energy = clampf(1.2 + sqrt(area) * 0.10, 1.6, 3.6) * energy_scale
		ceiling.omni_range = clampf(diagonal * 0.75, 9.0, 26.0)
		ceiling.omni_attenuation = 1.0
		ceiling.light_color = WARM
		ceiling.light_specular = 0.08
		ceiling.shadow_enabled = false
		ceiling.add_to_group(FILL_GROUP)
		lighting.add_child(ceiling)
		stats["fills"] += 1