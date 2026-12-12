shader_type canvas_item;
render_mode unshaded;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform float glitch = 0.;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// П А У З А, 14 rows of Belarusian glyphs.
float word(vec2 q) {
	float y = q.y;
	if (y < 0. || y > 13.) { return 0.; }
	float i = floor(q.x / 17.);
	float x = mod(q.x,17.);
	if (x > 13. || i < 0. || i > 4.) { return 0.; }
	if (i == 0.) { return float(y < 2. || x <= 2. || x >= 11.); }
	if (i == 2.) {
		float slope = floor(y * .65);
		return float(abs(x - 12. + slope) <= 1. || (y <= 8. && abs(x - slope - 1.) <= 1.)
			|| (y >= 12. && x >= 1. && x <= 4.));
	}
	if (i == 3.) {
		float corner = min(y,13. - y);
		float end = min(3.,min(corner,abs(y - 6.5)));
		return float((corner < 2. && x >= 2. && x <= 10.) || (x <= 2. && corner == 2.)
			|| (abs(y - 6.5) <= .5 && x >= 5. && x <= 10.)
			|| (corner > 0. && abs(x - 9. - floor(end)) <= 1.));
	}
	float leg = floor(y * .42);
	float a = abs(x - 6.5);
	return float(a <= leg + 1.5 && (a >= leg - .5 || (y >= 8. && y <= 9.)));
}

void fragment() {
	vec2 grid = UV * vec2(90.,18.) - vec2(4.,2.);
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
	float shine = 1. - smoothstep(0.,5.,abs(q.x - mod(TIME * 21.,136.) + 12.));
	float sparks = edge * step(.74 - glitch * .42, code);
	float alpha = solid * (.104 + .11 * shine) + ink * max(solid, sparks * .66);
	vec3 dye = mix(vec3(1.,.255,.16), vec3(1.,.94,.83),solid * step(seed,.94 - glitch * .12));
	COLOR = vec4(dye,clamp(alpha,0.,1.)) * COLOR;
}
