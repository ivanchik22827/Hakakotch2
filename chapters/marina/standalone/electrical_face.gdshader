shader_type canvas_item;
render_mode unshaded;

uniform sampler2D board : source_color, filter_linear, repeat_disable;
uniform vec4 plate_rect;
uniform float lever[9];
uniform float breaker[14];
uniform vec3 meters;
uniform float reset;
uniform int focus;
uniform int highlights;
uniform float pulse;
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
float line(vec2 p,vec2 a,vec2 b,float width){
	vec2 v=b-a;
	return fill(length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.))-width);
}
vec3 dial(vec3 c,vec2 p,float value){
	float r=length(p);
	float n=dot(p,vec2(-.006,-.012));
	c*=1.-.68*(1.-smoothstep(65.,78.,length(p-vec2(4,7))));
	if(r<72.){
		float rim=.18+.17*n+.12*cos(r*1.35)+.4*glint(r-69.,.9)*n;
		c=steel(rim);
		c+=glint(r-63.,.8)*(.3+.18*n);
		c-=.15*glint(r-60.,1.2);
	}
	if(r<57.){
		vec2 q=p-vec2(0,21);
		float t=atan(q.x,-q.y);
		float v=length(q);
		c=vec3(.827,.79,.705)+.046*n-.22*smoothstep(42.,58.,length(p-vec2(2,4)));
		c+=.034*grain(p*.15);
		vec3 ink=vec3(.135,.102,.075);
		if(abs(t)<1.064){
			float f=t*15./1.05;
			float major=step(abs(mod(round(f)+2.,5.)-2.),.1);
			float ticks=fill(abs(f-round(f))*4.2-.46-major*.37)*step(53.,v)*step(v,59.+major*6.);
			c=mix(c,t> .83 ? vec3(.6,.135,.066) : ink,max(ticks,fill(abs(v-53.)-.65)));
		}
		float a=mix(-1.05,1.05,value);
		vec2 dir=vec2(sin(a),-cos(a));
		c*=1.-.26*line(q-vec2(1.5,2.),-dir*10.,dir*63.,1.45);
		c=mix(c,ink,line(q,-dir*12.,dir*64.,.88));
		c=mix(c,steel(.18+.04*q.y),fill(length(q)-8.));
		c=mix(c,vec3(.7,.48,.24)-q.y*.06,fill(length(q)-4.5));
		c+=.13*glint(length(q+vec2(1,2)),2.);
		// Reflections on the glass sit above the moving needle.
		c+=.14*glint(r-54.,1.3)*max(n,0.)+.09*smoothstep(17.,23.,-p.y-.38*p.x);
		c+=.06*glint(p.x+.36*p.y+26.,7.);
	}
	vec2 tag=p-vec2(0,88);
	c=bevel(c,tag,vec2(42,11),3.,steel(.41),2.);
	c=bevel(c,tag,vec2(39,8),2.,vec3(.125,.112,.10),1.);
	return c;
}
vec3 restart(vec3 c,vec2 p){
	c*=1.-.55*(1.-smoothstep(-4.,7.,box(p-vec2(4,7),vec2(68,70),9.)));
	c=bevel(c,p,vec2(68,70),8.,vec3(.59,.57,.51)-p.y*.0008,4.);
	c=screw(c,abs(p)-vec2(57,59));
	float r=length(p);
	c*=1.-.52*fill(length(p-vec2(2,5))-56.);
	vec3 red=vec3(.60,.15,.093);
	c=mix(c,red*(.87-p.y*.006)+.13*cos(r*.65)*smoothstep(46.,55.,r),fill(r-56.));
	c+=.27*glint(r-51.,1.25)*max(0.,-p.y/52.);
	float a=reset*1.18;
	vec2 h=mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)))*p;
	c*=1.-.55*(1.-smoothstep(-3.,5.,box(h-vec2(2,6),vec2(62,17),5.)));
	c=bevel(c,h,vec2(62,17),5.,red*(1.04-h.y*.021)+.05*glint(h.y+9.,3.),4.);
	c=screw(c,h+vec2(50,0));
	if(focus==9) c*=1.+.12*fill(box(h,vec2(62,17),5.));
	return c;
}
vec3 fuse(vec3 c,vec2 p,float down){
	c*=1.-.68*fill(box(p-vec2(3,6),vec2(20,65),3.));
	c=bevel(c,p,vec2(19.6,65),3.,vec3(.69,.66,.60)-.002*p.y,2.);
	c=bevel(c,p,vec2(19.6,43),2.,vec3(.82,.795,.72)-.0015*p.y,3.);
	vec2 bolt=vec2(p.x,abs(p.y)-54.);
	c=mix(c,vec3(.13,.12,.106),fill(length(bolt)-6.));
	c=screw(c,bolt);
	c=mix(c,vec3(.69,.272,.13),fill(box(p+vec2(0,34),vec2(15,2.4),.4)));
	c=bevel(c,p-vec2(0,5),vec2(12,29),2.,steel(.01),2.);
	vec2 h=p-vec2(0,mix(-14.,24.,down));
	c*=1.-.54*fill(box(h-vec2(1,4),vec2(16,10),2.));
	c=bevel(c,h,vec2(16,10),2.,steel(.18-.009*h.y+.09*cos(1.65*h.y)),2.);
	return c;
}
vec3 mechanism(vec2 uv){
	vec2 p=uv*vec2(1086.,1448.);
	vec3 c=texture(board,uv).rgb;
	vec2 cell=clamp(floor((p-vec2(66.,36.))/vec2(318.,426.)),vec2(0.),vec2(2.));
	int i=int(cell.y)*3+int(cell.x);
	vec2 d=p-vec2(225.,301.)-cell*vec2(318.,426.);
	float on=lever[i];
	vec2 bulb=d+vec2(0,184);
	float r=length(bulb);
	if(r<105.){
		vec3 dark=texture(board,(vec2(543,543)+bulb)/vec2(1086,1448)).rgb;
		vec3 lit=texture(board,(vec2(225,543)+bulb)/vec2(1086,1448)).rgb;
		// Transfer the lens only. Preserve each copper strap and the paint below it.
		c=mix(c,mix(dark,lit,on),1.-smoothstep(36.,41.,r));
		if(i==3 || i==5 || i==6 || i==8){
			c-=vec3(.185,.09,.026)*(1.-on)*glint(r,76.)*smoothstep(35.,46.,r);
		}else{
			c+=vec3(.22,.11,.031)*on*glint(r,68.);
		}
		c+=.29*glint(length((bulb+vec2(10,15))*vec2(.74,1.2)),5.);
		if((highlights & (1<<i))!=0) c+=vec3(.4,.23,.08)*pulse*glint(r,56.)*(1.-smoothstep(58.,79.,r));
	}
	if(abs(d.x)<99. && abs(d.y)<138.){
		// Assemble the fixed casting from the exposed halves of both switch poses.
		vec2 src=d.y<0. ? vec2(543,727) : vec2(225,727);
		vec3 fixed_part=texture(board,(src+d)/vec2(1086,1448)).rgb;
		c=mix(c,fixed_part,(1.-smoothstep(73.,84.,abs(d.x)))*(1.-smoothstep(111.,119.,abs(d.y)-(d.y<0.?13.:0.))));
		float a=on*3.14159265;
		float y=94.*cos(a);
		float lift=sin(a);
		vec2 pin=vec2(abs(d.x)-56.,d.y);
		vec2 arm=vec2(pin.x-3.*lift,pin.y-y*.5);
		float dist=box(arm,vec2(10.,abs(y)*.5+11.),9.);
		c*=1.-.48*(1.-smoothstep(0.,10.,dist));
		c=bevel(c,arm,vec2(10.,abs(y)*.5+11.),9.,steel(.29-.018*arm.x),3.);
		c=bevel(c,pin,vec2(13.,15.),11.,steel(.37-pin.y*.021),3.);
		c=screw(c,pin*.58);
		vec2 h=(d-vec2(0,y))/(1.+.14*lift);
		c*=1.-.56*(1.-smoothstep(-4.,10.,box(h-vec2(3,8),vec2(65,22),8.)));
		vec3 grip=enamel(h.y/21.)*.89;
		grip*=1.-.28*smoothstep(36.,53.,abs(h.x));
		grip+=.057*(grain(h*.22)-.5)+.17*smoothstep(.68,.86,grain(h*.74))*smoothstep(24.,46.,abs(h.x));
		c=mix(c,grip,fill(box(h,vec2(54,21),7.)));
		vec2 cap=vec2(abs(h.x)-56.,h.y);
		c=bevel(c,cap,vec2(10.,23.),8.,steel(.28+.27*cos(h.y*.129+1.)),4.);
		if(focus==i){
			float handle=fill(box(h,vec2(54,21),7.));
			float collar=fill(box(cap,vec2(10.,23.),8.));
			c*=1.+.22*max(handle,collar);
		}
	}
	return c;
}
void fragment(){
	vec2 p=UV*vec2(692,1278);
	vec3 c=texture(TEXTURE,UV).rgb;
	vec2 local=p-plate_rect.xy;
	float edge=box(local-plate_rect.zw*.5,plate_rect.zw*.5,14.);
	if(edge<0.){
		c=mechanism(local/plate_rect.zw);
	}else if(p.y<187.){
		int index=int(clamp(floor((p.x-18.)/164.),0.,3.));
		if(index<3) c=dial(c,p-vec2(100.+164.*float(index),91.),meters[index]);
		else c=restart(c,p-vec2(592,98));
	}else{
		c*=1.-.66*(1.-smoothstep(0.,16.,edge-max(0.,local.y-plate_rect.w+10.)*.32));
		if(p.y>1060.){
			c=bevel(c,p-vec2(346,1141),vec2(320,18),4.,steel(.29),3.);
			for(int i=0;i<14;i++){
				float x=49.+42.*float(i)+16.*float(int(i>=3)+int(i>=7)+int(i>=11));
				vec2 q=p-vec2(x,1141);
				if(abs(q.x)<24.) c=fuse(c,q,breaker[i]);
			}
		}
	}
	c+=.026*(hash(floor(p*1.5))-.5);
	COLOR=vec4(c,1.);
}