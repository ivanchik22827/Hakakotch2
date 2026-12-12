shader_type canvas_item;
render_mode unshaded;

// Calibrated to the active 2D display, independent of the world camera.
uniform vec2 dish = vec2(0.724,0.5);
uniform vec2 sample_center = vec2(.11,.34);
uniform vec2 dimensions = vec2(1600.,900.);
uniform float dish_radius = 360.;
uniform float lens_radius = 107.;
uniform float seconds;
uniform float chill;
uniform float alarm;
uniform float pulse;

group_uniforms Optics;
uniform float illumination : hint_range(0.,1.5,.01) = 1.;
uniform float drift : hint_range(0.,2.,.01) = .45;
uniform float raster : hint_range(0.,1.,.01) = .26;
uniform vec4 transmitted : source_color = vec4(.39,.75,.61,1.);
uniform vec4 reflected : source_color = vec4(1.,.68,.22,1.);

float hash(vec2 p) {
	vec3 v = fract(p.xyx*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
float noise(vec2 p) {
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	vec2 i = floor(p);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

// Out-of-focus suspended particles in two planes.
float specks(vec2 p, float blur) {
	vec2 cell = floor(p);
	float n = hash(cell);
	vec2 delta = fract(p)-.2-.6*fract(n*vec2(49.,131.));
	float d = length(delta);
	return smoothstep(.58,1.,n)*(1.-smoothstep(.0,blur,d));
}

void fragment() {
	vec2 g = (UV-dish)*dimensions/dish_radius;
	vec2 s = (UV-sample_center)*dimensions/lens_radius;
	float t = seconds*drift;
	float r = length(g);
	float l = length(s);
	float h = 1.-smoothstep(.99,1.,r);
	vec3 teal = mix(transmitted.rgb,vec3(.42,.71,.83),chill*.55);
	vec3 amber = mix(reflected.rgb, vec3(1.,.28,.07),alarm*.7);
	vec3 dark = mix(vec3(.091,.080,.108),vec3(.049,.071,.091),smoothstep(.12,.79,UV.x));
	float glass = exp(-dot((UV-.42)*vec2(1.3,1.1),(UV-.42)*vec2(1.3,1.1))*3.);
	vec3 col = dark+glass*vec3(.047,.04,.05);
	float grain = noise(32.*g+vec2(.02*t,0.));
	float fluid = noise(g*4. + vec2(t*.06,-t*.04)+grain*.045);
	float haze = noise(g*11.-fluid*.62+t*.027);
	float particulate = specks(g*12.+vec2(.13,-.077)*t,.15)
		+.65*specks(g*21.-vec2(.025,.051)*t,.076);
	float scan = fract(.5*g.y-t*.135);
	float beam = exp(-scan*14.)*smoothstep(.0,.015,scan);
	float rim = exp(-abs(r-.977)*52.);
	float direction = .56+.44*cos(atan(g.y,g.x+.0001)*2.-1.4);
	vec3 medium = vec3(.086,.106,.112)+teal*(.026+fluid*.062+haze*.035+grain*.017);
	medium += teal*(.088*particulate+.048*beam+.035*exp(-r*r*3.));
	medium += teal*(.028+.14*direction)*rim;
	medium += amber*alarm*.09*(1.-smoothstep(-.9,.8,g.y));
	medium += teal*pulse*.08;
	col = mix(col, medium*illumination, h);
	col += illumination*teal*(.029*exp(-abs(r-1.)*8.)+.032*rim);
	float lens = 1.-smoothstep(.93,1.,l);
	col += amber*illumination*(exp(-l*l)*.086 + .051*exp(-abs(l-.946)*14.));
	col += lens*(vec3(.066,.03,.004)*noise(s*9.) + amber*specks(s*7.+t*.07,.095)*.24);
	// A subtle dot mask beneath the lettering, filtered before minification.
	vec2 cell = g*91.;
	float aa = max(fwidth(cell.x),.001);
	vec2 d = abs(fract(cell)-.5);
	vec2 dot_mask = 1.-smoothstep(.30-.5*aa,.30+.5*aa,d);
	col += (dot_mask.x*dot_mask.y-.36)*raster*.14*(1.-smoothstep(.24,.52,aa));
	COLOR = vec4(col,1.);
}
