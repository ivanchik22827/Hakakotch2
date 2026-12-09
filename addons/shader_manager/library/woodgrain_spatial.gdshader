// tags: 3d, procedural, wood, material
shader_type spatial;
uniform vec4 light_wood : source_color = vec4(0.55, 0.29, 0.11, 1.0);
uniform vec4 dark_wood : source_color = vec4(0.16, 0.065, 0.025, 1.0);
uniform float ring_scale : hint_range(2.0, 40.0) = 14.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.72;
void fragment() {
	float rings = sin((VERTEX.x + VERTEX.y * 0.13) * ring_scale + sin(VERTEX.z * 2.0) * 1.8);
	float grain = smoothstep(-0.35, 0.4, rings);
	ALBEDO = mix(dark_wood.rgb, light_wood.rgb, grain);
	ROUGHNESS = roughness;
}
