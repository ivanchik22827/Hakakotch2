shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D glyph_atlas : filter_linear, repeat_disable;
uniform float seconds;
uniform float intensity : hint_range(0.0,1.0);

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float tick = floor(seconds*9.0);
	float row = floor(UV.y*42.0);
	float band = hash(vec2(row,tick));
	float tear = smoothstep(0.97-0.18*intensity,1.0,band)*intensity;
	uv.x += tear*(hash(vec2(tick,band))-0.5)*0.27;
	vec3 col = texture(screen,uv).rgb;
	col.r = texture(screen,uv+vec2(tear*0.02,0)).r;
	// Атлас белорусских знаков из вступления. Разрыв идёт полосами по строкам.
	vec2 grid = vec2(132.0, 132.0*SCREEN_PIXEL_SIZE.x/SCREEN_PIXEL_SIZE.y/1.53);
	vec2 cell = floor(uv*grid);
	vec2 local = fract(uv*grid);
	vec2 center = (cell+0.5)/grid;
	vec3 rgb = texture(screen,center).rgb;
	float luma = dot(rgb,vec3(0.30,0.59,0.11));
	float count = float(textureSize(glyph_atlas,0).x)/20.0;
	float index = floor(clamp(luma*0.72+hash(cell+floor(tick/3.0))*0.54+0.1,0.0,0.999)*count);
	float glyph = texture(glyph_atlas,vec2((index+clamp(local.x,0.025,0.975))/count,local.y)).r;
	float pattern = hash(vec2(floor(cell.x/7.0),cell.y)+floor(tick/5.0));
	float mask = 1.0-smoothstep(intensity-0.065,intensity+0.065,pattern);
	vec3 ink = mix(vec3(0.32,0.60,0.87),vec3(0.99,0.88,0.67),smoothstep(0.05,0.58,luma));
	ink = mix(ink,vec3(0.85,0.28,0.23),step(0.91,band)*0.65);
	vec3 letters = rgb*0.15+ink*glyph*(0.62+0.62*luma);
	col = mix(col,letters,mask*smoothstep(0.0,0.56,intensity));
	col += tear*0.09;
	COLOR = vec4(col,1.0);
}
