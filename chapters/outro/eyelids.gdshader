shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float openness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float x = uv.x * 2.0 - 1.0;
	float weight = 1.0 - openness;
	float crease = 0.59 + 0.038 * x * x + 0.012 * x;
	float flutter = weight * openness * (0.022 * sin(TIME * 14.0) + 0.009 * sin(TIME * 23.0));
	float top = crease + 0.095 - openness * (0.98 - 0.14 * x * x) + flutter;
	float bottom = crease - 0.095 + openness * (0.68 - 0.075 * x * x);
	float gap = min(uv.y - top, bottom - uv.y);
	float transmission = smoothstep(-0.078, 0.10, gap);
	float blur = weight * weight + 0.4 * (1.0 - transmission);
	vec2 drift = vec2(0.003 * sin(TIME * 2.0), 0.018) * weight;
	float lod = log2(1.0 + blur * 0.022 / SCREEN_PIXEL_SIZE.y);
	vec3 light = textureLod(scene, uv + drift, lod).rgb;
	vec3 scatter = textureLod(scene, uv + drift, lod + 2.0).rgb;
	float rim = exp(-abs(gap) * 22.0) * smoothstep(0.0, 0.18, openness);
	vec3 tissue = vec3(0.22, 0.046, 0.025) * scatter * rim;
	COLOR = vec4(light * transmission + tissue, 1.0);
}
