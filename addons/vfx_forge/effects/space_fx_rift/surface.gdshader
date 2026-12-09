shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "../space_fx_math.gdshaderinc"
uniform float split = 0.32;

uniform float delay = 0.0;
void vertex() {
	float arrival = delay + UV.y*0.17;
	float snap = smoothstep(arrival,arrival+0.095,phase) * (1.0-smoothstep(0.66+UV.y*0.10,0.90+UV.y*0.07,phase));
	float lip = 2.0*UV.x-1.0;
	float teeth = 0.69+0.24*abs(sin(UV.y*38.0))+0.07*sin(UV.y*90.0+phase*9.0);
	VERTEX.x += lip*pow(max(sin(UV.y*PI),0.0),0.72)*teeth*(0.012+split*snap);
	VERTEX.z += (1.0-abs(lip))*(-0.16)*snap;
}

void fragment() {
	float d = abs(UV.x*2.0-1.0);
	float cut = smoothstep(0.82,0.98,d);
	float afterimage = exp(-17.0*abs(d-0.68));
	float echo = trace(d*4.0+grain(vec2(UV.y*16.0,phase*3.0)),0.028);
	ALBEDO = vec3(0.016,0.007,0.030) + tint.rgb*(0.09*d+afterimage*0.9+echo*0.22*d) + cut*vec3(1.3,0.95,1.15);
	float age = phase-delay-UV.y*0.17;
	float fracture = exp(-18.0*max(0.0,age));
	ALBEDO += vec3(0.75,0.55,0.84)*fracture*(0.25+cut);
	ALPHA = tint.a*smoothstep(0.0,0.025,age);
}
