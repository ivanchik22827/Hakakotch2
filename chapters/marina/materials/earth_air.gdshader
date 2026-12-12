shader_type spatial;
render_mode blend_add, cull_back, depth_draw_never, ambient_light_disabled, shadows_disabled;

// Светлая кайма атмосферы по краю Земли: днём голубая, у терминатора тёплая.

uniform vec3 tint : source_color = vec3(0.3, 0.6, 1.0);

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(1.0);
	ALPHA = clamp(pow(edge, 3.0) * smoothstep(1.0, 0.82, edge) * 1.6, 0.0, 1.0);
}

void light() {
	float day = dot(NORMAL, LIGHT);
	vec3 glow = mix(vec3(0.95, 0.5, 0.3), tint, smoothstep(-0.2, 0.12, day));
	DIFFUSE_LIGHT += glow * smoothstep(-0.3, 0.45, day) * LIGHT_COLOR * 0.5;
}
