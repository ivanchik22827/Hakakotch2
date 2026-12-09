shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 fire_color : source_color = vec4(1.0, 0.32, 0.065, 1.0);
uniform vec4 smoke_color : source_color = vec4(0.33, 0.30, 0.29, 1.0);
uniform float phase = 0.0;
uniform float flash_intensity = 0.0;
uniform float stylization = 0.42;
uniform vec4 lobes[8];

const vec3 HALF_BOX = vec3(2.8, 2.07, 2.8);
const int STEPS = 44;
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

vec4 burst_sample(vec3 p, float heat_window, float smoke_window, float flash) {
	float shell = -2.0;
	for (int i = 0; i < 8; i++) {
		vec4 lobe = lobes[i];
		vec3 offset = (p - lobe.xyz) * vec3(1.0, 0.88, 1.0);
		float body = lobe.w - length(offset);
		float seam = max(0.13 - abs(shell - body), 0.0) / 0.13;
		shell = max(shell, body) + seam * seam * 0.0325;
	}
	float flash_shell = 0.63 + min(phase, 0.10) * 3.4 - length((p - vec3(0.0, 0.45, 0.0)) * vec3(0.85, 1.0, 0.85));
	if (shell < -0.29 && (flash < 0.007 || flash_shell < -0.36)) {
		return vec4(0.0);
	}
	vec3 flow = p * vec3(3.25, 3.0, 3.25) - vec3(0.0, phase * 3.45, 0.0);
	float curls = noise3(flow);
	float detail = noise3(flow * 2.38 + vec3(4.0, -phase * 2.0, 1.3));
	float rolled = shell + (curls - 0.5) * 0.52 + (detail - 0.5) * 0.15;
	float edge = mix(0.25, 0.095, stylization);
	float floor_fade = smoothstep(0.015, 0.18, p.y);
	float hot_field = rolled + (0.89 - p.y) * 0.14 - phase * 0.82;
	float fire = smoothstep(-edge * 0.45, 0.20, hot_field) * heat_window * 12.0 * fire_color.a;
	float white_core = 22.0 * flash * smoothstep(-0.21, 0.21, flash_shell) * fire_color.a;
	float smoke = smoothstep(-0.07, edge + 0.15, rolled) * smoke_window * 5.6 * smoke_color.a;
	float hot = smoothstep(-0.015, 0.24, hot_field + curls * 0.12) * (1.0 - smoothstep(0.11, 0.33, phase));
	vec3 rim = fire_color.rgb * vec3(0.91, 0.53, 0.43);
	vec3 flame = mix(rim, mix(fire_color.rgb, vec3(1.24, 0.96, 0.54), 0.85), hot);
	float body_light = smoothstep(0.15, 0.84, curls) * 0.72 + smoothstep(0.1, 2.95, p.y + p.x * 0.38) * 0.46;
	vec3 ash = smoke_color.rgb * (0.43 + body_light);
	ash += fire_color.rgb * max(0.0, 0.92 - p.y * 0.47) * heat_window * 0.39;
	return vec4(flame * fire + vec3(1.6, 1.32, 0.88) * white_core + ash * smoke,
		fire + white_core + smoke) * floor_fade;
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

	float heat_window = (1.0 - smoothstep(0.08, 0.43, phase));
	float smoke_window = smoothstep(0.035, 0.30, phase) * (1.0 - smoothstep(0.55, 0.98, phase));
	float stride = (span - blocked) / float(STEPS);
	vec3 entry = back_face - ray * span + vec3(0.0, HALF_BOX.y, 0.0);
	vec3 color_sum = vec3(0.0);
	float opacity = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = entry + ray * (float(i) + 0.5) * stride;
		vec4 sample_value = burst_sample(p, heat_window, smoke_window, flash_intensity);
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
