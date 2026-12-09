shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform float phase;
uniform float charge_fraction = 0.28;

float line_at(float x, float center, float width) {
	return 1.0 - smoothstep(width * 0.28, width, abs(x - center));
}

void fragment() {
	vec2 position = (UV - 0.5) * 2.0;
	float radius = length(position) * 1.08;
	float turn = atan(position.y, position.x + 0.00001) * 0.15915494 + 0.5;
	float charge = clamp(phase / charge_fraction, 0.0, 1.0);
	float impact = clamp((phase - charge_fraction) / (1.0 - charge_fraction), 0.0, 1.0);
	float warning = 1.0 - smoothstep(charge_fraction - 0.025, charge_fraction + 0.055, phase);
	float tick = 1.0 - smoothstep(0.11, 0.31, abs(fract(turn * 32.0) - 0.5));
	float outer = line_at(radius, 0.98, 0.026);
	float ticks = tick * smoothstep(0.88, 0.90, radius) * (1.0 - smoothstep(0.958, 0.97, radius));
	float sync = line_at(radius, mix(0.97, 0.23, charge), 0.035);
	float center = line_at(radius, 0.095 + charge * 0.035, 0.029);
	float sign = warning * (outer * 0.72 + ticks * 0.68 + sync * 0.52 + center * 0.42);
	sign *= mix(0.54, 0.86, charge);

	float wave_radius = mix(0.10, 0.98, 1.0 - pow(1.0 - impact, 4.0));
	float wave = line_at(radius, wave_radius, mix(0.095, 0.021, impact));
	float wake = line_at(radius, wave_radius - 0.068, 0.12);
	float shock = (wave * 0.97 + wake * 0.27) * (1.0 - smoothstep(0.24, 0.83, impact));
	shock *= 1.0 - warning;
	float afterglow = (outer + 0.4 * ticks) * (1.0 - warning) * (1.0 - impact) * 0.32;
	float flash = exp(-radius * radius * 26.0) * (1.0 - warning) * exp(-impact * 15.0);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.97, 0.88), clamp(wave * (1.0 - warning) * 0.75 + flash, 0.0, 1.0));
	ALPHA = clamp(sign + shock + afterglow + flash * 0.7, 0.0, 1.0) * tint.a;
}