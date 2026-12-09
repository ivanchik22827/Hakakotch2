uniform vec4 tint : source_color = vec4(0.5,0.8,1.0,1.0);
uniform float phase = 0.4;

float hash21(vec2 p) {
	return fract(sin(mod(dot(p,vec2(127.1,311.7)), 6.2831853)) * 4375.5453);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
		mix(hash21(i+vec2(0,1)),hash21(i+vec2(1)),f.x),f.y);
}

// Anti-aliased periodic hairline measured in cycles.
float trace(float cycles, float width) {
	float d = abs(fract(cycles + 0.5) - 0.5);
	float aa = clamp(fwidth(cycles), 0.001, 0.24);
	return 1.0-smoothstep(width, width+aa, d);
}
