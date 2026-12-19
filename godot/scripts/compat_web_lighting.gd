extends RefCounted
class_name CompatWebLighting
## Compatibility (WebGL2) lighting replacement for the museum and the themed venues.
##
## The Compatibility renderer cannot use LightmapGI, SDFGI, SSIL or screen-space
## reflections, and its box-projected ReflectionProbe renders from an all-black
## cubemap (polished floors then mirror a hard-edged black rectangle). The venues
## normally rely on those systems for their bounce term, so the Web build needs a
## cheap stand-in:
##
##   * drop every ReflectionProbe (glossy surfaces fall back to the sky source),
##   * boost the existing shadowless room fills,
##   * add one low "floor bounce" omni per room so surfaces between lamp pools
##     keep the gradient the baked/Nine GI used to provide.
##
## Everything here is shadowless on purpose: cube-map omni shadows are expensive
## in GLES3, and SSAO still runs on top for contact darkening.

const FILL_GAIN := 1.85
const BOUNCE_ENERGY_BASE := 1.9
const BOUNCE_ENERGY_AREA := 0.045
const BOUNCE_ENERGY_MAX := 3.2
const BOUNCE_RANGE_MIN := 10.0
const BOUNCE_RANGE_MAX := 18.0
const WARM := Color(1.0, 0.89, 0.75)


static func is_compat() -> bool:
	return String(RenderingServer.get_current_rendering_method()) == "gl_compatibility"


static func apply(
	venue_root: Node3D,
	venue: Dictionary,
	lighting: Node3D,
	options: Dictionary = {}
) -> Dictionary:
	var stats := {"probes_removed": 0, "fills_boosted": 0, "bounces": 0}
	if venue_root == null or lighting == null or not is_compat():
		return stats

	for node in venue_root.find_children("*", "ReflectionProbe", true, false):
		node.queue_free()
		stats["probes_removed"] += 1

	var gain := float(options.get("fill_gain", FILL_GAIN))
	var fill_groups: Array = options.get("fill_groups", ["gate3_fill_light", "gate10_room_fill"])
	for node in lighting.get_children():
		var omni := node as OmniLight3D
		if omni == null:
			continue
		var matched := false
		for group_name in fill_groups:
			if omni.is_in_group(String(group_name)):
				matched = true
				break
		if not matched:
			continue
		omni.light_energy *= gain
		omni.light_specular = maxf(omni.light_specular, 0.2)
		stats["fills_boosted"] += 1

	var custom: Array = options.get("bounce_points", [])
	if not custom.is_empty():
		for spec in custom:
			_add_bounce(
				lighting,
				String(spec.get("name", "compat_bounce")),
				spec.get("pos", Vector3.ZERO),
				float(spec.get("energy", 2.2)),
				float(spec.get("range", 14.0)),
				spec.get("color", WARM)
			)
			stats["bounces"] += 1
	else:
		for spec in _room_bounce_points(venue):
			_add_bounce(
				lighting,
				String(spec["name"]),
				spec["pos"],
				float(spec["energy"]),
				float(spec["range"]),
				WARM
			)
			stats["bounces"] += 1
	return stats


## One low bounce light at the centre of every room recorded in venue.json.
static func _room_bounce_points(venue: Dictionary) -> Array:
	var points: Array = []
	var index := 0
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
		if width < 2.5 or depth < 2.5:
			continue
		var floor_y := float(room.get("floor_y", 0.0))
		var area := width * depth
		var diagonal := Vector2(width, depth).length()
		points.append({
			"name": "compat_bounce_%s" % String(room.get("id", "room_%d" % index)),
			"pos": Vector3((x0 + x1) * 0.5, floor_y + 1.75, (z0 + z1) * 0.5),
			"energy": clampf(BOUNCE_ENERGY_BASE + sqrt(area) * BOUNCE_ENERGY_AREA, 1.5, BOUNCE_ENERGY_MAX),
			"range": clampf(diagonal * 0.75, BOUNCE_RANGE_MIN, BOUNCE_RANGE_MAX),
		})
		index += 1
	return points


static func _add_bounce(
	lighting: Node3D,
	node_name: String,
	position: Vector3,
	energy: float,
	range_m: float,
	color: Color
) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = position
	light.light_color = color
	light.light_energy = energy * 0.62
	light.omni_range = range_m
	light.omni_attenuation = 1.4
	light.light_specular = 0.0
	light.shadow_enabled = false
	light.add_to_group("compat_bounce_light")
	lighting.add_child(light)
	return light