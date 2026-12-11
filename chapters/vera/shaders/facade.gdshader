shader_type spatial;
// Временный фасад жилого дома: окна по мировым координатам,
// чтобы любые коробки читались как дома. Ночью часть окон тускло светится.
render_mode diffuse_burley;

uniform vec3 wall : source_color = vec3(0.55, 0.5, 0.44);
uniform vec3 frame_col : source_color = vec3(0.2, 0.17, 0.14);
uniform vec3 glass : source_color = vec3(0.08, 0.09, 0.11);
uniform float night = 0.0;
uniform float ruined = 0.0;
uniform vec3 tint = vec3(1.0);

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = wall * tint;
	float rough = 0.92;
	vec3 emit = vec3(0.0);
	if (abs(wnrm.y) < 0.5) {
		float u = abs(wnrm.x) > abs(wnrm.z) ? wpos.z : wpos.x;
		vec2 g = vec2(u / 3.2, (wpos.y - 0.4) / 3.1);
		vec2 c = floor(g);
		vec2 f = fract(g);
		// Цоколь.
		if (wpos.y < 0.7) {
			base *= 0.6;
		} else if (c.y >= 0.0) {
			float win = step(0.3, f.x) * step(f.x, 0.7) * step(0.3, f.y) * step(f.y, 0.85);
			float frm = step(0.26, f.x) * step(f.x, 0.74) * step(0.26, f.y) * step(f.y, 0.89);
			float h = hash(c + floor(wpos.xz * 0.01));
			if (frm > 0.5) base = frame_col;
			if (win > 0.5) {
				base = glass;
				rough = 0.25;
				float lit = step(0.86, h) * night * (1.0 - ruined);
				emit = vec3(0.9, 0.48, 0.18) * lit * 0.55;
				base = mix(base, vec3(0.32, 0.2, 0.1), lit);
			}
		}
		// Межэтажный карниз.
		float band = step(0.95, fract((wpos.y - 0.4) / 3.1));
		base = mix(base, wall * tint * 0.75, band);
	}
	base *= mix(1.0, 0.55, ruined);
	ALBEDO = base;
	ROUGHNESS = rough;
	EMISSION = emit;
}
