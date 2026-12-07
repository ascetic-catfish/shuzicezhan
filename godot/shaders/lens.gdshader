shader_type canvas_item;
render_mode blend_mix;

// Gate 7 lens pass: very restrained photographic post-processing on top of the
// Forward+ frame, below the HUD.
//
//  * soft corner vignette (no hard ring, no clipping)
//  * fine animated film grain that also dithers low-light gradients so they do
//    not band on 8-bit output
//  * a trace of radial chromatic aberration that only exists at the frame edges
//
// The defaults are deliberately small: an A/B screenshot should read as "better
// lighting", not "someone put a filter on it".

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
// Gate 8: the Gate 7 corner vignette (0.32) read as a heavy dark frame on the
// Chinese venue and pulled attention away from the exhibits, so it is lowered by
// ~22% (0.25). Grain and chromatic aberration are unchanged on purpose: they do
// the dithering/edge work without darkening the frame. `--no-lens` still skips
// the whole pass in main.gd.
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.25;
uniform float vignette_softness : hint_range(0.0, 1.0) = 0.55;
uniform float grain_strength : hint_range(0.0, 0.05) = 0.006;
uniform float chromatic_aberration : hint_range(0.0, 0.01) = 0.0006;
uniform float time = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float radius = length(centered) * 1.41421356;

	// Chromatic aberration grows with the square of the radius, so it is
	// invisible across the middle of the frame and about a pixel at the edges.
	vec2 chroma = centered * (chromatic_aberration * radius * radius * 3.0);
	vec3 color;
	color.r = texture(screen_texture, uv - chroma).r;
	color.g = texture(screen_texture, uv).g;
	color.b = texture(screen_texture, uv + chroma).b;

	// Vignette: smooth squared falloff from vignette_softness of the radius.
	float falloff = smoothstep(1.0 - vignette_softness, 1.0, radius);
	color *= 1.0 - vignette_strength * falloff * falloff;

	// Fine grain: one hash sample per pixel, plus a second component that steps
	// a few times per second so the grain drifts like film instead of turning
	// into per-frame TV static. The amplitude is slightly reduced on highlights
	// so white plaster stays clean.
	vec2 pixel = uv / max(SCREEN_PIXEL_SIZE, vec2(1e-6));
	float phase = floor(time * 12.0);
	float static_noise = hash12(pixel) - 0.5;
	float moving_noise = hash12(pixel * 0.973 + vec2(phase * 37.0, phase * 19.0)) - 0.5;
	float noise = static_noise * 0.65 + moving_noise * 0.35;
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color += noise * grain_strength * (0.55 + 0.45 * (1.0 - clamp(luma, 0.0, 1.0)));

	COLOR = vec4(clamp(color, 0.0, 1.0), 1.0);
}