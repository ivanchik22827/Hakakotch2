shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

void fragment() {
	float energy = pow(COLOR.a, 1.25);
	ALBEDO = mix(COLOR.rgb, vec3(1.0), 0.26 * energy);
	ALPHA = energy;
}
