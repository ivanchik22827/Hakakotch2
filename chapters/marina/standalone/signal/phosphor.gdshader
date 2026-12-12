shader_type canvas_item;
render_mode unshaded, blend_add;

// Each trace is a four-lobed polar wave viewed through a tilted plane.
// Inverting the projection per pixel keeps the phosphor threads sharp at any scale.
uniform vec3 tuning[3];
uniform vec3 tint[3];
uniform float lock_in;
uniform float clock;
const float R = 264.0;

float glow(float d, float width) {
	return 1.0 / (1.0 + d*d / (width*width));
}

vec3 trace(vec2 p, vec3 pose, vec3 ink, float phase) {
	float c = cos(pose.x);
	float s = sin(pose.x);
	vec2 q = p;
	float tilt = pose.y * 0.85;
	float depth = 1.0 - pose.z * 0.155;
	float denom = max(0.13, cos(tilt) - q.y * sin(tilt) / 1710.0);
	q.y *= depth / denom;
	float z = depth + q.y * sin(tilt) / 1710.0;
	q.x *= z;
	q = mat2(vec2(c,-s), vec2(s,c)) * q;
	float a = atan(q.x, -q.y + 0.0001);
	float r = length(q);
	float ripple = sin(4.0*a + phase + clock*1.6);
	float radius = R * (0.68 + 0.32*cos(4.0*a));
	float d = r - radius;
	float aa = max(0.9, length(vec2(dFdx(d),dFdy(d))) * 0.82);
	float head = pow(max(0.0,cos(a - clock*1.28 - phase)), 42.0);
	float brightness = clamp(1.13 - (z - 0.93)*1.3, 0.5, 1.55);
	float line = glow(d, aa * 1.15);
	float sheath = glow(d,7.0) * 0.26 + glow(d,19.0) * 0.14;
	float width = (0.5+0.5*ripple) * 13.0 + 5.0;
	float wire = glow(d+width,aa*0.58) + 0.45*glow(d-width*.46,aa*.52);
	float filaments = glow(d + width*0.55, width*.38) *
			(0.14+0.055*cos(2.4*d + a*12.0 - clock*3.0));
	vec3 light = ink*(line + wire*0.66 + sheath + filaments);
	light += vec3(.44,.49,.52)*line*line + head*(ink + 0.3)*glow(d,4.0);
	return light * brightness * (0.92+lock_in*.23);
}

void fragment() {
	vec2 p = (UV-.5)*vec2(688.,676.);
	float r = length(p);
	vec3 rgb = vec3(0.);
	for(int i=0;i<3;i++) {
		rgb += trace(p,tuning[i],tint[i],float(i)*2.0944);
	}
	float pulse = 0.85 + 0.15*sin(clock*3.0);
	rgb += vec3(.42,.81,1.)*(glow(r,6.)*1.7 + glow(r,30.)*.28 +
			glow(p.y,1.1)*glow(p.x,32.)*.55)*pulse;
	rgb += vec3(.56,.91,1.) * glow(r-lock_in*365.,5.) * lock_in * (1.-smoothstep(.72,1.,lock_in));
	COLOR = vec4(rgb * (1.-smoothstep(290.,304.,r)),1.);
}


