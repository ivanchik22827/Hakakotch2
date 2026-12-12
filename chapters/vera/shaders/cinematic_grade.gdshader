shader_type canvas_item;

// Мягкая кинематографичная стилизация для главы Веры:
// чуть меньше насыщенности, холоднее тени, лёгкий подъём чёрного,
// виньетка и очень мелкое зерно. Всё регулируется из инспектора узла Post.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.85;
uniform float saturation : hint_range(0.0, 1.5) = 0.85;
uniform float contrast : hint_range(0.5, 1.5) = 1.04;
uniform float lift : hint_range(0.0, 0.1) = 0.015;
uniform float coolness : hint_range(0.0, 1.0) = 0.5;
uniform float vignette : hint_range(0.0, 1.0) = 0.12;
uniform float grain : hint_range(0.0, 0.05) = 0.006;
uniform float grain_speed : hint_range(0.0, 4.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 src = texture(screen_texture, SCREEN_UV).rgb;
	float luma = dot(src, vec3(0.2126, 0.7152, 0.0722));

	// Quiet, slightly desaturated palette.
	vec3 graded = mix(vec3(luma), src, saturation);

	// Gentle filmic contrast around mid-grey and a small black lift.
	graded = (graded - 0.5) * contrast + 0.5;
	graded = graded * (1.0 - lift) + lift * 0.55;

	// Cool the whole image, a little stronger in the shadows.
	float shadow_weight = 1.0 - smoothstep(0.05, 0.65, luma);
	float cool_weight = mix(0.55, 1.0, shadow_weight);
	vec3 cold_tint = vec3(0.88, 0.96, 1.09);
	graded *= mix(vec3(1.0), cold_tint, coolness * cool_weight);

	// Soft vignette.
	float d = distance(SCREEN_UV, vec2(0.5)) * 1.41421356;
	float vig = smoothstep(0.35, 1.0, d);
	graded *= 1.0 - vignette * vig;

	// Fine, slow grain.
	vec2 gp = SCREEN_UV * vec2(1920.0, 1080.0);
	gp += vec2(TIME * 37.0, TIME * 17.0) * grain_speed;
	graded += (hash(gp) - 0.5) * grain;

	graded = clamp(graded, 0.0, 1.0);
	COLOR = vec4(mix(src, graded, clamp(strength, 0.0, 1.0)), 1.0);
}
