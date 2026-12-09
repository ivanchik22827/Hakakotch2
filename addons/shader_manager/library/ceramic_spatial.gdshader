// tags: 3d, material, rim, stylized
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.12, 0.42, 0.68, 1.0);
uniform float gloss : hint_range(0.0, 1.0, 0.01) = 0.28;
uniform float rim_strength : hint_range(0.0, 2.0, 0.05) = 0.6;
void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = 1.0 - gloss;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = base_color.rgb * rim * rim_strength;
}
