shader_type canvas_item;
render_mode unshaded;

uniform sampler2D glyph_atlas : filter_linear, repeat_disable;
uniform float opacity : hint_range(0.0, 1.0, 0.01) = 0.68;
uniform vec2 pointer = vec2(0.);
uniform vec2 extent = vec2(272.);
instance uniform bool reversed = false;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031, .1030, .0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// Interlocked lozenges, eight-point flowers and a double stitched selvage.
// One cell of the embroidery is one character from the game's Cyrillic atlas.
float ornament(vec2 cell) {
	float x = abs(cell.x);
	float y = abs(mod(cell.y + 8., 16.) - 8.);
	float r = x + y;
	float a = max(x,y);
	float b = min(x,y);
	bool petals = (a <= 3. && b == 0. && a > 0.) || (a == b && a <= 2. && a > 0.);
	bool frame = r == 5. || r == 6.;
	bool corner = x + (8. - y) <= 1.;
	bool hook = abs(x - 5.) + (8. - y) <= 2.;
	bool rails = x == 8. || (x == 7. && mod(y, 2.) == 0.);
	return float(petals || frame || corner || hook || rails);
}

float glyph(vec2 grid, float index) {
	float n = float(textureSize(glyph_atlas, 0).x) / 20.;
	vec2 f = clamp(fract(grid), vec2(.03), vec2(.97));
	vec2 uv = vec2((floor(index * n) + f.x) / n, f.y);
	vec2 d = vec2(.058 / n, .04);
	float ink = texture(glyph_atlas, uv).r;
	ink += .65 * (texture(glyph_atlas, uv + d).r + texture(glyph_atlas, uv - d).r);
	ink += .65 * (texture(glyph_atlas, uv + vec2(d.x,-d.y)).r + texture(glyph_atlas, uv - vec2(d.x,-d.y)).r);
	return smoothstep(.04, 1.18, ink);
}

void fragment() {
	// Each band crosses two adjacent edges. The corners share a single wave.
	vec2 p = (reversed ? UV : 1. - UV) * extent;
	p += (reversed ? -pointer : pointer) * vec2(9., 7.);
	float along = (p.y - p.x) * .707107;
	float across = (p.x + p.y) * .707107;
	float t = TIME * .86;
	float phase = along * .032 + .34 * sin(t) + pointer.x * .18;
	float ripple = .052 * along - t + pointer.y * .38;
	float wave = 113. - 19. * sin(phase) + 3.4 * cos(ripple);
	float slope = -.608 * cos(phase) - .1768 * sin(ripple);
	// Correct the width and shear of the lettering on the sloping folds.
	float normal = inversesqrt(1. + slope * slope);
	float x = (across - wave) * normal;
	float y = along * 1.085 + x * slope * normal * .58;
	vec2 grid = vec2(x / 3.45, y / 4.45) + .5;
	vec2 cell = floor(grid);
	float red = ornament(cell);
	float seed = hash(cell);
	float tick = floor(TIME * (.32 + .75 * seed) + 10. * seed);
	float ink = glyph(grid, .33 + .66 * hash(cell + tick));
	float sheen = pow(.5 + .5 * sin(phase - t * .4), 5.);
	float relief = .81 + .18 * slope + .10 * cos(ripple) + .08 * sheen;
	float edge = abs(x) - 29.325;
	float inside = 1. - smoothstep(-.55, .55, edge);
	float shade = .64 * (1. - smoothstep(-2., 11., edge - 2.));
	vec3 linen = vec3(.86,.84,.77) * (.34 + .66 * ink);
	vec3 embroidery = vec3(.88,.105,.065) * (.33 + .67 * ink);
	vec3 dye = mix(linen, embroidery, red) * relief;
	COLOR = vec4(dye * inside, opacity * max(shade, inside));
}
