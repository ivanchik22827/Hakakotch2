shader_type canvas_item;
// Пробуждение: веки (open 0..1), размытие и тёплая подсветка век изнутри.
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float blur : hint_range(0.0, 1.0) = 1.0;
uniform float lids = 1.0; // 0 — без век: только расфокус («не до конца пришла в себя»)

void fragment() {
	vec3 col = textureLod(screen_tex, SCREEN_UV, blur * 4.5).rgb;
	// Двоение в расфокусе.
	col = mix(col, textureLod(screen_tex, SCREEN_UV + vec2(0.012 * blur, 0.0), blur * 4.5).rgb, 0.35 * blur);
	vec2 p = UV - 0.5;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	p.x *= aspect;
	float lid = open * 0.62 * (1.0 - p.x * p.x * 0.9);
	float w = 0.06 + 0.08 * (1.0 - open);
	float mask = mix(1.0, 1.0 - smoothstep(lid - w, lid, abs(p.y)), lids);
	vec3 inner = vec3(0.09, 0.015, 0.01) * smoothstep(0.0, 0.3, open);
	float edge = smoothstep(0.27, 0.71, length(UV - 0.5));
	float pulse = 0.95 + 0.05 * sin(TIME * 5.2);
	col *= mix(vec3(1.0), vec3(0.37, 0.065, 0.075), edge * pulse);
	col += vec3(0.042, 0.001, 0.003) * edge * pulse;
	COLOR = vec4(mix(inner, col, mask), 1.0);
}
