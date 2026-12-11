shader_type canvas_item;
render_mode unshaded;

// Rich CRT television monitor pass over the broadcast feed and under the HUD:
// tube curvature, chromatic convergence shift, RGB aperture grille, phosphor bloom,
// scanlines, analog grain, CRT vignette, corner brackets, and subtle tracking.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float curvature : hint_range(0.0, 0.08) = 0.026;
uniform float chroma_shift : hint_range(0.0, 0.01) = 0.0024;
uniform float scan_strength : hint_range(0.0, 0.5) = 0.22;
uniform float grille_strength : hint_range(0.0, 0.4) = 0.16;
uniform float bloom_strength : hint_range(0.0, 0.6) = 0.22;
uniform float grain_alpha : hint_range(0.0, 0.2) = 0.055;
uniform float bracket_alpha : hint_range(0.0, 1.0) = 0.56;
uniform float bracket_inset_px = 26.0;
uniform float bracket_len_px = 34.0;
uniform float bracket_width_px = 1.5;
uniform float vignette_alpha : hint_range(0.0, 1.0) = 0.44;
uniform float tracking_alpha : hint_range(0.0, 0.1) = 0.008;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float reveal_scan : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec2 centered = uv * 2.0 - 1.0;

	// Subtle CRT convex glass curvature.
	vec2 offset = centered.yx * centered.yx * curvature;
	vec2 tv_uv = uv + centered * offset;

	// Horizontal glitch slice tear on broadcast cut.
	float band = floor(tv_uv.y * 46.0);
	float band_noise = hash(vec2(band, floor(TIME * 32.0)));
	float tear = step(0.76, band_noise) * glitch;
	tv_uv.x += (band_noise - 0.5) * 0.045 * tear;

	// Soft CRT corner bezel mask.
	vec2 edge_out = max(abs(tv_uv - 0.5) - 0.492, vec2(0.0));
	float bezel = smoothstep(0.0, 0.012, length(edge_out));
	vec2 suv = clamp(tv_uv, vec2(0.001), vec2(0.999));

	// Chromatic convergence offset (stronger near corners and on glitch tear).
	float edge_weight = 0.5 + 0.7 * dot(centered, centered);
	float shift = chroma_shift * edge_weight + tear * 0.010;
	vec3 col;
	col.r = texture(screen_tex, vec2(clamp(suv.x + shift, 0.001, 0.999), suv.y)).r;
	col.g = texture(screen_tex, suv).g;
	col.b = texture(screen_tex, vec2(clamp(suv.x - shift, 0.001, 0.999), suv.y)).b;

	// Soft tube phosphor bloom from slightly defocused mip tap.
	vec3 soft = textureLod(screen_tex, suv, 2.2).rgb;
	float soft_luma = dot(soft, vec3(0.299, 0.587, 0.114));
	col += soft * smoothstep(0.32, 0.95, soft_luma) * bloom_strength;

	// Cold state-broadcast phosphor grade + shadow lift.
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 graded = mix(vec3(luma), col, 0.86);
	graded = graded * vec3(0.90, 1.03, 1.01) + vec3(0.014, 0.042, 0.048) * (1.0 - smoothstep(0.05, 0.55, luma));

	// Crisp CRT scanlines + RGB aperture-grille subpixel columns.
	float px_y = suv.y / px.y;
	float px_x = suv.x / px.x;
	float scan = 0.5 + 0.5 * sin(px_y * 2.25 + TIME * 8.0);
	graded *= 1.0 - scan * scan_strength;

	float triad = mod(floor(px_x), 3.0);
	vec3 mask = vec3(
		triad < 0.5 ? 1.16 : 0.86,
		(triad >= 0.5 && triad < 1.5) ? 1.16 : 0.86,
		triad >= 1.5 ? 1.16 : 0.86
	);
	graded *= mix(vec3(1.0), mask, grille_strength);

	// Subtle CRT glass sheen + dark analog micro-flicker.
	float glass_sheen = exp(-pow((centered.x * 0.6 + centered.y * 0.85 + 0.35), 2.0) * 6.5) * 0.032;
	float tube_flicker = 0.985 + 0.015 * sin(TIME * 27.0);
	graded = graded * tube_flicker + vec3(0.55, 0.88, 0.86) * glass_sheen;

	// Analog broadcast film grain.
	float grain = hash(floor(suv / px) + vec2(TIME * 71.0, TIME * 43.0)) - 0.5;
	graded += grain * grain_alpha;

	// CRT vignette + top/bottom HUD readability shade + bezel.
	float vignette = smoothstep(0.30, 0.78, length((suv - 0.5) * vec2(1.0, 0.92)));
	float hud_guard = smoothstep(0.14, 0.0, UV.y) * 0.22 + smoothstep(0.80, 1.0, UV.y) * 0.28;
	graded *= (1.0 - vignette * vignette_alpha) * (1.0 - hud_guard) * (1.0 - bezel * 0.88);

	// Subtle horizontal tracking band every 8.0s (kept gentle).
	float track_phase = mod(TIME, 8.0);
	float track_active = step(track_phase, 1.5);
	float track_y = clamp(track_phase / 1.5, 0.0, 1.0);
	float tracking = track_active * exp(-pow((suv.y - track_y) / 0.020, 2.0));
	graded += vec3(0.32, 0.65, 0.62) * tracking * tracking_alpha * 1.4;

	// One-shot vertical reveal scan on photo entry.
	float reveal_active = step(0.001, reveal_scan) * (1.0 - step(0.995, reveal_scan));
	float reveal_line = reveal_active * exp(-abs(UV.x - reveal_scan) / (px.x * 2.2));
	graded += vec3(0.58, 0.90, 0.85) * reveal_line * 0.045;

	// Corner broadcast viewfinder brackets & tear pulse.
	vec2 edge = min(UV, 1.0 - UV) / px;
	bool bracket_h = edge.y > bracket_inset_px - bracket_width_px
		&& edge.y < bracket_inset_px + bracket_width_px
		&& edge.x < bracket_inset_px + bracket_len_px;
	bool bracket_v = edge.x > bracket_inset_px - bracket_width_px
		&& edge.x < bracket_inset_px + bracket_width_px
		&& edge.y < bracket_inset_px + bracket_len_px;
	float bracket = (bracket_h || bracket_v) ? 1.0 : 0.0;
	vec3 fx_col = vec3(0.58, 0.92, 0.86);
	graded = mix(graded, fx_col, clamp(bracket * bracket_alpha + tear * 0.22, 0.0, 0.85));

	COLOR = vec4(clamp(graded, vec3(0.0), vec3(1.0)), 1.0);
}
