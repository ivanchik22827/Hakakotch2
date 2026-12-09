shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform float age = 0.0;
uniform vec3 palette_gain = vec3(1.0);
uniform float intensity = 1.0;

float band(float distance_from_center, float width) {
	float x = distance_from_center / width;
	return exp(-x * x);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.30;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float opening = 1.0 - pow(1.0 - clamp(age / 0.42, 0.0, 1.0), 2.5);
	float reveal = smoothstep(0.012, 0.08, age);
	float decay = 1.0 - smoothstep(0.75, 2.32, age);
	float ripple = sin(a * 6.0 - age * 5.0) * 0.027 + sin(a * 13.0 + age * 3.1) * 0.012;
	float rim = 0.095 + 0.835 * opening + ripple * opening;
	float breaks = 0.5 + 0.5 * cos(a * 3.0 - age * 4.6 + 0.62 * sin(a * 4.0 + age));
	float bright_arcs = pow(breaks, 5.0);
	float outer = band(r - rim, 0.021 + 0.013 * breaks);
	float soft_rim = band(r - rim + 0.009, 0.084 + 0.026 * sin(a * 5.0 - age * 2.0));
	float inner_arc = pow(0.5 + 0.5 * cos(a * 5.0 + age * 4.4), 4.0);
	float inner = band(r - rim * 0.84 - 0.02 * sin(a * 4.0 - age * 3.0), 0.018) * inner_arc;

	float sweep = 1.0 - smoothstep(rim - 0.18, rim + 0.014, r);
	float bed = (0.057 + r * 0.067) * sweep * (0.89 + 0.11 * sin(a * 8.0 + r * 25.0 - age * 4.0));
	float arm = cos(4.0 * (a - 0.35) + 0.19 * sin(r * 37.0) + 0.13 * sin(r * 73.0 + a * 4.0));
	float fissures = smoothstep(0.988, 1.0, arm) * smoothstep(0.16, 0.31, r)
		* (1.0 - smoothstep(0.53, 0.76, r)) * sweep * (1.0 - smoothstep(0.40, 1.26, age));
	float core = band(r, 0.17 + age * 0.15) * (1.0 - smoothstep(0.026, 0.26, age));
	float heat = reveal * decay;

	vec3 gold = vec3(0.8, 0.33, 0.066) * (bed * 1.4 + soft_rim * (0.09 + 0.12 * breaks)) * heat;
	gold += vec3(1.0, 0.65, 0.25) * (outer * 0.34 + inner * 0.51 + fissures * 0.32) * heat;
	gold += vec3(1.0, 0.89, 0.62) * (outer * bright_arcs * 1.9 * heat + core * 1.65);
	ALBEDO = gold * palette_gain * intensity;
	ALPHA = 1.0;
}
