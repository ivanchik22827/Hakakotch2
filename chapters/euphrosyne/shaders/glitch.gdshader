shader_type canvas_item;
// Искажение «НИТИ»: сдвиг полос, разведение каналов, блоки знаков, засветка.
// intensity 0..1 — растёт после каждой фразы речи; rupture 0..1 — разрыв связи.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float rupture : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint = vec3(0.55, 0.95, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float k = clamp(intensity + rupture, 0.0, 1.0);
	float t = floor(TIME * (8.0 + 16.0 * k));
	float band = floor(uv.y * mix(24.0, 70.0, k));
	float n = hash(vec2(band, t));
	if (n > 1.0 - k * 0.55) {
		uv.x += (hash(vec2(band, t + 3.0)) - 0.5) * 0.09 * k;
	}
	float ca = 0.007 * k;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(ca, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(ca, 0.0)).b;
	// Блоки «знаков» — по краям сильнее, центр кадра бережём.
	vec2 cell = floor(uv * vec2(96.0, 54.0));
	float edge = smoothstep(0.18, 0.5, length(uv - 0.5));
	float bn = hash(cell + t * 1.7);
	float chance = k * (0.02 + 0.12 * edge) + rupture * 0.5;
	if (bn > 1.0 - chance) {
		vec2 f = fract(uv * vec2(96.0, 54.0));
		float glyph = step(0.35, hash(floor(f * 3.0) + cell + t));
		col = mix(col, tint * glyph, 0.55 + 0.4 * rupture);
	}
	// Строки развёртки.
	float scan = 0.5 + 0.5 * sin(uv.y * 900.0);
	col *= 1.0 - k * 0.12 * scan;
	// Тонировка и засветка при разрыве.
	col = mix(col, col * tint, k * 0.25);
	col = mix(col, vec3(0.75, 0.97, 1.0), rupture * rupture * 0.85);
	COLOR = vec4(col, 1.0);
}
