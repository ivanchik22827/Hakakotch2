shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frame : repeat_disable, filter_linear;
uniform sampler2D echo_frame : repeat_disable, filter_linear;
uniform sampler2D glyph_atlas : repeat_disable, filter_linear;
uniform float elapsed = 0.0;
uniform float density_scale : hint_range(0.75, 1.35) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 4375.23);
}

float letter(vec2 cell, vec2 local, float weight, float tick) {
	float count = float(textureSize(glyph_atlas, 0).x) / 20.0;
	float index = floor(clamp(weight + 0.12 * (hash(cell + tick) - 0.5), 0.0, 0.999) * count);
	return texture(glyph_atlas, vec2((index + clamp(local.x, 0.025, 0.975)) / count,
		clamp(local.y, 0.016, 0.984))).r;
}

float motif(sampler2D clip, vec2 uv, vec2 step_uv) {
	vec3 rgb = texture(clip, uv).rgb;
	float value = dot(rgb, vec3(0.299, 0.587, 0.114));
	vec3 weights = vec3(0.299, 0.587, 0.114);
	float edge = length(vec2(value - dot(texture(clip, uv + vec2(step_uv.x, 0.0)).rgb, weights),
		value - dot(texture(clip, uv + vec2(0.0, step_uv.y)).rgb, weights)));
	return clamp(pow(value, 0.76) + edge * 0.85, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 viewport = 1.0 / SCREEN_PIXEL_SIZE;
	float width = max(3.0, viewport.x / (305.0 * density_scale));
	vec2 step_uv = vec2(width, width * 1.55) / viewport;
	vec2 grid = uv / step_uv;
	vec2 cell = floor(grid);
	vec2 local = fract(grid);

	// The images shear like two reflections drifting past each other.
	float sweep = 0.5 + 0.22 * sin(uv.x * 3.7 + uv.y * 2.3) + 0.15 * (uv.y - uv.x);
	float middle = smoothstep(0.69, 1.22, elapsed);
	float change = smoothstep(sweep - 0.28, sweep + 0.28, middle);
	float seam = sin(change * 3.14159);
	vec2 sample_uv = (cell + 0.5) * step_uv;
	vec2 drift = vec2(sin(TIME * 0.65 + uv.y * 4.0), cos(TIME * 0.42 + uv.x * 3.0));
	sample_uv += drift * (0.003 + 0.007 * seam);
	float displacement = 0.018 * seam;
	float first = motif(frame, sample_uv + vec2(displacement, 0), step_uv);
	float second = motif(echo_frame, sample_uv - vec2(displacement, 0), step_uv);
	float subject = mix(first, second, change);
	float residue = motif(frame, sample_uv + vec2(0.035, -0.012) * change, step_uv)
		* change * (1.0 - smoothstep(1.04, 1.77, elapsed));
	float tick = floor(elapsed * 11.0) * smoothstep(0.08, 0.36, seam + (1.0 - subject) * 0.22);

	// Sparse drifting columns at two scales keep the negative space moving.
	vec2 drift_grid = grid * 0.62;
	float column = floor(drift_grid.x);
	float seed = hash(vec2(column, 19));
	drift_grid.y -= elapsed * (1.8 + seed * 4.0);
	float trail = pow(fract(drift_grid.y / 24.0 + seed * 13.0), 4.0);
	float dust = letter(floor(drift_grid), fract(drift_grid), 0.4 + 0.38 * seed, 0.0);
	// Interlocking diamond-shaped stitch fields move behind the main impression.
	vec2 weave = vec2(uv.x + uv.y * 0.7, uv.x - uv.y * 0.7) * 7.0;
	weave += vec2(elapsed * 0.13, -elapsed * 0.09) + 0.12 * drift;
	vec2 thread = abs(fract(weave) - 0.5);
	float stitch = exp(-12.0 * min(thread.x, thread.y));
	float underprint = letter(cell, local, 0.37 + stitch * 0.30, 0.0);
	float density = dust * (0.15 + 0.30 * trail) * (0.35 + 0.65 * seed);
	float ink = letter(cell, local, max(subject, residue * 0.6), tick);
	vec3 pine = vec3(0.25, 0.41, 0.32);
	vec3 madder = vec3(0.58, 0.25, 0.25);
	vec3 linen = vec3(0.86, 0.82, 0.69);
	float dye = smoothstep(0.15, 0.78, stitch + 0.25 * seam);
	vec3 light = vec3(0.018, 0.027, 0.023) + pine * density;
	light += mix(pine, madder, dye) * underprint * (0.18 + 0.29 * stitch);
	light += mix(madder, linen, smoothstep(0.15, 0.82, subject)) * ink * smoothstep(0.025, 0.76, subject);
	light += linen * pow(smoothstep(0.55, 1.0, subject), 1.6) * ink * 0.14;
	light += madder * residue * ink * 0.59;
	float entry = smoothstep(0.0, 0.57, elapsed);
	float exit_mask = 1.0 - smoothstep(1.25, 1.95, elapsed);
	float veil = entry * exit_mask;
	veil += sin(veil * 3.14159) * (sweep - 0.5) * 0.32;
	COLOR = vec4(light, clamp(veil, 0.0, 1.0));
}
