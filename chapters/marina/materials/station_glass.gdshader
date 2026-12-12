shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

// Стекло: прозрачно в лоб, светлеет к краю, с едва заметными царапинами и пылью.

#include "res://chapters/marina/materials/station_mapping.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.65, 0.85, 1.0, 0.07);
uniform vec4 rim_color : source_color = vec4(0.6, 0.82, 1.0, 0.35);
uniform sampler2D wear_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scratches : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float dust : hint_range(0.0, 1.0, 0.01) = 0.12;
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.06;
uniform float shine : hint_range(0.0, 1.0, 0.01) = 0.6;     // блики ламп

void vertex() {
	MAP_VERTEX
}

void fragment() {
	vec3 a = abs(normalize(local_nrm));
	vec2 p = a.z > max(a.x, a.y) ? local_pos.xy : (a.y > a.x ? local_pos.xz : local_pos.zy);
	if (shape == 2 && a.y < 0.9) {
		p = vec2(mesh_uv.x * max(1.0, round(TAU * length(local_pos.xz) / 0.8)) * 0.8, local_pos.y);
	}
	vec4 w = texture(wear_map, p / 0.8 + seed.xy);
	float haze = texture(wear_map, p / 2.6 + seed.yz).b;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
	float mark = w.g * scratches + smoothstep(0.5, 0.95, haze) * dust;
	ALBEDO = mix(tint.rgb, rim_color.rgb, clamp(rim + mark, 0.0, 1.0));
	ALPHA = clamp(tint.a + rim * rim_color.a + mark * 0.35, 0.0, 1.0);
	ROUGHNESS = clamp(roughness + mark * 0.5, 0.0, 1.0);
	SPECULAR = shine;
}
