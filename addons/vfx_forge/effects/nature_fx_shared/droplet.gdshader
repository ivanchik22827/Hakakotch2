shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float taper = mix(1.65, 0.87, smoothstep(-0.85, 0.42, p.y));
	float shape = length(vec2(p.x * taper, p.y));
	float body = 1.0 - smoothstep(0.40, 1.0, shape);
	float pearly = 1.0 - smoothstep(0.08, 0.43, length((p - vec2(-0.21, -0.13)) * vec2(1.15, 0.76)));
	ALBEDO = mix(COLOR.rgb, vec3(0.97, 0.995, 1.0), pearly * 0.80);
	ALPHA = body * COLOR.a;
}
