shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
varying vec3 world;
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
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
	vec3 ray = normalize(world-CAMERA_POSITION_WORLD);
	vec3 center = vec3(3.0,-31.0,-45.0)-CAMERA_POSITION_WORLD;
	float h = abs(length(cross(ray,center))-38.0);
	vec2 p = ray.xy/-ray.z;
	vec2 sun = vec2(0.333,0.138);
	float d = distance(p,sun);
	vec3 col = vec3(0.012,0.025,0.064);
	col += (stars(p,33.0)+stars(p,72.0)*0.74)*vec3(0.77,0.87,1.0);
	col += vec3(0.055,0.19,0.53)*exp(-h*0.81);
	col += vec3(0.24,0.64,1.0)*exp(-h*5.4);
	col += vec3(1.0,0.52,0.2)*exp(-d*11.5);
	col += vec3(1.0,0.95,0.77)*(1.0-smoothstep(0.012,0.018,d));
	col += vec3(1.0,0.67,0.38)*exp(-abs(p.y-sun.y)*230.0-abs(p.x-sun.x)*4.5);
	ALBEDO = pow(col,vec3(2.2));
}
