shader_type spatial;

// Светильники и световые дорожки: рассеиватель с рядом диодов или бегущие
// стрелки на полу. Рисунок идёт вдоль длинной стороны бруса.

#include "res://chapters/marina/materials/station_mapping.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D emission_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float energy : hint_range(0.0, 8.0, 0.05) = 2.6;
uniform float flow = 0.0;                                   // метров в секунду, к −Z бруса
uniform bool only_top = false;                              // рисунок только сверху

void vertex() {
	MAP_VERTEX
}

void fragment() {
	vec3 n = normalize(local_nrm);
	vec3 glow = vec3(0.85);
	vec3 bend = vec3(0.0);
	if (shape == 1) {
		Face f = box_face();
		bool cap = abs(n.z) > 0.5;
		if (only_top && n.y < 0.5) {
			glow = vec3(0.0);
		} else if (!cap) {
			// v — поперёк полосы, ровно на всю ширину; u — вдоль, метрами.
			float across = f.edge.y / max(f.edge.y + abs(f.uv.y), 1e-4) * 0.5;
			float v = f.side.y < 0.0 ? across : 1.0 - across;
			vec2 uv = vec2((TIME * flow - f.uv.x * (f.t.z > 0.5 ? 1.0 : -1.0)) / tile, v);
			vec2 dx = vec2(dot(dFdx(local_pos), f.t) / tile, dFdx(v));
			vec2 dy = vec2(dot(dFdy(local_pos), f.t) / tile, dFdy(v));
			glow = textureGrad(emission_map, uv, dx, dy).rgb;
			vec2 xy = textureGrad(normal_map, uv, dx, dy).xy * 2.0 - 1.0;
			bend = -f.t * xy.x - f.b * xy.y;
		}
	}
	ALBEDO = tint.rgb * 0.25 * (0.4 + 0.6 * glow);
	ROUGHNESS = 0.35;
	EMISSION = tint.rgb * glow * energy;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * normalize(n + bend));
}
