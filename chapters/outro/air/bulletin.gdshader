shader_type canvas_item;
render_mode unshaded;

// Work in the same 1600 x 900 space as the studio feed, including on the TV.
uniform sampler2D letters : filter_linear, repeat_disable;
uniform sampler2D minsk : source_color, filter_linear, repeat_disable;
uniform vec2 page = vec2(1600.0, 900.0);
uniform float spread = 0.0;
uniform float river = 809.0;
uniform float clock = 0.0;
uniform float wipe : hint_range(0.0, 1.0) = 0.0;
uniform bool sign_off = false;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float glyph(vec2 grid, float index) {
	float n = float(textureSize(letters, 0).x) / 20.0;
	vec2 s = clamp(fract(grid), vec2(0.03), vec2(0.97));
	return texture(letters, vec2((floor(index * n) + s.x) / n, s.y)).r;
}

// A repeated eight-point rosette bounded by a stitched diamond.
float weave(vec2 cell) {
	vec2 u = abs(mod(cell + 16.0, 32.0) - 16.0);
	float a = max(u.x, u.y);
	float b = min(u.x, u.y);
	float d = a + b;
	bool petals = (a <= 7.0 && b <= 2.0 && a-b <= 5.0)
		|| (a <= 5.0 && b >= 3.0 && d <= 9.0);
	bool trim = d == 11.0 || d == 14.0 || (a == 10.0 && b <= 2.0);
	bool corners = (a == 16.0 && b > 9.0) || (a >= 13.0 && d < 30.0 && b >= 11.0);
	return float((petals && (d > 2.0 || d == 0.0)) || trim || corners);
}

float fine(float d) {
	return 1.0 - smoothstep(0.1, max(1.0, fwidth(d)), abs(d));
}

void fragment() {
	vec2 p = (UV - 0.5) * page + vec2(800.0, 450.0);
	float t = clock;
	vec2 grid = p / vec2(8.0, 12.0);
	float seed = hash(vec2(floor(grid.x), 39.0));
	grid.y -= t * (0.25 + 1.2 * seed);
	float value = hash(floor(grid));
	float ink = glyph(grid, 0.22 + 0.77 * value);
	float flow = pow(fract(grid.y / 35.0 + seed * 91.0), 5.0);
	vec2 sun = vec2(1126.0 + spread, 425.0) + vec2(5.5 * sin(t * 0.45), 3.0 * cos(t * 0.6));
	vec2 q = p - sun;
	float r = length(q);
	float angle = atan(q.y, q.x);
	float radius = 240.0 + 1.8 * cos(t * 1.09);
	float halo = exp(-abs(r - radius) * 0.009);
	float west = length((p - vec2(355.0, 490.0)) / vec2(590.0, 490.0));

	vec3 teal = sign_off ? vec3(0.21, 0.31, 0.28) : vec3(0.075, 0.39, 0.48);
	vec3 sky = vec3(0.012, 0.032, 0.048) + teal * 0.11;
	sky += teal * (0.21 * exp(-west) + 0.24 * exp(-r * 0.003));
	sky += teal * 0.63 * exp(-abs(river - 55.0 - p.y) * 0.011);
	sky += (vec3(0.46, 0.81, 0.78) * ink * (0.06 + flow * 0.47)
			* (0.24 + 0.76 * step(0.64, seed)) * smoothstep(0.28, 1.05, west));
	// Sparkling registration marks carry over into the dial.
	float glint = pow(0.5 + 0.5 * sin(t * 1.9 + value * 990.0), 4.0);
	sky += vec3(1.0, 0.74, 0.43) * glint * step(0.994, value)
		* (1.0 - smoothstep(0.02, 0.19, length(fract(grid) - 0.5)));

	vec3 scarlet = vec3(1.0, 0.18, 0.07);
	sky += halo * mix(teal * 0.22, scarlet * 0.27, float(sign_off));
	float bearing = (angle / TAU + 0.5) * 180.0 + 1.4 * sin(t * 0.46);
	float index = floor(bearing);
	float tick = mix(5.0, 12.0, float(mod(index, 5.0) == 0.0));
	float ticks = (1.0 - smoothstep(0.02, 0.14, abs(fract(bearing) - 0.5)))
		* (1.0 - smoothstep(tick, tick + 1.0, abs(r - radius - 37.0)));
	float sweep = fract(-bearing / 180.0 + 0.06 * t + 0.22);
	float trace = fine(r - radius - 25.0);
	float dashes = fine(r - radius - 76.0) * step(0.72, fract(bearing * 0.5));
	vec3 dial = vec3(0.77, 0.93, 0.84) * (0.12 + 0.35 * sweep);
	sky += dial * (ticks + dashes * 0.73 + 0.42 * trace);
	sky += vec3(1.0, 0.57, 0.26) * pow(sweep, 8.0) * (ticks + trace);
	float theta = (0.06 * t + 0.22) * TAU - PI;
	float point = length(q - vec2(cos(theta), sin(theta)) * (radius + 25.0));
	sky += vec3(1., 0.77, 0.42) * (exp(-point * 0.18) + 1.0 - smoothstep(2.5, 3.8, point));

	// A red sun of woven linen, with individual Cyrillic characters in the thread.
	vec2 loom = q / 4.15;
	float motif = weave(floor(loom + 0.5));
	float stitch = glyph(loom + 0.5, 0.24 + 0.31 * motif + 0.4 * hash(floor(loom + 0.5)));
	float seam = hash(vec2(floor(loom.y), 4.0));
	float edge = r - radius + seam * 1.8;
	float sun_light = clamp(0.69 - dot(q, vec2(0.00094, 0.00155)), 0.0, 1.0);
	vec3 linen = mix(vec3(0.42, 0.029, 0.065), vec3(1.1, 0.245, 0.104), sun_light);
	linen *= (0.67 + 0.32 * motif + 0.23 * stitch + 0.08 * seam);
	sky += scarlet * (0.26 * exp(-abs(edge) * 0.067) + 0.33 * fine(edge - 5.0));
	sky = mix(sky, linen, 1.0 - smoothstep(-1.0, 1.0, edge));

	// Stepped skyline on the Svislach. Let just the lights ripple below the bank.
	float water = p.y - river;
	float ripple = sin(p.y * 0.29 - t * 1.24) + 0.7 * sin(p.x * 0.032 + p.y * 0.13 + t);
	float street = (p.x - 800.) * min(1., 1890. / page.x) + 960.;
	vec2 city_uv = vec2(street + 5.5 * cos(t * 0.33), 211.0 - abs(water));
	city_uv.x += max(water, 0.0) * 0.12 * ripple;
	city_uv /= vec2(1920., 252.);
	vec4 city = texture(minsk, city_uv);
	float light = max(0.0, city.r - city.g * 0.9);
	vec3 buildings = city.rgb * vec3(0.78, 0.86, 0.87) + light * vec3(0.77, 0.36, 0.05);
	float reflection = clamp(0.22 + 0.16 * ripple, 0., 1.) * exp(-abs(water) * 0.016);
	sky = mix(sky, buildings, city.a * (water < 0.0 ? 0.72 : reflection));
	sky += teal * fine(water) * 0.62;

	// The outgoing feather leaves a diagonal front of discrete stitches.
	vec2 tile = floor(p / vec2(9.0, 12.0));
	float front = UV.x - (UV.y - 0.5) * 0.32 + (hash(tile) - 0.5) * 0.082;
	float gap = front - mix(1.33, -0.33, wipe);
	float coverage = 1.0 - smoothstep(-0.085, 0.07, gap);
	float selvedge = exp(-abs(gap) * 18.);
	sky += (0.24 + ink) * selvedge * vec3(1., 0.77, 0.47);
	COLOR = vec4(sky, coverage * COLOR.a);
}
