shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float reveal = 0.0;
uniform float strength = 1.0;
uniform float filaments = 0.0;
uniform float charge = 0.0;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float front = reveal - UV.x;
	float appear = smoothstep(-0.012, 0.018, front);
	float edge = pow(max(1.0 - across, 0.0), 2.2);
	float spine = 1.0 - smoothstep(0.07, 0.28, across);
	float channels = mix(1.0, COLOR.g, filaments);
	float tip = smoothstep(0.61, 0.93, UV.x) * charge;
	vec3 hot = mix(tint.rgb, vec3(1.0, 0.98, 0.93), spine * (0.55 + 0.45 * charge));
	ALBEDO = mix(hot, vec3(1.0), tip * spine * 0.24);
	ALPHA = strength * appear * COLOR.r * channels * (edge * 0.66 + spine * 0.34) * tint.a;
}
