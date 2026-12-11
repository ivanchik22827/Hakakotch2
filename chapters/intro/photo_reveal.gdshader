shader_type canvas_item;
render_mode unshaded;

// Signal-lock reveal: the report still resolves out of broadcast interference.
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform vec3 signal_color = vec3(0.38, 0.82, 0.74);

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p + 19.19);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = SCREEN_PIXEL_SIZE;
	float t = TIME;

	float grain = hash(floor(UV / (px * 1.4)) + vec2(t * 83.0, t * 47.0));
	float band = 0.5 + 0.5 * sin(UV.y / px.y * 1.6 + t * 22.0);
	float snow = grain * (0.45 + 0.55 * band);

	float n = noise(UV * vec2(420.0, 240.0) + vec2(t * 23.0, t * 13.0));
	n = n * 0.75 + noise(UV * vec2(90.0, 50.0) + vec2(t * 7.0, t * 5.0)) * 0.25;

	// The signal locks from left to right; the edge breaks into interference.
	float front = reveal * 1.3 - 0.15;
	float edge = UV.x + (n - 0.5) * 0.18;
	float dissolve = 1.0 - smoothstep(front - 0.045, front + 0.045, edge);

	vec3 snow_col = mix(vec3(0.008, 0.025, 0.028), signal_color, snow * 0.35);
	vec3 color = mix(snow_col, tex.rgb, dissolve);

	float scan = exp(-abs(UV.x - front) / max(px.x * 2.5, 0.0001));
	color += signal_color * scan * (1.0 - dissolve) * 0.35;

	float tear = step(0.99, hash(vec2(floor(UV.y / max(px.y * 2.0, 0.0001)), floor(t * 9.0))));
	color = mix(color, signal_color * 0.6, tear * 0.25 * (1.0 - dissolve));

	COLOR = vec4(color, 1.0);
}
