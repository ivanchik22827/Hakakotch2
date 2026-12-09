shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 surface_plane = vec4(0.0, 1.0, 0.0, 0.0);
uniform float radius = 3.0;
uniform float heat = 0.0;
uniform vec3 palette_gain = vec3(1.0);
uniform vec3 heat_gain = vec3(1.0);

varying vec3 world_vertex;
varying vec3 stone_vertex;

void vertex() {
	stone_vertex = VERTEX;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float clearance = dot(world_vertex, surface_plane.xyz) + surface_plane.w;
	if (clearance < 0.004) {
		discard;
	}
	float sediment = stone_vertex.y * 19.0 + 1.4 * stone_vertex.x + 2.4 * stone_vertex.z;
	sediment += sin(stone_vertex.y * 83.0 + stone_vertex.z * 19.0) * 0.65;
	float grain = 0.88 + 0.12 * sin(sediment) + 0.055 * sin(sediment * 3.6);
	ALBEDO = COLOR.rgb * grain * palette_gain;
	ROUGHNESS = 0.94;
	float seam = exp(-clearance / max(0.018, 0.065 * radius));
	EMISSION = vec3(1.0, 0.48, 0.115) * heat * heat_gain * (seam * 0.43 + 0.045);
}
