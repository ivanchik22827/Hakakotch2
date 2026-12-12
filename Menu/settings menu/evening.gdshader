shader_type canvas_item;
render_mode unshaded;

uniform sampler2D bird : filter_linear, repeat_disable;
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform vec2 page = vec2(1152.,648.);
uniform vec2 drift;
uniform float ascii_amount : hint_range(0.,1.) = 0.;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float glyph(vec2 grid, float code) {
	float n = float(textureSize(atlas,0).x) / 20.;
	return texture(atlas, vec2((floor(code*n)+fract(grid.x))/n,fract(grid.y))).r;
}

void fragment() {
	vec2 p = (UV-.5)*page + vec2(576.,324.);
	float t = TIME;
	float grain = hash(floor(FRAGCOORD.xy) + mod(floor(t*9.),6.)) - .5;
	vec2 grid = (p+drift*.4)/vec2(5.,8.);
	float seed = hash(vec2(floor(grid.x),17.));
	grid.y -= (.25 + seed)*t;
	float trail = pow(fract(grid.y/24. + seed*42.),4.);
	float dust = glyph(grid, .14 + hash(floor(grid))*.84);
	vec3 col = vec3(.018,.032,.031) + vec3(.026,.039,.034)*exp(-length((p-vec2(318.,306.))/300.));
	col += vec3(.31,.37,.31)*dust*trail*(.13+.45*step(.76,seed));
	float extra = max(0.,page.x - 1152.);
	vec2 ctr = vec2(901.+extra*.21,318.) + drift*.4;
	float r = length(p - ctr);
	float glow = exp(-abs(r - 198.)*.014);
	col += vec3(.18,.016,.006)*glow;
	vec2 weave = (p-ctr) / vec2(3.6,5.6);
	float noise = hash(floor(weave));
	float print = glyph(weave,noise);
	float disk = 1.-smoothstep(196.,198.,r + 1.4*noise);
	vec3 red = mix(vec3(.67,.105,.068),vec3(.17,.013,.012),smoothstep(110.,500.,p.y));
	col = mix(col,red*(.84+.19*print+.10*noise),disk);
	// Sweep from the wing towards the beak as the slider moves left.
	float span = 836. + extra*.48;
	vec2 uv = (p - vec2(646.,461.) - drift)/span + vec2(.011,.654);
	vec3 stork = texture(bird,uv).rgb;
	float cover = smoothstep(.035,.48,stork.r);
	if (ascii_amount > 0.) {
		vec2 count = span / vec2(4.6,6.9);
		vec2 cells = uv * count;
		vec2 id = floor(cells);
		float rand = hash(id);
		vec3 mass = texture(bird,(id+.5)/count).rgb;
		float light = dot(mass,vec3(.3,.6,.1));
		float code = .19 + .51*light + .28*hash(id + floor(t*.85+rand));
		vec2 d = vec2(.05,.035);
		float ink = glyph(cells,code) + .43*(glyph(cells+d,code)+glyph(cells-d,code));
		float sweep = ascii_amount*1.3 + clamp(uv.x/.64,0.,1.) + .12*rand;
		float blend = smoothstep(1.12,1.3,sweep);
		cover = mix(cover,smoothstep(.02,.36,mass.r),blend);
		stork = mix(stork,mass*(.09+1.36*smoothstep(.05,1.08,ink)),blend);
	}
	col = max(col*(1.-cover),stork*.9);
	col *= 1.-.52*smoothstep(.35,.76,length(UV-.5));
	col *= 1.-.65*smoothstep(480.,660.,p.y);
	COLOR = vec4(col + grain*(.037+disk*.07),1.);
}
