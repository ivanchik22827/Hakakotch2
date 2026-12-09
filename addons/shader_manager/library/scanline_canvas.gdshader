// tags: 2d, retro, scanlines, animated
shader_type canvas_item;
uniform float line_count : hint_range(40.0, 800.0) = 240.0;
uniform float strength : hint_range(0.0, 0.8) = 0.25;
uniform float scroll_speed : hint_range(0.0, 3.0) = 0.12;
void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float line = 1.0 - strength * (0.5 + 0.5 * sin((UV.y + TIME * scroll_speed) * line_count * 6.28318));
	COLOR = vec4(source.rgb * line, source.a);
}
