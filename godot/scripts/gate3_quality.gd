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
## WebGL2 是逐像素开销最贵的一档：分辨率缩放是浏览器里唯一线性买到填充率的
## 开关（MSAA/FXAA/TAA 在 Compatibility 下都不可用）。0.8 在 1080p 画布上等价
## 于 864p 渲染，肉眼几乎不可辨，帧时间却能降三成。
const WEB_MAX_RENDER_SCALE := 0.8
## Compatibility 没有烘焙 GI（LightmapGI 在 Web 上被跳过），场馆改用大量无阴影
## 补光来撑起明暗：museum 实测 114 盏。GL 前向渲染对每个片段遍历受影响的灯，
## 114 盏灯直接把帧时间顶到几百毫秒——而 Godot 的 HTTPRequest 由主循环泵动，
## 帧率一低，展览包下载就跟着掉到 0.3 MB/s，两件事互相锁死。所以 Web 只保留
## 能量×照射范围最大的一小批灯（gate3_essential 的灯不受限制）。
const COMPAT_LIGHT_CAP := {"high": 28, "medium": 20, "low": 12}


static func is_web() -> bool:
	return OS.has_feature("web")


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
	## Web 没有可信的 GPU 名字（get_video_adapter_name() 在浏览器里返回
	## WebKit/ANGLE 之类），按适配器猜档位只会猜错。浏览器统一从 medium 起步，
	## 观众仍可用 ?quality=high|medium|low 或 HUD 手动改。
	if is_web():
		return "medium"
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
	if not lightmap_available and String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
		# Compatibility (Web) has no LightmapGI bounce to fall back on: raise
		# the ambient term so interior surfaces keep their base exposure.
		ambient_scale *= 1.45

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
		if String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
			# Web / GLES3: TAA and FXAA are Forward+/Mobile only, and MSAA 2x
			# needs a depth/stencil resolve that several WebGL2 stacks reject
			# (glBlitFramebuffer errors) and that produces broken patches in the
			# frame. Rendering scale alone carries the Web quality ladder.
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.use_taa = false
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.scaling_3d_scale = minf(viewport.scaling_3d_scale, WEB_MAX_RENDER_SCALE)
		RenderingServer.directional_shadow_atlas_set_size(
			4096 if tier == "high" else (2048 if tier == "medium" else 1024),
			true
		)

	if environment != null:
		environment.ambient_light_energy = ambient_base * ambient_scale
		if String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
			# Keep the sky reflection source: disabling it left the polished
			# stair apron as a hard-edged dark rectangle (reflection-probe box
			# boundary with no environment term to blend against). The bright
			# sunlit patches on the walls come from the directional sun through
			# the south windows, not from the sky reflection.
			environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		if lightmap_available:
			# Gate 10: the Gate 3 bake already carries bounce, but its black
			# west-wing / stair-cheek corners only had the low default ambient.
			# Keep the bake and lift the floor of the ambient term.
			environment.ambient_light_energy = maxf(ambient_base, 0.85)
		environment.ssao_enabled = tier != "low"
		if String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
			# SSAO is a full-screen depth pass in GLES3 and costs several
			# milliseconds per frame; the Web build spends that budget on the
			# exhibit models instead. The room fills already carry the shading.
			environment.ssao_enabled = false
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

	if environment != null and String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
		# Compatibility 渲染器不实现 SSAO / SSIL / SSR / SDFGI，也不支持
		# LightmapGI。上面的赋值对 Web 是死配置：不显式关掉，_quality_report
		# 会报告一个从未生效的效果（性能面板也会骗人）。
		environment.ssao_enabled = false
		environment.ssil_enabled = false
		environment.ssr_enabled = false
		environment.sdfgi_enabled = false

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
		if String(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
			cap_compat_lights(lights, tier)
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
	var compat_renderer := String(RenderingServer.get_current_rendering_method()) == "gl_compatibility"
	var budget := int(SHADOW_BUDGET.get(tier, 12))
	# Compatibility only supports cube-map omni shadows, which costs six faces
	# per light; on the Web build the omni shadows are dropped and SSAO plus the
	# spot key lights carry the contact shading instead.
	var omni_cap := 0 if compat_renderer else int(OMNI_SHADOW_CAP.get(tier, 4))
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


static func cap_compat_lights(lights: Array, tier: String) -> Dictionary:
	## Compatibility（Web/GLES3）灯光预算：只留能量×照射范围最大的一批可见。
	## 返回 {"kept": int, "hidden": int} 便于日志核对。
	var cap := int(COMPAT_LIGHT_CAP.get(tier, 20))
	var kept: Array = []
	var ranked: Array = []
	for raw in lights:
		var light := raw as Light3D
		if light == null or not is_instance_valid(light):
			continue
		if light is DirectionalLight3D:
			# 太阳与全局补光只影响一次着色，不占预算。
			kept.append(light)
			continue
		if bool(light.get_meta("gate3_essential", false)):
			kept.append(light)
			continue
		ranked.append(light)
	ranked.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return _light_weight(a) > _light_weight(b)
	)
	var hidden := 0
	for light in ranked:
		if kept.size() < cap:
			kept.append(light)
			light.visible = true
			continue
		light.visible = false
		light.shadow_enabled = false
		hidden += 1
	return {"kept": kept.size(), "hidden": hidden}


static func _light_weight(light: Light3D) -> float:
	var reach := 10.0
	if light is OmniLight3D:
		reach = (light as OmniLight3D).omni_range
	elif light is SpotLight3D:
		reach = (light as SpotLight3D).spot_range
	return light.light_energy * maxf(reach, 1.0)


static func _has_lightmap(museum: Node3D) -> bool:
	if museum == null:
		return false
	for node in museum.find_children("*", "LightmapGI", true, false):
		var lightmap := node as LightmapGI
		if lightmap != null and lightmap.light_data != null:
			return true
	return false