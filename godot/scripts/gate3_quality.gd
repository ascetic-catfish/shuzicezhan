extends RefCounted
class_name Gate3Quality
## Quality presets and the Gate 7 art-direction pass.
##
## high   - discrete GPU / target 60 fps at 1080p render scale 1.0
## medium - weaker dGPU / integrated; 0.9 render scale, cheaper post
## low    - integrated GPU fallback; 0.72 render scale, sun shadow only
##
## Gate 7 additions: shadow budget for interior lights (Gate 4 venues have no
## baked lightmap, so shadowless point lights made every prop look pasted on),
## per-venue colour grading, SDFGI opt-in, and stronger SSAO/SSIL contact
## darkening. The Gate 3 museum keeps its baked LightmapGI behaviour.

const LEVELS := ["high", "medium", "low"]
const LABELS := {"high": "高", "medium": "中", "low": "低"}

const AMBIENT_SCALE := {"high": 1.0, "medium": 1.0, "low": 1.15}
const SHADOW_BUDGET := {"high": 12, "medium": 8, "low": 4}
const OMNI_SHADOW_CAP := {"high": 4, "medium": 2, "low": 1}


static func normalize(value: String) -> String:
	var lowered := value.strip_edges().to_lower()
	if lowered in LEVELS:
		return lowered
	return ""


static func next_level(current: String) -> String:
	var index := LEVELS.find(current)
	if index < 0:
		return "high"
	return LEVELS[(index + 1) % LEVELS.size()]


static func auto_level() -> String:
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	for marker in ["intel", "uhd graphics", "iris", "radeon(tm) graphics", "radeon graphics", "vega"]:
		if marker in adapter:
			return "low"
	for marker in ["rtx", "gtx", "radeon rx", "arc a"]:
		if marker in adapter:
			return "high"
	return "medium"


static func label_for(level: String) -> String:
	return String(LABELS.get(level, level))


static func apply(
	level: String,
	viewport: Viewport,
	environment: Environment,
	sun: DirectionalLight3D,
	museum: Node3D,
	ambient_base: float,
	venue_profile: Dictionary = {}
) -> Dictionary:
	var tier := normalize(level)
	if tier.is_empty():
		tier = "high"
	var lightmap_available := _has_lightmap(museum)
	var profile := venue_profile
	var is_themed_venue := not profile.is_empty()
	var lights_visible := 0
	var lights_total := 0
	var shadow_lights := 0
	var ambient_scale := float(AMBIENT_SCALE.get(tier, 1.0))
	if lightmap_available:
		# The museum already has baked bounce; do not darken it further.
		ambient_scale = 1.0

	if viewport != null:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.use_taa = false
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		match tier:
			"high":
				viewport.scaling_3d_scale = 1.0
				viewport.msaa_3d = Viewport.MSAA_2X
				viewport.use_taa = true
			"medium":
				viewport.scaling_3d_scale = 0.9
				viewport.msaa_3d = Viewport.MSAA_2X
				viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			"low":
				viewport.scaling_3d_scale = 0.72
				viewport.msaa_3d = Viewport.MSAA_DISABLED
		RenderingServer.directional_shadow_atlas_set_size(
			4096 if tier == "high" else (2048 if tier == "medium" else 1024),
			true
		)

	if environment != null:
		environment.ambient_light_energy = ambient_base * ambient_scale
		if lightmap_available:
			# Gate 10: the Gate 3 bake already carries bounce, but its black
			# west-wing / stair-cheek corners only had the low default ambient.
			# Keep the bake and lift the floor of the ambient term.
			environment.ambient_light_energy = maxf(ambient_base, 0.85)
		environment.ssao_enabled = tier != "low"
		environment.ssao_radius = 0.9
		environment.ssao_intensity = 1.1
		environment.ssao_power = 1.2
		environment.ssao_detail = 0.5
		environment.ssao_horizon = 0.03
		environment.ssao_sharpness = 0.95
		environment.ssao_light_affect = 0.08
		# Screen-space indirect/reflections were disabled for the Gate 4 venues;
		# with the higher-contrast lighting they are worth the frame time.
		environment.ssil_enabled = bool(profile.get("ssil", tier != "low")) and tier != "low"
		environment.ssil_radius = 2.0
		environment.ssil_intensity = 1.2
		environment.ssil_sharpness = 0.95
		environment.ssil_normal_rejection = 1.0
		environment.ssr_enabled = bool(profile.get("ssr", tier == "high")) and tier != "low"
		if lightmap_available:
			# Gate 8: only the Gate 3 museum takes this branch. Its polished wood
			# floor picked up a screen-space mirror of the skylight/windows (the
			# west-wing vertical smear) that the baked LightmapGI already handles
			# correctly, so SSR stays off for lightmapped venues. Themed venues
			# keep their own venue.json ssr flag, untouched.
			environment.ssr_enabled = false
		environment.ssr_max_steps = 56 if tier == "high" else 32
		environment.sdfgi_enabled = bool(profile.get("sdfgi", true)) and tier != "low" and not lightmap_available
		if environment.sdfgi_enabled:
			# Gate 10: SDFGI is the structural indirect-light source for the
			# themed venues. It also bounces emissive fixtures, which is what
			# makes the light strips / lanterns light the room instead of only
			# themselves. Enabled at high AND medium (medium uses 3 cascades).
			environment.sdfgi_use_occlusion = true
			environment.sdfgi_read_sky_light = true
			environment.sdfgi_cascades = 4 if tier == "high" else 3
			environment.sdfgi_min_cell_size = 0.12
			environment.sdfgi_energy = 1.0
			environment.sdfgi_normal_bias = 1.0
			environment.sdfgi_probe_bias = 1.0
		environment.volumetric_fog_enabled = false
		environment.glow_enabled = true
		environment.glow_intensity = 0.14
		environment.glow_bloom = 0.004
		environment.glow_hdr_threshold = 1.5
		environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		environment.fog_enabled = true
		environment.fog_light_energy = float(profile.get("fog_light", 0.22))
		environment.fog_aerial_perspective = 0.14
		environment.fog_sky_affect = 0.06
		environment.fog_sun_scatter = 0.16
		var fog_default := 0.0007 if tier == "high" else (0.0005 if tier == "medium" else 0.00035)
		environment.fog_density = float(profile.get("fog_density", fog_default))
		if is_themed_venue:
			environment.adjustment_enabled = true
			environment.adjustment_brightness = float(profile.get("grade_brightness", 1.0))
			environment.adjustment_contrast = float(profile.get("grade_contrast", 1.08))
			environment.adjustment_saturation = float(profile.get("grade_saturation", 0.94))
		if environment.sky != null:
			match tier:
				"high":
					environment.sky.radiance_size = Sky.RADIANCE_SIZE_256
				"medium":
					environment.sky.radiance_size = Sky.RADIANCE_SIZE_128
				"low":
					environment.sky.radiance_size = Sky.RADIANCE_SIZE_64

	if sun != null:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = (
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if tier == "high" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		)
		sun.directional_shadow_max_distance = 95.0 if tier == "high" else (65.0 if tier == "medium" else 42.0)
		sun.shadow_bias = 0.04 if tier != "low" else 0.055
		sun.shadow_normal_bias = 1.4 if tier != "low" else 2.0

	if museum != null:
		var lights: Array = []
		for node in museum.find_children("*", "Light3D", true, false):
			var light := node as Light3D
			if light == null:
				continue
			lights.append(light)
			lights_total += 1
		if lightmap_available:
			_apply_baked_venue_lighting(lights, tier)
		else:
			_apply_shadow_budget(lights, tier)
		for light in lights:
			if light.visible:
				lights_visible += 1
			if light.shadow_enabled:
				shadow_lights += 1

	return {
		"quality": tier,
		"label": label_for(tier),
		"lightmap_available": lightmap_available,
		"render_scale": viewport.scaling_3d_scale if viewport != null else 1.0,
		"msaa": viewport.msaa_3d if viewport != null else 0,
		"taa": viewport.use_taa if viewport != null else false,
		"ssao": environment.ssao_enabled if environment != null else false,
		"ssil": environment.ssil_enabled if environment != null else false,
		"ssr": environment.ssr_enabled if environment != null else false,
		"sdfgi": environment.sdfgi_enabled if environment != null else false,
		"volumetric_fog": environment.volumetric_fog_enabled if environment != null else false,
		"fog_density": environment.fog_density if environment != null else 0.0,
		"ambient_energy": environment.ambient_light_energy if environment != null else 0.0,
		"grade": {
			"brightness": environment.adjustment_brightness if environment != null else 1.0,
			"contrast": environment.adjustment_contrast if environment != null else 1.0,
			"saturation": environment.adjustment_saturation if environment != null else 1.0,
		},
		"lights_total": lights_total,
		"lights_visible": lights_visible,
		"shadow_lights": shadow_lights,
	}


static func _apply_baked_venue_lighting(lights: Array, tier: String) -> void:
	## Gate 3 museum baseline: keep the original shadow policy so the baked
	## lightmap renders do not regress.
	for raw in lights:
		var light := raw as Light3D
		if light == null:
			continue
		var is_fill := light.is_in_group("gate3_fill_light")
		var is_accent := light.is_in_group("gate3_accent_light")
		var default_shadow := bool(light.get_meta("gate3_default_shadow", false))
		var essential := bool(light.get_meta("gate3_essential", false))
		if tier == "low" and is_fill and not essential:
			light.visible = false
		else:
			light.visible = true
		if light is SpotLight3D:
			var spot := light as SpotLight3D
			if is_accent:
				spot.shadow_enabled = false
			elif default_shadow:
				spot.shadow_enabled = tier == "high"
			else:
				spot.shadow_enabled = false
		elif light is OmniLight3D:
			(light as OmniLight3D).shadow_enabled = false


static func _apply_shadow_budget(lights: Array, tier: String) -> void:
	## Pick the highest-impact interior lights and let only those cast shadows.
	## Omni shadow maps are six faces each, so the cap stays low; spot lights are
	## much cheaper and read as directed architecture lighting.
	var budget := int(SHADOW_BUDGET.get(tier, 12))
	var omni_cap := int(OMNI_SHADOW_CAP.get(tier, 4))
	var candidates: Array = []
	for raw in lights:
		var light := raw as Light3D
		if light == null:
			continue
		light.visible = true
		light.shadow_enabled = false
		if light is DirectionalLight3D:
			continue
		var light_range := 10.0
		if light is OmniLight3D:
			light_range = (light as OmniLight3D).omni_range
		elif light is SpotLight3D:
			light_range = (light as SpotLight3D).spot_range
		var weight := light.light_energy * maxf(light_range, 1.0)
		if light is SpotLight3D:
			weight *= 1.6
		candidates.append({"light": light, "weight": weight})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["weight"]) > float(b["weight"])
	)
	var chosen := 0
	var omni_chosen := 0
	for raw in candidates:
		if chosen >= budget:
			break
		var light := raw["light"] as Light3D
		if light is OmniLight3D:
			if omni_chosen >= omni_cap:
				continue
			omni_chosen += 1
			var omni := light as OmniLight3D
			omni.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
			omni.shadow_bias = 0.06
			omni.shadow_normal_bias = 2.2
			omni.shadow_blur = 1.4
		elif light is SpotLight3D:
			var spot := light as SpotLight3D
			spot.shadow_bias = 0.04
			spot.shadow_normal_bias = 1.6
			spot.shadow_blur = 1.2
		light.shadow_enabled = true
		chosen += 1


static func _has_lightmap(museum: Node3D) -> bool:
	if museum == null:
		return false
	for node in museum.find_children("*", "LightmapGI", true, false):
		var lightmap := node as LightmapGI
		if lightmap != null and lightmap.light_data != null:
			return true
	return false