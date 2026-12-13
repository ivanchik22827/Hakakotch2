shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D pigment : source_color, filter_linear_mipmap;

// UV2 stores rest-space XZ, so these engraved rows of overlapping feathers
// follow the skin around the wrist instead of sliding across a screen-space mask.
float feather_row(vec2 p) {
	float across = fract(p.x) - 0.5;
	float width = max(0.035, fwidth(p.x));
	float arc = p.y + 1.48 * across * across;
	float edge = 1.0 - smoothstep(0.03, 0.08 + fwidth(arc), abs(arc - 0.92));
	float shaft = 1.0 - smoothstep(0.01, width + 0.046, abs(across));
	float vane = 0.5 + 0.5 * sin(36.0 * (p.y + abs(across) * 0.68));
	float softness = 1.0 - smoothstep(0.07, 0.22, fwidth(p.y));
	return (edge * 0.41 + shaft * 0.31 + vane * 0.25 * softness) * smoothstep(0.06, 0.5, p.y);
}

void fragment() {
	vec3 base = texture(pigment, UV).rgb;
	vec2 rest = (UV2 - vec2(0.5, 0.0)) * vec2(1.12, 0.75) - vec2(0., 0.31);
	float x = abs(rest.x);
	float leading = 0.136 + 0.06 * smoothstep(0.109, 0.266, x);
	float chord = leading - rest.y;
	float wing = smoothstep(0.063, 0.119, x);
	float fan = (x - 0.12) * chord * 1.92;
	float row = (chord + 0.005 * sin(x * 31.0)) * 39.0;
	float vane = feather_row(vec2((x - fan) * 51.0 + 0.47 * floor(row), fract(row)));
	float down = smoothstep(0.002, 0.044, chord) * (1.0 - smoothstep(0.103, 0.167, chord));
	float trace = wing * vane * down;
	float ivory = smoothstep(0.065, 0.52, base.g);
	float shaft = abs(fract((x - fan * 1.05) * 45.0) - 0.5);
	float dark = wing * (1.0 - ivory) * (1.0 - smoothstep(0.012, 0.09, shaft));
	dark *= 1.0 - smoothstep(0.24, 0.35, x);
	// A broad key on linen, with a second cool bounce from the TV glass.
	float sun = smoothstep(-0.88, 0.86, dot(NORMAL, normalize(vec3(-0.36, 0.82, 0.47))));
	vec3 light = mix(vec3(0.34, 0.43, 0.52), vec3(1.26, 1.18, 1.04), sun);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float occlusion = mix(0.13, 1.0, COLOR.r);
	vec3 edge = vec3(1., 0.76, 0.47) * (0.052 * dark + 0.36 * rim);
	edge += vec3(0.008, 0.014, 0.018) * (1.0 - ivory);
	ALBEDO = (base * light * (1.0 - trace * 0.96) + edge) * occlusion;
}
