shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.31, 0.69, 1.0, 1.0);
uniform float phase = 0.0;
uniform float leader_fraction = 0.27;
uniform float strength = 1.0;

float bell(float x) {
	return exp(-x * x);
}

void fragment() {
	float after = max(0.0, (phase - leader_fraction) / (1.0 - leader_fraction));
	float fire = smoothstep(leader_fraction - 0.014, leader_fraction + 0.027, phase);
	float tail = 1.0 - smoothstep(0.07, 1.0, after);
	float peak = fire * exp(-10.0 * after);
	float body = fire * tail;
	float arrival = smoothstep(0.0, leader_fraction, phase);
	float flicker = 0.93 + 0.07 * cos(phase * 75.0 + UV.x * 12.0);

	float edge = abs(UV.y * 2.0 - 1.0);
	float halo = pow(1.0 - edge, 2.5);
	float core = 1.0 - smoothstep(0.03, 0.27, edge);
	float energy;
	float white;
	// Vertex color selects the stroke: channel, branch, contact flash or contact spark.
	if (COLOR.r < 0.17) {
		float behind = 1.0 - smoothstep(arrival - 0.052, arrival, UV.x);
		float tip = bell((UV.x - arrival) * 18.0);
		float leader = smoothstep(0.0, 0.075, phase) * (1.0 - fire);
		energy = leader * (behind * (0.13 * halo + 0.29 * core) + 0.30 * tip * halo)
			+ (0.65 * halo + 0.75 * core) * (0.58 * body + 0.80 * peak) * flicker;
		white = core * (0.25 * body + 0.72 * peak);
	} else if (COLOR.r < 0.50) {
		float reach = smoothstep(0.0, 0.19, after);
		float evaporate = 1.0 - smoothstep(0.06, 0.58, after);
		float growth = 1.0 - smoothstep(reach - 0.15, reach + 0.02, UV.x);
		energy = (0.56 * halo + 0.42 * core) * growth * evaporate * fire * (1.0 - UV.x * 0.75);
		white = core * peak * 0.31;
	} else {
		float receiver = COLOR.g;
		float launch = mix(leader_fraction * 0.74, leader_fraction, receiver);
		float age = max(0.0, (phase - launch) / (1.0 - launch));
		float contact = smoothstep(launch - 0.025, launch + 0.02, phase);
		float flash = contact * exp(-9.0 * age);
		float linger = contact * (1.0 - smoothstep(0.15, 0.83, age));
		if (COLOR.r < 0.84) {
			vec2 position = UV * 2.0 - 1.0;
			float r = length(position);
			float spot = exp(-r * r * 31.0);
			float atmosphere = exp(-r * r * 6.0);
			float ring_radius = 0.19 + 0.58 * smoothstep(0.0, 0.57, age);
			float ring = bell((r - ring_radius) * 20.0);
			float star = exp(-min(abs(position.x), abs(position.y)) * 26.0) * exp(-r * 4.2);
			float charge = smoothstep(0.0, launch, phase) * (1.0 - contact) * (1.0 - receiver);
			energy = (1.3 * spot + 0.48 * atmosphere + 0.43 * star) * flash
				+ (0.23 * ring + 0.18 * atmosphere) * linger + 0.19 * charge * atmosphere;
			energy *= 1.0 - smoothstep(0.77, 1.0, r);
			white = clamp((spot + star * 0.52) * flash, 0.0, 0.97);
		} else {
			float spark_tip = age * (2.0 + COLOR.b * 2.6);
			float head = bell((UV.x - spark_tip) * 4.1);
			float streak = 1.0 - smoothstep(spark_tip - 0.08, spark_tip + 0.12, UV.x);
			energy = (halo * streak * 0.44 + core * head) * linger * exp(-age * 4.0);
			white = core * head * contact * 0.68;
		}
	}
	ALBEDO = mix(tint.rgb, vec3(0.90, 0.97, 1.0), clamp(white * sqrt(strength), 0.0, 1.0));
	ALPHA = energy * COLOR.a * tint.a * strength;
}
