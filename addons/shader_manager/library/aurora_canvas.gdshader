// tags: 2d, animated, aurora, color
shader_type canvas_item;
uniform vec4 deep_color : source_color = vec4(0.025, 0.08, 0.20, 1.0);
uniform vec4 glow_color : source_color = vec4(0.08, 0.90, 0.76, 1.0);
uniform float wave_speed : hint_range(0.0, 4.0, 0.05) = 0.8;
uniform float wave_count : hint_range(1.0, 12.0, 1.0) = 4.0;
void fragment() {
	float wave = 0.5 + 0.5 * sin(UV.x * wave_count * 6.28318 + TIME * wave_speed + sin(UV.y * 8.0));
	float band = smoothstep(0.35, 0.85, wave) * smoothstep(1.0, 0.55, UV.y);
	COLOR = mix(deep_color, glow_color, band * 0.78);
}
