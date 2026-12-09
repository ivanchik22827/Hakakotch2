shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float effect_time;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), s.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), s.x), s.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// The longitudinal texture is dragged faster than the vertical eddies.
	vec2 q = p * vec2(3.2, 5.0) + effect_time * vec2(-0.94, 0.08);
	float turbulence = noise2(q) * 0.64 + noise2(q * 2.1 + vec2(2.8, 7.0)) * 0.36;
	float edge = length(p * vec2(1.0, 1.03)) + (turbulence - 0.5) * 0.42;
	float wisps = smoothstep(0.22, 0.78, turbulence + 0.24 * (1.0 - abs(p.y)));
	float volume = (1.0 - smoothstep(0.25, 0.98, edge)) * wisps;
	ALBEDO = COLOR.rgb * mix(0.71, 1.18, turbulence);
	ALPHA = COLOR.a * volume;
}
