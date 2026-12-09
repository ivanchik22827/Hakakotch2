shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	float edge = abs(UV.y * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.07, 0.38, edge);
	float glow = pow(max(1.0 - edge, 0.0), 1.65);
	ALBEDO = mix(tint.rgb, vec3(1.0), core * COLOR.r * 0.85);
	ALPHA = min(1.0, glow * 0.62 + core * 0.55) * COLOR.a * tint.a;
}