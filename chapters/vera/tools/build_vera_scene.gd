extends SceneTree
## Сборщик сцены уровня Веры. Геометрия — временные заглушки под готовые
## модели (список моделей и узлов — в MODELS.md). Каждая заглушка устроена
## одинаково: корень (StaticBody3D / AnimatableBody3D / Node3D) в точке
## «пивота» модели, Col — коллизия, Visual — временный меш. Чтобы поставить
## модель, достаточно заменить детей узла Visual (масштаб Visual уже
## подгоняет номинальный размер модели под место).
## Запуск из корня проекта:
##   Godot --headless --path . --script res://chapters/vera/tools/build_vera_scene.gd
## Перезаписывает res://chapters/vera/vera.tscn. После ручной правки сцены
## в редакторе сборщик больше не запускайте (правки потеряются).
##
## Оси: проспект идёт вдоль +X. Точка А — x≈0 (машина), точка Б — x≈240.
## Север — +Z. Слои: 1 — мир, 6 — невидимые стены только для игрока.
## Модели смотрят «лицом» в −Z (вперёд в Godot); пивот — центр основания.

const OUT := "res://chapters/vera/vera.tscn"
const S := "res://chapters/vera/scripts/"

## Номинальные размеры моделей (ширина X × высота Y × глубина/длина Z), м.
const NOM := {
	"Дом4": Vector3(12, 13.5, 12),            # 4-этажный угловой дом (стены, без крыши)
	"Дом4_разрушен": Vector3(12, 13.5, 12),   # тот же дом после бомбы
	"Руина2": Vector3(12, 7.0, 12),           # 2-этажная руина без крыши
	"Изба": Vector3(8, 3.6, 6),               # одноэтажный дом с жестяной крышей
	"Мешки": Vector3(4.0, 1.4, 2.0),          # мешки с песком, ящики, козлы, бочка
	"Ёж": Vector3(2.2, 1.7, 2.2),             # противотанковый ёж
	"Бочка": Vector3(0.62, 0.9, 0.62),        # ржавая бочка без крышки
	"Завал": Vector3(6.0, 2.2, 6.0),          # куча бетона и кирпича
	"Завал_стены": Vector3(6.0, 3.2, 6.0),    # завал с остатками стен
	"Фонарь_столб": Vector3(1.6, 5.4, 0.4),   # уличный фонарь (кронштейн к −Z)
	"Машина": Vector3(1.75, 1.65, 4.5),       # легковая машина
	"Грузовик": Vector3(2.3, 2.7, 6.2),       # грузовик с тентом
	"Танк_Т34": Vector3(3.0, 2.5, 6.8),       # подбитый Т-34
	"Танк_PzIV": Vector3(2.9, 2.7, 5.9),      # подбитый Pz.IV
	"Паровоз": Vector3(3.6, 5.0, 21.1),       # паровоз вместе с тендером (одна модель)
	"Тендер": Vector3(3.0, 3.4, 7.5),         # не используется: тендер входит в «Паровоз»
	"Вагон": Vector3(3.8, 4.8, 10.5),
	"Рельсы": Vector3(2.6, 0.35, 4.8),        # звено пути: 2 рельса + шпалы
	"Бомба": Vector3(0.37, 0.37, 1.65),       # SC250, нос к −Z
	"Граната": Vector3(0.07, 0.07, 0.36),     # граната, головка к −Z
}

## Пути к готовым моделям (.glb / .gltf / .tscn). Пусто — временная
## заглушка из примитивов. Заполните путь и пересоберите сцену: каждый узел
## этого типа получит модель внутри своего Visual. Модель должна быть в
## метрах, смотреть «лицом» в −Z, пивот — центр основания (у бомбы
## и гранаты — центр корпуса). Масштаб Visual уже подгоняет номинальный
## размер из NOM под место, поэтому модель лучше заранее привести к NOM.
## Для «Рельсы» берётся первый MeshInstance3D модели (звено 4,8 м вдоль Z).
const A := "res://Artemiy/"
const MODEL_SCENES := {
	"Дом4": A + "дом_нормальный_1/model/дом_нормальный_1.fbx",
	"Дом4_разрушен": A + "дом разрушенный_2/model/дом_разрушенный_2.glb",
	# дом_разрушенный_1.fbx в проекте пустой (4 КБ), поэтому руина — тоже разрушенный_2.
	"Руина2": A + "дом разрушенный_2/model/дом_разрушенный_2.glb",
	"Изба": A + "дом _нормальный_2/model/дом_нормальный_2.fbx",
	"Мешки": A + "укрепление/model/укрепление.glb",
	"Ёж": A + "ёж/model/ёж.fbx",
	"Бочка": A + "бочка/model/бочка.glb",
	"Завал": A + "ruins2/model/ruins2.glb",
	"Завал_стены": A + "ruins1/model/ruins1.glb",
	"Фонарь_столб": A + "fonar/model/fonar.glb",
	"Машина": A + "auto/model/auto.fbx",
	"Грузовик": A + "gruzovik/model/gruzovik.glb",
	"Танк_Т34": A + "Т34/model/t34.fbx",
	"Танк_PzIV": A + "panzer4/model/panzer4.fbx",
	"Паровоз": A + "Поезд/поезд.fbx", "Тендер": "", "Вагон": A + "Вагон/вагон.fbx",
	"Рельсы": A + "рельсы/model/рельсы (2).glb",
	"Бомба": A + "bomb/model/bomb.glb",
	"Граната": "",
}
const BOMBER_MODEL := A + "самолет/model/самолет (2).glb"

## Как повернуть модель, чтобы её «лицо» смотрело в −Z. yaw — поворот модели
## вокруг Y (градусы, подобран по виду сверху). uniform — единый масштаб по
## высоте (не растягивать); center — пивот в центре (бомба); base — пивот в
## центре основания (столб фонаря: у него кронштейн в сторону).
const MODEL_OPTS := {
	"Машина": {"yaw": 180.0}, "Грузовик": {"yaw": 180.0},
	"Танк_Т34": {"yaw": -90.0}, "Танк_PzIV": {"yaw": 180.0},
	"Паровоз": {"yaw": -90.0}, "Вагон": {"yaw": -90.0},
	"Бомба": {"yaw": -90.0, "center": true},
	"Фонарь_столб": {"yaw": -90.0, "uniform": true, "base": true},
	# Модель укрепления — угол с отдельной ветвью и мусором; для укрытий NPC нужна
	# прямая стенка из мешков (с ящиками спереди), поэтому берётся только она.
	"Мешки": {"crop": {"x": [0.0, 0.63], "z": [0.57, 1.0]}},
}
const ModelLib := preload("res://chapters/vera/tools/model_lib.gd")

var lvl: Node3D
var rng := RandomNumberGenerator.new()
var M := {}   # материалы
var _uid := 0


## Ручные правки, сделанные в редакторе поверх сгенерированной сцены: три дома
## отзеркалены и подвинуты, танк в переулке довёрнут.
func _manual_edits() -> void:
	_set_xform("World/Buildings/S_190/Дом4_26/Visual/Model", Transform3D(
		Vector3(-15.323946, 0, -1.3396619e-06), Vector3(0, 16.565813, 0),
		Vector3(1.6509525e-06, 0, -18.884693), Vector3(0.87454224, 0, -0.25011826)))
	_set_xform("World/Buildings/LaneFront/Дом4_35/Visual/Model", Transform3D(
		Vector3(-15.323949, 0, -1.3396622e-06), Vector3(0, 16.56582, 0),
		Vector3(1.6509531e-06, 0, -18.8847), Vector3(-0.67349243, 0, -1.0659952)))
	_set_xform("World/Buildings/LaneFront/Дом4_36/Visual/Model", Transform3D(
		Vector3(15.323948, 0, 0), Vector3(0, 16.565817, 0),
		Vector3(1.1368684e-13, 0, 18.884697), Vector3(-0.02571106, 0, 1.4358864)))
	_set_xform("World/Props/Танк_Т34_Переулок", Transform3D(
		Vector3(-0.08659503, 0, -0.9962436), Vector3(0, 1, 0),
		Vector3(0.9962436, 0, -0.08659503), Vector3(169, 0, -25.482977)))


func _set_xform(path: String, xf: Transform3D) -> void:
	var n := lvl.get_node_or_null(path) as Node3D
	if n == null:
		# Имена домов зависят от порядка генерации: если он изменился, сообщаем.
		push_error("ручная правка: нет узла " + path)
		return
	n.transform = xf


func _init() -> void:
	rng.seed = 1942
	lvl = Node3D.new()
	lvl.name = "Vera"
	lvl.set_script(load("res://chapters/vera/vera.gd"))
	_materials()
	_environment()
	_world()
	_actors()
	_interrogation()
	_protos()
	_ui()
	_manual_edits()
	var ps := PackedScene.new()
	var err := ps.pack(lvl)
	if err != OK:
		push_error("pack failed %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(ps, OUT)
	print("saved ", OUT, " err=", err)
	lvl.free()
	quit(0 if err == OK else 1)


# ---------------- утилиты ----------------

func add(parent: Node, n: Node, nm := "") -> Node:
	if nm != "":
		n.name = nm
	parent.add_child(n, true)
	n.owner = lvl
	return n


func node3d(parent: Node, nm: String, pos := Vector3.ZERO, yaw_deg := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = Vector3(0, yaw_deg, 0)
	return add(parent, n, nm)


func marker(parent: Node, nm: String, pos: Vector3, yaw_deg := 0.0) -> Marker3D:
	var m := Marker3D.new()
	m.position = pos
	m.rotation_degrees = Vector3(0, yaw_deg, 0)
	return add(parent, m, nm)


func mat(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func mesh_box(parent: Node, nm: String, pos: Vector3, size: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = material
	return add(parent, mi, nm)


func mesh_cyl(parent: Node, nm: String, pos: Vector3, r: float, h: float, material: Material, rot := Vector3.ZERO, r_top := -1.0, segs := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if r_top < 0.0 else r_top
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = material
	return add(parent, mi, nm)


func mesh_prism(parent: Node, nm: String, pos: Vector3, size: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = material
	return add(parent, mi, nm)


func box_col(parent: Node, size: Vector3, center: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = center
	return add(parent, col, "Col")


## Статичная коробка: StaticBody3D → Col + Visual. base — центр основания.
## Материал пола: триплан в мировых координатах, одна плитка текстуры — 4 м.
func floor_mat(tex: String, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := "res://chapters/vera/textures/" + tex
	m.albedo_color = tint
	m.albedo_texture = load(base + "_albedo.png")
	m.normal_enabled = true
	m.normal_texture = load(base + "_normal.png")
	m.normal_scale = 1.0
	m.roughness = 1.0
	m.roughness_texture = load(base + "_rough.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Узел ставится в центр коробки (старый формат — для мелких заглушек).
func sbox(parent: Node, nm: String, base: Vector3, size: Vector3, material: Material, layer := 1) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = base + Vector3(0, size.y * 0.5, 0)
	sb.collision_layer = layer
	sb.collision_mask = 0
	add(parent, sb, nm)
	box_col(sb, size, Vector3.ZERO)
	if material:
		mesh_box(sb, "Visual", Vector3.ZERO, size, material)
	return sb


## Невидимая стена только для игрока (слой 6).
func pblock(parent: Node, nm: String, base: Vector3, size: Vector3) -> StaticBody3D:
	return sbox(parent, nm, base, size, null, 32)


func area(parent: Node, nm: String, x0: float, x1: float, z0: float, z1: float, h := 4.0) -> Area3D:
	var a := Area3D.new()
	a.position = Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5)
	a.collision_layer = 0
	a.collision_mask = 2
	a.monitorable = false
	add(parent, a, nm)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(absf(x1 - x0), h, absf(z1 - z0))
	col.shape = bs
	add(a, col, "Col")
	return a


func uid() -> int:
	_uid += 1
	return _uid


# ---------------- заглушки моделей ----------------

## Заглушка модели kind. Корень — в центре основания, поворот yaw (лицо
## модели −Z смотрит туда, куда нужно). size — реальный размер места
## (ширина по локальной X, высота, глубина по локальной Z); Visual
## масштабируется от номинала модели под это место. body: "static" —
## StaticBody3D с коллизией, "anim" — AnimatableBody3D, "none" — Node3D без
## коллизии (фон).
func prop(parent: Node, nm: String, kind: String, pos: Vector3, yaw_deg := 0.0, size := Vector3.ZERO, body := "static", layer := 1) -> Node3D:
	var nom: Vector3 = NOM[kind]
	if size == Vector3.ZERO:
		size = nom
	var root: Node3D
	match body:
		"static":
			var sb := StaticBody3D.new()
			sb.collision_layer = layer
			sb.collision_mask = 0
			root = sb
		"anim":
			var ab := AnimatableBody3D.new()
			ab.collision_layer = layer
			ab.collision_mask = 0
			root = ab
		_:
			root = Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0, yaw_deg, 0)
	add(parent, root, nm)
	root.set_meta("model", kind)
	if body != "none":
		box_col(root, size, Vector3(0, size.y * 0.5, 0))
	var vis := node3d(root, "Visual")
	vis.scale = Vector3(size.x / nom.x, size.y / nom.y, size.z / nom.z)
	_proxy(vis, kind, nom, body == "none")
	return root


## Поставить готовую модель в parent: повернуть на yaw, растянуть до размера
## target (по осям; uniform — по высоте), пивот — центр основания (center —
## центр объёма, base — центр нижнего слоя вершин).
func _model(parent: Node3D, path: String, target: Vector3, yaw := 0.0, uniform := false, center := false, base := false, crop := {}) -> Node3D:
	var inst := ModelLib.load_model(path, crop)
	if inst == null:
		push_error("не загрузилась модель " + path)
		return null
	var ab := ModelLib.model_aabb(inst)
	var rb := Basis(Vector3.UP, deg_to_rad(yaw))
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	for i in 8:
		var c := rb * (ab.position + ab.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1))
		mn = mn.min(c)
		mx = mx.max(c)
	var sz := mx - mn
	var sc := target / sz
	if uniform:
		sc = Vector3.ONE * (target.y / sz.y)
	var pv := (mn + mx) * 0.5
	if not center:
		pv.y = mn.y
	if base:
		var acc := Vector2.ZERO
		var cnt := 0
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var faces := m.mesh.get_faces()
			for f in faces:
				if f.y < ab.position.y + ab.size.y * 0.04:
					var r := rb * f
					acc += Vector2(r.x, r.z)
					cnt += 1
		if cnt > 0:
			acc /= cnt
			pv.x = acc.x
			pv.z = acc.y
	inst.name = "Model"
	inst.transform = Transform3D(Basis.from_scale(sc) * rb, -(Basis.from_scale(sc) * pv))
	parent.add_child(inst, true)
	inst.owner = lvl
	return inst


## Временная геометрия модели в номинальном размере (внутри Visual).
## Если в MODEL_SCENES указан путь — вместо неё ставится готовая модель.
func _proxy(v: Node3D, kind: String, n: Vector3, simple: bool) -> void:
	var path: String = MODEL_SCENES.get(kind, "")
	if path != "" and ResourceLoader.exists(path):
		var o: Dictionary = MODEL_OPTS.get(kind, {})
		_model(v, path, n, o.get("yaw", 0.0), o.get("uniform", false), o.get("center", false), o.get("base", false), o.get("crop", {}))
		return
	match kind:
		"Дом4":
			var fac: Material = M["facade%d" % rng.randi_range(0, 4)]
			mesh_box(v, "Walls", Vector3(0, n.y * 0.5, 0), n, fac)
			mesh_box(v, "Cornice", Vector3(0, n.y + 0.2, 0), Vector3(n.x + 0.5, 0.4, n.z + 0.5), M["trim"])
			# Вальмовая крыша: четырёхгранная пирамида.
			mesh_cyl(v, "Roof", Vector3(0, n.y + 0.4 + 1.6, 0), n.x * 0.707 + 0.6, 3.2,
				M["roof2"] if rng.randf() < 0.5 else M["roof"], Vector3(0, PI / 4, 0), 0.6, 4)
			if not simple:
				mesh_box(v, "Plinth", Vector3(0, 0.6, 0), Vector3(n.x + 0.1, 1.2, n.z + 0.1), M["brick"])
				mesh_box(v, "Chimney1", Vector3(-3, n.y + 2.6, 2.5), Vector3(0.8, 2.0, 0.8), M["brick"])
				mesh_box(v, "Chimney2", Vector3(3.5, n.y + 2.4, -2), Vector3(0.8, 1.6, 0.8), M["brick"])
				mesh_box(v, "Door", Vector3(-2.5, 1.2, -n.z * 0.5 - 0.06), Vector3(1.3, 2.4, 0.12), M["door"])
		"Дом4_разрушен":
			var fr: Material = M["facade_ruin"]
			mesh_box(v, "BackWall", Vector3(0, n.y * 0.5, 3), Vector3(n.x, n.y, 6), fr)
			mesh_box(v, "LeftPart", Vector3(-4.5, n.y * 0.4, -3), Vector3(3, n.y * 0.8, 6), fr)
			mesh_box(v, "RightPart", Vector3(4.5, n.y * 0.6, -3), Vector3(3, n.y * 0.55, 6), fr)
			mesh_box(v, "Ground", Vector3(0, 1.6, -3), Vector3(6, 3.2, 6), fr)
			for i in 7:
				mesh_box(v, "Slab%d" % i, Vector3(rng.randf_range(-4, 4), rng.randf_range(0.5, 3.5), rng.randf_range(-7.5, -3)),
					Vector3(rng.randf_range(1.5, 3.5), 0.4, rng.randf_range(1, 2.5)), M["rubble"],
					Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0, TAU), rng.randf_range(-0.6, 0.6)))
		"Руина2":
			var fr2: Material = M["facade_ruin"]
			mesh_box(v, "WallBack", Vector3(0, 3.2, 5.75), Vector3(n.x, 6.4, 0.5), fr2)
			mesh_box(v, "WallFront", Vector3(-2, 2.8, -5.75), Vector3(8, 5.6, 0.5), fr2)
			mesh_box(v, "WallFront2", Vector3(5, 1.8, -5.75), Vector3(2, 3.6, 0.5), fr2)
			mesh_box(v, "WallL", Vector3(-5.75, 3.4, 0), Vector3(0.5, 6.8, n.z), fr2)
			mesh_box(v, "WallR", Vector3(5.75, 2.5, 0), Vector3(0.5, 5.0, n.z), fr2)
			mesh_box(v, "Inside", Vector3(0, 1.0, 0), Vector3(n.x - 1, 2.0, n.z - 1), M["rubble"])
		"Изба":
			mesh_box(v, "Walls", Vector3(0, n.y * 0.5, 0), n, M["facade_izba"])
			mesh_prism(v, "Roof", Vector3(0, n.y + 1.3, 0), Vector3(n.z + 0.8, 2.6, n.x + 0.8), M["roof_tin"], Vector3(0, PI / 2, 0))
			if not simple:
				mesh_box(v, "Chimney", Vector3(-1.5, n.y + 2.2, 1.0), Vector3(0.6, 1.4, 0.6), M["brick"])
				mesh_box(v, "Porch", Vector3(-2, 0.15, -n.z * 0.5 - 0.7), Vector3(1.8, 0.3, 1.4), M["wood"])
				mesh_box(v, "PorchRoof", Vector3(-2, 2.6, -n.z * 0.5 - 0.7), Vector3(2.0, 0.12, 1.6), M["wood"])
				mesh_box(v, "Door", Vector3(-2, 1.1, -n.z * 0.5 - 0.06), Vector3(1.0, 2.1, 0.1), M["door"])
		"Мешки":
			mesh_box(v, "Bags", Vector3(0, 0.6, 0.4), Vector3(4.0, 1.2, 1.0), M["sand"])
			mesh_box(v, "BagsTop", Vector3(-0.4, 1.3, 0.45), Vector3(2.8, 0.25, 0.8), M["sand"])
			mesh_box(v, "CrateA", Vector3(-1.4, 0.4, -0.5), Vector3(0.9, 0.8, 0.8), M["crate"])
			mesh_box(v, "CrateB", Vector3(1.2, 0.35, -0.55), Vector3(0.9, 0.7, 0.7), M["crate"])
			mesh_cyl(v, "Barrel", Vector3(1.6, 0.45, 0.4), 0.3, 0.9, M["metal"])
		"Ёж":
			for i in 3:
				var r := [Vector3(0.62, 0, 0), Vector3(0, 0, 0.62), Vector3(0.62, PI / 2, 0)][i] as Vector3
				mesh_box(v, "Beam%d" % i, Vector3(0, 0.85, 0), Vector3(0.22, 2.4, 0.22), M["iron"], r)
		"Бочка":
			mesh_cyl(v, "Barrel", Vector3(0, n.y * 0.5, 0), n.x * 0.5, n.y, M["metal"])
		"Завал":
			for i in 6:
				mesh_box(v, "Chunk%d" % i, Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(0.3, 1.2), rng.randf_range(-1.8, 1.8)),
					Vector3(rng.randf_range(1.2, 2.6), rng.randf_range(0.5, 1.2), rng.randf_range(1.0, 2.2)), M["rubble"],
					Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, TAU), rng.randf_range(-0.5, 0.5)))
			mesh_box(v, "Base", Vector3(0, 0.4, 0), Vector3(5.0, 0.8, 5.0), M["rubble2"], Vector3(0, rng.randf() * TAU, 0))
		"Завал_стены":
			mesh_box(v, "WallA", Vector3(-1.5, 1.4, 2.6), Vector3(3.0, 2.8, 0.4), M["brick"])
			mesh_box(v, "WallB", Vector3(2.6, 1.2, 0.5), Vector3(0.4, 2.4, 3.6), M["brick"])
			mesh_box(v, "Pillar", Vector3(0.5, 1.6, 2.6), Vector3(0.6, 3.2, 0.6), M["rubble"])
			for i in 4:
				mesh_box(v, "Chunk%d" % i, Vector3(rng.randf_range(-2, 1.5), rng.randf_range(0.3, 1.0), rng.randf_range(-2, 1.5)),
					Vector3(rng.randf_range(1.2, 2.4), rng.randf_range(0.5, 1.0), rng.randf_range(1.0, 2.0)), M["rubble"],
					Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, TAU), 0))
		"Фонарь_столб":
			mesh_cyl(v, "Base", Vector3(0, 0.3, 0), 0.22, 0.6, M["iron"])
			mesh_cyl(v, "Pole", Vector3(0, 2.7, 0), 0.09, 5.2, M["iron"])
			mesh_box(v, "Arm", Vector3(0, 5.05, -0.7), Vector3(0.08, 0.08, 1.4), M["iron"])
			mesh_cyl(v, "Shade", Vector3(0, 4.8, -1.3), 0.38, 0.28, M["iron"], Vector3.ZERO, 0.12)
			mesh_box(v, "Bulb", Vector3(0, 4.62, -1.3), Vector3(0.14, 0.14, 0.14), M["lamp"])
		"Машина":
			mesh_box(v, "Body", Vector3(0, 0.62, 0), Vector3(1.7, 0.6, 4.4), M["car"])
			mesh_box(v, "Cabin", Vector3(0, 1.2, 0.35), Vector3(1.55, 0.75, 2.3), M["car"])
			mesh_box(v, "Glass", Vector3(0, 1.25, 0.35), Vector3(1.58, 0.45, 2.32), M["glass"])
			mesh_box(v, "Hood", Vector3(0, 0.95, -1.5), Vector3(1.1, 0.25, 1.4), M["car"])
			for w in [Vector3(0.85, 0.38, -1.4), Vector3(-0.85, 0.38, -1.4), Vector3(0.85, 0.38, 1.45), Vector3(-0.85, 0.38, 1.45)]:
				mesh_cyl(v, "Wheel", w, 0.38, 0.22, M["tyre"], Vector3(0, 0, PI / 2))
			mesh_box(v, "LampL", Vector3(0.55, 0.9, -2.22), Vector3(0.25, 0.25, 0.1), M["headlight"])
			mesh_box(v, "LampR", Vector3(-0.55, 0.9, -2.22), Vector3(0.25, 0.25, 0.1), M["headlight"])
		"Грузовик":
			mesh_box(v, "Chassis", Vector3(0, 0.75, 0), Vector3(2.1, 0.5, 6.0), M["tyre"])
			mesh_box(v, "Cab", Vector3(0, 1.75, -1.9), Vector3(2.1, 1.5, 1.6), M["army"])
			mesh_box(v, "Hood", Vector3(0, 1.35, -2.85), Vector3(1.3, 0.8, 0.9), M["army"])
			mesh_box(v, "Bed", Vector3(0, 1.3, 1.0), Vector3(2.3, 0.6, 4.0), M["army"])
			mesh_box(v, "Tarp", Vector3(0, 2.15, 1.0), Vector3(2.25, 1.1, 3.9), M["tarp"])
			for w in [Vector3(1.0, 0.45, -2.2), Vector3(-1.0, 0.45, -2.2), Vector3(1.0, 0.45, 1.8), Vector3(-1.0, 0.45, 1.8)]:
				mesh_cyl(v, "Wheel", w, 0.45, 0.3, M["tyre"], Vector3(0, 0, PI / 2))
		"Танк_Т34":
			mesh_box(v, "Hull", Vector3(0, 0.95, 0), Vector3(3.0, 1.1, 6.6), M["tank_ru"])
			mesh_box(v, "Tracks", Vector3(0, 0.45, 0), Vector3(3.0, 0.9, 6.8), M["tyre"])
			mesh_cyl(v, "Turret", Vector3(0, 1.85, -0.6), 1.05, 0.8, M["tank_ru"], Vector3.ZERO, 0.85, 8)
			mesh_cyl(v, "Gun", Vector3(0.2, 1.9, -3.0), 0.08, 3.2, M["tank_ru"], Vector3(PI / 2, 0.15, 0))
		"Танк_PzIV":
			mesh_box(v, "Hull", Vector3(0, 1.0, 0), Vector3(2.9, 1.2, 5.8), M["tank_de"])
			mesh_box(v, "Tracks", Vector3(0, 0.45, 0), Vector3(2.9, 0.9, 5.9), M["tyre"])
			mesh_box(v, "Turret", Vector3(0, 2.0, -0.3), Vector3(1.9, 0.75, 2.3), M["tank_de"], Vector3(0, 0.4, 0))
			mesh_cyl(v, "Gun", Vector3(-0.6, 2.05, -2.0), 0.07, 2.4, M["tank_de"], Vector3(PI / 2, 0.4, 0))
		"Паровоз":
			mesh_box(v, "Frame", Vector3(0, 1.0, 0), Vector3(2.6, 0.6, 13.0), M["loco"])
			mesh_cyl(v, "Boiler", Vector3(0, 2.4, -1.8), 0.95, 8.4, M["loco"], Vector3(PI / 2, 0, 0))
			mesh_box(v, "Cab", Vector3(0, 2.8, 4.4), Vector3(3.0, 2.8, 3.2), M["loco"])
			mesh_cyl(v, "Stack", Vector3(0, 3.9, -4.7), 0.32, 1.3, M["loco"])
			for i in 4:
				mesh_cyl(v, "Wheel%d" % i, Vector3(1.2, 0.8, -3.5 + i * 1.7), 0.75, 0.12, M["tyre"], Vector3(0, 0, PI / 2))
		"Тендер":
			mesh_box(v, "Body", Vector3(0, 1.9, 0), Vector3(2.9, 2.6, 7.3), M["loco"])
			mesh_box(v, "Coal", Vector3(0, 3.3, -1.5), Vector3(2.4, 0.3, 3.0), M["coal"])
		"Вагон":
			mesh_box(v, "Body", Vector3(0, 2.25, 0), Vector3(2.9, 2.8, 10.2), M["wagon"])
			mesh_box(v, "Roof", Vector3(0, 3.75, 0), Vector3(3.0, 0.2, 10.4), M["metal"])
			mesh_box(v, "Chassis", Vector3(0, 0.6, 0), Vector3(2.4, 0.5, 9.6), M["loco"])
			mesh_box(v, "Door", Vector3(1.47, 2.1, 0), Vector3(0.06, 2.2, 1.8), M["wood"])
		"Бомба":
			mesh_cyl(v, "Body", Vector3.ZERO, 0.185, 1.1, M["army"], Vector3(PI / 2, 0, 0))
			mesh_cyl(v, "Nose", Vector3(0, 0, -0.75), 0.185, 0.4, M["army"], Vector3(-PI / 2, 0, 0), 0.04)
			mesh_box(v, "FinA", Vector3(0, 0, 0.7), Vector3(0.5, 0.03, 0.3), M["army"])
			mesh_box(v, "FinB", Vector3(0, 0, 0.7), Vector3(0.03, 0.5, 0.3), M["army"])
		"Граната":
			mesh_cyl(v, "Head", Vector3(0, 0, -0.12), 0.035, 0.11, M["grenade"], Vector3(PI / 2, 0, 0))
			mesh_cyl(v, "Handle", Vector3(0, 0, 0.06), 0.016, 0.24, M["grenade"], Vector3(PI / 2, 0, 0))


# ---------------- материалы ----------------

func _materials() -> void:
	var fsh := load("res://chapters/vera/shaders/facade.gdshader")
	var walls := [Color(0.55, 0.5, 0.44), Color(0.62, 0.56, 0.47), Color(0.47, 0.44, 0.42), Color(0.58, 0.47, 0.4), Color(0.5, 0.52, 0.5)]
	for i in walls.size():
		var fac := ShaderMaterial.new()
		fac.shader = fsh
		fac.set_shader_parameter("wall", walls[i])
		M["facade%d" % i] = fac
	M["facade"] = M["facade0"]
	var fr := ShaderMaterial.new()
	fr.shader = fsh
	fr.set_shader_parameter("wall", Color(0.5, 0.44, 0.4))
	fr.set_shader_parameter("ruined", 1.0)
	M["facade_ruin"] = fr
	var fi := ShaderMaterial.new()
	fi.shader = fsh
	fi.set_shader_parameter("wall", Color(0.66, 0.62, 0.55))
	M["facade_izba"] = fi
	M["roof"] = mat(Color(0.32, 0.2, 0.16))
	M["roof2"] = mat(Color(0.3, 0.31, 0.32), 0.6, 0.4)
	M["roof_tin"] = mat(Color(0.42, 0.3, 0.24), 0.7, 0.3)
	M["trim"] = mat(Color(0.6, 0.58, 0.54))
	M["brick"] = mat(Color(0.5, 0.3, 0.24))
	# Пол: свои бесшовные текстуры (tools/gen_ground_textures.gd).
	M["ground"] = floor_mat("dirt", Color(0.95, 0.95, 0.95))
	M["road"] = floor_mat("cobble", Color(0.92, 0.92, 0.95))
	M["walk"] = floor_mat("slabs", Color(1, 1, 1))
	M["crate"] = mat(Color(0.42, 0.31, 0.19))
	M["sand"] = mat(Color(0.52, 0.47, 0.35))
	M["rubble"] = mat(Color(0.47, 0.45, 0.42))
	M["rubble2"] = mat(Color(0.33, 0.3, 0.27))
	M["wood"] = mat(Color(0.3, 0.22, 0.14))
	M["metal"] = mat(Color(0.3, 0.26, 0.22), 0.6, 0.5)
	M["iron"] = mat(Color(0.24, 0.22, 0.2), 0.6, 0.6)
	M["rail"] = mat(Color(0.4, 0.36, 0.33), 0.4, 0.8)
	M["wagon"] = mat(Color(0.33, 0.28, 0.2))
	M["loco"] = mat(Color(0.12, 0.12, 0.13), 0.6, 0.4)
	M["coal"] = mat(Color(0.05, 0.05, 0.05))
	M["car"] = mat(Color(0.3, 0.32, 0.28), 0.5, 0.3)
	M["army"] = mat(Color(0.33, 0.35, 0.3), 0.7, 0.2)
	M["tarp"] = mat(Color(0.5, 0.46, 0.34))
	M["tank_ru"] = mat(Color(0.32, 0.36, 0.26), 0.7, 0.3)
	M["tank_de"] = mat(Color(0.3, 0.3, 0.29), 0.7, 0.3)
	M["tyre"] = mat(Color(0.1, 0.1, 0.1))
	M["grenade"] = mat(Color(0.45, 0.45, 0.25), 0.6, 0.2)
	M["glass"] = mat(Color(0.1, 0.12, 0.14), 0.1)
	M["boundary"] = mat(Color(0.2, 0.19, 0.18))
	M["door"] = mat(Color(0.12, 0.09, 0.07))
	M["room"] = mat(Color(0.36, 0.34, 0.3))
	M["room_floor"] = mat(Color(0.22, 0.2, 0.18))
	M["plane"] = mat(Color(0.3, 0.32, 0.3), 0.6, 0.3)
	M["wire"] = mat(Color(0.2, 0.2, 0.2), 0.4, 0.8)
	var lamp := StandardMaterial3D.new()
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.75, 0.4)
	lamp.emission_energy_multiplier = 4.0
	lamp.albedo_color = Color(1, 0.9, 0.7)
	M["lamp"] = lamp
	var head := StandardMaterial3D.new()
	head.emission_enabled = true
	head.emission = Color(1.0, 0.95, 0.8)
	head.emission_energy_multiplier = 3.0
	M["headlight"] = head


# ---------------- окружение ----------------

func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	# Небо — пресет «закат» из плагина Stylized Skies; vera.gd смешивает его с ночным.
	sky.sky_material = load("res://addons/stylized_skies/presets/sunset_golden_hour.tres")
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(1.0, 0.81, 0.54)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.ssao_enabled = true
	we.environment = env
	add(lvl, we, "WorldEnvironment")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -35, 0)
	sun.light_color = Color(1.0, 0.86, 0.7)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add(lvl, sun, "Sun")


# ---------------- город ----------------

## Передние ряды вдоль проспекта (z 9..21 и −21..−9) и внешние ряды за
## боковыми улицами (z 27..39 и −39..−27). Отрезки [x0, x1] — между
## проулками; ниши — промежутки между домами, закрытые мешками.
const NORTH := [[-12, 18], [22, 46], [50, 72], [99, 110], [114, 140], [144, 170], [174, 200], [230, 252]]
const SOUTH := [[-12, 14], [18, 40], [44, 72], [88, 100], [160, 186], [190, 220], [224, 252]]


func _world() -> void:
	var world := node3d(lvl, "World")
	# Земля с запасом: края не видны ни с одной точки.
	sbox(world, "Ground", Vector3(120, -1, 0), Vector3(560, 1, 360), M["ground"])
	var streets := node3d(world, "Streets")
	mesh_box(streets, "Avenue", Vector3(120, 0.01, 0), Vector3(268, 0.02, 14), M["road"])
	mesh_box(streets, "WalkN", Vector3(120, 0.05, 8), Vector3(268, 0.1, 2), M["walk"])
	mesh_box(streets, "WalkS", Vector3(120, 0.05, -8), Vector3(268, 0.1, 2), M["walk"])
	mesh_box(streets, "NorthStreet", Vector3(120, 0.01, 24), Vector3(268, 0.02, 6), M["road"])
	mesh_box(streets, "SouthStreet", Vector3(120, 0.01, -24), Vector3(268, 0.02, 6), M["road"])

	var bld := node3d(world, "Buildings")
	# Руины в два этажа — следы прошлых боёв: у блокпоста и на востоке.
	for seg in NORTH:
		_row(bld, "N_%d" % seg[0], seg[0], seg[1], 9, 21, 0.0, [], [], [[50, 72], [174, 200]])
	for seg in SOUTH:
		_row(bld, "S_%d" % seg[0], seg[0], seg[1], -21, -9, 180.0, [], [], [[18, 40]])
	# Цели бомб: группа из модулей «Дом4» (обрушается целиком).
	var t1 := node3d(bld, "Target1")
	_fill(t1, "Дом4", 204, 226, 9, 21, 0.0, "static")
	var t2 := node3d(bld, "Target2")
	_fill(t2, "Дом4", 88, 99, 9, 21, 0.0, "static")
	# Передний ряд у переулка: ниши F — в южной стене (задний двор у переулка).
	_row(bld, "LaneFront", 108, 160, -21, -9, 180.0, [
		[119.1, 121.6, "F3", -19.4], [132.7, 135.2, "F2", -19.4], [146.3, 148.8, "F1", -19.4]])
	# Внешние ряды. На южном — ниши K (обыск) и N1 (обучение патрулю).
	_row(bld, "OuterN_W", -12, 72, 27, 39, 0.0, [], [[44, 72]])
	_row(bld, "OuterN_E", 88, 252, 27, 39, 0.0, [], [[88, 112]])
	_row(bld, "OuterS_W", -12, 72, -39, -27, 180.0, [], [[44, 72]])
	_row(bld, "OuterS_E", 88, 252, -39, -27, 180.0, [
		[111, 113.5, "K4", -28.6], [124.5, 127, "K3", -28.6], [138.5, 141, "K2", -28.6],
		[152.5, 155, "K1", -28.6], [189.5, 192.5, "N1", -29.0]], [[88, 111]])
	# Торцы проспекта и боковых улиц — поперечные ряды домов.
	_fill_z(bld, "EndW", -26, -14, -39, 39, -90.0, "static")
	_fill_z(bld, "EndE", 254, 266, -39, 39, 90.0, "static")
	add(world, preload("res://chapters/vera/sky/backdrop.tscn").instantiate(), "Skyline")

	node3d(world, "Doors")
	_boundary(world)
	_railway(world)
	_props(world)
	_states(world)
	_car(world)
	_lamps(world)
	_markers()


## Ряд модулей от x0 до x1 (z0..z1). yaw 0 — фасад к −Z, 180 — к +Z.
## niches: [[x0, x1, имя, z дна ниши]] — промежутки между домами, дно
## закрыто мешками. izba: участки [x0, x1], где вместо «Дом4» — «Изба».
func _row(parent: Node, nm: String, x0: float, x1: float, z0: float, z1: float, yaw: float, niches: Array, izba := [], ruin := []) -> void:
	var grp := node3d(parent, nm)
	var cuts: Array = [[x0, x1]]
	for n in niches:
		var nx: Array = []
		for c in cuts:
			if n[0] > c[0] and n[1] < c[1]:
				nx.append([c[0], n[0]])
				nx.append([n[1], c[1]])
			else:
				nx.append(c)
		cuts = nx
	for c in cuts:
		var kind := "Дом4"
		for r in izba:
			if c[0] >= r[0] - 0.01 and c[1] <= r[1] + 0.01:
				kind = "Изба"
		for r in ruin:
			if c[0] >= r[0] - 0.01 and c[1] <= r[1] + 0.01:
				kind = "Руина2"
		_fill(grp, kind, c[0], c[1], z0, z1, yaw, "static")
	for n in niches:
		# Дно ниши — мешки поперёк промежутка, дальше от улицы — глухо.
		var facade_z := z0 if absf(n[3] - z0) < absf(n[3] - z1) else z1
		var sgn := signf(n[3] - facade_z)
		var w: float = n[1] - n[0]
		prop(grp, "Мешки_Ниша_" + n[2], "Мешки", Vector3((n[0] + n[1]) * 0.5, 0, n[3] + sgn * 0.5), 0.0,
			Vector3(w, 1.5, 1.0))
		# Остаток промежутка до дальнего фасада — невидимая стена (боксов не видно).
		var far_z := z1 if facade_z == z0 else z0
		var a0: float = n[3] + sgn * 1.0
		sbox(grp, "Стена_Ниша_" + n[2], Vector3((n[0] + n[1]) * 0.5, 0, (a0 + far_z) * 0.5), Vector3(w, 9.0, absf(far_z - a0)), null)


## Заполнить отрезок [a, b] модулями kind (ширина по X, глубина z0..z1).
## «Изба» глубиной 6 м ставится к улице. Номинальная ширина модели
## растягивается под отрезок не больше чем на ±20 %.
func _fill(parent: Node, kind: String, a: float, b: float, z0: float, z1: float, yaw: float, body: String) -> void:
	var nom: Vector3 = NOM[kind]
	var L := b - a
	var n := maxi(1, int(round(L / nom.x)))
	var w := L / n
	var depth := absf(z1 - z0)
	var zc := (z0 + z1) * 0.5
	if kind == "Изба":
		depth = nom.z
		# Фасад к улице: при yaw 0 улица на −Z (край z0), при 180 — на +Z (край z1).
		zc = (minf(z0, z1) + depth * 0.5) if yaw == 0.0 else (maxf(z0, z1) - depth * 0.5)
	for i in n:
		var cx := a + w * (i + 0.5)
		var h := nom.y if kind != "Дом4" else nom.y * rng.randf_range(0.85, 1.08)
		prop(parent, "%s_%d" % [kind, uid()], kind, Vector3(cx, 0, zc), yaw, Vector3(w, h, depth), body)


## Ряд вдоль оси Z (торцы проспекта). yaw −90 — фасад к +X, 90 — к −X.
func _fill_z(parent: Node, nm: String, x0: float, x1: float, z0: float, z1: float, yaw: float, body: String) -> void:
	var grp := node3d(parent, nm)
	var L := z1 - z0
	var n := maxi(1, int(round(L / 12.0)))
	var w := L / n
	for i in n:
		var cz := z0 + w * (i + 0.5)
		prop(grp, "Дом4_%d" % uid(), "Дом4", Vector3((x0 + x1) * 0.5, 0, cz), yaw, Vector3(w, 13.5 * rng.randf_range(0.9, 1.1), x1 - x0), body)


## Фон за границей карты (без коллизий): дома скрывают пустоту, путь
## уходит между ними и заворачивает.
func _backdrop(parent: Node) -> void:
	var bd := node3d(parent, "Backdrop")
	for r in [
		["B1N_W", -40, 70, 44, 56, 0.0], ["B1N_E", 92, 280, 44, 56, 0.0],
		["B1S_W", -40, 70, -56, -44, 180.0], ["B1S_E", 92, 280, -56, -44, 180.0],
		["B2N_E", 96, 250, 62, 74, 0.0], ["B2S_W", -40, 60, -74, -62, 180.0],
		["B3N", -70, 130, 84, 96, 0.0], ["B3S", 30, 260, -96, -84, 180.0],
	]:
		var g := node3d(bd, r[0])
		_fill(g, "Дом4", r[1], r[2], r[3], r[4], r[5], "none")
	_fill_z(bd, "EndW2", -40, -28, -70, 70, -90.0, "none")
	_fill_z(bd, "EndE2", 268, 280, -70, 70, 90.0, "none")


func _boundary(world: Node3D) -> void:
	# Невидимые стены по периметру (страховка за домами).
	var b := node3d(world, "Boundary")
	sbox(b, "WallW", Vector3(-27, 0, 0), Vector3(1, 14, 82), null)
	sbox(b, "WallE", Vector3(267, 0, 0), Vector3(1, 14, 82), null)
	sbox(b, "WallN_W", Vector3(22.5, 0, 40.5), Vector3(101, 14, 1), null)
	sbox(b, "WallN_E", Vector3(177.5, 0, 40.5), Vector3(181, 14, 1), null)
	sbox(b, "WallS_W", Vector3(22.5, 0, -40.5), Vector3(101, 14, 1), null)
	sbox(b, "WallS_E", Vector3(177.5, 0, -40.5), Vector3(181, 14, 1), null)
	# Коридор пути: дальше хвоста/головы стоящего поезда игроку нельзя.
	pblock(b, "RailEndN", Vector3(80, 0, 37), Vector3(16, 14, 8))
	pblock(b, "RailEndS", Vector3(80, 0, -37), Vector3(16, 14, 8))


# ---------------- железная дорога ----------------

func _rail_curve() -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.25
	var pts: Array = []
	# Юг: путь приходит с востока за домами и поворачивает на север.
	var x := 230.0
	while x > 110.0:
		pts.append(Vector3(x, 0, -75))
		x -= 4.0
	for i in 16:
		var t := deg_to_rad(90.0 - 90.0 * i / 16.0)
		pts.append(Vector3(110.0 - 30.0 * cos(t), 0, -45.0 - 30.0 * sin(t)))
	var z := -45.0
	while z < 45.0:
		pts.append(Vector3(80, 0, z))
		z += 4.0
	# Север: поворот на запад за домами.
	for i in 17:
		var t := deg_to_rad(90.0 * i / 16.0)
		pts.append(Vector3(50.0 + 30.0 * cos(t), 0, 45.0 + 30.0 * sin(t)))
	x = 46.0
	while x > -100.0:
		pts.append(Vector3(x, 0, 75))
		x -= 4.0
	for p in pts:
		c.add_point(p)
	return c


func _rail_segment_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sl := BoxMesh.new()
	sl.size = Vector3(2.6, 0.14, 0.24)
	for i in 8:
		st.append_from(sl, 0, Transform3D(Basis(), Vector3(0, 0.12, -2.1 + i * 0.6)))
	var rl := BoxMesh.new()
	rl.size = Vector3(0.08, 0.16, 4.8)
	st.append_from(rl, 0, Transform3D(Basis(), Vector3(0.76, 0.27, 0)))
	st.append_from(rl, 0, Transform3D(Basis(), Vector3(-0.76, 0.27, 0)))
	var m := st.commit()
	m.surface_set_material(0, M["rail"])
	return m


## Звено рельсов из модели: длина вдоль Z (4,8 м), ширина 2,6 м, пивот —
## центр основания. Модель лежит вдоль X, поэтому поворачиваем на 90°.
func _rail_model_mesh(path: String) -> ArrayMesh:
	var inst := ModelLib.load_model(path)
	if inst == null:
		return null
	var found := inst.find_children("*", "MeshInstance3D", true, false)
	if found.is_empty():
		inst.free()
		return null
	var src := (found[0] as MeshInstance3D).mesh
	var ab := src.get_aabb()
	var rb := Basis(Vector3.UP, deg_to_rad(90.0))
	var k := Vector3(4.8 / ab.size.x, 4.8 / ab.size.x, 2.6 / ab.size.z)   # в осях модели
	var sm := Basis.from_scale(k)
	# Сначала масштаб в осях модели, затем поворот.
	var xf_basis := rb * sm
	var cen := (ab.position + ab.size * 0.5)
	var origin := -(xf_basis * Vector3(cen.x, ab.position.y, cen.z))
	var out := ArrayMesh.new()
	var st := SurfaceTool.new()
	for i in src.get_surface_count():
		st.clear()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(src, i, Transform3D(xf_basis, origin))
		st.set_material(src.surface_get_material(i))
		st.commit(out)
	inst.free()
	return out


func _railway(world: Node3D) -> void:
	var rw := node3d(world, "Railway")
	var path := Path3D.new()
	path.curve = _rail_curve()
	add(rw, path, "Path")
	var curve := path.curve
	var total := curve.get_baked_length()
	# Путь — звенья модели «Рельсы» (MultiMesh: замените mesh на меш модели).
	var seg := 4.8
	var n := int(total / seg)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _rail_segment_mesh()
	var rp: String = MODEL_SCENES["Рельсы"]
	if rp != "" and ResourceLoader.exists(rp):
		var rm := _rail_model_mesh(rp)
		if rm != null:
			mm.mesh = rm
	mm.instance_count = n
	var bm := MultiMesh.new()
	bm.transform_format = MultiMesh.TRANSFORM_3D
	var bb := BoxMesh.new()
	bb.size = Vector3(3.4, 0.12, 4.85)
	bb.material = M["rubble2"]
	bm.mesh = bb
	bm.instance_count = n
	# Буфер заполняется вручную: в headless-сборке set_instance_transform
	# ничего не сохраняет. Формат TRANSFORM_3D — 12 float на экземпляр.
	var buf := PackedFloat32Array()
	for i in n:
		var xf := curve.sample_baked_with_rotation((i + 0.5) * seg, true, true)
		var b := xf.basis
		buf.append_array([b.x.x, b.y.x, b.z.x, xf.origin.x, b.x.y, b.y.y, b.z.y, xf.origin.y, b.x.z, b.y.z, b.z.z, xf.origin.z])
	mm.buffer = buf
	bm.buffer = buf
	var tr := MultiMeshInstance3D.new()
	tr.multimesh = mm
	add(rw, tr, "Track")
	tr.set_meta("model", "Рельсы")
	var bl := MultiMeshInstance3D.new()
	bl.multimesh = bm
	add(rw, bl, "Ballast")
	# Поезд: паровоз, тендер, 4 вагона — каждый AnimatableBody3D со своей
	# коллизией. Голова — на север (+Z), лицо моделей (−Z) — по ходу.
	var train := node3d(lvl, "Train")
	var cars := [["Loco", "Паровоз", 22.45]]
	for i in 4:
		cars.append(["Wagon%d" % (i + 1), "Вагон", 6.65 - i * 10.5])
	for c in cars:
		var car := prop(train, c[0], c[1], Vector3(80, 0, c[2]), 180.0, Vector3.ZERO, "anim")
		if c[0] == "Loco":
			marker(car, "SmokePoint", Vector3(0, 5.0, -8.4))


# ---------------- укрытия и предметы ----------------

## Укрытие в бою/стелсе — модель «Мешки» под нужный размер.
## kind задаёт размер: crates — 1.5×1.35×2.6 (длинная сторона поперёк
## проспекта), sand — 1.0×1.15×3.0, sandx — 3.0×1.15×1.0, cart — 2.6×1.3×1.5.
func _cover(parent: Node, nm: String, base: Vector3, kind: String) -> void:
	match kind:
		"crates":
			prop(parent, "Мешки_" + nm, "Мешки", base, 90.0, Vector3(2.6, 1.35, 1.5))
		"sand":
			prop(parent, "Мешки_" + nm, "Мешки", base, 90.0, Vector3(3.0, 1.15, 1.0))
		"sandx":
			prop(parent, "Мешки_" + nm, "Мешки", base, 0.0, Vector3(3.0, 1.15, 1.0))
		"cart":
			prop(parent, "Мешки_" + nm, "Мешки", base, 0.0, Vector3(2.6, 1.3, 1.5))
		"barrel":
			prop(parent, "Бочка_" + nm, "Бочка", base)


func _props(world: Node3D) -> void:
	var p := node3d(world, "Props")
	# Часть I: укрытия боёв (остаются и на обратном пути — следы боёв).
	for c in [
		["E1_A", Vector3(42, 0, -4.4), "crates"], ["E1_B", Vector3(42, 0, 3.5), "crates"],
		["E1_C", Vector3(32, 0, -1), "cart"],
		["Def_1", Vector3(50, 0, -4), "crates"], ["Def_2", Vector3(53, 0, 3), "cart"],
		["Def_3", Vector3(57, 0, -1), "sand"], ["Def_4", Vector3(59.5, 0, 5.2), "crates"],
		["Def_5", Vector3(58, 0, -6), "sandx"],
		["E2_A", Vector3(112, 0, -3), "cart"], ["E2_B", Vector3(116, 0, 4), "crates"],
		["E2_C", Vector3(121, 0, -0.5), "sand"],
		["EA2_A", Vector3(157, 0, -3.5), "crates"], ["EA2_B", Vector3(160, 0, 3), "cart"],
		["EA2_C", Vector3(163, 0, -0.5), "sand"],
		["EA3_A", Vector3(176, 0, 5), "crates"], ["EA3_B", Vector3(178, 0, -2), "crates"],
		["E3_A", Vector3(214, 0, -4), "crates"], ["E3_B", Vector3(216, 0, 3), "crates"],
		# Часть II: укрытия стелса.
		["P1_Cover0", Vector3(203, 0, -22.4), "crates"],
		["X_1", Vector3(86.5, 0, -19.5), "crates"], ["X_2", Vector3(83.5, 0, -11), "cart"],
		["X_3", Vector3(75.5, 0, -14), "sand"], ["X_4", Vector3(85.5, 0, -3.5), "crates"],
		["X_5", Vector3(74.5, 0, -6.5), "crates"], ["X_6", Vector3(76, 0, 7), "sandx"],
		["R1", Vector3(37, 0, 0.5), "barrel"],
		# Сопровождение: на уровне пары (x≈128) укрытие для неё и Веры, дальше — цепочка к бою EA2.
		["Esc_Pair", Vector3(129, 0, -6.2), "crates"],
		["Esc_1", Vector3(130.5, 0, -1.4), "sand"], ["Esc_2", Vector3(131.5, 0, 3.8), "crates"],
		["Esc_3", Vector3(137, 0, -3.9), "cart"], ["Esc_4", Vector3(140, 0, 2.0), "sand"],
		["Esc_5", Vector3(145, 0, -2.6), "crates"], ["Esc_6", Vector3(148, 0, 4.2), "cart"],
	]:
		_cover(p, c[0], c[1], c[2])
	# Начало уровня (первые ~20 м): брошенная техника, заграждения, завалы и бочки;
	# середина проспекта свободна.
	for o in [
		["Грузовик", "Грузовик", 13.5, 5.2, 78.0], ["Машина", "Машина", 12.0, -5.0, 112.0],
		["Танк", "Танк_PzIV", 23.5, 5.0, 118.0], ["Машина2", "Машина", 0.5, 4.6, 65.0],
		["Грузовик2", "Грузовик", -1.5, -4.8, 100.0],
		["Завал1", "Завал", 19.0, -6.8, 20.0], ["Завал2", "Завал_стены", 27.5, -6.9, 0.0],
		["Завал3", "Завал", 4.0, 7.0, 140.0], ["Завал4", "Завал", 3.0, -7.0, 250.0],
		["Ёж1", "Ёж", 17.5, 2.6, 30.0], ["Ёж2", "Ёж", 24.5, -4.2, 75.0], ["Ёж3", "Ёж", 9.0, 7.0, 10.0],
		["Бочка1", "Бочка", 15.5, -3.0, 0.0], ["Бочка2", "Бочка", 20.5, 6.8, 0.0],
		["Бочка3", "Бочка", 27.0, 2.2, 0.0],
	]:
		prop(p, "Старт_" + o[0], o[1], Vector3(o[2], 0, o[3]), o[4])
	_cover(p, "Start_A", Vector3(18, 0, -5.0), "sandx")
	_cover(p, "Start_B", Vector3(27.5, 0, 5.8), "crates")
	# Блокпост перед поездом: мешки с проходом в центре, ежи по краям.
	_cover(p, "Block_N", Vector3(65, 0, 3.8), "sand")
	_cover(p, "Block_S", Vector3(65, 0, -3.8), "sand")
	_cover(p, "Block_N2", Vector3(65, 0, 6.2), "sand")
	_cover(p, "Block_S2", Vector3(65, 0, -6.2), "sand")
	_cover(p, "Block_M", Vector3(63.5, 0, 0), "sand")
	prop(p, "Ёж_Block_N", "Ёж", Vector3(63, 0, 8.3), 20.0)
	prop(p, "Ёж_Block_S", "Ёж", Vector3(63, 0, -8.3), -15.0)
	# Грузовик с прожектором (у блокпоста, кабина к −Z).
	prop(p, "Грузовик", "Грузовик", Vector3(69.5, 0, 6.6), 0.0)
	# Подбитый Т-34 в южной улице: заслоняет переулок от патруля 1.
	prop(p, "Танк_Т34_Переулок", "Танк_Т34", Vector3(169, 0, -24.4), 102.0)
	# Торцы проспекта: подбитые танки, ежи, мешки — улица «заканчивается».
	prop(p, "Танк_PzIV_Запад", "Танк_PzIV", Vector3(-7, 0, 2.5), 35.0)
	prop(p, "Танк_Т34_Восток", "Танк_Т34", Vector3(249, 0, -4), 20.0)
	for e in [[-10, -5.5, 10.0], [-11, 6.5, 40.0], [-10, 11, 0.0], [251, 4, 15.0], [252, -9, 30.0], [-10, -24, 0.0],
			[-9, 24, 25.0], [251, 24, 10.0], [251, -24, 50.0]]:
		prop(p, "Ёж_Торец_%d" % uid(), "Ёж", Vector3(e[0], 0, e[1]), e[2])
	prop(p, "Мешки_ТорецЗ", "Мешки", Vector3(-11.5, 0, -1.5), 90.0)
	prop(p, "Мешки_ТорецВ", "Мешки", Vector3(252, 0, 10), 90.0)
	# Бочки по городу (декор).
	for b in [[30, 8.6], [118, -8.6], [180, 8.6], [210, -22], [96, -26.5]]:
		prop(p, "Бочка_%d" % uid(), "Бочка", Vector3(b[0], 0, b[1]), rng.randf() * 360.0)


func _rubble_group(parent: Node, nm: String, x0: float, x1: float, z0: float, z1: float, h: float) -> StaticBody3D:
	## Завал: одна коллизия-коробка, визуал — кучи «Завал»/«Завал_стены».
	var sb := sbox(parent, nm, Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5), Vector3(x1 - x0, h, z1 - z0), null)
	var vis := node3d(sb, "Visual", Vector3(0, -h * 0.5, 0))
	var nx := maxi(1, int(round((x1 - x0) / 5.0)))
	var nz := maxi(1, int(round((z1 - z0) / 5.0)))
	for i in nx:
		for j in nz:
			var kind := "Завал_стены" if (i + j) % 3 == 1 else "Завал"
			var pos := Vector3(-(x1 - x0) * 0.5 + (x1 - x0) * (i + 0.5) / nx, 0, -(z1 - z0) * 0.5 + (z1 - z0) * (j + 0.5) / nz)
			var hp: float = NOM[kind].y * clampf(h / 3.0, 0.8, 1.3)
			prop(vis, "%s_%d" % [kind, uid()], kind, pos, rng.randf() * 360.0, Vector3(6.0, hp, 6.0), "none")
	return sb


func _barricade(parent: Node, nm: String, x0: float, x1: float, z0: float, z1: float) -> StaticBody3D:
	## Заграждение: коллизия-коробка, визуал — ежи и мешки.
	var sb := sbox(parent, nm, Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5), Vector3(x1 - x0, 2.6, z1 - z0), null)
	var vis := node3d(sb, "Visual", Vector3(0, -1.3, 0))
	var along_x := (x1 - x0) > (z1 - z0)
	var ln := (x1 - x0) if along_x else (z1 - z0)
	var steps := maxi(1, int(ln / 2.2))
	for i in steps:
		var t := -ln * 0.5 + ln * (i + 0.5) / steps
		var pos := Vector3(t, 0, 0) if along_x else Vector3(0, 0, t)
		if i % 2 == 0:
			prop(vis, "Ёж_%d" % uid(), "Ёж", pos, rng.randf_range(0, 90), Vector3.ZERO, "none")
		else:
			prop(vis, "Мешки_%d" % uid(), "Мешки", pos, 0.0 if along_x else 90.0, Vector3(2.2, 1.4, 1.2), "none")
	return sb


func _states(world: Node3D) -> void:
	# Второе состояние города: включается один раз после первой бомбёжки.
	var s2 := node3d(world, "State2")
	# Завал 1 (бомба 1 в Target1): проспект, соседние проходы, руины дома.
	_rubble_group(s2, "Rubble1", 202, 220, -9.2, 9.2, 3.4)
	_rubble_group(s2, "Rubble1_AlleyW", 199.5, 204.5, 9, 16, 3.0)
	_rubble_group(s2, "Rubble1_AlleyE", 225.5, 230.5, 9, 16, 3.0)
	var r1 := node3d(s2, "Target1_Ruin")
	_fill(r1, "Дом4_разрушен", 204, 226, 9, 21, 0.0, "static")
	# Перекрытые проходы, чтобы маршрут был один.
	_barricade(s2, "Bar_AlleyS186", 186, 190, -11.5, -10.0)
	_barricade(s2, "Bar_AlleyN110", 110, 114, 10.0, 11.5)
	_barricade(s2, "Bar_AlleyN140", 140, 144, 10.0, 11.5)
	_barricade(s2, "Bar_AlleyN170", 170, 174, 10.0, 11.5)
	_barricade(s2, "Bar_SouthStW", 62, 63.5, -27, -21)
	_barricade(s2, "Bar_NorthStW", 62, 63.5, 21, 27)
	# Забор поперёк задней улицы у прохода 100–108 — его снесёт вторая бомба.
	var fence := sbox(s2, "Fence104", Vector3(99.5, 0, -24), Vector3(0.3, 2.6, 6.0), M["wood"])
	fence.set_meta("note", "Сносится взрывом второй бомбы — открывает обход по задней улице")
	# Освещённая подворотня (обход завала 1): фонарь у прохода.
	var gate := node3d(s2, "Gate220", Vector3(222, 0, -9))
	prop(gate, "Фонарь_Подворотня", "Фонарь_столб", Vector3(-2.6, 0, -0.6), 90.0, Vector3.ZERO, "none")
	var gl := OmniLight3D.new()
	gl.position = Vector3(-1.3, 4.4, -0.6)
	gl.light_color = Color(1.0, 0.7, 0.4)
	gl.light_energy = 3.0
	gl.omni_range = 11.0
	gl.shadow_enabled = true
	add(gate, gl, "Light")
	# Горящая бочка у завала (свет и звук-ориентир).
	var fire := node3d(s2, "Fire1", Vector3(212, 0, -8))
	prop(fire, "Бочка_Огонь", "Бочка", Vector3.ZERO, 0.0, Vector3.ZERO, "none")
	var fl := OmniLight3D.new()
	fl.position = Vector3(0, 1.4, 0)
	fl.light_color = Color(1.0, 0.5, 0.2)
	fl.light_energy = 4.0
	fl.omni_range = 14.0
	add(fire, fl, "Light")
	# Свет на выходе из переулка и у входа в него — фонари с лампой; у бочки — костёр.
	_night_lamp(s2, "LaneExitLamp", Vector3(101.5, 0, -12), -90.0)
	_night_lamp(s2, "LaneEntryLamp", Vector3(161, 0, -21.8), 0.0)
	var l3 := OmniLight3D.new()
	l3.position = Vector3(37, 1.6, 0.5)
	l3.light_color = Color(1.0, 0.5, 0.2)
	l3.light_energy = 3.0
	l3.omni_range = 12
	add(s2, l3, "BarrelFire")
	_night_lamps(s2)
	# Прожектор на кузове грузовика.
	var sl := Node3D.new()
	sl.position = Vector3(69.5, 2.2, 7.6)
	sl.set_script(load(S + "searchlight.gd"))
	add(s2, sl, "Searchlight")
	var pts := node3d(sl, "Points")
	for i in 5:
		var pp: Vector3 = [Vector3(86, 0, -18), Vector3(80, 0, -9), Vector3(84, 0, -1), Vector3(77, 0, -21), Vector3(79, 0, 4)][i]
		marker(pts, "P%d" % i, pp - sl.position)
	# Завал 2 (бомба 2 в Target2): появляется отдельно, по событию.
	var r2 := node3d(world, "Rubble2Group")
	_rubble_group(r2, "Rubble2", 88, 104.2, -9.2, 9.2, 3.4)
	var ru2 := node3d(r2, "Target2_Ruin")
	_fill(ru2, "Дом4_разрушен", 88, 99, 9, 21, 0.0, "static")
	var fire2 := node3d(r2, "Fire2", Vector3(101.5, 0, -25.6))
	prop(fire2, "Бочка_Огонь2", "Бочка", Vector3.ZERO, 0.0, Vector3.ZERO, "none")
	var f2 := OmniLight3D.new()
	f2.position = Vector3(0, 1.4, 0)
	f2.light_color = Color(1.0, 0.5, 0.2)
	f2.light_energy = 4.0
	f2.omni_range = 12.0
	add(fire2, f2, "Light")
	# Безопасный барьер (только для игрока) на время второй бомбы.
	pblock(world, "Bomb2Safety", Vector3(104.6, 0, 0), Vector3(0.5, 6, 18.4))


func _car(_world: Node3D) -> void:
	# Машина в точке А: перёд к +X (yaw −90 разворачивает лицо модели −Z на +X).
	var car := prop(lvl, "Car", "Машина", Vector3(4, 0, -4.5), -90.0)
	for i in 2:
		var sp := SpotLight3D.new()
		sp.position = Vector3(0.55 if i == 0 else -0.55, 0.78, -2.05)
		sp.rotation_degrees = Vector3(-18, 0, 0)
		sp.light_color = Color(1.0, 0.93, 0.75)
		sp.light_energy = 5.0
		sp.spot_range = 12.0
		sp.spot_angle = 26.0
		sp.spot_angle_attenuation = 0.6
		sp.shadow_enabled = i == 0
		add(car, sp, "Headlight%d" % i)
	marker(car, "Door", Vector3(1.3, 0, 0.3))


func _lamps(world: Node3D) -> void:
	var lamps := node3d(world, "LampPosts")
	var x := 10.0
	var i := 0
	while x < 250.0:
		if x < 70 or x > 90:
			var z := 9.6 if i % 2 == 0 else -9.6
			# Кронштейн (−Z модели) смотрит на проезжую часть.
			prop(lamps, "Фонарь_%d" % i, "Фонарь_столб", Vector3(x, 0, z), 0.0 if z > 0 else 180.0, Vector3.ZERO, "none")
		x += 26.0
		i += 1


## Лампа уличного фонаря в его локальных координатах (кронштейн к −Z).
const LAMP_BULB := Vector3(0, 4.55, -1.0)


## Ночной фонарь: модель «Фонарь_столб» + тёплый свет и светящаяся лампа.
func _night_lamp(parent: Node3D, nm: String, pos: Vector3, yaw: float, with_model := true) -> void:
	var root: Node3D
	if with_model:
		root = prop(parent, nm, "Фонарь_столб", pos, yaw, Vector3.ZERO, "none")
	else:
		root = node3d(parent, nm, pos, yaw)
	var l := OmniLight3D.new()
	l.position = LAMP_BULB
	l.light_color = Color(1.0, 0.78, 0.45)
	l.light_energy = 2.6
	l.omni_range = 13.0
	l.omni_attenuation = 1.2
	add(root, l, "Light")
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.85, 0.55)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.78, 0.45)
	gm.emission_energy_multiplier = 4.0
	var glow := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	glow.mesh = sm
	glow.material_override = gm
	glow.position = LAMP_BULB + Vector3(0, 0.12, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add(root, glow, "Glow")


## Ночью: свет в уже стоящих столбах проспекта и новые фонари часто вдоль
## проспекта и боковых улиц (включаются вместе со вторым состоянием города).
func _night_lamps(s2: Node3D) -> void:
	var nl := node3d(s2, "NightLamps")
	# Старые столбы (World/LampPosts): только свет.
	var x := 10.0
	var i := 0
	while x < 250.0:
		if x < 70 or x > 90:
			var z := 9.6 if i % 2 == 0 else -9.6
			_night_lamp(nl, "Post_%d" % i, Vector3(x, 0, z), 0.0 if z > 0 else 180.0, false)
		x += 26.0
		i += 1
	# Проспект: новые фонари между старыми, кроме коридора путей и завалов.
	var j := 0
	x = 16.0
	while x < 252.0:
		var skip := (x > 68 and x < 92) or (x > 86 and x < 106) or (x > 198 and x < 234)
		if not skip:
			var z2 := 9.6 if j % 2 == 0 else -9.6
			_night_lamp(nl, "Ave_%d" % j, Vector3(x, 0, z2), 0.0 if z2 > 0 else 180.0)
		x += 13.0
		j += 1
	# Боковые улицы: фонарь каждые 12 м попеременно с двух сторон.
	for side in [-1, 1]:
		var k := 0
		x = -4.0
		while x < 252.0:
			if not (x > 56 and x < 96):
				var za: float = 24.0 * side
				var z3: float = za + (2.2 if k % 2 == 0 else -2.2)
				# Кронштейн (−Z) смотрит на ось улицы.
				_night_lamp(nl, "St%s_%d" % ["S" if side < 0 else "N", k], Vector3(x, 0, z3), 0.0 if z3 > za else 180.0)
			x += 12.0
			k += 1


# ---------------- маркеры, триггеры, бои, патрули ----------------

func _markers() -> void:
	var cps := node3d(lvl, "Checkpoints")
	var W := 90.0     # смотреть на -X (запад)
	var E := -90.0    # смотреть на +X (восток)
	for c in [
		["CP_Start", Vector3(8, 0, 0), E], ["CP_E1", Vector3(25, 0, 0), E],
		["CP_Block", Vector3(68, 0, 0), W], ["CP_Train", Vector3(92, 0, 0), E],
		["CP_Escort", Vector3(124, 0, -3), E], ["CP_EscortA3", Vector3(150, 0, -3), E],
		["CP_E3", Vector3(197, 0, 0), E], ["CP_B", Vector3(234, 0, 0), E],
		["CP_Return", Vector3(237, 0, 0), W], ["CP_Patrol1", Vector3(222, 0, -14), 0.0],
		["CP_Lane", Vector3(163, 0, -24), W], ["CP_Avenue", Vector3(106, 0, -10.5), 180.0],
		["CP_Crossing", Vector3(96, 0, -24), W], ["CP_Final", Vector3(56, 0, -1), W],
	]:
		marker(cps, c[0], c[1], c[2])

	var tr := node3d(lvl, "Triggers")
	area(tr, "T_E1", 24, 28, -37, 37)
	area(tr, "T_Blockpost", 64.8, 72, -7, 7)
	area(tr, "T_E2", 94, 98, -37, 37)
	area(tr, "T_E3", 198, 202, -37, 37)
	area(tr, "T_Patrol1", 212, 224, -27, -21)
	area(tr, "T_Lane", 158, 162, -27, -21)
	area(tr, "T_Bomb2", 103, 112, -9.5, -2)
	area(tr, "T_Crossing", 88.5, 98, -27, -21)
	area(tr, "T_Final", 58, 71.5, -7, 7)
	area(tr, "T_R1", 50, 54, -9, 9)
	# Зона обрушения (для проверки «игрок не внутри завала»).
	area(tr, "Z_Rubble2", 87.5, 104.4, -9.5, 9.5, 6.0)

	var marks := node3d(lvl, "Marks")
	for m in [
		["Partisan", Vector3(66.26099, 0, -3.5469165)], ["PartisanHide", Vector3(66.25002, 0, -3.4945385)],
		["A1_Man", Vector3(127, 0, -8.0)], ["A1_Woman", Vector3(128.2, 0, -8.2)],
		["H1_Man", Vector3(127.7, 0, -6.8)], ["H1_Woman", Vector3(127.7, 0, -5.6)],
		["A2", Vector3(150, 0, -8.15)], ["A3", Vector3(167, 0, -8.15)],
		["A4", Vector3(194, 0, -8.15)], ["A4_Door", Vector3(194, 0, -8.85)],
		["Contact", Vector3(242, 0, 3)], ["ContactExit", Vector3(250, 0, 7)],
		["Bomb1Target", Vector3(215, 15, 15)], ["Bomb2Target", Vector3(93.5, 13, 15)],
		["SafeBomb2", Vector3(107, 0, -6)], ["FenceSpot", Vector3(99.5, 0, -24)],
		["CarDoor", Vector3(3.7, 0, -3.1)], ["LaneExit", Vector3(104, 0, -14)],
		["CrossingGoal", Vector3(70, 0, 0)], ["Patrol1Goal", Vector3(163, 0, -24)],
		["Detour1", Vector3(222, 0, -12)], ["Interrogation", Vector3(0, -200, 0)],
	]:
		marker(marks, m[0], m[1])
	# Постановочная камера первой бомбёжки.
	var cc := Camera3D.new()
	var ccp := Vector3(238, 2.2, -6)
	cc.transform = Transform3D(Basis.looking_at(Vector3(214, 13, 14) - ccp, Vector3.UP), ccp)
	cc.far = 500.0
	add(lvl, cc, "CutsceneCam")

	var enc := node3d(lvl, "Encounters")
	# Каждый S* — точка появления; его дочерние C* — цепочка укрытий
	# (от дальнего к ближнему к игроку).
	_enc(enc, "E1", [[Vector3(55, 0, -3), [Vector3(43.3, 0, -4.4), Vector3(33.4, 0, -1.4)]],
		[Vector3(57, 0, 4), [Vector3(43.3, 0, 3.5), Vector3(36, 0, 5.5)]]])
	_enc(enc, "Defense", [
		[Vector3(30, 0, -4), [Vector3(48.7, 0, -4.6), Vector3(56.2, 0, -6.8)]],
		[Vector3(32, 0, 3), [Vector3(51.5, 0, 3.4), Vector3(58.6, 0, 5.4)]],
		[Vector3(42, 0, -11), [Vector3(48.7, 0, -3.3), Vector3(56.2, 0, -1.8)]],
		[Vector3(48, 0, 11), [Vector3(51.5, 0, 2.3), Vector3(56.2, 0, -0.1)]],
		[Vector3(36, 0, 0), [Vector3(44, 0, 1.5), Vector3(56.2, 0, -1.2)]],
		[Vector3(20, 0, 2), [Vector3(48.7, 0, -4.0), Vector3(58.6, 0, 4.4)]],
	])
	_enc(enc, "E2", [[Vector3(130, 0, -4), [Vector3(113.6, 0, -3)]],
		[Vector3(132, 0, 3), [Vector3(117.3, 0, 4)]]])
	_enc(enc, "EA2", [[Vector3(172, 0, -4), [Vector3(158.3, 0, -3.5)]],
		[Vector3(174, 0, 2), [Vector3(161.6, 0, 3)]]])
	_enc(enc, "EA3", [[Vector3(172, 0, 19), [Vector3(172, 0, 11), Vector3(177.3, 0, 5.2)]],
		[Vector3(188, 0, -16), [Vector3(188, 0, -9), Vector3(179.3, 0, -2)]]])
	_enc(enc, "E3", [[Vector3(224, 0, -3), [Vector3(215.3, 0, -4)]],
		[Vector3(226, 0, 3), [Vector3(217.3, 0, 3)]]])
	_enc(enc, "R1", [[Vector3(35.5, 0, -2), [Vector3(40.7, 0, -4.4)]],
		[Vector3(36.5, 0, 2.5), [Vector3(40.7, 0, 3.5)]],
		[Vector3(29, 0, -3), [Vector3(30.2, 0, -1)]],
		[Vector3(33, 0, 5), [Vector3(35.9, 0, 0.5)]],
		[Vector3(30, 0, 5.5), [Vector3(40.7, 0, 2.6)]]])

	var pat := node3d(lvl, "Patrols")
	# P1 — обучение: ходит по южной улице между аптекой и подбитым танком.
	var p1 := node3d(pat, "P1")
	p1.set_meta("lamp_range", 22.0)
	p1.set_meta("lamp_half_angle", 18.0)
	_wp(p1, "W0", Vector3(197, 0, -24), 0.6, 6.0, 2.2)
	_wp(p1, "W1", Vector3(177, 0, -24), 0.6, 6.0, 2.2)
	# P2 — обыск переулка (южная улица x 108–160, ниши F — в северной стене,
	# K — в южной). Порядок постоянный, но не по порядку:
	# F3 → K4 (назад) → K3 → K2 (мимо F2) → F2 (назад, долго) → K1 → F1 (назад) → восточный конец → обратно.
	var p2 := node3d(pat, "P2")
	p2.set_meta("lamp_range", 12.0)
	p2.set_meta("lamp_half_angle", 22.0)
	_wp(p2, "Start", Vector3(110, 0, -24), 1.5, 0.0, 1.5)
	_wp(p2, "F3", Vector3(120.35, 0, -22.9), 2.2, 18.0, 1.5, Vector3(120.35, 0.8, -20.2))
	_wp(p2, "K4", Vector3(112.25, 0, -25.1), 2.0, 18.0, 1.5, Vector3(112.25, 0.8, -27.8))
	_wp(p2, "K3", Vector3(125.75, 0, -25.1), 2.0, 18.0, 1.5, Vector3(125.75, 0.8, -27.8))
	_wp(p2, "K2", Vector3(139.75, 0, -25.1), 3.0, 16.0, 1.5, Vector3(139.75, 0.8, -27.8))
	_wp(p2, "F2", Vector3(133.95, 0, -22.9), 4.0, 22.0, 1.5, Vector3(133.95, 0.8, -20.2))
	_wp(p2, "K1", Vector3(153.75, 0, -25.1), 2.0, 18.0, 1.5, Vector3(153.75, 0.8, -27.8))
	_wp(p2, "F1", Vector3(147.55, 0, -22.9), 2.0, 18.0, 1.5, Vector3(147.55, 0.8, -20.2))
	_wp(p2, "EastEnd", Vector3(157, 0, -24), 3.0, 25.0, 1.5, Vector3(165, 0.8, -24))
	_wp(p2, "Back", Vector3(112, 0, -24), 1.0, 0.0, 1.7)
	# P3a/P3b — перекрёсток у переезда: сходятся в центре, стоят и светят в разные стороны.
	var p3a := node3d(pat, "P3a")
	_wp(p3a, "S", Vector3(80, 0, -31), 1.2, 10.0, 1.6)
	_wp(p3a, "C", Vector3(80, 0, -1.4), 4.0, 15.0, 1.6, Vector3(92, 0.5, -3))
	var p3b := node3d(pat, "P3b")
	_wp(p3b, "N", Vector3(80, 0, 31), 1.2, 10.0, 1.6)
	_wp(p3b, "C", Vector3(80, 0, 1.4), 4.0, 15.0, 1.6, Vector3(68, 0.5, 3))


func _enc(parent: Node, nm: String, spawns: Array) -> void:
	var e := node3d(parent, nm)
	var i := 0
	for s in spawns:
		var sm := marker(e, "S%d" % i, s[0])
		var j := 0
		for c in s[1]:
			marker(sm, "C%d" % j, c - (s[0] as Vector3))
			j += 1
		i += 1


func _wp(parent: Node3D, nm: String, pos: Vector3, wait: float, sweep: float, speed: float, look: Variant = null) -> void:
	var m := marker(parent, nm, pos)
	m.set_meta("wait", wait)
	m.set_meta("sweep", sweep)
	m.set_meta("speed", speed)
	if look != null:
		marker(m, "Look", (look as Vector3) - pos)


# ---------------- персонажи ----------------

func _figure(parent: Node, coat: Color, hat: String, hat_col: Color, prop_kind: String, height := 1.75) -> Node3D:
	var f := Node3D.new()
	f.set_script(load(S + "figure.gd"))
	f.set("coat", coat)
	f.set("hat", hat)
	f.set("hat_color", hat_col)
	f.set("prop", prop_kind)
	f.set("height", height)
	return add(parent, f, "Visual")


func _capsule(parent: Node, r: float, h: float) -> void:
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = h
	c.shape = cap
	c.position = Vector3(0, h * 0.5, 0)
	add(parent, c, "Col")


func _actors() -> void:
	var pl := CharacterBody3D.new()
	pl.set_script(load(S + "player.gd"))
	pl.position = Vector3(8, 0, 0)
	pl.rotation_degrees = Vector3(0, -90, 0)
	add(lvl, pl, "Player")
	_capsule(pl, 0.33, 1.7)
	var vf := _figure(pl, Color(0.22, 0.24, 0.3), "scarf", Color(0.5, 0.16, 0.14), "pistol", 1.68)
	vf.set("trousers", Color(0.16, 0.16, 0.18))
	marker(pl, "Muzzle", Vector3(0.3, 1.45, -0.7))

	var rig := Node3D.new()
	rig.set_script(load(S + "cam_rig.gd"))
	add(lvl, rig, "CamRig")
	var arm := SpringArm3D.new()
	add(rig, arm, "Arm")
	var cam := Camera3D.new()
	cam.current = true
	cam.far = 500.0
	add(arm, cam, "Camera")

	var allies := node3d(lvl, "Allies")
	for a in [["Partisan", "partisan", Vector3(66.25, 0, -3.5)], ["Man", "man", Vector3(127, 0, -8.0)],
			["Woman", "woman", Vector3(128.2, 0, -8.2)], ["ContactMan", "contact", Vector3(242, 0, 3)]]:
		var b := CharacterBody3D.new()
		b.set_script(load(S + "ally.gd"))
		b.set("role", a[1])
		b.position = a[2]
		add(allies, b, a[0])
		_capsule(b, 0.32, 1.75)
		match a[1]:
			"partisan":
				_figure(b, Color(0.35, 0.27, 0.18), "cap", Color(0.2, 0.2, 0.18), "rifle")
			"man":
				_figure(b, Color(0.3, 0.3, 0.33), "cap", Color(0.25, 0.22, 0.2), "none")
			"woman":
				_figure(b, Color(0.4, 0.22, 0.2), "scarf", Color(0.7, 0.6, 0.45), "none", 1.65)
			"contact":
				_figure(b, Color(0.2, 0.22, 0.27), "cap", Color(0.15, 0.15, 0.17), "papers")

	# Бомбардировщик (перёд — −Z). Скрыт до бомбёжки.
	var plane := node3d(lvl, "Bomber")
	plane.visible = false
	var pv := node3d(plane, "Visual")
	if ResourceLoader.exists(BOMBER_MODEL):
		_model(pv, BOMBER_MODEL, Vector3(20, 4.2, 14), 180.0, false, true)
	else:
		mesh_box(pv, "Fuselage", Vector3.ZERO, Vector3(1.6, 1.6, 13), M["plane"])
		mesh_box(pv, "Wing", Vector3(0, 0.1, -1.0), Vector3(20, 0.3, 2.8), M["plane"])


## Прототипы для эффектов: бомба и граната копируются из них в игре.
func _protos() -> void:
	var pr := node3d(lvl, "Protos")
	pr.visible = false
	prop(pr, "Bomb", "Бомба", Vector3.ZERO, 0.0, Vector3.ZERO, "none")
	prop(pr, "Grenade", "Граната", Vector3.ZERO, 0.0, Vector3.ZERO, "none")


func _interrogation() -> void:
	var ir := Node3D.new()
	ir.set_script(load(S + "interrogation.gd"))
	ir.position = Vector3(0, -200, 0)
	add(lvl, ir, "Interrogation")
	var room := node3d(ir, "Room")
	sbox(room, "Floor", Vector3(0, -0.2, 0), Vector3(5.4, 0.2, 5.4), M["room_floor"])
	sbox(room, "Ceiling", Vector3(0, 3.0, 0), Vector3(5.4, 0.2, 5.4), M["room"])
	sbox(room, "WallS", Vector3(0, 0, 2.6), Vector3(5.4, 3, 0.2), M["room"])
	sbox(room, "WallE", Vector3(2.6, 0, 0), Vector3(0.2, 3, 5.4), M["room"])
	sbox(room, "WallW", Vector3(-2.6, 0, 0), Vector3(0.2, 3, 5.4), M["room"])
	sbox(room, "WallN_A", Vector3(0.6, 0, -2.6), Vector3(4.2, 3, 0.2), M["room"])
	sbox(room, "WallN_B", Vector3(-2.35, 0, -2.6), Vector3(0.7, 3, 0.2), M["room"])
	sbox(room, "WallN_Top", Vector3(-1.5, 2.2, -2.6), Vector3(1.0, 0.8, 0.2), M["room"])
	mesh_box(room, "Door", Vector3(-1.5, 1.1, -2.68), Vector3(1.0, 2.2, 0.08), M["door"])
	var table := sbox(room, "Table", Vector3(0, 0, 0.35), Vector3(1.6, 0.78, 0.9), null)
	mesh_box(table, "Top", Vector3(0, 0.36, 0), Vector3(1.6, 0.06, 0.9), M["wood"])
	for lx in [-0.72, 0.72]:
		for lz in [-0.38, 0.38]:
			mesh_box(table, "Leg", Vector3(lx, -0.03, lz), Vector3(0.06, 0.72, 0.06), M["wood"])
	# Стул Веры (она сидит, руки в наручниках — перед собой).
	mesh_box(room, "ChairSeat", Vector3(0, 0.46, 1.5), Vector3(0.48, 0.05, 0.46), M["wood"])
	mesh_box(room, "ChairBack", Vector3(0, 0.9, 1.75), Vector3(0.5, 0.9, 0.06), M["wood"])
	# Точка для будущей модели рук в наручниках: кисти лежат на краю стола
	# (модель придёт отдельно).
	marker(room, "HandsAnchor", Vector3(0, 0.81, 0.72))
	# Лампа под потолком.
	mesh_box(ir, "Cord", Vector3(0.2, 2.6, 0.0), Vector3(0.02, 0.6, 0.02), M["wire"])
	mesh_box(ir, "BulbMesh", Vector3(0.2, 2.25, 0.0), Vector3(0.12, 0.14, 0.12), M["lamp"])
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0.2, 2.15, 0.0)
	bulb.light_color = Color(1.0, 0.78, 0.5)
	bulb.light_energy = 2.2
	bulb.omni_range = 7.0
	bulb.shadow_enabled = true
	add(ir, bulb, "Bulb")
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.2, 1.4)
	cam.fov = 68
	cam.near = 0.03
	add(ir, cam, "Cam")
	cam.rotation_degrees = Vector3(-8, 0, 0)
	var gen := node3d(ir, "General", Vector3(1.5, 0, -1.7))
	_figure(gen, Color(0.36, 0.38, 0.34), "peaked", Color(0.34, 0.36, 0.32), "pistol", 1.84)
	var off := node3d(ir, "Officer", Vector3(-1.5, 0, -2.05))
	_figure(off, Color(0.33, 0.35, 0.31), "peaked", Color(0.3, 0.33, 0.29), "papers", 1.78)
	var gpath := node3d(ir, "GenPath")
	for i in 4:
		marker(gpath, "P%d" % i, [Vector3(1.5, 0, -1.7), Vector3(1.8, 0, 0.6), Vector3(-0.2, 0, -1.9), Vector3(-1.6, 0, 0.3)][i])
	marker(ir, "Front", Vector3(0, 0, -0.55))
	marker(ir, "Aim", Vector3(0.25, 0, -0.35))


func _ui() -> void:
	var hud := CanvasLayer.new()
	hud.set_script(load(S + "hud.gd"))
	add(lvl, hud, "HUD")
	var post := CanvasLayer.new()
	post.set_script(load(S + "post.gd"))
	add(lvl, post, "Post")
