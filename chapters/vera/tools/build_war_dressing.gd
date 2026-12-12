extends SceneTree
## Собирает «антураж войны» главы Веры в отдельную сцену war_dressing.tscn,
## которая стоит в vera.tscn узлом World/WarDressing. Саму vera.tscn не трогает.
##
##   Godot --path . --script res://chapters/vera/tools/build_war_dressing.gd
##   (если не было картинок: затем Godot --headless --path . --import и ещё раз)
## Без --headless: в нём нет видеокарты, и щебень (MultiMesh) сохранится пустым.
##
## Что внутри: битый кирпич и щебень (MultiMesh), воронки, гарь, копоть над
## окнами, кучи завалов, сгоревшие машины, брошенный скарб, мёртвые деревья,
## порванные провода, колючая проволока, немецкие таблички и плакаты, метки
## огня (Marker3D с метой «fire» = размер). Всё, у чего есть столкновения,
## держится в стороне от меток врагов, патрулей, пары и чекпоинтов; если
## место занято, скрипт пишет «ЗАНЯТО» и предмет не ставит.

const Lib := preload("res://chapters/vera/tools/model_lib.gd")
const DIR := "res://chapters/vera/"
const TEX := DIR + "textures/war/"
const RES := DIR + "models/war/"
const A := "res://Artemiy/"
const X0 := -12.0
const X1 := 252.0

## Фасады-руины: [x от, x до, сторона z].
const RUINS := [[50.0, 72.0, 1.0], [174.0, 200.0, 1.0], [18.0, 40.0, -1.0]]

## Воронки: [x, z, поперечник пятна].
const CRATERS := [
	[-3.0, 1.5, 4.2], [12.0, 1.0, 3.6], [24.5, 2.5, 4.4], [37.0, -5.5, 3.4], [46.0, 0.5, 4.6], [69.5, -1.5, 3.2],
	[91.0, 1.5, 4.6], [105.0, -2.5, 3.4], [124.0, 5.0, 4.2], [134.0, 1.0, 4.8], [152.0, -5.5, 3.4], [166.0, -1.5, 4.4],
	[172.0, 5.0, 3.6], [186.0, 2.0, 4.8], [198.0, -4.5, 3.6], [221.0, 1.5, 4.8], [233.0, -4.0, 4.0], [243.0, 4.5, 4.2],
	[30.0, -24.0, 3.2], [126.0, -24.5, 3.0], [206.0, -23.5, 3.2], [146.0, 24.0, 3.6],
]

var world: Node3D
var out: Node3D
var keep: Array = []       # [точка, радиус] — сюда твёрдое не ставить
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 1943
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEX))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RES))
	if not ResourceLoader.exists(TEX + "crater.png") or "--textures" in OS.get_cmdline_user_args():
		_paint_textures()
		print("Текстуры нарисованы. Запустите --import и затем этот скрипт ещё раз.")
		quit()
		return
	_run()


func _run() -> void:
	var L: Node = load(DIR + "vera.tscn").instantiate()
	L.set_script(null)
	root.add_child(L)
	await process_frame
	world = L.get_node("World")
	var old := world.get_node_or_null("WarDressing")
	if old:
		old.free()
	_collect_keep(L)
	out = Node3D.new()
	out.name = "WarDressing"
	_piles()
	_wrecks()
	_belongings()
	_trees()
	_barbed()
	_signs()
	_wires()
	_fires()
	_debris()
	_decals()
	for n in out.find_children("*", "", true, false):
		if not _inside_instance(n):
			n.owner = out
	var ps := PackedScene.new()
	ps.pack(out)
	var err := ResourceSaver.save(ps, DIR + "war_dressing.tscn")
	print("war_dressing.tscn: ", error_string(err), ", узлов ", out.find_children("*", "", true, false).size())
	out.free()
	quit()


func _inside_instance(n: Node) -> bool:
	var p := n.get_parent()
	while p and p != out:
		if p.scene_file_path != "":
			return true
		p = p.get_parent()
	return false


# ---------------- где нельзя ----------------

func _collect_keep(L: Node) -> void:
	for nm in ["Encounters", "Marks", "Checkpoints", "Patrols"]:
		for m in L.get_node(nm).find_children("*", "Marker3D", true, false):
			if m.name != "Look":
				keep.append([(m as Node3D).global_position, 1.3])
	for b in L.find_children("*", "Node3D", true, false):
		var model := String(b.get_meta("model", ""))
		if model == "Мешки":
			keep.append([(b as Node3D).global_position, 3.0])
		elif model in ["Завал", "Завал_стены", "Грузовик", "Танк_PzIV", "Танк_Т34"]:
			keep.append([(b as Node3D).global_position, 3.4])
		elif model in ["Машина", "Ёж", "Бочка", "Фонарь_столб"]:
			keep.append([(b as Node3D).global_position, 1.6 if model == "Машина" else 0.4])
	# Маршруты патрулей: вдоль всей ломаной.
	for r in L.get_node("Patrols").get_children():
		var ms: Array = []
		for m in r.get_children():
			if m is Marker3D:
				ms.append((m as Node3D).global_position)
		for i in ms.size():
			_keep_line(ms[i], ms[(i + 1) % ms.size()], 1.0)
	# Полоса пары и проход у железной дороги.
	_keep_line(Vector3(126, 0, -8.15), Vector3(187, 0, -8.15), 0.9)
	_keep_line(Vector3(72, 0, -4), Vector3(80, 0, -12), 1.2)
	_keep_line(Vector3(80, 0, -36), Vector3(80, 0, 36), 2.6)
	# Проходы между домами, через которые идёт Вера.
	_keep_line(Vector3(104, 0, -22), Vector3(104, 0, -6), 3.2)
	_keep_line(Vector3(222, 0, -22), Vector3(222, 0, -6), 2.0)


func _keep_line(a: Vector3, b: Vector3, r: float) -> void:
	var n := maxi(1, int(a.distance_to(b)))
	for i in n + 1:
		keep.append([a.lerp(b, float(i) / n), r])


func _free(p: Vector3, r: float) -> bool:
	for k in keep:
		var q: Vector3 = k[0]
		if Vector2(q.x - p.x, q.z - p.z).length() < r + float(k[1]):
			return false
	return true


## Ближайшее свободное место вдоль улицы (до reach метров в обе стороны).
func _place(p: Vector3, r: float, what: String, reach := 10.0) -> Variant:
	for i in int(reach / 0.5) + 1:
		for s: float in [1.0, -1.0]:
			var q := p + Vector3(i * 0.5 * s, 0, 0)
			if _free(q, r):
				return q
	print("ЗАНЯТО: ", what, " ", p.snappedf(0.1))
	return null


func _group(nm: String) -> Node3D:
	var g := Node3D.new()
	g.name = nm
	out.add_child(g)
	return g


func _ground(z: float) -> float:
	return 0.14 if absf(z) > 7.0 and absf(z) < 9.0 else 0.0


## Предмет из готовой модели. size — длина самой длинной стороны, rot —
## градусы, solid — со столкновениями (точную форму по мешу делает
## scripts/mesh_collision.gd, ему нужна коробка Col), r — сколько места занимает.
func _item(g: Node3D, nm: String, path: String, p: Vector3, size: float, rot: Vector3, r: float, burnt := false) -> Node3D:
	var at: Variant = _place(p, r, nm)
	if at == null:
		return null
	p = at
	var n := StaticBody3D.new()
	n.name = nm
	n.collision_mask = 0
	n.position = p
	n.set_meta("model", "Обломок")
	if burnt:
		n.set_meta("burnt", true)
	g.add_child(n, true)
	var vis := Node3D.new()
	vis.name = "Visual"
	n.add_child(vis)
	var m: Node3D = load(path).instantiate()
	m.name = "Model"
	vis.add_child(m)
	var ab: AABB = Lib.model_aabb(m)
	var k := size / maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
	m.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -ab.get_center() * k) * m.transform
	# Наклонённый предмет всё равно лежит на земле самой нижней точкой.
	var b := Basis.from_euler(rot * PI / 180.0)
	var h := ab.size * k * 0.5
	var ext := Vector3(
		absf(b.x.x) * h.x + absf(b.y.x) * h.y + absf(b.z.x) * h.z,
		absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z,
		absf(b.x.z) * h.x + absf(b.y.z) * h.y + absf(b.z.z) * h.z)
	vis.transform = Transform3D(b, Vector3(0, ext.y, 0))
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var box := BoxShape3D.new()
	box.size = ext * 2.0
	cs.shape = box
	cs.position = Vector3(0, ext.y, 0)
	n.add_child(cs)
	keep.append([p, r])
	return n


# ---------------- щебень ----------------

func _mat(c: Color, normal := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if normal:
		m.normal_enabled = true
		m.normal_texture = load(DIR + "textures/slabs_normal.png")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 1.7
	return m


## Колотый камень: коробка со сбитыми углами, плоские грани.
func _chunk(size: Vector3, jitter: float, mat: Material) -> ArrayMesh:
	var v: Array = []
	for i in 8:
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * 0.5
		v.append((s + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jitter) * size)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for q in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[q[i]])
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


func _debris() -> void:
	var g := _group("Debris")
	# [имя, меш, сколько, масштаб от-до, разброс яркости, высота над землёй]
	var kinds := [
		["brick", _chunk(Vector3(0.25, 0.1, 0.125), 0.1, _mat(Color(0.44, 0.22, 0.155))), 3000, 0.7, 1.3, 0.35, 0.04],
		["concrete", _chunk(Vector3(0.36, 0.2, 0.28), 0.22, _mat(Color(0.43, 0.4, 0.365))), 1500, 0.4, 1.5, 0.3, 0.06],
		["slab", _chunk(Vector3(0.95, 0.13, 0.6), 0.16, _mat(Color(0.4, 0.365, 0.33))), 240, 0.6, 1.4, 0.25, 0.05],
		["plank", _chunk(Vector3(1.5, 0.03, 0.14), 0.05, _mat(Color(0.2, 0.145, 0.1))), 420, 0.5, 1.2, 0.5, 0.03],
		["paper", _chunk(Vector3(0.21, 0.004, 0.29), 0.06, _mat(Color(0.62, 0.58, 0.49), false)), 420, 0.8, 1.2, 0.3, 0.015],
	]
	for k in kinds:
		var by_chunk := {}
		for i in int(k[2]):
			var p := _debris_point(k[0] == "slab")
			var s := rng.randf_range(k[3], k[4])
			var tilt := 0.06 if k[0] == "paper" else 0.25
			var b := Basis.from_euler(Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt)))
			var c := int(floorf((p.x - X0) / 44.0))
			if not by_chunk.has(c):
				by_chunk[c] = []
			var sh := 1.0 - rng.randf() * float(k[5])
			by_chunk[c].append([Transform3D(b.scaled(Vector3.ONE * s), p + Vector3(0, float(k[6]) * s, 0)), Color(sh, sh, sh)])
		for c in by_chunk:
			_multimesh(g, "%s_%d" % [k[0], c], k[1], by_chunk[c], 110.0 if k[0] == "slab" else 75.0)
	_casings(g)


func _multimesh(g: Node3D, nm: String, mesh: Mesh, list: Array, far: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])
	var path := RES + nm + ".res"
	ResourceSaver.save(mm, path, ResourceSaver.FLAG_COMPRESS)
	mm.take_over_path(path)
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far
	g.add_child(mi)


## Где лежит щебень: под стенами густо, у руин — ещё гуще, посреди улицы редко.
func _debris_point(big: bool) -> Vector3:
	while true:
		var roll := rng.randf()
		var x := rng.randf_range(X0, X1)
		var z := 0.0
		if roll < 0.28:
			var r: Array = RUINS[rng.randi() % RUINS.size()]
			x = rng.randf_range(r[0] - 2.0, r[1] + 2.0)
			z = float(r[2]) * (9.0 - absf(rng.randfn(0.0, 1.9)))
		elif roll < 0.62:
			z = (1.0 if rng.randf() < 0.5 else -1.0) * (9.0 - absf(rng.randfn(0.0, 0.8)))
		elif roll < 0.72:
			z = rng.randf_range(-7, 7)
		elif roll < 0.82:
			# Выброс из воронок: кольцом вокруг ямы.
			var c: Array = CRATERS[rng.randi() % CRATERS.size()]
			var away := Vector2.from_angle(rng.randf() * TAU) * float(c[2]) * rng.randf_range(0.22, 0.62)
			x = float(c[0]) + away.x
			z = float(c[1]) + away.y
		else:
			z = (27.0 - absf(rng.randfn(0.0, 0.5))) if rng.randf() < 0.5 else (21.0 + absf(rng.randfn(0.0, 0.5)))
			if rng.randf() < 0.55:
				z = -z
		if absf(z) > 27.0 or absf(x - 80.0) < 3.0:
			continue
		# Крупные плиты не лежат под ногами у врагов и пары.
		if big and (absf(z) < 6.5 or not _free(Vector3(x, 0, z), 0.5)):
			continue
		return Vector3(x, _ground(z), z)
	return Vector3.ZERO


## Стреляные гильзы за каждым укреплением, где сидели стрелки.
func _casings(g: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.52, 0.24)
	m.metallic = 0.85
	m.roughness = 0.35
	m.vertex_color_use_as_albedo = true
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.01
	cyl.height = 0.062
	cyl.radial_segments = 6
	cyl.rings = 0
	cyl.material = m
	var list: Array = []
	for b in world.get_node("Props").get_children():
		if String(b.get_meta("model", "")) != "Мешки" or absf((b as Node3D).global_position.z) > 9.5:
			continue
		var t := (b as Node3D).global_transform
		for i in 26:
			var p := t * Vector3(rng.randfn(0.0, 0.7), 0.0, -rng.randf_range(0.7, 2.6))
			var lie := Basis.from_euler(Vector3(PI * 0.5, rng.randf() * TAU, 0)).scaled(Vector3.ONE * 1.3)
			list.append([Transform3D(lie, Vector3(p.x, _ground(p.z) + 0.014, p.z)), Color.WHITE])
	_multimesh(g, "casings", cyl, list, 0.0)


# ---------------- пятна ----------------

func _decal(g: Node3D, nm: String, tex: String, p: Vector3, size: Vector3, b: Basis, alpha := 1.0) -> void:
	var d := Decal.new()
	d.name = nm
	d.texture_albedo = load(TEX + tex)
	d.size = size
	d.transform = Transform3D(b, p)
	d.modulate = Color(1, 1, 1, alpha)
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.distance_fade_enabled = true
	d.distance_fade_begin = 70.0
	d.distance_fade_length = 25.0
	g.add_child(d, true)


func _decals() -> void:
	var g := _group("Decals")
	for c in CRATERS:
		_decal(g, "Воронка", "crater.png", Vector3(c[0], 0, c[1]), Vector3(c[2], 0.7, c[2]), Basis(Vector3.UP, rng.randf() * TAU))
	for i in 34:
		var z := rng.randf_range(-8, 8) if i % 3 else rng.randf_range(21.5, 26.5) * (1.0 if rng.randf() < 0.4 else -1.0)
		var s := rng.randf_range(2.4, 5.5)
		_decal(g, "Гарь", "scorch.png", Vector3(rng.randf_range(X0, X1), 0, z), Vector3(s, 0.7, s), Basis(Vector3.UP, rng.randf() * TAU), rng.randf_range(0.45, 0.85))
	for i in 64:
		var s := rng.randf_range(5.0, 9.0)
		_decal(g, "Грязь", "grime.png", Vector3(X0 + (X1 - X0) * (i + rng.randf()) / 64.0, 0, rng.randf_range(-8, 8)), Vector3(s, 0.7, s), Basis(Vector3.UP, rng.randf() * TAU), rng.randf_range(0.5, 0.9))
	# Копоть над окнами и следы пуль — на фасадах проспекта и задних улиц.
	for b in world.get_node("Buildings").find_children("*", "Node3D", true, false):
		var model := String(b.get_meta("model", ""))
		var c := (b as Node3D).global_position
		if not model in ["Дом4", "Руина2"] or absf(c.z) > 22.0 or c.x < X0 or c.x > X1:
			continue
		var s := signf(c.z)
		var ruin := model == "Руина2"
		var floors: Array = [4.6, 5.4] if ruin else [4.9, 8.2, 11.0]
		for i in (3 if ruin else (2 if rng.randf() < 0.6 else 0)):
			var h := rng.randf_range(3.6, 4.6)
			var at := Vector3(c.x + rng.randf_range(-4.5, 4.5), floors[rng.randi() % floors.size()], s * 9.0)
			_wall_decal(g, "Копоть", "soot.png", at, -s, Vector2(h * 0.62, h), rng.randf_range(0.75, 1.0))
		for i in 2:
			_wall_decal(g, "Пули", "bullets.png", Vector3(c.x + rng.randf_range(-5, 5), rng.randf_range(1.3, 2.6), s * 9.0), -s, Vector2(2.6, 2.0) * rng.randf_range(0.7, 1.2), 1.0)
		if rng.randf() < 0.5:
			_wall_decal(g, "Пули", "bullets.png", Vector3(c.x + rng.randf_range(-4, 4), rng.randf_range(1.3, 2.4), s * 21.0), s, Vector2(2.4, 1.9), 0.9)


## Пятно на стене: normal — куда смотрит фасад по Z (+1 или −1).
func _wall_decal(g: Node3D, nm: String, tex: String, p: Vector3, normal: float, size: Vector2, alpha: float) -> void:
	var n := Vector3(0, 0, normal)
	_decal(g, nm, tex, p, Vector3(size.x, 2.2, size.y), Basis(n.cross(Vector3.DOWN), n, Vector3.DOWN), alpha)


# ---------------- крупное ----------------

## [x, z, поперечник]: кучи наполовину утоплены в стены.
const PILES := [
	[51.0, 9.1, 3.4], [58.0, 9.3, 4.2], [66.5, 9.2, 3.8], [103.0, 9.4, 3.2], [121.5, 9.4, 3.0], [134.0, 9.4, 3.4], [151.0, 9.3, 3.4],
	[164.0, 9.4, 3.0], [177.0, 9.2, 4.0], [185.0, 9.1, 3.6], [194.0, 9.2, 4.2], [235.0, 9.3, 3.6], [246.0, 9.2, 3.2],
	[-8.0, -9.2, 3.2], [10.0, -9.3, 3.4], [21.0, -9.1, 3.8], [32.5, -9.2, 4.2], [38.5, -9.1, 3.0], [50.0, -9.3, 3.2], [66.0, -9.3, 3.0],
	[93.0, -9.3, 3.2], [193.5, -9.6, 3.2], [205.0, -9.3, 3.6], [214.0, -9.3, 3.0], [230.0, -9.3, 3.6], [243.0, -9.2, 3.4],
	[4.0, 21.0, 3.0], [40.0, 20.8, 3.4], [62.0, 27.2, 3.2], [120.0, 20.9, 3.2], [150.0, 27.1, 3.0], [184.0, 20.9, 3.8],
	[10.0, -27.0, 3.0], [52.0, -20.9, 3.0], [243.0, -20.9, 3.2],
]


func _piles() -> void:
	var g := _group("Piles")
	for i in PILES.size():
		var c: Array = PILES[i]
		_item(g, "Куча_%d" % i, A + ("ruins2/model/ruins2.glb" if i % 3 else "ruins1/model/ruins1.glb"),
			Vector3(c[0], 0.0, c[1]), c[2], Vector3(0, rng.randf_range(0, 360), 0), float(c[2]) * 0.42)


func _wrecks() -> void:
	var g := _group("Wrecks")
	var auto := DIR + "models/auto.tscn"
	var truck := A + "gruzovik/model/gruzovik.glb"
	for w in [["Легковая", auto, 126.0, 6.4, 4.6, -28.0, 0.8], ["Грузовик", truck, 154.5, 6.8, 6.2, 84.0, 0.8], ["Легковая", auto, 183.5, -4.6, 4.6, 64.0, 0.0],
			["Танк", DIR + "models/panzer4.tscn", 199.0, 5.2, 6.4, 118.0, 0.9], ["Легковая", auto, 237.0, 5.6, 4.6, 15.0, 0.7], ["Легковая", auto, 93.0, -5.6, 4.6, 98.0, 0.0],
			["Легковая", auto, 56.0, 24.6, 4.6, 80.0, 0.0], ["Грузовик", truck, 190.0, 24.4, 6.2, 70.0, 0.0]]:
		var n := _item(g, "Остов_" + w[0], w[1], Vector3(w[2], -0.06, w[3]), w[4], Vector3(0, w[5], 0), 2.2, true)
		if n and w[6] > 0.0:
			var top := (n.get_node("Col") as CollisionShape3D).position.y
			n.add_child(_fire_mark(Vector3(0, top, 0), w[6], true))


func _belongings() -> void:
	var g := _group("Belongings")
	var items := {
		"Тачка": [A + "telega/telega.glb", 1.7], "Лавка": [A + "bench_2/model/лавка2.glb", 1.7],
		"Полка": [A + "shelves/model/shelves.glb", 1.8], "Бревно": [A + "wood/wood.glb", 2.6],
	}
	# [что, x, z, поворот, завалено набок]
	for c in [["Тачка", 8.0, 7.9, 40.0, 78.0], ["Лавка", 36.5, 8.2, 15.0, 0.0], ["Полка", 48.0, -8.2, 70.0, 88.0], ["Бревно", 27.0, 8.3, 12.0, 0.0],
			["Лавка", 63.0, -8.0, 100.0, 90.0], ["Тачка", 96.0, 7.9, 200.0, 0.0], ["Полка", 110.0, 8.2, 20.0, 85.0], ["Бревно", 137.0, 8.2, 80.0, 0.0],
			["Лавка", 146.5, 8.1, 35.0, 178.0], ["Тачка", 167.0, 8.0, 130.0, 80.0], ["Лавка", 197.0, 7.6, -15.0, 90.0], ["Бревно", 208.0, -7.9, 30.0, 0.0],
			["Полка", 218.0, -8.2, 10.0, 88.0], ["Тачка", 232.0, 7.9, 300.0, 85.0], ["Лавка", 241.0, -8.0, 60.0, 0.0], ["Бревно", 2.0, -24.5, 75.0, 0.0],
			["Лавка", 46.0, -21.8, 10.0, 90.0], ["Полка", 68.0, -21.9, 5.0, 88.0], ["Бревно", 20.0, 22.4, 20.0, 0.0], ["Тачка", 136.0, 22.3, 60.0, 80.0]]:
		_item(g, c[0], items[c[0]][0], Vector3(c[1], _ground(c[2]), c[2]), items[c[0]][1], Vector3(0, c[3], c[4]), 0.8)


func _trees() -> void:
	var g := _group("Trees")
	var i := 0
	for c in [[6.0, 8.3], [33.0, 8.2], [73.5, 8.4], [88.0, 8.3], [112.0, 8.6], [142.0, 8.7], [159.0, 8.3], [172.5, 10.8], [201.5, 8.6], [228.0, 11.5], [249.0, 8.3],
			[-5.0, -8.4], [16.0, -10.5], [42.0, -11.5], [73.5, -9.0], [86.0, -10.0], [188.0, -12.0], [227.0, -8.4], [240.0, -8.3],
			[86.0, -30.0], [94.0, -34.5], [112.0, -32.0], [87.0, 24.0], [14.0, 24.5], [108.0, 24.0], [166.0, 23.5], [222.0, 24.0]]:
		i += 1
		var at: Variant = _place(Vector3(c[0], 0, c[1]), 0.35, "Дерево", 6.0 if absf(c[1]) < 9.0 else 1.5)
		if at == null:
			continue
		var p: Vector3 = at
		var t := StaticBody3D.new()
		t.name = "Дерево_%d" % i
		t.collision_mask = 0
		t.position = p
		t.set_meta("burnt", true)
		g.add_child(t)
		var m: Node3D = load(A + "Nature/FBX (Unity)/DeadTree_%d.fbx" % (1 + i % 5)).instantiate()
		m.name = "Model"
		t.add_child(m)
		var ab: AABB = Lib.model_aabb(m)
		var k := rng.randf_range(5.5, 8.0) / ab.size.y
		m.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k), Vector3(0, -ab.position.y * k - 0.05, 0)) * m.transform
		var cs := CollisionShape3D.new()
		cs.name = "Trunk"
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.2
		cyl.height = 3.0
		cs.shape = cyl
		cs.position = Vector3(0, 1.5, 0)
		t.add_child(cs)
		keep.append([p, 0.4])


# ---------------- провода и колючка ----------------

func _tube(st: SurfaceTool, pts: Array, r: float) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := (b - a).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := d.cross(u)
		for s in 3:
			var o0 := (u * cos(TAU * s / 3.0) + v * sin(TAU * s / 3.0)) * r
			var o1 := (u * cos(TAU * (s + 1) / 3.0) + v * sin(TAU * (s + 1) / 3.0)) * r
			for q in [[a, o0], [b, o0], [b, o1], [a, o0], [b, o1], [a, o1]]:
				st.set_normal((q[1] as Vector3).normalized())
				st.add_vertex((q[0] as Vector3) + (q[1] as Vector3))


func _plain(c: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _save_mesh(st: SurfaceTool, mat: Material, nm: String) -> Mesh:
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	ResourceSaver.save(mesh, RES + nm + ".res", ResourceSaver.FLAG_COMPRESS)
	mesh.take_over_path(RES + nm + ".res")
	return mesh


func _wires() -> void:
	var g := _group("Wires")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [3.0, 26.0, 45.0, 57.0, 94.0, 116.0, 131.0, 150.0, 162.0, 181.0, 196.0, 234.0, 246.0]:
		var ruin := x > 48.0 and x < 72.0
		var a := Vector3(x, rng.randf_range(7.2, 9.5), -9.0)
		var b := Vector3(x + rng.randf_range(-5, 5), rng.randf_range(5.2, 5.8) if ruin else rng.randf_range(7.2, 9.5), 9.0)
		if rng.randf() < 0.62:
			var pts: Array = []
			for i in 19:
				var t := i / 18.0
				pts.append(a.lerp(b, t) - Vector3(0, sin(t * PI) * 1.5, 0))
			_tube(st, pts, 0.018)
			continue
		# Оборван: оба конца свисают со стен.
		for e in [[a, 1.0], [b, -1.0]]:
			var pts: Array = []
			for i in 12:
				var t := i / 11.0
				pts.append((e[0] as Vector3) + Vector3(sin(t * 5.0) * 0.18, -t * t * 4.6, float(e[1]) * t * 1.1))
			_tube(st, pts, 0.018)
	var mi := MeshInstance3D.new()
	mi.name = "Провода"
	mi.mesh = _save_mesh(st, _plain(Color(0.03, 0.03, 0.03)), "wires")
	g.add_child(mi)


func _barbed() -> void:
	var g := _group("BarbedWire")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	var n := 190
	for i in n + 1:
		var t := float(i) / n
		var a := t * TAU * 11.0
		var r := 0.42 + 0.05 * sin(a * 0.37)
		pts.append(Vector3((t - 0.5) * 4.0 + sin(a * 2.0) * 0.05, 0.44 + cos(a) * r, sin(a) * r))
	_tube(st, pts, 0.008)
	for i in range(0, n, 3):
		var p: Vector3 = pts[i]
		for k in 2:
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 0.045
			_tube(st, [p - d, p + d], 0.004)
	var coil := _save_mesh(st, _plain(Color(0.2, 0.16, 0.13), 0.6), "barbed_wire")
	# [x, z, поворот]
	for c in [[59.0, 8.2, 8.0], [57.5, -8.3, -6.0], [73.4, 4.5, 90.0], [73.6, -18.5, 84.0], [86.6, 13.5, 92.0], [112.0, 12.0, 4.0], [142.0, 12.0, -5.0],
			[202.0, 11.8, 6.0], [20.0, 11.0, 3.0], [48.0, 12.0, 0.0], [250.8, 8.0, 92.0], [16.0, -13.0, 5.0], [42.0, -14.0, 0.0], [172.0, 13.0, 0.0]]:
		var at: Variant = _place(Vector3(c[0], 0, c[1]), 1.0, "Колючка", 0.0 if absf(c[1]) > 10.0 else 8.0)
		if at == null:
			continue
		var p: Vector3 = at
		var b := StaticBody3D.new()
		b.name = "Колючка"
		b.collision_layer = 32   # Detect.L_PBLOCK: держит только Веру, пули летят сквозь
		b.collision_mask = 0
		b.position = p
		b.rotation_degrees.y = c[2]
		g.add_child(b, true)
		var mi := MeshInstance3D.new()
		mi.name = "Спираль"
		mi.mesh = coil
		mi.visibility_range_end = 80.0
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Box"
		var box := BoxShape3D.new()
		box.size = Vector3(4.0, 0.9, 0.8)
		cs.shape = box
		cs.position = Vector3(0, 0.45, 0)
		b.add_child(cs)
		keep.append([p, 1.6])


# ---------------- таблички и плакаты ----------------

func _tex_mat(tex: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + tex)
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _signs() -> void:
	var g := _group("Signs")
	var post := BoxMesh.new()
	post.size = Vector3(0.09, 2.3, 0.09)
	post.material = _plain(Color(0.2, 0.15, 0.11))
	var boards := {}
	for nm in ["halt", "bahnhof", "minen", "kommandantur"]:
		var q := QuadMesh.new()
		q.size = Vector2(1.25, 0.52)
		q.material = _tex_mat("sign_%s.png" % nm)
		boards[nm] = q
	# [что, x, z, куда смотрит]
	for c in [["halt", 61.6, -6.4, -86.0], ["bahnhof", 41.0, 7.4, -80.0], ["minen", 86.2, 6.6, -70.0], ["kommandantur", 113.2, -7.5, -86.0],
			["minen", 22.8, 7.4, -60.0], ["bahnhof", 100.6, 7.5, 80.0], ["halt", 248.0, -8.2, -95.0], ["kommandantur", 201.0, 7.5, -78.0], ["minen", 228.4, 22.6, 180.0]]:
		var at: Variant = _place(Vector3(c[1], 0, c[2]), 0.2, "Табличка " + c[0], 8.0)
		if at == null:
			continue
		var p: Vector3 = at
		var n := Node3D.new()
		n.name = "Табличка"
		n.position = p
		n.rotation_degrees = Vector3(0, c[3], rng.randf_range(-5, 5))
		g.add_child(n, true)
		var pole := MeshInstance3D.new()
		pole.name = "Столбик"
		pole.mesh = post
		pole.position = Vector3(0, 1.05, 0)
		n.add_child(pole)
		var plate := MeshInstance3D.new()
		plate.name = "Доска"
		plate.mesh = boards[c[0]]
		plate.position = Vector3(0, 1.8, 0.07)
		n.add_child(plate)
	# Плакаты комендатуры на стенах проспекта: [x, сторона].
	var sheets: Array = []
	for nm in ["poster_curfew.png", "poster_partisans.png"]:
		var q := QuadMesh.new()
		q.size = Vector2(0.5, 0.7)
		q.material = _tex_mat(nm)
		sheets.append(q)
	var i := 0
	for c in [[13.0, 1.0], [39.0, 1.0], [53.0, -1.0], [61.5, -1.0], [105.5, 1.0], [119.0, 1.0], [124.4, 1.0], [156.0, 1.0], [163.0, -1.0], [179.0, -1.0],
			[204.5, -1.0], [213.0, -1.0], [229.0, -1.0], [244.0, 1.0], [109.5, -1.0]]:
		for k in 1 + i % 2:
			var mi := MeshInstance3D.new()
			mi.name = "Плакат"
			mi.mesh = sheets[(i + k) % 2]
			mi.position = _on_wall(Vector3(float(c[0]) + k * 0.62, 1.75 + rng.randf_range(-0.12, 0.12), 0), c[1])
			mi.rotation = Vector3(0, PI if float(c[1]) > 0.0 else 0.0, rng.randf_range(-0.07, 0.07))
			g.add_child(mi, true)
		i += 1


## Точка на фасаде проспекта по лучу (стены домов не все стоят ровно на z=±9).
func _on_wall(p: Vector3, side: float) -> Vector3:
	var from := Vector3(p.x, p.y, side * 5.0)
	var to := Vector3(p.x, p.y, side * 11.0)
	var best := 99.0
	for b in world.get_node("Buildings").find_children("*", "MeshInstance3D", true, false):
		var mi := b as MeshInstance3D
		if mi.mesh == null or not (mi.global_transform * mi.mesh.get_aabb()).grow(0.1).intersects_segment(from, to):
			continue
		var inv := mi.global_transform.affine_inverse()
		var r := mi.mesh.generate_triangle_mesh().intersect_segment(inv * from, inv * to)
		if not r.is_empty():
			best = minf(best, absf((mi.global_transform * (r["position"] as Vector3)).z))
	return Vector3(p.x, p.y, side * ((best if best < 50.0 else 9.0) - 0.025))


# ---------------- пожары ----------------

## [x, y, z, размер, дым]. В руинах — внутри коробки, на крышах — у трубы.
const FIRES := [
	[55.5, 0.4, 13.5, 2.4, true], [66.0, 3.0, 12.5, 1.8, false], [180.0, 0.4, 13.5, 2.4, true], [192.5, 0.4, 12.8, 2.0, true],
	[24.0, 0.4, -13.0, 2.2, true], [34.5, 0.4, -13.5, 1.9, false],
	[50.0, 11.4, -14.5, 2.6, true], [134.0, 12.4, 14.0, 2.6, true], [164.0, 11.2, 14.5, 2.4, true], [205.0, 11.4, -15.0, 2.5, true],
	[242.0, 11.4, 14.0, 2.4, true], [6.0, 11.6, -14.0, 2.4, true],
]


func _fires() -> void:
	var g := _group("Fires")
	for c in FIRES:
		g.add_child(_fire_mark(Vector3(c[0], c[1], c[2]), c[3], c[4]), true)


func _fire_mark(p: Vector3, size: float, smoke: bool) -> Marker3D:
	var m := Marker3D.new()
	m.name = "Огонь"
	m.position = p
	m.set_meta("fire", size)
	m.set_meta("smoke", smoke)
	return m


# ---------------- рисуем копоть ----------------

func _paint_textures() -> void:
	var a := FastNoiseLite.new()
	a.seed = 3
	a.frequency = 0.011
	a.fractal_octaves = 5
	var b := FastNoiseLite.new()
	b.seed = 8
	b.frequency = 0.03
	b.fractal_octaves = 4
	var n := 384
	var im := {}
	for k in ["crater", "scorch", "soot", "grime", "bullets"]:
		im[k] = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (x - n * 0.5) / (n * 0.5)
			var v := (y - n * 0.5) / (n * 0.5)
			var r := sqrt(u * u + v * v)
			var th := atan2(v, u)
			var n1 := a.get_noise_2d(x * 1.3, y * 1.3) * 0.5 + 0.5
			var n2 := b.get_noise_2d(x * 1.3, y * 1.3) * 0.5 + 0.5
			var edge := 1.0 - smoothstep(0.86, 1.0, r)
			# Воронка: тёмная яма, вал выброшенной земли, лучи копоти.
			var rr := r + (n1 - 0.5) * 0.3
			var rays := 0.5 + 0.5 * sin(th * 15.0 + n1 * 12.0) * sin(th * 7.0 + 2.0)
			var pit := 1.0 - smoothstep(0.2, 0.34, rr)
			var rim := smoothstep(0.24, 0.34, rr) * (1.0 - smoothstep(0.42, 0.62, rr))
			var far := 1.0 - smoothstep(0.38, 0.95, rr + rays * 0.2)
			var c := Color(0.085, 0.075, 0.07).lerp(Color(0.46, 0.385, 0.3) * (0.6 + 0.65 * n2), rim)
			c = c.lerp(Color(0.02, 0.018, 0.018), pit * 0.8)
			c.a = clampf(maxf(maxf(pit * 0.98, rim * 0.95), far * 0.75 * (0.5 + 0.7 * n2)), 0.0, 1.0) * edge
			im["crater"].set_pixel(x, y, c)
			var s := (1.0 - smoothstep(0.2, 0.92, r + (n1 - 0.5) * 0.7)) * (0.5 + 0.7 * n2)
			im["scorch"].set_pixel(x, y, Color(0.035, 0.03, 0.03, clampf(s * 0.95, 0.0, 1.0) * edge))
			# Копоть над окном: снизу узкая и густая, вверх расходится языками.
			var h := 1.0 - float(y) / n
			var w := 0.2 + 0.5 * pow(h, 0.8)
			var f := (1.0 - smoothstep(w * 0.3, w, absf(u) + (n2 - 0.5) * 0.45)) \
				* (1.0 - smoothstep(0.3, 0.97, h + (n1 - 0.5) * 0.5)) * smoothstep(0.0, 0.07, h)
			im["soot"].set_pixel(x, y, Color(0.03, 0.027, 0.027, clampf(f * 1.1, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, absf(u)))))
			var gr := smoothstep(0.46, 0.68, n1 * 0.7 + n2 * 0.3) * (1.0 - smoothstep(0.5, 0.98, r))
			im["grime"].set_pixel(x, y, Color(0.36 + 0.16 * n2, 0.31 + 0.14 * n2, 0.25 + 0.12 * n2, clampf(gr * 0.9, 0.0, 1.0)))
			im["bullets"].set_pixel(x, y, Color(0.6, 0.54, 0.47, 0.0))
	# Пулевые отметины: скол штукатурки и тёмная дырка.
	for i in 24:
		var p := Vector2(clampf(rng.randfn(0.5, 0.19), 0.08, 0.92), clampf(rng.randfn(0.5, 0.15), 0.08, 0.92)) * n
		var r := rng.randf_range(5.0, 12.0)
		for y in range(maxi(0, int(p.y - r * 1.5)), mini(n, int(p.y + r * 1.5))):
			for x in range(maxi(0, int(p.x - r * 1.5)), mini(n, int(p.x + r * 1.5))):
				var d := Vector2(x, y).distance_to(p) / r + b.get_noise_2d(x * 5.0, y * 5.0) * 0.45
				if d < 0.42:
					im["bullets"].set_pixel(x, y, Color(0.1, 0.085, 0.08, 1.0))
				elif d < 1.0:
					im["bullets"].set_pixel(x, y, Color(0.6, 0.54, 0.47, minf(0.92, (1.0 - d) * 3.0)))
	for k in im:
		(im[k] as Image).save_png(TEX + k + ".png")
