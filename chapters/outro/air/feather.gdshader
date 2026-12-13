shader_type canvas_item;
render_mode unshaded;

uniform sampler2D letters : filter_linear, repeat_disable;
uniform float flight = 0.0;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// Convert the lit, animated mesh into the ivory and black ink of the menu print.
void fragment() {
	vec4 layer = texture(TEXTURE, UV);
	vec2 d = TEXTURE_PIXEL_SIZE;
	vec4 a = texture(TEXTURE, UV - vec2(d.x, 0.0));
	vec4 b = texture(TEXTURE, UV + vec2(d.x, 0.0));
	vec4 c = texture(TEXTURE, UV - vec2(0.0, d.y));
	vec4 e = texture(TEXTURE, UV + vec2(0.0, d.y));
	float contour = max(max(a.a, b.a), max(c.a, e.a)) - min(min(a.a, b.a), min(c.a, e.a));
	float opacity = max(layer.a, contour * 0.81);
	float pass = smoothstep(2.40, 3.12, flight);
	if (opacity < 0.005 && pass == 0.0) {
		discard;
	}
	vec2 p = UV / d;
	float value = dot(layer.rgb, vec3(0.26, 0.65, 0.09));
	float hatching = 0.5 + 0.5 * sin(p.x * 1.52 - p.y * 1.1 + 4.0 * value);
	vec2 grid = p / vec2(6.0, 8.0);
	float n = float(textureSize(letters, 0).x) / 20.0;
	float letter = floor((0.2 + 0.73 * value) * n);
	vec2 stamp = vec2((letter + fract(grid.x)) / n, fract(grid.y));
	float glyph = texture(letters, stamp).r;
	vec3 black = vec3(0.016, 0.028, 0.044);
	vec3 cream = vec3(1.0, 0.955, 0.81);
	vec3 base = mix(black, vec3(0.44, 0.51, 0.51), smoothstep(0.05, 0.58, value));
	base = mix(base, cream, smoothstep(0.41, 0.99, value));
	float red = smoothstep(0.068, 0.24, layer.r - layer.g);
	base = mix(base, vec3(1.0, 0.25, 0.08) * (0.64 + value * 1.34), red);
	float shadow = 1.0 - smoothstep(0.3, 0.96, value);
	base *= 1.0 - 0.17 * shadow * hatching;
	base += (0.03 + 0.12 * shadow) * glyph * cream;
	float light = 0.5 + 0.5 * cos(flight * 3.2 + dot(p, vec2(0.009, 0.001)));
	base = mix(base, mix(vec3(0.67, 0.9, 0.86), cream, light), contour * (0.5 + 0.42 * light));
	// On the closest pass the tail unweaves into type before it can cover the hosts.
	if (pass > 0.0) {
		vec2 cell = floor(grid);
		float noise = hash(cell);
		float front = UV.x * 0.88 + UV.y * 0.12 + 0.13 * (noise - 0.5) + 2.0 * pass - 1.34;
		float dissolve = smoothstep(-0.15, 0.12, front);
		vec2 uv = (cell + 0.5) * vec2(6., 8.) * d;
		uv.x -= (0.02 + 0.15 * noise) * dissolve;
		float ghost = texture(TEXTURE, uv).a;
		float symbol = texture(letters, vec2((floor((0.26 + 0.72 * noise) * n) + fract(grid.x)) / n, fract(grid.y))).r;
		float tail = ghost * (0.09 + symbol) * (1.0 - smoothstep(0.08, 0.53, front));
		opacity = mix(opacity, tail, dissolve);
		base = mix(base, mix(cream, vec3(1.0, 0.26, 0.10), step(0.89, noise)), dissolve);
	}
	COLOR = vec4(base, opacity);
}
