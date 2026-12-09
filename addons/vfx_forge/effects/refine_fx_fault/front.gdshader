shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.18, 1.0);
uniform float radius_phase = 0.0;
uniform float scar_strength = 0.0;
uniform float warning = 0.0;
uniform float shock = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float angle = atan(p.y, p.x);
	float r = length(p);
	float irregular = 0.038 * sin(angle * 5.0 + 0.4) + 0.018 * sin(angle * 13.0 + 2.7);
	float sector = sin(angle * 7.0 + sin(angle * 3.0) * 1.8);
	float small_breaks = smoothstep(-0.60, 0.05, sector + 0.40 * sin(angle * 23.0));
	float rim = 1.0 - smoothstep(0.004, 0.023, abs(r - 0.925 - irregular * 0.34));
	float line = warning * rim * (0.20 + small_breaks * 0.75);
	float front = r - (radius_phase + irregular * smoothstep(0.0, 0.48, r));
	float crest = (1.0 - smoothstep(0.004, 0.037, abs(front))) * (0.22 + small_breaks * 0.78);
	float wake = (1.0 - smoothstep(0.0, 0.15, -front)) * smoothstep(-0.018, 0.012, -front);
	float scar = (1.0 - smoothstep(0.0, 0.51, r)) * (0.65 + 0.35 * sin(angle * 6.0 + r * 27.0));
	vec3 light_color = mix(tint.rgb, vec3(1.0, 0.94, 0.77), max(crest * shock, line * 0.26));
	float opacity = line + shock * (crest * 0.9 + wake * 0.24);
	ALBEDO = mix(vec3(0.095, 0.051, 0.031), light_color, smoothstep(0.0, 0.29, opacity));
	ALPHA = clamp(opacity * tint.a + scar * scar_strength, 0.0, 1.0);
}
