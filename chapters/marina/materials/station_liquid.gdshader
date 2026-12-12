shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Жидкость в колбах: взвесь медленно ходит, пузырьки поднимаются, край светлее.

uniform vec4 tint : source_color = vec4(0.25, 0.85, 1.0, 0.6);
uniform float energy : hint_range(0.0, 4.0, 0.05) = 0.9;
uniform sampler2D wear_map : hint_default_black, filter_linear_mipmap, repeat_enable;

varying vec3 local_pos;
varying vec3 local_nrm;

void vertex() {
	local_pos = VERTEX;
	local_nrm = NORMAL;
}

void fragment() {
	vec2 p = abs(local_nrm.y) > 0.9 ? local_pos.xz : vec2(atan(local_pos.x, local_pos.z) / TAU, local_pos.y);
	// atan даёт скачок на шве: дробную часть сглаживает фиксированный уровень mip.
	float swirl = textureLod(wear_map, vec2(p.x * 1.0, p.y * 0.9 - TIME * 0.012), 3.0).b;
	vec2 cell = vec2(p.x * 14.0, p.y * 34.0 - TIME * 0.5);
	vec2 id = floor(cell);
	float pick = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 q = fract(cell) - 0.5 - vec2(sin(TIME * 2.0 + pick * 30.0) * 0.12, 0.0);
	float bubble = step(0.82, pick) * smoothstep(0.24, 0.16, length(q)) * (0.4 + 0.6 * smoothstep(0.06, 0.2, length(q)));
	bubble *= step(abs(local_nrm.y), 0.9);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float body = 0.65 + 0.7 * smoothstep(0.3, 0.75, swirl);
	ALBEDO = tint.rgb;
	EMISSION = tint.rgb * energy * (body + rim * 0.8 + bubble * 0.9);
	ALPHA = clamp(tint.a * (0.85 + 0.3 * rim) + bubble * 0.2, 0.0, 1.0);
	ROUGHNESS = 0.15;
}
