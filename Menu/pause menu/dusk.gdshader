shader_type canvas_item;
render_mode unshaded;

uniform sampler2D bird : filter_linear, repeat_disable;
uniform float clock;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float mist(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.), vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),mix(hash(i+vec2(0,1)),hash(i+1.),t.x),t.y);
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = (UV - vec2(.63,.46)) * vec2(aspect,1.);
	float t = clock;
	vec2 q = p * vec2(2.4,8.) - vec2(t * .069,0.);
	float clouds = mist(q) * .58 + mist(q*2.7)*.25 + mist(q*7.)*.12 + mist(q*17.)*.05;
	float height = UV.y + .5 * (clouds - .5);
	vec3 col = mix(vec3(.045,.094,.14),vec3(.78,.32,.2),smoothstep(.0,.77,height));
	float r = length(p + vec2(.56,.03));
	col += vec3(1.,.56,.31) * (.85 * exp(-5.*r) + .82 * (1. - smoothstep(.18,.181,r)));
	for (int i=0; i<5; i++) {
		float k = float(i);
		float x = p.x - t * (.02 + k*k*.005);
		float ridge = .63 + k*.067 + mist(vec2(x*2.,k))*.125 - mist(vec2(x*6.,k))*.10;
		float tree = x * (128. - k*20.);
		float peak = (1.-abs(fract(tree)*2.-1.)) * hash(vec2(floor(tree),k));
		ridge -= peak * (.018 + .005*k) + hash(floor(p*650.))*.009;
		col = mix(col, mix(vec3(.51,.32,.28), vec3(.022,.055,.061),k*.25),smoothstep(ridge,ridge+.002,UV.y));
	}
	vec2 uv = (p - vec2(.047 * sin(t*.63), .037 * sin(t*1.1))) / .82 + .5;
	vec3 print = texture(bird,uv).rgb;
	col = mix(col,print,smoothstep(.01,.17,max(print.r,print.g)));
	col *= 1. - .74 * smoothstep(.22,.80,length(UV-.5));
	COLOR = vec4(col + (hash(floor(FRAGCOORD.xy))-.5)*.043,1.);
}
