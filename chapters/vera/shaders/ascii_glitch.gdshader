shader_type canvas_item;
// Разрушение симуляции: глитч-артефакты и переход изображения в ASCII.
// intensity 0..1 — доля экрана в ASCII (при 1 обычной картинки нет вовсе).
// glitch 0..1 — сдвиги строк, расслоение цветов, шум.
// dissolve 0..1 — финальный уход: символы гаснут, остаётся редкий след.
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float cell_px = 10.0;
uniform vec3 ink : source_color = vec3(0.74, 0.93, 0.8);
uniform vec3 ink_warm : source_color = vec3(0.93, 0.62, 0.5);
uniform float freeze = 0.0; // 1 — символы больше не мерцают (финальный кадр)

// Глифы 5x7, строки сверху вниз, бит 4 — левый столбец.
// Порядок по «плотности»: пробел . : - = + * # % @
const int G[70] = int[70](
	0,0,0,0,0,0,0,
	0,0,0,0,0,4,4,
	0,4,4,0,4,4,0,
	0,0,0,14,0,0,0,
	0,0,31,0,31,0,0,
	0,4,4,31,4,4,0,
	0,21,14,31,14,21,0,
	10,10,31,10,31,10,10,
	25,26,2,4,8,11,19,
	14,17,23,21,23,16,14
);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float glyph(int idx, vec2 local) {
	// Ячейка 7x9 пикселей глифа с полями в 1 пиксель.
	int px = int(floor(local.x * 7.0)) - 1;
	int py = int(floor(local.y * 9.0)) - 1;
	if (px < 0 || px > 4 || py < 0 || py > 6) return 0.0;
	int row = G[idx * 7 + py];
	return float((row >> (4 - px)) & 1);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 pix = SCREEN_UV * res;
	float t = freeze > 0.5 ? 0.0 : floor(TIME * 14.0);

	// Рвущиеся горизонтальные полосы.
	float band = floor(pix.y / (14.0 + 30.0 * hash(vec2(t, 2.0))));
	float tear = step(1.0 - 0.35 * glitch, hash(vec2(band, t)));
	pix.x += (hash(vec2(band, t + 7.0)) - 0.5) * 90.0 * glitch * tear;
	vec2 uv = pix / res;

	float ca = 0.006 * glitch * (0.5 + tear);
	vec3 img;
	img.r = texture(screen_tex, uv + vec2(ca, 0.0)).r;
	img.g = texture(screen_tex, uv).g;
	img.b = texture(screen_tex, uv - vec2(ca, 0.0)).b;
	// Шум и строки развёртки.
	img += (hash(pix + t) - 0.5) * 0.12 * glitch;
	img *= 1.0 - 0.18 * glitch * step(0.5, fract(pix.y * 0.5));

	// ASCII-сетка.
	vec2 cs = vec2(cell_px, cell_px * 1.35);
	vec2 cell = floor(pix / cs);
	vec2 local = fract(pix / cs);
	vec2 cuv = (cell + 0.5) * cs / res;
	vec3 csample = textureLod(screen_tex, clamp(cuv, vec2(0.0), vec2(1.0)), 2.0).rgb;
	float lum = dot(csample, vec3(0.299, 0.587, 0.114));
	lum = pow(clamp(lum * 1.6 + 0.04, 0.0, 1.0), 0.75);

	// Какие ячейки уже стали символами: пятна, расползающиеся от краёв.
	vec2 cn = cell * cs / res;
	float edge = 1.0 - min(min(cn.x, 1.0 - cn.x), min(cn.y, 1.0 - cn.y)) * 2.0;
	float n = hash(floor(cell / 3.0)) * 0.55 + hash(cell) * 0.25 + (1.0 - edge) * 0.2;
	float flick = step(0.985 - 0.05 * glitch, hash(cell + t)) * glitch;
	float is_ascii = intensity >= 0.999 ? 1.0 : max(step(n, intensity), flick * step(0.05, intensity));

	int idx = int(clamp(lum * 9.99, 0.0, 9.0));
	// Мерцание символов при глитче.
	if (hash(cell + t * 1.3) < 0.08 * glitch) idx = int(hash(cell + t) * 9.99);
	// Финальный уход: символы гаснут волной сверху вниз.
	float gone = step(hash(cell * 1.7) * 0.8 + cn.y * 0.2, dissolve);
	float keep = step(0.985, hash(cell * 3.1)) * step(0.5, dissolve);
	if (gone > 0.5 && keep < 0.5) idx = 0;
	if (keep > 0.5) idx = max(idx, 4);
	float g = glyph(idx, local);
	vec3 col = mix(ink, ink_warm, clamp(hash(cell * 0.7) * glitch * 0.8, 0.0, 1.0));
	vec3 ascii_px = col * g * (0.35 + 0.65 * max(lum, keep));

	COLOR = vec4(mix(img, ascii_px, is_ascii), 1.0);
}
