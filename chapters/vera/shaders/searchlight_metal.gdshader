shader_type spatial;
uniform vec3 enamel : source_color = vec3(0.235,0.255,0.205);
float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.54);
}
void fragment(){
	vec2 p = UV * vec2(720.0,340.0);
	float grit = grain(floor(p));
	float fleck = grain(floor(p / 3.0)) * 0.55 + grit * 0.45;
	float scuff = smoothstep(0.83,0.99,fleck);
	float brush = grain(floor(p * vec2(0.04,1.0)));
	float seam = 1.0 - smoothstep(0.002,0.006,abs(fract(UV.x*8.0)-0.5));
	ALBEDO = mix(enamel*(0.75+brush*0.27+grit*0.19),vec3(0.22,0.15,0.085),scuff) * (1.0-0.48*seam);
	METALLIC = 0.46 + scuff*0.45;
	ROUGHNESS = 0.55 + grit*0.18 - scuff*0.35;
}
