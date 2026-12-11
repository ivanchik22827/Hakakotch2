shader_type canvas_item;
render_mode unshaded;

uniform sampler2D glyph_atlas : repeat_disable, filter_linear;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 drift = vec2(sin(TIME * 0.65), cos(TIME * 0.42)) * 0.10;
	float fog = exp(-2.6 * length(uv - drift - vec2(-0.19, 0.08)));
	float fold = uv.y + 0.21 * sin(uv.x * 2.3 + TIME * 0.27) - drift.y;
	float reflected = exp(-7.0 * abs(fold)) * exp(-1.8 * length(uv + drift));

	// Faint drifting glyph columns from the NITI stream in the background mist.
	float glyph_trace = 0.0;
	ivec2 atlas_sz = textureSize(glyph_atlas, 0);
	if (atlas_sz.x > 16) {
		vec2 vp = 1.0 / SCREEN_PIXEL_SIZE;
		vec2 cell_px = vec2(10.0, 15.0);
		vec2 grid = (UV * vp) / cell_px;
		float col = floor(grid.x);
		float seed = hash(vec2(col, 13.0));
		grid.y -= TIME * (0.9 + seed * 1.4);
		vec2 cell = floor(grid);
		vec2 local = fract(grid);
		float stream = pow(fract(grid.y / 28.0 + seed * 17.0), 5.0);
		float count = float(atlas_sz.x) / 20.0;
		float idx = floor(hash(cell + vec2(3.0, 7.0)) * count);
		float g = texture(glyph_atlas, vec2((idx + clamp(local.x, 0.04, 0.96)) / count, clamp(local.y, 0.03, 0.97))).r;
		glyph_trace = g * stream * (0.035 + 0.035 * fog);
	}

	vec3 col = vec3(0.018, 0.045, 0.055) + fog * vec3(0.046, 0.13, 0.14)
		+ reflected * vec3(0.065, 0.045, 0.075) + vec3(0.35, 0.72, 0.68) * glyph_trace;
	COLOR = vec4(col, 0.93);
}
