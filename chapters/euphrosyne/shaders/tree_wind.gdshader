shader_type spatial;
render_mode cull_disabled;

uniform sampler2D diffuse : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_normal : hint_normal;
uniform bool foliage = true;
uniform float cutoff = 0.5;
uniform float bottom;
uniform float crown_height = 1.0;
uniform float branch_sway = 0.0;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = dot(world.xz, vec2(0.41, 0.27));
	float reach = smoothstep(0.0, 1.0, (VERTEX.y - bottom) / crown_height);
	float gust = sin(1.45 * TIME + phase) + 0.35 * sin(2.7 * TIME + phase * 1.8);
	float flutter = foliage ? 0.025 * sin(5.3 * TIME + dot(world, vec3(3.2, 2.0, 1.3))) : 0.0;
	float amplitude = (foliage ? 0.14 : 0.014) + branch_sway;
	if (branch_sway > 0.0) flutter *= reach;
	VERTEX.xz += vec2(0.88, 0.42) * (reach * gust * amplitude + flutter);
}

void fragment() {
	vec4 leaf = texture(diffuse, UV);
	ALBEDO = leaf.rgb;
	if (foliage && leaf.a < cutoff) discard;
	NORMAL_MAP = texture(bark_normal, UV).rgb;
	ROUGHNESS = 0.94;
}
