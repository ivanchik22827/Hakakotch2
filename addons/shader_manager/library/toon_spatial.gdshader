// tags: 3d, toon, lighting, stylized
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.8, 0.32, 0.18, 1.0);
uniform vec4 shade_color : source_color = vec4(0.2, 0.12, 0.3, 1.0);
uniform float bands : hint_range(2.0, 6.0, 1.0) = 3.0;
void fragment() { ALBEDO = base_color.rgb; }
void light() {
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	float stepped = floor(ndotl * bands) / max(bands - 1.0, 1.0);
	DIFFUSE_LIGHT += mix(shade_color.rgb, base_color.rgb, stepped) * LIGHT_COLOR * ATTENUATION;
}
