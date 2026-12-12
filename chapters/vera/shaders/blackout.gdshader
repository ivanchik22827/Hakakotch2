shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float t = progress;
	// A brief recovery of focus before peripheral vision collapses.
	float loss = smoothstep(0.0, 1.0, t) + 0.16 * exp(-pow(abs(t - 0.29) * 11.0, 2.0));
	vec2 p = SCREEN_UV - vec2(0.5, 0.53);
	float radius = length(p * vec2(1.04, 1.35));
	float blink = smoothstep(0.52, 0.94, t);
	vec2 uv = SCREEN_UV - p * loss * 0.075;
	uv.y += loss * (0.009 * sin(t * 11.0) + 0.035 * p.x);
	float blur = loss * (2.4 + 4.0 * radius);
	vec3 col = textureLod(scene, uv, blur).rgb;
	col = mix(col, textureLod(scene, uv + vec2(0.014, -0.004) * loss, blur).rgb, 0.32 * loss);
	col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))) * vec3(0.84, 0.91, 1.0), loss * 0.85);
	float edge = radius + blink * abs(p.y) * 2.2;
	float aperture = mix(1.15, -0.34, loss);
	float visibility = 1.0 - smoothstep(aperture - 0.27, aperture + 0.28, edge);
	COLOR = vec4(col * visibility * (1.0 - 0.45 * loss), 1.0);
}
