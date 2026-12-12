shader_type canvas_item;
render_mode unshaded;

// Three virtual lenses, rendered directly in the channel's own coordinates.
uniform vec3 ink;
uniform vec3 hover;
uniform vec3 contact;
uniform float angle;
uniform float shift;
uniform float press;

float box(vec2 p, vec2 h, float r) {
	vec2 d = abs(p)-h+r;
	return length(max(d,vec2(0.))) + min(max(d.x,d.y),0.)-r;
}

float band(float x, float a) {
	return 1.0-smoothstep(a-.65,a+.65,abs(x));
}

vec4 lens(vec2 p, float d, float height, float over, float lock) {
	// A distinct rear surface, a refracted edge and a lit inner face.
	float top = clamp(.48 - .47*p.y - .26*p.x,0.,1.);
	vec3 bright = mix(ink,vec3(1.),.44);
	vec3 rgb = mix(vec3(.032,.086,.16),ink,.08+.18*top+.11*over+.16*lock);
	rgb += bright*(.12+.14*over)*smoothstep(.05,.97,top);
	rgb += ink*.20*exp(-abs(d+6.)*.29);
	rgb += bright*.19*exp(-abs(p.y+.53-.15*p.x+.19*p.x*p.x)*4.5);
	rgb += bright*band(d+1.6,1.)*(.25+.68*top);
	rgb += ink*band(d+6.,.6)*.41;
	vec3 side = ink*(.12+.26*abs(p.x));
	float edge = 1.-smoothstep(-.8,.8,d-max(0.,p.y)*height);
	float shadow = exp(-max(0.,d-4.*p.y)*.13)*.44;
	return vec4(mix(side,rgb,1.-smoothstep(-.85,.85,d)),max(edge,shadow));
}

void fragment() {
	vec2 point = UV*vec2(680.,210.);
	vec2 p = point-vec2(82.,125.);
	vec4 col;
	if (point.x<172.) {
		float rad = length(p);
		float a = atan(p.x,-p.y+.001)-angle;
		col = lens(p/52.,rad-52.,6.,hover.x,contact.x);
		float flutes = smoothstep(.2,.8,cos(a*32.));
		col.rgb += ink*flutes*band(rad-41.,2.8)*.58;
		col.rgb += ink*band(rad-35.,.75)*.6;
		float needle = length(vec2(p.x*cos(angle)+p.y*sin(angle),
			max(0.,abs(p.x*sin(angle)-p.y*cos(angle)-35.)-12.)));
		col.rgb += (ink+.25)*band(needle,2.7);
		col.rgb += ink*.35*exp(-needle*.17);
	} else if (point.x<528.) {
		p = point - vec2(348.+shift,125.);
		float d = box(p,vec2(17.,31.),12.);
		col = lens(p/vec2(17.,31.),d,4.,hover.y,contact.y);
		col.rgb += (ink+.32)*band(p.x,1.8)*band(p.y,19.);
	} else {
		p = point-vec2(604.,122.+press*5.);
		float d = box(p,vec2(52.,31.)*(1.-press*.045),22.);
		col = lens(p/vec2(52.,31.),d,7.-press*5.,hover.z+press,contact.z);
	}
	COLOR = col;
}
