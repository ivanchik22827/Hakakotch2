// tags: 2d, pixel, retro, posterize
shader_type canvas_item;
uniform float pixel_count : hint_range(8.0, 256.0, 1.0) = 48.0;
uniform float color_steps : hint_range(2.0, 16.0, 1.0) = 5.0;
void fragment() {
	vec2 cells = vec2(pixel_count * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, pixel_count);
	vec2 snapped_uv = (floor(UV * cells) + 0.5) / cells;
	vec4 source = texture(TEXTURE, snapped_uv);
	vec3 quantized = floor(source.rgb * color_steps) / max(color_steps - 1.0, 1.0);
	COLOR = vec4(quantized, source.a);
}
