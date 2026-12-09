shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 fire_color : source_color = vec4(1.0, 0.28, 0.035, 1.0);
uniform float phase;
uniform float stylization;

float profile(float distance_to_ridge, float width) {
	float normalized_distance = distance_to_ridge / width;
	return exp(-normalized_distance * normalized_distance);
}

void fragment() {
	vec2 p = (UV - 0.5) * 11.0;
	float angle = atan(p.y, p.x + 0.00001);
	float travel = 0.23 + 5.0 * (1.0 - exp(-7.0 * phase));
	float segments = 0.5 + 0.29 * sin(angle * 11.0 + 1.9) + 0.21 * sin(angle * 23.0);
	float distance_to_front = length(p) - travel - (segments - 0.5) * 0.15;
	float width = mix(0.085, 0.045, stylization) + phase * 0.18;
	float crest = profile(distance_to_front, width);
	float shoulder = profile(distance_to_front + 0.10, (0.16 + phase * 0.40) * (0.66 + segments * 0.68));
	float wake = profile(distance_to_front + 0.28 + phase * 0.40, 0.20 + phase * 0.56);
	float echo = profile(distance_to_front + 0.57, width * 1.12);
	float envelope = smoothstep(0.008, 0.034, phase) * (1.0 - smoothstep(0.09, 0.43, phase));
	vec3 dust = mix(vec3(0.25, 0.18, 0.14), fire_color.rgb, 0.32);
	vec3 hot = mix(fire_color.rgb, vec3(1.0, 0.88, 0.65), 0.77);
	ALBEDO = mix(dust, hot, max(crest, shoulder * 0.45) * (1.0 - smoothstep(0.11, 0.32, phase)));
	ALPHA = clamp(crest * (0.57 + 0.27 * segments) + shoulder * (0.13 + 0.40 * segments)
		+ wake * (0.18 + 0.27 * segments)
		+ echo * 0.24 * smoothstep(0.04, 0.12, phase), 0.0, 1.0) * envelope * fire_color.a;
}
