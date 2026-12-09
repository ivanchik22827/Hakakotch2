shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

instance uniform float opacity = 0.0;
instance uniform float phase = 0.0;
instance uniform float seed = 0.0;
instance uniform float light_level = 0.0;
uniform vec4 surface_plane = vec4(0.0, 1.0, 0.0, 0.0);
uniform float floor_feather = 0.09;
uniform vec3 palette_gain = vec3(1.0);
varying float clearance;

void vertex() {
	vec3 world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	clearance = dot(world_vertex, surface_plane.xyz) + surface_plane.w;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 curl = vec2(p.x + (1.0 - p.y * p.y) * 0.15, p.y);
	vec2 advect = curl * vec2(3.2, 3.5) + vec2(seed * 27.3, seed * 48.7 + phase * 1.7);
	float body = noise(advect) * 0.63 + noise(advect * 2.7 - vec2(phase, 0.0)) * 0.26;
	body += noise(advect * 6.2) * 0.11;
	float feather = 1.0 - smoothstep(0.19, 0.99, length(p));
	float lobes = smoothstep(0.22, 0.73, body + 0.18 * feather) * feather;
	float light = light_level * (0.23 + 0.77 * UV.y) * (0.61 + 0.39 * body);

	ALBEDO = mix(vec3(0.22, 0.145, 0.083), vec3(0.73, 0.50, 0.25), light) * palette_gain;
	ALPHA = lobes * opacity * smoothstep(0.0, floor_feather, clearance);
}
