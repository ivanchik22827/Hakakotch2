shader_type canvas_item;
render_mode unshaded;
// Окно головоломки: живая станция → её кадр из символов → сцена с растушёванным краем.
// Приёмы и палитра общие с главами Евфросинии и переходами (glitch, memory_ascii):
// мелкая сетка, эхо-контуры, стёжка, пыль, орнамент, вуали и тонкие разрывы.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D echo : repeat_disable, filter_linear, source_color; // станция в момент нажатия E
uniform sampler2D scene : repeat_disable, filter_linear;              // 2D-сцена
uniform sampler2D glyph_atlas : repeat_disable, filter_linear;
uniform vec4 rect = vec4(0.0, 1.0, 1.0, 1.0);  // место сцены на экране, доли: x, y, w, h
uniform float feather = 30.0;                  // растушёвка края, пиксели экрана
uniform float creep_reach = 0.0;                // как далеко символы заползают на рамку прибора, пиксели экрана
uniform float creep_alpha : hint_range(0.0, 1.0) = 0.6;  // их прозрачность на рамке
uniform float progress : hint_range(0.0, 1.0) = 0.0;  // 0 — станция, 1 — только символы
uniform float storm : hint_range(0.0, 1.0) = 0.0;     // сила помех: в движении 1, в покое 0
uniform float columns = 250.0;

const vec3 LUMA = vec3(0.299, 0.587, 0.114);
const vec3 PINE = vec3(0.20, 0.42, 0.40);
const vec3 MADDER = vec3(0.72, 0.25, 0.27);
const vec3 LINEN = vec3(0.90, 0.86, 0.73);
const vec3 CORNFLOWER = vec3(0.30, 0.60, 0.95);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3 + 7.1) * 0.29 + noise(p * 5.1 + 3.7) * 0.16;
}

float letter(vec2 cell, vec2 local, float weight, float tick) {
	float count = float(textureSize(glyph_atlas, 0).x) / 20.0;
	float index = floor(clamp(weight + 0.12 * (hash(cell + tick) - 0.5), 0.0, 0.999) * count);
	// Мелкие символы при уменьшении бледнеют — возвращаем им плотность.
	return min(1.0, pow(texture(glyph_atlas, vec2((index + clamp(local.x, 0.025, 0.975)) / count,
		clamp(local.y, 0.016, 0.984))).r, 0.62) * 1.25);
}

// Расстояние внутрь сцены от ближайшего края, пиксели; снаружи отрицательное.
// У рамки прибора углы круглые, чтобы тающий край не выдавал прямоугольник.
float inside(vec2 uv, vec2 res) {
	float corner = creep_reach * 1.6;
	vec2 d = min(uv - rect.xy, rect.xy + rect.zw - uv) * res - corner;
	return min(min(d.x, d.y), 0.0) < 0.0 ? corner - length(min(d, vec2(0.0))) : corner + min(d.x, d.y);
}

// За своим краем сцена отражается: символы продолжают её рисунок наружу.
vec4 scene_at(vec2 uv) {
	vec2 p = (uv - rect.xy) / rect.zw;
	p = 1.0 - abs(1.0 - abs(p));
	return texture(scene, clamp(p, vec2(0.001), vec2(0.999)));
}

// Есть ли рядом текст или мелкая деталь сцены: перепад яркости вокруг точки.
float detail(vec2 uv, vec2 reach) {
	float low = 1.0;
	float high = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -3; x <= 3; x++) {
			float v = dot(scene_at(uv + vec2(float(x), float(y)) * reach).rgb, LUMA);
			low = min(low, v);
			high = max(high, v);
		}
	}
	return smoothstep(0.05, 0.16, high - low);
}

float value(vec3 rgb) {
	return pow(clamp(dot(rgb, LUMA), 0.0, 1.0), 0.62);
}

// Ромбы, звёзды и рушниковая полоса.
float ornament(vec2 p) {
	vec2 q = abs(fract(vec2(p.x + p.y, p.x - p.y) * 4.2 + vec2(TIME * 0.05, -TIME * 0.04)) - 0.5);
	float big = max(q.x, q.y);
	float rhomb = exp(-abs(big - 0.38) * 30.0) + exp(-abs(big - 0.20) * 34.0) * 0.8;
	float star = exp(-min(q.x, q.y) * 32.0) * step(big, 0.28);
	vec2 z = abs(fract(p * vec2(11.0, 11.0)) - 0.5);
	float zig = exp(-abs(z.x + z.y - 0.48) * 22.0) * 0.45;
	return clamp(rhomb * 0.7 + star * 0.7 + zig, 0.0, 1.0);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	float aspect = res.x / res.y;
	float t = TIME;

	// === Разрывы: мягкие широкие вуали и тонкие линии ===
	float wide_y = uv.y * 18.0;
	float wide = hash(vec2(floor(wide_y), floor(t * mix(1.6, 7.0, storm))));
	float veil = step(mix(0.90, 0.66, storm), wide) * sin(fract(wide_y) * PI)
		* smoothstep(0.30, 0.70, noise(vec2(uv.x * 2.5 + wide * 4.0, floor(wide_y) * 0.6)));
	float thin_y = floor(uv.y * 130.0);
	float thin = hash(vec2(thin_y, floor(t * mix(5.0, 20.0, storm))));
	float tear = step(mix(0.975, 0.86, storm), thin) * step(0.40, noise(vec2(uv.x * 4.2 - thin * 6.0, thin_y * 0.5)));
	vec2 shear = vec2((thin - 0.5) * mix(0.03, 0.09, storm) * tear + (wide - 0.5) * 0.035 * veil * (0.3 + storm), 0.0);

	// === Сетка символов ===
	vec2 size = vec2(res.x / columns);
	size.y *= 1.55;
	vec2 step_uv = size / res;
	vec2 grid = (uv + shear) / step_uv;
	vec2 cell = floor(grid);
	vec2 local = fract(grid);
	vec2 at = (cell + 0.5) * step_uv;

	// Откуда берутся символы: вдали от окна — станция, у края — сама сцена.
	float reach = inside(at, res) / feather;
	float from_scene = smoothstep(-1.8, 0.6, reach + (cloud(at * res / feather * 0.55 + t * 0.12) - 0.5) * 2.0);
	vec3 station = texture(echo, at).rgb;
	vec4 picture_at = scene_at(at);
	vec3 picture = picture_at.rgb;
	from_scene *= picture_at.a;  // прозрачные места сцены — это станция
	float edge_x = value(texture(echo, at + vec2(step_uv.x, 0.0)).rgb);
	float edge_y = value(texture(echo, at + vec2(0.0, step_uv.y)).rgb);
	float tone = value(station);
	float contour = length(vec2(tone - edge_x, tone - edge_y));
	vec2 orbit = vec2(cos(t * 0.9), sin(t * 0.7) * 0.6) * (0.010 + 0.035 * storm);
	float ghost_a = value(texture(echo, at - orbit * 0.6).rgb);
	float ghost_b = value(texture(echo, at + orbit * 1.2).rgb);
	float subject = clamp(tone * 1.05 + contour * 3.2, 0.0, 1.0);
	float picture_tone = value(picture);
	float ghosts = max(ghost_a * 0.72, ghost_b * 0.55);

	// === Слои рисунка ===
	vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
	vec2 weave = abs(fract(vec2(uv.x * aspect + uv.y, uv.x * aspect - uv.y) * 9.0 + vec2(t * 0.06, -t * 0.05)) - 0.5);
	float stitch = exp(-12.0 * min(weave.x, weave.y));
	float folk = ornament(p) * smoothstep(0.22, 0.60, cloud(p * 2.1 + vec2(t * 0.07, -t * 0.05)) + 0.22 * storm);

	float tick = floor(t * mix(3.0, 17.0, storm));
	float flip = step(mix(0.985, 0.86, storm), hash(cell + floor(t * 9.0) * 1.7));
	float weight = mix(max(max(subject, ghosts * 0.8), folk * 0.62), picture_tone, from_scene);
	weight = mix(weight, hash(cell + tick), flip);
	float glyph = letter(cell, local, weight, tick);
	float under = letter(cell + 31.0, local, 0.34 + stitch * 0.36, 0.0);

	// Мелкая пыль и крупные падающие столбцы — две глубины.
	vec2 fine = grid * vec2(1.0, 1.0) * 1.45;
	float lane = hash(vec2(floor(fine.x), 19.0));
	fine.y -= t * (1.5 + lane * 5.0 + storm * 6.0);
	float fine_trail = pow(fract(fine.y / 30.0 + lane * 13.0), 4.0);
	float dust = letter(floor(fine), fract(fine), 0.30 + 0.45 * lane, 0.0) * fine_trail;
	vec2 coarse = grid * 0.55;
	float lane_b = hash(vec2(floor(coarse.x), 53.0));
	coarse.y -= t * (1.0 + lane_b * 3.0 + storm * 8.0);
	float rain = letter(floor(coarse), fract(coarse), 0.40 + 0.55 * lane_b, floor(t * 3.0))
		* pow(fract(coarse.y / 17.0 + lane_b * 7.0), 6.0) * step(0.55, lane_b);

	// === Цвет ===
	float grain = 0.75 + 0.5 * hash(cell * 1.3);
	vec3 hue = station / max(max(station.r, station.g), max(station.b, 0.08));
	vec3 ink = mix(mix(PINE * 1.4, CORNFLOWER, smoothstep(0.10, 0.50, subject)), LINEN, smoothstep(0.55, 1.0, subject));
	ink = mix(ink, hue, 0.30);
	// Большие пятна краски: марена и лён, как нитки в рушнике.
	ink = mix(ink, mix(MADDER * 1.25, LINEN, hash(cell * 0.7)), 0.75 * smoothstep(0.56, 0.74, cloud(p * 3.0 + vec2(-t * 0.05, t * 0.04))));
	vec3 ascii = vec3(0.012, 0.022, 0.032) + station * 0.16;
	ascii += PINE * dust * 1.1;
	ascii += mix(PINE, MADDER, smoothstep(0.35, 0.95, stitch)) * under * (0.14 + 0.42 * stitch);
	ascii += ink * glyph * grain * (0.12 + 0.78 * smoothstep(0.04, 0.80, subject));
	ascii += MADDER * glyph * max(ghosts - tone * 0.7, 0.0) * 2.0;
	ascii += mix(MADDER, LINEN, 0.40 + 0.35 * sin(t * 0.8 + p.x * 3.0)) * folk * (0.12 + 0.9 * glyph) * 0.75;
	ascii += mix(CORNFLOWER, LINEN, 0.35) * rain * 0.95;
	// Символы сцены поверх того же узора: тёмная сцена не обводит себя чёрной каймой.
	vec3 picture_ascii = picture * 0.35 + (picture + 0.05) * glyph * 1.8 + ascii * 0.55 * (1.0 - picture_tone);
	ascii = mix(ascii, picture_ascii, from_scene);
	ascii = mix(ascii, ascii * 0.55 + mix(MADDER, LINEN, 0.4) * glyph * 0.55, veil * 0.75);
	ascii = mix(ascii, mix(MADDER, LINEN, hash(vec2(thin_y, 4.0))) * (0.12 + 0.85 * glyph), tear * 0.70);

	// === Станция рассыпается: кадр → его же цвета символами → полный рисунок ===
	float live = storm * (1.0 - progress);
	vec2 bent = uv + shear * live;
	float split = 0.007 * live * (0.3 + veil + tear);
	vec3 world = vec3(texture(screen_tex, bent + vec2(split, 0.0)).r, texture(screen_tex, bent).g,
		texture(screen_tex, bent - vec2(split, 0.0)).b);
	float order = clamp(0.48 * (1.0 - uv.y) + 0.44 * cloud(uv * vec2(aspect, 1.0) * 4.5) + 0.12 * hash(cell), 0.0, 1.0);
	float stage = progress * 1.42 - order;
	vec3 half_way = texture(screen_tex, at).rgb * (0.16 + 1.75 * glyph);
	vec3 col = mix(world, half_way, smoothstep(0.0, 0.20, stage));
	col = mix(col, ascii, smoothstep(0.14, 0.42, stage));

	// === Сцена: край тает облаками, а не по линии ===
	float depth = inside(uv, res) / feather;
	vec2 drift = uv * res / feather;
	float ragged = (cloud(drift * 0.8 + vec2(t * 0.10, -t * 0.08)) - 0.5) * 1.1 + (hash(cell + 5.0) - 0.5) * 0.28;
	float body = smoothstep(0.0, 1.0, depth * 0.95 + ragged * (1.0 - smoothstep(0.6, 1.3, depth)));
	body *= smoothstep(0.0, 0.25, depth);
	// Текст и мелкие детали у края остаются читаемыми: растушёвка их обходит.
	// Корпусу прибора это не нужно: его фаски и винты тают вместе с краем.
	float keep = creep_reach <= 0.0 && depth > 0.0 && depth < 4.0 ? detail(at, vec2(0.13, 0.25) * feather / res) : 0.0;
	body = max(body, keep * smoothstep(0.12, 0.40, depth));
	float wave = storm * 0.6;
	vec2 scene_uv = uv + shear * wave;
	float ca = 0.0035 * storm * (0.4 + veil + tear);
	vec4 shot = scene_at(scene_uv);
	shot.r = scene_at(scene_uv + vec2(ca, 0.0)).r;
	shot.b = scene_at(scene_uv - vec2(ca, 0.0)).b;
	// Сквозь тающий край и помехи просвечивают символы самой сцены.
	vec3 solid = mix(shot.rgb, picture_ascii, clamp((tear * 0.6 + veil * 0.35) * storm, 0.0, 1.0));
	// Видна сразу, ещё до того, как символы вокруг займут весь экран.
	col = mix(col, solid, body * shot.a);
	// Редеющие символы заходят на саму сцену: границы как линии нет.
	float creep = 1.0 - smoothstep(-0.2, 2.8, depth + (cloud(drift * 0.45 - t * 0.06) - 0.5) * 4.0);
	creep *= creep * step(hash(cell + 11.0), 0.25 + creep) * smoothstep(0.0, 0.5, depth);
	creep *= 1.0 - keep;
	if (creep_reach > 0.0) {   // до экрана прибора символы не доходят
		creep *= 1.0 - smoothstep(0.75, 1.15, inside(uv, res) / creep_reach);
	}
	col = max(col, ascii * creep * 0.95 * smoothstep(0.14, 0.42, stage));
	// Полупрозрачная вуаль символов на рамке прибора: сама рамка сквозь неё видна.
	if (creep_reach > 0.0) {
		float into = inside(uv, res) / creep_reach;
		float film = 1.0 - smoothstep(0.0, 1.25, into + (cloud(uv * res / creep_reach * 0.7 + vec2(t * 0.09, -t * 0.07)) - 0.5) * 1.7);
		film *= step(0.0, into) * (1.0 - smoothstep(0.75, 1.15, into));
		film *= creep_alpha * shot.a * smoothstep(0.14, 0.42, stage);
		float sign_over = letter(cell, local, 0.30 + 0.6 * hash(cell + 3.0), tick) * step(hash(cell + 23.0), 0.35 + film * 1.4);
		// На светлом корпусе символы тёмные, на тёмном — светлые.
		float light = smoothstep(0.30, 0.55, dot(shot.rgb, LUMA));
		vec3 tint = mix(ink * 1.2 + 0.10, vec3(0.03, 0.10, 0.17) + ink * 0.18, light);
		col = mix(col, vec3(0.03, 0.06, 0.09) + station * 0.2, film * 0.38);
		col = mix(col, tint, min(film * 1.35, 0.8) * sign_over);
	}
	// Символы сцены выходят за её край и там, где станция ещё живая.
	float halo = from_scene * (1.0 - body) * smoothstep(-2.0, -0.2, depth) * (1.0 - smoothstep(0.14, 0.42, stage));
	col = mix(col, picture_ascii, halo * 0.9);

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
