shader_type spatial;
render_mode ambient_light_disabled;

// Земля: суша, океан с бликом Солнца, тени облаков и огни городов ночью.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D city_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D cloud_map : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_enable;   // мелкая рябь, когда Земля во весь кадр
uniform float cloud_drift = 0.00025;        // оборотов в секунду; то же число в earth_clouds
uniform float relief : hint_range(0.0, 4.0, 0.05) = 0.55;
uniform vec3 city_color : source_color = vec3(1.0, 0.72, 0.38);
uniform float city_energy : hint_range(0.0, 10.0, 0.1) = 3.0;
uniform vec3 haze : source_color = vec3(0.32, 0.55, 0.95);

varying vec3 city;
varying float sea;

void fragment() {
	vec3 color = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	float cloud = texture(cloud_map, UV + vec2(TIME * cloud_drift + 0.0012, 0.0012)).a;
	vec2 far = UV * vec2(26.0, 13.0);
	float fine = texture(detail_map, far).b * 0.6 + texture(detail_map, far * 4.3 + 0.37).r * 0.4 - 0.5;
	color *= 1.0 + fine * (1.1 - 0.75 * (1.0 - smoothstep(0.35, 0.7, orm.g)));
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	color = mix(color, haze, 0.06 + edge * 0.55);
	ALBEDO = color * (1.0 - 0.5 * cloud);
	city = texture(city_map, UV).rgb * city_color * city_energy * (1.0 - 0.75 * cloud);
	sea = (1.0 - smoothstep(0.35, 0.7, orm.g)) * (1.0 - cloud);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
}

void light() {
	float day = dot(NORMAL, LIGHT);
	// Мягкий терминатор с тёплой полосой заката.
	float lit = smoothstep(-0.08, 0.9, day);
	vec3 dusk = mix(vec3(1.0, 0.45, 0.2), vec3(1.0), smoothstep(-0.05, 0.28, day));
	DIFFUSE_LIGHT += lit * dusk * LIGHT_COLOR / PI;
	float glint = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	SPECULAR_LIGHT += sea * (pow(glint, 90.0) * 0.5 + pow(glint, 14.0) * 0.07) * lit * LIGHT_COLOR * vec3(1.0, 0.9, 0.75);
	SPECULAR_LIGHT += city * smoothstep(0.06, -0.12, day);
}
