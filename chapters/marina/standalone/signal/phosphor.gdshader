shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec3 tuning[3];
uniform vec3 tint[3];
uniform float lock_in;
uniform float clock;
const float R = 264.0;

float glow(float d, float width) {
	return 1.0 / (1.0 + d*d / (width*width));
}

vec3 trace(vec2 p, vec3 pose, vec3 ink, float phase) {
	float a = 2.0*pose.x - 0.55;
	float c = cos(a), s = sin(a);
	vec2 q = mat2(vec2(c,-s),vec2(s,c))*p;
	float ratio = clamp(.34+.22*sin(pose.y*1.7),.12,.58);
	q.y /= ratio;
	float theta = atan(q.y,q.x+.0001);
	float radius = 247.0 + pose.z*48.0;
	float d = (length(q)-radius)/length(vec2(cos(theta),sin(theta)/ratio));
	float front = smoothstep(-.5,.5,sin(theta));
	float beam = glow(d,1.15+front*.65);
	float ticks = 1.-smoothstep(.06,.25,abs(sin(48.*theta)));
	float divs = ticks*smoothstep(-11.,-9.,d)*(1.-smoothstep(-2.,0.,d));
	float spot = length((vec2(abs(q.x),q.y)-vec2(radius,0.))*vec2(1.,ratio));
	float marker = 1.-smoothstep(7.,9.,spot);
	return ink*((beam+.22*glow(d,6.)+.64*divs)*(.54+.49*front)+marker+.25*glow(spot,14.));
}

void fragment() {
	vec2 p = (UV-.5)*vec2(688.,676.);
	float r = length(p);
	vec3 rgb = vec3(0.);
	for(int i=0;i<3;i++) {
		rgb += trace(p,tuning[i],tint[i],float(i)*2.0944);
	}
	float pulse = 0.85 + 0.15*sin(clock*3.0);
	rgb += vec3(1.,.73,.25)*(glow(r,6.)*1.7 + glow(r,30.)*.28 +
			glow(p.y,1.1)*glow(p.x,32.)*.55)*pulse;
	rgb += vec3(1.,.78,.31) * glow(r-lock_in*365.,5.) * lock_in * (1.-smoothstep(.72,1.,lock_in));
	COLOR = vec4(rgb * (1.-smoothstep(290.,304.,r)),1.);
}


