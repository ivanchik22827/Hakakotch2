shader_type spatial;

uniform sampler2D albedo_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_texture : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile_metres = 2.4;
uniform float normal_strength = 1.2;
uniform vec4 tint : source_color = vec4(1.0);
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = world_xz / tile_metres;
	vec2 offset_uv = uv + vec2(0.37, 0.53);
	float patch = smoothstep(-0.65, 0.65, sin(world_xz.x * 0.73 + sin(world_xz.y * 0.55)) * cos(world_xz.y * 0.61));
	vec3 detail = mix(texture(albedo_texture, uv).rgb, texture(albedo_texture, offset_uv).rgb, patch);
	float broad = 0.92 + 0.08 * sin(world_xz.x * 0.23) * cos(world_xz.y * 0.21);
	ALBEDO = tint.rgb * mix(vec3(dot(detail, vec3(0.299, 0.587, 0.114))), detail, 0.35) * broad;
	vec2 slopes = mix(texture(normal_texture, uv).rg, texture(normal_texture, offset_uv).rg, patch) * 2.0 - 1.0;
	// Construct the normal in world XZ so BoxMesh face UVs cannot flip the relief.
	vec3 n = normalize(vec3(slopes.x * normal_strength, sqrt(max(0.001, 1.0 - dot(slopes, slopes))), -slopes.y * normal_strength));
	if (abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) > 0.8) {
		NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	}
	ROUGHNESS = mix(texture(roughness_texture, uv).r, texture(roughness_texture, offset_uv).r, patch);
}
