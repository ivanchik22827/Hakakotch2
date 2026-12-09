shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float disk = 1.0 - smoothstep(0.91, 1.0, r);
	float rim = smoothstep(0.58, 0.92, r) * disk;
	float sheen = 1.0 - smoothstep(0.02, 0.21, length((p - vec2(-0.40, -0.41)) * vec2(0.84, 1.32)));
	float reflex = 1.0 - smoothstep(0.035, 0.16, length(p - vec2(0.46, 0.36)));
	vec3 film = mix(COLOR.rgb * vec3(0.8, 1.0, 1.0), vec3(0.90, 0.77, 1.0), smoothstep(-0.5, 0.9, p.x + p.y) * 0.65);
	ALBEDO = mix(film, vec3(0.97, 1.0, 1.0), clamp(sheen + reflex * 0.57, 0.0, 1.0));
	ALPHA = COLOR.a * clamp(disk * 0.09 + rim * 0.86 + sheen * 0.96 + reflex * 0.34, 0.0, 1.0);
}
