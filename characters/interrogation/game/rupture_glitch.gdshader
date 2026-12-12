shader_type canvas_item;
render_mode unshaded;

// Многослойный чистый белорусский ASCII-глитч (мягкая палитра memory_ascii: сосна, марена, лён, василёк).
// Без жёстких чёрных дыр и выжженного HDR: полупрозрачный слой мира -> плетёнка -> тонкие разрывы -> кульминация.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D glyph_atlas : repeat_disable, filter_linear;
uniform bool motif = false;
uniform float shock = 0.0;
uniform float recoil_wave = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float rupture : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float break_lvl : hint_range(0.0, 1.0) = 0.0;

const float TAU_PI = 6.2831853;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 4375.23);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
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

float sample_luma_edge(vec2 uv, vec2 step_uv) {
	vec2 cuv = clamp(uv, vec2(0.002), vec2(0.998));
	vec3 weights = vec3(0.299, 0.587, 0.114);
	float v = dot(texture(screen_tex, cuv).rgb, weights);
	float vx = dot(texture(screen_tex, clamp(cuv + vec2(step_uv.x, 0.0), vec2(0.002), vec2(0.998))).rgb, weights);
	float vy = dot(texture(screen_tex, clamp(cuv + vec2(0.0, step_uv.y), vec2(0.002), vec2(0.998))).rgb, weights);
	float edge = length(vec2(v - vx, v - vy));
	return clamp(pow(v, 0.80) * 0.62 + edge * 1.9, 0.0, 1.0);
}

// Один ярус трубчатых резных лепестков василька.
vec2 cornflower_tier(float r, float ang, float bloom, float count, float teeth_freq) {
	float step_a = TAU_PI / count;
	float sector = mod(ang + step_a * 0.5, step_a) - step_a * 0.5;
	float r_norm = clamp((r - bloom * 0.14) / max(bloom * 0.86, 0.001), 0.0, 1.25);
	float half_w = step_a * mix(0.11, 0.42, pow(clamp(r_norm, 0.0, 1.0), 0.72));
	float u_ang = clamp(sector / max(half_w, 0.0001), -1.4, 1.4);

	float side_dist = abs(sector) - half_w;
	float side_fill = smoothstep(0.018, -0.012, side_dist);
	float side_rim = exp(-abs(side_dist) * 145.0) * step(bloom * 0.15, r) * step(r, bloom * 1.04);

	float teeth = 0.082 * pow(0.5 + 0.5 * cos(u_ang * teeth_freq * 3.14159), 0.68);
	float tip_r = bloom * (0.86 - 0.14 * u_ang * u_ang) + bloom * teeth;
	float body_fill = side_fill * smoothstep(bloom * 0.13, bloom * 0.17, r) * smoothstep(tip_r + 0.012, tip_r - 0.008, r);
	float tip_rim = side_fill * exp(-abs(r - tip_r) * 120.0);

	float veins = body_fill * (0.35 + 0.65 * pow(0.5 + 0.5 * cos(u_ang * teeth_freq * 3.14159), 6.0));
	float ribs = body_fill * exp(-abs(fract(u_ang * 2.5) - 0.5) * 10.0) * 0.70;
	float rim = clamp(side_rim + tip_rim, 0.0, 1.0);
	return vec2(clamp(body_fill * 0.56 + veins * 0.52 + ribs * 0.40, 0.0, 1.0), rim);
}

// Детализированный василёк: лепестки, кайма, чашечка и тычинки.
vec4 cornflower_motif(vec2 p, float bloom, float spin, float t) {
	float r = length(p);
	if (bloom <= 0.01 || r > bloom * 1.15) {
		return vec4(0.0);
	}
	float ang = atan(p.y, p.x) + spin;
	float step_a = TAU_PI / 9.0;

	vec2 tier_outer = cornflower_tier(r, ang, bloom, 9.0, 5.0);
	vec2 tier_inner = cornflower_tier(r, ang + step_a * 0.5, bloom * 0.72, 9.0, 4.0);
	float petals = clamp(max(tier_outer.x, tier_inner.x * 1.05), 0.0, 1.0);
	float edges = clamp(max(tier_outer.y, tier_inner.y) + tier_inner.x * 0.30, 0.0, 1.0);

	float bract_band = smoothstep(bloom * 0.14, bloom * 0.18, r) * smoothstep(bloom * 0.33, bloom * 0.25, r);
	float scale_p = sin(ang * 18.0 + r * 95.0 / max(bloom, 0.1)) * sin(ang * 18.0 - r * 95.0 / max(bloom, 0.1));
	float bracts = bract_band * smoothstep(-0.15, 0.45, scale_p);

	float disc_band = smoothstep(bloom * 0.25, bloom * 0.18, r) * smoothstep(bloom * 0.05, bloom * 0.11, r);
	float stamen_rays = pow(0.5 + 0.5 * cos(ang * 27.0 + sin(r * 40.0 + t * 1.4) * 0.6), 4.0);
	float pollen_dots = pow(max(0.0, sin(r * 130.0 / max(bloom, 0.12)) * cos(ang * 27.0 + r * 35.0)), 6.0);
	float stamens = disc_band * clamp(stamen_rays * 0.60 + pollen_dots * 1.05, 0.0, 1.0);

	return vec4(petals, edges, bracts, stamens);
}

// Детализированный открывающийся глаз с острыми уголками, ресницами, сосудами и волокнистой радужкой.
vec4 eye_motif(vec2 p, float open_amt, vec2 gaze, float t) {
	if (open_amt <= 0.02) {
		return vec4(0.0);
	}
	float corner = smoothstep(-0.30, -0.45, p.x) * 0.010;
	float x = p.x / 0.45;
	float arch = max(0.0, 1.0 - x * x);
	float open_k = clamp(open_amt, 0.0, 1.15);
	float up_span = 0.28 * pow(arch, 0.85) * open_k + corner * smoothstep(0.98, 0.72, abs(x));
	float lo_span = 0.24 * pow(arch, 0.92) * open_k - corner * 0.3 * smoothstep(0.98, 0.72, abs(x));
	if (arch <= 0.002) {
		return vec4(0.0);
	}

	float d_up = p.y - up_span;
	float d_lo = -p.y - lo_span;
	float d_lid = max(d_up, d_lo);
	float horiz_mask = smoothstep(1.02, 0.86, abs(x));

	float lid_rim = (exp(-abs(d_up) * 130.0) + exp(-abs(d_lo) * 135.0)) * horiz_mask;
	float upper_fold = exp(-abs(p.y - (up_span + 0.036 * open_k + 0.008)) * 95.0) * smoothstep(0.88, 0.45, abs(x)) * 0.55;

	float lash_bend = p.x - sign(p.x) * max(0.0, p.y - up_span) * 0.55;
	float lash_u_pat = pow(0.5 + 0.5 * cos(lash_bend * 165.0), 8.0);
	float lash_u_len = (0.032 + 0.042 * pow(arch, 0.7)) * clamp(open_amt, 0.25, 1.0);
	float lashes_up = lash_u_pat * step(up_span - 0.003, p.y) * smoothstep(up_span + lash_u_len, up_span + 0.008, p.y) * smoothstep(0.90, 0.60, abs(x));

	float lash_l_pat = pow(0.5 + 0.5 * cos((p.x - sign(p.x) * max(0.0, -p.y - lo_span) * 0.35) * 135.0), 8.0);
	float lash_l_len = (0.018 + 0.020 * arch) * clamp(open_amt, 0.25, 1.0);
	float lashes_lo = lash_l_pat * step(lo_span - 0.002, -p.y) * smoothstep(lo_span + lash_l_len, lo_span + 0.005, -p.y) * smoothstep(0.84, 0.55, abs(x)) * 0.65;

	float lids_lashes = clamp(lid_rim * 1.05 + upper_fold + lashes_up * 0.85 + lashes_lo, 0.0, 1.0);

	float inside = smoothstep(0.006, -0.008, d_lid) * step(abs(x), 0.995);
	float lid_shadow = smoothstep(0.0, -0.045, d_up);
	vec2 ip = p - gaze * 0.035;
	float r = length(ip);
	float ang = atan(ip.y, ip.x);

	float n_vein = noise(p * 20.0 + vec2(t * 0.15, -t * 0.10));
	float v_branch1 = exp(-abs(sin(p.y * 62.0 + n_vein * 4.5 + p.x * 18.0)) * 11.0);
	float v_branch2 = exp(-abs(sin(p.y * 92.0 - n_vein * 5.2 - p.x * 26.0)) * 13.0);
	float corner_v = smoothstep(0.14, 0.34, abs(p.x)) * smoothstep(0.135, 0.18, r);
	float sclera_veins = inside * corner_v * clamp(v_branch1 * 0.65 + v_branch2 * 0.50, 0.0, 1.0);

	float iris_mask = inside * smoothstep(0.145, 0.135, r) * smoothstep(0.036, 0.045, r);
	float limbus = inside * exp(-abs(r - 0.138) * 115.0);
	float collarette_r = 0.080 + 0.010 * cos(ang * 14.0 + n_vein * 2.5);
	float collarette = iris_mask * exp(-abs(r - collarette_r) * 125.0);

	float n_iris = noise(vec2(ang * 5.0, r * 35.0));
	float fibers_fine = 0.5 + 0.5 * cos(ang * 64.0 + n_iris * 4.5 + r * 28.0);
	float fibers_mid = pow(0.5 + 0.5 * cos(ang * 24.0 - r * 36.0 + t * 2.2), 3.0);
	float crypts = smoothstep(0.35, 0.78, sin(ang * 18.0 + r * 52.0) * sin(ang * 18.0 - r * 52.0)) * smoothstep(0.135, 0.075, r);
	float furrows = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(r * 145.0), 4.0) * smoothstep(0.085, 0.132, r);
	float iris_detail = iris_mask * (fibers_fine * 0.45 + fibers_mid * 0.55 + crypts * 0.55) * furrows + limbus * 0.85 + collarette * 0.95;

	float pupil_core = inside * smoothstep(0.044, 0.036, r);
	float pupil_rim = inside * exp(-abs(r - 0.041) * 125.0);
	float glint1 = inside * smoothstep(0.018, 0.004, length(ip - vec2(-0.020, 0.021)));
	float glint2 = inside * smoothstep(0.009, 0.002, length(ip - vec2(0.017, -0.015))) * 0.7;
	float pupil_and_glint = clamp(pupil_core - glint1 - glint2, 0.0, 1.0);
	float spec_highlight = clamp(glint1 + glint2 + pupil_rim * 0.40, 0.0, 1.0);

	return vec4(lids_lashes, clamp(inside * (0.20 + 0.12 * lid_shadow) + sclera_veins * 0.85, 0.0, 1.0), clamp(iris_detail * (0.65 + 0.35 * lid_shadow), 0.0, 1.0), pupil_and_glint - spec_highlight);
}

// Чистый геометричный белорусский орнамент (ромбы, восьмирог, ручниковые полосы).
float belarus_ornament(vec2 p, float t, float aspect) {
	vec2 dp = vec2(p.x + p.y, p.x - p.y) * (4.6 + 0.9 * sin(t * 0.65)) + vec2(t * 0.16, -t * 0.12);
	vec2 tc = abs(fract(dp) - 0.5);
	float rhomb = exp(-abs(max(tc.x, tc.y) - 0.37) * 30.0) + exp(-abs(max(tc.x, tc.y) - 0.19) * 34.0) * 0.75;
	float star = exp(-min(tc.x, tc.y) * 32.0) * step(max(tc.x, tc.y), 0.28);
	float lattice = rhomb * 0.65 + star * 0.72;

	float sa = t * 0.22;
	mat2 rot_s = mat2(vec2(cos(sa), -sin(sa)), vec2(sin(sa), cos(sa)));
	vec2 sp = rot_s * p;
	float sq1 = max(abs(sp.x), abs(sp.y));
	float sq2 = max(abs(sp.x + sp.y), abs(sp.x - sp.y)) * 0.7071;
	float sr = mix(0.38, 0.60, 0.5 + 0.5 * sin(t * 0.95));
	float vashmirog = exp(-abs(min(sq1, sq2) - sr) * 40.0) + exp(-abs(min(sq1, sq2) - sr * 0.58) * 44.0) * 0.72;

	float border = smoothstep(aspect * 0.32, aspect * 0.43, abs(p.x));
	vec2 bp = vec2(abs(p.x) * 9.5, p.y * 7.5 - t * 0.90);
	vec2 bc = abs(fract(bp) - 0.5);
	float zig = exp(-abs(bc.x + bc.y - 0.48) * 26.0) + exp(-abs(bc.x - bc.y) * 26.0) * 0.65;
	float band_edge = exp(-abs(abs(p.x) - aspect * 0.37) * 44.0);
	float rushnik = border * (zig * 0.85 + band_edge * 0.75);

	return clamp(lattice * 0.68 + vashmirog * 0.85 + rushnik * 0.90, 0.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float stress = motif ? 0.0 : smoothstep(0.52,0.94,intensity);
	uv.x += shock * (0.045 + 0.14 * (hash(vec2(floor(uv.y*27.0), 9.0)) - 0.5));
	uv.y += shock * 0.022;
	vec2 vibration = vec2(sin(TIME*83.0)+sin(TIME*37.0), cos(TIME*61.0));
	uv += vibration * vec2(0.006,0.009) * stress;
	uv = clamp(uv, vec2(0.001), vec2(0.999));
	vec2 viewport = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = viewport.x / viewport.y;
	vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
	float r = length(p);
	float t = TIME;
	float wave = 1.0 - recoil_wave;
	float rim = exp(-abs(r - wave) * 31.0) * recoil_wave;
	uv -= (uv - 0.5) * rim * 0.32;

	float active = clamp(max(intensity, rupture), 0.0, 1.0);
	float mania = clamp(max(break_lvl, rupture), 0.0, 1.0);
	float stage_on = step(0.01, active + pulse);

	// === СЛОЙ 1: Мягкие слоистые волны сдвига (тонкие полосы + полупрозрачные вуали) ===
	float wide_y = uv.y * 16.0;
	float wide_row = floor(wide_y);
	float wide_feather = sin(clamp(fract(wide_y), 0.0, 1.0) * 3.14159);
	float wide_rng = hash(vec2(wide_row, floor(t * (3.2 + 5.0 * rupture))));
	float wide_seg = smoothstep(0.32, 0.68, noise(vec2(uv.x * 2.5 + wide_rng * 4.0, wide_row * 0.6)));
	float veil_band = step(0.91 - 0.14 * active - 0.12 * mania - 0.12 * pulse, wide_rng) * wide_feather * wide_seg * stage_on;

	// Тонкие «хирургические» линии разрыва строки сверху/поверх вуали.
	float thin_y = floor(uv.y * mix(46.0, 74.0, rupture));
	float thin_rng = hash(vec2(thin_y, floor(t * (9.0 + 14.0 * rupture + 11.0 * pulse))));
	float thin_seg = step(0.36, noise(vec2(uv.x * 4.2 - thin_rng * 6.0, thin_y * 0.5)));
	float thin_tear = step(0.955 - 0.075 * active - 0.065 * mania - 0.095 * pulse, thin_rng) * thin_seg * stage_on;

	float shock_r = (1.0 - pulse) * 0.90;
	float shock_ring = pulse * exp(-abs(r - shock_r) * 26.0);

	// Аккуратное преломление сцены (без резких рваных блоков).
	vec2 tear_uv = uv;
	tear_uv.x = fract(tear_uv.x + (thin_rng - 0.5) * 0.065 * thin_tear + (wide_rng - 0.5) * 0.022 * veil_band);
	tear_uv.y = clamp(tear_uv.y + (wide_rng - 0.5) * 0.012 * (veil_band + rupture * 0.5), 0.002, 0.998);

	float cell_cols = mix(290.0, 175.0, clamp(veil_band * 0.5 + thin_tear * 0.65, 0.0, 1.0));
	float width = max(3.2, viewport.x / cell_cols);
	vec2 step_uv = vec2(width, width * 1.55) / viewport;
	vec2 grid = tear_uv / step_uv;
	vec2 cell = floor(grid);
	vec2 local = fract(grid);
	vec2 suv = clamp((cell + 0.5) * step_uv, vec2(0.002), vec2(0.998));

	float chroma = (0.0018 * active + 0.009 * pulse + 0.012 * rupture) * (0.25 + 0.75 * max(veil_band, max(thin_tear, shock_ring)));
	vec3 scene_col;
	scene_col.r = texture(screen_tex, clamp(tear_uv + vec2(chroma, 0.0), vec2(0.002), vec2(0.998))).r;
	scene_col.g = texture(screen_tex, tear_uv).g;
	scene_col.b = texture(screen_tex, clamp(tear_uv - vec2(chroma, 0.0), vec2(0.002), vec2(0.998))).b;

	// Деликатный контур фигур с мягкой маской окна.
	vec3 raw_rgb = texture(screen_tex, suv).rgb;
	vec3 right_rgb = texture(screen_tex, clamp(suv + vec2(step_uv.x * 1.7, 0.0), vec2(0.002), vec2(0.998))).rgb;
	vec3 down_rgb = texture(screen_tex, clamp(suv + vec2(0.0, step_uv.y * 1.7), vec2(0.002), vec2(0.998))).rgb;
	float fig_edge = length(raw_rgb - right_rgb) + length(raw_rgb - down_rgb);
	float pocket_noise = noise(uv * vec2(3.4, 2.2) + vec2(floor(t * 1.8) * 0.31, -floor(t * 1.4) * 0.19));
	float pocket_gate = smoothstep(0.55 - 0.32 * rupture, 0.82 - 0.30 * rupture, pocket_noise);
	float edge_mask = smoothstep(0.22, 0.50, fig_edge) * mix(pocket_gate, 1.0, rupture);

	// === СЛОЙ 2: Плетёнка и эхо-следы (мягкая палитра memory_ascii) ===
	vec2 arc = vec2(cos(t * 1.2), sin(t * 0.9) * 0.55);
	float span = 0.014 + 0.030 * mania + 0.020 * pulse;
	float e0 = sample_luma_edge(suv, step_uv);
	float e1 = sample_luma_edge(suv - arc * span * 0.5, step_uv);
	float e2 = sample_luma_edge(suv - arc * span * 1.0, step_uv);
	float subject = max(e0, max(e1 * 0.78, e2 * 0.62));

	vec2 drift_grid = grid * 0.62;
	float col_seed = hash(vec2(floor(drift_grid.x), 19.0));
	drift_grid.y -= t * (1.8 + col_seed * 3.8);
	float trail = pow(fract(drift_grid.y / 24.0 + col_seed * 13.0), 4.0);
	float dust = letter(floor(drift_grid), fract(drift_grid), 0.38 + 0.36 * col_seed, 0.0);

	vec2 weave = vec2(uv.x + uv.y * 0.7, uv.x - uv.y * 0.7) * 7.0 + vec2(t * 0.13, -t * 0.09);
	vec2 thread = abs(fract(weave) - 0.5);
	float stitch = exp(-12.0 * min(thread.x, thread.y));
	float underprint = letter(cell, local, 0.37 + stitch * 0.28, 0.0);

	float orn_prog = clamp(smoothstep(0.45, 0.95, mania) * 0.35 + smoothstep(0.06, 0.80, rupture) * 0.85, 0.0, 1.0);

	float ornament = belarus_ornament(p, t, aspect) * orn_prog;

	float tick = floor(t * (8.5 + 14.0 * rupture + 10.0 * pulse));
	float portrait = motif ? 0.0 : smoothstep(0.61, 0.79, rupture);
	float lightness = smoothstep(0.045, 0.42, dot(raw_rgb, vec3(0.299,0.587,0.114)));
	float ink = clamp(lightness * 0.86 + fig_edge * 1.8, 0.0, 1.0);
	float weight = mix(clamp(max(subject, ornament * 0.75), 0.0, 1.0), ink, portrait);
	float glyph = letter(cell, local, weight, tick);
	float bold = letter(cell, local + vec2(0.07,0.0), weight, tick);
	glyph = max(glyph, bold * mania);

	// Мягкая, дышащая палитра без пережигания и без глухой черноты.
	vec3 ground_soft = vec3(0.045, 0.058, 0.052);
	vec3 pine = vec3(0.25, 0.41, 0.32);
	vec3 madder = vec3(0.60, 0.24, 0.24);
	vec3 linen = vec3(0.86, 0.82, 0.69);
	vec3 cornflower_blue = vec3(0.24, 0.48, 0.88);

	float dye = smoothstep(0.18, 0.78, stitch + 0.22 * veil_band);
	float density = dust * (0.14 + 0.26 * trail) * (0.35 + 0.65 * col_seed);

	// Подслой ASCII для вуали и кульминации.
	vec3 veil_col = mix(scene_col * 0.45, ground_soft, 0.45 + 0.45 * smoothstep(0.12, 0.75, rupture));
	veil_col += pine * density * 0.85;
	veil_col += mix(pine, madder, dye) * underprint * (0.16 + 0.26 * stitch);
	veil_col += mix(madder, linen, smoothstep(0.25, 0.85, subject)) * glyph * smoothstep(0.06, 0.78, subject) * 0.78;
	veil_col += madder * max(e1, e2 * 0.85) * glyph * 0.45;
	veil_col += mix(madder, linen, 0.32 + 0.30 * sin(t * 1.8)) * ornament * (0.20 + 0.68 * glyph) * 0.68;

	// === СЛОЙ 3: Кульминация — василёк и глаз вплетены в чистый ASCII ===
	if (motif) {
		float eye_prog = 1.0;
		vec4 cornflower = cornflower_motif(p, 0.55 + 0.02*sin(t*1.6), t*0.30, t);
		vec4 eye = eye_motif(p * 1.15, eye_prog, vec2(sin(t*2.2)*0.28,cos(t*1.8)*0.2), t);
		float flower_presence = clamp(cornflower.x + cornflower.y + cornflower.z + cornflower.w, 0.0, 1.0);
	if (flower_presence > 0.01) {
		float ascii_weave = 0.32 + 0.78 * glyph;
		vec3 petal_col = mix(vec3(0.10, 0.20, 0.44), cornflower_blue, clamp(cornflower.x, 0.0, 1.0));
		veil_col = mix(veil_col, petal_col * ascii_weave + linen * cornflower.y * (0.40 + 0.55 * glyph), clamp(cornflower.x * 0.65 + cornflower.y * 0.82, 0.0, 0.85));
		veil_col += mix(pine, madder, 0.52) * cornflower.z * (0.40 + 0.55 * glyph);
		veil_col += mix(madder, linen, 0.58) * cornflower.w * (0.45 + 0.62 * glyph);
	}

	if (eye_prog > 0.02) {
		float sclera_m = clamp(eye.y, 0.0, 1.0);
		vec3 sclera_col = mix(vec3(0.46, 0.43, 0.37), madder, clamp((sclera_m - 0.22) * 1.35, 0.0, 1.0));
		veil_col = mix(veil_col, sclera_col * (0.44 + 0.72 * glyph), step(0.08, eye.y) * 0.58);

		float iris_m = clamp(eye.z, 0.0, 1.0);
		vec3 iris_col = mix(vec3(0.08, 0.14, 0.24), mix(cornflower_blue, linen, 0.36), iris_m);
		veil_col = mix(veil_col, iris_col * (0.48 + 0.68 * glyph) + madder * 0.18 * iris_m, smoothstep(0.06, 0.56, iris_m) * 0.82);

		float pupil_m = clamp(eye.w, 0.0, 1.0);
		veil_col = mix(veil_col, ground_soft * 0.4, pupil_m * 0.90);
		float glint_m = max(0.0, -eye.w);
		veil_col += linen * glint_m * (0.50 + 0.55 * glyph);

		float lid_m = clamp(eye.x, 0.0, 1.0);
		veil_col = mix(veil_col, mix(madder, linen, 0.45), clamp(lid_m * (0.52 + 0.52 * glyph), 0.0, 0.88));
	}

	
	}
	veil_col = mix(veil_col, ground_soft * 0.42 + veil_col * 0.34 + mix(madder, linen, ink) * ink * (0.10 + 1.22 * glyph), portrait);
	float veil_alpha = clamp(
		veil_band * 0.58 +
		edge_mask * (0.28 + 0.45 * mania) * active +
		shock_ring * 0.62 +
		smoothstep(0.06, 0.82, rupture) * 0.94,
		0.0,
		0.95
	);

	vec3 col = mix(scene_col, veil_col, max(veil_alpha,smoothstep(0.69,0.79,rupture)));

	// Тонкие чистые нити разрыва поверх (layer 3) — акценты, а не глухие чёрные заплатки.
	vec3 tear_ink = mix(madder, linen, 0.38 + 0.35 * sin(t * 8.0 + thin_y)) * (0.42 + 0.68 * glyph);
	col = mix(col, mix(ground_soft, tear_ink, 0.78), thin_tear * 0.72);
	col += mix(madder, linen, 0.45) * glyph * trail * (edge_mask * active * 0.26 + veil_band * 0.32 + shock_ring * 0.45);

	// Мягкая льняная вспышка финала без пересвета.
	col = mix(col, scene_col, (1.0 - smoothstep(wave - 0.15, wave, r)) * recoil_wave);
	col += linen * rim * (0.25 + glyph * 0.65);
	col += shock * vec3(0.64,0.72,0.82) * (0.26+0.74*glyph);
	vec3 final_glow = mix(linen, madder, 0.14);
	float peak = smoothstep(0.82, 0.93, rupture) * (1.0 - smoothstep(0.93, 1.0, rupture));
	col = mix(col, final_glow * (0.62 + 0.38 * glyph), peak * 0.75);
	col = mix(col, vec3(0.025, 0.028, 0.025), smoothstep(0.93, 1.0, rupture));

	COLOR = vec4(clamp(col, vec3(0.0), vec3(0.98)), 1.0);
}
