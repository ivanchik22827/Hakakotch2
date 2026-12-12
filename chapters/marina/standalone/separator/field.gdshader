shader_type canvas_item;
render_mode unshaded;

// Design-space coordinates local to the instrument's own 2D viewport.
uniform vec2 page = vec2(1200.,670.);
uniform float seconds;
uniform float alarm;
uniform vec2 inlet = vec2(374.,302.);
uniform vec2 outlet = vec2(704.,302.);

group_uniforms Field;
uniform float graticule : hint_range(0.,1.,.01) = .47;
uniform float phosphor : hint_range(0.,1.5,.01) = .85;
uniform float pixel_grid : hint_range(0.,1.,.01) = .27;
uniform vec4 reflection : source_color = vec4(.40,.74,.54,1.);

float grid(vec2 p, float pixel) {
	vec2 d = abs(fract(p+.5)-.5);
	return 1.-smoothstep(.0,pixel,min(d.x,d.y));
}

float dial(vec2 d) {
	float r = length(d);
	float sweep = fract(seconds*.091-atan(d.y,d.x+.0001)/TAU);
	float beam = exp(-sweep*15.)*smoothstep(.0,.015,sweep);
	float body = (1.-smoothstep(94.,101.,r))*(.063+.11*beam);
	return body+.095*exp(-abs(r-96.)*.14)+.055*exp(-r*r*.00008);
}

void fragment() {
	vec2 p = (UV-.5)*page+vec2(600.,335.);
	vec2 g = p-inlet;
	float px = max(.001,fwidth(p.x));
	float field = 1.-smoothstep(148.,233.+min(92.,(page.y-670.)*.4),abs(g.y));
	float light = exp(-dot(UV-.46,UV-.46)*4.);
	vec3 col = mix(vec3(.096,.081,.101),vec3(.056,.076,.084),UV.x);
	col += vec3(.042,.036,.046)*light;
	vec3 ink = reflection.rgb;
	vec2 fine = abs(fract(g/26.+.5)-.5);
	float dot_grid = 1.-smoothstep(.0,px*.081,length(fine));
	col += ink*field*graticule*(.071*grid(g/52.,px/52.)+.32*dot_grid+.034*grid(g/26.,px/26.));
	col += ink*phosphor*(dial(g)+dial(p-outlet));
	col += vec3(.9,.38,.09)*alarm*smoothstep(.72,1.,abs(UV.y-.5)*2.)*.13;
	vec2 cells = g/3.2;
	float aa = max(fwidth(cells.x),.001);
	vec2 mask = 1.-smoothstep(.27-.5*aa,.27+.5*aa,abs(fract(cells)-.5));
	col += (mask.x*mask.y-.29)*pixel_grid*.13*(1.-smoothstep(.27,.53,aa));
	COLOR = vec4(col,1.);
}
