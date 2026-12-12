extends SceneTree
## Готовит модели Artemiy/ к станции: models/<предмет>.scn, которые стоят в props/<предмет>.tscn.
##
##   GODOT --headless --path . --script res://chapters/marina/tools/build_models.gd -- incubator jar_culture
##   GODOT --headless --path . --script res://chapters/marina/tools/build_models.gd -- all
##
## Исходник — один меш с запечённой текстурой, высотой около метра. Сборщик ставит его
## на пол в размер блокинга, лицом в +Z, собирает материал и выделяет отдельными узлами то,
## что работает в игре: экраны и жидкости (группа marina_main_power — гаснут при аварии),
## кольца терминала связи, рычаги и лампы щита.
## Обновилась модель в Artemiy/ — перезапустите сборщик. Сцены props/ он не трогает.

const SRC := "res://Artemiy/"
const OUT := "res://chapters/marina/models/"
const POWER := &"marina_main_power"
const OFF_COLOR := Color(0.16, 0.19, 0.22)  ## погашенный экран

## model    — файл; tex — папка и шаблон текстур (цвет, ORM, нормали);
## scale    — во сколько раз увеличить; yaw — довернуть лицом в +Z, градусы;
## pivot    — точка исходника (x, z), которая станет началом координат предмета;
## back     — если задано, по глубине предмет ставится так: задняя плоскость на этой отметке z.
## cables   — [от, до]: куски выше отметки «от» вытянуть вверх до «до» (кабели щита уходят к потолку);
## smooth   — маску свечения сгладить: у пульта экраны почти одного цвета с рамкой;
## glow     — светящиеся части: имя → {box: [от, до] в координатах исходника, hue: [от, до],
##            sat, val: [от, до], energy, tint: оттенок свечения, off: затемнить саму деталь под свечением, power: гаснет при аварии,
##            mask: грани крупнее светящегося пятна — свечение вырезается по цвету текстуры}.
const MODELS := {
	"comms_terminal": {model = "связь с землей/model/связь с землей.fbx", tex = "связь с землей/textures/Image_%d.png",
		scale = Vector3.ONE * 3.85, yaw = -33.5, pivot = Vector2(-0.155, -0.103), back = -0.856, glow = {
			"ScreensLit": {box = [Vector3(-1, 0.22, -1), Vector3(1, 0.42, 1)], hue = [0.48, 0.6], sat = 0.35, val = [0.5, 1.0], energy = 1.0, tint = Color(0.25, 0.75, 1.0), power = false}}},
	"lab_terminal_bio": {model = "терминал_зеленый/model/терминал_зеленый.fbx", tex = "терминал_зеленый/textures/Image_%d.png",
		scale = Vector3.ONE * 2.0, pivot = Vector2(0, 0.03), glow = {
			"ScreensLit": {box = [Vector3(-0.17, 0.45, -0.2), Vector3(0.17, 0.97, 0.3)], hue = [0.25, 0.45], sat = 0.2, val = [0.5, 1.0], energy = 0.75, tint = Color(0.3, 0.9, 0.45), off = true, mask = true}}},
	"lab_terminal_micro": {model = "терминал_фиолетовый/model/терминал фиолетовый.glb", tex = "терминал_фиолетовый/model/терминал фиолетовый_%d.png",
		scale = Vector3.ONE * 2.04, pivot = Vector2(0.02, -0.03), glow = {
			"ScreensLit": {box = [Vector3(-0.2, 0.64, -0.2), Vector3(0.24, 0.92, 0.1)], hue = [0.68, 0.88], sat = 0.1, val = [0.4, 1.0], energy = 1.0, tint = Color(0.6, 0.3, 1.0), off = true}}},
	"electrical_panel": {model = "электрощит/model/электрощит.glb", tex = "электрощит/model/электрощит_%d.png",
		scale = Vector3(2.7, 2.6, 2.2), pivot = Vector2(0, 0), back = -0.37, cables = [0.82, 1.26], glow = {}},
	"separator": {model = "4 капсулы/model/4 капсулы.fbx", tex = "4 капсулы/textures/Image_%d.png",
		scale = Vector3.ONE * 5.4, pivot = Vector2(0, 0), glow = {
			"Liquid1Lit": {box = [Vector3(-0.48, 0.19, -0.1), Vector3(-0.27, 0.43, 0.1)], hue = [0.7, 0.95], sat = 0.2, val = [0.35, 1.0], energy = 1.0, tint = Color(0.75, 0.45, 1.0), mask = true},
			"Liquid2Lit": {box = [Vector3(-0.22, 0.19, -0.1), Vector3(-0.04, 0.43, 0.1)], hue = [0.48, 0.62], sat = 0.2, val = [0.45, 1.0], energy = 1.0, tint = Color(0.35, 0.8, 1.0), mask = true},
			"Liquid3Lit": {box = [Vector3(0.04, 0.19, -0.1), Vector3(0.21, 0.43, 0.1)], hue = [0.88, 1.0], sat = 0.2, val = [0.45, 1.0], energy = 1.0, tint = Color(1.0, 0.45, 0.65), mask = true},
			"Liquid4Lit": {box = [Vector3(0.27, 0.19, -0.1), Vector3(0.48, 0.43, 0.1)], hue = [0.7, 0.95], sat = 0.2, val = [0.35, 1.0], energy = 1.0, tint = Color(0.75, 0.45, 1.0), mask = true}}},
	"bioreactor": {model = "капсула бронированая/model/капсула_бронированая.glb", tex = "капсула бронированая/model/капсула_бронированая_%d.png",
		scale = Vector3.ONE * 3.6, pivot = Vector2(0.03, -0.02), glow = {
			"LiquidLit": {box = [Vector3(-0.2, 0.22, -0.25), Vector3(0.25, 0.75, 0.2)], hue = [0.2, 0.45], sat = 0.13, val = [0.45, 1.0], energy = 1.0, tint = Color(0.4, 1.0, 0.45), mask = true},
			"RingLit": {box = [Vector3(-0.4, 0.0, -0.4), Vector3(0.4, 0.12, 0.4)], hue = [0.25, 0.48], sat = 0.2, val = [0.4, 1.0], energy = 1.2, tint = Color(0.4, 1.0, 0.5), mask = true}}},
	"filter_tank": {model = "капсула с краном/model/капсула с краном.fbx", tex = "капсула с краном/textures/Image_%d.png",
		scale = Vector3.ONE * 2.0, pivot = Vector2(0.05, 0), glow = {
			"LiquidLit": {box = [Vector3(-0.15, 0.2, -0.2), Vector3(0.24, 0.9, 0.2)], hue = [0.48, 0.62], sat = 0.15, val = [0.5, 1.0], energy = 1.0, tint = Color(0.35, 0.8, 1.0), mask = true}}},
	"jar_culture": {model = "банка средняя/model/банка средняя.glb", tex = "банка средняя/model/банка средняя_%d.png",
		scale = Vector3.ONE * 0.37, pivot = Vector2(-0.03, -0.05), glow = {
			"LiquidLit": {box = [Vector3(-1, 0.1, -1), Vector3(1, 0.75, 1)], hue = [0.18, 0.45], sat = 0.18, val = [0.4, 1.0], energy = 0.8, tint = Color(0.45, 1.0, 0.45), mask = true}}},
	"flask_tall": {model = "колбочка/model/колбочка (2).glb", tex = "колбочка/model/колбочка (2)_%d.png",
		scale = Vector3.ONE * 0.4, pivot = Vector2(0, -0.02), glow = {
			"LiquidLit": {box = [Vector3(-1, 0.11, -1), Vector3(1, 0.75, 1)], hue = [0.48, 0.62], sat = 0.2, val = [0.5, 1.0], energy = 0.8, tint = Color(0.35, 0.8, 1.0), mask = true}}},
	"jar_sealed": {model = "банка/model/банка.glb", tex = "банка/model/банка_%d.png",
		scale = Vector3.ONE * 0.39, pivot = Vector2(0, -0.03), glow = {
			"LiquidLit": {box = [Vector3(-1, 0.12, -1), Vector3(1, 0.7, 1)], hue = [0.35, 0.5], sat = 0.15, val = [0.5, 1.0], energy = 0.8, tint = Color(0.4, 1.0, 0.7), mask = true}}},
	"spacesuit_booth": {model = "скафандр/model/скафандр.glb", tex = "скафандр/model/скафандр_%d.png",
		scale = Vector3.ONE * 2.25, pivot = Vector2(0, 0), back = -0.32, glow = {}},
	"instrument_rack": {model = "сервер/model/сервер.glb", tex = "сервер/model/сервер_%d.png",
		scale = Vector3(2.35, 2.26, 1.75), pivot = Vector2(0, 0), back = -0.25, glow = {
			"ScreenLit": {box = [Vector3(-0.15, 0.61, 0.03), Vector3(0.05, 0.77, 0.1)], hue = [0.4, 0.58], sat = 0.2, val = [0.1, 0.6], energy = 1.6, tint = Color(0.35, 0.9, 1.0), off = true}}},
	"cargo_rack": {model = "шкаф снаряжения/model/шкаф снаряжения.fbx", tex = "шкаф снаряжения/textures/Image_%d.png",
		scale = Vector3(2.25, 2.15, 1.9), pivot = Vector2(0, 0), back = -0.25, glow = {}},
	"crew_lockers": {model = "шкафчик/model/шкафчик.glb", tex = "шкафчик/model/шкафчик_%d.png",
		scale = Vector3(2.2, 1.95, 2.0), pivot = Vector2(-0.075, 0), back = -0.22, glow = {}},
	"incubator": {model = "инкубатор/model/инкубатор.glb", tex = "инкубатор/model/инкубатор_%d.png",
		scale = Vector3(1.9, 1.79, 1.72), pivot = Vector2(0, 0), back = -0.33, glow = {
			"WindowLit": {box = [Vector3(-0.17, 0.44, -0.1), Vector3(0.17, 0.8, 0.06)], hue = [0.28, 0.48], sat = 0.2, val = [0.1, 1.0], energy = 0.55, tint = Color(0.45, 1.0, 0.5), off = true},
			"DisplayLit": {box = [Vector3(-0.08, 0.86, 0.0), Vector3(0.04, 0.98, 0.06)], hue = [0.4, 0.56], sat = 0.15, val = [0.3, 1.0], energy = 0.9, tint = Color(0.5, 1.0, 0.9), off = true, mask = true}}},
	"sample_freezer": {model = "холодильник/model/холодильник.glb", tex = "холодильник/model/холодильник_%d.png",
		scale = Vector3(2.1, 1.98, 2.0), pivot = Vector2(-0.02, 0), back = -0.34, glow = {
			"GaugeLit": {box = [Vector3(-0.2, 0.6, 0.0), Vector3(-0.08, 0.82, 0.08)], hue = [0.45, 0.6], sat = 0.3, val = [0.3, 1.0], energy = 1.2, tint = Color(0.5, 0.9, 1.0), mask = true}}},
	"monitor_desk": {model = "компы/model/компы.fbx", tex = "компы/textures/Image_%d.001.png",
		scale = Vector3(2.4, 2.45, 2.2), pivot = Vector2(-0.03, -0.03), glow = {
			"ScreensLit": {box = [Vector3(-0.46, 0.35, -0.2), Vector3(0.42, 0.72, 0.06)], hue = [0.5, 0.6], sat = 0.35, val = [0.45, 1.0], energy = 1.0, tint = Color(0.25, 0.7, 1.0), off = true}}},
	"pilot_console": {model = "пульт урпавления/model/пульт управления (2).glb", tex = "пульт урпавления/model/пульт управления (2)_%d.png",
		scale = Vector3(1.6, 1.4, 1.42), smooth = true, pivot = Vector2(-0.01, -0.06), glow = {
			"ScreensLit": {box = [Vector3(-0.32, 0.68, -0.25), Vector3(0.3, 0.86, 0.1)], hue = [0.44, 0.575], sat = 0.3, val = [0.35, 1.0], energy = 1.3, tint = Color(0.35, 0.9, 1.0), off = true, mask = true}}},
}

## Геометрия исходника: вершины, острова (связные куски) и цвет текстуры.
var v: PackedVector3Array
var nrm: PackedVector3Array
var uv: PackedVector2Array
var idx: PackedInt32Array
var island: PackedInt32Array  ## треугольник → остров
var boxes := {}               ## остров → AABB в координатах исходника
var picture: Image
var xf: Transform3D


func _initialize() -> void:
	var names := OS.get_cmdline_user_args()
	if names.is_empty():
		print("Укажите предметы после «--»: all или ", " ".join(MODELS.keys()))
		quit(1)
		return
	if "all" in names:
		names = PackedStringArray(MODELS.keys())
	DirAccess.make_dir_recursive_absolute(OUT + "materials")
	for nm in names:
		_build(nm)
	quit()


func _build(nm: String) -> void:
	var spec: Dictionary = MODELS[nm]
	_read(spec)
	if spec.has("cables"):
		_stretch(spec.cables[0], spec.cables[1])
	_place(spec)
	var root := Node3D.new()
	root.name = "Model"
	var mat := _material(nm, spec)
	var tris := range(idx.size() / 3)
	var report := []

	# Отдельные узлы, которые можно двигать.
	var parts: Dictionary = {}
	if nm == "comms_terminal":
		parts = _rings(mat)
	elif nm == "electrical_panel":
		parts = _switches(mat)
	var ring: Node3D = null
	for part: String in parts:
		var own: Array = parts[part].tris
		tris = _without(tris, own)
		var parent: Node3D = root
		if nm == "comms_terminal":
			if ring == null:
				ring = Node3D.new()
				ring.name = "SignalRing"
				root.add_child(ring)
				ring.owner = root
				ring.position = parts[part].pivot
			parent = ring
		var node := _add(root, parent, part, own, parts[part].get("material", mat), parts[part].pivot)
		if parent == root:
			node.position = parts[part].pivot
		report.append("%s %d" % [part, own.size()])

	# Светящиеся части: копия поверх детали. Прячется она — деталь остаётся погашенной.
	var dark: Array = []
	var mask := _mask(nm, spec.glow)
	for part: String in spec.glow:
		var g: Dictionary = spec.glow[part]
		var own := _pick(g, tris)
		if own.is_empty():
			push_error("%s: для %s не нашлось ни одного треугольника" % [nm, part])
			continue
		if g.get("off", false):
			if g.has("mask"):
				var shade := _cut(mat.duplicate(), mask)
				shade.albedo_color = OFF_COLOR
				_add(root, root, part.replace("Lit", "Off"), own, _save_material(shade, nm + "_" + part.replace("Lit", "Off").to_snake_case()), Vector3.ZERO, 0.002)
			else:
				dark.append_array(own)
		var lit := _add(root, root, part, own, _glow_material(nm, part, mat, g.energy, g.tint, mask if g.has("mask") else null, g.get("off", not g.has("mask"))), Vector3.ZERO, 0.004)
		lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g.get("power", true):
			lit.add_to_group(POWER, true)
		report.append("%s %d" % [part, own.size()])
	if not dark.is_empty():
		tris = _without(tris, dark)
		var off: StandardMaterial3D = mat.duplicate()
		off.albedo_color = OFF_COLOR
		_add(root, root, "ScreensOff", dark, _save_material(off, nm + "_off"), Vector3.ZERO)
	var body := _add(root, root, "Body", tris, mat, Vector3.ZERO)
	root.move_child(body, 0)

	var scene := PackedScene.new()
	scene.pack(root)
	var err := ResourceSaver.save(scene, OUT + nm + ".scn", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("%s: %s" % [nm, error_string(err)])
	var box := AABB(xf * v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(xf * p)
	print("%-19s %.2f × %.2f × %.2f  x %.2f…%.2f  z %.2f…%.2f  треуг. %d  %s" % [nm, box.size.x, box.size.y, box.size.z,
		box.position.x, box.end.x, box.position.z, box.end.z, idx.size() / 3, ", ".join(report)])
	root.free()


func _read(spec: Dictionary) -> void:
	var node: Node = (load(SRC + spec.model) as PackedScene).instantiate()
	var mi: MeshInstance3D = node.find_children("*", "MeshInstance3D", true, false)[0]
	var a := mi.mesh.surface_get_arrays(0)
	v = a[Mesh.ARRAY_VERTEX]
	nrm = a[Mesh.ARRAY_NORMAL]
	uv = a[Mesh.ARRAY_TEX_UV]
	idx = a[Mesh.ARRAY_INDEX]
	var local := mi.transform
	for i in v.size():
		v[i] = local * v[i]
		nrm[i] = (local.basis * nrm[i]).normalized()
	node.free()
	picture = Image.load_from_file(ProjectSettings.globalize_path(SRC + spec.tex % 0))

	var ids := {}
	var parent := PackedInt32Array()
	var weld := PackedInt32Array()
	weld.resize(v.size())
	for i in v.size():
		var key := Vector3i((v[i] * 20000.0).round())
		if not ids.has(key):
			ids[key] = parent.size()
			parent.append(parent.size())
		weld[i] = ids[key]
	for i in range(0, idx.size(), 3):
		var first := _find(parent, weld[idx[i]])
		for j: int in [1, 2]:
			parent[_find(parent, weld[idx[i + j]])] = first
	island.resize(idx.size() / 3)
	boxes.clear()
	for t in island.size():
		var r := _find(parent, weld[idx[t * 3]])
		island[t] = r
		for j in 3:
			var p := v[idx[t * 3 + j]]
			boxes[r] = (boxes[r] as AABB).expand(p) if boxes.has(r) else AABB(p, Vector3.ZERO)


func _find(parent: PackedInt32Array, x: int) -> int:
	while parent[x] != x:
		x = parent[x]
	return x


func _stretch(from: float, to: float) -> void:
	var top := 0.0
	for p in v:
		top = maxf(top, p.y)
	var moved := {}
	for t in island.size():
		if (boxes[island[t]] as AABB).get_center().y < from:
			continue
		for j in 3:
			moved[idx[t * 3 + j]] = true
	for i: int in moved:
		if v[i].y > from:
			v[i].y = from + (v[i].y - from) * (to - from) / (top - from)


func _place(spec: Dictionary) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(spec.get("yaw", 0.0)))
	var pivot: Vector2 = spec.pivot
	var at := turn * Vector3(pivot.x, 0, pivot.y)
	xf = Transform3D(Basis.from_scale(spec.scale) * turn, -(spec.scale * at))
	if spec.has("back"):
		var back := INF
		for p in v:
			back = minf(back, (xf * p).z)
		xf.origin.z += float(spec.back) - back


## Треугольники нужного цвета внутри коробки: цвет проверяется в середине и ближе к углам.
func _pick(g: Dictionary, from: Array) -> Array:
	var box := AABB(g.box[0], g.box[1] - g.box[0])
	var out := []
	for t: int in from:
		var mid := (v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0
		if not box.has_point(mid):
			continue
		var hits := 0
		for w: Vector3 in [Vector3(1, 1, 1) / 3.0, Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7)]:
			var c := _color(uv[idx[t * 3]] * w.x + uv[idx[t * 3 + 1]] * w.y + uv[idx[t * 3 + 2]] * w.z)
			if _matches(g, c):
				hits += 1
		if hits >= 3 or (g.has("mask") and _touches(g, t)):
			out.append(t)
	return out


func _touches(g: Dictionary, t: int) -> bool:
	for a in 9:
		for b in 9 - a:
			var w := Vector3(a, b, 8 - a - b) / 8.0
			if _matches(g, _color(uv[idx[t * 3]] * w.x + uv[idx[t * 3 + 1]] * w.y + uv[idx[t * 3 + 2]] * w.z)):
				return true
	return false


func _matches(g: Dictionary, c: Color) -> bool:
	return c.h >= g.hue[0] and c.h <= g.hue[1] and c.s >= g.sat and c.v >= g.val[0] and c.v <= g.val[1]


## Текстура свечения: цвет модели, а прозрачность вырезает всё, что не подходит ни одной детали с mask.
func _mask(nm: String, glow: Dictionary) -> Texture2D:
	var parts := glow.values().filter(func(g: Dictionary) -> bool: return g.has("mask"))
	if parts.is_empty():
		return null
	var img: Image = picture.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)
	for y in 1024:
		for x in 1024:
			var c := img.get_pixel(x, y)
			if not parts.any(func(g: Dictionary) -> bool: return _matches(g, c)):
				img.set_pixel(x, y, Color(c, 0.0))
	if MODELS[nm].get("smooth", false):
		var soft: Image = img.duplicate()
		soft.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		soft.resize(1024, 1024, Image.INTERPOLATE_CUBIC)
		for y in 1024:
			for x in 1024:
				img.set_pixel(x, y, Color(img.get_pixel(x, y), 1.0 if soft.get_pixel(x, y).a > 0.5 else 0.0))
	if MODELS[nm].scale.y < 1.0:
		img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps()
	img.compress(Image.COMPRESS_S3TC)
	var path := OUT + "materials/%s_glow.res" % nm
	var tex := ImageTexture.create_from_image(img)
	ResourceSaver.save(tex, path, ResourceSaver.FLAG_COMPRESS)
	tex.take_over_path(path)
	return tex


func _color(at: Vector2) -> Color:
	var size := picture.get_size()
	return picture.get_pixel(int(fposmod(at.x, 1.0) * (size.x - 1)), int(fposmod(at.y, 1.0) * (size.y - 1)))


func _without(all: Array, cut: Array) -> Array:
	var gone := {}
	for t: int in cut:
		gone[t] = true
	return all.filter(func(t: int) -> bool: return not gone.has(t))


## Треугольники островов, чья середина попала в коробку.
func _islands(center: Vector3, reach: Vector3, max_size := 1.0) -> Array:
	var zone := AABB(center - reach, reach * 2.0)
	var out := []
	for t in island.size():
		var b: AABB = boxes[island[t]]
		if zone.has_point(b.get_center()) and b.get_longest_axis_size() <= max_size:
			out.append(t)
	return out


## Кольца и шар внутри рамы. Начало координат каждого — центр рамы, чтобы их можно было вращать.
func _rings(mat: StandardMaterial3D) -> Dictionary:
	var center := Vector3(-0.155, 0.607, -0.103)
	var out := {}
	for t in island.size():
		var size := (boxes[island[t]] as AABB).size
		if (boxes[island[t]] as AABB).get_center().distance_to(center) > 0.03:
			continue
		for ring: Array in [["LayerA", Vector3(0.162, 0.246, 0.195)], ["LayerB", Vector3(0.232, 0.091, 0.223)],
				["LayerC", Vector3(0.158, 0.173, 0.154)], ["Core", Vector3(0.047, 0.045, 0.047)]]:
			if size.distance_to(ring[1]) < 0.01:
				if not out.has(ring[0]):
					out[ring[0]] = {tris = [], pivot = xf * center}
				out[ring[0]].tris.append(t)
	out["Core"].material = _glow_material("comms_terminal", "Core", mat, 1.6, Color.WHITE, null)
	out["LayerC"].material = _glow_material("comms_terminal", "LayerC", mat, 0.9, Color(0.5, 0.9, 1.0), null)
	return out


## Рычаги и лампы щита: ряд сверху вниз, столбец слева направо. Начало координат — ось рычага.
func _switches(mat: StandardMaterial3D) -> Dictionary:
	var out := {}
	var lit := _glow_material("electrical_panel", "LampLit", mat, 1.8, Color(1.0, 0.8, 0.45), null)
	for row in 3:
		for col in 3:
			var at := Vector3([-0.099, -0.007, 0.082][col], [0.533, 0.421, 0.31][row], 0.02)
			for part: Array in [["Lever", at, Vector3(0.03, 0.034, 0.03)], ["Lamp", at + Vector3(0, 0.05, -0.01), Vector3(0.012, 0.008, 0.008)]]:
				var own := _islands(part[1], part[2], 0.08)
				if not own.is_empty():
					out["%s_%d_%d" % [part[0], row + 1, col + 1]] = {tris = own, pivot = xf * part[1]}
				# Горящая лампа узнаётся по светлой текстуре.
				if part[0] == "Lamp" and not own.is_empty():
					var light := 0.0
					for t: int in own:
						light += _color((uv[idx[t * 3]] + uv[idx[t * 3 + 1]] + uv[idx[t * 3 + 2]]) / 3.0).v
					if light / own.size() > 0.6:
						out["Lamp_%d_%d" % [row + 1, col + 1]].material = lit
	return out


func _add(root: Node3D, parent: Node3D, nm: String, tris: Array, mat: Material, pivot: Vector3, lift := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals := xf.basis.inverse().transposed()
	var known := {}
	# Приподнять копию над деталью. Нормали сводятся по точкам, чтобы на стыках граней не было щелей.
	var raised := {}
	if lift > 0.0:
		for t: int in tris:
			for j in 3:
				var p := v[idx[t * 3 + j]].snappedf(0.0001)
				raised[p] = raised.get(p, Vector3.ZERO) + (normals * nrm[idx[t * 3 + j]]).normalized()
	for t: int in tris:
		for j in 3:
			var i := idx[t * 3 + j]
			if not known.has(i):
				known[i] = known.size()
				st.set_normal((normals * nrm[i]).normalized())
				st.set_uv(uv[i])
				var up: Vector3 = raised.get(v[i].snappedf(0.0001), Vector3.ZERO)
				st.add_vertex(xf * v[i] - pivot + up.normalized() * lift)
			st.add_index(known[i])
	st.generate_tangents()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mat)
	if tris.size() > 300:
		im.generate_lods(60.0, 25.0, [])
	var node := MeshInstance3D.new()
	node.name = nm
	node.mesh = im.get_mesh()
	parent.add_child(node)
	node.owner = root
	return node


func _material(nm: String, spec: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(SRC + spec.tex % 0)
	mat.metallic = 1.0
	mat.metallic_texture = load(SRC + spec.tex % 1)
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness_texture = mat.metallic_texture
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.normal_enabled = true
	mat.normal_texture = load(SRC + spec.tex % 2)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # у моделей есть тонкие детали из одной стороны
	return _save_material(mat, nm)


func _glow_material(nm: String, part: String, base: StandardMaterial3D, energy: float, tint: Color, mask: Texture2D, screen := true) -> StandardMaterial3D:
	var mat: StandardMaterial3D = base.duplicate()
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if mask:
		_cut(mat, mask)
	if screen:
		mat.albedo_color = Color(0.3, 0.3, 0.3)  # светится сам, а не отражает: иначе экран белёсый
	mat.emission_texture = mask if mask else base.albedo_texture
	mat.emission_energy_multiplier = energy
	return _save_material(mat, nm + "_" + part.to_snake_case())


## Оставить от детали только то, что вырезано маской.
func _cut(mat: StandardMaterial3D, mask: Texture2D) -> StandardMaterial3D:
	mat.albedo_texture = mask
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	return mat


func _save_material(mat: StandardMaterial3D, nm: String) -> StandardMaterial3D:
	var path := OUT + "materials/%s.tres" % nm
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	return mat
