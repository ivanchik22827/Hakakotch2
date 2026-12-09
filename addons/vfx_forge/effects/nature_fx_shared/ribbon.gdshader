shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float shoulder = 1.0 - smoothstep(0.09, 1.0, across);
	float glint = 1.0 - smoothstep(0.0, 0.29, across);
	ALBEDO = mix(COLOR.rgb, vec3(1.0), glint * 0.23);
	ALPHA = COLOR.a * shoulder;
}
