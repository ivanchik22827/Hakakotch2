shader_type spatial;
render_mode unshaded, fog_disabled;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.8, 1.0);
	float r = length(p);
	vec3 color = vec3(0.006,0.025,0.051) + vec3(0.012,0.16,0.21) * exp(-3.8*r);
	float line = abs(fract(UV.x*14.0)-0.5);
	color *= 0.56 + 0.44*smoothstep(0.0,0.019,line);
	float ring = abs(r-0.282);
	color += vec3(0.06,0.32,0.4)*exp(-ring*165.0);
	if (r < 0.275) {
		vec3 n = vec3(p/0.275, sqrt(max(0.0,1.0-r*r/0.075625)));
		vec2 globe = vec2(atan(n.x,n.z)+TIME*0.085,asin(n.y));
		vec2 cell = floor(globe*30.0)/30.0;
		float field = sin(cell.x*6.0+cos(cell.y*8.0))+sin(cell.y*7.0+cell.x*3.0)+0.45*sin(cell.x*21.0+cell.y*16.0);
		float dot_mask = 1.0-smoothstep(0.16,0.35,length(fract(globe*30.0)-0.5));
		color += vec3(0.13,0.47,0.55)*dot_mask*smoothstep(-0.6,0.3,field);
		color += vec3(0.04,0.21,0.26)*pow(1.0-n.z,2.0);
	}
	// Woven diamond borders echo the red and linen band on the desk.
	float side = abs(abs(p.x) - 0.408);
	float border = 1.0 - smoothstep(0.038, 0.039, side);
	vec2 stitch = floor(vec2(side, abs(fract(p.y / 0.080) - 0.5) * 0.080) * 300.0);
	float diamond = stitch.x + stitch.y;
	float cross_mark = step(min(stitch.x, stitch.y), 0.5) * step(diamond, 3.0);
	float thread = max(cross_mark, 1.0 - step(1.51, abs(diamond - 7.0)));
	thread = max(thread, step(10.0, stitch.x));
	vec3 woven = mix(vec3(0.28, 0.015, 0.025), vec3(0.65, 0.59, 0.47), thread);
	color = mix(color, woven, border * 0.72);
	ALBEDO = color;
}
