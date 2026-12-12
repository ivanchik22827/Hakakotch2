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
	// Repeated woven rosettes and stepped lozenges in the wall's own light.
	vec2 loom = vec2(abs(p.x) - 0.427, p.y) / 0.0033;
	vec2 q = abs(floor(vec2(loom.x, mod(loom.y + 18.0, 36.0) - 18.0) + 0.5));
	float d = q.x + q.y;
	float a = max(q.x, q.y);
	float b = min(q.x, q.y);
	bool star = (a <= 7.0 && b <= 2.0 && a - b <= 5.0)
		|| (a <= 5.0 && b >= 3.0 && d <= 9.0);
	bool petals = star && (d > 2.0 || d == 0.0);
	bool diamond = abs(d - 11.0) <= 0.5 || abs(d - 14.0) <= 0.5;
	bool sprigs = a == 10.0 && b <= 2.0 || a == 9.0 && b == 2.0;
	bool link = abs(q.x + 18.0 - q.y - 4.0) < 0.5 || q.x + 18.0 - q.y <= 1.0;
	bool hem = q.x == 16.0 || (q.x == 18.0 && mod(q.y, 4.0) < 2.0);
	float thread = float(petals || diamond || sprigs || link || hem);
	float shade = 1.0 - smoothstep(12.0, 22.0, q.x);
	color += thread * color * vec3(1.45, 1.08, 0.78) * mix(0.36, 1.0, shade);
	ALBEDO = color;
}