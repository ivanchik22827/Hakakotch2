shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "../space_fx_math.gdshaderinc"

void fragment() {
	float rib = abs(2.0*UV.x-1.0);
	float spine = exp(-19.0*rib);
	float vein = trace(UV.y*7.5-rib*1.4,0.028);
	float sap = pow(0.5+0.5*cos(TAU*(UV.y-phase*2.5)),4.0);
	float edge = smoothstep(0.82,1.0,rib);
	vec3 lamina = mix(vec3(0.19,0.028,0.12),tint.rgb,0.28+0.47*UV.y);
	ALBEDO = lamina + vec3(1.0,0.67,0.24)*(spine+vein*0.46)*(0.64+sap) + tint.rgb*edge*0.95;
	ALPHA = (0.72+0.28*max(edge,spine))*tint.a;
}
