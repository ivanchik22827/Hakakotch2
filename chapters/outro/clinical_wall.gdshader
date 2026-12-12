shader_type spatial;

uniform sampler2D plaster : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 wall_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wall_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

float band(float distance_to_line, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(distance_to_line));
}

void fragment() {
	// Continuous metre coordinates keep the tile courses aligned at corners.
	bool side = abs(wall_normal.x) > 0.5;
	vec2 p = vec2(side ? world.z : world.x, world.y);
	float aa = max(0.0006, 0.55 * length(fwidth(p)));
	float grain = texture(plaster, p * 4.5).r - 0.5;
	float wash = texture(plaster, p * 0.62).r - 0.5;
	float height = p.y - 1.19;
	float lower = 1.0 - smoothstep(-aa, aa, height);
	vec2 size = mix(vec2(1.16, 2.1), vec2(0.32, 0.16), lower);
	vec2 grid = (vec2(p.x, height) + vec2(0.69, 0.0)) / size;
	vec2 edge = (0.5 - abs(fract(grid) - 0.5)) * size;
	float joint = min(edge.x, edge.y);
	float tile = fract(sin(dot(floor(grid), vec2(72.41, 12.87))) * 1278.2);
	vec3 ceramic = mix(vec3(0.026, 0.081, 0.079), vec3(0.045, 0.124, 0.118), tile);
	vec3 paint = vec3(0.31, 0.32, 0.275) * (1.0 + grain * 0.18 + wash * 0.085);
	vec3 base = mix(paint, ceramic, lower);
	base *= 1.0 - 0.60 * band(joint, 0.0025, aa) - 0.13 * exp(-joint * 70.0);
	base *= 1.0 - 0.34 * exp(-abs(height) * 16.0);
	// Brushed cap and recessed shadow line.
	base = mix(base, vec3(0.026, 0.039, 0.041), band(height, 0.037, aa));
	base = mix(base, vec3(0.24, 0.19, 0.128) * (1.0 + grain * 0.3), band(height, 0.015, aa));
	base *= 0.54 + 0.46 * smoothstep(0.0, 0.38, min(world.z + 2.92, 3.93 - abs(world.x)));
	base *= 0.42 + 0.58 * smoothstep(0.0, 0.28, min(p.y, 3.23 - p.y));
	float bevel = exp(-joint * 165.0) * lower;
	vec2 tilt = sign(0.5 - fract(grid)) * step(edge, edge.yx) * bevel;
	NORMAL_MAP = vec3(0.5 + tilt * 0.14 + vec2(grain, wash) * 0.023, 1.0);
	ROUGHNESS = mix(0.83, 0.39, lower) + grain * 0.1;
	// Ribbed translucent upper wall panel with a recessed perimeter.
	if (side && world.x > 0.0) {
		vec2 bounds = vec2(1.06, 0.81) - abs(p - vec2(0.99, 2.17));
		float border = min(bounds.x, bounds.y);
		float glass = smoothstep(0.0, 0.008, border);
		float rib = sin(p.x * 185.0);
		float glow = smoothstep(0.0, 0.23, border) * (0.82 + 0.12 * rib + wash * 0.12);
		float frame = smoothstep(-0.068, -0.063, border);
		base = mix(base, vec3(0.027, 0.041, 0.044), frame);
		base = mix(base, vec3(0.13, 0.22, 0.24) * (1.0 + 0.22 * rib), glass);
		EMISSION = vec3(0.24, 0.46, 0.51) * glow;
	}
	ALBEDO = base;
}
