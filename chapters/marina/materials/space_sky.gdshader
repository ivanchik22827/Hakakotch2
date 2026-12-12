shader_type sky;

// Космос за иллюминаторами: тёмный фон, звёзды, слабая полоса Млечного Пути.

uniform vec3 deep : source_color = vec3(0.004, 0.007, 0.018);
uniform vec3 haze : source_color = vec3(0.09, 0.1, 0.19);
uniform float star_density = 90.0;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 cell = floor(EYEDIR * star_density);
	vec3 local = fract(EYEDIR * star_density) - 0.5;
	float pick = hash(cell);
	float star = step(0.975, pick) * smoothstep(0.32, 0.05, length(local)) * mix(0.4, 2.2, hash(cell + 7.0));
	float band = exp(-12.0 * pow(dot(EYEDIR, normalize(vec3(0.35, 0.8, -0.45))), 2.0));
	COLOR = deep + haze * band * 0.35 + star * mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), hash(cell + 3.0));
}
