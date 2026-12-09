shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.08, 1.0);
uniform float age = 0.0;
uniform float power = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float radius = length(p);
	float asymmetry = (sin(a * 2.0 - 0.5) + sin(a * 7.0) * 0.35) * 0.045;
	float r = radius - asymmetry * age;
	float front = 0.1 + age * 0.85;
	float leading_edge = 1.0 - smoothstep(0.008, 0.038 + 0.05 * age, abs(r - front));
	float trailing_edge = smoothstep(front - 0.15, front - 0.01, r) * (1.0 - smoothstep(front - 0.01, front + 0.015, r));
	float broken = smoothstep(-0.76, 0.4, sin(a * 4.0 + 0.85 * sin(a * 9.0)));
	float glow = (1.0 - smoothstep(0.0, 0.60, radius)) * (1.0 - age);
	ALBEDO = mix(tint.rgb * 0.78, vec3(1.0, 0.85, 0.65), leading_edge * 0.75);
	ALPHA = tint.a * power * (leading_edge * broken * 0.40 + trailing_edge * 0.25 + glow * 0.48);
}
