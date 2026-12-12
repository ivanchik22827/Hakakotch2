shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 trail[32];
uniform float fraction;
uniform float phase;
uniform float age;
uniform float extinguished;
varying float h;
varying float curl;
varying float stretch;

void vertex() {
	// Move soft overlapping wisps up from the past positions of the ember.
	h = float(INSTANCE_ID)/95.;
	float sample_at = max(0., h*30.-fraction);
	int i = int(sample_at);
	vec3 center = mix(trail[i],trail[i+1],fract(sample_at));
	vec2 drift = (VIEW_MATRIX * vec4(trail[i+1]-trail[i],0.)).xy;
	stretch = smoothstep(0.015,0.14,length(drift));
	float flow = h*12.-phase*3.5;
	curl = sin(flow*1.9+phase*0.9);
	center.y += h*0.46;
	float strand = float(INSTANCE_ID%2)*2.-1.;
	center.x += h*(0.07+0.057*sin(flow*0.58)+0.027*curl);
	center.x += strand*h*0.036*sin(flow*1.14+phase);
	center.z += h*0.038*cos(flow*0.83);
	vec3 pos = (VIEW_MATRIX*vec4(center,1.)).xyz;
	float size = 0.031+0.205*h;
	vec2 along = normalize(drift+vec2(0.,0.023));
	vec2 across = vec2(along.y,-along.x);
	pos.xy += across*(UV.x-0.5)*size*(0.44+0.13*curl+0.13*strand)
		+ along*(UV.y-0.5)*(size+1.54*length(drift));
	POSITION = PROJECTION_MATRIX*vec4(pos,1.);
}
void fragment() {
	vec2 p = (UV-0.5)*2.;
	float r = dot(p,p);
	float wisp = exp(-r*5.5)*(1.-smoothstep(0.55,1.,r));
	float density = (0.095+curl*0.024)/(1.+h*6.)*(1.-0.8*stretch);
	ALBEDO = vec3(0.55,0.61,0.69);
	float life = smoothstep(0.,0.23,age-h*1.5) * smoothstep(-0.14,0.0,h*1.5-extinguished);
	ALPHA = wisp*density*pow(1.-h,1.4)*smoothstep(0.,0.04,h)*life;
}
