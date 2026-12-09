shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform float progress;

void fragment() {
	float height = 1.0 - UV.y;
	float angle = UV.x * TAU;
	float lobes = 0.56 + 0.25 * sin(angle * 9.0 + progress * 3.0)
		+ 0.15 * sin(angle * 23.0 - progress * 5.0);
	float ceiling = (1.0 - smoothstep(lobes - 0.12, lobes, height));
	float strata = 0.48 + 0.52 * pow(0.5 + 0.5 * sin(height * 24.0 - progress * 16.0 + sin(angle * 13.0)), 3.0);
	float envelope = smoothstep(0.0, 0.035, progress) * (1.0 - smoothstep(0.12, 0.70, progress));
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.95, 0.85), exp(-height * 9.0) * 0.64);
	ALPHA = ceiling * strata * envelope * (1.0 - height) * tint.a * 0.52;
}