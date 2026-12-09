shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "../space_fx_math.gdshaderinc"
uniform float amplitude = 0.085;
varying vec3 shell;
varying float impulse;

float wave(vec3 n,vec3 origin,float age) {
	float distance_to_hit = acos(clamp(dot(n,normalize(origin)),-1.0,1.0));
	float front = distance_to_hit - age*7.3;
	return step(0.0,age)*sin(front*13.0)*exp(-5.8*abs(front)-1.8*age);
}

void vertex() {
	shell = normalize(VERTEX);
	impulse = wave(shell,vec3(-0.6,0.45,0.8),phase-0.17)
		+wave(shell,vec3(0.7,0.2,0.72),phase-0.48)
		+wave(shell,vec3(-0.1,0.94,0.3),phase-0.68);
	VERTEX += shell*amplitude*(impulse+0.14*sin(shell.y*13.0+phase*24.0));
}

float cells(vec2 p) {
	vec2 spacing = vec2(1.0,1.73205);
	vec2 a = mod(p,spacing)-spacing*0.5;
	vec2 b = mod(p+spacing*0.5,spacing)-spacing*0.5;
	vec2 cell = abs(dot(a,a)<dot(b,b)?a:b);
	float border = 0.5-max(cell.x,dot(cell,vec2(0.5,0.866025)));
	return 1.0-smoothstep(0.012,0.028+min(fwidth(p.x),0.13),border);
}

void fragment() {
	vec3 n = normalize(shell);
	vec3 weight = pow(abs(n),vec3(7.0));
	weight /= max(0.001,weight.x+weight.y+weight.z);
	float lattice = dot(weight,vec3(cells(n.yz*7.0),cells(n.zx*7.0),cells(n.xy*7.0)));
	float rim = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.3);
	float flash = min(1.0,abs(impulse)*2.2);
	float latitude = exp(-40.0*abs(n.y+0.94-1.90*phase));
	ALBEDO = tint.rgb*(0.3+rim+0.46*lattice+flash) + vec3(0.78,0.93,1.0)*(flash*0.72+latitude*0.44);
	ALPHA = tint.a*clamp(0.055+rim*0.72+lattice*(0.13+0.55*flash)+flash*0.49+latitude*0.27,0.0,1.0);
}
