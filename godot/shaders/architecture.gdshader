shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// World-space triplanar architecture shader (Gate 7).
//
// Replaces the built-in BaseMaterial3D triplanar setup with an explicit one so
// the CC0 Poly Haven PBR sets can gain the detail that kills the "plastic,
// repeating" read:
//   * low-frequency 3D value-noise macro variation (albedo +-macro_variation,
//     roughness +-0.1) that breaks up tiling without any UV dependency;
//   * a wall-base grime gradient driven by world height (0..grime_height);
//   * 1.2 m class panel joints on large walls (square grid on floors) with a
//     thin dark slot and a small normal groove, faded out by pixel footprint so
//     they never shimmer at distance.
//
// Mapping contract matches the old StandardMaterial3D material library exactly:
//   uv = world_pos / world_size
// so a floor that used to repeat every 2.6 m still repeats every 2.6 m.
//
// Texture sampling budget: albedo 3 + normal 3 + roughness 3 + AO 1 = 10
// samples per pixel, under the <= 12 limit. No SDFs, no loops.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint : source_color = vec4(1.0);
uniform float world_size = 2.0;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.85;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.0;
uniform float specular_base : hint_range(0.0, 1.0) = 0.5;
uniform float normal_strength : hint_range(0.0, 4.0) = 1.0;
uniform float ao_strength : hint_range(0.0, 2.0) = 1.0;
uniform float ao_light_affect : hint_range(0.0, 1.0) = 0.2;

// Macro variation: two octaves of 3D value noise in world space.
uniform float macro_variation : hint_range(0.0, 0.5) = 0.06;
uniform float macro_roughness : hint_range(0.0, 0.4) = 0.10;
uniform float macro_scale : hint_range(0.01, 2.0) = 0.20;

// Wall-base grime.
uniform float grime_amount : hint_range(0.0, 1.0) = 0.0;
uniform float grime_height = 0.9;
uniform vec4 grime_color : source_color = vec4(0.185, 0.160, 0.135, 1.0);
uniform float grime_roughness : hint_range(0.0, 0.5) = 0.14;

// Panel joints. panel_size <= 0 disables the feature.
uniform float panel_size = 0.0;
uniform float panel_seam = 0.006;
uniform float panel_darken : hint_range(0.0, 0.8) = 0.16;
uniform float panel_roughness : hint_range(0.0, 0.5) = 0.10;
uniform float panel_normal = 0.22;
uniform float panel_wall_aspect = 2.0;
// Opt-in self-illumination (default 0 = off): ceiling soffits use it to keep an
// even base brightness under the per-object light limits of the Web renderer.
uniform float emission_energy = 0.0;
uniform vec4 emission_tint : source_color = vec4(1.0);

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

// Godot VRAM-compresses imported normal maps to two channels (RG) and the
// built-in renderer reconstructs Z for them. A custom shader has to do the same;
// sampling .b on those textures would return 0 and flip every normal inwards.
vec3 decode_normal(vec2 encoded_xy) {
	vec2 xy = encoded_xy * 2.0 - 1.0;
	float z = sqrt(max(0.0, 1.0 - dot(xy, xy)));
	return normalize(vec3(xy * normal_strength, z));
}

// Two octaves, normalised to 0..1. Used for the macro albedo/roughness breakup
// and (at a finer, vertically stretched scale) for grime edges.
float macro_noise(vec3 world_pos) {
	float n = value_noise3(world_pos * macro_scale);
	n += 0.5 * value_noise3(world_pos * macro_scale * 2.7 + vec3(17.3, 5.1, 9.7));
	return n / 1.5;
}

void fragment() {
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 axis = abs(world_normal);

	vec3 blend = pow(axis, vec3(4.0));
	blend /= max(dot(blend, vec3(1.0)), 1e-4);

	float inv_size = 1.0 / max(world_size, 0.01);
	vec2 uv_x = world_pos.zy * inv_size;
	vec2 uv_y = world_pos.xz * inv_size;
	vec2 uv_z = world_pos.xy * inv_size;

	// --- Albedo: three projections blended by the dominant world axis. -------
	vec3 albedo = texture(albedo_tex, uv_x).rgb * blend.x;
	albedo += texture(albedo_tex, uv_y).rgb * blend.y;
	albedo += texture(albedo_tex, uv_z).rgb * blend.z;
	albedo *= tint.rgb;

	// --- Normal: approximate per-projection TBN, rebuilt in world space. ----
	vec3 n_x = decode_normal(texture(normal_tex, uv_x).xy);
	vec3 n_y = decode_normal(texture(normal_tex, uv_y).xy);
	vec3 n_z = decode_normal(texture(normal_tex, uv_z).xy);
	// x projection: tangent +Z, bitangent +Y; y projection: tangent +X,
	// bitangent -Z; z projection: tangent +X, bitangent +Y. The sign terms keep
	// back-facing projections from flipping the detail.
	vec3 w_x = vec3(n_x.z * sign(world_normal.x), n_x.y, n_x.x);
	vec3 w_y = vec3(n_y.x, n_y.z * sign(world_normal.y), -n_y.y * sign(world_normal.y));
	vec3 w_z = vec3(n_z.x, n_z.y * sign(world_normal.z), n_z.z * sign(world_normal.z));
	vec3 detail_normal = normalize(w_x * blend.x + w_y * blend.y + w_z * blend.z);

	// --- Roughness / AO ------------------------------------------------------
	float rough_tex = texture(roughness_tex, uv_x).g * blend.x;
	rough_tex += texture(roughness_tex, uv_y).g * blend.y;
	rough_tex += texture(roughness_tex, uv_z).g * blend.z;
	float roughness_value = roughness_base * rough_tex;

	vec2 ao_uv = axis.x > axis.y && axis.x > axis.z ? uv_x : (axis.y > axis.z ? uv_y : uv_z);
	float ao = texture(ao_tex, ao_uv).r * ao_strength;

	// --- Macro variation: no UV, so it survives any tiling. ------------------
	float macro = macro_noise(world_pos) - 0.5;
	albedo *= 1.0 + macro * 2.0 * macro_variation;
	roughness_value += macro * 2.0 * macro_roughness;

	// --- Wall-base grime -----------------------------------------------------
	if (grime_amount > 0.0) {
		float wall_mask = 1.0 - smoothstep(0.35, 0.75, axis.y);
		float floor_mask = smoothstep(0.35, 0.75, axis.y);
		float height = max(grime_height, 0.05);
		float height_fade = 1.0 - smoothstep(0.0, height, world_pos.y);
		height_fade *= height_fade;
		vec3 breakup_pos = world_pos * vec3(1.7, 0.55, 1.7) + vec3(31.0, 7.0, 13.0);
		float breakup = 0.55 + 0.90 * value_noise3(breakup_pos);
		float grime_wall = wall_mask * height_fade * breakup;
		// Floors cannot use a height gradient (they sit on y = 0), so they get
		// broad mottling instead of a hard edge.
		float low_mask = 1.0 - smoothstep(0.0, 0.3, world_pos.y);
		float grime_floor = floor_mask * low_mask * (0.22 + 0.45 * breakup) * 0.55;
		float grime = clamp(grime_wall + grime_floor, 0.0, 1.0) * grime_amount;
		albedo = mix(albedo, grime_color.rgb, clamp(grime * 0.75, 0.0, 1.0));
		roughness_value += grime * grime_roughness;
		ao *= 1.0 - grime * 0.35;
	}

	// --- Panel joints --------------------------------------------------------
	if (panel_size > 0.0) {
		vec2 plane_uv;
		vec3 tangent_u;
		vec3 tangent_v;
		if (axis.x >= axis.y && axis.x >= axis.z) {
			plane_uv = world_pos.zy;
			tangent_u = vec3(0.0, 0.0, 1.0);
			tangent_v = vec3(0.0, 1.0, 0.0);
		} else if (axis.y >= axis.z) {
			plane_uv = world_pos.xz;
			tangent_u = vec3(1.0, 0.0, 0.0);
			tangent_v = vec3(0.0, 0.0, 1.0);
		} else {
			plane_uv = world_pos.xy;
			tangent_u = vec3(1.0, 0.0, 0.0);
			tangent_v = vec3(0.0, 1.0, 0.0);
		}
		bool is_wall = axis.y < max(axis.x, axis.z);
		vec2 spacing = is_wall ? vec2(panel_size, panel_size * panel_wall_aspect) : vec2(panel_size);
		vec2 q = plane_uv / spacing;
		vec2 fraction = fract(q + 0.5) - 0.5;
		vec2 dist = abs(fraction) * spacing;
		vec2 away = sign(fraction);
		float field = min(dist.x, dist.y);
		float footprint = max(fwidth(field), 1e-5);
		// Fade the joint out once one pixel covers ~1.5% of a panel: kills the
		// aliasing/shimmer of a sub-pixel dark line at long distances.
		float seam_fade = 1.0 - smoothstep(panel_size * 0.003, panel_size * 0.015, footprint);
		float half_width = max(panel_seam * 0.5, 1e-4);
		float seam = (1.0 - smoothstep(half_width, half_width + footprint * 1.5, field)) * seam_fade;
		float groove = (1.0 - smoothstep(0.0, max(panel_seam * 5.0, 0.02), field)) * seam_fade;
		albedo *= 1.0 - seam * panel_darken;
		roughness_value += seam * panel_roughness;
		ao *= 1.0 - seam * 0.35;
		vec2 tilt = -away * (groove * panel_normal * 0.10);
		vec3 groove_normal = dist.x < dist.y ? tangent_u * tilt.x : tangent_v * tilt.y;
		detail_normal = normalize(detail_normal + groove_normal);
	}

	ALBEDO = clamp(albedo, 0.0, 1.0);
	EMISSION = clamp(albedo, 0.0, 1.0) * emission_tint.rgb * emission_energy;
	ROUGHNESS = clamp(roughness_value, 0.03, 1.0);
	METALLIC = clamp(metallic_base, 0.0, 1.0);
	SPECULAR = clamp(specular_base, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(detail_normal, 0.0)).xyz);
	AO = clamp(ao, 0.0, 1.0);
	AO_LIGHT_AFFECT = clamp(ao_light_affect, 0.0, 1.0);
}