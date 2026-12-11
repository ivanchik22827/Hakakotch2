shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D glyph_atlas : repeat_disable, filter_linear;
uniform float diffusion : hint_range(0.0, 1.0) = 0.28;
uniform float sedation_strength : hint_range(0.0, 1.5) = 1.0;
uniform vec2 lamp_uv = vec2(0.5, 0.35);
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.94;
uniform float ascii_screen : hint_range(0.0, 0.25) = 0.085;
uniform float ascii_vignette : hint_range(0.0, 0.6) = 0.255;
uniform float flare_strength : hint_range(0.0, 2.0) = 0.85;
uniform float aberration : hint_range(0.0, 1.0) = 0.28;
uniform float warmth_shift : hint_range(-0.5, 0.5) = 0.0;
uniform float grain_strength : hint_range(0.0, 0.1) = 0.012;

float hex_flare(vec2 uv, vec2 aspect, float travel, float radius, float edge_width, float defocus) {
	vec2 p = abs((uv - mix(lamp_uv, vec2(0.5), travel)) * aspect);
	// Distance along the normals of a flat-topped hexagonal aperture.
	float edge = max(p.y, dot(p, vec2(0.8660254, 0.5))) - radius * 0.8660254;
	float width = edge_width + defocus * radius * 0.34;
	float d = edge / width;
	return exp(-0.5 * d * d) * sqrt(edge_width / width);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// Focus slips slowly around the central field of vision.
	vec2 radial = uv - vec2(0.46, 0.45);
	float periphery = smoothstep(0.10, 0.57, length(radial));
	float breath = 0.5 + 0.5 * sin(TIME * 0.83 + 0.42 * sin(TIME * 0.31));
	float softness = sedation_strength * (0.22 + 0.78 * periphery) * (0.32 + 0.68 * breath);
	vec2 drift = vec2(sin(TIME * 0.66), cos(TIME * 0.49));
	vec2 sample_uv = uv + softness * (drift * 0.004 + radial * 0.012);
	float blur_lod = log2(1.0 + softness * 0.010 / SCREEN_PIXEL_SIZE.y);
	vec3 scene = textureLod(frame, sample_uv, blur_lod).rgb;
	vec2 ca_offset = radial * (periphery * aberration * 0.0045 + softness * 0.0018);
	scene.r = mix(scene.r, textureLod(frame, sample_uv + ca_offset, blur_lod).r, 0.72);
	scene.b = mix(scene.b, textureLod(frame, sample_uv - ca_offset, blur_lod).b, 0.72);
	vec2 separation = vec2(0.014 * SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 0.002);
	vec3 echo = textureLod(frame, sample_uv + separation * softness, blur_lod * 0.65).rgb;
	scene = mix(scene, echo, softness * 0.28);
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 from_lamp = (uv - lamp_uv) * aspect;
	float ghosts = 0.10 * hex_flare(sample_uv, aspect, 0.82, 0.023, 0.0035, softness)
		+ 0.17 * hex_flare(sample_uv, aspect, 1.18, 0.044, 0.005, softness)
		+ 0.21 * hex_flare(sample_uv, aspect, 1.55, 0.076, 0.0067, softness)
		+ 0.11 * hex_flare(sample_uv, aspect, 1.92, 0.033, 0.004, softness);
	float halo = exp(-length(from_lamp) * 5.4);
	float anamorphic = exp(-abs(from_lamp.y) * 62.0) * exp(-abs(from_lamp.x) * 3.4) * 0.24;
	float lamp_visible = 1.0 - smoothstep(0.5, 0.63, max(abs(lamp_uv.x - 0.5), abs(lamp_uv.y - 0.5)));
	vec3 flare = vec3(0.53, 0.86, 1.0) * (ghosts + halo * 0.23 + anamorphic);
	float edge = smoothstep(0.28, 1.24, length((uv - vec2(0.5, 0.47)) * 2.0));
	// Scale the diffusion radius with the viewport height.
	float lod = max(1.0, log2(0.025 / SCREEN_PIXEL_SIZE.y));
	vec3 soft = textureLod(frame, uv, lod).rgb;
	vec3 wide = textureLod(frame, uv, lod + 1.6).rgb;
	vec3 scattered = max(mix(soft, wide, 0.35) - scene, vec3(0.0));
	float nearby_light = smoothstep(0.35, 0.88, dot(soft, vec3(0.2126, 0.7152, 0.0722)));
	scene += scattered * (diffusion + 0.42 * softness) * nearby_light;

	float luma = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	float shadows = 1.0 - smoothstep(0.09, 0.55, luma);
	float warmth = smoothstep(0.015, 0.16, scene.r - scene.b);
	vec3 tint = mix(vec3(0.87, 0.97, 0.99), vec3(1.03, 0.97, 0.92), clamp(warmth + warmth_shift, 0.0, 1.0));
	vec3 graded = mix(vec3(luma), scene, 0.90) * tint;
	graded += vec3(0.004, 0.012, 0.015) * shadows;
	float grain = (fract(sin(dot(floor(uv / SCREEN_PIXEL_SIZE), vec2(12.9898, 78.233)) + TIME * 17.3) * 43758.5453) - 0.5);
	graded += grain * grain_strength * (0.4 + 0.6 * shadows);
	graded += flare * lamp_visible * flare_strength;
	// Ease the brightest highlights into white.
	vec3 peak = max(graded - 0.80, vec3(0.0));
	graded = min(graded, vec3(0.80)) + peak / (1.0 + peak * 1.7);
	vec3 result = graded * (1.0 - edge * vignette_strength);
	ivec2 atlas_sz = textureSize(glyph_atlas, 0);
	if (atlas_sz.x > 16 && (ascii_screen > 0.0 || ascii_vignette > 0.0)) {
		vec2 vp = 1.0 / SCREEN_PIXEL_SIZE;
		vec2 grid = (uv * vp) / vec2(11.0, 17.0);
		float col = floor(grid.x);
		float seed = fract(sin(col * 127.1 + 19.3) * 43758.5453);
		grid.y -= TIME * (1.05 + seed * 1.45);
		vec2 cell = floor(grid);
		vec2 local = fract(grid);
		float stream = pow(fract(grid.y / 22.0 + seed * 17.0), 4.2);
		float count = float(atlas_sz.x) / 20.0;
		float idx = floor(fract(sin(dot(cell, vec2(127.1, 311.7)) + floor(TIME * 2.2) * 0.13) * 43758.5453) * count);
		float g = texture(glyph_atlas, vec2((idx + clamp(local.x, 0.04, 0.96)) / count, clamp(local.y, 0.03, 0.97))).r;
		float vig_edge = smoothstep(0.40, 1.12, edge);
		float ascii_amp = mix(ascii_screen, ascii_vignette, vig_edge);
		vec3 ascii_col = mix(vec3(0.22, 0.56, 0.52), vec3(0.72, 0.58, 0.36), clamp(warmth_shift * 2.5, 0.0, 1.0));
		result += ascii_col * g * stream * ascii_amp * (0.65 + 0.35 * breath) * vignette_strength;
	}
	COLOR = vec4(result, 1.0);
}
