shader_type spatial;
// Видимый конус фонаря/прожектора: лёгкая дымка в луче, без яркой кромки.
// Аддитивный, глубину не пишет. Там, где конус упирается в землю или стену,
// он плавно гаснет (сравнение с буфером глубины), поэтому на поверхности
// остаётся только мягкое пятно самого света, а не светящийся контур.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.9, 0.62);
uniform float strength = 0.12;
uniform float cone_height = 14.0;
uniform float surface_fade = 1.6;   // метры: на таком расстоянии до поверхности дымка гаснет
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

varying float v_along;

void vertex() {
	// Верх цилиндра (+Y) — дальний конец конуса.
	v_along = clamp((VERTEX.y + cone_height * 0.5) / cone_height, 0.0, 1.0);
}

void fragment() {
	// Расстояние от фрагмента конуса до ближайшей поверхности за ним.
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	float gap = max((-view.z) - (-VERTEX.z), 0.0);
	float near_surface = smoothstep(0.0, surface_fade, gap);
	// Центр луча (взгляд почти вдоль нормали) ярче, края конуса гаснут в ноль.
	float facing = abs(dot(NORMAL, VIEW));
	float body = smoothstep(0.05, 0.9, facing);
	// Мягкий старт у стекла и затухание к дальнему концу.
	// max(): на дальнем краю 1 - v_along после интерполяции бывает чуть меньше
	// нуля, pow() даёт NaN — это и была яркая белая дуга по краю пятна.
	float along = smoothstep(0.0, 0.12, v_along) * pow(max(1.0 - v_along, 0.0), 1.8);
	ALBEDO = clamp(color * strength * body * along * near_surface, vec3(0.0), vec3(1.0));
}
