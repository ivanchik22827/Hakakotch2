shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform int kind = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float seed = 0.0;
uniform float age = 0.0;
uniform float opacity = 1.0;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(91.7, 37.9))) * 43758.5453);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1.0, 0.0)), f.x),
		mix(hash_cell(i + vec2(0.0, 1.0)), hash_cell(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	// Camera-facing card, preserving the lengths of the node's local axes.
	vec3 radii = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	mat4 facing = mat4(INV_VIEW_MATRIX[0] * radii.x, INV_VIEW_MATRIX[1] * radii.y,
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radial = length(p);
	float mask = 0.0;
	vec3 color = tint.rgb;
	if (kind == 0) {
		float haze = pow(max(0.0, 1.0 - radial), 2.3);
		float pin = exp(-21.0 * radial * radial);
		float cross_glint = exp(-36.0 * abs(p.y) - 5.0 * abs(p.x));
		cross_glint += 0.55 * exp(-40.0 * abs(p.x) - 8.0 * abs(p.y));
		mask = haze * 0.72 + pin * 0.66 + cross_glint * 0.34;
		color = mix(tint.rgb, vec3(1.0, 0.96, 0.87), clamp(pin + cross_glint * 0.4, 0.0, 1.0));
	} else if (kind == 1) {
		vec2 coord = p * 3.2 + vec2(seed, age * 1.5);
		float texture_noise = grain(coord) * 0.72 + grain(coord * 2.7) * 0.28;
		float density = 1.0 - radial + (texture_noise - 0.50) * 0.54;
		mask = smoothstep(0.05, 0.59, density) * (1.0 - smoothstep(0.76, 1.0, radial));
		color *= (0.78 + texture_noise * 0.26) * (1.0 - p.y * 0.28);
	} else {
		// The upper tip bends and splits while the core withdraws towards the stem.
		float h = 1.0 - UV.y;
		float bend = sin(h * 6.0 + seed * 1.4) * h * h * 0.30;
		float lobes = grain(vec2(h * 5.7 - age * 1.8, seed)) - 0.5;
		float width = pow(max(1.0 - h, 0.0), 0.70) * (0.57 + lobes * 0.32);
		float breakup = grain(p * 7.0 + vec2(seed, age * 2.4)) - 0.5;
		float flame = width - abs(p.x - bend) + breakup * 0.23;
		float tip = 1.0 - smoothstep(0.82 + lobes * 0.07, 0.98, h);
		mask = smoothstep(-0.035, 0.08, flame) * smoothstep(0.015, 0.19, h) * tip;
		float heat = smoothstep(0.09, 0.32, flame) * (1.0 - smoothstep(0.39, 0.82, h));
		color = mix(tint.rgb * 0.66, tint.rgb, smoothstep(0.015, 0.14, flame));
		color = mix(color, vec3(1.0, 0.87, 0.55), heat * (1.0 - age * 0.6));
	}
	ALBEDO = color;
	ALPHA = clamp(mask * opacity * tint.a, 0.0, 1.0);
}
