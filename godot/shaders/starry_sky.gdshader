shader_type sky;
render_mode use_debanding;

uniform vec3 zenith_color : source_color = vec3(0.006, 0.012, 0.040);
uniform vec3 horizon_color : source_color = vec3(0.018, 0.030, 0.075);
uniform vec3 nebula_color : source_color = vec3(0.025, 0.055, 0.12);
uniform float star_density = 0.9965;
uniform float star_brightness = 1.55;
uniform float nebula_strength = 0.34;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = clamp(d.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = mix(horizon_color, zenith_color, pow(up, 1.45));

	// Milky-way-like diagonal band, broken into fine grain.
	float band = exp(-pow((d.y - 0.08 + d.x * 0.16) / 0.30, 2.0));
	float grain = hash13(floor(d * 210.0));
	float fine = hash13(floor(d * 620.0));
	col += nebula_color * band * nebula_strength * (0.36 + 0.48 * grain + 0.16 * fine);

	// Two star layers on a stable spherical grid. The near layer uses larger
	// cells/point radii so stars remain legible at 1600x900 and in motion.
	for (int layer = 0; layer < 2; layer++) {
		float scale = layer == 0 ? 120.0 : 250.0;
		float threshold = layer == 0 ? star_density : 0.9972;
		vec3 grid = floor(d * scale);
		float n = hash13(grid + vec3(float(layer) * 19.7));
		if (n > threshold) {
			vec3 cell = fract(d * scale) - 0.5;
			float radius = layer == 0 ? 0.30 : 0.20;
			float star = 1.0 - smoothstep(0.0, radius, length(cell));
			float sparkle = 0.55 + 0.45 * hash13(grid + vec3(7.1, 2.3, 5.7));
			col += vec3(0.72, 0.82, 1.0) * star * sparkle * star_brightness * 1.25;
		}
	}
	COLOR = col;
}
