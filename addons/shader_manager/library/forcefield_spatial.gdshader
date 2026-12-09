// tags: 3d, forcefield, fresnel, animated
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 field_color : source_color = vec4(0.12, 0.55, 1.0, 0.38);
uniform float pulse_speed : hint_range(0.0, 5.0) = 1.2;
uniform float rim_power : hint_range(0.5, 8.0) = 2.5;
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), rim_power);
	float pulse = 0.75 + 0.25 * sin(TIME * pulse_speed + UV.y * 12.0);
	ALBEDO = field_color.rgb;
	EMISSION = field_color.rgb * rim * pulse * 2.0;
	ALPHA = field_color.a * rim * pulse;
}
