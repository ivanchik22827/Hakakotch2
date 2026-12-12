shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

// Тонкая светлая кайма атмосферы по краю Земли.

uniform vec3 tint : source_color = vec3(0.3, 0.6, 1.0);

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = pow(edge, 3.0) * smoothstep(1.0, 0.82, edge) * 1.4;
}
