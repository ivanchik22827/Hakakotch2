shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "../space_fx_math.gdshaderinc"
uniform float lane;
uniform bool fragment_chip = false;
varying vec3 local_pos;
varying vec3 facet;

void vertex() {
	local_pos = VERTEX;
	facet = NORMAL;
	float release = smoothstep(0.12+lane*0.52,0.49+lane*0.49,phase);
	if (fragment_chip) {release = 0.0;}
	VERTEX.x += release*(0.5+VERTEX.y)*0.92;
	VERTEX.y += release*0.16;
}

void fragment() {
	float n = grain(floor(local_pos.xy*19.0+local_pos.z*5.0)*0.36);
	float order = lane*0.52 + 0.11 + (0.5-local_pos.y)*0.29 + n*0.065;
	float remain = order-phase;
	if (remain < -0.033 && !fragment_chip) {discard;}
	float ash = smoothstep(-0.033,0.0,remain);
	float front = exp(-42.0*abs(remain));
	float bars = trace(local_pos.y*7.0+lane*2.0,0.026);
	float grain_mask = grain(local_pos.xy*7.0+local_pos.z*2.0);
	float face = 0.48 + 0.32*facet.y+0.20*facet.z;
	vec3 basalt = mix(vec3(0.14,0.20,0.26),vec3(0.46,0.53,0.57),0.32+0.44*grain_mask)*face;
	ALBEDO = basalt + tint.rgb*(bars*0.12+front*1.55) + front*front*vec3(1.0,0.94,0.77);
	ALPHA = ash*tint.a;
	if (fragment_chip) {
		ALBEDO = mix(tint.rgb, vec3(0.9,0.97,0.8),0.32+0.27*facet.y);
		ALPHA = tint.a;
	}
}
