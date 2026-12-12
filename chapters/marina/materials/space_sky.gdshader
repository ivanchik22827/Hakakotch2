shader_type sky;

// Космос за иллюминаторами: звёзды разной температуры, Млечный Путь с пылевыми
// прожилками, туманности, далёкие галактики, Солнце, Луна, три больших кометы
// и редкие быстрые росчерки. Всё считается в шейдере, текстур нет.
//
// Солнце стоит там, куда светит DirectionalLight сцены; хвосты комет смотрят от
// него. Время одно на весь шейдер, ускорить или остановить кометы — comet_speed.

group_uniforms background;
uniform vec3 deep : source_color = vec3(0.012, 0.018, 0.042);
uniform float brightness : hint_range(0.0, 4.0, 0.05) = 1.0;

group_uniforms stars;
uniform float star_amount : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float star_light : hint_range(0.0, 4.0, 0.05) = 1.0;
uniform float star_twinkle : hint_range(0.0, 1.0, 0.01) = 0.25;

group_uniforms milky_way;
uniform vec3 galaxy_pole = vec3(0.46, 0.72, -0.52);          // ось, вокруг которой лежит полоса
uniform vec3 galaxy_core = vec3(-0.62, 0.10, -0.78);         // где полоса ярче и шире
uniform float galaxy_light : hint_range(0.0, 4.0, 0.05) = 1.0;
uniform vec3 galaxy_cold : source_color = vec3(0.52, 0.63, 0.92);
uniform vec3 galaxy_warm : source_color = vec3(1.0, 0.82, 0.64);

group_uniforms nebula;
uniform float nebula_light : hint_range(0.0, 4.0, 0.05) = 1.0;
uniform vec3 nebula_a : source_color = vec3(0.84, 0.34, 0.66);
uniform vec3 nebula_b : source_color = vec3(0.10, 0.56, 0.72);
uniform vec3 nebula_c : source_color = vec3(0.34, 0.20, 0.80);
uniform vec3 nebula_place = vec3(0.34, 0.46, -0.82);         // самая яркая, перед окном рубки

group_uniforms sun;
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.80);
uniform float sun_size : hint_range(0.0, 0.1, 0.001) = 0.016;
uniform float sun_glare : hint_range(0.0, 2.0, 0.05) = 1.0;

group_uniforms moon;
uniform vec3 moon_place = vec3(-0.93, 0.34, 0.12);
uniform float moon_size : hint_range(0.0, 0.2, 0.001) = 0.045;

group_uniforms comets;
uniform float comet_light : hint_range(0.0, 4.0, 0.05) = 1.0;
uniform float comet_speed : hint_range(0.0, 10.0, 0.05) = 1.0;
uniform vec3 comet_ion : source_color = vec3(0.30, 0.62, 1.0);
uniform vec3 comet_dust : source_color = vec3(1.0, 0.90, 0.76);
uniform vec3 comet_coma : source_color = vec3(0.55, 1.0, 0.86);
uniform float streak_light : hint_range(0.0, 4.0, 0.05) = 1.0;

const mat3 TURN = mat3(vec3(0.00, 0.80, 0.60), vec3(-0.80, 0.36, -0.48), vec3(-0.60, -0.48, 0.64));

// ------------------------------------------------------------------ шум
float hash1(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float noise(vec3 x) {
	vec3 p = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n = p.x + p.y * 157.0 + p.z * 113.0;
	vec4 a = fract(sin(vec4(n, n + 1.0, n + 157.0, n + 158.0)) * 43758.5453);
	vec4 b = fract(sin(vec4(n + 113.0, n + 114.0, n + 270.0, n + 271.0)) * 43758.5453);
	vec4 c = mix(a, b, f.z);
	vec2 d = mix(c.xy, c.zw, f.y);
	return mix(d.x, d.y, f.x);
}

float fbm(vec3 p, int octaves) {
	float sum = 0.0;
	float k = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += k * noise(p);
		p = TURN * p * 2.03 + 11.7;
		k *= 0.5;
	}
	return sum;
}

// Хребтистый шум: тонкие волокна пыли.
float ridges(vec3 p, int octaves) {
	float sum = 0.0;
	float k = 0.5;
	for (int i = 0; i < octaves; i++) {
		float n = 1.0 - abs(noise(p) * 2.0 - 1.0);
		sum += k * n * n;
		p = TURN * p * 2.1 + 5.3;
		k *= 0.5;
	}
	return sum;
}

// ----------------------------------------------------------------- звёзды
// Клетки на гранях куба; atan выравнивает их угловой размер.
vec3 cube_cell(vec3 d, float cells, out float face) {
	vec3 a = abs(d);
	vec2 uv;
	if (a.x >= a.y && a.x >= a.z) {
		uv = d.yz / a.x;
		face = d.x > 0.0 ? 0.0 : 1.0;
	} else if (a.y >= a.z) {
		uv = d.xz / a.y;
		face = d.y > 0.0 ? 2.0 : 3.0;
	} else {
		uv = d.xy / a.z;
		face = d.z > 0.0 ? 4.0 : 5.0;
	}
	return vec3(floor((atan(uv) * 4.0 / PI * 0.5 + 0.5) * cells), face);
}

vec3 cube_dir(vec2 at, float cells, float face) {
	vec2 uv = tan((at / cells * 2.0 - 1.0) * PI / 4.0);
	vec3 d;
	if (face < 1.5) {
		d = vec3(face < 0.5 ? 1.0 : -1.0, uv.x, uv.y);
	} else if (face < 3.5) {
		d = vec3(uv.x, face < 2.5 ? 1.0 : -1.0, uv.y);
	} else {
		d = vec3(uv.x, uv.y, face < 4.5 ? 1.0 : -1.0);
	}
	return normalize(d);
}

vec3 star_tint(float t) {
	vec3 c = mix(vec3(1.0, 0.62, 0.38), vec3(1.0, 0.90, 0.74), smoothstep(0.0, 0.28, t));
	c = mix(c, vec3(1.0), smoothstep(0.28, 0.52, t));
	return mix(c, vec3(0.62, 0.77, 1.0), smoothstep(0.55, 1.0, t));
}

// Слой звёзд: cells клеток на сторону грани, в доле chance из них есть звезда.
vec3 star_layer(vec3 d, float cells, float chance, float light, float pixel, float flare) {
	float face;
	vec3 id = cube_cell(d, cells, face);
	vec3 r = hash3(id + cells * 0.37);
	if (r.x > chance) {
		return vec3(0.0);
	}
	vec3 q = hash3(id.yxz * 1.7 + cells + 3.1);
	vec3 star = cube_dir(id.xy + 0.3 + 0.4 * q.xy, cells, face);
	vec3 v = d - star;
	float dist = length(v);
	// Величина: слабых много, ярких единицы.
	float power = light * (0.12 + 3.0 * pow(q.z, 7.0));
	power *= 1.0 - star_twinkle * 0.5 * (1.0 + sin(TIME * (0.6 + 1.7 * r.y) + r.z * 40.0)) * r.y;
	float size = max(pixel * 0.85, 0.0009 * (0.5 + q.z * 0.5));
	float body = exp(-dist * dist / (size * size)) * min(1.0, 0.0009 * 0.0009 / (size * size) * 4.0);
	vec3 c = star_tint(r.y) * body * power;
	if (flare > 0.0 && q.z > 0.80) {
		// У самых ярких мягкий ореол и тонкий крест.
		vec3 side = normalize(cross(star, vec3(0.13, 1.0, 0.07)));
		vec3 up = cross(side, star);
		vec2 p = vec2(dot(v, side), dot(v, up));
		float big = (q.z - 0.80) / 0.20;
		big *= big;
		float reach = 0.006 + 0.024 * big;
		float halo = exp(-dist / (reach * 0.22)) * 0.20;
		vec2 arm = exp(-abs(p.yx) / max(pixel * 0.6, 0.00035)) * exp(-abs(p) / (reach * 0.55));
		c += star_tint(r.y) * flare * (0.15 + big) * (halo + (arm.x + arm.y) * 0.45) * power * 0.7;
	}
	return c;
}

// -------------------------------------------------------------- галактики
vec3 spiral(vec3 d, vec3 at, vec3 tint, float size, float tilt, float spin) {
	at = normalize(at);
	if (dot(d, at) < 1.0 - size * size * 8.0) {
		return vec3(0.0);
	}
	vec3 side = normalize(cross(at, vec3(0.2, 1.0, 0.1)));
	vec3 up = cross(side, at);
	vec2 p = vec2(dot(d, side), dot(d, up)) / size;
	p = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * p;
	p.y /= tilt;
	float r = length(p);
	float arms = 0.5 + 0.5 * cos(2.0 * atan(p.y, p.x) - 7.0 * log(r + 0.08));
	float disk = exp(-r * 2.4) * mix(0.35, 1.0, arms * smoothstep(0.1, 0.5, r));
	float core = exp(-r * r * 26.0);
	return (tint * disk + vec3(1.0, 0.86, 0.66) * core * 1.4) * smoothstep(2.6, 1.2, r);
}

// ---------------------------------------------------------------- кометы
// Комета в точке head: ядро, зеленоватая кома, прямой голубой ионный хвост с
// бегущими волокнами и широкий изогнутый пылевой.
vec3 comet(vec3 d, vec3 head, vec3 sun_dir, float size, float seed, float pixel) {
	float facing = dot(d, head);
	if (facing < 0.55) {
		return vec3(0.0);
	}
	vec3 tail = normalize(head * dot(sun_dir, head) - sun_dir);
	vec3 side = cross(head, tail);
	vec2 p = vec2(dot(d, tail), dot(d, side)) / size;
	float r = length(p);
	if (p.x < -0.25 || abs(p.y) > 0.6 || p.x > 1.5) {
		return vec3(0.0);
	}
	float a = max(p.x, 0.0);
	float grow = smoothstep(-0.004, 0.03, p.x);

	// Ионный: узкий, почти прямой, чуть колышется; по нему бегут волокна.
	float sway = (noise(vec3(a * 5.0 - TIME * 0.12, seed, 0.0)) - 0.5) * 0.030 * a;
	float w = 0.0050 + 0.034 * a;
	float y = (p.y - sway) / w;
	float rays = noise(vec3(y * 1.7, a * 1.4 - TIME * 0.05, seed + 4.0)) * 0.7
			+ noise(vec3(y * 4.6, a * 3.0 - TIME * 0.16, seed)) * 0.5
			+ noise(vec3(y * 10.0, a * 7.0 - TIME * 0.4, seed + 2.0)) * 0.3;
	float ion = exp(-y * y * 0.9) * exp(-a * 2.4) * rays * rays * 0.95 * grow * smoothstep(1.45, 0.7, p.x);

	// Пылевой: отстаёт от головы, поэтому изогнут и шире, с косыми полосами.
	float bend = p.y - 0.30 * a * a - 0.06 * a;
	float dw = 0.010 + 0.17 * a;
	float z = bend / dw;
	float bands = 0.45 + 0.55 * noise(vec3(z * 2.2 + a * 5.0, a * 1.8 - z * 1.1, seed + 9.0))
			+ 0.35 * noise(vec3(z * 9.0 + a * 16.0, a * 4.0 - z * 3.0, seed + 13.0));
	float dust = exp(-z * z * (z < 0.0 ? 3.0 : 1.2)) * exp(-a * 3.2) * bands * grow;
	dust *= mix(1.0, 0.45, smoothstep(0.0, 0.5, a)) * smoothstep(0.6, 0.4, abs(p.y)) * smoothstep(1.45, 0.7, p.x);

	// Кома сжата со стороны Солнца и вытянута в хвост.
	float shell = length(vec2(p.x < 0.0 ? p.x * 1.5 : p.x * 0.62, p.y));
	float soft = max(pixel / size, 0.0024);
	float core = exp(-r * r / (soft * soft * 2.0)) * 6.0;
	float coma = 0.00042 / (shell * shell + 0.00052) * smoothstep(0.22, 0.0, shell) + exp(-shell * 30.0) * 0.14;
	return mix(comet_coma, vec3(1.0), exp(-shell * 60.0) * 0.8) * coma + vec3(1.0, 0.98, 0.94) * core + comet_ion * ion * 1.5 + comet_dust * dust * 0.95;
}

// Голова идёт по дуге от a к b за period секунд, у концов комета гаснет.
vec3 comet_pass(vec3 d, vec3 a, vec3 b, float period, float phase, vec3 sun_dir, float size, float seed, float pixel) {
	float t = fract(TIME * comet_speed / period + phase);
	float fade = smoothstep(0.0, 0.10, t) * smoothstep(1.0, 0.90, t);
	return comet(d, normalize(mix(a, b, t)), sun_dir, size, seed, pixel) * fade;
}

// Быстрый росчерк: раз в period секунд, каждый раз в новом месте.
vec3 streak(vec3 d, float period, float seed, float pixel) {
	float t = TIME / period + seed;
	float n = floor(t);
	float k = (t - n) * period / 1.6;
	if (k > 1.0) {
		return vec3(0.0);
	}
	vec3 r = hash3(vec3(n, seed * 17.0, 4.0)) * 2.0 - 1.0;
	vec3 q = hash3(vec3(n + 7.0, seed * 31.0, 9.0)) * 2.0 - 1.0;
	vec3 at = normalize(r + vec3(0.0, 0.45, 0.0));
	vec3 way = normalize(cross(at, q));
	vec3 head = normalize(at + way * mix(-0.35, 0.35, k));
	if (dot(d, head) < 0.8) {
		return vec3(0.0);
	}
	float x = dot(d - head, way);
	float y = dot(d, cross(head, way));
	float w = max(pixel * 0.8, 0.0007);
	float line = exp(-y * y / (w * w)) * smoothstep(0.002, 0.0, x) * exp(x * 13.0);
	float glow = exp(-length(vec2(x, y)) * 260.0);
	return (vec3(0.75, 0.9, 1.0) * line + vec3(1.0) * glow) * sin(k * PI) * 2.2;
}

// -------------------------------------------------------------------- небо
void sky() {
	if (AT_CUBEMAP_PASS) {
		// Карта отражений сцене не нужна: незачем считать её каждый кадр.
		COLOR = deep * brightness;
	} else {
		vec3 d = normalize(EYEDIR);
		float pixel = max(length(dFdx(EYEDIR)), length(dFdy(EYEDIR)));
		vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(0.7, 0.6, 0.37));

		// Млечный Путь: полоса вокруг полюса, у ядра шире и теплее.
		vec3 pole = normalize(galaxy_pole);
		vec3 core = normalize(galaxy_core - pole * dot(galaxy_core, pole));
		vec3 warp = vec3(noise(d * 2.1 + 3.0), noise(d * 2.1 + 17.0), noise(d * 2.1 + 31.0)) - 0.5;
		float lat = dot(d, pole) + warp.x * 0.16;
		float near = 0.5 + 0.5 * dot(d, core);
		float wide = mix(0.11, 0.26, near * near * near);
		float band = exp(-lat * lat / (wide * wide));
		float bulge = exp(-lat * lat / 0.030) * pow(near, 9.0);
		vec3 color = deep * (0.75 + 0.5 * near);
		float crowd = band;
		float veil = 0.0;
		if (band > 0.01) {
			vec3 q = d * 4.2 + warp * 1.1;
			float clouds = fbm(q, 6);
			float lanes = ridges(d * 5.2 + warp * 1.5 + clouds * 0.9 + 8.0, 5);
			float grain = noise(d * 70.0) * noise(d * 150.0 + 9.0);
			// Пыль лежит вдоль середины полосы и съедает свет.
			float dust = smoothstep(0.30, 0.62, lanes * 0.8 + 0.28 * clouds) * exp(-lat * lat / (wide * wide * 0.34));
			float glow = band * smoothstep(0.20, 0.80, clouds) * 0.24 + bulge * 0.34 * (0.35 + 1.2 * clouds);
			glow *= 0.82 + 0.9 * grain;
			veil = dust;
			color += mix(galaxy_cold, galaxy_warm, clamp(bulge * 1.25 + 0.25 * clouds, 0.0, 1.0)) * glow * (1.0 - 0.90 * dust) * galaxy_light;
			color += vec3(0.50, 0.17, 0.09) * smoothstep(0.1, 0.6, dust) * (1.0 - dust) * (bulge + band * 0.25) * 0.22 * galaxy_light;
			// Розовые пятна водорода вдоль рукава.
			float pink = smoothstep(0.70, 0.95, noise(d * 17.0 + 70.0)) * smoothstep(0.30, 0.8, noise(d * 46.0));
			color += nebula_a * pink * band * (1.0 - 0.6 * dust) * 0.11 * galaxy_light;
			crowd *= 1.0 - 0.75 * dust;
		}

		// Туманности: редкие облака с волокнами и подсвеченными краями.
		float hero = exp(-pow(length(d - normalize(nebula_place)) / 0.42, 2.0));
		float mask = smoothstep(0.44, 0.76, noise(d * 1.55 + 41.0) * 0.72 + band * 0.16 + hero * 0.50);
		if (mask > 0.005) {
			vec3 q = d * 2.6 + warp * 2.2 + 60.0;
			float body = fbm(q, 5);
			float veins = ridges(q * 1.9 + body * 1.4, 4);
			float gas = mask * smoothstep(0.24, 0.74, body) * (0.30 + 1.3 * veins * veins);
			vec3 hue = mix(nebula_b, nebula_a, smoothstep(0.38, 0.62, noise(d * 2.9 + 90.0) + (veins - 0.4) * 0.35));
			hue = mix(hue, nebula_c, smoothstep(0.50, 0.80, body) * 0.40);
			// Плотные места светятся почти белым, у краёв тёмные столбы.
			hue = mix(hue, vec3(1.0, 0.88, 0.80), smoothstep(0.42, 0.85, gas) * 0.55);
			gas *= 1.0 - 0.75 * smoothstep(0.52, 0.72, ridges(q * 1.3 + 30.0, 4)) * smoothstep(0.35, 0.6, body);
			color += hue * gas * (0.55 + 0.75 * hero) * nebula_light * (1.0 - 0.6 * veil);
			crowd += gas * 0.25;
		}

		// Галактики.
		color += spiral(d, vec3(-0.42, 0.52, -0.74), vec3(0.55, 0.68, 1.0), 0.030, 0.42, 0.7) * 0.55;
		color += spiral(d, vec3(0.72, 0.66, -0.20), vec3(0.70, 0.74, 1.0), 0.020, 0.75, 2.1) * 0.45;
		color += spiral(d, vec3(0.30, 0.34, 0.89), vec3(0.62, 0.70, 1.0), 0.026, 0.30, 1.2) * 0.5;

		// Звёзды: в полосе гуще, за пылью реже.
		float amount = star_amount;
		vec3 stars = star_layer(d, 260.0, amount * (0.16 + 0.80 * crowd), 0.32, pixel, 0.0);
		stars += star_layer(TURN * d, 130.0, amount * (0.30 + 0.45 * crowd), 0.48, pixel, 0.0);
		stars += star_layer(d, 44.0, amount * 0.50, 1.15, pixel, 0.0);
		stars += star_layer(TURN * d, 15.0, amount * 0.75, 3.0, pixel, 1.0);

		// Луна: шар с морями и кратерами, свет от того же Солнца.
		vec3 moon = normalize(moon_place);
		float off = length(d - moon) / max(moon_size, 1e-4);
		if (off < 1.02 && dot(d, moon) > 0.0) {
			vec3 side = normalize(cross(moon, vec3(0.0, 1.0, 0.0)));
			vec3 up = cross(side, moon);
			vec2 p = vec2(dot(d, side), dot(d, up)) / moon_size;
			vec3 n = p.x * side + p.y * up - moon * sqrt(max(0.0, 1.0 - dot(p, p)));
			vec3 s = vec3(p, sqrt(max(0.0, 1.0 - dot(p, p))));
			float seas = smoothstep(0.42, 0.62, fbm(s * 1.9 + 5.0, 3));
			float rough = fbm(s * 9.0, 3) - 0.5;
			float pits = smoothstep(0.62, 0.85, noise(s * 13.0 + 2.0)) - 0.6 * smoothstep(0.66, 0.9, noise(s * 13.0 + 2.35));
			float lit = smoothstep(-0.03, 0.55, dot(n, sun_dir) + rough * 0.25 + pits * 0.18);
			vec3 ground = mix(vec3(0.62, 0.61, 0.58), vec3(0.30, 0.31, 0.34), seas) * (0.85 + 0.5 * rough);
			float rim = smoothstep(1.02, 1.0 - pixel / moon_size * 1.5, off);
			color = mix(color, ground * (lit * 1.25 + 0.012), rim);
			stars *= 1.0 - rim;
		}

		color += stars * star_light;
		color *= brightness;

		// Кометы. Первая медленно плывёт перед окном рубки, две идут через другие окна.
		vec3 c = comet_pass(d, vec3(-0.50, 0.17, -0.85), vec3(0.22, 0.26, -0.94), 420.0, 0.36, sun_dir, 0.62, 1.0, pixel);
		c += comet_pass(d, vec3(-0.95, 0.62, -0.30), vec3(-0.60, 0.26, -0.85), 300.0, 0.10, sun_dir, 0.34, 5.0, pixel) * 0.8;
		c += comet_pass(d, vec3(0.95, 0.16, -0.55), vec3(0.80, 0.55, 0.62), 360.0, 0.55, sun_dir, 0.46, 9.0, pixel) * 0.9;
		color += c * comet_light;
		color += (streak(d, 7.0, 0.13, pixel) + streak(d, 11.0, 0.61, pixel)) * streak_light;

		// Солнце: диск, корона, мягкие лучи.
		float s = length(d - sun_dir);
		float disk = smoothstep(sun_size + pixel, sun_size - pixel, s);
		vec3 side = normalize(cross(sun_dir, vec3(0.0, 1.0, 0.0)));
		vec3 up = cross(side, sun_dir);
		float angle = atan(dot(d, up), dot(d, side));
		float rays = 0.65 + 0.35 * noise(vec3(cos(angle) * 5.0, sin(angle) * 5.0, 3.0));
		float corona = 0.00060 / (s * s + 0.0005) * rays * exp(-s * 4.0) + 0.016 * exp(-s * 4.0);
		color += sun_color * (disk * 14.0 + corona * sun_glare);

		COLOR = color;
	}
}
