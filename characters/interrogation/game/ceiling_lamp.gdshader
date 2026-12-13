shader_type spatial;

// Потолочная лампа из вступления (Artemiy/Lighter), но в комнате допроса:
// облезлая тёмная эмаль и тёплое стекло. Светятся только стёкла снизу,
// перемычки между ними остаются тёмными.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic;
uniform vec3 enamel : source_color = vec3(0.50, 0.51, 0.45);
uniform vec3 glow : source_color = vec3(1.0, 0.78, 0.5);
uniform float energy : hint_range(0.0, 8.0, 0.1) = 2.6;
uniform float glass_radius : hint_range(0.0, 0.6, 0.01) = 0.33;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 paint = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	float under = step(facing.y, -0.8) * (1.0 - smoothstep(glass_radius - 0.015, glass_radius, length(at.xz)));
	float pane = under * smoothstep(0.45, 0.62, dot(paint, vec3(0.333)));
	// К середине стекло ярче: за ним нить накала.
	float heart = mix(1.0, 0.55, smoothstep(0.05, glass_radius, length(at.xz)));
	ALBEDO = mix(paint * enamel, vec3(0.9, 0.85, 0.75), pane);
	METALLIC = orm.b * 0.6 * (1.0 - pane);
	ROUGHNESS = mix(max(orm.g, 0.45), 0.3, pane);
	EMISSION = glow * energy * pane * heart;
}
