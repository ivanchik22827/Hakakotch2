shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Граница симуляции: сплошная полупрозрачная стена, сплошь покрытая знаками.
// glyphs — бесшовная текстура-сетка знаков (рисуется в SubViewport главы).
// tiling задаётся по размеру стены, чтобы знаки везде были одного размера.

uniform sampler2D glyphs : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.55, 0.95, 1.0);
uniform float alpha_mul = 0.62;
uniform vec2 tiling = vec2(6.0, 2.0);
uniform float scroll_speed = 0.02;

void fragment() {
	vec2 uv = UV * tiling;
	uv.y -= TIME * scroll_speed;
	float g = texture(glyphs, uv).a;
	// Бегущая полоса синхронизации.
	float band = smoothstep(0.0, 0.04, abs(fract(UV.y * 1.5 - TIME * 0.05) - 0.5) - 0.44);
	float v = UV.y;                       // 0 — верх, 1 — низ
	float top = smoothstep(0.0, 0.18, v);  // верх растворяется
	float foot = 1.0 + smoothstep(0.85, 1.0, v) * 0.6; // у земли плотнее
	float base = 0.42;
	ALBEDO = mix(tint * 0.28, tint, g) + vec3(band * 0.15);
	ALPHA = clamp((base + g * 0.75 + band * 0.1) * alpha_mul * top * foot, 0.0, 1.0);
}
