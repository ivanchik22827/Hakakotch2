// tags: 2d, animated, water, waves
shader_type canvas_item;
uniform vec4 deep_color : source_color = vec4(0.015, 0.16, 0.28, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.12, 0.72, 0.78, 1.0);
uniform float speed : hint_range(0.0, 5.0) = 1.0;
uniform float scale : hint_range(2.0, 40.0) = 13.0;
void fragment() {
	float wave = sin(UV.x * scale + TIME * speed) * cos(UV.y * scale * 0.7 - TIME * speed * 0.8);
	float light = smoothstep(-0.25, 0.65, wave);
	COLOR = mix(deep_color, shallow_color, light);
}
