shader_type spatial;
render_mode blend_add, cull_back, depth_draw_never, ambient_light_disabled, shadows_disabled;

// Светлая кайма атмосферы по краю Земли: днём голубая, у терминатора тёплая.

uniform vec3 tint : source_color = vec3(0.3, 0.6, 1.0);
uniform float limb_light : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// У горизонта поверхности (120 / 124) край атмосферы особенно яркий.
	float band = smoothstep(0.68, 0.76, edge) * (1.0 - smoothstep(0.76, 0.91, edge));
	ALBEDO = vec3(1.0) + vec3(0.15, 0.95, 0.45) * band * limb_light;
	ALPHA = clamp(edge * edge * edge * (1.0 - smoothstep(0.82, 1.0, edge)) * 1.6, 0.0, 1.0);
}

void light() {
	float day = dot(NORMAL, LIGHT);
	vec3 glow = mix(vec3(0.95, 0.5, 0.3), tint, smoothstep(-0.2, 0.12, day));
	float sunset = 1.0 - smoothstep(0.0, 0.22, abs(day));
	glow += vec3(0.9, 0.24, 0.04) * sunset * limb_light;
	DIFFUSE_LIGHT += ALBEDO * glow * smoothstep(-0.3, 0.45, day) * LIGHT_COLOR * 0.5;
}
