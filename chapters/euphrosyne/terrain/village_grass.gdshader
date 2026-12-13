shader_type spatial;

// Трава главы: вариант BinbunGrass без прозрачности.
// Травинка вырезается через discard, поэтому рисуется как обычный непрозрачный объект.

uniform sampler2D shape_atlas : repeat_disable;
uniform sampler2D noise_texture;
uniform sampler2D color_gradient;
uniform sampler2D wind_texture;
uniform vec2 wind_velocity = vec2(0.35, 0.16);
uniform float gust_light : hint_range(0.0, 0.25, 0.01) = 0.09;
uniform float alpha_cut_start : hint_range(0.0, 1.0, 0.05) = 0.4;
uniform float alpha_cut_end : hint_range(0.0, 1.0, 0.05) = 0.6;

varying flat int id;
varying vec3 world_pos;
varying float tip_light;

#include "res://Artemiy/grass/assets/BinbunGrass/src/shader/util/dither.gdshaderinc"

float blade_random(int index, int seed) {
	return sin(float(index + seed)) * 0.5 + 0.5;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	id = INSTANCE_ID;

	float gust = texture(wind_texture, world_pos.xz * 0.03 - TIME * 0.01 * wind_velocity).r;
	float bend = (1.0 - UV.y) * (1.0 - UV.y) * gust * 0.25;
	// На волне ветра тёплый блик идёт только по верхушкам травы.
	tip_light = gust_light * (1.0 - UV.y) * smoothstep(0.42, 0.73, gust);

	vec3 right = normalize(vec3(MAIN_CAM_INV_VIEW_MATRIX[0].x, 0.0, MAIN_CAM_INV_VIEW_MATRIX[0].z));
	float height = mix(0.67, 1.34, blade_random(id, 38));
	float width = mix(0.72, 1.28, blade_random(id, 95));
	vec3 world_vertex = MODEL_MATRIX[3].xyz + right * VERTEX.x * width;
	world_vertex.y += (VERTEX.y + 0.095) * height;
	world_vertex.xz += wind_velocity * bend;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_vertex, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	int tile = id % 4;
	// Отступ от края клетки атласа: иначе над травинкой видна полоска корней соседней клетки.
	vec2 edge = clamp(fwidth(UV), vec2(0.008), vec2(0.25));
	vec2 atlas_uv = (clamp(UV, edge, 1.0 - edge) + vec2(float(tile % 2), float(tile / 2))) * 0.5;
	float shape = texture(shape_atlas, atlas_uv, -1.6).r;
	shape = clamp((shape - alpha_cut_start) / (alpha_cut_end - alpha_cut_start), 0.0, 1.0);
	if (bayer4(FRAGCOORD.xy) + 0.01 > shape) {
		discard;
	}

	float patch_tone = texture(noise_texture, world_pos.xz * 0.1).r;
	ALBEDO = texture(color_gradient, vec2(patch_tone, 0.0)).rgb;
	ALBEDO *= mix(vec3(0.34, 0.35, 0.23), vec3(0.88, 0.81, 0.56), smoothstep(0.0, 1.0, 1.0 - UV.y));
	ALBEDO *= 1.0 + vec3(1.0, 0.83, 0.46) * tip_light;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(LIGHT, NORMAL) * ATTENUATION, 0.0) / PI;
}
