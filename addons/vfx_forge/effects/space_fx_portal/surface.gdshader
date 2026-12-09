shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "../space_fx_math.gdshaderinc"
uniform float turns = 1.7;
uniform bool collar = false;

void fragment() {
	float a = UV.x;
	float r = UV.y;
	if (collar) {
		float plate = fract(a*12.0-phase*0.8);
		if (plate < 0.085) {discard;}
		float bevel = sin(PI*r);
		float glyph = trace(a*96.0-phase*6.4,0.083)*smoothstep(0.3,0.5,r);
		vec3 brass = mix(vec3(0.12,0.055,0.028),vec3(0.9,0.53,0.21),bevel);
		ALBEDO = brass*(0.38+0.62*abs(cos(a*TAU*2.0))) + glyph*vec3(1.0,0.83,0.52);
	} else {
		vec2 polar = vec2(cos(a*TAU),sin(a*TAU));
		float twist = a*6.0 + turns*log(max(0.05,r)) - phase*4.0;
		float fog = grain(polar*3.6 + vec2(r*5.0,phase*3.0));
		float silk = trace(twist+0.46*fog,0.035);
		float fibers = trace(twist*4.0+1.8*fog,0.023) * (0.25+0.75*fog);
		float gate = pow(r,1.8);
		float lip = exp(-55.0*(1.0-r));
		vec2 cell = polar*r*38.0;
		float stars = step(0.94,hash21(floor(cell))) * exp(-22.0*dot(fract(cell)-0.5,fract(cell)-0.5));
		ALBEDO = vec3(0.009,0.013,0.051) + tint.rgb*(gate*(0.16+0.60*fog+silk+0.44*fibers)+lip*1.8) + vec3(0.76,0.87,1.0)*(stars*(1.0-r)+lip*0.5);
	}
	ALPHA = tint.a;
}
