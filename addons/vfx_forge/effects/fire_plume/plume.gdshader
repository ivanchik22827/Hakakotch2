shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 fire_color : source_color = vec4(1.0, 0.32, 0.065, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.33, 0.30, 0.29, 1.0);
uniform float phase = 0.0;
uniform float stylization = 0.42;
uniform float smoke_density = 0.88;

const vec3 HALF_BOX = vec3(1.5, 1.75, 1.5);
const int STEPS = 40;
varying vec3 back_face;
varying flat vec3 eye_local;
varying flat vec3 forward_local;

void vertex() {
	mat4 view_to_local = inverse(MODELVIEW_MATRIX);
	back_face = VERTEX;
	eye_local = view_to_local[3].xyz;
	forward_local = normalize(-view_to_local[2].xyz);
}

float hash_cell(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.27, 0.43));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash_cell(i), hash_cell(i + vec3(1, 0, 0)), f.x),
			mix(hash_cell(i + vec3(0, 1, 0)), hash_cell(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash_cell(i + vec3(0, 0, 1)), hash_cell(i + vec3(1, 0, 1)), f.x),
			mix(hash_cell(i + vec3(0, 1, 1)), hash_cell(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec2 swirl(float angle) {
	return vec2(cos(angle), sin(angle));
}

float smoke_billows(vec3 p) {
	float lift = smoothstep(0.04, 1.0, phase);
	float density = 0.0;
	// Three distinct rolls share the updraft, then spread and decelerate.
	for (int i = 0; i < 3; i++) {
		float roll = float(i);
		float age = clamp((phase - 0.035 - roll * 0.12) / 0.81, 0.0, 1.0);
		float rise = 1.0 - (1.0 - age) * (1.0 - age);
		vec3 center = vec3(0.0, 0.55 + 2.17 * rise, 0.0);
		center.xz = swirl(roll * 2.4 + lift * 1.2) * (0.1 + 0.38 * rise);
		vec3 radius = vec3(0.31 + 0.42 * age, 0.32 + 0.31 * age, 0.31 + 0.42 * age);
		float shell = 1.0 - length((p - center) / radius);
		float weight = smoothstep(0.0, 0.19, age) * (1.0 - smoothstep(0.63, 1.0, age));
		density = max(density, (shell + 0.15) * weight);
	}
	return density;
}

vec4 plume_sample(vec3 p, float drive, float crown, float smoke_fade) {
	float smoke_shell = smoke_billows(p);
	float height = p.y / crown;
	vec2 stem = swirl(phase * 13.0 - p.y * 2.9) * (0.10 * max(p.y, 0.0));
	float upper = smoothstep(0.32, 0.88, height);
	float radius = mix(0.52, 0.17, clamp(height, 0.0, 1.0));
	radius *= 0.57 + 0.43 * drive;
	float flame_shell = radius - length(p.xz - stem);
	vec2 split = swirl(phase * 7.0 + p.y * 1.5) * 0.33 * upper;
	float tongue = radius * 0.76 - length(p.xz - stem + split);
	flame_shell = max(flame_shell, tongue - (1.0 - upper) * 0.13);
	if (smoke_shell < 0.015 && (drive < 0.001 || height > 1.2 || flame_shell < -0.28)) {
		return vec4(0.0);
	}

	vec3 advected = p * vec3(3.5, 2.6, 3.5) - vec3(0.0, phase * 9.2, 0.0);
	float rolls = noise3(advected);
	float detail = noise3(advected * 2.46 + vec3(5.1, phase * -2.8, 1.3));
	float turbulence = rolls * 0.73 + detail * 0.27 - 0.5;
	float flame_shape = flame_shell + turbulence * (0.45 + height * 0.25)
		+ 0.07 * sin(11.0 * p.y - 41.0 * phase + rolls * 5.0);
	float flame_cap = 1.0 - smoothstep(0.72, 1.10, height + turbulence * 0.58);
	float edge = mix(0.17, 0.067, stylization);
	float heat = smoothstep(-edge, 0.14, flame_shape) * flame_cap
		* smoothstep(0.0, 0.11, p.y);
	float flame = heat * 10.0 * drive * fire_color.a;
	float smoke = smoothstep(0.055, mix(0.53, 0.33, stylization), smoke_shell + turbulence * 0.83)
		* (1.0 - smoothstep(3.15, 3.47, p.y)) * smoothstep(0.04, 0.4, p.y)
		* 4.3 * smoke_fade * smoke_density * smoke_color.a * (1.0 - 0.77 * heat * drive);
	float hot = smoothstep(mix(0.36, 0.52, stylization), 0.91, heat);
	hot *= mix(1.0, 0.66, upper);
	vec3 flame_rgb = mix(fire_color.rgb * 0.52, mix(fire_color.rgb, vec3(1.0), 0.72), hot);
	flame_rgb *= 1.05 + hot * 0.43;
	float rim = (1.0 - smoothstep(0.1, 0.7, smoke_shell)) * (0.48 + rolls * 0.52);
	float light_leak = drive * exp(-p.y * 0.86) * rim;
	vec3 smoke_rgb = smoke_color.rgb * (0.48 + rolls * 0.9 + rim * 0.42)
		+ fire_color.rgb * light_leak * 0.40;
	return vec4(flame_rgb * flame + smoke_rgb * smoke, flame + smoke);
}

void fragment() {
	bool orthographic = abs(PROJECTION_MATRIX[3][3]) > 0.5;
	vec3 ray = orthographic ? forward_local : normalize(back_face - eye_local);
	vec3 inverse_ray = 1.0 / mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), ray))
		/ max(abs(ray), vec3(0.00001));
	// Measure backwards from the visible rear face to the entry point.
	vec3 distance_to_entry = max((back_face + HALF_BOX) * inverse_ray,
		(back_face - HALF_BOX) * inverse_ray);
	float span = min(distance_to_entry.x, min(distance_to_entry.y, distance_to_entry.z));
	if (!orthographic) {
		span = min(span, length(back_face - eye_local));
	}
	vec4 depth_view;
	float depth = texture(scene_depth, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
#else
	depth_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	float scene_z = depth_view.z / depth_view.w;
	float view_z_per_unit = (VIEW_MATRIX * MODEL_MATRIX * vec4(ray, 0.0)).z;
	float blocked = max(0.0, (scene_z - VERTEX.z) / max(-view_z_per_unit, 0.00001));
	if (span <= blocked) {
		discard;
	}

	float ignite = smoothstep(0.0, 0.14, phase);
	float drive = ignite * (1.0 - smoothstep(0.45, 0.72, phase));
	float crown = 0.39 + 1.72 * pow(drive, 0.73);
	crown += drive * (0.16 * sin(phase * 26.0) + 0.11 * sin(phase * 49.0));
	float smoke_fade = 1.0 - smoothstep(0.76, 1.0, phase);
	float stride = (span - blocked) / float(STEPS);
	vec3 entry = back_face - ray * span + vec3(0.0, HALF_BOX.y, 0.0);
	vec3 color_sum = vec3(0.0);
	float opacity = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = entry + ray * (float(i) + 0.5) * stride;
		vec4 sample_value = plume_sample(p, drive, crown, smoke_fade);
		float alpha = 1.0 - exp(-sample_value.a * stride);
		color_sum += sample_value.rgb * (alpha * (1.0 - opacity) / max(sample_value.a, 0.0001));
		opacity += alpha * (1.0 - opacity);
		if (opacity > 0.985) {
			break;
		}
	}
	if (opacity < 0.002) {
		discard;
	}
	ALBEDO = color_sum / opacity;
	ALPHA = opacity;
}
