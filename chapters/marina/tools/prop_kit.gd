extends RefCounted
## Инструменты блокинга отдельных предметов (build_props.gd): формы с фасками,
## тела вращения, гнутые трубы, мягкие сумки, экраны, тумблеры.
##
## Предмет состоит из именованных частей: use("Door", ...) выбирает часть, дальше
## все формы попадают в неё. Каждая часть — один MeshInstance3D, по поверхности
## на материал, поэтому детальный блокинг не стоит сотен отрисовок.
##
## Координаты: начало — середина предмета на полу, лицо в +Z, метры, градусы.
## tf — дополнительная система координат для наклонных панелей и боковых стенок.

const DIR := "res://chapters/marina/"
const MAIN_POWER := &"marina_main_power"
const SMOOTH := 0.78    ## косинус угла, до которого ребро сглаживается

var root: Node3D
var tf := Transform3D.IDENTITY
var _parts := {}        ## имя → {node, tools: {материал → SurfaceTool}}
var _current: Dictionary
var _mats := {}


func begin() -> void:
	root = Node3D.new()
	root.name = "Blockout"
	_parts.clear()
	tf = Transform3D.IDENTITY


## Выбрать часть; при первом вызове задаются её место (оно же точка вращения),
## поворот, родитель и признак lit — «гаснет без основного питания».
func use(nm: String, at := Vector3.ZERO, rot := Vector3.ZERO, parent := "", lit := false) -> void:
	tf = Transform3D.IDENTITY
	if not _parts.has(nm):
		var node := MeshInstance3D.new()
		node.name = nm
		node.transform = pose(at, rot)
		(_parts[parent].node if parent != "" else root).add_child(node)
		node.owner = root
		if lit:
			node.add_to_group(MAIN_POWER, true)
		_parts[nm] = {"node": node, "tools": {}}
	_current = _parts[nm]


## Собрать меши и сохранить поддерево Blockout одной двоичной сценой.
func save(path: String) -> Dictionary:
	var tris := 0
	for part: Dictionary in _parts.values():
		if part.tools.is_empty():
			continue
		var mesh := ImporterMesh.new()      # он умеет строить LOD
		for material: String in part.tools:
			var st: SurfaceTool = part.tools[material]
			st.index()
			var arrays := st.commit_to_arrays()
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat(material), material)
			tris += arrays[Mesh.ARRAY_INDEX].size() / 3
		mesh.generate_lods(60.0, 25.0, [])
		part.node.mesh = mesh.get_mesh()
	var box := AABB()
	var first := true
	for part: Dictionary in _parts.values():
		if part.node.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var node: Node = part.node
		while node != root:
			xf = node.transform * xf
			node = node.get_parent()
		box = xf * part.node.mesh.get_aabb() if first else box.merge(xf * part.node.mesh.get_aabb())
		first = false
	var scene := PackedScene.new()
	var err := scene.pack(root)
	if err == OK:
		err = ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("%s: %s" % [path, error_string(err)])
	var parts := _parts.size()
	root.free()
	return {"parts": parts, "tris": tris, "box": box}


func mat(nm: String) -> Material:
	if not _mats.has(nm):
		_mats[nm] = load(DIR + "materials/%s.tres" % nm)
	return _mats[nm]


static func pose(pos: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * PI / 180.0), pos)


## Система координат наклонной панели пульта: low и high — нижний и верхний край
## (z, y). X вправо, Y вверх по панели, Z наружу, начало — в середине.
static func slope(low: Vector2, high: Vector2) -> Transform3D:
	var y := Vector3(0, high.y - low.y, high.x - low.x).normalized()
	var mid := (low + high) * 0.5
	return Transform3D(Basis(Vector3.RIGHT, y, Vector3.RIGHT.cross(y)), Vector3(0, mid.y, mid.x))


# =============================================================== треугольники
func _st(material: String) -> SurfaceTool:
	if not _current.tools.has(material):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_current.tools[material] = st
	return _current.tools[material]


## a, b, c — против часовой стрелки, если смотреть снаружи.
static func _tri(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-14:
		return
	for v: Array in [[a, na], [c, nc], [b, nb]]:
		st.set_normal((xf.basis * v[1]).normalized())
		st.add_vertex(xf * v[0])


static func _quad(st: SurfaceTool, xf: Transform3D, p: Array, n: Array) -> void:
	_tri(st, xf, p[0], p[1], p[2], n[0], n[1], n[2])
	_tri(st, xf, p[0], p[2], p[3], n[0], n[2], n[3])


# ============================================================ основные формы
## Призма: многоугольник XY, вытянутый вдоль Z, с фаской bevel на обоих торцах.
## taper — клин: во сколько раз Z-размер растёт на метр вдоль −X (секции дугой).
func prism(material: String, poly: PackedVector2Array, depth: float, xf: Transform3D, bevel := 0.0, taper := 0.0) -> void:
	xf = tf * xf
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var st := _st(material)
	var count := poly.size()
	var edge: Array[Vector2] = []
	for i in count:
		var d := (poly[(i + 1) % count] - poly[i]).normalized()
		edge.append(Vector2(d.y, -d.x))
	var inner := PackedVector2Array()
	var normals: Array = []          # [нормаль вершины для прошлого ребра, для следующего]
	for i in count:
		var before := edge[(i + count - 1) % count]
		var after := edge[i]
		var sum := before + after
		inner.append(poly[i] - sum / maxf(0.35, 1.0 + before.dot(after)) * bevel)
		var smooth := sum.normalized()
		normals.append([smooth, smooth] if before.dot(after) > SMOOTH else [before, after])
	var high := 0.0
	for p in poly:
		high = maxf(high, p.x)
	var z := func(p: Vector2, side: float, cut: float) -> Vector3:
		return Vector3(p.x, p.y, side * (depth * 0.5 + (high - p.x) * taper - cut))
	for i in count:
		var j := (i + 1) % count
		var na := Vector3(normals[i][1].x, normals[i][1].y, 0)
		var nb := Vector3(normals[j][0].x, normals[j][0].y, 0)
		_quad(st, xf, [z.call(poly[i], -1.0, bevel), z.call(poly[j], -1.0, bevel), z.call(poly[j], 1.0, bevel), z.call(poly[i], 1.0, bevel)], [na, nb, nb, na])
		if bevel > 0.0:
			for side: float in [1.0, -1.0]:
				var fa := (na + Vector3(0, 0, side)).normalized()
				var fb := (nb + Vector3(0, 0, side)).normalized()
				var q := [z.call(poly[i], side, bevel), z.call(poly[j], side, bevel), z.call(inner[j], side, 0.0), z.call(inner[i], side, 0.0)]
				var n := [fa, fb, fb, fa]
				if side < 0.0:
					q.reverse()
					n.reverse()
				_quad(st, xf, q, n)
	var flat := Geometry2D.triangulate_polygon(inner)
	for side: float in [1.0, -1.0]:
		var n := Vector3(0, 0, side)
		for t in range(0, flat.size(), 3):
			var a := inner[flat[t]]
			var b := inner[flat[t + 1]]
			var c := inner[flat[t + 2]]
			if ((b - a).cross(c - a) > 0.0) != (side > 0.0):
				var swap := b
				b = c
				c = swap
			_tri(st, xf, z.call(a, side, 0.0), z.call(b, side, 0.0), z.call(c, side, 0.0), n, n, n)


static func rounded(w: float, h: float, r: float, steps := 4) -> PackedVector2Array:
	r = minf(r, minf(w, h) * 0.499)
	var out := PackedVector2Array()
	for corner in 4:
		var c := Vector2((w * 0.5 - r) * (1 if corner in [0, 3] else -1), (h * 0.5 - r) * (1 if corner < 2 else -1))
		for i in steps + 1:
			out.append(c + Vector2.from_angle(PI * 0.5 * (corner + float(i) / steps)) * r)
	return out


static func disc(r: float, segments := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in segments:
		out.append(Vector2.from_angle(TAU * i / segments) * r)
	return out


func box(material: String, size: Vector3, pos: Vector3, rot := Vector3.ZERO, bevel := -1.0) -> void:
	if bevel < 0.0:
		bevel = minf(0.012, size[size.min_axis_index()] * 0.25)
	var w := size.x * 0.5
	var h := size.y * 0.5
	var poly := PackedVector2Array([Vector2(w, h), Vector2(-w, h), Vector2(-w, -h), Vector2(w, -h)])
	if bevel > 0.0:
		poly = PackedVector2Array([Vector2(w, h - bevel), Vector2(w - bevel, h), Vector2(bevel - w, h), Vector2(-w, h - bevel),
			Vector2(-w, bevel - h), Vector2(bevel - w, -h), Vector2(w - bevel, -h), Vector2(w, bevel - h)])
	prism(material, poly, size.z, pose(pos, rot), bevel)


## Солнечная панель макета: cells — сколько ячеек по X и Z. Развёртка своя: текстура
## solar (4 × 4 ячейки) рассчитана на настоящую ферму в метрах и на макет не годится.
func solar_sheet(material: String, size: Vector3, pos: Vector3, cells: Vector2i) -> void:
	var st := _st(material)
	var xf := tf * pose(pos)
	var h := size * 0.5
	var uv := Vector2(cells) / 4.0
	for side: float in [1.0, -1.0]:
		var p := [Vector3(-h.x, h.y * side, h.z), Vector3(h.x, h.y * side, h.z), Vector3(h.x, h.y * side, -h.z), Vector3(-h.x, h.y * side, -h.z)]
		var t := [Vector2(0, uv.y), uv, Vector2(uv.x, 0), Vector2.ZERO]
		var order := [0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]
		for i: int in order:
			st.set_normal((xf.basis * Vector3(0, side, 0)).normalized())
			st.set_uv(t[i])
			st.add_vertex(xf * p[i])


## Плита со скруглёнными углами в плоскости XY.
func slab(material: String, size: Vector3, r: float, pos: Vector3, rot := Vector3.ZERO, bevel := -1.0) -> void:
	prism(material, rounded(size.x, size.y, r), size.z, pose(pos, rot), minf(0.015, size.z * 0.3) if bevel < 0.0 else bevel)


## Рамка: скруглённый прямоугольник с проёмом. hole = 0 — толщина задаётся border.
func frame(material: String, size: Vector3, r: float, border: float, pos: Vector3, rot := Vector3.ZERO) -> void:
	_ring_prism(material, rounded(size.x, size.y, r, 5), rounded(size.x - border * 2.0, size.y - border * 2.0, maxf(r - border, 0.012), 5), size.z, tf * pose(pos, rot))


## Плоское кольцо вокруг оси Z.
func flat_ring(material: String, r: float, r_in: float, depth: float, pos: Vector3, rot := Vector3.ZERO, segments := 32) -> void:
	_ring_prism(material, disc(r, segments), disc(r_in, segments), depth, tf * pose(pos, rot))


func _ring_prism(material: String, outer: PackedVector2Array, inner: PackedVector2Array, depth: float, xf: Transform3D) -> void:
	var st := _st(material)
	var count := outer.size()
	var d := depth * 0.5
	var b := minf(0.012, depth * 0.25)
	var normal := func(poly: PackedVector2Array, i: int, prev: bool) -> Vector3:
		var e1 := (poly[i] - poly[(i + count - 1) % count]).normalized()
		var e2 := (poly[(i + 1) % count] - poly[i]).normalized()
		var e := (e1 + e2).normalized() if e1.dot(e2) > SMOOTH else (e1 if prev else e2)
		return Vector3(e.y, -e.x, 0)
	for i in count:
		var j := (i + 1) % count
		var oa := Vector3(outer[i].x, outer[i].y, 0)
		var ob := Vector3(outer[j].x, outer[j].y, 0)
		var ia := Vector3(inner[i].x, inner[i].y, 0)
		var ib := Vector3(inner[j].x, inner[j].y, 0)
		var na: Vector3 = normal.call(outer, i, false)
		var nb: Vector3 = normal.call(outer, j, true)
		var ma: Vector3 = -normal.call(inner, i, false)
		var mb: Vector3 = -normal.call(inner, j, true)
		var f := Vector3(0, 0, d)
		var s := Vector3(0, 0, d - b)
		_quad(st, xf, [oa - s, ob - s, ob + s, oa + s], [na, nb, nb, na])
		_quad(st, xf, [ib - s, ia - s, ia + s, ib + s], [mb, ma, ma, mb])
		for side: float in [1.0, -1.0]:
			var zn := Vector3(0, 0, side)
			var oa2 := oa - na * b + f * side
			var ob2 := ob - nb * b + f * side
			var ia2 := ia - ma * b + f * side
			var ib2 := ib - mb * b + f * side
			for q: Array in [[[oa + s * side, ob + s * side, ob2, oa2], [na + zn, nb + zn, nb + zn, na + zn]],
					[[oa2, ob2, ib2, ia2], [zn, zn, zn, zn]],
					[[ia2, ib2, ib + s * side, ia + s * side], [ma + zn, mb + zn, mb + zn, ma + zn]]]:
				if side < 0.0:
					q[0].reverse()
					q[1].reverse()
				_quad(st, xf, q[0], q[1])


## Тело вращения вокруг Y. profile: (радиус, высота) снизу вверх; профиль можно
## развернуть обратно внутрь, тогда получится толстая стенка.
func lathe(material: String, profile: Array, pos: Vector3, rot := Vector3.ZERO, segments := 28) -> void:
	var st := _st(material)
	var xf := tf * pose(pos, rot)
	var edge: Array[Vector2] = []
	for i in profile.size() - 1:
		var d: Vector2 = (profile[i + 1] - profile[i]).normalized()
		edge.append(Vector2(d.y, -d.x))
	for i in edge.size():
		var low := edge[i]
		var high := edge[i]
		if i > 0 and edge[i].dot(edge[i - 1]) > SMOOTH:
			low = (edge[i] + edge[i - 1]).normalized()
		if i + 1 < edge.size() and edge[i].dot(edge[i + 1]) > SMOOTH:
			high = (edge[i] + edge[i + 1]).normalized()
		for s in segments:
			var a := TAU * s / segments
			var b := TAU * (s + 1) / segments
			var at := func(p: Vector2, angle: float) -> Vector3:
				return Vector3(sin(angle) * p.x, p.y, cos(angle) * p.x)
			_quad(st, xf, [at.call(profile[i], a), at.call(profile[i], b), at.call(profile[i + 1], b), at.call(profile[i + 1], a)],
					[at.call(low, a), at.call(low, b), at.call(high, b), at.call(high, a)])


## Цилиндр вдоль Y (rot = (90, 0, 0) — вдоль Z) с фаской.
func cyl(material: String, r: float, h: float, pos: Vector3, rot := Vector3.ZERO, r_top := -1.0, segments := 20, bevel := -1.0) -> void:
	var t := r if r_top < 0.0 else r_top
	var b := minf(0.012, minf(minf(r, t), h) * 0.25) if bevel < 0.0 else bevel
	lathe(material, [Vector2(0, -h * 0.5), Vector2(r - b, -h * 0.5), Vector2(r, b - h * 0.5), Vector2(t, h * 0.5 - b), Vector2(t - b, h * 0.5), Vector2(0, h * 0.5)], pos, rot, segments)


## Эллипсоид; soft < 1 делает из него мягкую подушку (сумки, ткань).
func ball(material: String, size: Vector3, pos: Vector3, rot := Vector3.ZERO, soft := 1.0, segments := 18) -> void:
	var st := _st(material)
	var xf := tf * pose(pos, rot)
	var rows := segments / 2
	var power := func(v: float, e: float) -> float: return signf(v) * pow(absf(v), e)
	var point := func(i: int, j: int) -> Vector3:
		var lat := -PI * 0.5 + PI * i / rows
		var lon := TAU * j / segments
		return Vector3(power.call(cos(lat), soft) * power.call(sin(lon), soft), power.call(sin(lat), soft), power.call(cos(lat), soft) * power.call(cos(lon), soft)) * size * 0.5
	var normal := func(i: int, j: int) -> Vector3:
		var lat := -PI * 0.5 + PI * i / rows
		var lon := TAU * j / segments
		var e := 2.0 - soft
		return Vector3(power.call(cos(lat), e) * power.call(sin(lon), e), power.call(sin(lat), e), power.call(cos(lat), e) * power.call(cos(lon), e)) / size
	for i in rows:
		for j in segments:
			_quad(st, xf, [point.call(i, j), point.call(i, j + 1), point.call(i + 1, j + 1), point.call(i + 1, j)],
					[normal.call(i, j).normalized(), normal.call(i, j + 1).normalized(), normal.call(i + 1, j + 1).normalized(), normal.call(i + 1, j).normalized()])


## Гнутая труба по точкам; bend — радиус скругления, ribs — гофра с этим шагом.
func tube(material: String, points: Array, r: float, bend := 0.0, ribs := 0.0, closed := false, segments := 10) -> void:
	var path: Array[Vector3] = []
	for i in points.size():
		if bend <= 0.0 or i == 0 or i == points.size() - 1:
			path.append(points[i])
			continue
		var p: Vector3 = points[i]
		var a: Vector3 = p + (points[i - 1] - p).limit_length(minf(bend, p.distance_to(points[i - 1]) * 0.49))
		var b: Vector3 = p + (points[i + 1] - p).limit_length(minf(bend, p.distance_to(points[i + 1]) * 0.49))
		for t in 6:
			var k := t / 5.0
			path.append(a.lerp(p, k).lerp(p.lerp(b, k), k))
	if ribs > 0.0:
		path = _resampled(path, ribs * 0.5)
	var st := _st(material)
	var xf := tf
	var count := path.size()
	var rings: Array = []
	var side := Vector3.ZERO
	for i in count:
		var prev := path[(i + count - 1) % count] if closed or i > 0 else path[i]
		var next := path[(i + 1) % count] if closed or i < count - 1 else path[i]
		var dir := (next - prev).normalized()
		if side == Vector3.ZERO:
			side = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT)
		side = (side - dir * side.dot(dir)).normalized()
		var up := side.cross(dir)
		var radius := r * (0.84 if ribs > 0.0 and i % 2 else 1.0)
		var ring: Array = []
		for s in segments:
			var n := side * cos(TAU * s / segments) + up * sin(TAU * s / segments)
			ring.append([path[i] + n * radius, n])
		rings.append([ring, dir])
	for i in (count if closed else count - 1):
		var a: Array = rings[i][0]
		var b: Array = rings[(i + 1) % count][0]
		for s in segments:
			var t := (s + 1) % segments
			_quad(st, xf, [a[t][0], a[s][0], b[s][0], b[t][0]], [a[t][1], a[s][1], b[s][1], b[t][1]])
	if not closed:
		for end: Array in [[0, -1.0], [count - 1, 1.0]]:
			var ring: Array = rings[end[0]][0]
			var n: Vector3 = rings[end[0]][1] * end[1]
			for s in range(1, segments - 1):
				var b := s + 1 if end[1] > 0.0 else s
				var c := s if end[1] > 0.0 else s + 1
				_tri(st, xf, ring[0][0], ring[b][0], ring[c][0], n, n, n)


static func _resampled(path: Array[Vector3], step: float) -> Array[Vector3]:
	var out: Array[Vector3] = [path[0]]
	var left := step
	for i in path.size() - 1:
		var at := path[i]
		var length := at.distance_to(path[i + 1])
		while length >= left and length > 0.0:
			at = at.move_toward(path[i + 1], left)
			length -= left
			left = step
			out.append(at)
		left -= length
	return out


## Точки дуги в плоскости, заданной поворотом rot (0° — вправо, 90° — вверх).
static func arc(center: Vector3, r: float, from: float, to: float, steps: int, rot := Vector3.ZERO) -> Array:
	var basis := Basis.from_euler(rot * PI / 180.0)
	var out: Array = []
	for i in steps + 1:
		var a := deg_to_rad(lerpf(from, to, float(i) / steps))
		out.append(center + basis * Vector3(cos(a) * r, sin(a) * r, 0))
	return out


## Тор вокруг оси Z (rot = (90, 0, 0) — лежит горизонтально).
func ring(material: String, r: float, thick: float, pos: Vector3, rot := Vector3.ZERO, steps := 36, segments := 8) -> void:
	var points := arc(pos, r, 0.0, 360.0, steps, rot)
	points.pop_back()
	tube(material, points, thick, 0.0, 0.0, true, segments)


# ========================================================== готовые детали
## Винты по углам прямоугольника w × h вокруг pos; смотрят по +Z.
func bolts(w: float, h: float, pos: Vector3, rot := Vector3.ZERO, r := 0.011, material := "metal_dark") -> void:
	var basis := Basis.from_euler(rot * PI / 180.0)
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			bolt(pos + basis * Vector3(w * x, h * y, 0), rot, r, material)


func bolt(pos: Vector3, rot := Vector3.ZERO, r := 0.011, material := "metal_dark") -> void:
	var turned := Basis.from_euler(rot * PI / 180.0) * Basis(Vector3.RIGHT, PI / 2)
	cyl(material, r, r * 0.9, pos, turned.get_euler() * 180.0 / PI, -1.0, 6, r * 0.2)


## Съёмная панель с винтами.
func panel(material: String, w: float, h: float, pos: Vector3, rot := Vector3.ZERO, r := 0.035, inset := 0.04) -> void:
	slab(material, Vector3(w, h, 0.02), r, pos, rot, 0.006)
	bolts(w - inset * 2.0, h - inset * 2.0, pos + Basis.from_euler(rot * PI / 180.0) * Vector3(0, 0, 0.011), rot)


## Поручень между a и b, вынесенный на out, с фланцами у основания.
func rail(a: Vector3, b: Vector3, out: Vector3, r := 0.018, material := "handrail", flange := "metal_dark") -> void:
	tube(material, [a, a + out, b + out, b], r, out.length() * 0.7)
	var turn := Basis(Quaternion(Vector3.UP, out.normalized())).get_euler() * 180.0 / PI
	for p: Vector3 in [a, b]:
		cyl(flange, r * 1.8, 0.018, p + out.normalized() * 0.006, turn, -1.0, 14)


## Экран в раме: корпус и погашенное стекло. Изображение — отдельно, glow().
func screen(w: float, h: float, pos: Vector3, rot := Vector3.ZERO, border := 0.03, material := "navy", depth := 0.03) -> void:
	frame(material, Vector3(w + border * 2.0, h + border * 2.0, depth), border * 1.5, border, pos, rot)
	slab("screen_off", Vector3(w + 0.01, h + 0.01, 0.01), 0.015, pos, rot, 0.0)


## Светящееся изображение экрана того же размера; вызывать в своей части.
func glow(material: String, w: float, h: float, pos: Vector3, rot := Vector3.ZERO) -> void:
	slab(material, Vector3(w, h, 0.006), 0.015, pos + Basis.from_euler(rot * PI / 180.0) * Vector3(0, 0, 0.006), rot, 0.0)


## Линии графика поверх изображения.
func graph(material: String, w: float, h: float, pos: Vector3, rot := Vector3.ZERO, phase := 0.0) -> void:
	var xf := pose(pos, rot)
	for line in 2:
		var points: Array = []
		for i in 15:
			var t := i / 14.0
			points.append(xf * Vector3((t - 0.5) * w * 0.82, h * (0.2 - 0.4 * line) + sin(t * 11.0 + phase + line * 1.7) * h * 0.12, 0.011))
		tube(material, points, minf(w, h) * 0.012, 0.0, 0.0, false, 4)


## Детали на панели: позиции в плоскости, +Z — наружу (удобно вместе с tf).
func knob(x: float, y: float, r := 0.035) -> void:
	cyl("metal_dark", r * 1.25, 0.008, Vector3(x, y, 0.004), Vector3(90, 0, 0), -1.0, 18)
	cyl("navy", r, r * 1.0, Vector3(x, y, r * 0.5), Vector3(90, 0, 0), r * 0.85, 18)
	box("hull_light", Vector3(r * 0.16, r * 0.8, 0.004), Vector3(x, y + r * 0.4, r * 1.0), Vector3.ZERO, 0.0)


func rocker(x: float, y: float, w := 0.035, h := 0.06, up := true) -> void:
	slab("metal_dark", Vector3(w * 1.35, h * 1.25, 0.01), 0.008, Vector3(x, y, 0.004))
	box("navy", Vector3(w, h, 0.022), Vector3(x, y, 0.014), Vector3(14 if up else -14, 0, 0))


func toggle(x: float, y: float, up := true, tip := "metal_dark") -> void:
	slab("metal_dark", Vector3(0.036, 0.055, 0.01), 0.008, Vector3(x, y, 0.004))
	var d := Vector3(0, 0.6 if up else -0.6, 1.0).normalized()
	tube(tip, [Vector3(x, y, 0.005), Vector3(x, y, 0.005) + d * 0.055], 0.0085, 0.0, 0.0, false, 8)


func key(material: String, x: float, y: float, w := 0.045, h := 0.045, z := 0.02) -> void:
	slab(material, Vector3(w, h, z), 0.008, Vector3(x, y, z * 0.5), Vector3.ZERO, 0.006)


## Клавиатура: основание и ряды клавиш; лежит в плоскости панели.
func keyboard(w: float, h: float, x: float, y: float, cols := 12, rows := 4) -> void:
	slab("navy", Vector3(w, h, 0.022), 0.015, Vector3(x, y, 0.011))
	var step := Vector2((w - 0.03) / cols, (h - 0.03) / rows)
	for r in rows:
		for c in cols:
			if r == 0 and c > 2 and c < cols - 3:
				continue
			var edge := c == 0 or c >= cols - 2
			box("hull_mid" if edge else "hull_light", Vector3(step.x * 0.84, step.y * 0.82, 0.014),
					Vector3(x - w * 0.5 + 0.015 + step.x * (c + 0.5), y - h * 0.5 + 0.015 + step.y * (r + 0.5), 0.027), Vector3.ZERO, 0.0)
	box("hull_light", Vector3(step.x * (cols - 6) * 0.97, step.y * 0.82, 0.014), Vector3(x, y - h * 0.5 + 0.015 + step.y * 0.5, 0.027), Vector3.ZERO, 0.0)


## Вентиляционные прорези.
func vents(w: float, pitch: float, count: int, pos: Vector3, rot := Vector3.ZERO, material := "rubber") -> void:
	var basis := Basis.from_euler(rot * PI / 180.0)
	for i in count:
		slab(material, Vector3(w, pitch * 0.42, 0.008), pitch * 0.2, pos + basis * Vector3(0, pitch * (i - (count - 1) * 0.5), 0), rot, 0.0)


## Листок с записями на скотче.
func note(w: float, h: float, pos: Vector3, rot := Vector3.ZERO, material := "paper") -> void:
	var saved := tf
	tf = tf * pose(pos, rot)
	box(material, Vector3(w, h, 0.004), Vector3(0, 0, 0.003), Vector3(-2, 0, 0), 0.0)
	for i in 4:
		box("navy", Vector3(w * (0.7 if i < 3 else 0.4), 0.004, 0.002), Vector3(-w * (0.0 if i < 3 else 0.15), h * (0.22 - 0.15 * i), 0.007), Vector3.ZERO, 0.0)
	tf = saved


## Скоба для ноги: подошва на полу и дуга над ней; y_wall — крепление к корпусу.
func foot_loop(x: float, z: float, back := 0.14) -> void:
	slab("metal_dark", Vector3(0.17, 0.22, 0.02), 0.05, Vector3(x, 0.03, z), Vector3(-90, 0, 0))
	tube("metal_dark", [Vector3(x - 0.075, 0.03, z), Vector3(x - 0.075, 0.15, z + 0.01), Vector3(x + 0.075, 0.15, z + 0.01), Vector3(x + 0.075, 0.03, z)], 0.014, 0.07)
	for side: float in [-0.06, 0.06]:
		box("metal_dark", Vector3(0.022, 0.03, back), Vector3(x + side, 0.07, z - 0.08 - back * 0.4), Vector3(14, 0, 0))
	box("metal_dark", Vector3(0.19, 0.1, 0.02), Vector3(x, 0.1, z - 0.08 - back * 0.85))


## Скоба-перекладина для ног на тумбе: две гнутые трубы и планка.
func foot_bar(x: float, z: float, w := 0.3) -> void:
	for side: float in [-0.5, 0.5]:
		var px := x + w * side
		for y: float in [0.27, 0.13]:
			slab("metal_dark", Vector3(0.06, 0.07, 0.014), 0.012, Vector3(px, y, z + 0.006))
		tube("metal_dark", [Vector3(px, 0.27, z), Vector3(px, 0.27, z + 0.13), Vector3(px, 0.05, z + 0.15)], 0.014, 0.08)
		tube("metal_dark", [Vector3(px, 0.13, z), Vector3(px, 0.05, z + 0.15)], 0.012)
	tube("metal_dark", [Vector3(x - w * 0.56, 0.05, z + 0.15), Vector3(x + w * 0.56, 0.05, z + 0.15)], 0.014)


## Корпус шкафа: толстая скруглённая рама, задняя стенка, накладки по бокам.
## Задняя плоскость в z_back, лицо в z_back + size.z. Внутри пусто.
func cabinet(size: Vector3, z_back: float, side_material: String, frame_material := "frame_blue", border := 0.07, back_material := "navy") -> void:
	var mid := Vector3(0, size.y * 0.5, z_back + size.z * 0.5)
	frame(frame_material, size, 0.11, border, mid)
	slab(back_material, Vector3(size.x - 0.04, size.y - 0.04, 0.03), 0.09, Vector3(0, size.y * 0.5, z_back + 0.018))
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(0, 90 * side, 0)
		var x := size.x * 0.5 * side
		box(side_material, Vector3(0.016, size.y - 0.34, size.z - 0.03), Vector3(x, size.y * 0.5, mid.z), Vector3.ZERO, 0.005)
		bolts(size.z - 0.1, size.y - 0.42, Vector3(x + 0.01 * side, size.y * 0.5, mid.z), turn)
		# Светлая накладка по переднему ребру.
		box(side_material, Vector3(border - 0.014, size.y - 0.34, 0.014), Vector3(x - border * 0.5 * side, size.y * 0.5, z_back + size.z + 0.002), Vector3.ZERO, 0.004)
	for y: float in [border * 0.5, size.y - border * 0.5]:
		box(side_material, Vector3(size.x - 0.3, border - 0.014, 0.014), Vector3(0, y, z_back + size.z + 0.002), Vector3.ZERO, 0.004)


## Сетка из шнура, натянутая на прямоугольник.
func net(w: float, h: float, pos: Vector3, cols := 6, rows := 4, sag := 0.02) -> void:
	for c in cols + 1:
		var x := w * (float(c) / cols - 0.5)
		tube("rubber", [pos + Vector3(x, -h * 0.5, 0), pos + Vector3(x * 0.92, 0, sag), pos + Vector3(x, h * 0.5, 0)], 0.005, 0.06, 0.0, false, 5)
	for r in rows + 1:
		var y := h * (float(r) / rows - 0.5)
		tube("rubber", [pos + Vector3(-w * 0.5, y, 0), pos + Vector3(0, y * 0.92, sag), pos + Vector3(w * 0.5, y, 0)], 0.005, 0.1, 0.0, false, 5)


## Мягкая сумка со швом-молнией, ремнём, пряжкой и биркой.
func bag(size: Vector3, pos: Vector3, cloth: String, tag := "", straps := "h") -> void:
	ball(cloth, size * Vector3(1.04, 1.04, 1.04), pos, Vector3.ZERO, 0.3, 24)
	var f := pos.z + size.z * 0.5 + 0.012
	tube("strap", [Vector3(pos.x - size.x * 0.44, pos.y + size.y * 0.33, f - 0.006), Vector3(pos.x + size.x * 0.44, pos.y + size.y * 0.33, f - 0.006)], 0.004, 0.0, 0.0, false, 5)
	if straps == "h":
		box("strap", Vector3(size.x * 0.97, 0.034, 0.012), Vector3(pos.x, pos.y, f), Vector3.ZERO, 0.003)
	else:
		box("strap", Vector3(0.034, size.y * 0.97, 0.012), Vector3(pos.x, pos.y, f), Vector3.ZERO, 0.003)
	slab("navy", Vector3(0.07, 0.05, 0.022), 0.01, Vector3(pos.x, pos.y, f + 0.006))
	if tag != "":
		slab(tag, Vector3(0.1, 0.055, 0.01), 0.008, Vector3(pos.x + size.x * 0.28, pos.y - size.y * 0.3, f))


## Вентиль: обод со спицами на штоке, ось вдоль Z.
func wheel(r: float, pos: Vector3, rot := Vector3.ZERO, material := "metal_dark", spokes := 4) -> void:
	var saved := tf
	tf = tf * pose(pos, rot)
	ring(material, r, r * 0.14, Vector3(0, 0, 0.05), Vector3.ZERO, 24, 8)
	for i in spokes:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / spokes + 0.4) * r
		tube(material, [Vector3(0, 0, 0.045), d + Vector3(0, 0, 0.05)], r * 0.1, 0.0, 0.0, false, 6)
	cyl(material, r * 0.28, 0.06, Vector3(0, 0, 0.04), Vector3(90, 0, 0), -1.0, 12)
	tf = saved


## Круглый стрелочный прибор, лицом в +Z.
func gauge(r: float, pos: Vector3, angle := 40.0) -> void:
	cyl("metal_dark", r, 0.04, pos, Vector3(90, 0, 0), -1.0, 24)
	cyl("paper", r * 0.82, 0.006, pos + Vector3(0, 0, 0.02), Vector3(90, 0, 0), -1.0, 24, 0.0)
	var dir := Vector3.UP.rotated(Vector3.BACK, deg_to_rad(angle))
	tube("navy", [pos + Vector3(0, -r * 0.2, 0.026), pos + Vector3(0, -r * 0.2, 0.026) + dir * r * 0.8], r * 0.035, 0.0, 0.0, false, 5)
	for i in 7:
		var d := Vector3.UP.rotated(Vector3.BACK, deg_to_rad(-75.0 + 25.0 * i))
		box("navy", Vector3(r * 0.05, r * 0.16, 0.003), pos + Vector3(0, -r * 0.2, 0.024) + d * r * 0.86, Vector3(0, 0, -75 + 25 * i), 0.0)


## Фланец: диск с болтами по кругу, ось Y.
func flange(r: float, h: float, pos: Vector3, count := 8, material := "metal", bolt_r := 0.026) -> void:
	cyl(material, r, h, pos, Vector3.ZERO, -1.0, 32)
	for i in count:
		var a := TAU * (i + 0.5) / count
		cyl("metal_dark", bolt_r, h + bolt_r * 1.6, pos + Vector3(sin(a), 0, cos(a)) * (r - bolt_r * 1.5), Vector3.ZERO, -1.0, 6, bolt_r * 0.15)
