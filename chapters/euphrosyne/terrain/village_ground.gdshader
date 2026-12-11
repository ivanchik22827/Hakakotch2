shader_type spatial;
render_mode specular_disabled;

uniform bool meadow = false;
uniform sampler2D marks : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_texture;
uniform sampler2D color_gradient;
uniform vec4 earth_color : source_color = vec4(0.62, 0.47, 0.32, 1.0);
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = world_xz / 3.2;
	if (meadow) {
		float patch = texture(noise_texture, world_xz * 0.1).r;
		// Same palette sample and root tint as the grass blades at UV.y = 1.
		ALBEDO = texture(color_gradient, vec2(patch, 0.0)).rgb * vec3(0.34, 0.35, 0.23);
	} else {
		float stroke = texture(marks, uv).r - 0.5;
		ALBEDO = earth_color.rgb * (1.0 + stroke * 0.8);
	}
	vec2 slope = texture(normal_texture, uv).rg * 2.0 - 1.0;
	if ((mat3(INV_VIEW_MATRIX) * NORMAL).y > 0.8) {
		float strength = meadow ? 0.16 : 0.28;
		NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(slope.x * strength, 1.0, -slope.y * strength));
	}
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(LIGHT, NORMAL), 0.0) * ATTENUATION / PI;
}
