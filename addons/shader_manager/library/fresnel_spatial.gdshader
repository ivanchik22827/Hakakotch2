// tags: 3d, fresnel, rim, emission
shader_type spatial;
uniform vec4 surface_color : source_color = vec4(0.025, 0.07, 0.12, 1.0);
uniform vec4 rim_color : source_color = vec4(0.05, 0.85, 1.0, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_gain : hint_range(0.0, 4.0) = 1.8;
void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	ALBEDO = surface_color.rgb;
	EMISSION = rim_color.rgb * fresnel * rim_gain;
}
