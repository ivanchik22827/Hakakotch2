shader_type canvas_item;
render_mode unshaded;

// TEXTURE is the puzzle's private 2D viewport. All distances use local UVs.
/** Общее смешивание с исходным изображением. Ноль полностью отключает обработку. */
uniform float strength : hint_range(0.0, 1.0, 0.01) = 0.85;
/** Остановить развёртку, помехи и мерцание, сохранив сам эффект. */
uniform bool animate = true;

group_uniforms Raster;
/** Выраженность горизонтальных строк. */
uniform float scanlines : hint_range(0.0, 0.8, 0.01) = 0.23;
/** Число строк по высоте. Слишком частые строки автоматически сглаживаются. */
uniform float line_count : hint_range(80.0, 600.0, 1.0) = 265.0;
/** Цветные полоски люминофора. */
uniform float rgb_mask : hint_range(0.0, 0.6, 0.01) = 0.095;
/** Число триад по ширине экрана. */
uniform float triads : hint_range(100.0, 800.0, 1.0) = 380.0;

group_uniforms Phosphor;
/** Мягкий ореол вокруг светящихся участков. */
uniform float glow : hint_range(0.0, 1.0, 0.01) = 0.36;
/** Радиус свечения в условных пикселях при высоте 900. */
uniform float spread : hint_range(0.5, 6.0, 0.1) = 2.4;
/** Смещение красного и синего каналов у краёв. */
uniform float convergence : hint_range(0.0, 4.0, 0.05) = 0.55;
/** Слабый повтор сигнала справа от ярких контуров. */
uniform float echo : hint_range(0.0, 0.45, 0.01) = 0.065;

group_uniforms Signal;
/** Мелкое зерно видеосигнала. */
uniform float noise_level : hint_range(0.0, 0.18, 0.001) = 0.027;
/** Сила медленно проходящей полосы развёртки. */
uniform float rolling_band : hint_range(0.0, 0.4, 0.005) = 0.085;
/** Обороты за секунду. Отрицательные значения меняют направление. */
uniform float roll_speed : hint_range(-1.0, 1.0, 0.01) = 0.13;
/** Дрожание отдельных строк, в пикселях исходной текстуры. */
uniform float jitter : hint_range(0.0, 2.0, 0.01) = 0.07;
/** Амплитуда колебаний яркости. */
uniform float flicker : hint_range(0.0, 0.08, 0.001) = 0.006;

group_uniforms Picture;
/** Плавное затемнение краёв без обрезки изображения. */
uniform float vignette : hint_range(0.0, 0.75, 0.01) = 0.25;
uniform float brightness : hint_range(0.5, 1.6, 0.01) = 1.06;
uniform float contrast : hint_range(0.6, 1.6, 0.01) = 1.025;
uniform float saturation : hint_range(0.0, 1.6, 0.01) = 1.04;
/** Цвет люминофора. Белый сохраняет исходные цвета. */
uniform vec4 tint : source_color = vec4(1.0);

float hash(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(.06711056, .00583715))));
}

vec3 bright(vec3 c) {
	return c * smoothstep(.34,.95,max(c.r,max(c.g,c.b)));
}

#define SAMPLE_LIGHT(pos) bright(texture(TEXTURE, clamp(pos,vec2(0.),vec2(1.))).rgb)

void fragment() {
	vec3 original = texture(TEXTURE,UV).rgb;
	vec2 step_uv = max(fwidth(UV),TEXTURE_PIXEL_SIZE);
	vec2 pixel = TEXTURE_PIXEL_SIZE / (900.0 * TEXTURE_PIXEL_SIZE.y);
	vec2 centered = UV*2.-1.;
	float edge = dot(centered,centered)*.5;
	float t = animate ? TIME : 0.;
	float frame = floor(t*30.);
	float row = floor(UV.y*line_count);
	float roll = .5+.5*cos(TAU*(UV.y-roll_speed*t));
	roll = pow(roll,24.);
	vec2 uv = UV;
	uv.x += jitter * TEXTURE_PIXEL_SIZE.x * (hash(vec2(row,frame))-.5) * (1.+roll);
	vec2 offset = centered * pixel * convergence * edge;
	vec3 col = vec3(texture(TEXTURE,uv+offset).r,texture(TEXTURE,uv).g,texture(TEXTURE,uv-offset).b);

	// Soft additive light, concentrated on trace peaks instead of the dark field.
	if (glow > 0.) {
		vec2 d = pixel * spread;
		vec3 halo = SAMPLE_LIGHT(uv+vec2(d.x,0.)) + SAMPLE_LIGHT(uv-vec2(d.x,0.))
			+ SAMPLE_LIGHT(uv+vec2(0.,d.y)) + SAMPLE_LIGHT(uv-vec2(0.,d.y));
		halo += .55*(SAMPLE_LIGHT(uv+1.6*d) + SAMPLE_LIGHT(uv-1.6*d)
			+ SAMPLE_LIGHT(uv+vec2(-1.6,1.6)*d) + SAMPLE_LIGHT(uv+vec2(1.6,-1.6)*d));
		col += (1.-col)*halo*(glow/6.2);
	}
	col += echo*SAMPLE_LIGHT(uv-vec2(pixel.x*5.,0.))*(1.-col);

	// Suppress the raster before it can alias at smaller display resolutions.
	float lines = scanlines*(1.-smoothstep(.31,.5,step_uv.y*line_count));
	float mask = rgb_mask*(1.-smoothstep(.30,.5,step_uv.x*triads));
	col *= 1.-lines*(.35+.55*cos(UV.y*line_count*TAU));
	col *= 1.+mask*cos(UV.x*triads*TAU+vec3(0.,-2.0944,2.0944));
	col *= 1.+rolling_band*roll+flicker*(hash(vec2(frame,5.))-.5)*2.;
	col += rolling_band*roll*vec3(.055,.105,.115);
	col = mix(vec3(dot(col,vec3(.2126,.7152,.0722))),col,saturation);
	col = (col-.18)*contrast+.18;
	col *= tint.rgb*brightness*(1.-vignette*edge*edge);
	col += noise_level*(hash(floor(UV/step_uv)+vec2(frame,frame*3.))-.5);
	COLOR = vec4(mix(original,clamp(col,0.,1.),strength),1.);
}


