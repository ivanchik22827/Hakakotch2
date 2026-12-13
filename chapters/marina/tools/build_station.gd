extends SceneTree
## Сборщик блокинга станции. Каждый модуль — отдельная сцена в modules/.
##
##   GODOT --headless --path . --script res://chapters/marina/tools/build_station.gd -- bio_lab hub
##   GODOT --headless --path . --script res://chapters/marina/tools/build_station.gd -- all
##
## Перезаписывает ТОЛЬКО названные сцены. После того как модуль начали править
## руками в редакторе, его больше не пересобирайте: правки пропадут.
## Материалы собирает build_materials.gd, его запускают раньше.
## Главные предметы — готовые сцены из props/ (их блокинг собирает build_props.gd).
##
## План: центр станции — Hub. Стороны света: рубка на севере (−Z), биология на
## востоке, техмодуль на юго-юго-востоке (ниже), микробиология на западе (выше).

const Kit := preload("res://chapters/marina/tools/station_kit.gd")
const DIR := "res://chapters/marina/"

const HUB_R := 4.5        ## от центра узла до грани
const HUB_SIDES := 12
const HATCH := Rect2(-0.9, 0.0, 1.8, 2.3)

## Куда от узла уходят переходы: [грань узла, длина, перепад высоты].
const LINKS := {
	"bridge": [0, 5.0, 0.0],
	"bio": [3, 6.0, 0.0],
	"tech": [5, 6.0, -1.2],
	"micro": [8, 5.5, 0.8],
}

## Вывески над люками: номер отсека, название, что внутри, цвет плашки.
const SIGNS := {
	"hub": ["00", "ЦЕНТРАЛЬНЫЙ МОДУЛЬ", "УЗЕЛ · ПЕРЕХОДЫ ВО ВСЕ ОТСЕКИ", "white"],
	"bridge": ["01", "КОМАНДНАЯ РУБКА", "СВЯЗЬ С ЗЕМЛЁЙ", "accent_bridge"],
	"bio": ["02", "БИОЛАБОРАТОРИЯ", "БИОРЕАКТОР · КУЛЬТУРЫ", "accent_bio"],
	"micro": ["03", "МИКРОБИОЛОГИЯ", "ПРОБЫ · СЕПАРАТОР", "accent_micro"],
	"tech": ["04", "ТЕХМОДУЛЬ", "ПИТАНИЕ · ВЕНТИЛЯЦИЯ", "accent_tech"],
}
const DAIS := 0.04        ## высота помоста под терминалом связи

const COOL := Color(0.78, 0.9, 1.0)
const NEUTRAL := Color(1.0, 0.97, 0.92)
const GREENISH := Color(0.86, 1.0, 0.86)
const VIOLET := Color(0.8, 0.78, 1.0)
const AMBER := Color(1.0, 0.8, 0.55)
const ALARM := Color(1.0, 0.2, 0.1)

var k := Kit.new()


func _init() -> void:
	var recipes := {
		"hub": _hub, "command_bridge": _command_bridge, "bio_lab": _bio_lab,
		"micro_lab": _micro_lab, "tech_module": _tech_module,
		"passage_bridge": _passage_bridge, "passage_bio": _passage_bio,
		"passage_micro": _passage_micro, "passage_tech": _passage_tech,
		"exterior": _exterior, "level": _level,
	}
	var names := OS.get_cmdline_user_args()
	if names.is_empty():
		print("Укажите сцены после «--»: all или ", " ".join(recipes.keys()))
		quit(1)
		return
	if "all" in names:
		names = PackedStringArray(recipes.keys())
	_environment()
	for nm in names:
		recipes[nm].call()
	quit()


# =============================================================== материалы
func _environment() -> void:
	var path := DIR + "marina_environment.tres"
	if ResourceLoader.exists(path):
		return
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(DIR + "materials/space_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.85)
	env.ambient_light_energy = 0.32
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.ssil_enabled = true
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.8
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	ResourceSaver.save(env, path)


# =========================================================== общие детали
## Межмодульный люк: рама с цветом модуля, в который ведёт проход. Рама
## проходит сквозь стену и переборку перехода, поэтому видна с обеих сторон.
func _hatch(nm: String, d: float, accent: String, y := 0.0) -> void:
	var g := k.group(nm, k.at(0, d, y), "Geometry")
	var w := HATCH.end.x + 0.06
	var h := HATCH.end.y + 0.06
	var pts := [Vector3(-w, 0, 0), Vector3(-w, h - 0.3, 0), Vector3(-w + 0.3, h, 0),
		Vector3(w - 0.3, h, 0), Vector3(w, h - 0.3, 0), Vector3(w, 0, 0)]
	for i in pts.size() - 1:
		k.bar(g, "Frame", pts[i], pts[i + 1], 0.2, 0.62, "hull_dark", Vector3.BACK)
		k.bar(g, "Trim", pts[i], pts[i + 1], 0.09, 0.7, "accent_" + accent, Vector3.BACK)
	k.box(g, "Sill", Vector3(w * 2.0, 0.02, 0.7), Vector3(0, 0.002, 0), "accent_" + accent)


## Створка люка, откинутая к стене перехода: скруглённая плита с ребром по краю,
## иллюминатор, штурвал и шесть задвижек на тягах. Лицо — в проход.
func _hatch_leaf(d: float, x: float, accent: String) -> void:
	var g := k.group("HatchLeaf", k.at(x, d, 1.28, -90.0 if x > 0.0 else 90.0), "Geometry")
	var leaf := _chamfered(1.46, 1.62, 0.3)
	k.slab(g, "Seal", _chamfered(1.5, 1.66, 0.31), 0.035, Vector3(0, 0, 0.0), "rubber", 0.004)
	k.slab(g, "Leaf", leaf, 0.06, Vector3(0, 0, 0.03), "hull_mid", 0.012)
	k.slab(g, "Field", _chamfered(1.2, 1.36, 0.24), 0.02, Vector3(0, 0, 0.085), "accent_" + accent, 0.008)
	var rim := _chamfered(1.34, 1.5, 0.27)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		k.bar(g, "Rim", Vector3(a.x, a.y, 0.1), Vector3(b.x, b.y, 0.1), 0.1, 0.045, "metal", Vector3.BACK)
	# Иллюминатор.
	var eye := Vector3(0, 0.4, 0.1)
	k.cyl(g, "PortFrame", 0.21, 0.05, eye, "metal_dark", Vector3(90, 0, 0), 0.19, 32)
	k.ring(g, "PortRing", 0.165, 0.022, eye + Vector3(0, 0, 0.03), "metal", Vector3(90, 0, 0))
	k.cyl(g, "PortGlass", 0.15, 0.012, eye + Vector3(0, 0, 0.026), "screen_off", Vector3(90, 0, 0), -1.0, 32)
	for i in 8:
		var turn := Basis(Vector3.BACK, TAU * (i + 0.5) / 8)
		k.cyl(g, "PortBolt", 0.011, 0.016, eye + turn * Vector3(0.198, 0, 0.028), "metal", Vector3(90, 0, 0), -1.0, 8)
	# Привод: редуктор, тяги к задвижкам по краю, штурвал.
	var hub := Vector3(0, -0.14, 0.1)
	k.cyl(g, "Gear", 0.13, 0.05, hub + Vector3(0, 0, 0.02), "metal_dark", Vector3(90, 0, 0), 0.115, 32)
	for angle: float in [0.0, 38.0, 142.0, 180.0, 222.0, 318.0]:
		var dir := Vector3(cos(deg_to_rad(angle)), sin(deg_to_rad(angle)), 0)
		var reach := 0.3
		while Geometry2D.is_point_in_polygon(Vector2(hub.x + dir.x * reach, hub.y + dir.y * reach), rim):
			reach += 0.01
		k.pipe(g, "Rod", [hub + dir * 0.1 + Vector3(0, 0, 0.03), hub + dir * reach + Vector3(0, 0, 0.03)], 0.014, "metal")
		k.box(g, "Guide", Vector3(0.05, 0.075, 0.05), hub + dir * reach * 0.62 + Vector3(0, 0, 0.022), "metal_dark", Vector3(0, 0, angle))
		k.box(g, "Dog", Vector3(0.13, 0.085, 0.06), hub + dir * reach + Vector3(0, 0, 0.035), "metal_dark", Vector3(0, 0, angle))
	k.cyl(g, "Stem", 0.028, 0.12, hub + Vector3(0, 0, 0.09), "metal", Vector3(90, 0, 0), -1.0, 16)
	k.ring(g, "Wheel", 0.2, 0.019, hub + Vector3(0, 0, 0.15), "handrail", Vector3(90, 0, 0))
	for i in 3:
		k.pipe(g, "Spoke", [hub + Basis(Vector3.BACK, PI * i / 3) * Vector3(-0.195, 0, 0.15), hub + Basis(Vector3.BACK, PI * i / 3) * Vector3(0.195, 0, 0.15)], 0.011, "handrail")
	k.cyl(g, "WheelHub", 0.042, 0.045, hub + Vector3(0, 0, 0.152), "metal_dark", Vector3(90, 0, 0), -1.0, 20)
	# Петли со стороны проёма и табличка.
	for y in [-0.42, 0.42]:
		k.box(g, "HingeArm", Vector3(0.26, 0.11, 0.05), Vector3(-0.72, y, 0.075), "metal_dark")
		k.cyl(g, "HingePin", 0.034, 0.2, Vector3(-0.84, y, 0.06), "metal", Vector3.ZERO, -1.0, 16)
	k.box(g, "Plate", Vector3(0.5, 0.11, 0.012), Vector3(0, -0.52, 0.11), "metal_dark")
	k.text(g, "Name", "ЛЮК 01", Vector3(0, -0.52, 0.12), 0.05, Color(0.9, 0.96, 1.0))
	k.block(g, Vector3(1.5, 1.66, 0.14), Vector3(0, 0, 0.07))


func _chamfered(w: float, h: float, cut: float) -> PackedVector2Array:
	var x := w * 0.5
	var y := h * 0.5
	return PackedVector2Array([Vector2(-x + cut, -y), Vector2(x - cut, -y), Vector2(x, -y + cut), Vector2(x, y - cut),
		Vector2(x - cut, y), Vector2(-x + cut, y), Vector2(-x, y - cut), Vector2(-x, -y + cut)])


## Вывеска отсека из SIGNS: цветная плашка с номером, название и строка помельче.
## cap — высота букв названия, остальное считается от неё. Лицо в +Z.
func _sign(xf: Transform3D, place: String, cap := 0.1) -> void:
	var info: Array = SIGNS[place]
	var g := k.group("Sign", xf, "Geometry")
	var tile := cap * 2.7
	var gap := cap * 0.8
	var wide := maxf(k.text_width(info[1], cap), k.text_width(info[2], cap * 0.4, true))
	var w := tile + gap + wide + gap
	k.box(g, "Frame", Vector3(w + 0.05, tile + 0.05, 0.05), Vector3.ZERO, "metal_dark")
	k.box(g, "Face", Vector3(w, tile, 0.05), Vector3(0, 0, 0.006), "sign_face")
	k.box(g, "Tile", Vector3(tile, tile, 0.05), Vector3((tile - w) * 0.5, 0, 0.011), info[3])
	var ink := Color(0.05, 0.09, 0.14) if info[3] == "white" else Color(0.97, 0.99, 1.0)
	k.text(g, "Code", info[0], Vector3((tile - w) * 0.5, 0, 0.038), cap * 1.15, ink)
	var left := -w * 0.5 + tile + gap
	k.text(g, "Name", info[1], Vector3(left, cap * 0.42, 0.033), cap, Color(0.93, 0.97, 1.0), -1)
	k.text(g, "Note", info[2], Vector3(left, -cap * 0.72, 0.033), cap * 0.4, Color(0.55, 0.75, 0.9), -1, true)


func _handrail(parent: Node, a: Vector3, b: Vector3, out: Vector3, r := 0.018) -> void:
	k.pipe(parent, "Rail", [a, a + out, b + out, b], r, "handrail")


## Предмет из props/: отдельная сцена со своей коллизией. Начало — середина
## основания, лицо в +Z. Формы предметов собирает build_props.gd.
func _prop(nm: String, xf: Transform3D, file: String) -> void:
	var node: Node3D = (load(DIR + "props/%s.tscn" % file) as PackedScene).instantiate()
	node.transform = k.frame * xf
	k.add(k.root.get_node("Equipment"), node, nm)


func _bench(nm: String, xf: Transform3D, w: float, depth: float, accent: String) -> Node3D:
	var g := k.group(nm, xf)
	k.box(g, "Top", Vector3(w, 0.06, depth), Vector3(0, 0.92, 0), "white")
	k.box(g, "Edge", Vector3(w, 0.03, 0.03), Vector3(0, 0.88, depth * 0.5), "accent_" + accent)
	k.box(g, "Cabinet", Vector3(w - 0.12, 0.78, depth - 0.12), Vector3(0, 0.47, -0.04), "hull_mid")
	for i in maxi(1, roundi(w / 0.7)):
		var step := (w - 0.12) / maxi(1, roundi(w / 0.7))
		var at := Vector3(-w * 0.5 + 0.06 + step * (i + 0.5), 0.48, depth * 0.5 - 0.07)
		k.door(g, "Door", Vector2(step - 0.05, 0.66), at, "hull_light")
		_handrail(g, at + Vector3(-0.09, 0.2, 0), at + Vector3(0.09, 0.2, 0), Vector3(0, 0, 0.035), 0.009)
	k.block(g, Vector3(w, 0.95, depth), Vector3(0, 0.475, 0), true)
	return g


## Как Марина держится за терминал: корпус и обе кисти, всё относительно точки взаимодействия.
## back, up — сдвиг корпуса (дальше от ручки — прямее локти), lean — его наклон вокруг рук.
## Чем ниже ручка, тем больше наклон, иначе ноги уйдут в пол.
## left, right — точки на ручке, tilt — наклон кисти: отрицательный опускает пальцы.
func _grip(back: float, up: float, lean: float, left: Vector3, right: Vector3, tilt: float) -> Array[Transform3D]:
	var wrist := Basis(Vector3.RIGHT, deg_to_rad(tilt))
	return [_hold(back, up, lean), Transform3D(wrist, left), Transform3D(wrist, right)]


func _hold(back: float, up: float, lean: float) -> Transform3D:
	var hands := Vector3(0, 1.03, -0.63)      # руки в позе marina_body.gd
	var turn := Basis(Vector3.RIGHT, -deg_to_rad(lean))
	return Transform3D(turn, Vector3(0, up, back) + hands - turn * hands)


## Терминал с заданием: предмет, точка взаимодействия и маркер головоломки.
func _terminal(nm: String, xf: Transform3D, id: String, puzzle_marker: String, accent: String, file: String, grip: Array[Transform3D], look := Vector3.INF) -> void:
	_prop(nm, xf, file)
	var stand := Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.95))
	k.interact(id, xf * stand, 1.4, 1.75, "glow_" + accent, Vector3(0, 2.3, -0.95), grip, look)
	k.marker(puzzle_marker, (xf * stand).origin, xf * Vector3(0, 0, -0.1))


## Прозрачная ёмкость с жидкостью; без питания жидкость тускнеет.
func _tank(parent: Node, pos: Vector3, r: float, h: float, liquid: String, fill := 0.8) -> void:
	k.cyl(parent, "TankGlass", r, h, pos + Vector3(0, h * 0.5, 0), "glass_tank")
	k.cyl(parent, "TankBase", r * 1.08, h * 0.08, pos + Vector3(0, h * 0.03, 0), "metal")
	k.cyl(parent, "TankCap", r * 1.08, h * 0.08, pos + Vector3(0, h * 0.98, 0), "metal")
	k.cyl(parent, "LiquidIdle", r * 0.88, h * fill, pos + Vector3(0, h * fill * 0.5 + h * 0.06, 0), "liquid_idle")
	var lit := k.cyl(parent, "LiquidLit", r * 0.9, h * fill, pos + Vector3(0, h * fill * 0.5 + h * 0.06, 0), liquid)
	k.powered(lit)


## Свет перехода: плафоны под потолком и дежурные полосы у пола.
func _passage_light(length: float, top: Callable, half: float, color: Color) -> void:
	for side in [-1.0, 1.0]:
		k.strip("Normal", Vector3(0.42 * side, top.call(0.7) - 0.06, -0.7), Vector3(0.42 * side, top.call(length - 0.7) - 0.06, -(length - 0.7)), 0.1)
	var middle := length * 0.5
	k.lamp("Normal", "Lamp", Vector3(0, top.call(middle) - 0.45, -middle), color, 1.3, length * 0.95)
	for side in [-1.0, 1.0]:
		k.strip("Emergency", Vector3(half * side, top.call(0.6) - 2.45, -0.6), Vector3(half * side, top.call(length - 0.6) - 2.45, -(length - 0.6)), 0.05)
	k.lamp("Emergency", "Lamp", Vector3(0, top.call(middle) - 1.0, -middle), ALARM, 1.3, length * 0.95)


## Переборки на концах перехода: то, что видно из него вокруг проёмов.
func _bulkheads(section: PackedVector2Array, length: float, rise: float, material: String) -> void:
	k.polygon_with_hole("BulkheadNear", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.3)), section, HATCH, material)
	k.polygon_with_hole("BulkheadFar", Transform3D(Basis.IDENTITY, Vector3(0, rise, -length + 0.3)), section, HATCH, material)


func _guide(a: Vector3, b: Vector3, accent: String) -> void:
	var g := k.group("Guide", Transform3D.IDENTITY, "Geometry")
	var line := k.bar(g, "Line", a + Vector3(0, 0.004, 0), b + Vector3(0, 0.004, 0), 0.1, 0.012, "guide_" + accent)
	if accent != "tech":   # в аварии светится только дорога к электрощиту
		k.powered(line)


func _octagon(half: float, height: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-1.0, 0), Vector2(1.0, 0), Vector2(half, 0.55), Vector2(half, height - 0.65),
		Vector2(half - 0.55, height), Vector2(-half + 0.55, height), Vector2(-half, height - 0.65), Vector2(-half, 0.55)])


func _skin(floor_mat: String, low: String, high: String, section: PackedVector2Array) -> Callable:
	var highest := 0.0
	for p in section:
		highest = maxf(highest, p.y)
	return func(edge: int) -> String:
		var a := section[edge]
		var b := section[(edge + 1) % section.size()]
		if a.y < 0.01 and b.y < 0.01:
			return floor_mat
		return low if (a.y + b.y) * 0.5 < highest * 0.35 else high


# ====================================================== центральный модуль
func _facet(index: int) -> Transform3D:
	var angle := TAU * index / HUB_SIDES
	return Transform3D(Basis(Vector3.UP, -angle), Vector3(sin(angle), 0, -cos(angle)) * HUB_R)


func _hub() -> void:
	k.begin("Hub", "Центральный модуль")
	var half := HUB_R * tan(PI / HUB_SIDES)
	const WALL := 3.1
	const TOP := 4.9
	const TOP_R := 2.75
	var top_half := TOP_R * tan(PI / HUB_SIDES)
	var accents := {}
	for link: String in LINKS:
		accents[LINKS[link][0]] = link

	var plan := PackedVector2Array()
	for i in HUB_SIDES:
		var corner := _facet(i) * Vector3(half, 0, 0)
		plan.append(Vector2(corner.x, -corner.z))
	k.plate("Floor", plan, func(_x: float, _d: float) -> float: return 0.0, true, "floor", Vector2i(7, 7))

	for i in HUB_SIDES:
		k.frame = _facet(i)
		var wall := PackedVector3Array([Vector3(-half, 0, 0), Vector3(half, 0, 0), Vector3(half, WALL, 0), Vector3(-half, WALL, 0)])
		var slope := PackedVector3Array([Vector3(-half, WALL, 0), Vector3(half, WALL, 0), Vector3(top_half, TOP, HUB_R - TOP_R), Vector3(-top_half, TOP, HUB_R - TOP_R)])
		var inside := Vector3(0, 1.5, 2.0)
		if accents.has(i):
			var link: String = accents[i]
			k.wall_with_hole("Wall_%02d" % i, wall, inside, HATCH, "hull_light")
			_hatch("Hatch_" + link, 0.13, link)
			_sign(k.at(0, -0.12, 2.74), link, 0.115)
			k.marker("Passage_" + link, Vector3(0, 1.2, 0.8), Vector3(0, 1.2, -1.0))
			_guide(Vector3(0, 0, 2.9), Vector3(0, 0, 0.35), link)
			k.lamp("Normal", "Way_" + link, Vector3(0, 2.45, 0.55), (k.mat("glow_" + link) as StandardMaterial3D).emission, 0.55, 2.6)
		elif i in [10, 11]:
			k.wall_with_hole("Wall_%02d" % i, wall, inside, Rect2(-0.95, 0.85, 1.9, 1.75), "hull_light", true)
		elif i == 6:
			k.wall_with_hole("Wall_%02d" % i, wall, inside, Rect2(-1.05, 0.0, 2.1, 2.35), "hull_light")
			_hub_corner()
		else:
			k.quad("Wall_%02d" % i, wall, inside, "hull_light", Vector2i(2, 3))
		k.quad("Slope_%02d" % i, slope, inside, "hull_mid", Vector2i(1, 2))
		var rib := k.group("Rib_%02d" % i, Transform3D.IDENTITY, "Geometry")
		k.bar(rib, "Post", Vector3(half, 0, 0), Vector3(half, WALL, 0), 0.16, 0.2, "metal", Vector3.BACK)
		k.bar(rib, "Ring", Vector3(-half, WALL, 0.02), Vector3(half, WALL, 0.02), 0.14, 0.18, "metal", Vector3.BACK)
		k.bar(rib, "Arc", Vector3(half, WALL, 0), Vector3(top_half, TOP, HUB_R - TOP_R), 0.12, 0.16, "metal", Vector3.BACK)
		if i % 2 == 0:
			k.strip("Normal", Vector3(-half * 0.55, WALL + 0.35, 0.42), Vector3(half * 0.55, WALL + 0.35, 0.42), 0.12)
		k.strip("Emergency", Vector3(-half * 0.8, 0.07, 0.05), Vector3(half * 0.8, 0.07, 0.05), 0.05)
		# Купол: кольцо и наклонные стёкла.
		k.frame = _facet(i) * Transform3D(Basis.IDENTITY, Vector3(0, TOP, HUB_R - TOP_R))
		var crown := 1.15
		var crown_half := crown * tan(PI / HUB_SIDES)
		k.glazing("Dome_%02d" % i, PackedVector3Array([Vector3(-top_half, 0, 0), Vector3(top_half, 0, 0),
			Vector3(crown_half, 0.85, TOP_R - crown), Vector3(-crown_half, 0.85, TOP_R - crown)]), Vector3(0, -1, TOP_R))
	k.frame = Transform3D.IDENTITY
	var crown_plan := PackedVector2Array()
	for i in HUB_SIDES:
		var dir := _facet(i).basis * Vector3(1.15 * tan(PI / HUB_SIDES), 0, -1.15)
		crown_plan.append(Vector2(dir.x, -dir.z))
	k.plate("DomeCap", crown_plan, func(_x: float, _d: float) -> float: return TOP + 0.85, false, "hull_mid", Vector2i(2, 2))

	# Стол с макетом станции: ориентир в центре и план вместо мини-карты.
	_prop("StationMap", Transform3D.IDENTITY, "station_map")
	for rack: Array in [[1, "RackA", "cargo_rack"], [2, "RackB", "instrument_rack"], [7, "RackC", "cargo_rack"], [9, "RackD", "instrument_rack"]]:
		k.frame = _facet(rack[0])
		_prop(rack[1], k.at(0, -0.3), rack[2])
	k.frame = _facet(4)
	_prop("Lockers", k.at(0, -0.28), "crew_lockers")
	k.frame = Transform3D.IDENTITY

	k.lamp("Normal", "Main", Vector3(0, 4.2, 0), NEUTRAL, 3.0, 9.5, true)
	k.lamp("Emergency", "Main", Vector3(0, 3.6, 0), ALARM, 2.4, 9.0, true)
	# Во время аварии ярче всего подсвечен проход к электрощиту.
	k.frame = _facet(LINKS["tech"][0])
	k.lamp("Emergency", "WayToTech", Vector3(0, 2.2, 0.9), AMBER, 2.4, 4.0)
	k.frame = Transform3D.IDENTITY
	k.zone(Vector3(0, 1.5, 0), Vector3(7.4, 3.0, 7.4))
	k.marker("Cam_Hub", Vector3(2.6, 3.4, 2.9), Vector3(-0.6, 1.0, -2.0))
	k.marker("Cam_PowerFailure", Vector3(-2.9, 2.6, -2.2), Vector3(1.8, 1.0, 3.4))
	k.marker("POI_Observation", _facet(10) * Vector3(0, 0, 1.2), _facet(10) * Vector3(0, 1.0, -2.0))
	k.save("modules/hub.tscn")


## Ниша-«личный уголок»: иллюминатор, сиденье, бортовой стол.
func _hub_corner() -> void:
	var section := PackedVector2Array([Vector2(-1.05, 0), Vector2(1.05, 0), Vector2(1.15, 0.5), Vector2(1.15, 1.95), Vector2(0.75, 2.4),
		Vector2(-0.75, 2.4), Vector2(-1.15, 1.95), Vector2(-1.15, 0.5)])
	k.tube("Corner", section, [[0.0, 0.0], [1.7, 0.0]], _skin("floor", "hull_warm", "hull_warm", section), {}, {}, [true, false])
	var end := Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.7))
	k.polygon_with_hole("CornerEnd", end, section, Rect2(-0.75, 0.85, 1.5, 1.1), "hull_warm", true)
	var seat := k.group("CornerSeat", k.at(0, 1.4))
	k.box(seat, "Seat", Vector3(1.9, 0.45, 0.5), Vector3(0, 0.22, 0), "hull_mid")
	k.box(seat, "Cushion", Vector3(1.8, 0.1, 0.48), Vector3(0, 0.5, 0), "fabric")
	k.block(seat, Vector3(1.9, 0.55, 0.5), Vector3(0, 0.27, 0), true)
	var shelf := k.group("CornerShelf", k.at(-0.95, 0.7))
	k.box(shelf, "Shelf", Vector3(0.28, 0.04, 0.8), Vector3(0, 1.2, 0), "white")
	k.box(shelf, "Photo", Vector3(0.02, 0.2, 0.26), Vector3(0.02, 1.34, 0.15), "photo")
	k.ball(shelf, "Keepsake", 0.08, Vector3(0, 1.3, -0.2), "accent_tech", 1.2, 12)
	k.strip("Normal", Vector3(-0.5, 2.36, -1.45), Vector3(0.5, 2.36, -1.45), 0.1)
	k.lamp("Normal", "Corner", Vector3(0, 2.0, -0.8), AMBER, 0.8, 3.0)
	k.marker("POI_PersonalCorner", Vector3(0, 0, 0.6), Vector3(0, 1.2, -1.7))


# ======================================================== командная рубка
func _command_bridge() -> void:
	k.begin("CommandBridge", "Командная рубка")
	var plan := PackedVector2Array([Vector2(-2.0, 0), Vector2(2.0, 0), Vector2(5.2, 3.4), Vector2(5.2, 6.0),
		Vector2(3.2, 8.8), Vector2(-3.2, 8.8), Vector2(-5.2, 6.0), Vector2(-5.2, 3.4)])
	# Потолок поднимается к окну и раскрывает вид.
	var ceiling := func(_x: float, d: float) -> float: return 2.9 + 0.14 * d
	k.plate("Floor", plan, func(_x: float, _d: float) -> float: return 0.0, true, "floor", Vector2i(8, 7))
	k.plate("Ceiling", plan, ceiling, false, "hull_mid", Vector2i(6, 5))
	var inside := Vector3(0, 1.5, -4.5)
	for i in plan.size():
		# Обход по часовой стрелке сверху: изнутри «слева направо» — от следующей точки к текущей.
		var a := plan[(i + 1) % plan.size()]
		var b := plan[i]
		var pts := PackedVector3Array([Vector3(a.x, 0, -a.y), Vector3(b.x, 0, -b.y),
			Vector3(b.x, ceiling.call(b.x, b.y), -b.y), Vector3(a.x, ceiling.call(a.x, a.y), -a.y)])
		var width := a.distance_to(b)
		match i:
			0:
				k.wall_with_hole("WallEntry", pts, inside, HATCH, "hull_light", false, Vector2i(1, 3))
			3, 4, 5:
				var low := minf(pts[2].y, pts[3].y)
				k.wall_with_hole(["", "", "", "WindowRight", "WindowCenter", "WindowLeft"][i], pts, inside,
						Rect2(-width * 0.5 + 0.15, 0.7, width - 0.3, low - 1.0), "hull_mid", true)
			_:
				k.quad("Wall_%d" % i, pts, inside, "hull_light", Vector2i(roundi(width / 1.2), 3))
		var rib := k.group("Rib_%d" % i, Transform3D.IDENTITY, "Geometry")
		k.bar(rib, "Post", pts[1], pts[2], 0.2, 0.2, "metal", Vector3.RIGHT)
		k.bar(rib, "Top", pts[3], pts[2], 0.16, 0.16, "metal")
		if i in [1, 2, 6, 7]:
			k.bar(rib, "Accent", pts[0].lerp(pts[3], 0.36), pts[1].lerp(pts[2], 0.36), 0.06, 0.1, "accent_bridge")
	for x in [-3.2, 0.0, 3.2]:
		var beam := k.group("Beam", Transform3D.IDENTITY, "Geometry")
		k.bar(beam, "Beam", Vector3(x * 0.55, ceiling.call(0, 0.3) - 0.05, -0.3), Vector3(x, ceiling.call(0, 8.7) - 0.05, -8.7), 0.16, 0.18, "metal")
	_hatch("Hatch", -0.13, "bridge")
	_sign(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.66, -0.14)), "hub")

	_comms_terminal()
	for side in [-1.0, 1.0]:
		_prop("PilotDesk", k.at(3.55 * side, 7.15, 0.0, -35.0 * side), "pilot_console")
	# Вспомогательные мониторы и стойки вдоль стен.
	for i in 2:
		_prop("RackRight%d" % i, k.at(4.85, 4.05 + 1.3 * i, 0, -90), "instrument_rack")
	_prop("RackLeft", k.at(-4.85, 5.35, 0, 90), "instrument_rack")
	var diag := 180.0 - rad_to_deg(atan2(3.4, 3.2))   # спиной к косым стенам у входа
	_prop("SideDesk", k.at(3.3, 2.05, 0, -diag), "monitor_desk")
	_prop("SpaceSuit", k.at(-3.35, 1.95, 0, diag), "spacesuit_booth")

	for x in [-1.5, 1.5]:
		k.strip("Normal", Vector3(x * 0.8, ceiling.call(0, 1.0) - 0.08, -1.0), Vector3(x, ceiling.call(0, 4.6) - 0.08, -4.6), 0.14)
	k.lamp("Normal", "Main", Vector3(0, 2.75, -3.2), COOL, 1.75, 8.5, true).light_specular = 0.025
	k.lamp("Normal", "Console", Vector3(0, 1.9, -6.2), Color(0.45, 0.85, 1.0), 1.1, 5.25)
	k.lamp("Normal", "Right", Vector3(2.75, 2.25, -2.95), COOL, 0.9, 5.25).light_specular = 0.12
	k.lamp("Normal", "Left", Vector3(-2.75, 2.25, -2.95), COOL, 0.9, 5.25).light_specular = 0.12
	for side in [-1.0, 1.0]:
		k.strip("Emergency", Vector3(1.95 * side, 0.1, -0.3), Vector3(4.95 * side, 0.1, -3.4), 0.06)
	k.lamp("Emergency", "Main", Vector3(0, 2.8, -3.0), ALARM, 1.9, 8.0)
	k.lamp("Emergency", "Console", Vector3(0, 1.8, -6.1), Color(0.45, 0.85, 1.0), 0.6, 3.0)
	k.zone(Vector3(0, 1.5, -4.8), Vector3(9.0, 3.0, 7.6))
	k.marker("PuzzleFinal", Vector3(0, 0, -5.6), Vector3(0, 1.4, -8.8))
	k.marker("Cam_Intro", Vector3(-1.5, 2.5, -1.3), Vector3(0.7, 1.4, -8.0))
	k.marker("Cam_Comms", Vector3(0.75, 1.75, -4.4), Vector3(-0.2, 1.65, -8.0))
	k.marker("Cam_FinalSpeech", Vector3(-1.5, 1.6, -8.2), Vector3(0.1, 1.5, -5.4))
	k.marker("POI_Window", Vector3(-1.9, 0, -7.4), Vector3(-3.0, 1.5, -12.0))
	k.marker("POI_SpaceSuit", Vector3(-2.6, 0, -2.6), Vector3(-3.35, 1.2, -1.95))
	k.save("modules/command_bridge.tscn")


## Терминал связи: полукруглый пульт, над ним кольцо многослойного сигнала.
func _comms_terminal() -> void:
	var dais := k.group("CommsDais", k.at(0, 6.75), "Geometry")
	k.cyl(dais, "Dais", 1.8, DAIS, Vector3(0, DAIS * 0.5, 0.5), "hull_dark", Vector3.ZERO, 1.78, 96)
	for r: float in [0.62, 1.2]:
		k.halo(dais, "Groove", r, r + 0.012, 0.003, Vector3(0, DAIS, 0.5), "metal")
	k.halo(dais, "DaisRing", 1.68, 1.73, 0.006, Vector3(0, DAIS, 0.5), "glow_bridge")
	_prop("CommsTerminal", k.at(0, 6.75, DAIS), "comms_terminal")
	k.interact("comms", k.at(0, 5.75), 1.5, 1.55, "glow_bridge", Vector3(0, 3.05, -1.55),
			_grip(0.17, DAIS - 0.07, 17.0, Vector3(-0.16, DAIS + 0.711, -0.585), Vector3(0.16, DAIS + 0.711, -0.585), -35.0))
	k.marker("PuzzleSignal", Vector3(0, 0, -5.75), Vector3(0, 1.4, -7.3))


# ============================================== биологическая лаборатория
func _bio_lab() -> void:
	k.begin("BioLab", "Биологическая лаборатория")
	const LENGTH := 10.5
	# Светлый сводчатый зал, похожий на оранжерею.
	var section := PackedVector2Array([Vector2(-3.8, 0), Vector2(3.8, 0), Vector2(3.8, 2.2), Vector2(2.9, 3.4), Vector2(1.2, 4.0),
		Vector2(-1.2, 4.0), Vector2(-2.9, 3.4), Vector2(-3.8, 2.2)])
	k.tube("Hall", section, [[0.0, 0.0], [3.5, 0.0], [7.0, 0.0], [LENGTH, 0.0]], _skin("floor", "hull_warm", "hull_light", section))
	k.polygon_with_hole("Entry", Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), section, HATCH, "hull_warm", false, Vector2i(2, 3))
	k.polygon_with_hole("Far", Transform3D(Basis.IDENTITY, Vector3(0, 0, -LENGTH)), section, Rect2(-2.0, 1.0, 4.0, 1.9), "hull_warm", true, Vector2i(2, 3))
	_hatch("Hatch", -0.13, "bio")
	_sign(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.66, -0.14)), "hub")
	_guide(Vector3(0, 0, -0.35), Vector3(0.9, 0, -5.4), "bio")

	_prop("Bioreactor", k.at(-1.15, 5.2), "bioreactor")
	_terminal("BiologyTerminal", k.at(1.55, 7.0, 0, -16), "biology", "PuzzleBiology", "bio", "lab_terminal_bio", _grip(0.3, 0.12, 9.0, Vector3(-0.16, 0.902, -0.456), Vector3(0.16, 0.902, -0.456), -35.0), Vector3(0, 1.66, -1.04))

	_prop("SampleStorage", k.at(-3.42, 2.3, 0, 90), "sample_storage")
	for i in 3:
		_prop("Incubator%d" % i, k.at(3.4, 1.5 + 1.25 * i, 0, -90), "incubator")

	var bench := _bench("Workbench", k.at(3.4, 8.7, 0, -90), 2.6, 0.65, "bio")
	k.cyl(bench, "MicroscopeBase", 0.13, 0.04, Vector3(-0.7, 0.97, 0), "rubber")
	k.box(bench, "MicroscopeArm", Vector3(0.07, 0.34, 0.1), Vector3(-0.7, 1.14, -0.08), "metal")
	k.cyl(bench, "MicroscopeTube", 0.045, 0.3, Vector3(-0.7, 1.28, 0.02), "metal", Vector3(25, 0, 0))
	for i in 5:
		k.cyl(bench, "Dish", 0.08, 0.02, Vector3(-0.1 + 0.2 * i, 0.96, 0.08 * (i % 2)), "glass_tank")
	k.screen(bench, "Monitor", Vector2(0.7, 0.42), Vector3(0.5, 1.4, -0.2), Vector3(-6, 0, 0), "screen_bio")

	var glove := k.group("GloveBox", k.at(-3.35, 8.2, 0, 90))
	k.box(glove, "Base", Vector3(2.0, 0.9, 0.7), Vector3(0, 0.45, 0), "hull_mid")
	for i in 3:
		k.door(glove, "Door", Vector2(0.6, 0.72), Vector3(-0.645 + 0.645 * i, 0.46, 0.365), "hull_light", [0, 3, 0][i])
	k.box(glove, "Chamber", Vector3(1.9, 0.8, 0.65), Vector3(0, 1.3, 0), "glass_tank")
	k.box(glove, "Roof", Vector3(2.0, 0.12, 0.7), Vector3(0, 1.76, 0), "white")
	k.box(glove, "Back", Vector3(1.9, 0.8, 0.03), Vector3(0, 1.3, -0.335), "hull_mid")
	k.box(glove, "Floor", Vector3(1.94, 0.03, 0.66), Vector3(0, 0.912, 0), "metal")
	for x in [-0.96, 0.0, 0.96]:
		for z in ([0.33] if x == 0.0 else [-0.33, 0.33]):
			k.box(glove, "Pillar", Vector3(0.05, 0.8, 0.045), Vector3(x, 1.3, z), "metal")
	k.box(glove, "RoofLine", Vector3(2.0, 0.025, 0.02), Vector3(0, 1.71, 0.352), "accent_bio")
	for side in [-1.0, 1.0]:
		for x in [0.26, 0.68]:
			k.ring(glove, "Port", 0.12, 0.028, Vector3(x * side, 1.22, 0.335), "metal", Vector3(90, 0, 0))
			k.cyl(glove, "Cuff", 0.11, 0.05, Vector3(x * side, 1.22, 0.325), "rubber", Vector3(90, 0, 0))
		_tank(glove, Vector3(0.45 * side, 0.92, -0.05), 0.1, 0.32, "liquid_cyan", 0.5)
	k.block(glove, Vector3(2.0, 1.85, 0.75), Vector3(0, 0.92, 0))

	var garden := k.group("Planter", k.at(0, 10.05))
	k.box(garden, "Tray", Vector3(4.2, 0.6, 0.6), Vector3(0, 0.3, 0), "white")
	for i in 6:
		k.door(garden, "Front", Vector2(0.66, 0.46), Vector3(-1.725 + 0.69 * i, 0.3, 0.315), "hull_light", 3 if i % 3 == 1 else 0)
	k.box(garden, "Edge", Vector3(4.2, 0.025, 0.02), Vector3(0, 0.575, 0.305), "accent_bio")
	k.box(garden, "Soil", Vector3(4.0, 0.06, 0.45), Vector3(0, 0.6, 0), "soil")
	for i in 15:      # грядки по пять кустов: салат, базилик, лук
		var spot := Vector3(-1.86 + 0.265 * i, 0.625, 0.09 if i % 2 else -0.09)
		k.plant(garden, "Plant", i / 5, i % 3, spot, k.rng.randf_range(0, 360))
	k.block(garden, Vector3(4.2, 0.9, 0.6), Vector3(0, 0.45, 0), true)

	for side in [-1.0, 1.0]:
		k.strip("Normal", Vector3(2.0 * side, 3.62, -0.8), Vector3(2.0 * side, 3.62, -(LENGTH - 0.8)), 0.2)
		k.strip("Emergency", Vector3(3.74 * side, 0.1, -0.5), Vector3(3.74 * side, 0.1, -(LENGTH - 0.5)), 0.05)
	k.lamp("Normal", "Front", Vector3(0.6, 3.3, -2.6), GREENISH, 1.9, 7.0, true)
	k.lamp("Normal", "Back", Vector3(0.6, 3.3, -7.8), GREENISH, 1.7, 6.5)
	k.lamp("Normal", "Reactor", Vector3(0.2, 1.7, -4.4), Color(0.4, 1.0, 0.45), 1.0, 3.5)
	k.lamp("Emergency", "Main", Vector3(0.6, 3.2, -4.6), ALARM, 2.2, 9.0, true)
	k.zone(Vector3(0, 1.5, -LENGTH * 0.5), Vector3(7.0, 3.0, LENGTH - 1.2))
	k.marker("Cam_Biology", Vector3(2.9, 2.0, -5.1), Vector3(0.9, 1.3, -7.4))
	k.marker("Cam_BioEntrance", Vector3(2.9, 2.9, -0.7), Vector3(-0.8, 1.2, -6.0))
	k.marker("POI_Greenhouse", Vector3(0, 0, -9.2), Vector3(0, 1.4, -12.0))
	k.marker("POI_Samples", Vector3(-2.5, 0, -2.3), Vector3(-3.5, 1.2, -2.3))
	k.save("modules/bio_lab.tscn")


# ========================================== микробиологическая лаборатория
func _micro_lab() -> void:
	k.begin("MicroLab", "Микробиологическая лаборатория")
	# Вытянутый тоннель поперёк входа: x от −4 до 7, вглубь 6 м.
	var section := PackedVector2Array([Vector2(-2.1, 0), Vector2(2.1, 0), Vector2(3.0, 0.9), Vector2(3.0, 2.5), Vector2(2.1, 3.4),
		Vector2(-2.1, 3.4), Vector2(-3.0, 2.5), Vector2(-3.0, 0.9)])
	var tunnel := Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-4, 0, -3))
	k.frame = tunnel
	k.tube("Tunnel", section, [[0.0, 0.0], [2.8, 0.0], [5.2, 0.0], [8.1, 0.0], [11.0, 0.0]], _skin("floor", "hull_violet", "hull_violet", section),
			{"1:1": true, "1:2": true})
	k.polygon_with_hole("Near", Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), section, Rect2(-0.6, 1.2, 1.2, 1.0), "hull_violet", true, Vector2i(2, 3))
	k.polygon_with_hole("Far", Transform3D(Basis.IDENTITY, Vector3(0, 0, -11)), section, Rect2(-1.3, 1.1, 2.6, 1.4), "hull_violet", true, Vector2i(2, 3))
	k.frame = Transform3D.IDENTITY
	var inside := Vector3(0, 1.5, -3)
	# Тамбур у входа: пол и щёки там, где труба вырезана.
	k.quad("EntryFloor", PackedVector3Array([Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), Vector3(1.2, 0, -0.9), Vector3(-1.2, 0, -0.9)]), inside, "floor", Vector2i(2, 1))
	for side in [-1.0, 1.0]:
		k.quad("EntryCheek", PackedVector3Array([Vector3(1.194 * side, 0, 0), Vector3(1.194 * side, 0, -0.9), Vector3(1.194 * side, 0.9, 0)]), Vector3(0, 0.3, -0.3), "hull_mid")
	k.wall_with_hole("Entry", PackedVector3Array([Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(-1.2, 2.5, 0), Vector3(1.2, 2.5, 0)]), inside, HATCH, "hull_violet")
	_hatch("Hatch", -0.13, "micro")
	_sign(Transform3D(Basis(Vector3.UP, PI).rotated(Vector3.RIGHT, 0.5), Vector3(0, 2.78, -0.42)), "hub")
	_guide(Vector3(0, 0, -0.35), Vector3(1.5, 0, -2.3), "micro")

	_prop("Separator", k.at(0.4, 5.2), "separator")
	_terminal("MicrobiologyTerminal", k.at(2.35, 3.75, 0, -34), "microbiology", "PuzzleMicrobiology", "micro", "lab_terminal_micro", _grip(0.28, 0.08, 9.0, Vector3(-0.16, 0.865, -0.48), Vector3(0.16, 0.865, -0.48), -35.0))

	# Дальний конец: центрифуги и фильтрация. Ближний: холодильник проб.
	var spin := _bench("CentrifugeBench", k.at(4.9, 0.95, 0, 180), 3.0, 0.65, "micro")
	for i in 3:
		var at := Vector3(-0.95 + 0.95 * i, 0, 0)
		k.cyl(spin, "Centrifuge", 0.3, 0.34, at + Vector3(0, 1.12, 0), "white", Vector3.ZERO, 0.26)
		k.cyl(spin, "Foot", 0.315, 0.05, at + Vector3(0, 0.975, 0), "metal_dark")
		k.cyl(spin, "Band", 0.288, 0.035, at + Vector3(0, 1.16, 0), "accent_micro")
		k.cyl(spin, "Cover", 0.18, 0.02, at + Vector3(0, 1.295, 0), "rubber")
		k.cyl(spin, "Knob", 0.04, 0.05, at + Vector3(0, 1.32, 0), "metal")
		k.powered(k.ring(spin, "Lid", 0.2, 0.02, Vector3(-0.95 + 0.95 * i, 1.3, 0), "glow_micro"))
	_prop("FilterTank", k.at(6.25, 4.35, 0, -60), "filter_tank")
	_prop("SampleFreezer", k.at(-3.5, 4.15, 0, 90), "sample_freezer")
	_prop("AnalyserRack", k.at(-2.4, 0.95, 0, 180), "instrument_rack")
	var swab := k.group("SwabStation", k.at(-3.93, 1.75, 0, 90))
	k.box(swab, "Board", Vector3(0.9, 0.7, 0.05), Vector3(0, 1.55, 0), "white")
	k.box(swab, "Tray", Vector3(0.84, 0.05, 0.12), Vector3(0, 1.31, 0.08), "metal")
	k.box(swab, "Clip", Vector3(0.84, 0.03, 0.09), Vector3(0, 1.66, 0.065), "metal_dark")
	for i in 5:
		var x := -0.32 + 0.16 * i
		k.cyl(swab, "Swab", 0.03, 0.4, Vector3(x, 1.53, 0.08), "accent_micro", Vector3.ZERO, -1.0, 16)
		k.cyl(swab, "Cap", 0.036, 0.07, Vector3(x, 1.76, 0.08), "white", Vector3.ZERO, -1.0, 16)

	for x in [-2.6, 2.0, 4.8]:
		k.strip("Normal", Vector3(x - 0.9, 3.33, -3.0), Vector3(x + 0.9, 3.33, -3.0), 0.18)
	k.lamp("Normal", "Entry", Vector3(-0.6, 3.0, -2.5), VIOLET, 1.5, 6.0, true)
	k.lamp("Normal", "Bench", Vector3(4.6, 2.9, -2.8), VIOLET, 1.3, 5.0)
	k.lamp("Normal", "Separator", Vector3(0.2, 1.7, -4.2), Color(0.7, 0.45, 1.0), 1.5, 4.2)
	for x: Array in [[-3.8, -1.4], [1.4, 6.8]]:
		k.strip("Emergency", Vector3(x[0], 0.5, -0.5), Vector3(x[1], 0.5, -0.5), 0.05)
	k.strip("Emergency", Vector3(-3.8, 0.5, -5.5), Vector3(-2.6, 0.5, -5.5), 0.05)
	k.lamp("Emergency", "Main", Vector3(0.8, 2.9, -2.6), ALARM, 2.2, 8.5, true)
	k.zone(Vector3(1.5, 1.5, -3.2), Vector3(10.4, 3.0, 4.6))
	k.marker("Cam_Microbiology", Vector3(3.2, 1.9, -1.5), Vector3(1.9, 1.4, -4.4))
	k.marker("Cam_MicroEntrance", Vector3(-1.7, 2.7, -1.0), Vector3(1.6, 1.2, -4.6))
	k.marker("POI_Swabs", Vector3(-3.0, 0, -1.9), Vector3(-3.9, 1.5, -1.75))
	k.marker("POI_FarWindow", Vector3(5.4, 0, -2.8), Vector3(8.0, 1.6, -3.0))
	k.save("modules/micro_lab.tscn")


# ====================================================== технический модуль
func _tech_module() -> void:
	k.begin("TechModule", "Технический модуль")
	const AISLE := 4.6
	# Узкий проход между шкафами, за ним зал вокруг силовой колонны.
	var section := PackedVector2Array([Vector2(-1.3, 0), Vector2(1.3, 0), Vector2(1.3, 2.3), Vector2(1.0, 2.6), Vector2(-1.0, 2.6), Vector2(-1.3, 2.3)])
	k.tube("Aisle", section, [[0.0, 0.0], [1.9, 0.0], [3.3, 0.0], [AISLE, 0.0]], _skin("floor", "hull_industrial", "hull_industrial", section), {"1:1": true}, {}, [false, true])
	k.polygon_with_hole("Entry", Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), section, HATCH, "hull_industrial")
	_hatch("Hatch", -0.13, "tech")
	_sign(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.46, -0.22)), "hub", 0.082)
	_tech_niche()

	var plan := PackedVector2Array([Vector2(-1.6, AISLE), Vector2(1.6, AISLE), Vector2(3.2, 6.6), Vector2(3.2, 8.8), Vector2(1.6, 10.6),
		Vector2(-1.6, 10.6), Vector2(-3.2, 8.8), Vector2(-3.2, 6.6)])
	const HEIGHT := 3.3
	k.plate("CoreFloor", plan, func(_x: float, _d: float) -> float: return 0.0, true, "floor", Vector2i(6, 6))
	k.plate("CoreCeiling", plan, func(_x: float, _d: float) -> float: return HEIGHT, false, "hull_dark", Vector2i(5, 5))
	var inside := Vector3(0, 1.5, -7.6)
	for i in plan.size():
		var a := plan[(i + 1) % plan.size()]
		var b := plan[i]
		var pts := PackedVector3Array([Vector3(a.x, 0, -a.y), Vector3(b.x, 0, -b.y), Vector3(b.x, HEIGHT, -b.y), Vector3(a.x, HEIGHT, -a.y)])
		if i == 0:
			k.wall_with_hole("CoreEntry", pts, inside, Rect2(-1.15, 0, 2.3, 2.4), "hull_industrial")
		else:
			k.quad("CoreWall_%d" % i, pts, inside, "hull_industrial", Vector2i(roundi(a.distance_to(b) / 1.1), 3))
		var rib := k.group("CoreRib_%d" % i, Transform3D.IDENTITY, "Geometry")
		k.bar(rib, "Post", pts[1], pts[2], 0.18, 0.18, "metal", Vector3.RIGHT)

	# Шкафы вдоль прохода.
	for i in 3:
		_cabinet("CabinetLeft%d" % i, k.at(-1.1, 0.95 + 1.25 * i, 0, 90), 1.15, 2.05, 0.36)
	_cabinet("CabinetRight", k.at(1.1, 1.1, 0, -90), 1.2, 2.05, 0.36)
	_cabinet("CabinetRightFar", k.at(1.1, 3.95, 0, -90), 1.0, 2.05, 0.36)

	# Зал открыт от входа до дальней стены: щит прямо напротив, остальное — вдоль стен.
	_terminal("ElectricityTerminal", k.at(0, 10.12), "electricity", "PuzzleElectricity", "tech", "electrical_panel", _grip(0.2, 0.08, 3.0, Vector3(-0.28, 1.162, -0.671), Vector3(0.22, 1.162, -0.671), -10.0))
	_transformer(k.at(-2.3, 7.7))
	_ventilation(k.at(2.93, 7.7, 0, -90))
	for side in [-1.0, 1.0]:
		_battery_rack("BatteryRack", k.at(2.19 * side, 9.51, 0, -48.4 * side))   # спиной к косым стенам зала
		_cabinet("CabinetCore", k.at(2.2 * side, 5.76, 0, -128.7 * side), 1.7, 2.2, 0.4)

	# Кабели: от трансформатора и вентиляции к щиту под крышками в полу, к батареям — по потолку.
	var floor_cables := k.group("FloorCables", Transform3D.IDENTITY)
	for side in [-1.0, 1.0]:
		var run := [Vector3((-1.72 if side < 0.0 else 2.6) * 1.0, 0.012, -8.1), Vector3(1.35 * side, 0.012, -9.25), Vector3(0.5 * side, 0.012, -9.62)]
		for i in 2:
			k.bar(floor_cables, "Cover", run[i], run[i + 1], 0.2, 0.024, "metal_dark")
			k.bar(floor_cables, "CoverLine", run[i], run[i + 1], 0.03, 0.03, "accent_tech")
		for i in 3:
			k.pipe(floor_cables, "CeilingCable", [Vector3((1.75 + 0.07 * i) * side, 2.2, -9.75 - 0.05 * i), Vector3((1.5 + 0.07 * i) * side, 3.16, -9.95 - 0.04 * i),
				Vector3((0.28 + 0.07 * i) * side, 3.18, -10.3 - 0.05 * i)], 0.028, ["cable", "copper", "cable"][i])
	# Разметка рабочего места у щита.
	var mark := k.group("FloorMark", k.at(0, 9.0), "Geometry")
	for side in [-1.0, 1.0]:
		k.bar(mark, "Line", Vector3(1.0 * side, 0.006, -0.45), Vector3(1.0 * side, 0.006, 0.55), 0.06, 0.012, "handrail")
	k.bar(mark, "Line", Vector3(-1.0, 0.006, 0.55), Vector3(1.0, 0.006, 0.55), 0.06, 0.012, "handrail")
	# Трубы прохода лежат в верхних углах: не режут вывеску, притолоку и кадр.
	for side in [-1.0, 1.0]:
		var run := k.group("Duct", Transform3D.IDENTITY)
		for i in 2:
			k.pipe(run, "Duct", [Vector3((0.94 + 0.12 * i) * side, 2.53 - 0.09 * i, -0.02), Vector3((0.94 + 0.12 * i) * side, 2.53 - 0.09 * i, -AISLE - 0.02)], 0.035, ["metal", "copper"][i])
	_guide(Vector3(0, 0, -0.35), Vector3(0, 0, -8.35), "tech")

	k.strip("Normal", Vector3(0, 2.55, -0.6), Vector3(0, 2.55, -4.0), 0.1)
	for side in [-1.0, 1.0]:
		k.strip("Normal", Vector3(1.25 * side, 3.25, -6.2), Vector3(1.25 * side, 3.25, -9.2), 0.14)
	k.lamp("Normal", "Aisle", Vector3(0, 2.2, -2.2), AMBER, 1.1, 4.5)
	k.lamp("Normal", "Core", Vector3(0, 2.9, -7.3), Color(1.0, 0.9, 0.76), 2.8, 7.5, true)
	k.lamp("Normal", "Panel", Vector3(0, 2.3, -8.9), Color(1.0, 0.92, 0.8), 0.9, 3.2).light_specular = 0.0   # не слепит на вывеске щита
	k.lamp("Normal", "Coils", Vector3(-1.5, 1.6, -7.7), Color(1.0, 0.62, 0.3), 0.9, 2.6)
	# Аварийный свет здесь самый заметный: маячки, красный зал, рабочий терминал.
	for side in [-1.0, 1.0]:
		k.strip("Emergency", Vector3(1.24 * side, 2.2, -0.3), Vector3(1.24 * side, 2.2, -4.4), 0.06)
		k.strip("Emergency", Vector3(1.75 * side, 3.1, -4.8), Vector3(3.05 * side, 3.1, -6.6), 0.1)
	k.lamp("Emergency", "Aisle", Vector3(0, 2.1, -2.4), ALARM, 1.1, 4.5)
	k.lamp("Emergency", "Core", Vector3(0, 2.9, -6.8), ALARM, 1.9, 7.0, true)
	k.lamp("Emergency", "Terminal", Vector3(0, 2.0, -8.9), AMBER, 1.8, 3.4).light_specular = 0.0
	k.zone(Vector3(0, 1.5, -5.4), Vector3(5.6, 3.0, 9.4))
	k.marker("Cam_Electricity", Vector3(-1.5, 2.0, -7.6), Vector3(0.2, 1.4, -10.2))
	k.marker("Cam_TechEntrance", Vector3(0.45, 2.1, -0.4), Vector3(-0.1, 1.2, -9.0))
	k.marker("POI_Ventilation", Vector3(1.5, 0, -7.7), Vector3(2.9, 1.5, -7.7))
	k.marker("POI_Transformer", Vector3(-0.7, 0, -7.7), Vector3(-2.3, 1.5, -7.7))
	k.marker("POI_ServiceNiche", Vector3(0.6, 0, -2.6), Vector3(2.4, 1.0, -2.6))
	k.save("modules/tech_module.tscn")


## Трансформатор: колонна с медными обмотками за ограждением, у левой стены.
func _transformer(xf: Transform3D) -> void:
	var g := k.group("PowerCore", xf)
	k.cyl(g, "Foot", 0.82, 0.16, Vector3(0, 0.08, 0), "hull_dark", Vector3(0, 22.5, 0), 0.78, 8)
	k.cyl(g, "Column", 0.44, 3.2, Vector3(0, 1.65, 0), "hull_mid", Vector3(0, 22.5, 0), -1.0, 8)
	for y in [0.62, 2.55]:
		k.cyl(g, "Collar", 0.6, 0.12, Vector3(0, y, 0), "metal_dark", Vector3.ZERO, -1.0, 32)
	for i in 5:
		k.ring(g, "Coil", 0.5, 0.075, Vector3(0, 0.83 + 0.16 * i, 0), "copper")
		k.ring(g, "Coil", 0.5, 0.075, Vector3(0, 1.7 + 0.16 * i, 0), "copper")
	k.powered(k.ring(g, "Pulse", 0.475, 0.04, Vector3(0, 1.585, 0), "glow_tech"))
	# Ограждение на полукруге со стороны зала.
	for i in 5:
		var a := deg_to_rad(-80.0 + 40.0 * i)
		var post := Vector3(cos(a), 0, sin(a)) * 0.74
		k.pipe(g, "Post", [post + Vector3(0, 0.15, 0), post + Vector3(0, 1.0, 0)], 0.018, "handrail")
		if i > 0:
			var b := deg_to_rad(-80.0 + 40.0 * (i - 1))
			for y in [0.58, 1.0]:
				k.pipe(g, "Rail", [Vector3(cos(b) * 0.74, y, sin(b) * 0.74), post + Vector3(0, y, 0)], 0.018, "handrail")
	k.box(g, "Warning", Vector3(0.24, 0.24, 0.008), Vector3(0.755, 0.79, 0), "warning", Vector3(0, 90, 45))
	k.block_round(g, 0.82, 3.3, Vector3(0, 1.65, 0))


## Стойка аккумуляторов: три полки съёмных блоков с ручками и шкалой заряда.
func _battery_rack(nm: String, xf: Transform3D) -> void:
	var g := k.group(nm, xf)
	const W := 1.5
	const ROWS := 3
	const COLS := 3
	for side in [-1.0, 1.0]:
		k.box(g, "Side", Vector3(0.05, 2.0, 0.42), Vector3((W * 0.5 + 0.025) * side, 1.0, 0), "metal_dark")
	k.box(g, "Top", Vector3(W + 0.14, 0.05, 0.46), Vector3(0, 2.02, 0), "metal_dark")
	k.box(g, "Back", Vector3(W, 1.96, 0.03), Vector3(0, 1.0, -0.19), "hull_dark")
	k.box(g, "Plinth", Vector3(W, 0.12, 0.4), Vector3(0, 0.06, 0), "hull_dark")
	for row in ROWS:
		var y := 0.15 + 0.56 * row
		k.box(g, "Shelf", Vector3(W, 0.03, 0.4), Vector3(0, y, 0), "metal")
		k.pipe(g, "Bus", [Vector3(-W * 0.5, y + 0.5, 0.17), Vector3(W * 0.5, y + 0.5, 0.17)], 0.012, "copper")
		for col in COLS:
			var at := Vector3((col - 1) * 0.49, y + 0.235, 0)
			k.box(g, "Cell", Vector3(0.43, 0.42, 0.34), at, "hull_industrial")
			k.door(g, "Front", Vector2(0.4, 0.39), at + Vector3(0, 0, 0.2), "hull_light")
			_handrail(g, at + Vector3(-0.1, -0.1, 0.21), at + Vector3(0.1, -0.1, 0.21), Vector3(0, 0, 0.035), 0.01)
			for pole in 2:
				k.cyl(g, "Pole", 0.022, 0.06, at + Vector3(-0.1 + 0.2 * pole, 0.235, 0.1), ["lever", "rubber"][pole], Vector3.ZERO, -1.0, 12)
			k.box(g, "Gauge", Vector3(0.22, 0.05, 0.012), at + Vector3(0, 0.09, 0.212), "rubber")
			for n in 4:
				var charged := n < 3 or (row + col) % 2 == 0
				k.box(g, "Charge", Vector3(0.042, 0.028, 0.008), at + Vector3(-0.078 + 0.052 * n, 0.09, 0.218), "glow_bio" if charged else "lamp_off")
	k.block(g, Vector3(W + 0.14, 2.05, 0.5), Vector3(0, 1.02, 0.02))


## Вентиляционная установка у стены: два вентилятора за решётками, фильтры, воздуховоды в потолок.
func _ventilation(xf: Transform3D) -> void:
	var g := k.group("Ventilation", xf)
	k.box(g, "Body", Vector3(2.1, 2.2, 0.4), Vector3(0, 1.1, 0), "hull_industrial")
	k.box(g, "Cap", Vector3(2.16, 0.06, 0.46), Vector3(0, 2.22, 0), "metal_dark")
	k.box(g, "Plinth", Vector3(2.16, 0.1, 0.44), Vector3(0, 0.05, 0), "metal_dark")
	for side in [-1.0, 1.0]:
		_fan(g, Vector3(0.52 * side, 1.4, 0.2), 0.4)
		k.door(g, "Filter", Vector2(0.94, 0.5), Vector3(0.5 * side, 0.42, 0.21), "hull_light", 3)
		_handrail(g, Vector3(0.5 * side - 0.12, 0.61, 0.25), Vector3(0.5 * side + 0.12, 0.61, 0.25), Vector3(0, 0, 0.035), 0.01)
		k.box(g, "Trunk", Vector3(0.6, 1.05, 0.32), Vector3(0.52 * side, 2.76, 0), "metal")
		for y in [2.42, 3.02]:
			k.box(g, "Clamp", Vector3(0.65, 0.05, 0.36), Vector3(0.52 * side, y, 0), "metal_dark")
	k.block(g, Vector3(2.16, 3.2, 0.52), Vector3(0, 1.6, 0.03))


## Ниша обслуживания справа в проходе: инструменты и трубопровод.
func _tech_niche() -> void:
	k.frame = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(1.3, 0, -2.6))
	var section := PackedVector2Array([Vector2(-0.7, 0), Vector2(0.7, 0), Vector2(0.7, 2.3), Vector2(-0.7, 2.3)])
	k.tube("Niche", section, [[0.0, 0.0], [1.0, 0.0]], _skin("floor", "hull_industrial", "hull_industrial", section), {}, {}, [true, false], false)
	# Рама закрывает торцы стен прохода и стык с нишей.
	var portal := k.group("NicheFrame", Transform3D.IDENTITY, "Geometry")
	for side in [-1.0, 1.0]:
		k.bar(portal, "Post", Vector3(0.7 * side, 0, -0.13), Vector3(0.7 * side, 2.3, -0.13), 0.08, 0.37, "metal_dark", Vector3.BACK)
	k.bar(portal, "Lintel", Vector3(-0.7, 2.3, -0.13), Vector3(0.7, 2.3, -0.13), 0.08, 0.37, "metal_dark", Vector3.BACK)
	k.surface("NicheEnd", Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.0)), section, "hull_mid", Vector2i(1, 2))
	k.strip("Normal", Vector3(-0.35, 2.26, -0.6), Vector3(0.35, 2.26, -0.6), 0.08)
	k.lamp("Normal", "Niche", Vector3(0, 1.9, -0.5), AMBER, 0.5, 1.8)
	var tools := k.group("ToolWall", k.at(0, 0.95))
	for i in 3:
		k.pipe(tools, "Pipe", [Vector3(-0.45 + 0.2 * i, 0, 0.1), Vector3(-0.45 + 0.2 * i, 2.3, 0.1)], 0.05, ["copper", "metal", "accent_tech"][i])
	# Ящик с инструментом на полке.
	k.box(tools, "Shelf", Vector3(0.54, 0.03, 0.26), Vector3(0.38, 1.0, 0.1), "metal")
	k.door(tools, "ToolCase", Vector2(0.48, 0.3), Vector3(0.38, 1.17, 0.21), "handrail")
	k.box(tools, "CaseBody", Vector3(0.48, 0.3, 0.17), Vector3(0.38, 1.17, 0.105), "handrail")
	for x in [0.24, 0.52]:
		k.box(tools, "Latch", Vector3(0.05, 0.07, 0.02), Vector3(x, 1.27, 0.215), "metal")
	k.bar(tools, "CaseGrip", Vector3(0.28, 1.35, 0.1), Vector3(0.48, 1.35, 0.1), 0.03, 0.03, "rubber")
	for x in [0.29, 0.47]:
		k.box(tools, "GripPost", Vector3(0.025, 0.05, 0.025), Vector3(x, 1.33, 0.1), "rubber")
	# Вентиль на средней трубе.
	var valve := Vector3(-0.25, 1.1, 0.23)
	k.ring(tools, "ValveWheel", 0.13, 0.016, valve, "accent_tech", Vector3(90, 0, 0))
	k.cyl(tools, "ValveStem", 0.02, 0.14, valve - Vector3(0, 0, 0.06), "metal", Vector3(90, 0, 0), -1.0, 16)
	k.cyl(tools, "ValveHub", 0.035, 0.03, valve, "accent_tech", Vector3(90, 0, 0), -1.0, 16)
	k.cyl(tools, "ValveBody", 0.075, 0.16, Vector3(-0.25, 1.1, 0.1), "metal_dark")
	for i in 3:
		k.box(tools, "Spoke", Vector3(0.26, 0.014, 0.012), valve, "accent_tech", Vector3(0, 0, 60 * i))
	k.frame = Transform3D.IDENTITY


func _cabinet(nm: String, xf: Transform3D, w: float, h: float, depth: float) -> void:
	var g := k.group(nm, xf)
	k.box(g, "Body", Vector3(w, h, depth), Vector3(0, h * 0.5, 0), "hull_dark")
	var doors := maxi(1, roundi(w / 0.6))
	for i in doors:
		var x := -w * 0.5 + w / doors * (i + 0.5)
		k.door(g, "Door", Vector2(w / doors - 0.05, h - 0.16), Vector3(x, h * 0.5, depth * 0.5 + 0.02), "hull_industrial" if k.rng.randf() < 0.6 else "hull_mid")
		k.box(g, "Warning", Vector3(0.16, 0.16, 0.006), Vector3(x, h * 0.68, depth * 0.5 + 0.022), "warning", Vector3(0, 0, 45))
		_handrail(g, Vector3(x + w / doors * 0.3, h * 0.44, depth * 0.5 + 0.02), Vector3(x + w / doors * 0.3, h * 0.56, depth * 0.5 + 0.02), Vector3(0, 0, 0.04), 0.01)
		for n in 3:
			k.box(g, "Slot", Vector3(w / doors * 0.5, 0.02, 0.02), Vector3(x, 0.3 + 0.07 * n, depth * 0.5 + 0.03), "rubber")
		k.box(g, "LedFrame", Vector3(0.14, 0.04, 0.012), Vector3(x, h * 0.86, depth * 0.5 + 0.024), "rubber")
		k.box(g, "Led", Vector3(0.12, 0.02, 0.012), Vector3(x, h * 0.86, depth * 0.5 + 0.027), "glow_tech")
	k.block(g, Vector3(w, h, depth + 0.06), Vector3(0, h * 0.5, 0.0))


## Вентилятор в стенке корпуса: обечайка, крыльчатка (крутит fan_rotor.gd) и решётка.
func _fan(parent: Node3D, pos: Vector3, r: float) -> void:
	var g := k.add(parent, Node3D.new(), "Fan") as Node3D
	g.position = pos
	k.cyl(g, "Well", r, 0.012, Vector3(0, 0, 0.004), "rubber", Vector3(90, 0, 0), -1.0, 48)
	k.ring(g, "Cowl", r + 0.02, 0.045, Vector3(0, 0, 0.05), "metal", Vector3(90, 0, 0))
	var rotor := k.add(g, Node3D.new(), "Rotor") as Node3D
	rotor.position.z = 0.05
	rotor.set_script(load(DIR + "scripts/fan_rotor.gd"))
	for i in 5:
		# Лопасть начинается у ступицы и повёрнута вокруг своей оси: соседние не пересекаются.
		var blade := k.box(rotor, "Blade", Vector3(0.15, r * 0.74, 0.012), Vector3.ZERO, "hull_mid")
		blade.transform = Transform3D(Basis(Vector3.BACK, TAU * i / 5), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, deg_to_rad(24)), Vector3(0, r * 0.56, 0))
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.cyl(rotor, "Hub", r * 0.22, 0.07, Vector3.ZERO, "accent_tech", Vector3(90, 0, 0), r * 0.18, 24)
	for i in 2:
		k.ring(g, "Grille", r * (0.45 + 0.3 * i), 0.009, Vector3(0, 0, 0.115), "metal_dark", Vector3(90, 0, 0))
	for i in 4:
		var dir := Basis(Vector3.BACK, PI * i / 4 + PI / 8) * Vector3.RIGHT
		k.pipe(g, "Spoke", [dir * -(r + 0.02) + Vector3(0, 0, 0.11), dir * (r + 0.02) + Vector3(0, 0, 0.11)], 0.009, "metal_dark")


# =============================================================== переходы
func _passage_bridge() -> void:
	k.begin("PassageBridge", "")
	const LENGTH := 5.0
	var section := _octagon(1.35, 2.75)
	k.tube("Tube", section, [[0.0, 0.0], [LENGTH * 0.5, 0.0], [LENGTH, 0.0]], _skin("floor", "hull_mid", "hull_light", section), {}, {}, [true, true])
	_bulkheads(section, LENGTH, 0.0, "hull_light")
	_hatch_leaf(1.2, -1.3, "bridge")
	_guide(Vector3(0, 0, -0.35), Vector3(0, 0, -LENGTH + 0.35), "bridge")
	var rails := k.group("Handrails", Transform3D.IDENTITY)
	_handrail(rails, Vector3(1.3, 1.05, -0.8), Vector3(1.3, 1.05, -LENGTH + 0.8), Vector3(-0.08, 0, 0))
	_handrail(rails, Vector3(-1.3, 1.05, -2.6), Vector3(-1.3, 1.05, -LENGTH + 0.8), Vector3(0.08, 0, 0))
	_passage_light(LENGTH, func(_d: float) -> float: return 2.75, 1.2, COOL)
	k.zone(Vector3(0, 1.2, -LENGTH * 0.5), Vector3(2.0, 2.0, LENGTH - 1.0))
	k.marker("Passage_Center", Vector3(0, 0, -LENGTH * 0.5))
	k.save("modules/passage_bridge.tscn")


## Цилиндрический переход с расширением и боковыми иллюминаторами.
func _passage_bio() -> void:
	k.begin("PassageBio", "")
	const LENGTH := 6.0
	const R := 1.55
	const AXIS := 1.2
	var section := PackedVector2Array()
	var start := -asin(AXIS / R)
	for i in 11:
		var a := lerpf(start, PI - start, i / 10.0)
		section.append(Vector2(cos(a) * R, maxf(0.0, AXIS + sin(a) * R)))
	# Обход как у остальных сечений: слева направо по полу, затем вверх.
	section.insert(0, section[10])
	section.remove_at(11)
	var glass := {"2:3": true, "2:4": true, "2:8": true, "2:9": true}
	k.tube("Tube", section, [[0.0, 0.0, 1.0], [1.3, 0.0, 1.0], [2.2, 0.0, 1.3], [3.8, 0.0, 1.3], [4.7, 0.0, 1.0], [LENGTH, 0.0, 1.0]],
			_skin("floor", "hull_mid", "hull_light", section), {}, glass, [true, true])
	_bulkheads(section, LENGTH, 0.0, "hull_light")
	_guide(Vector3(0, 0, -0.35), Vector3(0, 0, -LENGTH + 0.35), "bio")
	_passage_light(LENGTH, func(d: float) -> float: return 2.7 if d < 1.4 or d > 4.6 else 3.3, 0.92, NEUTRAL)
	k.zone(Vector3(0, 1.2, -LENGTH * 0.5), Vector3(2.0, 2.0, LENGTH - 1.0))
	k.marker("Passage_Center", Vector3(0, 0, -LENGTH * 0.5))
	k.marker("POI_SideWindows", Vector3(0.6, 0, -3.0), Vector3(3.0, 1.6, -3.0))
	k.save("modules/passage_bio.tscn")


## Шестигранный переход, поднимается к микробиологии.
func _passage_micro() -> void:
	k.begin("PassageMicro", "")
	const LENGTH := 5.5
	const RISE := 0.8
	var section := PackedVector2Array([Vector2(-1.0, 0), Vector2(1.0, 0), Vector2(1.6, 1.3), Vector2(1.0, 2.7), Vector2(-1.0, 2.7), Vector2(-1.6, 1.3)])
	k.tube("Tube", section, [[0.0, 0.0], [0.7, 0.0], [LENGTH - 0.7, RISE], [LENGTH, RISE]], _skin("floor", "hull_violet", "hull_mid", section), {}, {}, [true, true])
	_bulkheads(section, LENGTH, RISE, "hull_mid")
	_guide(Vector3(0, 0, -0.72), Vector3(0, RISE, -LENGTH + 0.72), "micro")
	var slope := func(d: float) -> float: return 2.7 + RISE * clampf((d - 0.7) / (LENGTH - 1.4), 0.0, 1.0)
	_passage_light(LENGTH, slope, 1.05, VIOLET)
	k.zone(Vector3(0, 1.6, -LENGTH * 0.5), Vector3(2.0, 2.4, LENGTH - 1.0))
	k.marker("Passage_Center", Vector3(0, RISE * 0.5, -LENGTH * 0.5))
	k.save("modules/passage_micro.tscn")


## Приземистый переход, спускается в технический модуль; трубы вдоль стен.
func _passage_tech() -> void:
	k.begin("PassageTech", "")
	const LENGTH := 6.0
	const DROP := -1.2
	var section := PackedVector2Array([Vector2(-1.3, 0), Vector2(1.3, 0), Vector2(1.3, 2.15), Vector2(1.0, 2.5), Vector2(-1.0, 2.5), Vector2(-1.3, 2.15)])
	k.tube("Tube", section, [[0.0, 0.0], [0.7, 0.0], [LENGTH - 0.7, DROP], [LENGTH, DROP]], _skin("floor", "hull_industrial", "hull_industrial", section), {}, {}, [true, true])
	_bulkheads(section, LENGTH, DROP, "hull_industrial")
	_guide(Vector3(0, 0, -0.72), Vector3(0, DROP, -LENGTH + 0.72), "tech")
	var pipes := k.group("Pipes", Transform3D.IDENTITY)
	for i in 3:
		for side in [-1.0, 1.0]:
			var y := 1.5 + 0.2 * i
			k.pipe(pipes, "Pipe", [Vector3(1.22 * side, y, -0.3), Vector3(1.22 * side, y, -0.7), Vector3(1.22 * side, y + DROP, -LENGTH + 0.7), Vector3(1.22 * side, y + DROP, -LENGTH + 0.3)],
					0.05, ["copper", "metal", "cable"][i])
	var slope := func(d: float) -> float: return 2.5 + DROP * clampf((d - 0.7) / (LENGTH - 1.4), 0.0, 1.0)
	_passage_light(LENGTH, slope, 1.15, AMBER)
	k.zone(Vector3(0, 0.6, -LENGTH * 0.5), Vector3(2.0, 2.6, LENGTH - 1.0))
	k.marker("Passage_Center", Vector3(0, DROP * 0.5, -LENGTH * 0.5))
	k.save("modules/passage_tech.tscn")


# ================================================================= снаружи
func _exterior() -> void:
	k.root = Node3D.new()
	k.root.name = "Exterior"
	k.frame = Transform3D.IDENTITY
	var earth := k.add(k.root, Node3D.new(), "Earth") as Node3D
	earth.position = Vector3(38, -112, -172)
	earth.rotation_degrees = Vector3(18, 60, -20)
	for shell: Array in [["Surface", 120.0, "earth"], ["Clouds", 120.9, "earth_clouds"], ["Air", 124.0, "earth_air"]]:
		var ball := k.ball(earth, shell[0], shell[1], Vector3.ZERO, shell[2], 1.0, 96)
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var truss := k.add(k.root, Node3D.new(), "SolarTruss") as Node3D
	truss.position = Vector3(0, 11.5, 2.0)
	truss.rotation_degrees = Vector3(0, 24, 0)
	for z in [-0.5, 0.5]:
		for y in [-0.5, 0.5]:
			k.bar(truss, "Boom", Vector3(-26, y, z), Vector3(26, y, z), 0.12, 0.12, "metal")
	for i in 14:
		k.bar(truss, "Brace", Vector3(-26 + 4.0 * i, -0.5, -0.5), Vector3(-24 + 4.0 * i, 0.5, 0.5), 0.08, 0.08, "metal")
	for side in [-1.0, 1.0]:
		for n in 2:
			for wing in [-1.0, 1.0]:
				var x: float = side * (10.0 + 9.0 * n)
				k.box(truss, "Panel", Vector3(5.5, 0.08, 15.0), Vector3(x, 0, wing * 9.2), "solar")
				k.box(truss, "Spine", Vector3(0.2, 0.14, 15.4), Vector3(x, 0, wing * 9.2), "foil")
				for line in 5:
					k.box(truss, "Cell", Vector3(5.46, 0.1, 0.06), Vector3(x, 0, wing * (3.4 + 2.9 * line)), "metal")
	k.bar(truss, "Mast", Vector3(0, -5.2, -1.8), Vector3(0, 0, 0), 0.5, 0.5, "hull_mid")
	# Антенна связи видна из рубки слева от терминала.
	var dish := k.add(k.root, Node3D.new(), "CommsDish") as Node3D
	dish.position = Vector3(-8.5, 2.2, -22.5)
	dish.rotation_degrees = Vector3(-38, 28, 0)
	k.dish(dish, "Bowl", 2.1, 0.75, "white")
	k.cyl(dish, "Hub", 0.34, 0.34, Vector3(0, -0.16, 0), "frame_blue", Vector3.ZERO, 0.42)
	k.cyl(dish, "Core", 0.16, 0.1, Vector3(0, 0.05, 0), "metal_dark")
	for i in 3:      # облучатель на трёх ногах
		var leg := Vector3(sin(TAU * i / 3), 0, cos(TAU * i / 3))
		k.bar(dish, "Leg", leg * 1.35 + Vector3(0, 0.31, 0), leg * 0.1 + Vector3(0, 1.62, 0), 0.035, 0.035, "metal")
	k.cyl(dish, "Feed", 0.12, 0.26, Vector3(0, 1.66, 0), "foil", Vector3.ZERO, 0.17)
	k.cyl(dish, "Horn", 0.1, 0.1, Vector3(0, 1.49, 0), "metal_dark", Vector3.ZERO, 0.06)
	k.bar(dish, "Arm", Vector3(0, -0.3, 0), Vector3(2.2, -3.6, 1.2), 0.22, 0.22, "metal")
	# Пятка штанги опирается на глухую часть корпуса под левым окном рубки.
	var joint := dish.transform * Vector3(2.2, -3.6, 1.2)
	k.bar(k.root, "DishBrace", joint, Vector3(-3.0, 0.38, -18.21), 0.26, 0.26, "metal")
	k.box(k.root, "DishJoint", Vector3(0.36, 0.36, 0.36), joint, "frame_blue")
	k.save("modules/exterior.tscn")


# =================================================================== сборка
func _level() -> void:
	var root := Node3D.new()
	k.root = root
	root.name = "Marina"
	root.set_script(load(DIR + "marina.gd"))
	var world := k.add(root, WorldEnvironment.new(), "WorldEnvironment") as WorldEnvironment
	world.environment = load(DIR + "marina_environment.tres")
	var sun := k.add(root, DirectionalLight3D.new(), "Sun") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-38, 62, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0

	var station := k.add(root, Node3D.new(), "Station") as Node3D
	_instance(station, "Hub", "modules/hub.tscn", Transform3D.IDENTITY)
	var rooms := {"bridge": ["CommandBridge", "command_bridge"], "bio": ["BioLab", "bio_lab"],
		"micro": ["MicroLab", "micro_lab"], "tech": ["TechModule", "tech_module"]}
	for link: String in LINKS:
		var facet := _facet(LINKS[link][0])
		_instance(station, "Passage" + link.capitalize(), "modules/passage_%s.tscn" % link, facet)
		_instance(station, rooms[link][0], "modules/%s.tscn" % rooms[link][1], facet * k.at(0, LINKS[link][1], LINKS[link][2]))
	_instance(root, "Exterior", "modules/exterior.tscn", Transform3D.IDENTITY)

	var markers := k.add(root, Node3D.new(), "Markers")
	var spawn := k.add(markers, Marker3D.new(), "PlayerSpawn") as Marker3D
	spawn.position = Vector3(0, 0.3, -(HUB_R + LINKS["bridge"][1] + 3.3))

	# Свой контроллер невесомости; камера расширяет общую из главы Евфросинии.
	var actors := k.add(root, Node3D.new(), "Actors")
	var player := CharacterBody3D.new()
	player.position = spawn.position
	player.collision_layer = Kit.LAYER_PLAYER
	player.collision_mask = 3
	player.set_script(load("res://chapters/marina/scripts/float_player.gd"))
	player.set("speed", 3.0)
	k.add(actors, player, "Player")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.68
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.84
	k.add(player, collision, "Collision")
	_instance(player, "Body", "actors/marina_body.tscn", Transform3D.IDENTITY)

	var camera := Camera3D.new()
	camera.set_script(load("res://chapters/marina/scripts/float_camera.gd"))
	camera.set("distance", 2.9)
	# Помещения тесные: спиной к стене от плеч до неё 0,28 м, обычные 0,7 м
	# вынесли бы камеру наружу.
	camera.set("min_distance", 0.2)
	camera.fov = 66.0
	camera.near = 0.05
	camera.far = 600.0
	camera.current = true
	k.add(root, camera, "Camera")

	var progress := Node.new()
	progress.set_script(load(DIR + "scripts/station_progress.gd"))
	k.add(root, progress, "Progress")
	_instance(root, "PuzzleWindow", "scripts/puzzle_window.tscn")
	root.get_node("PuzzleWindow").set("scene_camera", camera)
	var host := CanvasLayer.new()
	host.layer = 40
	host.set_script(load(DIR + "scripts/puzzle_host.gd"))
	k.add(root, host, "PuzzleHost")
	_instance(root, "HUD", "scripts/hud.tscn")
	k.save("marina.tscn")


func _instance(parent: Node, nm: String, file: String, xf := Transform3D.IDENTITY) -> void:
	var node := (load(DIR + file) as PackedScene).instantiate()
	if node is Node3D:
		node.transform = xf
	k.add(parent, node, nm)
