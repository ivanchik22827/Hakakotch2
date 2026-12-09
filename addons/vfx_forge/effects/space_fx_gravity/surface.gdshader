shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "../space_fx_math.gdshaderinc"
uniform float shear = 2.4;
uniform bool lensed = false;

void fragment() {
	float a = UV.x * TAU;
	float r = UV.y;
	float orbital = a + shear*log(0.4+r) - phase*(7.0-3.5*r);
	vec2 flow = vec2(cos(orbital),sin(orbital));
	float eddy = grain(flow*5.0+vec2(r*3.5,phase*1.6));
	float braid = 0.5+0.5*sin(TAU*(r*9.0+eddy*1.4)+orbital*3.0);
	float doppler = 0.55+0.45*cos(a-0.4);
	float heat = (0.32+0.68*braid)*(1.0-0.65*r)*(0.55+doppler);
	vec3 light = mix(tint.rgb*0.38,vec3(1.0,0.90,0.68),clamp(heat,0.0,1.0));
	if (lensed) {
		float stream = trace(r*2.6+0.23*sin(a*3.0-phase*5.0),0.10);
		heat = (0.25+0.75*stream)*(0.62+0.38*braid)*(1.0-0.45*r);
		light = mix(tint.rgb,vec3(1.0,0.92,0.77),heat);
	}
	ALBEDO = light*(0.45+1.4*heat);
	ALPHA = tint.a*smoothstep(0.0,0.055,r)*(1.0-smoothstep(0.64,1.0,r))*(0.3+0.7*clamp(heat,0.0,1.0));
}
