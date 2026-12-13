shader_type canvas_item;
render_mode unshaded;

uniform sampler2D glyph_atlas : filter_linear, repeat_disable;
uniform float glitch = 0.0;
// The credits gather the word out of loose letters, and let rows above `edge` fall apart (in UV).
uniform float gather = 1.0;
uniform float edge_at = -1.0;
uniform float edge_depth = 0.5;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031, .1030, .0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// ОНА on a 63 × 16 character grid. The counter of each letter stays clear.
float word(vec2 cell) {
	float y = abs(cell.y - 7.5);
	if (y > 7.5) { return 0.; }
	float x = abs(cell.x - 8.5);
	bool outer = x <= 8.5 && x + y <= 13.;
	bool inner = x <= 4.5 && y <= 5.5 && x + y <= 9.;
	if (outer && !inner) { return 1.; }
	x = abs(cell.x - 30.);
	if (x <= 8. && (x >= 5. || y <= .5)) { return 1.; }
	x = abs(cell.x - 52.);
	float leg = floor(cell.y * .54 + .25);
	if (x <= leg + 2. && (x >= leg - 1. || abs(cell.y - 9.5) < 1.)) { return 1.; }
	return 0.;
}

void fragment() {
	vec2 grid = UV * vec2(71., 20.) - vec2(4., 2.);
	float tick = floor(TIME * 19.);
	float band = hash(vec2(floor(grid.y), tick));
	grid.x += step(.6, band) * round((band - .8) * 18. * glitch);
	vec2 cell = floor(grid);
	float seed = hash(cell);
	float body = word(cell);
	float edge = max(word(cell + vec2(1,0)), word(cell - vec2(1,0)));
	edge = max(edge, max(word(cell + vec2(0,1)), word(cell - vec2(0,1))));
	float refresh = floor(TIME * (.48 + seed * 1.2) + seed * 12. + glitch * tick);
	float code = hash(cell + refresh);
	float echo = word(cell - vec2(2.,0.)) * step(.74,code);
	float scan = 1. - smoothstep(0., 4., abs(cell.x - mod(TIME * 17., 92.) + 12.));
	float n = float(textureSize(glyph_atlas, 0).x) / 20.;
	float index = floor((.20 + .79 * code) * n);
	vec2 local = clamp(fract(grid), vec2(.03), vec2(.97));
	vec2 uv = vec2((index + local.x) / n, local.y);
	// A small footprint preserves the ink of narrow strokes at 720p.
	vec2 d = vec2(.056 / n, .037);
	float ink = texture(glyph_atlas, uv).r;
	ink += .6 * (texture(glyph_atlas, uv + d).r + texture(glyph_atlas, uv - d).r);
	ink += .6 * (texture(glyph_atlas, uv + vec2(d.x,-d.y)).r + texture(glyph_atlas, uv - vec2(d.x,-d.y)).r);
	ink = smoothstep(.06, 1.33, ink);
	vec3 cream = vec3(1.,.945,.83);
	vec3 red = vec3(1.,.26,.17);
	vec3 dye = mix(cream,red,step(.943 - .18 * glitch,seed));
	float coverage = body * (.91 + seed * .09 + scan * .24);
	float noise = max(echo * .65, edge * step(.71 - .45 * glitch,code) * (.44 + .55 * glitch));
	float alpha = body * (.075 + .09 * scan) + ink * max(coverage,noise);
	vec3 tint = mix(red,dye,body);
	float whole = gather * smoothstep(edge_at - edge_depth, edge_at, UV.y);
	float order = hash(cell + 47.);
	if (order > whole) {
		alpha *= whole * .9 * step(.3, hash(cell + 11. + floor(TIME * 14.)));
		tint = mix(tint, red, step(.6, order));
	}
	COLOR = vec4(tint, clamp(alpha,0.,1.));
}
