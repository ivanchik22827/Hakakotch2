shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float profile = sin(clamp(UV.y, 0.0, 1.0) * PI) * mix(0.73, 0.45, UV.y);
	float silhouette = 1.0 - smoothstep(profile - 0.10, profile, abs(p.x - 0.13 * (1.0 - p.y * p.y)));
	float vein = 1.0 - smoothstep(0.026, 0.10, abs(p.x - 0.10));
	ALBEDO = COLOR.rgb * (0.82 + 0.19 * step(0.0, p.x) + 0.34 * vein);
	ALPHA = COLOR.a * silhouette * smoothstep(0.0, 0.05, min(UV.y, 1.0 - UV.y));
}
