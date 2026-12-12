shader_type canvas_item;
render_mode unshaded;
uniform sampler2D terrain : repeat_enable, filter_linear_mipmap;
uniform float seconds;
uniform float aspect = 2.667;
float noise_at(vec2 p) {
	return texture(terrain, p).r;
}

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}

float stars(vec2 p,float grid) {
	vec2 cell = p*grid;
	float seed = hash(floor(cell));
	vec2 local = fract(cell) - vec2(fract(seed*13.0),fract(seed*37.0));
	return step(0.96,seed)*exp(-dot(local,local)*150.0)*fract(seed*723.0);
}
void fragment() {
	vec2 p = vec2((UV.x-0.5)*aspect,UV.y);
	float horizon = 0.28 + 0.033*sin(seconds*0.075);
	float radius = 2.65;
	vec2 planet = p - vec2(0.10,horizon+radius);
	float h = radius-length(planet);
	float depth = sqrt(max(0.0,radius*radius-dot(planet,planet)));
	vec3 n = vec3(planet.x,-planet.y,depth)/radius;

	vec2 sun = vec2(0.61,horizon+radius-sqrt(radius*radius-0.51*0.51)-0.011);
	float d = distance(p,sun);
	float dawn = exp(-1.9*abs(p.x-sun.x));
	vec3 sky = vec3(0.012,0.025,0.064);
	sky += (stars(p,24.0)+stars(p,49.0)*0.74)*vec3(0.77,0.87,1.0);
	sky += vec3(0.055,0.19,0.46)*exp(-abs(h)*10.0);
	vec2 map = vec2(planet.x*0.49+seconds*0.0045, depth*0.66+planet.x*0.12);
	float land = smoothstep(0.518,0.532,noise_at(map*0.86+0.9));
	float detail = noise_at(map*4.8);
	vec2 air = map + vec2(seconds*0.002,0.0);
	float swirl = noise_at(air*1.25);
	float cloud = noise_at(air*vec2(1.7,2.4)+vec2(swirl*0.35,swirl*0.21));
	cloud = smoothstep(0.42,0.71,cloud*0.68+noise_at(air*7.0)*0.32);
	float light = smoothstep(-0.49,0.29,dot(n,normalize(vec3(0.87,0.23,-0.71))));
	vec3 sea = mix(vec3(0.014,0.053,0.12),vec3(0.025,0.30,0.54),light);
	vec3 ground = mix(vec3(0.02,0.044,0.073),vec3(0.22,0.37,0.35),light);
	vec3 col = mix(sea,ground,land)*(0.65+0.7*detail);
	float cities = smoothstep(0.49,0.66,noise_at(map*2.7))*land;
	col += vec3(1.0,0.64,0.29)*cities*smoothstep(0.65,0.98,hash(floor(map*410.0)))*(1.0-light)*1.8;
	col = mix(col,mix(vec3(0.13,0.23,0.35),vec3(0.98,0.96,0.95),light),cloud);
	col += vec3(0.12,0.36,0.56)*exp(-abs(h)*9.0);
	col += vec3(1.0,0.61,0.27)*exp(-abs(p.x-sun.x)*5.0-abs(h)*4.0)*(0.32+cloud);
	col = mix(sky,col,smoothstep(-0.002,0.002,h));
	col += mix(vec3(0.25,0.68,1.0),vec3(1.0,0.67,0.32),dawn)*exp(-abs(h)*82.0);
	col += vec3(1.0,0.45,0.15)*exp(-d*6.8);
	col += vec3(1.0,0.79,0.51)*(1.0-smoothstep(0.018,0.036,d));
	col += vec3(1.0,0.63,0.38)*exp(-abs(p.y-sun.y)*135.0-abs(p.x-sun.x)*2.8);
	col *= 1.0-0.48*pow(abs(UV.x-0.5)*2.0,4.0);
	col *= 1.0-0.52*smoothstep(0.83,1.0,UV.y);
	COLOR=vec4(col,1.0);
}
