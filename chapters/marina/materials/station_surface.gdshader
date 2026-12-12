shader_type spatial;

// Крашеные, металлические, резиновые и тканевые детали станции.
// Набор карт (цвет, нормали, ORM) один на вид материала, цвет задаёт tint.
// Рёбра брусьев и торцы труб скруглены и потёрты прямо в шейдере.

#include "res://chapters/marina/materials/station_mapping.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness_scale : hint_range(0.0, 3.0, 0.01) = 1.0;
uniform float metallic_scale : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float relief : hint_range(0.0, 2.0, 0.01) = 1.0;

group_uniforms wear;
uniform vec4 wear_color : source_color = vec4(0.62, 0.65, 0.69, 1.0);
uniform float wear_amount : hint_range(0.0, 1.0, 0.01) = 0.5;    // сколько краски сбито с рёбер
uniform float wear_width : hint_range(0.0, 0.05, 0.001) = 0.012;
uniform float edge_light : hint_range(0.0, 1.0, 0.01) = 0.3;     // светлая кромка
uniform float grime : hint_range(0.0, 1.0, 0.01) = 0.35;

void vertex() {
	MAP_VERTEX
}

vec3 tangent_normal(vec2 uv, vec2 dx, vec2 dy) {
	vec2 xy = textureGrad(normal_map, uv, dx, dy).xy * 2.0 - 1.0;
	return vec3(xy * relief, 0.0);
}

void fragment() {
	vec3 n = normalize(local_nrm);
	vec3 dpx = dFdx(local_pos);
	vec3 dpy = dFdy(local_pos);
	float pixel = length(dpx) + length(dpy);
	vec3 color;
	vec3 orm;
	vec3 bend = vec3(0.0);
	float edge = 1.0;
	vec2 wear_uv;

	if (shape == 0) {
		vec3 w = pow(abs(n), vec3(6.0));
		w /= w.x + w.y + w.z;
		color = vec3(0.0);
		orm = vec3(0.0);
		for (int i = 0; i < 3; i++) {
			if (w[i] < 0.03) {
				continue;
			}
			ivec2 axes = i == 0 ? ivec2(2, 1) : (i == 1 ? ivec2(0, 2) : ivec2(0, 1));
			vec2 uv = vec2(local_pos[axes.x], local_pos[axes.y]) / tile + seed.xy;
			vec2 dx = vec2(dpx[axes.x], dpx[axes.y]) / tile;
			vec2 dy = vec2(dpy[axes.x], dpy[axes.y]) / tile;
			color += w[i] * textureGrad(albedo_map, uv, dx, dy).rgb;
			orm += w[i] * textureGrad(orm_map, uv, dx, dy).rgb;
			vec3 tn = tangent_normal(uv, dx, dy);
			vec3 d = vec3(0.0);
			d[axes.x] = tn.x;
			d[axes.y] = -tn.y;
			bend += w[i] * d;
		}
		float total = step(0.03, w.x) * w.x + step(0.03, w.y) * w.y + step(0.03, w.z) * w.z;
		color /= total;
		orm /= total;
		wear_uv = w.y > 0.5 ? local_pos.xz : (w.x > 0.5 ? local_pos.zy : local_pos.xy);
	} else {
		Face f;
		if (shape == 1) {
			f = box_face();
		} else {
			f = cylinder_face();
		}
		vec2 uv = f.uv / tile;
		// У трубы по окружности сдвиг только целиком, иначе шов разойдётся.
		uv += seed.xy;
		// Шов развёртки трубы: производные берём из положения, а не из uv.
		vec2 dx = vec2(dot(dpx, f.t), dot(dpx, f.b)) / tile;
		vec2 dy = vec2(dot(dpy, f.t), dot(dpy, f.b)) / tile;
		color = textureGrad(albedo_map, uv, dx, dy).rgb;
		orm = textureGrad(orm_map, uv, dx, dy).rgb;
		vec3 tn = tangent_normal(uv, dx, dy);
		bend = f.t * tn.x - f.b * tn.y;
		vec2 r = vec2(edge_round(f.edge.x, f.radius, pixel), edge_round(f.edge.y, f.radius, pixel));
		vec3 out_x = f.side.x == 0.0 ? normalize(vec3(local_pos.x, 0.0, local_pos.z) + 1e-6) : f.t * f.side.x;
		bend += out_x * r.x * 0.9 + f.b * f.side.y * r.y * 0.9;
		edge = min(f.edge.x, f.edge.y);
		wear_uv = f.uv;
	}

	vec4 w1 = texture(wear_map, wear_uv / 0.55 + seed.yz);
	float dirt = texture(wear_map, wear_uv / 2.3 + seed.zx).b;

	color *= tint.rgb;
	float rough = orm.g * roughness_scale;
	float metal = orm.b * metallic_scale;

	// Грязь: мягкие пятна, матовее и чуть темнее.
	float spot = smoothstep(0.56, 0.86, dirt) * grime;
	color *= 1.0 - 0.28 * spot;
	rough = mix(rough, 0.9, spot * 0.35);

	// Рёбра: светлая кромка и сколы до металла. Тоньше пикселя — гаснут.
	float near = clamp(1.0 - edge / max(wear_width, 1e-4), 0.0, 1.0) * clamp(wear_width / max(pixel, 1e-5), 0.0, 1.0);
	color = mix(color, min(color * 1.5 + 0.02, vec3(1.0)), near * near * edge_light);
	float chip = smoothstep(0.98, 1.06, near * 0.62 + w1.r * (0.45 + 0.35 * wear_amount)) * step(1e-3, wear_amount);
	chip = max(chip, w1.g * 0.35 * wear_amount);
	color = mix(color, wear_color.rgb, chip);
	rough = mix(rough, 0.42, chip);
	metal = mix(metal, 0.6, chip);

	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metal;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.4;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * normalize(n + bend)) * (FRONT_FACING ? 1.0 : -1.0);
}
