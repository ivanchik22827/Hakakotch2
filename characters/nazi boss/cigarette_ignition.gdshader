shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
instance uniform float flame = 0.;
instance uniform float ember = 0.;
instance uniform float phase = 0.;
void vertex(){
	vec3 v=MODELVIEW_MATRIX[3].xyz;
	v.xy+=VERTEX.xy;
	POSITION=PROJECTION_MATRIX*vec4(v,1.);
}
void fragment(){
	vec2 p=vec2(UV.x-0.5,0.5-UV.y);
	float halo=exp(-dot(p,p)*86.);
	float f=0.93+0.07*sin(phase*52.);
	float y=p.y/f;
	float x=p.x-y*(0.15*sin(phase*22.+y*8.)+0.07*sin(phase*38.));
	float d=length(vec2(x/(0.079-0.12*clamp(y,0.,0.4)),(y-0.095)/0.273));
	float tongue=(1.-smoothstep(0.4,1.25,d))*smoothstep(-0.08,0.02,y);
	vec3 glow=vec3(1.,0.18,0.025)*halo*(0.24*ember+flame);
	ALBEDO=glow+flame*tongue*vec3(2.6,1.1,0.15);
	ALPHA=1.;
}
