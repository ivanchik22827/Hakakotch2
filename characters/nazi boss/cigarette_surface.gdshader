shader_type spatial;

instance uniform float heat = 0.0;
instance uniform float burn = 0.0;
varying vec3 local_pos;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031,0.1030,0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 a = floor(p);
	vec3 s = smoothstep(vec3(0.), vec3(1.), fract(p));
	return mix(mix(mix(hash(a),hash(a+vec3(1,0,0)),s.x),
		mix(hash(a+vec3(0,1,0)),hash(a+vec3(1,1,0)),s.x),s.y),
		mix(mix(hash(a+vec3(0,0,1)),hash(a+vec3(1,0,1)),s.x),
		mix(hash(a+vec3(0,1,1)),hash(a+vec3(1,1,1)),s.x),s.y),s.z);
}

void vertex() {
	local_pos = VERTEX;
	float end = smoothstep(0.027,0.031,VERTEX.y);
	VERTEX.y += end * burn * (0.00125 * (grain(VERTEX*1400.)-0.5) - 0.001);
}

void fragment() {
	// Local millimetres keep the end cap and side wall continuous.
	vec3 p = local_pos*1000.;
	float y = p.y+31.;
	float pulp = grain(p*vec3(7.,3.,7.));
	float fleck = grain(p*2.7)*0.72 + pulp*0.28;
	float stripe = sin(13.*y+0.45*fleck);
	vec3 paper = vec3(0.80,0.745,0.62)*(0.88+0.2*pulp+0.039*stripe);
	vec3 cork = mix(vec3(0.245,0.077,0.016),vec3(0.65,0.32,0.09),fleck);
	cork += vec3(0.32,0.24,0.14)*smoothstep(0.59,0.73,fleck);
	float band = 1.0-smoothstep(0.16,0.25,abs(y-17.5));
	vec3 base = mix(cork,paper,smoothstep(16.3,16.45,y));
	base = mix(base,vec3(0.54,0.29,0.06),band);
	float coal = grain(p*1.7)*0.6+grain(p*4.2)*0.4;
	float edge = y + (grain(p*0.78)-0.5)*2.4 + coal - 62. + burn*5.5;
	float charred = smoothstep(-1.65,-0.15,edge);
	float ash = smoothstep(0.1,2.2,edge + 1.5*coal);
	vec3 cinder = mix(vec3(0.022,0.008,0.004),vec3(0.43,0.39,0.36)*coal,ash);
	base = mix(base,cinder,charred);
	if (y>61.98 && burn<0.01) { base = vec3(0.2,0.071,0.013)*fleck; }
	float fire = smoothstep(-0.8,0.04,edge)*(1.-0.88*ash);
	fire += smoothstep(0.49,0.72,coal)*ash;
	EMISSION = vec3(1.0,0.063+heat*0.079,0.009)*fire*heat*(2.1+heat*2.5);
	ALBEDO = base;
	METALLIC = 0.55*band;
	ROUGHNESS = 0.82-0.42*band+0.09*pulp;
	SPECULAR = 0.25;
}
