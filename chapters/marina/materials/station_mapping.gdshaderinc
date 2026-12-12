// Развёртка деталей, собранных из примитивов: у BoxMesh и CylinderMesh нет
// развёртки в метрах, поэтому она считается здесь. Текстуры всегда одного
// масштаба, рисунок идёт вдоль длинной стороны детали, рёбра известны точно.
//
// shape задаёт сборщик (station_kit.gd) у каждого экземпляра:
//   0 — любая сетка: проекция с трёх сторон, рёбра неизвестны;
//   1 — BoxMesh;  2 — CylinderMesh с rings = 0.

instance uniform int shape : hint_range(0, 2) = 0;

uniform float tile : hint_range(0.02, 5.0, 0.01) = 1.0;      // метров на повтор
uniform float edge_radius : hint_range(0.0, 0.05, 0.001) = 0.008;

varying vec3 local_pos;
varying vec3 local_nrm;
varying vec3 half_size;
varying vec2 mesh_uv;
varying flat vec3 seed;

struct Face {
	vec2 uv;        // метры
	vec3 t;         // куда растёт uv.x, в осях детали
	vec3 b;         // куда растёт uv.y
	vec2 edge;      // метров до ребра вдоль t и b
	vec2 side;      // к какому ребру ближе: −1 или 1
	float radius;   // скругление рёбер этой детали
};

vec3 place_seed(vec3 p) {
	p = fract(p * vec3(0.7331, 0.5197, 0.9127) + 0.17);
	p += dot(p, p.yzx + 19.19);
	return fract(vec3(p.x * p.y, p.y * p.z, p.z * p.x) * 43.17);
}

// Поставить в vertex(): varying нельзя заполнять из функции.
#define MAP_VERTEX \
	local_pos = VERTEX; \
	local_nrm = NORMAL; \
	half_size = abs(VERTEX); \
	mesh_uv = UV; \
	seed = place_seed(NODE_POSITION_WORLD);

Face box_face() {
	vec3 a = abs(local_nrm);
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 1.0, 0.0);
	if (a.x > 0.5) {
		t = vec3(0.0, 0.0, 1.0);
	} else if (a.y > 0.5) {
		b = vec3(0.0, 0.0, 1.0);
	}
	if (dot(half_size, t) < dot(half_size, b)) {
		vec3 swap = t;
		t = b;
		b = swap;
	}
	Face f;
	vec2 p = vec2(dot(local_pos, t), dot(local_pos, b));
	vec2 h = vec2(dot(half_size, t), dot(half_size, b));
	f.uv = p;
	f.t = t;
	f.b = b;
	f.edge = h - abs(p);
	f.side = sign(p);
	f.radius = min(edge_radius, 0.3 * min(half_size.x, min(half_size.y, half_size.z)));
	return f;
}

Face cylinder_face() {
	Face f;
	f.side = vec2(1.0);
	if (abs(local_nrm.y) > 0.985) {
		vec2 k = mesh_uv - vec2(mesh_uv.x < 0.5 ? 0.25 : 0.75, 0.75);
		float from_axis = length(local_pos.xz);
		float rim = from_axis / max(length(k) * 4.0, 1e-3);
		f.uv = local_pos.xz;
		f.t = vec3(1.0, 0.0, 0.0);
		f.b = vec3(0.0, 0.0, 1.0);
		f.edge = vec2(rim - from_axis, 1.0);
		f.side = vec2(0.0);
		f.radius = min(edge_radius, 0.2 * rim);
		return f;
	}
	float r = length(local_pos.xz);
	f.t = normalize(vec3(local_pos.z, 0.0, -local_pos.x));
	f.b = normalize(cross(local_nrm, f.t));
	if (f.b.y < 0.0) {
		f.b = -f.b;
	}
	// Целое число повторов по окружности, чтобы шов не читался.
	float turns = max(1.0, round(TAU * r / tile));
	f.uv = vec2(mesh_uv.x * turns * tile, local_pos.y);
	f.edge = vec2(1.0, half_size.y - abs(local_pos.y));
	f.side = vec2(0.0, sign(local_pos.y));
	f.radius = min(edge_radius, 0.3 * min(r, half_size.y));
	return f;
}

// Доля скруглённого ребра: 0 вдали, 1 на самом ребре. Когда ребро тоньше
// пикселя, скругление гаснет и не искрит.
float edge_round(float dist, float radius, float pixel) {
	float k = clamp(1.0 - dist / max(radius, 1e-4), 0.0, 1.0);
	return k * k * clamp(radius / max(pixel * 1.5, 1e-5), 0.0, 1.0);
}
