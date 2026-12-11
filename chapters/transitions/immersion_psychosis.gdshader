shader_type canvas_item;
uniform sampler2D world_frame : hint_screen_texture, repeat_disable, filter_linear;
uniform bool assemble_world = false;
render_mode unshaded;

// 10-second cyberpsychosis & Belarusian folk madness transition.
// Quantizes Sandevistan video trails, opening eyes, blooming flowers,
// DNA helixes, neural veins, and embroidered ornament into belarusian_glyphs.png.

uniform sampler2D frame_a : repeat_disable, filter_linear;
uniform sampler2D frame_b : repeat_disable, filter_linear;
uniform sampler2D glyph_atlas : repeat_disable, filter_linear;
uniform float elapsed = 0.0;
uniform float duration = 10.0;
uniform float clip_mix : hint_range(0.0, 1.0) = 0.0;

const float TAU_PI = 6.2831853;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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

vec3 hue_shift(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

float letter(vec2 cell, vec2 local, float weight, float tick) {
	float count = float(textureSize(glyph_atlas, 0).x) / 20.0;
	float jitter = hash(cell + tick) - 0.5;
	float idx = floor(clamp(weight + 0.16 * jitter, 0.0, 0.999) * count);
	return texture(glyph_atlas, vec2((idx + clamp(local.x, 0.025, 0.975)) / count,
		clamp(local.y, 0.016, 0.984))).r;
}

float sample_luma(vec2 uv, vec2 step_uv) {
	vec2 cuv = clamp(uv, vec2(0.002), vec2(0.998));
	vec3 a = texture(frame_a, cuv).rgb;
	vec3 b = texture(frame_b, cuv).rgb;
	vec3 rgb = mix(a, b, clip_mix);
	float v = dot(rgb, vec3(0.299, 0.587, 0.114));
	vec3 ax = texture(frame_a, clamp(cuv + vec2(step_uv.x, 0.0), vec2(0.002), vec2(0.998))).rgb;
	vec3 bx = texture(frame_b, clamp(cuv + vec2(step_uv.x, 0.0), vec2(0.002), vec2(0.998))).rgb;
	float vx = dot(mix(ax, bx, clip_mix), vec3(0.299, 0.587, 0.114));
	return clamp(pow(v, 0.72) + abs(v - vx) * 1.35, 0.0, 1.0);
}

// Analytical opening eye: parted lids, spinning ASCII iris, reactive pupil.
float eye_motif(vec2 p, float open_amt, vec2 gaze, float t) {
	float x = p.x * 1.15;
	float span = max(0.001, 0.38 - x * x * 1.85);
	float lid = span * clamp(open_amt, 0.0, 1.15);
	float d_lid = abs(p.y) - lid;
	if (span <= 0.002) {
		return 0.0;
	}
	float rim = exp(-abs(d_lid) * 65.0) * smoothstep(0.47, 0.34, abs(x));
	float inside = smoothstep(0.015, -0.02, d_lid) * step(abs(x), 0.45);
	vec2 ip = p - gaze * 0.05;
	float r = length(ip);
	float ang = atan(ip.y, ip.x);
	float iris_ring = exp(-abs(r - 0.145) * 48.0) + exp(-abs(r - 0.095) * 55.0) * 0.7;
	float spokes = (0.5 + 0.5 * sin(ang * 20.0 + t * 4.5 + r * 22.0)) * smoothstep(0.17, 0.06, r) * step(0.04, r);
	float pupil = exp(-abs(r - 0.042) * 80.0);
	float sclera_glow = inside * 0.18;
	return clamp(rim * 1.1 + inside * (iris_ring * 0.85 + spokes * 0.65 + pupil + sclera_glow), 0.0, 1.2);
}

// Blooming N-petal folk flower (Kupalle fern-flower / cornflower).
float flower_motif(vec2 p, float bloom, float petals, float spin) {
	float r = length(p);
	if (r > bloom * 1.15 + 0.02 || bloom <= 0.01) {
		return 0.0;
	}
	float ang = atan(p.y, p.x) + spin;
	float wave = pow(0.5 + 0.5 * cos(ang * petals), 0.65);
	float outer_r = bloom * (0.28 + 0.72 * wave);
	float contour = exp(-abs(r - outer_r) * 45.0);
	float inner_r = bloom * (0.14 + 0.34 * pow(0.5 + 0.5 * cos(ang * petals + 3.14159 / petals), 0.75));
	float inner = exp(-abs(r - inner_r) * 55.0) * 0.85;
	float veins = pow(0.5 + 0.5 * cos(ang * petals), 8.0) * smoothstep(outer_r, 0.04, r) * 0.55;
	float core = exp(-r * 22.0 / max(bloom, 0.15));
	return clamp(contour + inner + veins + core * 0.8, 0.0, 1.2);
}

// Double helix DNA strand + base-pair rungs.
float dna_motif(vec2 p, float freq, float phase) {
	float s1 = 0.075 * sin(p.y * freq + phase);
	float s2 = -s1;
	float strand1 = exp(-abs(p.x - s1) * 58.0);
	float strand2 = exp(-abs(p.x - s2) * 58.0);
	float rungs_band = step(abs(p.x), abs(s1) + 0.008);
	float rung_line = exp(-abs(fract(p.y * (freq * 0.35) + phase * 0.16) - 0.5) * 18.0);
	return clamp((strand1 + strand2) * 0.95 + rungs_band * rung_line * 0.75, 0.0, 1.2);
}

// Branching neural lightning / nerve dendrites radiating from center & corners.
float nerves_motif(vec2 p, float t, float mania) {
	float r = length(p);
	float a = atan(p.y, p.x);
	vec2 warp = p * 4.2 + vec2(sin(p.y * 7.0 + t * 2.4), cos(p.x * 7.0 - t * 2.1)) * 0.35;
	float n1 = noise(warp + t * 0.45);
	float n2 = noise(warp * 2.3 - t * 0.7);
	float axon1 = exp(-abs(sin(a * 5.0 + n1 * 5.5 + r * 3.5)) * 18.0);
	float axon2 = exp(-abs(sin(a * 9.0 - n2 * 6.2 - r * 5.0)) * 22.0);
	float pulse = 0.45 + 0.55 * sin(r * 18.0 - t * 13.0 + n1 * 4.0);
	return clamp((axon1 * 0.75 + axon2 * 0.65) * pulse * smoothstep(0.05, 0.38, r) * mania, 0.0, 1.1);
}

// Traditional Belarusian ornament: nested hooked rhombi, 8-point vashmirog star, and rushnik borders.
float belarus_ornament(vec2 p, float t, float aspect, float mania) {
	// 1. Stepped diamond rhombus lattice with inner cross-stars.
	vec2 dp = vec2(p.x + p.y, p.x - p.y) * (4.6 + 1.8 * sin(t * 0.85)) + vec2(t * 0.24, -t * 0.18);
	vec2 tc = abs(fract(dp) - 0.5);
	float rhomb_outer = exp(-abs(max(tc.x, tc.y) - 0.37) * 28.0);
	float rhomb_inner = exp(-abs(max(tc.x, tc.y) - 0.19) * 32.0);
	float cross_star = exp(-min(tc.x, tc.y) * 30.0) * step(max(tc.x, tc.y), 0.30);
	float lattice = rhomb_outer * 0.75 + rhomb_inner * 0.85 + cross_star * 0.85;

	// 2. Giant central 8-point sacred Belarusian star (vashmirog) rotating slowly.
	float sa = t * 0.32;
	mat2 rot_s = mat2(vec2(cos(sa), -sin(sa)), vec2(sin(sa), cos(sa)));
	vec2 sp = rot_s * p;
	float sq1 = max(abs(sp.x), abs(sp.y));
	float sq2 = max(abs(sp.x + sp.y), abs(sp.x - sp.y)) * 0.7071;
	float star_r = mix(0.28, 0.62, 0.5 + 0.5 * sin(t * 1.15));
	float vashmirog = exp(-abs(min(sq1, sq2) - star_r) * 36.0)
		+ exp(-abs(min(sq1, sq2) - star_r * 0.58) * 40.0) * 0.8;

	// 3. Woven Belarusian rushnik border stripes along left and right edges.
	float border_mask = smoothstep(aspect * 0.28, aspect * 0.42, abs(p.x));
	vec2 bp = vec2(abs(p.x) * 9.5, p.y * 7.5 - t * 1.15);
	vec2 bc = abs(fract(bp) - 0.5);
	float zig = exp(-abs(bc.x + bc.y - 0.48) * 24.0) + exp(-abs(bc.x - bc.y) * 24.0) * 0.7;
	float band_edge = exp(-abs(abs(p.x) - aspect * 0.36) * 42.0);
	float rushnik = border_mask * (zig * 0.95 + band_edge * 0.85);

	return clamp((lattice * 0.75 + vashmirog * 0.95 + rushnik * 1.05) * (0.45 + 0.65 * mania), 0.0, 1.3);
}

void fragment() {
	vec2 uv = UV;
	float t = elapsed;
	float norm_t = clamp(t / max(duration, 0.01), 0.0, 1.0);

	// 4-phase intensity curve: ramp up -> surge -> full cyberpsychosis -> convergence flash.
	float entry = smoothstep(0.0, 0.45, t);
	float mania = smoothstep(0.4, 5.4, t);
	float climax = smoothstep(5.0, 8.2, t) * (1.0 - smoothstep(9.1, 10.0, t));
	float finale = smoothstep(8.75, 9.45, t);
	float exit_mask = 1.0 - smoothstep(9.35, 10.0, t);

	// Camera psychosis barrel warp + tremble during surges.
	vec2 viewport = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = viewport.x / viewport.y;
	vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
	float r_p = length(p);
	float pulse_beat = pow(max(0.0, sin(t * 7.4)), 4.0);
	float zoom_warp = 1.0 - 0.14 * mania - 0.08 * pulse_beat * climax + 0.25 * finale;
	vec2 shake = vec2(sin(t * 43.0), cos(t * 37.0)) * (0.0025 * mania + 0.007 * climax * pulse_beat);
	vec2 wuv = clamp(0.5 + (uv - 0.5) * zoom_warp + shake, vec2(0.001), vec2(0.999));

	// Glitchy horizontal data-tear slices.
	float slice_y = floor(wuv.y * (26.0 + 30.0 * climax));
	float slice_rng = hash(vec2(slice_y, floor(t * (14.0 + 18.0 * climax))));
	float tear = step(0.84 - 0.14 * climax, slice_rng) * (0.25 + 0.75 * mania);
	wuv.x = fract(wuv.x + (slice_rng - 0.5) * 0.09 * tear);

	// Variable ASCII cell size (brief macro blocks on glitch tears).
	float cell_scale = mix(270.0, 95.0, tear * 0.65 * climax);
	float width = max(3.0, viewport.x / cell_scale);
	vec2 step_uv = vec2(width, width * 1.55) / viewport;
	vec2 grid = wuv / step_uv;
	vec2 cell = floor(grid);
	vec2 local = fract(grid);
	vec2 suv = (cell + 0.5) * step_uv;
	vec2 cp = (suv - 0.5) * vec2(aspect, 1.0);

	// 1. SANDEVISTAN VIDEO AFTERIMAGES (5 color-staggered arc trails).
	float arc_ang = t * 1.35 + sin(t * 2.1) * 0.6;
	vec2 arc_dir = vec2(cos(arc_ang), sin(arc_ang) * 0.65);
	float trail_span = (0.022 + 0.048 * mania + 0.035 * climax * pulse_beat);
	float e0 = sample_luma(suv, step_uv);
	float e1 = sample_luma(suv - arc_dir * trail_span * 0.45, step_uv);
	float e2 = sample_luma(suv - arc_dir * trail_span * 0.90 + vec2(0.008, -0.006), step_uv);
	float e3 = sample_luma(suv - arc_dir * trail_span * 1.40 - vec2(0.006, 0.009), step_uv);
	float e4 = sample_luma(suv - arc_dir * trail_span * 2.00, step_uv);
	float video_luma = max(e0, max(e1 * 0.85, max(e2 * 0.75, max(e3 * 0.65, e4 * 0.55))));

	// 2. OPENING EYES (central giant eye + swarm of 6 peripheral eyes in Phase 2-3).
	float blink_main = smoothstep(1.3, 2.5, t) * (1.0 - 0.45 * pow(max(0.0, sin(t * 3.1)), 12.0));
	vec2 main_gaze = vec2(sin(t * 2.7) * 0.6 + cos(t * 9.0) * 0.25 * climax, cos(t * 2.1) * 0.4);
	float main_eye = eye_motif(cp * (1.15 - 0.25 * sin(t * 1.5)), blink_main, main_gaze, t);

	float eye_swarm = 0.0;
	float swarm_active = smoothstep(4.2, 5.4, t);
	if (swarm_active > 0.01) {
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float oa = fi * (TAU_PI / 6.0) + t * 0.35;
			float orad = 0.42 + 0.10 * sin(t * 1.9 + fi);
			vec2 ep = (cp - vec2(cos(oa), sin(oa) * 0.72) * orad) * 2.35;
			float eo = swarm_active * (0.45 + 0.55 * sin(t * 2.8 + fi * 1.4));
			eye_swarm = max(eye_swarm, eye_motif(ep, eo, -vec2(cos(oa), sin(oa)) * 0.5, t + fi));
		}
	}
	float eyes = clamp(main_eye + eye_swarm * 0.9, 0.0, 1.3);

	// 3. BLOOMING FOLK FLOWERS (central Kupalle fern-flower + outer cornflower petals).
	float bloom1 = smoothstep(1.1, 3.6, t) * (0.28 + 0.20 * sin(t * 1.8));
	float bloom2 = smoothstep(3.2, 6.0, t) * (0.48 + 0.22 * cos(t * 2.3));
	float flower_c = flower_motif(cp, bloom1, 8.0, t * 0.65);
	float flower_o = flower_motif(cp, bloom2, 5.0, -t * 0.45);
	float flower_kaleid = 0.0;
	if (climax > 0.05) {
		vec2 kp = fract(cp * 2.2 + vec2(t * 0.15, -t * 0.12)) - 0.5;
		flower_kaleid = flower_motif(kp, 0.38 * climax, 6.0, t * 1.1) * 0.75 * climax;
	}
	float flowers = clamp(flower_c + flower_o * 0.85 + flower_kaleid, 0.0, 1.3);

	// 4. DNA DOUBLE-HELIX FLASHES.
	float dna_flash_a = pow(max(0.0, sin(t * 3.8 + 0.4)), 6.0) * smoothstep(0.8, 2.0, t) + 0.22 * climax;
	float dna_flash_b = pow(max(0.0, sin(t * 4.7 + 2.2)), 6.0) * smoothstep(2.4, 3.8, t) + 0.22 * climax;
	vec2 dp1 = vec2((cp.x + 0.46) * 0.92 + cp.y * 0.38, cp.y * 0.92 - cp.x * 0.38);
	vec2 dp2 = vec2((cp.x - 0.46) * 0.92 - cp.y * 0.38, cp.y * 0.92 + cp.x * 0.38);
	float dna = clamp(dna_motif(dp1, 13.0, t * 5.2) * dna_flash_a + dna_motif(dp2, 13.0, -t * 5.6) * dna_flash_b, 0.0, 1.3);

	// 5. BRANCHING NERVES & SYNAPTIC ARCS + BELARUSIAN ORNAMENT WEAVE.
	float nerves = nerves_motif(cp, t, 0.35 + 0.85 * mania);
	float ornament = belarus_ornament(cp, t, aspect, mania);

	// Combined ASCII density / glyph weight.
	float motif_weight = clamp(max(video_luma * 0.85, max(max(eyes, flowers), max(dna, max(nerves * 0.9, ornament * 0.78)))), 0.0, 1.0);
	float tick = floor(t * (14.0 + 16.0 * climax));
	float glyph = letter(cell, local, motif_weight, tick);

	// Falling high-speed Belarusian matrix rain in negative space.
	vec2 rain_grid = grid * 0.72;
	float col_seed = hash(vec2(floor(rain_grid.x), 31.0));
	rain_grid.y -= t * (3.5 + 7.5 * col_seed + 5.0 * climax);
	float rain_trail = pow(fract(rain_grid.y / 18.0 + col_seed * 13.0), 3.6);
	float rain_glyph = letter(floor(rain_grid), fract(rain_grid), 0.35 + 0.55 * col_seed, floor(t * 6.0));

	// 6. FULL CYBERPSYCHOSIS COLOR CYCLING (Sandevistan neon + folk madder/cornflower/linen).
	float h_base = fract(t * 0.22 + r_p * 0.18 + slice_rng * 0.12 * tear);
	vec3 sand_cyan = vec3(0.05, 0.95, 0.88);
	vec3 sand_lime = vec3(0.55, 1.00, 0.28);
	vec3 sand_crimson = vec3(1.00, 0.16, 0.36);
	vec3 sand_gold = vec3(1.00, 0.82, 0.30);
	vec3 sand_cornflower = vec3(0.42, 0.48, 1.00);
	vec3 cycle_a = hue_shift(h_base);
	vec3 cycle_b = hue_shift(h_base + 0.38);
	vec3 cycle_c = hue_shift(h_base + 0.72);

	vec3 sandevistan_col =
		sand_cyan * e0 * 0.65 +
		mix(sand_lime, cycle_a, mania) * e1 * 0.75 +
		mix(sand_crimson, cycle_b, mania) * e2 * 0.80 +
		mix(sand_gold, cycle_c, mania) * e3 * 0.72 +
		sand_cornflower * e4 * 0.70;

	vec3 folk_col =
		mix(vec3(0.88, 0.14, 0.24), mix(vec3(0.98, 0.90, 0.68), cycle_b, 0.55 * climax), 0.25 + 0.45 * sin(t * 2.2)) * ornament * 1.02 +
		mix(sand_cornflower, cycle_a, 0.5 + 0.5 * sin(t * 2.5)) * flowers * 0.95 +
		mix(sand_crimson, vec3(0.98, 0.93, 0.78), 0.35 + 0.4 * sin(t * 4.0)) * eyes * 1.05 +
		mix(sand_cyan, sand_gold, 0.5 + 0.5 * cos(t * 6.0)) * dna * 1.15 +
		mix(sand_lime, sand_crimson, pow(sin(t * 5.0) * 0.5 + 0.5, 2.0)) * nerves * 0.95;

	vec3 col = vec3(0.01, 0.015, 0.02);
	col += mix(vec3(0.18, 0.45, 0.40), cycle_c, 0.55 * mania) * rain_glyph * rain_trail * (0.28 + 0.35 * mania);
	col += (sandevistan_col * (0.75 + 0.35 * mania) + folk_col) * (0.25 + 0.95 * glyph);

	// Chromatic flash pulses + brief negative-polarity psychosis snaps at climax.
	float neg_snap = step(0.91, hash(vec2(floor(t * 16.0), 7.0))) * climax;
	col = mix(col, clamp(vec3(1.0) - col, vec3(0.0), vec3(1.0)) * vec3(0.95, 0.85, 1.0), neg_snap * 0.72);

	// Final convergence into bright Belarusian linen-cyan overload flash before revealing "НИТЬ".
	vec3 linen_flash = mix(vec3(0.90, 0.86, 0.72), vec3(0.65, 0.98, 0.94), 0.5 + 0.5 * sin(t * 12.0));
	col = mix(col, linen_flash * (0.45 + 0.75 * glyph), finale * 0.88);
	col = mix(col, linen_flash, smoothstep(9.05, 9.48, t) * (1.0 - smoothstep(9.48, 10.0, t)) * 0.85);

	float alpha = entry * exit_mask;
	if (assemble_world && t > 7.5) {
		vec2 tile = floor(uv / step_uv);
		vec3 world = texture(world_frame, (tile + 0.5) * step_uv).rgb;
		float ink = letter(tile, fract(uv / step_uv), dot(world, vec3(0.299, 0.587, 0.114)), 0.0);
		col = mix(col, world * (0.18 + 1.7 * ink), smoothstep(7.6, 8.55, t));
		float delay = 0.45 * hash(tile) + 0.3 * length(uv - 0.5);
		alpha = 1.0 - smoothstep(8.6 + delay, 9.4 + delay, t);
	}
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.4)), clamp(alpha, 0.0, 1.0));
}
