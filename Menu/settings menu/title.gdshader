shader_type canvas_item;
render_mode unshaded;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform float glitch = 0.;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// НАСТРОЙКИ in a grid of 11 x 12 cells per letter.
float word(vec2 q) {
	float y = q.y;
	float i = floor(q.x / 14.);
	float x = mod(q.x,14.);
	if (x > 10. || i < 0. || i > 8. || y > 11.) { return 0.; }
	if (y < 0.) {
		return float(i == 6. && ((y == -2. && abs(x-5.) <= 2.) || (y == -3. && abs(x-5.) == 3.)));
	}
	bool sides = x < 2. || x > 8.;
	if (i == 0.) { return float(sides || y == 5. || y == 6.); }
	if (i == 1.) {
		float leg = floor(y * .39);
		return float(abs(x-5.) <= leg+1. && (abs(x-5.) >= leg || y == 7. || y == 8.));
	}
	if (i == 2. || i == 5.) {
		float d = abs(x-5.) + abs(y-5.5);
		bool gap = i == 2. && x >= 5. && abs(y-5.5) <= 2.5;
		return float(!gap && d <= 8.5 && (sides || y < 2. || y >= 10. || d >= 7.5));
	}
	if (i == 3.) { return float(y < 2. || abs(x-5.) <= 1.); }
	if (i == 4.) {
		return float(x < 2. || (x <= 8. && (y < 2. || y == 5. || y == 6.))
			|| (x >= 9. && y >= 1. && y <= 5.));
	}
	if (i == 7.) {
		return float(x < 2. || abs(x - floor(abs(y-5.5)*1.35) - 2.) <= 1.);
	}
	return float(sides || abs(x - floor(9. - .76 * y)) <= 1.);
}

void fragment() {
	vec2 grid = UV * vec2(131.,19.) - vec2(4.,5.);
	float tick = floor(TIME * 19.);
	float band = hash(vec2(floor(grid.y),tick));
	grid.x += round((band - .5) * 7. * glitch);
	vec2 q = floor(grid);
	float seed = hash(q);
	float code = hash(q + floor(TIME * (.4 + seed) + seed * 12. + glitch * tick));
	float solid = word(q);
	float edge = max(max(word(q - vec2(1,0)), word(q + vec2(1,0))),
		max(word(q - vec2(0,1)),word(q + vec2(0,1))));
	float count = float(textureSize(atlas,0).x) / 20.;
	vec2 at = vec2((floor((.23 + code * .76) * count) + fract(grid.x)) / count, fract(grid.y));
	vec2 d = vec2(.062 / count, .046);
	float ink = texture(atlas, at).r + .65 * (texture(atlas, at+d).r + texture(atlas, at-d).r
		+ texture(atlas,at + vec2(d.x,-d.y)).r + texture(atlas,at - vec2(d.x,-d.y)).r);
	ink = smoothstep(.035,1.13,ink);
	float shine = 1. - smoothstep(0.,5.,abs(q.x - mod(TIME * 27.,162.) + 12.));
	float sparks = edge * step(.74 - glitch * .42, code);
	float alpha = solid * (.104 + .11 * shine) + ink * max(solid, sparks * .66);
	vec3 dye = mix(vec3(1.,.255,.16), vec3(1.,.94,.83),solid * step(seed,.94 - glitch * .12));
	COLOR = vec4(dye,clamp(alpha,0.,1.)) * COLOR;
}
