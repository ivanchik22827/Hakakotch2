shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Копия chapters/euphrosyne/shaders/nit_wall.gdshader для барьеров главы Веры
// (оригинал не трогать — конфликты).
// Граница симуляции «НИТЬ»: городская дымка, плотная у земли и
// растворяющаяся вверх. Издалека почти не мерцает; глифы проявляются вблизи.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D glyph_atlas : repeat_disable, filter_linear;
uniform vec3 tint = vec3(0.55, 0.95, 1.0);
uniform float night = 0.0;
uniform float alpha_mul = 0.62;
uniform vec2 tiling = vec2(8.57, 2.36);
uniform float scroll_speed = 0.02;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 4375.23);
}

float letter(vec2 cell, vec2 local, float weight, float tick) {
	ivec2 sz = textureSize(glyph_atlas, 0);
	if (sz.x <= 16) {
		return 0.0;
	}
	float count = float(sz.x) / 20.0;
	float index = floor(clamp(weight + 0.10 * (hash(cell + tick) - 0.5), 0.0, 0.999) * count);
	return texture(glyph_atlas, vec2((index + clamp(local.x, 0.025, 0.975)) / count,
		clamp(local.y, 0.016, 0.984))).r;
}

void fragment() {
	float v = UV.y; // 0 — верх (16.5 м), 1 — низ (земля)
	vec2 world_uv = UV * tiling;
	float dist = length(VERTEX);

	// Разделяем далёкий спокойный план и ближний план / финал.
	float near_mask = 1.0 - smoothstep(5.0, 18.0, dist);
	float finale_boost = clamp((alpha_mul - 0.62) / 0.45, 0.0, 1.0);
	float close_fx = clamp(near_mask + finale_boost, 0.0, 1.0);
	float ascii_vis = clamp(0.05 + near_mask * 0.70 + finale_boost * 0.85, 0.0, 1.0);

	// Плавное (не пиксельно-мерцающее) искажение за стеной; резкие разрывы и RGB-сдвиг — только вблизи.
	vec2 suv = SCREEN_UV;
	float band = floor(suv.y * 40.0);
	float band_rng = hash(vec2(band, floor(TIME * 6.0)));
	float tear = step(0.80 - 0.20 * finale_boost, band_rng) * close_fx;

	vec2 gentle_warp = vec2(
		sin(world_uv.y * 5.0 + TIME * 0.45) * 0.018,
		cos(world_uv.x * 4.5 + TIME * 0.35) * 0.014
	);
	vec2 near_warp = vec2((band_rng - 0.5) * 0.06 * tear, 0.0);
	vec2 duv = clamp(suv + gentle_warp + near_warp, vec2(0.01), vec2(0.99));

	float chroma = 0.001 + 0.014 * close_fx;
	vec3 behind;
	if (close_fx > 0.02) {
		behind.r = textureLod(screen_tex, clamp(duv + vec2(chroma, 0.0), vec2(0.01), vec2(0.99)), 5.0).r;
		behind.g = textureLod(screen_tex, duv, 5.0).g;
		behind.b = textureLod(screen_tex, clamp(duv - vec2(chroma, 0.0), vec2(0.01), vec2(0.99)), 5.0).b;
	} else {
		behind = textureLod(screen_tex, duv, 5.2).rgb;
	}

	// Берём цвет неба сверху для мягкой утренней дымки.
	vec3 sky_sample = textureLod(screen_tex, vec2(clamp(suv.x, 0.08, 0.92), clamp(suv.y * 0.30 + 0.04, 0.04, 0.28)), 6.0).rgb;
	vec3 mist = mix(vec3(0.154, 0.082, 0.075), vec3(0.032, 0.044, 0.095), night);
	vec3 hazy_bg = mix(mist, min(sky_sample, mist * 1.8), 0.23);
	hazy_bg = mix(hazy_bg, min(behind, mist * 1.9), 0.24);

	// Мелкие белорусские глифы — почти неподвижны издалека, оживают вблизи.
	vec2 grid = world_uv * vec2(44.0, 29.0);
	vec2 cell = floor(grid);
	vec2 local = fract(grid);

	vec2 rain_grid = grid * 0.85;
	float col = floor(rain_grid.x);
	float col_seed = hash(vec2(col, 19.0));
	rain_grid.y -= TIME * (0.28 + 0.55 * close_fx + col_seed * (0.45 + 0.9 * close_fx));
	float trail = pow(fract(rain_grid.y / 18.0 + col_seed * 13.0), 4.2);
	float dust = letter(floor(rain_grid), fract(rain_grid), 0.36 + 0.44 * col_seed, floor(TIME * 2.5) * step(0.15, close_fx));

	// Спокойный орнамент.
	vec2 weave = vec2(world_uv.x + world_uv.y * 0.7, world_uv.x - world_uv.y * 0.7) * 3.8;
	weave += vec2(TIME * 0.03, -TIME * 0.02);
	vec2 thread = abs(fract(weave) - 0.5);
	float stitch = exp(-12.0 * min(thread.x, thread.y));

	float sync_wave = exp(-pow((fract(v * 1.2 - TIME * 0.04) - 0.5) * 14.0, 2.0)) * (0.25 + 0.75 * close_fx);
	float tick = floor(TIME * 4.5) * smoothstep(0.25, 0.8, close_fx * (sync_wave + tear));

	float subject = clamp(stitch * 0.60 + sync_wave * 0.30 + tear * 0.30, 0.0, 1.0);
	float ink = letter(cell, local, subject, tick);

	vec3 linen = mix(vec3(0.73,0.46,0.31),vec3(0.42,0.53,0.79),night);
	vec3 sage = mix(mist, linen, 0.32 + 0.12 * close_fx);
	vec3 madder = vec3(0.72, 0.36, 0.34);

	// Плавный вертикальный градиент плотности: внизу максимально плотно, к верху мягко редеет до нуля.
	float height_density = pow(smoothstep(0.0, 0.92, v), 1.35);

	vec3 col_out = hazy_bg;
	col_out = mix(col_out, col_out * vec3(0.86, 0.91, 0.89), close_fx * 0.35 * height_density);
	vec3 glyph_tint = mix(sage, mix(linen, madder, 0.30 * finale_boost), clamp(subject * 0.65, 0.0, 1.0));
	float glyph_signal = max(ink * (0.40 + 0.60 * subject), dust * trail * 0.45);
	col_out = mix(col_out, glyph_tint, clamp(glyph_signal * ascii_vis * 0.65 * (0.35 + 0.65 * height_density), 0.0, 0.72));
	col_out += linen * sync_wave * ink * (0.04 + 0.18 * close_fx) * height_density;

	// Внизу у земли и забора (v > 0.68) почти 100% укрытие обрыва, вверх плавно редеет до полного растворения.
	float ground_seal = smoothstep(0.45, 0.82, v);
	float final_alpha = clamp(mix(height_density * 0.94, 1.0, ground_seal), 0.0, 1.0);

	ALBEDO = col_out;
	ALPHA = final_alpha * mix(0.13, 0.84, near_mask);
}
