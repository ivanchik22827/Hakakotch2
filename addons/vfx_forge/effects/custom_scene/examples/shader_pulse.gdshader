shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	float fade = 1.0 - smoothstep(0.62, 1.0, progress);
	ALBEDO = mix(vec3(0.08, 0.72, 1.0), vec3(0.9, 0.98, 1.0), rim);
	EMISSION = ALBEDO * (0.7 + rim * 2.4) * fade;
	ALPHA = max(0.08, rim) * fade;
}
