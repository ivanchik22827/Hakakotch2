shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D glyph_atlas : filter_linear, repeat_disable;
uniform float glitch = 0.0;
uniform float dissolve = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 123.), vec2(127.1, 311.7))) * 4375.23);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = floor(TIME * 18.);
	float row = hash(vec2(floor(uv.y * 158.), t));
	float split = glitch * smoothstep(.7,1.,row);
	uv.x += split * .085 * sin(row * 210.);
	vec3 col = texture(screen, uv).rgb;
	if (split > .001) {
		col.r = texture(screen, uv + vec2(.021 * split, 0.)).r;
		col.b = texture(screen, uv - vec2(.012 * split, 0.)).b;
	}
	if (dissolve > .0) {
		vec2 pixel = vec2(4., 6.) * max(1., .00075 / SCREEN_PIXEL_SIZE.x) * SCREEN_PIXEL_SIZE;
		vec2 grid = uv / pixel;
		float seed = hash(floor(grid) + t);
		float sweep = smoothstep(.0, .42, dissolve * 1.5 - .27 * uv.x - row * .12);
		float n = float(textureSize(glyph_atlas, 0).x) / 20.;
		float index = floor(seed * n);
		float letter = texture(glyph_atlas, vec2((index + fract(grid.x)) / n, fract(grid.y))).r;
		vec3 cell = texture(screen, (floor(grid) + .5) * pixel).rgb;
		vec3 ascii = (cell * 1.9 + vec3(.38, .08, .045) * seed) * letter;
		col = mix(col, ascii, sweep) * (1. - smoothstep(.42, 1., dissolve));
	}
	COLOR = vec4(col * (.976 + .024 * sin(FRAGCOORD.y * 2.4)), 1.);
}
