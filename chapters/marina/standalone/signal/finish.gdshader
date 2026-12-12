shader_type canvas_item;
render_mode unshaded;

uniform float aspect = 1.7778;
uniform float clock;
uniform vec2 origin;
uniform float radius;
uniform vec2 bank_origin;
uniform float unit;
uniform vec3 reception = vec3(.4);

group_uniforms Spectrum;
uniform float intensity : hint_range(0.,1.6,.01) = 1.;
uniform float drift : hint_range(0.,2.,.01) = .65;
uniform float filaments : hint_range(0.,1.5,.01) = .78;
uniform float pixel_grid : hint_range(0.,1.,.01) = .36;
uniform vec4 carrier : source_color = vec4(.06,.91,.94,1.);
uniform vec4 voice : source_color = vec4(1.,.50,.19,1.);
uniform vec4 data : source_color = vec4(.61,.32,1.,1.);

// Square phosphor cells fade to their mean coverage as the display recedes.
float matrix_pattern(vec2 cells) {
	vec2 step_size = fwidth(cells);
	vec2 edge = abs(fract(cells) - .5);
	vec2 mask = 1. - smoothstep(.29 - step_size*.5, .29 + step_size*.5, edge);
	return mix(mask.x * mask.y, .3364, smoothstep(.25, .48, max(step_size.x, step_size.y)));
}

float bell(float x) {
	return exp(-x*x);
}

// Two travelling curves enclose a fan of phase contours. The contours
// become a continuous glow wherever they converge below pixel size.
float wave_field(float y, float front, float back, float strength) {
	float span = back-front;
	float u = (y-front)*sign(span)/max(abs(span),.003);
	float phase = u*15.;
	float footprint = fwidth(phase);
	float energy = smoothstep(-.02,.08,u)*(1.-smoothstep(.75,1.04,u));
	float lines = pow(.5+.5*cos(TAU*phase),5.);
	lines = mix(lines,.21,smoothstep(.22,.6,footprint));
	float body = bell((y-front)*12.)*.15 + bell((y-back)*10.)*.085;
	float rim = .15*bell((y-front)*94.) + .20*bell((y-front)*350.);
	return (body + rim + energy*(.07 + lines*filaments*.39))*(.77+.34*strength);
}

void fragment() {
	// Defaults also make the field visible in the editor before the layout runs.
	float pitch = unit > .0 ? unit : 1./900.;
	float a = unit > .0 ? aspect : 1.77778;
	vec2 p = UV * vec2(a,1.);
	vec2 center = unit > .0 ? origin : vec2(.478,.5);
	vec2 g = (p-center)/(radius > 0. ? radius : .352);
	float r = length(g);
	vec2 b = (p-(unit > .0 ? bank_origin : vec2(.956,0.)))/pitch;
	float t = clock*drift;
	float x = p.x;
	float y = p.y;
	float top = .19 + .127*sin(6.7*x-.75+.33*sin(.53*t)) + .074*cos(11.*x+.25*t);
	float bottom = .838 - .144*sin(5.1*x+.78-.28*cos(.46*t)) + .048*sin(13.*x-.37*t);
	float upper = wave_field(y,top,top+.17*cos(8.*x-.47*t+.9)+.055*sin(18.*x+.2*t),reception.x);
	float lower = wave_field(y,bottom,bottom+.155*sin(9.*x+.37*t-1.6)-.052*cos(17.*x-.16*t),reception.z);
	float centerline = .49+.092*cos(x*8.4+.34*t);
	float middle = wave_field(y,centerline,centerline+.08*cos(x*13.-.35*t),reception.y);

	// Depth by colour separation: teal at the crest, indigo in the trough.
	vec3 sky = mix(vec3(.015,.046,.112),vec3(.039,.026,.13),y);
	vec3 teal = mix(carrier.rgb,vec3(.12,.48,1.),smoothstep(.12,1.26,x));
	vec3 violet = mix(vec3(.16,.42,1.),data.rgb,smoothstep(.21,1.18,x));
	vec3 field = teal*(upper+.18*bell((y-top)*4.5));
	field += violet*(lower+.19*bell((y-bottom)*4.2));
	field += voice.rgb*middle*.53*smoothstep(.42,.95,x);
	float well = smoothstep(1.21,1.43,r);
	float control_zone = smoothstep(-110.,60.,b.x)*(1.-smoothstep(635.,820.,b.x))
		*smoothstep(-60.,105.,b.y)*(1.-smoothstep(805.,975.,b.y));
	sky += field*intensity*mix(.08,1.,well)*(1.-.78*control_zone);

	// The phase dial absorbs the surrounding light, with a rotating read beam.
	float angle = atan(g.x,-g.y+.00001);
	float sweep = fract(t*.11-angle/TAU);
	float beam = exp(-12.*sweep)*smoothstep(0.,.006,sweep);
	vec3 dial = mix(carrier.rgb,data.rgb,smoothstep(-1.,1.,g.y+.31*g.x));
	sky += dial*(.126*bell(r*1.35)+.12*beam*(1.-smoothstep(.96,1.12,r)));
	sky += dial*(.12*bell((r-1.105)*16.)+.048*bell((r-1.08)*4.));
	sky += dial*.035*bell((r-.7)*3.)*pow(.5+.5*cos(12.*angle),4.);

	// A separate time base for each incoming signal.
	float row = clamp(round((b.y-130.)/236.),0.,2.);
	vec2 q = b-vec2(444.,130.+236.*row);
	vec3 ink = row<.5 ? carrier.rgb : (row<1.5 ? voice.rgb : data.rgb);
	float level = row<.5 ? reception.x : (row<1.5 ? reception.y : reception.z);
	vec2 cell = abs(fract(q/22.+.5)-.5);
	float grid = 1.-smoothstep(.0,fwidth(b.x)/22.,min(cell.x,cell.y));
	float plot = (1.-smoothstep(176.,246.,abs(q.x)))*bell(q.y/32.);
	float scan = bell((q.x-448.*(fract(t*.43)-.5))/18.);
	sky += ink*plot*(.075 + grid*.105 + scan*.09)*(1.+.4*level);
	sky += ink*.071*bell((q.y-28.)/82.)*control_zone;
	float pixels = matrix_pattern(p / (pitch*4.25));
	sky += pixel_grid*(pixels-.15)*(vec3(.12,.17,.28)+.28*sky);
	COLOR = vec4(sky,1.);
}
