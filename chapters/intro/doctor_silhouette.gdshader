shader_type spatial;
render_mode unshaded;

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float grazing = pow(1.0 - facing, 3.5);
	float upper_edge = smoothstep(-0.4, 0.8, dot(n, normalize(vec3(-0.5, 0.85, 0.1))));
	ALBEDO = vec3(0.007, 0.011, 0.015) + vec3(0.10, 0.16, 0.18) * grazing * (0.2 + 0.8 * upper_edge);
}
