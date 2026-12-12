extends SceneTree
## Сборщик блокинга станции. Каждый модуль — отдельная сцена в modules/.
##
##   GODOT --headless --path . --script res://chapters/marina/tools/build_station.gd -- bio_lab hub
##   GODOT --headless --path . --script res://chapters/marina/tools/build_station.gd -- all
##
## Перезаписывает ТОЛЬКО названные сцены. После того как модуль начали править
## руками в редакторе, его больше не пересобирайте: правки пропадут.
## Материалы создаются один раз, уже существующие не перезаписываются.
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
	_materials()
	for nm in names:
		recipes[nm].call()
	quit()


# =============================================================== материалы
func _paint(nm: String, color: Color, rough := 0.7, metal := 0.0, glow := 0.0) -> void:
	var path := DIR + "materials/%s.tres" % nm
	if ResourceLoader.exists(path):
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(color, 1.0)
		m.emission_energy_multiplier = glow
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ResourceSaver.save(m, path)


func _materials() -> void:
	_paint("hull_light", Color(0.78, 0.81, 0.83), 0.62)
	_paint("hull_mid", Color(0.46, 0.53, 0.58), 0.68)
	_paint("hull_dark", Color(0.1, 0.125, 0.15), 0.85)
	_paint("hull_warm", Color(0.75, 0.76, 0.68), 0.65)
	_paint("hull_violet", Color(0.42, 0.42, 0.56), 0.6)
	_paint("hull_industrial", Color(0.36, 0.34, 0.32), 0.75)
	_paint("floor", Color(0.23, 0.27, 0.31), 0.8)
	_paint("metal", Color(0.56, 0.59, 0.62), 0.42, 0.7)
	_paint("rubber", Color(0.05, 0.058, 0.068), 0.8)
	_paint("cable", Color(0.12, 0.13, 0.15), 0.6)
	_paint("copper", Color(0.75, 0.42, 0.22), 0.35, 0.85)
	_paint("fabric", Color(0.2, 0.27, 0.36), 0.95)
	_paint("white", Color(0.9, 0.91, 0.9), 0.5)
	_paint("handrail", Color(0.95, 0.7, 0.16), 0.5)
	_paint("foil", Color(0.85, 0.62, 0.25), 0.3, 0.8)
	_paint("solar", Color(0.05, 0.09, 0.28), 0.25, 0.4)
	_paint("leaf", Color(0.28, 0.55, 0.24), 0.8)
	_paint("glass", Color(0.65, 0.85, 1.0, 0.07), 0.05)
	_paint("glass_tank", Color(0.75, 0.95, 1.0, 0.16), 0.05)
	_paint("accent_bridge", Color(0.2, 0.55, 0.78), 0.55)
	_paint("accent_bio", Color(0.3, 0.62, 0.34), 0.55)
	_paint("accent_micro", Color(0.48, 0.34, 0.78), 0.55)
	_paint("accent_tech", Color(0.88, 0.48, 0.12), 0.55)
	_paint("glow_bridge", Color(0.35, 0.85, 1.0), 0.5, 0.0, 2.2)
	_paint("glow_bio", Color(0.4, 1.0, 0.45), 0.5, 0.0, 1.8)
	_paint("glow_micro", Color(0.7, 0.45, 1.0), 0.5, 0.0, 2.2)
	_paint("glow_tech", Color(1.0, 0.55, 0.12), 0.5, 0.0, 2.2)
	_paint("light_panel", Color(1.0, 0.98, 0.94), 0.5, 0.0, 2.6)
	_paint("light_emergency", Color(1.0, 0.16, 0.08), 0.5, 0.0, 2.6)
	_paint("screen_off", Color(0.02, 0.028, 0.035), 0.15)
	_paint("screen_on", Color(0.03, 0.13, 0.19), 0.3, 0.0, 1.1)
	_paint("liquid_idle", Color(0.2, 0.3, 0.24, 0.6), 0.2)
	_paint("liquid_bio", Color(0.35, 0.95, 0.4, 0.55), 0.2, 0.0, 0.8)
	_paint("liquid_micro", Color(0.65, 0.35, 1.0, 0.6), 0.2, 0.0, 1.0)
	_paint("liquid_cyan", Color(0.25, 0.85, 1.0, 0.6), 0.2, 0.0, 0.9)
	_paint("liquid_pink", Color(1.0, 0.4, 0.7, 0.6), 0.2, 0.0, 0.9)
	_earth_materials()
	_environment()


func _earth_materials() -> void:
	if ResourceLoader.exists(DIR + "materials/earth.tres"):
		return
	var surface := StandardMaterial3D.new()
	surface.albedo_texture = _noise(0.006, [
		[0.0, Color(0.02, 0.09, 0.28)], [0.5, Color(0.04, 0.22, 0.48)], [0.56, Color(0.12, 0.42, 0.52)],
		[0.59, Color(0.22, 0.4, 0.2)], [0.72, Color(0.45, 0.42, 0.26)], [1.0, Color(0.75, 0.7, 0.6)]], 7)
	surface.roughness = 0.75
	ResourceSaver.save(surface, DIR + "materials/earth.tres")
	var clouds := StandardMaterial3D.new()
	clouds.albedo_texture = _noise(0.011, [
		[0.0, Color(1, 1, 1, 0)], [0.52, Color(1, 1, 1, 0)], [0.68, Color(1, 1, 1, 0.75)], [1.0, Color.WHITE]], 21)
	clouds.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clouds.roughness = 1.0
	ResourceSaver.save(clouds, DIR + "materials/earth_clouds.tres")
	var air := ShaderMaterial.new()
	air.shader = load(DIR + "materials/earth_air.gdshader")
	ResourceSaver.save(air, DIR + "materials/earth_air.tres")


func _noise(frequency: float, stops: Array, noise_seed: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = 6
	noise.seed = noise_seed
	var ramp := Gradient.new()
	ramp.offsets = stops.map(func(s: Array) -> float: return s[0])
	ramp.colors = stops.map(func(s: Array) -> Color: return s[1])
	var texture := NoiseTexture2D.new()
	texture.width = 2048
	texture.height = 1024
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	return texture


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


## Откинутая створка люка: стоит у стены перехода сразу за проёмом.
func _hatch_leaf(d: float, x: float, y: float, accent: String) -> void:
	var g := k.group("HatchLeaf", k.at(x, d, y, 90.0 if x > 0.0 else -90.0), "Geometry")
	k.box(g, "Leaf", Vector3(1.5, 1.7, 0.08), Vector3(0, 1.25, 0), "metal")
	k.box(g, "Pad", Vector3(1.2, 1.4, 0.05), Vector3(0, 1.25, -0.05), "accent_" + accent)
	k.ring(g, "Wheel", 0.2, 0.025, Vector3(0, 1.25, -0.11), "rubber", Vector3(90, 0, 0))


func _sign(xf: Transform3D, value: String, accent: String) -> void:
	var g := k.group("Sign", xf, "Geometry")
	k.box(g, "Board", Vector3(1.95, 0.32, 0.06), Vector3.ZERO, "hull_dark")
	k.box(g, "Accent", Vector3(1.95, 0.045, 0.07), Vector3(0, -0.17, 0), "glow_" + accent)
	k.text(g, "Text", value, Vector3(0, 0.01, 0.035), Vector3.ZERO, 0.115, Color(0.9, 0.96, 1.0))


func _handrail(parent: Node, a: Vector3, b: Vector3, out: Vector3) -> void:
	k.pipe(parent, "Rail", [a, a + out, b + out, b], 0.018, "handrail")


## Стойка с аппаратурой. Начало — середина основания, лицо в +Z.
func _rack(nm: String, xf: Transform3D, w: float, h: float, depth: float, accent: String) -> void:
	var g := k.group(nm, xf)
	var face := depth * 0.5
	k.box(g, "Body", Vector3(w, h, depth), Vector3(0, h * 0.5, 0), "hull_mid")
	var y := 0.1
	while y < h - 0.25:
		var cell := minf([0.32, 0.45, 0.6][k.rng.randi() % 3], h - 0.08 - y)
		k.box(g, "Unit", Vector3(w - 0.08, cell - 0.04, 0.05), Vector3(0, y + cell * 0.5, face), "white" if k.rng.randf() < 0.55 else "hull_light")
		match k.rng.randi() % 4:
			0:
				k.screen(g, "Display", Vector2(w * 0.38, cell * 0.55), Vector3(-w * 0.18, y + cell * 0.5, face + 0.05), Vector3.ZERO, "glow_" + accent)
			1:
				for i in 4:
					k.box(g, "Vent", Vector3(w * 0.55, 0.018, 0.02), Vector3(0, y + cell * (0.28 + 0.15 * i), face + 0.03), "rubber")
			2:
				_handrail(g, Vector3(-w * 0.3, y + cell * 0.5, face + 0.02), Vector3(w * 0.3, y + cell * 0.5, face + 0.02), Vector3(0, 0, 0.06))
			3:
				k.box(g, "Tag", Vector3(w * 0.2, 0.07, 0.02), Vector3(-w * 0.28, y + cell * 0.7, face + 0.03), "accent_" + accent)
		y += cell
	k.block(g, Vector3(w, h, depth + 0.08), Vector3(0, h * 0.5, 0.02))


func _bench(nm: String, xf: Transform3D, w: float, depth: float, accent: String) -> Node3D:
	var g := k.group(nm, xf)
	k.box(g, "Top", Vector3(w, 0.06, depth), Vector3(0, 0.92, 0), "white")
	k.box(g, "Edge", Vector3(w, 0.03, 0.03), Vector3(0, 0.88, depth * 0.5), "accent_" + accent)
	k.box(g, "Cabinet", Vector3(w - 0.12, 0.78, depth - 0.12), Vector3(0, 0.47, -0.04), "hull_mid")
	for i in maxi(1, roundi(w / 0.7)):
		var step := (w - 0.12) / maxi(1, roundi(w / 0.7))
		k.box(g, "Door", Vector3(step - 0.05, 0.66, 0.03), Vector3(-w * 0.5 + 0.06 + step * (i + 0.5), 0.48, depth * 0.5 - 0.09), "hull_light")
	k.block(g, Vector3(w, 0.95, depth), Vector3(0, 0.475, 0), true)
	return g


func _chair(xf: Transform3D, accent: String) -> void:
	var g := k.group("Chair", xf)
	k.cyl(g, "Foot", 0.26, 0.05, Vector3(0, 0.025, 0), "metal")
	k.cyl(g, "Post", 0.05, 0.42, Vector3(0, 0.24, 0), "metal")
	k.box(g, "Seat", Vector3(0.5, 0.1, 0.5), Vector3(0, 0.48, 0), "fabric")
	k.box(g, "Back", Vector3(0.48, 0.66, 0.1), Vector3(0, 0.86, 0.25), "fabric", Vector3(8, 0, 0))
	k.box(g, "Stripe", Vector3(0.12, 0.66, 0.11), Vector3(0, 0.86, 0.255), "accent_" + accent, Vector3(8, 0, 0))
	k.block(g, Vector3(0.55, 1.1, 0.6), Vector3(0, 0.55, 0.05), true)


## Главный терминал модуля. Начало — середина основания, экран смотрит в +Z.
## Вместе с ним ставятся точка взаимодействия и маркер головоломки.
func _terminal(nm: String, xf: Transform3D, id: String, puzzle_marker: String, accent: String, backup := false) -> void:
	var g := k.group(nm, xf)
	k.box(g, "Plinth", Vector3(1.15, 0.1, 0.7), Vector3(0, 0.05, 0), "hull_dark")
	k.box(g, "Column", Vector3(0.8, 0.8, 0.4), Vector3(0, 0.5, -0.06), "hull_mid")
	k.box(g, "ColumnAccent", Vector3(0.12, 0.8, 0.42), Vector3(0, 0.5, -0.05), "accent_" + accent)
	k.box(g, "Desk", Vector3(1.25, 0.07, 0.55), Vector3(0, 0.96, 0.12), "hull_light", Vector3(14, 0, 0))
	k.box(g, "Keys", Vector3(0.75, 0.02, 0.26), Vector3(0, 1.0, 0.16), "rubber", Vector3(14, 0, 0))
	for i in 3:
		k.cyl(g, "Knob", 0.035, 0.05, Vector3(0.46, 1.06 - 0.03 * i, 0.04 + 0.11 * i), "glow_" + accent, Vector3(14, 0, 0), -1.0, 12)
	k.box(g, "Neck", Vector3(0.3, 0.5, 0.08), Vector3(0, 1.2, -0.2), "metal")
	k.screen(g, "Screen", Vector2(1.2, 0.72), Vector3(0, 1.56, -0.1), Vector3(-8, 0, 0), "glow_" + accent, backup)
	for side in [-1.0, 1.0]:
		var light := k.bar(g, "SideLight", Vector3(0.68 * side, 1.2, -0.06), Vector3(0.68 * side, 1.92, -0.16), 0.05, 0.05, "glow_" + accent)
		if not backup:
			k.powered(light)
	k.block(g, Vector3(1.3, 1.95, 0.6), Vector3(0, 0.975, -0.04))
	var stand := Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.95))
	k.interact(id, xf * stand, 1.4, 1.75, "glow_" + accent, Vector3(0, 2.3, -0.95))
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
	var line := k.bar(g, "Line", a + Vector3(0, 0.004, 0), b + Vector3(0, 0.004, 0), 0.1, 0.012, "glow_" + accent)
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
	var titles := {"bridge": "КОМАНДНАЯ РУБКА", "bio": "БИОЛОГИЯ", "tech": "ТЕХМОДУЛЬ", "micro": "МИКРОБИОЛОГИЯ"}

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
			_sign(k.at(0, -0.12, 2.72), titles[link], link)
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

	_hub_table()
	for rack: Array in [[1, "RackA"], [2, "RackB"], [7, "RackC"], [9, "RackD"]]:
		k.frame = _facet(rack[0])
		_rack(rack[1], k.at(0, -0.3), 1.5, 2.3, 0.5, "bridge")
	k.frame = _facet(4)
	var locker := k.group("Lockers", k.at(0, -0.28))
	for i in 3:
		k.box(locker, "Door", Vector3(0.58, 1.9, 0.46), Vector3(-0.62 + 0.62 * i, 1.05, 0), "hull_warm")
		_handrail(locker, Vector3(-0.44 + 0.62 * i, 0.9, 0.23), Vector3(-0.44 + 0.62 * i, 1.3, 0.23), Vector3(0, 0, 0.06))
	k.block(locker, Vector3(1.9, 2.05, 0.5), Vector3(0, 1.02, 0))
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


## Стол с макетом станции: ориентир в центре и план вместо мини-карты.
func _hub_table() -> void:
	var g := k.group("StationMap", Transform3D.IDENTITY)
	k.cyl(g, "Foot", 0.62, 0.1, Vector3(0, 0.05, 0), "hull_dark")
	k.cyl(g, "Column", 0.4, 0.75, Vector3(0, 0.45, 0), "hull_mid", Vector3.ZERO, 0.55)
	k.cyl(g, "Top", 0.95, 0.1, Vector3(0, 0.86, 0), "hull_light")
	k.powered(k.ring(g, "Rim", 0.95, 0.04, Vector3(0, 0.9, 0), "glow_bridge"))
	var map := k.add(g, Node3D.new(), "Map") as Node3D
	map.position = Vector3(0, 1.06, 0)
	k.powered(map)
	k.cyl(map, "Hub", 0.12, 0.1, Vector3.ZERO, "light_panel", Vector3.ZERO, 0.07, 12)
	for link: String in LINKS:
		var dir := _facet(LINKS[link][0]).basis * Vector3.FORWARD
		var room := dir * 0.5 + Vector3(0, LINKS[link][2] * 0.06, 0)
		k.bar(map, "Passage", dir * 0.1, room, 0.035, 0.035, "light_panel")
		k.ball(map, "Room_" + link, 0.12, room, "glow_" + link, 0.8, 12)
	k.block_round(g, 0.98, 1.0, Vector3(0, 0.5, 0), true)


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
	k.box(shelf, "Photo", Vector3(0.02, 0.2, 0.26), Vector3(0.02, 1.34, 0.15), "accent_bridge")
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
	_sign(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.62, -0.14)), "ЦЕНТРАЛЬНЫЙ МОДУЛЬ", "bridge")

	_comms_terminal()
	for side in [-1.0, 1.0]:
		var desk := k.group("PilotDesk", k.at(3.55 * side, 7.15, 0.0, -35.0 * side))
		k.box(desk, "Body", Vector3(2.0, 0.75, 0.5), Vector3(0, 0.38, -0.05), "hull_mid")
		k.box(desk, "Top", Vector3(2.1, 0.07, 0.7), Vector3(0, 0.8, 0.05), "hull_light", Vector3(10, 0, 0))
		for i in 3:
			k.screen(desk, "Panel", Vector2(0.5, 0.3), Vector3(-0.64 + 0.64 * i, 0.98, -0.2), Vector3(-40, 0, 0), "glow_bridge")
		k.block(desk, Vector3(2.1, 1.0, 0.7), Vector3(0, 0.5, 0.0), true)
		_chair(k.at(2.85 * side, 6.0, 0.0, -35.0 * side), "bridge")
	# Вспомогательные мониторы и стойки вдоль стен.
	for i in 2:
		_rack("RackRight%d" % i, k.at(4.85, 4.05 + 1.3 * i, 0, -90), 1.22, 2.6, 0.55, "bridge")
	_rack("RackLeft", k.at(-4.85, 5.35, 0, 90), 1.22, 2.6, 0.55, "bridge")
	var diag := rad_to_deg(atan2(3.4, 3.2))
	var right := _bench("SideDesk", k.at(3.3, 2.05, 0, -diag), 2.6, 0.6, "bridge")
	for i in 3:
		k.screen(right, "Monitor", Vector2(0.72, 0.46), Vector3(-0.85 + 0.85 * i, 1.55 + 0.06 * (i % 2), -0.22), Vector3(-6, 0, 0), "glow_bridge")
	k.box(right, "Keyboard", Vector3(0.6, 0.03, 0.2), Vector3(0.1, 0.97, 0.1), "rubber")
	_suit(k.at(-3.35, 1.95, 0, diag))

	for x in [-1.5, 1.5]:
		k.strip("Normal", Vector3(x * 0.8, ceiling.call(0, 1.0) - 0.08, -1.0), Vector3(x, ceiling.call(0, 4.6) - 0.08, -4.6), 0.14)
	k.lamp("Normal", "Main", Vector3(0, 2.75, -3.2), COOL, 2.2, 8.5, true)
	k.lamp("Normal", "Console", Vector3(0, 1.9, -6.2), Color(0.45, 0.85, 1.0), 1.1, 4.0)
	k.lamp("Normal", "Right", Vector3(3.2, 2.3, -3.4), COOL, 0.8, 4.0)
	k.lamp("Normal", "Left", Vector3(-3.2, 2.3, -3.4), COOL, 0.8, 4.0)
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
	var g := k.group("CommsTerminal", k.at(0, 6.75))
	k.cyl(g, "Dais", 1.75, 0.04, Vector3(0, 0.02, 0.5), "hull_dark")
	k.ring(g, "DaisRing", 1.72, 0.025, Vector3(0, 0.04, 0.5), "glow_bridge")
	for i in 3:
		var a := (i - 1) * 38.0
		var turn := Basis(Vector3.UP, deg_to_rad(-a))
		var part := k.add(g, Node3D.new(), "Segment%d" % i) as Node3D
		part.transform = Transform3D(turn, Vector3(sin(deg_to_rad(a)) * 1.15, 0, 1.0 - cos(deg_to_rad(a)) * 1.15))
		k.box(part, "Body", Vector3(0.86, 0.85, 0.42), Vector3(0, 0.43, -0.05), "hull_mid")
		k.box(part, "Kick", Vector3(0.88, 0.12, 0.44), Vector3(0, 0.06, -0.05), "accent_bridge")
		k.box(part, "Top", Vector3(0.94, 0.07, 0.6), Vector3(0, 0.92, 0.0), "hull_light", Vector3(16, 0, 0))
		k.screen(part, "Panel", Vector2(0.72, 0.32), Vector3(0, 0.99, -0.02), Vector3(-74, 0, 0), "glow_bridge", true)
		k.block(g, Vector3(0.7, 1.0, 0.5), part.position, true)
	var dish := k.add(g, Node3D.new(), "SignalRing") as Node3D
	dish.position = Vector3(0, 1.98, -0.55)
	k.box(g, "Mast", Vector3(0.16, 1.2, 0.12), Vector3(0, 0.6, -0.55), "metal")
	k.ring(dish, "Frame", 0.82, 0.05, Vector3.ZERO, "metal", Vector3(90, 0, 0))
	k.ring(dish, "LayerA", 0.7, 0.022, Vector3.ZERO, "glow_bridge", Vector3(90, 0, 0))
	k.ring(dish, "LayerB", 0.52, 0.02, Vector3(0, 0, 0.03), "glow_bridge", Vector3(66, 24, 0))
	k.ring(dish, "LayerC", 0.34, 0.018, Vector3(0, 0, 0.05), "glow_bridge", Vector3(112, -30, 0))
	k.ball(dish, "Core", 0.1, Vector3.ZERO, "light_panel")
	k.interact("comms", k.at(0, 5.75), 1.5, 1.55, "glow_bridge", Vector3(0, 3.05, -1.55))
	k.marker("PuzzleSignal", Vector3(0, 0, -5.75), Vector3(0, 1.4, -7.3))


## Скафандр в шкафу — дополнительная точка интереса.
func _suit(xf: Transform3D) -> void:
	var g := k.group("SpaceSuit", xf)
	k.box(g, "Alcove", Vector3(1.3, 2.4, 0.1), Vector3(0, 1.2, -0.3), "hull_dark")
	for side in [-1.0, 1.0]:
		k.box(g, "Side", Vector3(0.1, 2.4, 0.65), Vector3(0.65 * side, 1.2, 0), "hull_mid")
		k.ball(g, "Boot", 0.14, Vector3(0.16 * side, 0.2, 0.05), "white", 1.1)
		k.cyl(g, "Leg", 0.14, 0.7, Vector3(0.16 * side, 0.6, 0), "white")
		k.cyl(g, "Arm", 0.11, 0.72, Vector3(0.42 * side, 1.25, 0.02), "white", Vector3(0, 0, 10 * side))
		k.ball(g, "Glove", 0.11, Vector3(0.48 * side, 0.86, 0.03), "accent_bridge")
	k.ball(g, "Torso", 0.34, Vector3(0, 1.25, 0), "white", 1.15)
	k.ball(g, "Helmet", 0.24, Vector3(0, 1.82, 0), "white")
	k.ball(g, "Visor", 0.2, Vector3(0, 1.83, 0.08), "foil")
	k.box(g, "Chest", Vector3(0.34, 0.22, 0.1), Vector3(0, 1.3, 0.32), "hull_mid")
	k.block(g, Vector3(1.4, 2.4, 0.7), Vector3(0, 1.2, 0))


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
	_sign(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.62, -0.14)), "ЦЕНТРАЛЬНЫЙ МОДУЛЬ", "bridge")
	_guide(Vector3(0, 0, -0.35), Vector3(0.9, 0, -5.4), "bio")

	var reactor := k.group("Bioreactor", k.at(-1.15, 5.2))
	k.cyl(reactor, "Base", 1.1, 0.45, Vector3(0, 0.22, 0), "hull_mid")
	k.powered(k.ring(reactor, "BaseRing", 1.1, 0.04, Vector3(0, 0.45, 0), "glow_bio"))
	_tank(reactor, Vector3(0, 0.45, 0), 0.82, 2.35, "liquid_bio", 0.82)
	for y in [1.0, 1.65, 2.3]:
		k.ring(reactor, "Hoop", 0.86, 0.035, Vector3(0, y, 0), "metal")
	for i in 9:
		var a := i * 2.4
		k.ball(reactor, "Culture", 0.07 + 0.05 * (i % 3), Vector3(cos(a) * 0.5, 0.8 + 0.19 * i, sin(a) * 0.5), "accent_bio")
	k.cyl(reactor, "Cap", 0.9, 0.45, Vector3(0, 3.0, 0), "hull_mid", Vector3.ZERO, 0.45)
	for i in 4:
		var dir := Vector3(cos(i * PI / 2 + 0.6), 0, sin(i * PI / 2 + 0.6))
		k.pipe(reactor, "Feed", [dir * 0.45 + Vector3(0, 3.1, 0), dir * 0.8 + Vector3(0, 3.45, 0), dir * 0.8 + Vector3(0, 3.95, 0)], 0.06, "metal")
	k.block_round(reactor, 1.12, 3.2, Vector3(0, 1.6, 0))

	_terminal("BiologyTerminal", k.at(1.55, 7.0, 0, -16), "biology", "PuzzleBiology", "bio")

	var jars := k.group("SampleStorage", k.at(-3.42, 2.3, 0, 90))
	k.box(jars, "Back", Vector3(2.8, 2.2, 0.06), Vector3(0, 1.1, -0.28), "hull_mid")
	for row in 3:
		k.box(jars, "Shelf", Vector3(2.8, 0.05, 0.5), Vector3(0, 0.42 + 0.62 * row, 0), "white")
		for i in 6:
			if (i + row * 2) % 5 == 4:
				continue
			_tank(jars, Vector3(-1.15 + 0.46 * i, 0.46 + 0.62 * row, 0), 0.14, 0.4, ["liquid_bio", "liquid_cyan", "liquid_bio"][(i + row) % 3], 0.5 + 0.1 * ((i * 3 + row) % 4))
	k.block(jars, Vector3(2.8, 2.2, 0.6), Vector3(0, 1.1, 0))

	for i in 3:
		var chamber := k.group("Incubator%d" % i, k.at(3.4, 1.5 + 1.25 * i, 0, -90))
		k.box(chamber, "Body", Vector3(1.1, 1.9, 0.65), Vector3(0, 0.95, 0), "white")
		k.cyl(chamber, "Door", 0.4, 0.06, Vector3(0, 1.25, 0.34), "metal", Vector3(90, 0, 0))
		k.cyl(chamber, "Window", 0.32, 0.07, Vector3(0, 1.25, 0.35), "screen_off", Vector3(90, 0, 0))
		k.powered(k.cyl(chamber, "Glow", 0.3, 0.08, Vector3(0, 1.25, 0.35), "liquid_bio", Vector3(90, 0, 0)))
		k.box(chamber, "Drawer", Vector3(0.9, 0.35, 0.04), Vector3(0, 0.4, 0.33), "hull_light")
		k.box(chamber, "Tag", Vector3(0.5, 0.08, 0.04), Vector3(0, 1.78, 0.33), "accent_bio")
		k.block(chamber, Vector3(1.1, 1.9, 0.7), Vector3(0, 0.95, 0))

	var bench := _bench("Workbench", k.at(3.4, 8.7, 0, -90), 2.6, 0.65, "bio")
	k.cyl(bench, "MicroscopeBase", 0.13, 0.04, Vector3(-0.7, 0.97, 0), "rubber")
	k.box(bench, "MicroscopeArm", Vector3(0.07, 0.34, 0.1), Vector3(-0.7, 1.14, -0.08), "metal")
	k.cyl(bench, "MicroscopeTube", 0.045, 0.3, Vector3(-0.7, 1.28, 0.02), "metal", Vector3(25, 0, 0))
	for i in 5:
		k.cyl(bench, "Dish", 0.08, 0.02, Vector3(-0.1 + 0.2 * i, 0.96, 0.08 * (i % 2)), "glass_tank")
	k.screen(bench, "Monitor", Vector2(0.7, 0.42), Vector3(0.5, 1.4, -0.2), Vector3(-6, 0, 0), "glow_bio")

	var glove := k.group("GloveBox", k.at(-3.35, 8.2, 0, 90))
	k.box(glove, "Base", Vector3(2.0, 0.9, 0.7), Vector3(0, 0.45, 0), "hull_mid")
	k.box(glove, "Chamber", Vector3(1.9, 0.8, 0.65), Vector3(0, 1.3, 0), "glass_tank")
	k.box(glove, "Roof", Vector3(2.0, 0.12, 0.7), Vector3(0, 1.76, 0), "white")
	for side in [-1.0, 1.0]:
		k.ring(glove, "Port", 0.14, 0.03, Vector3(0.4 * side, 1.2, 0.34), "rubber", Vector3(90, 0, 0))
		_tank(glove, Vector3(0.45 * side, 0.92, -0.05), 0.1, 0.32, "liquid_cyan", 0.5)
	k.block(glove, Vector3(2.0, 1.85, 0.75), Vector3(0, 0.92, 0))

	var garden := k.group("Planter", k.at(0, 10.05))
	k.box(garden, "Tray", Vector3(4.2, 0.6, 0.6), Vector3(0, 0.3, 0), "white")
	k.box(garden, "Soil", Vector3(4.0, 0.06, 0.45), Vector3(0, 0.6, 0), "hull_dark")
	for i in 14:
		var h := k.rng.randf_range(0.7, 1.6)
		k.ball(garden, "Plant", 0.16, Vector3(-1.9 + 0.29 * i, 0.62 + 0.12 * h, k.rng.randf_range(-0.1, 0.1)), "leaf", h, 10)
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
		k.quad("EntryCheek", PackedVector3Array([Vector3(1.2 * side, 0, 0), Vector3(1.2 * side, 0, -0.9), Vector3(1.2 * side, 0.9, 0)]), Vector3(0, 0.3, -0.3), "hull_mid")
	k.wall_with_hole("Entry", PackedVector3Array([Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(-1.2, 2.5, 0), Vector3(1.2, 2.5, 0)]), inside, HATCH, "hull_violet")
	_hatch("Hatch", -0.13, "micro")
	_sign(Transform3D(Basis(Vector3.UP, PI).rotated(Vector3.RIGHT, 0.5), Vector3(0, 2.78, -0.42)), "ЦЕНТРАЛЬНЫЙ МОДУЛЬ", "bridge")
	_guide(Vector3(0, 0, -0.35), Vector3(1.5, 0, -2.3), "micro")

	# Сепаратор: четыре прозрачные камеры, каналы между ними и баки сверху.
	var sep := k.group("Separator", k.at(0.4, 5.2))
	k.box(sep, "Base", Vector3(5.6, 0.75, 1.0), Vector3(0, 0.38, 0), "hull_mid")
	k.powered(k.box(sep, "BaseLine", Vector3(5.6, 0.05, 1.02), Vector3(0, 0.68, 0), "glow_micro"))
	var liquids := ["liquid_micro", "liquid_cyan", "liquid_pink", "liquid_micro"]
	for i in 4:
		var x := -2.1 + 1.4 * i
		_tank(sep, Vector3(x, 0.75, 0.05), 0.42, 1.55, liquids[i], 0.85 - 0.12 * i)
		k.ring(sep, "Collar", 0.44, 0.03, Vector3(x, 1.55, 0.05), "metal")
		k.cyl(sep, "Reservoir", 0.26, 0.5, Vector3(x, 2.65, -0.1), "metal", Vector3.ZERO, 0.18)
		k.pipe(sep, "Drop", [Vector3(x, 2.45, -0.05), Vector3(x, 2.25, 0.0)], 0.07, "metal")
		if i < 3:
			for y in [1.05, 1.95]:
				k.cyl(sep, "Channel", 0.07, 0.62, Vector3(x + 0.7, y, 0.05), "glass_tank", Vector3(0, 0, 90))
				k.powered(k.cyl(sep, "Flow", 0.04, 0.62, Vector3(x + 0.7, y, 0.05), liquids[i + 1], Vector3(0, 0, 90)))
			k.cyl(sep, "Valve", 0.12, 0.1, Vector3(x + 0.7, 1.5, 0.15), "accent_micro", Vector3(90, 0, 0))
		k.screen(sep, "Readout", Vector2(0.5, 0.26), Vector3(x, 0.42, 0.54), Vector3(-6, 0, 0), "glow_micro")
	k.pipe(sep, "Main", [Vector3(-2.7, 2.95, -0.1), Vector3(2.7, 2.95, -0.1)], 0.08, "metal")
	k.block(sep, Vector3(5.6, 2.9, 1.05), Vector3(0, 1.45, 0))

	_terminal("MicrobiologyTerminal", k.at(2.35, 3.75, 0, -34), "microbiology", "PuzzleMicrobiology", "micro")

	# Дальний конец: центрифуги и фильтрация. Ближний: холодильник проб.
	var spin := _bench("CentrifugeBench", k.at(4.9, 0.95, 0, 180), 3.0, 0.65, "micro")
	for i in 3:
		k.cyl(spin, "Centrifuge", 0.3, 0.34, Vector3(-0.95 + 0.95 * i, 1.12, 0), "white", Vector3.ZERO, 0.26)
		k.powered(k.ring(spin, "Lid", 0.2, 0.02, Vector3(-0.95 + 0.95 * i, 1.3, 0), "glow_micro"))
	var filters := k.group("FilterTank", k.at(6.25, 4.35, 0, -60))
	_tank(filters, Vector3(0, 0.1, 0), 0.45, 2.3, "liquid_cyan", 0.7)
	for y in [0.8, 1.3, 1.8]:
		k.cyl(filters, "Mesh", 0.43, 0.03, Vector3(0, y, 0), "metal")
	k.block_round(filters, 0.5, 2.5, Vector3(0, 1.25, 0))
	_rack("SampleFreezer", k.at(-3.5, 4.15, 0, 90), 1.5, 2.2, 0.6, "micro")
	_rack("AnalyserRack", k.at(-2.4, 0.95, 0, 180), 1.4, 2.1, 0.55, "micro")
	var swab := k.group("SwabStation", k.at(-3.75, 2.6, 0, 90))
	k.box(swab, "Board", Vector3(1.0, 0.7, 0.05), Vector3(0, 1.55, 0), "white")
	for i in 5:
		k.cyl(swab, "Swab", 0.03, 0.4, Vector3(-0.36 + 0.18 * i, 1.55, 0.06), "accent_micro", Vector3.ZERO, -1.0, 8)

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
	k.marker("POI_Swabs", Vector3(-2.9, 0, -2.6), Vector3(-3.8, 1.5, -2.6))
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
	_sign(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.46, -0.2)), "ЦЕНТРАЛЬНЫЙ МОДУЛЬ", "bridge")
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

	# Силовая колонна, в её лицевой стороне — терминал контуров.
	var core := k.group("PowerCore", k.at(0, 7.9))
	k.cyl(core, "Foot", 1.0, 0.2, Vector3(0, 0.1, 0), "hull_dark", Vector3.ZERO, -1.0, 8)
	k.cyl(core, "Column", 0.6, 3.2, Vector3(0, 1.6, 0), "hull_mid", Vector3.ZERO, -1.0, 8)
	for y in [0.55, 0.85, 2.3, 2.6, 2.9]:
		k.ring(core, "Coil", 0.68, 0.09, Vector3(0, y, 0), "copper")
	k.powered(k.ring(core, "Pulse", 0.64, 0.05, Vector3(0, 1.55, 0), "glow_tech"))
	for i in 6:
		var dir := Vector3(cos(i * PI / 3 + 0.5), 0, sin(i * PI / 3 + 0.5))
		k.pipe(core, "Cable", [dir * 0.5 + Vector3(0, 3.0, 0), dir * 1.1 + Vector3(0, 3.12, 0), dir * 2.5 + Vector3(0, 3.18, 0)], 0.05, "cable" if i % 2 else "accent_tech")
	k.block_round(core, 0.85, 3.3, Vector3(0, 1.65, 0))
	_terminal("ElectricityTerminal", k.at(0, 6.75), "electricity", "PuzzleElectricity", "tech", true)

	for side in [-1.0, 1.0]:
		_cabinet("CabinetCore", k.at(2.95 * side, 7.7, 0, -90 * side), 1.9, 2.3, 0.42)
	var panel := k.group("DistributionPanel", k.at(0, 10.35))
	k.box(panel, "Body", Vector3(2.9, 2.2, 0.35), Vector3(0, 1.25, 0), "hull_dark")
	for i in 5:
		k.box(panel, "Breaker", Vector3(0.36, 0.7, 0.08), Vector3(-1.1 + 0.55 * i, 1.6, 0.2), "hull_light")
		k.box(panel, "Lever", Vector3(0.08, 0.34, 0.12), Vector3(-1.1 + 0.55 * i, 1.6 + 0.12 * (1 if i % 2 else -1), 0.3), "accent_tech")
		k.cyl(panel, "Lamp", 0.05, 0.04, Vector3(-1.1 + 0.55 * i, 2.1, 0.2), "glow_tech", Vector3(90, 0, 0), -1.0, 12)
		k.pipe(panel, "Feed", [Vector3(-1.1 + 0.55 * i, 1.2, 0.2), Vector3(-1.1 + 0.55 * i, 0.5, 0.24), Vector3(-1.1 + 0.4 * i, 0.15, 0.2)], 0.03, "cable")
	k.block(panel, Vector3(2.9, 2.35, 0.5), Vector3(0, 1.17, 0))
	for side in [-1.0, 1.0]:
		_fan(k.at(2.28 * side, 9.6, 1.75, -42 * side), 0.62)
		k.pipe(k.group("Duct", Transform3D.IDENTITY), "Duct", [Vector3(0.75 * side, 2.42, -0.4), Vector3(0.75 * side, 2.42, -AISLE)], 0.11, "metal")
	var floor_cables := k.group("FloorCables", Transform3D.IDENTITY)
	for i in 3:
		k.pipe(floor_cables, "Cable", [Vector3(-0.9 + 0.09 * i, 0.03, -4.4), Vector3(-1.5 + 0.1 * i, 0.03, -6.3), Vector3(-1.45 + 0.1 * i, 0.03, -9.0), Vector3(-0.7 + 0.1 * i, 0.03, -10.1)], 0.028, "cable")

	k.strip("Normal", Vector3(0, 2.55, -0.6), Vector3(0, 2.55, -4.0), 0.1)
	for side in [-1.0, 1.0]:
		k.strip("Normal", Vector3(1.9 * side, 3.22, -6.6), Vector3(1.9 * side, 3.22, -8.8), 0.12)
	k.lamp("Normal", "Aisle", Vector3(0, 2.2, -2.2), AMBER, 1.1, 4.5)
	k.lamp("Normal", "Core", Vector3(0, 2.7, -6.2), AMBER, 1.7, 6.0, true)
	k.lamp("Normal", "Back", Vector3(0, 2.6, -9.6), AMBER, 1.0, 4.0)
	# Аварийный свет здесь самый заметный: маячки, красный зал, рабочий терминал.
	for side in [-1.0, 1.0]:
		k.strip("Emergency", Vector3(1.24 * side, 2.2, -0.3), Vector3(1.24 * side, 2.2, -4.4), 0.06)
		k.strip("Emergency", Vector3(1.75 * side, 3.1, -4.8), Vector3(3.05 * side, 3.1, -6.6), 0.1)
	k.lamp("Emergency", "Aisle", Vector3(0, 2.1, -2.4), ALARM, 1.1, 4.5)
	k.lamp("Emergency", "Core", Vector3(0, 2.9, -5.4), ALARM, 1.8, 6.5, true)
	k.lamp("Emergency", "Terminal", Vector3(0, 1.9, -5.9), AMBER, 1.6, 3.0)
	k.zone(Vector3(0, 1.5, -5.4), Vector3(5.6, 3.0, 9.4))
	k.marker("Cam_Electricity", Vector3(-1.5, 2.1, -5.2), Vector3(0.2, 1.4, -7.2))
	k.marker("Cam_TechEntrance", Vector3(0.45, 2.1, -0.4), Vector3(-0.1, 1.2, -7.0))
	k.marker("POI_Ventilation", Vector3(1.6, 0, -9.0), Vector3(2.3, 1.7, -9.6))
	k.marker("POI_ServiceNiche", Vector3(0.6, 0, -2.6), Vector3(2.4, 1.0, -2.6))
	k.save("modules/tech_module.tscn")


## Ниша обслуживания справа в проходе: инструменты и трубопровод.
func _tech_niche() -> void:
	k.frame = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(1.3, 0, -2.6))
	var section := PackedVector2Array([Vector2(-0.7, 0), Vector2(0.7, 0), Vector2(0.7, 2.3), Vector2(-0.7, 2.3)])
	k.tube("Niche", section, [[0.0, 0.0], [1.0, 0.0]], _skin("floor", "hull_industrial", "hull_industrial", section), {}, {}, [false, false], false)
	k.surface("NicheEnd", Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.0)), section, "hull_dark", Vector2i(1, 2))
	var tools := k.group("ToolWall", k.at(0, 0.95))
	for i in 3:
		k.pipe(tools, "Pipe", [Vector3(-0.45 + 0.2 * i, 0, 0.1), Vector3(-0.45 + 0.2 * i, 2.3, 0.1)], 0.05, ["copper", "metal", "accent_tech"][i])
	k.box(tools, "ToolCase", Vector3(0.5, 0.36, 0.2), Vector3(0.38, 1.2, 0.1), "handrail")
	k.ring(tools, "ValveWheel", 0.14, 0.02, Vector3(-0.25, 1.1, 0.2), "accent_tech", Vector3(90, 0, 0))
	k.frame = Transform3D.IDENTITY


func _cabinet(nm: String, xf: Transform3D, w: float, h: float, depth: float) -> void:
	var g := k.group(nm, xf)
	k.box(g, "Body", Vector3(w, h, depth), Vector3(0, h * 0.5, 0), "hull_dark")
	var doors := maxi(1, roundi(w / 0.6))
	for i in doors:
		var x := -w * 0.5 + w / doors * (i + 0.5)
		k.box(g, "Door", Vector3(w / doors - 0.05, h - 0.16, 0.04), Vector3(x, h * 0.5, depth * 0.5), "hull_industrial" if k.rng.randf() < 0.6 else "hull_mid")
		k.box(g, "Warning", Vector3(0.2, 0.2, 0.02), Vector3(x, h * 0.68, depth * 0.5 + 0.03), "handrail", Vector3(0, 0, 45))
		for n in 3:
			k.box(g, "Slot", Vector3(w / doors * 0.5, 0.02, 0.02), Vector3(x, 0.3 + 0.07 * n, depth * 0.5 + 0.03), "rubber")
		k.box(g, "Led", Vector3(0.12, 0.03, 0.02), Vector3(x, h * 0.86, depth * 0.5 + 0.03), "glow_tech")
	k.block(g, Vector3(w, h, depth + 0.06), Vector3(0, h * 0.5, 0.0))


func _fan(xf: Transform3D, r: float) -> void:
	var g := k.group("VentFan", xf)
	k.ring(g, "Rim", r, 0.07, Vector3.ZERO, "metal", Vector3(90, 0, 0))
	k.cyl(g, "Back", r, 0.04, Vector3(0, 0, -0.1), "rubber", Vector3(90, 0, 0))
	k.cyl(g, "Axle", 0.12, 0.14, Vector3.ZERO, "accent_tech", Vector3(90, 0, 0))
	for i in 5:
		k.box(g, "Blade", Vector3(0.2, r * 0.82, 0.02), Basis(Vector3.BACK, TAU * i / 5) * Vector3(0, r * 0.5, -0.02), "hull_mid", Vector3(0, 25, 72.0 * i))


# =============================================================== переходы
func _passage_bridge() -> void:
	k.begin("PassageBridge", "")
	const LENGTH := 5.0
	var section := _octagon(1.35, 2.75)
	k.tube("Tube", section, [[0.0, 0.0], [LENGTH * 0.5, 0.0], [LENGTH, 0.0]], _skin("floor", "hull_mid", "hull_light", section), {}, {}, [true, true])
	_bulkheads(section, LENGTH, 0.0, "hull_light")
	_hatch_leaf(1.15, -1.24, 0.0, "bridge")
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
					k.box(truss, "Cell", Vector3(5.5, 0.1, 0.06), Vector3(x, 0, wing * (3.4 + 2.9 * line)), "metal")
	k.bar(truss, "Mast", Vector3(0, -5.2, -1.8), Vector3(0, 0, 0), 0.5, 0.5, "hull_mid")
	# Антенна связи видна из рубки слева от терминала.
	var dish := k.add(k.root, Node3D.new(), "CommsDish") as Node3D
	dish.position = Vector3(-8.5, 2.2, -22.5)
	dish.rotation_degrees = Vector3(-38, 28, 0)
	k.cyl(dish, "Bowl", 0.4, 0.9, Vector3(0, 0, 0), "white", Vector3.ZERO, 2.1, 32)
	k.cyl(dish, "Feed", 0.05, 1.6, Vector3(0, 1.1, 0), "metal")
	k.ball(dish, "Horn", 0.18, Vector3(0, 1.9, 0), "foil")
	k.bar(dish, "Arm", Vector3(0, -0.4, 0), Vector3(2.2, -3.6, 1.2), 0.22, 0.22, "metal")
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
	var host := CanvasLayer.new()
	host.layer = 40
	host.set_script(load(DIR + "scripts/puzzle_host.gd"))
	k.add(root, host, "PuzzleHost")
	var glitch := CanvasLayer.new()
	glitch.layer = 50
	k.add(root, glitch, "Glitch")
	var effect := ShaderMaterial.new()
	effect.shader = load("res://chapters/euphrosyne/shaders/glitch.gdshader")
	effect.set_shader_parameter("glyph_atlas", load("res://chapters/intro/belarusian_glyphs.png"))
	var overlay := ColorRect.new()
	overlay.material = effect
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.add(glitch, overlay, "Overlay")
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_instance(root, "HUD", "scripts/hud.tscn")
	k.save("marina.tscn")


func _instance(parent: Node, nm: String, file: String, xf := Transform3D.IDENTITY) -> void:
	var node := (load(DIR + file) as PackedScene).instantiate()
	if node is Node3D:
		node.transform = xf
	k.add(parent, node, nm)
