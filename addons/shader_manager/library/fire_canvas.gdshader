// tags: 2d, animated, fire, noise
shader_type canvas_item;
uniform vec4 low_color : source_color = vec4(0.55, 0.035, 0.005, 1.0);
uniform vec4 high_color : source_color = vec4(1.0, 0.72, 0.08, 1.0);
uniform float speed : hint_range(0.0, 5.0) = 1.4;
uniform float tongues : hint_range(2.0, 18.0) = 8.0;
void fragment() {
	float flicker = sin(UV.x * tongues + sin(UV.y * 9.0 - TIME * speed) * 1.8 + TIME * speed);
	float heat = smoothstep(0.0, 0.8, 1.0 - UV.y + flicker * 0.22);
	COLOR = mix(low_color, high_color, heat);
}
