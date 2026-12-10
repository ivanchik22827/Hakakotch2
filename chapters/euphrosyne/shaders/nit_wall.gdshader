shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Граница симуляции: стена из мелких знаков. glyphs — текстура со знаками
// (рисуется в SubViewport главы). Прозрачная, холодная, к низу гаснет,
// чтобы не перекрывать людей перед ней.

uniform sampler2D glyphs : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.55, 0.95, 1.0);
uniform float alpha_mul = 0.5;
uniform vec2 tiling = vec2(6.0, 2.0);
uniform float scroll_speed = 0.035;

float hash(float x) { return fract(sin(x * 91.3) * 47453.5); }

void fragment() {
	vec2 uv = UV * tiling;
	float col_id = floor(uv.x * 24.0);
	uv.y -= TIME * scroll_speed * (0.4 + hash(col_id));
	float g = texture(glyphs, uv).a;
	float flick = 0.7 + 0.3 * step(0.5, hash(col_id + floor(TIME * 3.0)));
	// Низ стены почти прозрачный, верх растворяется.
	float v = 1.0 - UV.y;
	float fade = smoothstep(0.0, 0.3, v) * smoothstep(1.0, 0.65, v);
	ALBEDO = tint;
	ALPHA = clamp(g * alpha_mul * flick * fade + fade * 0.04, 0.0, 1.0);
}
