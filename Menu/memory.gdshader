shader_type canvas_item;
render_mode unshaded;

uniform sampler2D stork : filter_linear, repeat_disable;
uniform sampler2D glyph_atlas : filter_linear, repeat_disable;
uniform vec2 page = vec2(1152., 648.);
uniform vec2 centre = vec2(808., 319.);
uniform float span = 570.;
uniform float disturbance = 0.0;
uniform float clock = 0.0;
uniform float ascii_amount : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1,0)), f.x),
		mix(hash(cell + vec2(0,1)), hash(cell + 1.), f.x), f.y);
}

// Same 20-pixel cells as the memory cuts in the intro.
float letter(vec2 grid, float weight) {
	float n = float(textureSize(glyph_atlas, 0).x) / 20.;
	float i = floor(clamp(weight, 0., 0.999) * n);
	vec2 uv = clamp(fract(grid), vec2(0.025), vec2(0.975));
	return texture(glyph_atlas, vec2((i + uv.x) / n, uv.y)).r;
}

// A repeating strip of lozenges and stepped crosses, woven on a square grid.
float stitch(vec2 grid) {
	vec2 q = abs(mod(floor(grid), 24.) - 12.);
	float diamond = q.x + q.y;
	float border = step(abs(diamond - 10.), 1.) + step(abs(diamond - 15.), 0.1);
	vec2 a = min(q, 12. - q);
	float flower = step(max(a.x, a.y), 4.) * step(min(a.x, a.y), 1.);
	return min(1., border + flower + step(abs(diamond - 5.), 0.1));
}

void fragment() {
	vec2 p = (UV - 0.5) * page + vec2(576., 324.);
	float t = clock;
	float tick = floor(t * 13.);
	vec2 s = (p - centre) / span;
	vec2 halo = s + vec2(.064, .032);
	float radius = length(halo);
	float mist = noise(s * 4. + t * .035) * .55 + noise(s * 9. - t * .06) * .25
		+ noise(s * 25. + t * .012) * .15 + noise(s * 100.) * .05;
	vec3 col = vec3(.021, .034, .034) + vec3(.05,.074,.066) * mist;
	col += vec3(.12,.17,.14) * mist * exp(-2.8 * radius);
	float grain = hash(floor(FRAGCOORD.xy) + mod(tick, 7.)) - .5;

	// Broken columns of Cyrillic type drift through the haze.
	vec2 grid = p / vec2(6., 9.);
	float col_seed = hash(vec2(floor(grid.x), 5.));
	grid.y -= t * (0.25 + 2. * col_seed);
	float seed = hash(floor(grid));
	float trail = pow(fract(grid.y / 32. + col_seed * 18.), 5.);
	float dust = letter(grid, .19 + .73 * seed) * (trail * .56 + .09);
	col += vec3(.49,.57,.45) * dust * (0.18 + .82 * step(.67, col_seed)) * mist;
	col *= .60 + .40 * smoothstep(285., 590., p.x);

	// A sun made of red linen with a moving ASCII halftone.
	vec2 loom = halo * 180.;
	float seam = hash(vec2(floor(loom.y), 3.));
	float edge = radius + (seam - .5) * .005;
	float sun = 1. - smoothstep(.313, .315, edge);
	float pattern = stitch(loom);
	float ink = letter(loom * vec2(.8,.54), .24 + .38 * pattern + .33 * hash(floor(loom)));
	vec3 red = mix(vec3(.29,.035,.045), vec3(.84,.16,.12),
		clamp(.47 + mist * .43 - halo.y * 1.2 - halo.x * .8, 0., 1.));
	red *= .61 + .29 * pattern + .32 * ink + .09 * seam;
	col += vec3(.28,.023,.02) * exp(-13. * abs(radius - .313));
	col = mix(col, red, sun * .93);

	// Retain the fine engraving on the face. The wing tips unravel into type.
	float band = hash(vec2(floor(p.y * .43), tick));
	float burst = smoothstep(.91, 1., sin(t * 1.35));
	float tear = step(.912, band) * (band - .956) * (.08 + .32 * burst + 3. * disturbance);
	vec2 uv = s + .5;
	uv.x += tear * smoothstep(.15,.55,length(s)) + tear * disturbance;
	vec2 cells = vec2(115., 77.);
	vec2 blocks = uv * cells;
	float d = hash(floor(blocks));
	float reveal = smoothstep(.21,.60,length(s + vec2(.14,-.07)));
	float wave = sin(uv.x * 6. + uv.y * 3. - t * 1.13) * .09;
	float decay = clamp(reveal * (.58 + wave + .18 * burst) + disturbance * 1.15, 0., 1.);
	vec2 sample_uv = (floor(blocks) + .5) / cells;
	float jitter = hash(vec2(floor(blocks.y), tick));
	sample_uv.x -= pow(jitter, 9.) * (.08 + disturbance * .21) * decay;
	vec3 feather = texture(stork, uv).rgb;
	vec3 mass = texture(stork, sample_uv).rgb;
	float glyph = letter(blocks, .20 + mass.r * .46 + .25 * d + .09 * hash(floor(blocks) + floor(t * 4.)));
	vec3 type = mass * (.14 + 1.64 * glyph);
	float mask = smoothstep(.02, .44, decay - d * .31);
	// Keep the original engraving on Quality. The wing dissolves first on Balance.
	float sweep = smoothstep(.93, 1.07, uv.x + 1.25 * ascii_amount - .125 + (d - .5) * .08);
	float detail = mask * (.68 + .32 * max(disturbance, burst));
	vec3 bird = mix(feather, type, ascii_amount > 0.0 ? sweep : detail);
	bird += feather * vec3(.22,.015,.006) * step(.963, band) * max(burst, disturbance);
	// Sparse trailing cells break free of the primaries as the signal drifts.
	vec2 echo = sample_uv - vec2(.02 + .14 * d, .044 * d);
	float drift = texture(stork, echo).r * smoothstep(.51,.91,uv.x);
	bird += vec3(.97,.79,.60) * glyph * drift * step(.68,d) * (.67 + .3 * burst);
	float cover = smoothstep(.04,.40,bird.r) * .8;
	if (ascii_amount > 0.0) {
		cover = mix(cover, smoothstep(.02, .36, mass.r), sweep);
	}
	col = max(col * (1. - cover), bird);
	col *= 1. - .44 * smoothstep(.35, .72, length(UV - .5));
	col += grain * (.045 + sun * .06);
	COLOR = vec4(col, 1.);
}
