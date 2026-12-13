shader_type canvas_item;
render_mode unshaded;

// The two clips drive character choices. The broadcast sees only type, never raw footage.
uniform sampler2D previous : source_color, repeat_disable, filter_linear;
uniform sampler2D shot : source_color, repeat_disable, filter_linear;
uniform sampler2D letters : repeat_disable, filter_linear;
uniform vec2 page = vec2(1600.0, 900.0);
uniform vec2 visible_fraction = vec2(1.);
uniform float elapsed = 0.0;
uniform float local_time = 0.0;
uniform int index = 0;

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

// Read the 20 × 32 Belarusian type atlas. Crop the font's generous bearings and
// integrate the footprint of a phosphor dot so a one-pixel stroke stays steady.
float glyph(float weight, vec2 local, vec2 pitch) {
	float n = float(textureSize(letters, 0).x) / 20.0;
	vec2 box = vec2(0.760, 0.749);
	vec2 at = (local - 0.5) * box + vec2(0.476, 0.504);
	at.x = (floor(clamp(weight, 0.0, 0.999) * n) + at.x) / n;
	vec2 d = box * 0.245 / (vec2(n, 1.0) * pitch);
	float a = texture(letters, at - d).r + texture(letters, at + d).r;
	float b = texture(letters, at + vec2(d.x, -d.y)).r + texture(letters, at + vec2(-d.x, d.y)).r;
	return smoothstep(0.035, 0.575, (a + b) * 0.25);
}

// Sample a cross around each cell centre. The two derivatives light the strokes
// facing an edge, retaining small silhouettes, faces and hands at newsprint scale.
vec4 impressions(sampler2D source, vec2 centre, vec2 stride, vec2 local) {
	vec2 x = vec2(stride.x * 0.38, 0.0);
	vec2 y = vec2(0.0, stride.y * 0.38);
	vec3 mid = texture(source, centre).rgb;
	vec3 l = texture(source, centre - x).rgb;
	vec3 r = texture(source, centre + x).rgb;
	vec3 t = texture(source, centre - y).rgb;
	vec3 b = texture(source, centre + y).rgb;
	vec3 dye = mid * 0.32 + (l + r + t + b) * 0.17;
	vec2 slope = vec2(dot(r - l, LUMA), dot(b - t, LUMA));
	return vec4(dye, dot(slope, local - 0.5) * 0.78 + length(slope) * 0.11);
}

void fragment() {
	vec2 display = 1.0 / SCREEN_PIXEL_SIZE;
	// Stable groups of glyphs keep fine detail in the middle of the screen.
	// Four small letters take the same space as a single display character.
	vec2 block = vec2(12., 16.);
	vec2 tile = floor(UV * display / block);
	vec2 pos = (tile + 0.5) * block / display;
	float focus = smoothstep(0.16, 0.36, pos.y) * (1.0 - smoothstep(0.47, 0.82, pos.y));
	focus *= 1.0 - smoothstep(0.19, 0.46, abs(pos.x - 0.5));
	float use_small = step(hash(tile + 0.5), smoothstep(0.07, 0.95, focus));
	vec2 pitch = block * (1.0 - 0.5 * use_small);
	vec2 grid = UV * display / pitch;
	vec2 cell = floor(grid);
	vec2 local = fract(grid);
	vec2 stride = pitch / display;
	vec2 ratio = page / vec2(1600.0, 900.0);
	vec2 crop = ratio / max(ratio.x, ratio.y);
	vec2 uv = ((cell + 0.5) * stride - 0.5) * crop + 0.5;
	stride *= crop;
	float seed = hash(cell);
	float radius = length((uv - 0.5) * vec2(1.78, 1.0));
	float wave = smoothstep(0.02, 0.85, elapsed) * 1.53 - radius + (seed - 0.5) * 0.14;
	float coverage = smoothstep(0.0, 0.23, wave) * smoothstep(0.01, 0.13, elapsed);

	// Transfer each cell to the next reel on the same staggered diagonal as the ident.
	float blend = smoothstep(0.015, 0.29, local_time);
	float across = (index % 2 == 0 ? 1.0 - uv.x : uv.x);
	float front = blend * 1.38 - 0.77 * across - uv.y * 0.21 + (seed - 0.5) * 0.14;
	float amount = index == 0 ? 1.0 : smoothstep(0.10, 0.31, front);
	vec4 sample_cell = vec4(0.0);
	if (amount < 1.0) {
		sample_cell = impressions(previous, uv, stride, local);
	}
	if (amount > 0.0) {
		sample_cell = mix(sample_cell, impressions(shot, uv, stride, local), amount);
	}

	float seam = max(4.0 * amount * (1.0 - amount), 1.0 - smoothstep(0.09, 0.47, wave));
	float value = dot(sample_cell.rgb, LUMA);
	float intensity = clamp(value * 1.06 + (value - value * value) * 0.42 - 0.045, 0.0, 1.0);
	float weights = intensity * 0.855 + 0.04 + (seed - 0.5) * 0.235;
	weights += seam * 0.23 * (hash(cell + floor(elapsed * 12.0)) - 0.5);
	float ink = glyph(weights, local, pitch) * (1.0 - 0.055 * use_small);

	// Ink colours follow the embroidery, cornflowers and firelight.
	vec3 pine = vec3(0.18, 0.72, 0.77);
	vec3 linen = vec3(1.13, 0.97, 0.79);
	vec3 hue = sample_cell.rgb - value;
	vec3 thread = mix(pine, linen, smoothstep(0.09, 0.74, intensity));
	thread = clamp(thread + 1.10 * hue, 0.08, 1.19);
	float red = smoothstep(0.07, 0.29, sample_cell.r - max(sample_cell.g, sample_cell.b));
	float blue = smoothstep(0.065, 0.25, sample_cell.b - sample_cell.r);
	thread = mix(thread, vec3(1.39, 0.43, 0.19), red * 0.87);
	thread = mix(thread, vec3(0.57, 0.80, 1.39), blue * 0.86);
	vec3 ember = mix(vec3(1.60, 0.51, 0.16), vec3(1.31, 1.09, 0.64), smoothstep(0.31, 0.91, intensity));
	// Keep the bonfire amber as it crosses the woven seam into the water shot.
	float fire = index == 4 ? amount : (index == 5 ? 1.0 - amount : 0.0);
	thread = mix(thread, ember, fire * smoothstep(0.055, 0.31, sample_cell.r - sample_cell.b));
	float light = clamp(0.115 + intensity * 1.34 + sample_cell.a * 1.83, 0.03, 1.45);
	thread = mix(thread, mix(linen, vec3(1.0, 0.18, 0.065), step(0.64, seed)), seam);
	vec3 rgb = vec3(0.012, 0.026, 0.028);
	float glow = 0.34 * intensity * intensity + 0.018 * intensity;
	rgb += thread * glow * (1.21 - dot(local - 0.5, local - 0.5));
	rgb += ink * thread * (light + 0.44 * seam);
	float column = hash(vec2(cell.x, 190.0));
	float trail = pow(fract((cell.y - elapsed * (2.5 + 6.0 * column)) * 0.031 + column), 6.0);
	rgb += pine * ink * trail * step(0.75, column) * clamp(0.5 - intensity, 0.0, 0.34);
	rgb *= 1.0 - smoothstep(0.52, 1.07, radius) * 0.14;

	// Leave the broadcast graphics and the existing lower third legible.
	float lower_third = smoothstep(0.6, 1.0, elapsed) * (1.0 - smoothstep(5.5, 6.05, elapsed));
	float shade = smoothstep(0.565, 0.792, uv.y) * (1.0 - smoothstep(0.43, 0.80, uv.x));
	rgb *= 1.0 - 0.80 * lower_third * shade;
	vec2 safe = (UV - 0.5) / visible_fraction + 0.5;
	float corners = smoothstep(0.14, 0.41, abs(safe.x - 0.5)) * (1.0 - smoothstep(0.025, 0.235, safe.y));
	rgb *= 1.0 - 0.77 * corners;
	COLOR = vec4(rgb, coverage);
}