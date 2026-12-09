// Ring mask and age erosion adapted from REEBOO Stylized VFX Free Sample.
// Copyright (c) 2026 REEBOO Labs. MIT. See LICENSE and ATTRIBUTION.md.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 body_color : source_color = vec4(0.06, 0.73, 0.86, 1.0);
uniform vec4 edge_color : source_color = vec4(0.90, 1.0, 0.80, 1.0);
uniform float phase = 0.0;
uniform float ring_width = 0.09;
uniform float expansion = 0.64;
uniform float erosion = 0.91;
uniform float erosion_start = 0.31;
uniform float noise_scale = 8.0;
uniform float intensity = 1.0;

const float erosion_edge = 0.055;

float hash_cell(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y * (p.x + p.y));
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), f.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0)), f.x), f.y);
}

// REEBOO vfx_particle.gdshaderinc, lines 71–72 and 81–83.
// r already includes the expansion, so the same mask can shape a delayed echo.
float ring_mask(float r, float width) {
	float d = abs(r - (1.0 - width));
	return (1.0 - smoothstep(0.0, width, d)) * step(r, 1.0);
}

// REEBOO vfx_particle.gdshaderinc, lines 104–110.
// Return the mask and colored boundary separately for use by both rings.
vec2 age_erosion(float m, float n, float age, float amount) {
	if (amount <= 0.0 || age <= 0.0) {
		return vec2(m, 0.0);
	}
	float threshold = age * amount * 1.02;
	float value = m * (0.35 + 0.65 * n);
	float cut = smoothstep(threshold, threshold + erosion_edge, value);
	float band = cut * (1.0 - smoothstep(threshold + erosion_edge, threshold + erosion_edge * 3.0, value));
	return mix(vec2(m, 0.0), vec2(cut * mix(1.0, m, 0.35), band), smoothstep(0.0, 0.12, age));
}

float spread(float age, float span) {
	return 1.0 - pow(1.0 - clamp(age / span, 0.0, 1.0), 2.5);
}

float bell(float x) {
	return exp(-x * x);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float front = mix(0.13, 1.0, spread(phase, expansion));
	float local_r = r / front;
	float echo_radius = mix(0.09, 0.89, spread(phase - 0.12, expansion));
	float echo_r = r / echo_radius;

	// Preserve the original UV-scaled, scrolling noise lookup with procedural noise.
	vec2 nuv = UV * noise_scale + vec2(-0.52, 0.63) * phase + vec2(2.23, 7.41);
	float n = 0.74 * value_noise(nuv) + 0.26 * value_noise(nuv * 2.73);
	float age = clamp((phase - erosion_start) / (1.0 - erosion_start), 0.0, 1.0);
	vec2 ring = age_erosion(ring_mask(local_r, ring_width), n, age, erosion);
	vec2 echo = age_erosion(ring_mask(echo_r, ring_width * 0.37), n, pow(age, 0.78), erosion);

	float appear = smoothstep(0.0, 0.065, phase);
	float linger = 1.0 - smoothstep(0.69, 1.0, phase);
	float flash = appear * (1.0 - smoothstep(0.04, 0.25, phase));
	float echo_level = smoothstep(0.12, 0.27, phase) * (1.0 - smoothstep(0.47, 0.91, phase));
	float crest = bell((local_r - (1.0 - ring_width * 0.76)) / (ring_width * 0.24));
	float floor_wash = smoothstep(0.12, 0.82, local_r) * (1.0 - smoothstep(0.84, 1.0, local_r));
	floor_wash *= (0.24 + 0.76 * n) * (1.0 - smoothstep(0.19, 0.65, phase));
	float origin_light = bell(r / mix(0.09, 0.25, front)) * flash;

	float body = ring.x * (0.65 + 0.35 * n) * (0.80 + 0.25 * flash) * linger;
	body += echo.x * echo_level * 0.39 + floor_wash * appear * 0.22 + origin_light * 0.56;
	float detail = (ring.y * 0.82 + crest * ring.x * (0.42 + 0.57 * flash)) * linger;
	detail += echo.y * echo_level * 0.38 + origin_light * 0.68;
	ALBEDO = intensity * (body_color.rgb * body * body_color.a + edge_color.rgb * detail * edge_color.a);
	ALPHA = clamp((body + detail) * 3.0, 0.0, 1.0);
}
