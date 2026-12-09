shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, fog_disabled;

uniform vec4 primary : source_color = vec4(1.0, 0.42, 0.09, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.90, 0.47, 1.0);
uniform float phase;
uniform float opacity;
uniform float veins = 5.0;

void fragment() {
	float h = 1.0 - UV.y;
	float crown = (1.0 - smoothstep(0.52, 1.0, h)) * smoothstep(0.0, 0.035, h);
	float facing = pow(max(dot(normalize(NORMAL), VIEW), 0.0), 1.8);
	float strip = pow(0.5 + 0.5 * cos(TAU * (UV.x * veins - h * 0.19)), 9.0);
	float drift = pow(0.5 + 0.5 * cos(TAU * (h * 1.6 - phase * 3.5)), 3.0);
	float core = facing * (0.41 + facing * 0.45);
	float streaks = strip * (0.18 + drift * 0.48) * smoothstep(0.02, 0.53, facing);
	ALBEDO = mix(primary.rgb, accent.rgb, clamp(1.05 - h + streaks, 0.0, 1.0));
	ALPHA = (core + streaks) * crown * opacity * mix(primary.a, accent.a, 1.0 - h);
}
