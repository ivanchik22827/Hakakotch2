extends RefCounted
## Инструменты сборщика станции: оболочка из плоских панелей, примитивы,
## коллизии, свет, маркеры. Планировка модулей — в build_station.gd.
##
## Координаты модуля: вход в начале координат на уровне пола, вглубь — ось −Z.
## Во всех функциях d — глубина от входа (d = −z), x — вправо, y — вверх.

const DIR := "res://chapters/marina/"
const MODULE_SCRIPT := DIR + "scripts/station_module.gd"
const INTERACT_SCRIPT := "res://chapters/euphrosyne/scripts/interactable.gd"
const FONT := "res://chapters/intro/fonts/Jura-Variable.ttf"
const MAIN_POWER := &"marina_main_power"

const THICK := 0.25       ## толщина оболочки
const PANEL := 0.04       ## выступ обшивки
const GAP := 0.025        ## полшва между панелями
const LAYER_PLAYER := 4   ## слой игрока, его видят зоны модулей

var root: Node3D
## Система координат, в которой работают все функции (для повёрнутых стен).
var frame := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()
var _mats := {}
var _meshes := {}


# ================================================================== модуль
func begin(nm: String, display_name: String) -> void:
	root = Node3D.new()
	root.name = nm
	root.set_script(load(MODULE_SCRIPT))
	root.set("display_name", display_name)
	frame = Transform3D.IDENTITY
	rng.seed = nm.hash()
	_meshes.clear()
	for category in ["Geometry", "Equipment", "Lighting", "Collision", "Interaction", "Markers", "Triggers"]:
		add(root, Node3D.new(), category)
	add(root.get_node("Lighting"), Node3D.new(), "Normal")
	add(root.get_node("Lighting"), Node3D.new(), "Emergency")
	for body: Array in [["Shell", 1], ["Equipment", 1], ["LowProps", 2]]:
		var sb := StaticBody3D.new()
		sb.collision_layer = body[1]
		sb.collision_mask = 0
		add(root.get_node("Collision"), sb, body[0])


func save(file: String) -> Error:
	var scene := PackedScene.new()
	var err := scene.pack(root)
	if err == OK:
		err = ResourceSaver.save(scene, DIR + file)
	print("%s  узлов: %d  %s" % [file, root.find_children("*", "", true, false).size(), error_string(err)])
	root.free()
	return err


func add(parent: Node, node: Node, nm: String) -> Node:
	node.name = nm
	parent.add_child(node, true)
	node.owner = root
	return node


func mat(nm: String) -> Material:
	if not _mats.has(nm):
		_mats[nm] = load(DIR + "materials/%s.tres" % nm)
	return _mats[nm]


func at(x: float, d: float, y := 0.0, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, -d))


# ================================================================ оболочка
## Плоская панель оболочки. xf: начало и оси плоскости, +Z смотрит внутрь
## модуля. poly — выпуклый многоугольник в осях X, Y этой плоскости.
## Обшивка режется сеткой cells (столбцы, строки) и не выходит за poly,
## коллизия совпадает с её лицевой стороной. outer — контур тыльной стороны:
## чуть шире poly, чтобы соседние плиты перекрывали стык.
func surface(nm: String, xf: Transform3D, poly: PackedVector2Array, material: String, cells := Vector2i.ONE, outer := PackedVector2Array()) -> void:
	xf = frame * xf
	if outer.is_empty():
		outer = _grown(poly, THICK * 0.6)
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var group := add(root.get_node("Geometry"), Node3D.new(), nm) as Node3D
	group.transform = xf
	var base := SurfaceTool.new()
	base.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prism(base, outer, -THICK, -PANEL, 0.0, true)
	_mesh_node(group, "Base", base.commit(), mat("hull_dark"))
	var panels := SurfaceTool.new()
	panels.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := (hi - lo) / Vector2(cells)
	for i in cells.x:
		for j in cells.y:
			var a := lo + step * Vector2(i, j) + Vector2(GAP, GAP)
			var b := lo + step * Vector2(i + 1, j + 1) - Vector2(GAP, GAP)
			var cell := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
			for piece in Geometry2D.intersect_polygons(cell, _grown(poly, -GAP)):
				if _area(piece) > 0.02:
					_prism(panels, piece, -PANEL, 0.0, 0.018, false)
	_mesh_node(group, "Panels", panels.commit(), mat(material))
	solid_poly("Shell", nm, xf, poly, outer)


## То же для четырёх точек в пространстве; inside — любая точка внутри модуля.
func quad(nm: String, pts: PackedVector3Array, inside: Vector3, material: String, cells := Vector2i.ONE, outer := PackedVector3Array()) -> void:
	var flat := _flatten(pts, inside)
	var plane: Transform3D = flat[0]
	var outer_flat := PackedVector2Array()
	for p in outer:
		var local := plane.affine_inverse() * p
		outer_flat.append(Vector2(local.x, local.y))
	surface(nm, plane, flat[1], material, cells, outer_flat)


## Остекление: рама, переплёт и прозрачная плита, сквозь которую нельзя пройти.
func glazing(nm: String, pts: PackedVector3Array, inside: Vector3, cells := Vector2i.ONE) -> void:
	var flat := _flatten(pts, inside)
	var xf: Transform3D = frame * flat[0]
	var poly: PackedVector2Array = flat[1]
	var group := add(root.get_node("Geometry"), Node3D.new(), nm) as Node3D
	group.transform = xf
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prism(glass, poly, -0.12, -0.09, 0.0, false)
	var pane := _mesh_node(group, "Glass", glass.commit(), mat("glass"))
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in poly.size():
		bar(group, "Frame", _v3(poly[i]), _v3(poly[(i + 1) % poly.size()]), 0.12, 0.22, "metal", Vector3.BACK)
	for i in range(1, cells.x):
		var t := float(i) / cells.x
		bar(group, "Mullion", _v3(poly[0].lerp(poly[1], t)), _v3(poly[3].lerp(poly[2], t)), 0.07, 0.16, "metal", Vector3.BACK)
	for j in range(1, cells.y):
		var t := float(j) / cells.y
		bar(group, "Mullion", _v3(poly[0].lerp(poly[3], t)), _v3(poly[1].lerp(poly[2], t)), 0.07, 0.16, "metal", Vector3.BACK)
	solid_poly("Shell", nm, xf, poly, _grown(poly, THICK * 0.6))


## Стена с прямоугольным проёмом. pts: низ слева, низ справа, верх справа,
## верх слева (если смотреть изнутри). hole — проём от середины низа, в метрах.
## С glass = true проём застеклён.
func wall_with_hole(nm: String, pts: PackedVector3Array, inside: Vector3, hole: Rect2, material: String, glass := false, cells := Vector2i.ONE) -> void:
	var mid := (pts[0] + pts[1]) * 0.5
	var right := (pts[1] - pts[0]).normalized()
	var flat := PackedVector2Array()
	for p in pts:
		flat.append(Vector2((p - mid).dot(right), p.y - mid.y))
	var xf := Transform3D(Basis(right, Vector3.UP, right.cross(Vector3.UP)), mid)
	if xf.basis.z.dot(inside - mid) < 0.0:
		push_error("wall_with_hole %s: точки должны идти слева направо изнутри" % nm)
	polygon_with_hole(nm, xf, flat, hole, material, glass, cells)


func polygon_with_hole(nm: String, xf: Transform3D, poly: PackedVector2Array, hole: Rect2, material: String, glass := false, cells := Vector2i.ONE) -> void:
	const FAR := 50.0
	var pieces := {
		"Left": Rect2(-FAR, -FAR, FAR + hole.position.x, FAR * 2.0),
		"Right": Rect2(hole.end.x, -FAR, FAR, FAR * 2.0),
		"Bottom": Rect2(hole.position.x, -FAR, hole.size.x, FAR + hole.position.y),
		"Top": Rect2(hole.position.x, hole.end.y, hole.size.x, FAR),
	}
	var grown := _grown(poly, THICK * 0.6)
	for side: String in pieces:
		var cut := _rect_poly(pieces[side])
		for piece in Geometry2D.intersect_polygons(cut, poly):
			if _area(piece) > 0.01:
				# Тыльная сторона шире снаружи стены, но не заходит в проём.
				surface(nm + side, xf, piece, material, cells if side in ["Left", "Right"] else Vector2i.ONE,
						Geometry2D.intersect_polygons(cut, grown)[0])
	if glass:
		var pts := PackedVector3Array()
		for p in _rect_poly(hole):
			pts.append(xf * _v3(p))
		glazing(nm + "Window", pts, xf * Vector3(0, hole.get_center().y, 1), Vector2i(maxi(1, roundi(hole.size.x / 1.3)), 1))


## Пол или потолок по плану (x, d). top(x, d) задаёт высоту.
func plate(nm: String, plan: PackedVector2Array, top: Callable, is_floor: bool, material: String, cells: Vector2i) -> void:
	var pts := PackedVector3Array()
	for p in plan:
		pts.append(Vector3(p.x, top.call(p.x, p.y), -p.y))
	quad(nm, pts, pts[0] + (Vector3.UP if is_floor else Vector3.DOWN) * 2.0, material, cells)


## Труба с сечением section (x, y), обходом против часовой стрелки, если
## смотреть от входа. stations: [d, сдвиг по высоте, масштаб сечения].
## skip: ключ "пролёт:грань" — грань не строится, glass — грань стеклянная.
## open — какие торцы (начало, конец) открываются в стену с проёмом: там стенки
## трубы начинаются чуть глубже, чтобы не спорить с лицевой стороной стены.
func tube(nm: String, section: PackedVector2Array, stations: Array, materials: Callable, skip := {}, glass := {}, open := [false, false], ribs := true) -> void:
	var last := stations.size() - 1
	for s in stations.size() - 1:
		for e in section.size():
			var key := "%d:%d" % [s, e]
			if skip.has(key):
				continue
			var a := section[e]
			var b := section[(e + 1) % section.size()]
			var from: Array = stations[s].duplicate()
			var to: Array = stations[s + 1].duplicate()
			if a.y > 0.01 or b.y > 0.01:
				from[0] += 0.15 if s == 0 and open[0] else 0.0
				to[0] -= 0.15 if s + 1 == last and open[1] else 0.0
			var pts := PackedVector3Array([_on_tube(a, from), _on_tube(b, from), _on_tube(b, to), _on_tube(a, to)])
			var inside := (_on_tube(_center(section), from) + _on_tube(_center(section), to)) * 0.5
			if glass.has(key):
				glazing("%s_%d_%d" % [nm, s, e], pts, inside)
				continue
			var length: float = stations[s + 1][0] - stations[s][0]
			var cells := Vector2i(maxi(1, roundi(a.distance_to(b) / 1.1)), maxi(1, roundi(length / 1.2)))
			var side := (b - a).normalized() * THICK * 0.6
			var outer := PackedVector3Array([_on_tube(a - side, from), _on_tube(b + side, from), _on_tube(b + side, to), _on_tube(a - side, to)])
			quad("%s_%d_%d" % [nm, s, e], pts, inside, materials.call(e), cells, outer)
	if ribs:
		for s in stations.size():
			if (s == 0 and open[0]) or (s == last and open[1]):
				continue
			var group := add(root.get_node("Geometry"), Node3D.new(), "%s_Rib_%d" % [nm, s]) as Node3D
			group.transform = frame
			for e in section.size():
				var a := section[e]
				var b := section[(e + 1) % section.size()]
				if a.y < 0.01 and b.y < 0.01:
					continue
				bar(group, "Rib", _on_tube(a, stations[s]), _on_tube(b, stations[s]), 0.1, 0.14, "metal", Vector3.BACK)


func _on_tube(p: Vector2, station: Array) -> Vector3:
	var k: float = station[2] if station.size() > 2 else 1.0
	return Vector3(p.x * k, p.y * k + station[1], -station[0])


# ================================================================ примитивы
func group(nm: String, xf: Transform3D, category := "Equipment") -> Node3D:
	var node := add(root.get_node(category), Node3D.new(), nm) as Node3D
	node.transform = frame * xf
	return node


## Деталь гаснет (скрывается), когда станция остаётся без основного питания.
func powered(node: Node3D) -> Node3D:
	node.add_to_group(MAIN_POWER, true)
	return node


func _mesh_node(parent: Node, nm: String, mesh: Mesh, material: Material, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = xf
	return add(parent, node, nm)


func _cached(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


func _pose(pos: Vector3, rot: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * PI / 180.0), pos)


func box(parent: Node, nm: String, size: Vector3, pos: Vector3, material: String, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := _cached("box%s" % size, func() -> Mesh:
		var m := BoxMesh.new()
		m.size = size
		return m)
	return _mesh_node(parent, nm, mesh, mat(material), _pose(pos, rot))


func cyl(parent: Node, nm: String, r: float, h: float, pos: Vector3, material: String, rot := Vector3.ZERO, r_top := -1.0, segments := 24) -> MeshInstance3D:
	var mesh := _cached("cyl%s" % [[r, h, r_top, segments]], func() -> Mesh:
		var m := CylinderMesh.new()
		m.bottom_radius = r
		m.top_radius = r if r_top < 0.0 else r_top
		m.height = h
		m.radial_segments = segments
		m.rings = 1
		return m)
	return _mesh_node(parent, nm, mesh, mat(material), _pose(pos, rot))


func ball(parent: Node, nm: String, r: float, pos: Vector3, material: String, stretch := 1.0, segments := 20) -> MeshInstance3D:
	var mesh := _cached("ball%s" % [[r, stretch, segments]], func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0 * stretch
		m.radial_segments = segments
		m.rings = maxi(1, segments / 2)
		return m)
	return _mesh_node(parent, nm, mesh, mat(material), _pose(pos, Vector3.ZERO))


func ring(parent: Node, nm: String, r: float, tube_r: float, pos: Vector3, material: String, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := _cached("ring%s" % [[r, tube_r]], func() -> Mesh:
		var m := TorusMesh.new()
		m.inner_radius = r - tube_r
		m.outer_radius = r + tube_r
		m.rings = 32
		m.ring_segments = 10
		return m)
	return _mesh_node(parent, nm, mesh, mat(material), _pose(pos, rot))


## Брус от a до b; up — куда смотрит его толщина depth.
func bar(parent: Node, nm: String, a: Vector3, b: Vector3, width: float, depth: float, material: String, up := Vector3.UP) -> MeshInstance3D:
	var dir := (b - a).normalized()
	if absf(dir.dot(up)) > 0.99:
		up = Vector3.RIGHT
	var side := dir.cross(up).normalized()
	var node := box(parent, nm, Vector3(width, depth, a.distance_to(b) + width * 0.5), Vector3.ZERO, material)
	node.transform = Transform3D(Basis(side, side.cross(dir), -dir), (a + b) * 0.5)
	return node


## Труба или кабель по точкам.
func pipe(parent: Node, nm: String, points: Array, r: float, material: String) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var dir := (b - a).normalized()
		var node := cyl(parent, nm, r, a.distance_to(b), Vector3.ZERO, material, Vector3.ZERO, -1.0, 12)
		node.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir)) if dir.y > -0.999 else Basis(Vector3.RIGHT, PI), (a + b) * 0.5)
		if i > 0:
			ball(parent, nm + "Joint", r, a, material, 1.0, 12)


## Экран: тёмная панель и светящееся изображение, которое гаснет без питания.
func screen(parent: Node, nm: String, size: Vector2, pos: Vector3, rot: Vector3, glow: String, backup := false) -> Node3D:
	var node := add(parent, Node3D.new(), nm) as Node3D
	node.transform = _pose(pos, rot)
	box(node, "Bezel", Vector3(size.x + 0.07, size.y + 0.07, 0.05), Vector3(0, 0, -0.03), "rubber")
	box(node, "Off", Vector3(size.x, size.y, 0.01), Vector3.ZERO, "screen_off")
	var image := add(node, Node3D.new(), "Image") as Node3D
	if not backup:
		powered(image)
	box(image, "Field", Vector3(size.x * 0.96, size.y * 0.94, 0.004), Vector3(0, 0, 0.006), "screen_on")
	box(image, "Head", Vector3(size.x * 0.88, size.y * 0.08, 0.004), Vector3(0, size.y * 0.37, 0.01), glow)
	for i in 3:
		var w := size.x * rng.randf_range(0.25, 0.8)
		box(image, "Row", Vector3(w, size.y * 0.06, 0.004), Vector3((w - size.x * 0.88) * 0.5, size.y * (0.16 - 0.2 * i), 0.01), glow)
	return node


func text(parent: Node, nm: String, value: String, pos: Vector3, rot := Vector3.ZERO, height := 0.16, color := Color.WHITE) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.font = load(FONT)
	label.font_size = 64
	label.pixel_size = height / 46.0
	label.outline_size = 0
	label.modulate = color
	label.shaded = false
	label.transform = _pose(pos, rot)
	return add(parent, label, nm)


# ================================================================ коллизии
func _shape(body: String, nm: String, shape: Shape3D, xf: Transform3D) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = xf
	add(root.get_node("Collision/" + body), node, nm)


func solid_poly(body: String, nm: String, xf: Transform3D, poly: PackedVector2Array, outer: PackedVector2Array) -> void:
	var points := PackedVector3Array()
	for p in poly:
		points.append(Vector3(p.x, p.y, 0.0))
	for p in outer:
		points.append(Vector3(p.x, p.y, -THICK))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_shape(body, nm, shape, xf)


## Коллизия оборудования owner_node. low — предмет ниже камеры: игрока
## останавливает, но камеру не подталкивает.
func block(owner_node: Node3D, size: Vector3, center: Vector3, low := false) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_shape("LowProps" if low else "Equipment", owner_node.name, shape, owner_node.transform * Transform3D(Basis.IDENTITY, center))


func block_round(owner_node: Node3D, r: float, h: float, center: Vector3, low := false) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	_shape("LowProps" if low else "Equipment", owner_node.name, shape, owner_node.transform * Transform3D(Basis.IDENTITY, center))


# ============================================================= свет и точки
func lamp(mode: String, nm: String, pos: Vector3, color: Color, energy: float, reach: float, shadow := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.1
	light.shadow_enabled = shadow
	light.shadow_blur = 1.6
	light.light_specular = 0.4
	light.position = frame * pos
	return add(root.get_node("Lighting/" + mode), light, nm)


## Светильник-полоса: свечение без источника света.
func strip(mode: String, a: Vector3, b: Vector3, width: float, material := "") -> void:
	if material == "":
		material = "light_emergency" if mode == "Emergency" else "light_panel"
	var node := bar(root.get_node("Lighting/" + mode), "Strip", a, b, width, 0.04, material)
	node.transform = frame * node.transform
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func marker(nm: String, pos: Vector3, look_at := Vector3.INF, yaw := 0.0) -> void:
	var node := Marker3D.new()
	node.gizmo_extents = 0.4
	node.transform = frame * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	if look_at != Vector3.INF:
		node.transform = frame * Transform3D(Basis.looking_at(look_at - pos), pos)
	add(root.get_node("Markers"), node, nm)


func zone(pos: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = LAYER_PLAYER
	area.monitorable = false
	area.transform = frame * Transform3D(Basis.IDENTITY, pos)
	add(root.get_node("Triggers"), area, "Zone")
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	add(area, node, "Shape")


## Точка взаимодействия: игрок стоит в pos, терминал впереди него (−Z точки).
func interact(id: String, xf: Transform3D, radius: float, prompt_height: float, glow: String, beacon: Vector3, grip: Array[Transform3D], look := Vector3.INF) -> void:
	var point := Node3D.new()
	point.set_script(load(INTERACT_SCRIPT))
	point.set("id", id)
	point.set("radius", radius)
	point.set("prompt_height", prompt_height)
	point.transform = frame * xf
	add(root.get_node("Interaction"), point, "I_" + id)
	# Место тела и кистей, когда Марина держится за ручку терминала (marina_body.gd, approach).
	var hold := add(point, Marker3D.new(), "Grip") as Node3D
	hold.transform = grip[0]
	for i in 2:
		var hand := add(hold, Marker3D.new(), ["HandL", "HandR"][i]) as Node3D
		hand.transform = grip[0].affine_inverse() * grip[i + 1]
	if look != Vector3.INF:   # куда она при этом смотрит
		(add(hold, Marker3D.new(), "Look") as Node3D).position = grip[0].affine_inverse() * look
	var mark := add(point, Node3D.new(), "Beacon") as Node3D
	mark.position = beacon
	ball(mark, "Gem", 0.085, Vector3.ZERO, glow, 1.7, 4)
	var light := OmniLight3D.new()
	light.light_color = (mat(glow) as StandardMaterial3D).emission
	light.light_energy = 0.7
	light.omni_range = 2.2
	add(mark, light, "Light")


# =============================================================== геометрия
static func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, 0.0)


static func _rect_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func _center(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in poly:
		sum += p
	return sum / poly.size()


static func _area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for i in poly.size():
		sum += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(sum) * 0.5


static func _grown(poly: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := Geometry2D.offset_polygon(poly, by, Geometry2D.JOIN_MITER)
	return out[0] if out.size() > 0 else poly


## Плоскость по точкам: [Transform3D с +Z внутрь, многоугольник в её осях].
static func _flatten(pts: PackedVector3Array, inside: Vector3) -> Array:
	var origin := pts[0]
	var x := (pts[1] - pts[0]).normalized()
	var n := x.cross(pts[pts.size() - 1] - pts[0]).normalized()
	if n.dot(inside - origin) < 0.0:
		n = -n
	var y := n.cross(x)
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2((p - origin).dot(x), (p - origin).dot(y)))
	return [Transform3D(Basis(x, y, n), origin), poly]


## Призма над poly от z0 до z1 с фаской у лицевой стороны z1.
static func _prism(st: SurfaceTool, poly: PackedVector2Array, z0: float, z1: float, bevel: float, back: bool) -> void:
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var count := poly.size()
	var center := _center(poly)
	var top := PackedVector2Array()
	for p in poly:
		top.append(p + (center - p).normalized() * bevel * 1.4)
	for i in range(1, count - 1):
		_tri(st, Vector3(top[0].x, top[0].y, z1), Vector3(top[i].x, top[i].y, z1), Vector3(top[i + 1].x, top[i + 1].y, z1))
		if back:
			_tri(st, Vector3(poly[0].x, poly[0].y, z0), Vector3(poly[i + 1].x, poly[i + 1].y, z0), Vector3(poly[i].x, poly[i].y, z0))
	for i in count:
		var j := (i + 1) % count
		var a := Vector3(poly[i].x, poly[i].y, z0)
		var b := Vector3(poly[j].x, poly[j].y, z0)
		var c := Vector3(top[j].x, top[j].y, z1)
		var d := Vector3(top[i].x, top[i].y, z1)
		_tri(st, a, b, c)
		_tri(st, a, c, d)


## a, b, c — против часовой стрелки, если смотреть снаружи.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	for p: Vector3 in [a, c, b]:
		st.set_normal(n)
		st.add_vertex(p)
