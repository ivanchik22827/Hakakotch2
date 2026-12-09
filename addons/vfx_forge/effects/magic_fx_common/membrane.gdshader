shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, fog_disabled;

uniform vec4 primary : source_color = vec4(0.14, 0.61, 1.0, 1.0);
uniform vec4 accent : source_color = vec4(0.66, 0.96, 1.0, 1.0);
uniform float phase;
uniform float wave;
uniform float opacity;
uniform float cells = 13.0;
uniform bool is_dome = false;
varying vec3 shell_point;

void vertex() {
	shell_point = VERTEX;
}

// UV repeats cleanly around the azimuth. Fade the grid at the spherical poles.
void fragment() {
	vec3 dir = normalize(shell_point);
	float latitude = asin(clamp(dir.y, -1.0, 1.0));
	float azimuth = atan(dir.z, dir.x);
	vec2 tile = vec2(azimuth / TAU, latitude / PI) * vec2(cells * 2.0, cells);
	float h = abs(fract(tile.y) - 0.5);
	float d1 = abs(fract(tile.x + 0.5 * tile.y) - 0.5);
	float d2 = abs(fract(tile.x - 0.5 * tile.y) - 0.5);
	vec3 stripes = vec3(h, d1, d2);
	vec3 aa = clamp(fwidth(stripes), vec3(0.010), vec3(0.18));
	vec3 lines = vec3(1.0) - smoothstep(vec3(0.015), vec3(0.026) + aa, stripes);
	float grid = max(lines.x, max(lines.y, lines.z)) * smoothstep(0.025, 0.38, length(dir.xz));
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.1);
	float band = exp(-pow((dir.y - wave) * 15.0, 2.0));
	float energy = (0.026 + rim * 0.53 + grid * (0.09 + band * 0.56) + band * 0.10);
	if (is_dome) {
		float columns = pow(0.5 + 0.5 * cos(azimuth * 12.0), 11.0);
		float flare = exp(-abs(dir.y - wave) * 9.0);
		energy = 0.02 + rim * 0.22 + grid * flare * 0.32 + flare * (0.22 + 0.46 * columns);
	}
	ALBEDO = mix(primary.rgb, accent.rgb, clamp(rim * 0.65 + band * 0.76 + 0.08 * sin(phase * TAU), 0.0, 1.0));
	ALPHA = energy * opacity * mix(primary.a, accent.a, clamp(rim + band, 0.0, 1.0));
}
