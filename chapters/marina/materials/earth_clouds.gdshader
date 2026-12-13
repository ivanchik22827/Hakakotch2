shader_type spatial;
render_mode ambient_light_disabled, depth_draw_never;

// Облака над Землёй: плотность в альфе карты, медленно уходят на восток.

uniform sampler2D cloud_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cloud_drift = 0.00025;
uniform float shear : hint_range(0.0, 0.01, 0.0005) = 0.003;
uniform float density : hint_range(0.0, 2.0, 0.05) = 1.25;

void fragment() {
	vec2 uv = UV + vec2(TIME * cloud_drift, 0.0);
	vec4 cloud = texture(cloud_map, uv);
	ALBEDO = mix(vec3(0.8, 0.86, 0.95), vec3(1.0), cloud.a);
	// Мелкие барашки разъедают края облаков.
	vec2 far = uv * vec2(22.0, 11.0);
	// Мелкая кромка плывёт чуть быстрее основной массы.
	vec2 wisps = far * 3.7 + 0.21 + vec2(1.0, 0.24) * (TIME * shear);
	float fine = texture(detail_map, far).r * 0.6 + texture(detail_map, wisps).r * 0.4 - 0.5;
	ALPHA = clamp(cloud.a * density + fine * 2.2 * cloud.a * (1.15 - cloud.a), 0.0, 1.0);
	NORMAL_MAP = texture(normal_map, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = 1.0;
}

void light() {
	float day = dot(NORMAL, LIGHT);
	vec3 dusk = mix(vec3(1.0, 0.42, 0.2), vec3(1.0), smoothstep(-0.05, 0.3, day));
	DIFFUSE_LIGHT += smoothstep(-0.12, 0.85, day) * dusk * LIGHT_COLOR / PI;
}
