shader_type spatial;

// Обшивка и пол: каждая плита берёт свою клетку атласа (textures/hull_*, floor_*).
// Плита может быть любого размера: края и болты не растягиваются, тянется
// только середина. Данные плиты пишет station_kit.gd:
//   UV — место на плите в метрах, UV2 — её размер (0 — плита неправильной формы),
//   COLOR.rgb × 2 — оттенок плиты, COLOR.a × 255 — клетка атласа + 8 × поворот.

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wear_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec2 grid = ivec2(4, 2);
uniform float roughness_scale : hint_range(0.0, 2.0, 0.01) = 1.0;
uniform float relief : hint_range(0.0, 3.0, 0.01) = 1.0;
uniform float grime : hint_range(0.0, 1.0, 0.01) = 0.4;

const float CELL = 1.4;        // метров в клетке атласа
const float MARGIN = 0.24;     // край клетки, который не тянется
const float INSET = 0.004;     // отступ от соседней клетки

varying flat vec2 plate_size;
varying flat int plate_cell;
varying flat vec3 plate_shade;
varying flat vec3 axis_t;
varying flat vec3 axis_b;
varying vec2 plate_pos;
varying vec3 local_pos;
varying vec3 local_nrm;

void vertex() {
	int code = int(round(COLOR.a * 255.0));
	plate_cell = code % 8;
	int turn = code / 8;
	axis_t = turn == 0 ? vec3(1, 0, 0) : (turn == 1 ? vec3(0, 1, 0) : (turn == 2 ? vec3(-1, 0, 0) : vec3(0, -1, 0)));
	axis_b = cross(vec3(0, 0, 1), axis_t);
	plate_pos = UV;
	plate_size = UV2;
	plate_shade = COLOR.rgb;
	local_pos = VERTEX;
	local_nrm = NORMAL;
}

// Место вдоль стороны плиты → место в клетке, 0…1.
float nine_slice(float x, float size) {
	float m = min(MARGIN, size * 0.38);
	float k = MARGIN / CELL;
	if (x < m) {
		return x / m * k;
	}
	if (x > size - m) {
		return 1.0 - (size - x) / m * k;
	}
	return k + (x - m) / (size - 2.0 * m) * (1.0 - 2.0 * k);
}

void fragment() {
	vec2 at = plate_size.x < 0.001 ? plate_pos / CELL
			: vec2(nine_slice(plate_pos.x, plate_size.x), nine_slice(plate_pos.y, plate_size.y));
	at = clamp(at, vec2(0.0), vec2(1.0));
	at.y = 1.0 - at.y;
	vec2 cell = vec2(float(plate_cell % grid.x), float(plate_cell / grid.x));
	vec2 uv = (cell + INSET + at * (1.0 - 2.0 * INSET)) / vec2(grid);

	vec3 color = texture(albedo_map, uv).rgb * tint.rgb * plate_shade * 2.0;
	vec3 orm = texture(orm_map, uv).rgb;
	vec2 bump = (texture(normal_map, uv).xy * 2.0 - 1.0) * relief;
	float rough = orm.g * roughness_scale;

	// Крупные пятна и затёртость идут поверх плит и ломают повтор клеток.
	float dirt = texture(wear_map, local_pos.xy / 3.7 + 0.31).b;
	float haze = texture(wear_map, local_pos.yx / 1.3 + 0.67).b;
	float spot = smoothstep(0.56, 0.86, dirt) * grime;
	color *= 1.0 - 0.3 * spot;
	rough = mix(rough, 0.95, spot * 0.4) + (haze - 0.5) * 0.18 * grime;

	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = orm.b;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.5;
	vec3 n = normalize(normalize(local_nrm) + axis_t * bump.x + axis_b * bump.y);
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * n);
}
