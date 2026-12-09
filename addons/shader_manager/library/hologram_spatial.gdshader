// tags: 3d, hologram, scanlines, emission
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 holo_color : source_color = vec4(0.1, 0.85, 1.0, 0.55);
uniform float line_count : hint_range(20.0, 300.0) = 100.0;
uniform float pulse_speed : hint_range(0.0, 5.0) = 1.0;
void fragment() {
	float lines = 0.55 + 0.45 * sin(UV.y * line_count * 6.28318);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = holo_color.rgb;
	EMISSION = holo_color.rgb * (lines + rim) * (0.8 + 0.2 * sin(TIME * pulse_speed));
	ALPHA = holo_color.a * lines;
}
