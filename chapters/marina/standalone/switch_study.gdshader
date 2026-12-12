shader_type canvas_item;
render_mode unshaded;
uniform float travel : hint_range(0,1) = 1.;
uniform float light : hint_range(0,1) = 1.;

float hash(vec2 p){
	vec3 t=fract(vec3(p.xyx)*.1031);
	t+=dot(t,t.yzx+33.33);
	return fract((t.x+t.y)*t.z);
}
float grain(vec2 p){
	vec2 f=fract(p), i=floor(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float box(vec2 p,vec2 b,float r){
	vec2 q=abs(p)-b+r;
	return min(max(q.x,q.y),0.)+length(max(q,0.))-r;
}
float fill(float d){return 1.-smoothstep(-.43,.43,d);}
float glint(float v,float r){return exp(-v*v/(r*r));}
vec3 steel(float n){
	return mix(vec3(.132,.157,.183),vec3(.84,.855,.83),clamp(n,0.,1.));
}
vec3 bevel(vec3 bg,vec2 p,vec2 b,float r,vec3 base,float w){
	float d=box(p,b,r);
	float slope=(box(p+vec2(.35,.63),b,r)-d);
	vec3 c=base+.025*grain(p*.54);
	c+=(-slope*.34+.03)*glint(d+w*.5,w*.48);
	c+=.13*glint(d+.6,.53);
	c-=.10*glint(d+w,.63);
	return mix(bg,c,fill(d));
}
vec3 screw(vec3 c,vec2 p){
	float r=length(p);
	c=mix(c,vec3(.085,.075,.07),fill(r-4.25));
	c=mix(c,steel(.44-.112*p.y-.053*p.x),fill(r-3.45));
	c+=.22*glint(r-3.35,.36)*smoothstep(-.5,2.,-p.y);
	vec2 q=vec2(dot(p,vec2(.8,-.6)),dot(p,vec2(.6,.8)));
	c+=.19*fill(box(q-vec2(0,.55),vec2(2.65,.55),.35));
	return mix(c,vec3(.10,.095,.09),fill(box(q,vec2(2.75,.55),.35)));
}
vec3 enamel(float y){
	return mix(vec3(.32,.106,.044),vec3(.989,.541,.176),clamp(.68-.36*y-.51*y*y,0.,1.))
		+vec3(.33,.28,.20)*glint(y+.52,.115)+.09*glint(y-.78,.09);
}
vec3 lamp(vec3 c,vec2 p,float power){
	float r=length(p);
	c*=1.-.55*fill(length(p-vec2(1,3))-18.);
	float n=dot(p,vec2(-.46,-.89))/18.;
	c=mix(c,steel(.34+.34*n+.13*cos(r*2.)),fill(r-18.5));
	c=mix(c,vec3(.09,.08,.075),fill(r-15.6));
	c=mix(c,vec3(.43,.32,.21)+.23*n,fill(r-14.4));
	c=mix(c,vec3(.09,.07,.055),fill(r-13.1));
	vec3 lens=vec3(.095,.099,.097)+vec3(.18,.20,.21)*glint(length(p+vec2(2,6)),7.);
	lens+=vec3(.19,.11,.04)*glint(r-10.,1.2)*smoothstep(1.,9.,p.y);
	lens=mix(lens,vec3(1.,.63,.22)+vec3(.2,.36,.61)*glint(r,10.),power);
	lens+=.60*glint(length((p+vec2(5,6))*vec2(.76,1.28)),2.3)+.24*glint(r-11.3,.65);
	c=mix(c,lens,fill(r-12.));
	return c+power*vec3(.38,.21,.055)*glint(r,27.);
}
void fragment(){
	vec2 p=(UV-vec2(.5,.62))*vec2(212.,266.);
	float a=travel*3.14159265;
	float y=cos(a)*55.;
	float wear=grain(p*.09)*.035+grain(p*.022)*.043;
	vec3 c=vec3(.079,.118,.174)+wear-.032*UV.y;
	float rail=min(abs(p.x),abs(p.y));
	c*=1.-.32*glint(rail-13.,3.);
	vec3 copper=mix(vec3(.44,.214,.121),vec3(.79,.478,.283),grain(p*.037));
	copper+=.14*glint(rail-10.,.68)-.15*glint(rail-11.6,.9)+.041*grain(p*.9);
	c=mix(c,copper,fill(rail-11.));
	float shadow=box(p-vec2(4,8),vec2(53,65),7.);
	c*=1.-.69*(1.-smoothstep(-3.,7.,shadow));
	c=bevel(c,p-vec2(2,4),vec2(53,65),6.,steel(.12),3.);
	c=bevel(c,p,vec2(53,65),6.,steel(.62-p.y*.0016-p.x*.001+wear),3.);
	c=bevel(c,p,vec2(39,46),5.,steel(.10),3.);
	c=bevel(c,p,vec2(34,41),4.,vec3(.075,.066,.056),1.6);
	c=screw(c,abs(p)-vec2(44.,55.));
	vec2 drum=p/vec2(26.,33.);
	vec3 core=enamel(drum.y)*(.96-.36*pow(abs(drum.x),4.));
	core+=.054*cos(36.*drum.y+a)*glint(drum.y,.74);
	c=mix(c,core,fill(box(p,vec2(28,33),5.)));
	vec2 side=vec2(abs(p.x)-29.,p.y);
	c=bevel(c,side,vec2(6,34),5.,steel(.44+.32*cos(side.x*.45)-side.y*.003),2.);
	c*=1.-.48*fill(box(p-vec2(1,y+4.),vec2(39,10),5.));
	vec2 arm=vec2(abs(p.x)-35.-3.*sin(a),p.y-y*.5);
	c=bevel(c,arm,vec2(5.8,abs(y)*.5+6.),5.,steel(.55-.03*arm.x),2.);
	c=screw(c,vec2(abs(p.x)-35.,p.y));
	vec2 h=(p-vec2(0,y))/(1.+.13*sin(a));
	vec3 handle=enamel(h.y/10.)*(1.-.23*smoothstep(25.,33.,abs(h.x)));
	handle+=.055*glint(h.x+21.,4.);
	c=mix(c,handle,fill(box(h,vec2(34,10),4.)));
	vec2 cap=vec2(abs(h.x)-35.,h.y);
	c=bevel(c,cap,vec2(4.8,10.5),3.,steel(.52+.39*cos(cap.y*.23+1.)),1.35);
	c=lamp(c,p+vec2(0,104),light);
	float chip=grain(p*.68)*grain(p*.14);
	c+=.14*smoothstep(.72,.87,chip);
	c+=.038*(hash(floor(p*2.))-.5);
	COLOR=vec4(c,1.);
}
