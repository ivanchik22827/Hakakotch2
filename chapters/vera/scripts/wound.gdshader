shader_type canvas_item;
uniform sampler2D glyph_atlas : repeat_disable, filter_linear;
uniform float injury;
uniform float hit;
uniform vec2 bearing = vec2(0.0);

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(41.73,289.1))) * 4375.43);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float power = min(1.0, injury + hit);
	float tick = floor(TIME * 8.0);
	vec2 grid = UV / (SCREEN_PIXEL_SIZE * max(1.0, 0.0012 / SCREEN_PIXEL_SIZE.y) * vec2(9.0, 14.0));
	float row = hash(vec2(floor(grid.y), tick));
	grid.x += floor((row - 0.5) * (1.0 + hit * 9.0));
	vec2 cell = floor(grid);
	float noise = hash(cell);
	float side = smoothstep(0.83, 0.995, dot(normalize(q + 0.0001), bearing)) * hit;
	float rim = max(abs(q.x), abs(q.y));
	float edge = smoothstep(0.88 - power * 0.22 - side * 0.19, 1.06, rim + 0.075 * (noise - 0.5));
	float count = float(textureSize(glyph_atlas, 0).x) / 20.0;
	float index = floor(hash(cell + tick * 0.03) * count);
	float glyph = texture(glyph_atlas, vec2((index + fract(grid.x)) / count, fract(grid.y))).r;
	float stitch = step(0.80, row) * step(0.38, noise);
	float tear = step(0.94, hash(vec2(floor(grid.y * 6.0), tick))) * (0.38 + hit);
	float pulse = 0.94 + 0.06 * sin(TIME * 5.0);
	vec3 ink = mix(vec3(0.065,0.008,0.015),vec3(0.54,0.036,0.049),edge * pulse);
	ink += vec3(0.92,0.48,0.32) * (glyph * (0.45 + stitch + side) + tear * 0.65);
	float alpha = edge * (power * (0.74 + glyph + stitch * 0.45 + tear) + side);
	COLOR = vec4(ink, min(alpha, 0.94));
}
