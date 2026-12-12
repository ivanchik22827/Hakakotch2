shader_type canvas_item;
render_mode unshaded;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform vec2 page = vec2(1152., 648.);
uniform float reveal : hint_range(0., 1.) = 1.;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float luminance(vec3 c) {
	return dot(c, vec3(.2126, .7152, .0722));
}

void fragment() {
	// Keep a character on whole pixels, even if the player resizes the window.
	vec2 px = 1.0 / SCREEN_PIXEL_SIZE;
	float w = max(5., round(px.y / 128.));
	vec2 cell = vec2(w,round(w * 1.48));
	// Preserve the captured aspect ratio across live window resizes.
	vec2 fit = px * TEXTURE_PIXEL_SIZE;
	fit /= max(fit.x,fit.y);
	vec2 grid = UV * px / cell;
	vec2 id = floor(grid);
	vec2 at = ((id + .5) * cell / px - .5) * fit + .5;
	vec2 source_uv = (UV - .5) * fit + .5;
	float seed = hash(id);
	vec2 d = cell * fit * .23 / px;
	vec3 mean = texture(TEXTURE,at + d).rgb + texture(TEXTURE,at - d).rgb
		+ texture(TEXTURE,at + vec2(d.x,-d.y)).rgb + texture(TEXTURE,at - vec2(d.x,-d.y)).rgb;
	float light = luminance(mean) * .25;
	float tone = smoothstep(.015,.93,light);
	float count = float(textureSize(atlas,0).x) / 20.;
	float code = floor(clamp(tone * .82 + (seed - .25) * .32, .018, .999) * count);
	vec2 letter = vec2((code + fract(grid.x)) / count, fract(grid.y));
	vec2 stroke = vec2(.052 / count, .036);
	float ink = texture(atlas,letter).r + .54 * (texture(atlas,letter + stroke).r
		+ texture(atlas,letter - stroke).r);
	ink = smoothstep(.035,1.08,ink);
	// A fine luminance sample inside each stroke preserves eyes and thin outlines.
	float detail = luminance(texture(TEXTURE,source_uv).rgb);
	float value = mix(tone,detail,.63);
	float type = (.055 + .91 * value) * ink + .24 * value * value;

	vec2 p = UV * page;
	float edge = smoothstep(.39,.75,length(UV - .5));
	float mask = smoothstep(405.,689.,p.x + 32. * seed - 18. * sin(UV.y * 6.28));
	float fade = smoothstep(.0,.22,1. - UV.y);
	float paper = type * (.045 + .955 * mask) * (1. - .68 * edge) * (.2 + .8 * fade);
	float grain = (hash(floor(FRAGCOORD.xy)) - .5) * .034;
	vec3 col = vec3(.019) + paper + grain;
	col += (1. - mask) * vec3(0.,.019,.017);
	col += (1. - mask) * vec3(.065,.008,.003) * exp(-length((p - vec2(250.,page.y*.5)) * vec2(.005,.007)));
	if (reveal < 1.) {
		// Keep each row's delay stable throughout the sweep.
		float band = hash(vec2(id.y, 3.));
		float phase = reveal * 1.21 - .65 * UV.x - .10 * seed - .10 * band - .18;
		float front = 1. - smoothstep(.0,.18,abs(phase));
		vec3 source = texture(TEXTURE, source_uv + vec2(.022 * front * (band - .5),0.)).rgb;
		col = mix(source, col, smoothstep(-.18,.18,phase));
		col += front * ink * vec3(.53,.44,.36);
	}
	COLOR = vec4(col,1.);
}
