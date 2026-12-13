extends SceneTree
## Сборщик блокинга отдельных предметов станции (props/). Формы — prop_kit.gd.
##
##   GODOT --headless --path . --script res://chapters/marina/tools/build_props.gd -- incubator jar_culture
##   GODOT --headless --path . --script res://chapters/marina/tools/build_props.gd -- all
##
## Перезаписывает props/blockout/<имя>.scn (временная геометрия). Сама сцена
## предмета props/<имя>.tscn создаётся только если её нет: всё, что в неё
## добавили руками (готовую модель, коллизию), сборщик не трогает.
## «-- reset <имя>» пересоздаёт и её.

const Kit := preload("res://chapters/marina/tools/prop_kit.gd")
const DIR := "res://chapters/marina/"
const PROPS := DIR + "props/"

## Слой 1 останавливает игрока и камеру, слой 2 (низкая мебель) — только игрока.
const SOLID := 1
const LOW := 2

## имя → [слой, [форма, размер, центр, поворот по Y]...]; форма "cyl": размер = (радиус, высота).
const COLLISION := {
	"comms_terminal": [LOW, ["box", Vector3(1.0, 1.16, 0.74), Vector3(0, 0.58, -0.04), 0.0],
		["box", Vector3(1.0, 1.16, 0.74), Vector3(-1.02, 0.58, 0.28), 35.0], ["box", Vector3(1.0, 1.16, 0.74), Vector3(1.02, 0.58, 0.28), -35.0]],
	"lab_terminal_bio": [SOLID, ["box", Vector3(1.0, 1.95, 0.66), Vector3(0, 0.975, 0.02), 0.0]],
	"lab_terminal_micro": [SOLID, ["box", Vector3(1.0, 1.95, 0.66), Vector3(0, 0.975, 0.02), 0.0]],
	"electrical_panel": [SOLID, ["box", Vector3(1.18, 2.1, 0.64), Vector3(0, 1.05, 0), 0.0],
		["box", Vector3(0.06, 1.62, 0.54), Vector3(-0.73, 1.0, 0.5), -40.0], ["box", Vector3(0.06, 1.62, 0.54), Vector3(0.73, 1.0, 0.5), 40.0]],
	"separator": [SOLID, ["box", Vector3(5.6, 2.95, 1.05), Vector3(0, 1.475, 0), 0.0]],
	"bioreactor": [SOLID, ["cyl", Vector2(1.12, 1.15), Vector3(0, 0.575, 0), 0.0], ["cyl", Vector2(0.86, 3.6), Vector3(0, 1.8, 0), 0.0]],
	"filter_tank": [SOLID, ["cyl", Vector2(0.46, 2.0), Vector3(0, 1.0, 0), 0.0]],
	"sample_storage": [SOLID, ["box", Vector3(2.8, 2.2, 0.6), Vector3(0, 1.1, 0), 0.0]],
	"spacesuit_booth": [SOLID, ["box", Vector3(1.3, 2.35, 0.75), Vector3(0, 1.175, 0.04), 0.0]],
	"instrument_rack": [SOLID, ["box", Vector3(1.2, 2.3, 0.64), Vector3(0, 1.15, 0.07), 0.0]],
	"cargo_rack": [SOLID, ["box", Vector3(1.25, 2.3, 0.64), Vector3(0, 1.15, 0.07), 0.0]],
	"crew_lockers": [SOLID, ["box", Vector3(1.4, 2.05, 0.56), Vector3(0, 1.025, 0.05), 0.0]],
	"incubator": [SOLID, ["box", Vector3(1.1, 1.9, 0.74), Vector3(0, 0.95, 0.02), 0.0]],
	"sample_freezer": [SOLID, ["box", Vector3(1.15, 2.1, 0.78), Vector3(0, 1.05, 0.02), 0.0]],
	"monitor_desk": [LOW, ["box", Vector3(2.4, 1.0, 0.88), Vector3(0, 0.5, 0.02), 0.0]],
	"pilot_console": [LOW, ["box", Vector3(1.35, 1.1, 0.76), Vector3(0, 0.55, 0), 0.0]],
	"station_map": [LOW, ["cyl", Vector2(1.0, 1.0), Vector3(0, 0.5, 0), 0.0]],
	"jar_culture": [], "flask_tall": [], "jar_sealed": [],
}

var k := Kit.new()
var reset := false


func _init() -> void:
	var recipes := {}
	for nm: String in COLLISION:
		recipes[nm] = Callable(self, "_" + nm)
	var names := OS.get_cmdline_user_args()
	if "reset" in names:
		reset = true
		names.remove_at(names.find("reset"))
	if names.is_empty():
		print("Укажите предметы после «--»: all или ", " ".join(recipes.keys()))
		quit(1)
		return
	if "all" in names:
		names = PackedStringArray(recipes.keys())
	DirAccess.make_dir_recursive_absolute(PROPS + "blockout")
	_materials()
	# Сначала колбы: полка с образцами собирается из готовых сцен.
	for pass_jars: bool in [true, false]:
		for nm in names:
			if ("jar" in nm or "flask" in nm) == pass_jars:
				k.begin()
				recipes[nm].call()
				var info := k.save(PROPS + "blockout/%s.scn" % nm)
				_wrap(nm)
				var b: AABB = info.box
				print("%-20s частей %2d  треугольников %6d  %.2f × %.2f × %.2f  z %.2f…%.2f" % [nm, info.parts, info.tris, b.size.x, b.size.y, b.size.z, b.position.z, b.end.z])
	if "all" in OS.get_cmdline_user_args():
		_gallery()
	quit()


## Сцена предмета: корень, в нём Blockout (заменяется моделью) и Collision.
func _wrap(nm: String) -> void:
	var path := PROPS + nm + ".tscn"
	if FileAccess.file_exists(path) and not reset:
		return
	var root := Node3D.new()
	root.name = nm.to_pascal_case()
	_instance(root, root, "Blockout", "blockout/%s.scn" % nm)
	if nm == "sample_storage":
		_fill_storage(root)
	if not COLLISION[nm].is_empty():
		var body := StaticBody3D.new()
		body.name = "Collision"
		body.collision_layer = COLLISION[nm][0]
		body.collision_mask = 0
		root.add_child(body)
		body.owner = root
		for spec: Array in COLLISION[nm].slice(1):
			var node := CollisionShape3D.new()
			node.name = "Shape"
			if spec[0] == "box":
				node.shape = BoxShape3D.new()
				node.shape.size = spec[1]
			else:
				node.shape = CylinderShape3D.new()
				node.shape.radius = spec[1].x
				node.shape.height = spec[1].y
			node.transform = Kit.pose(spec[2], Vector3(0, spec[3], 0))
			body.add_child(node, true)
			node.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	var err := ResourceSaver.save(scene, path)
	if err != OK:
		push_error("%s: %s" % [path, error_string(err)])
	root.free()


func _instance(root: Node, parent: Node, nm: String, file: String, xf := Transform3D.IDENTITY) -> void:
	var scene: PackedScene = ResourceLoader.load(PROPS + file, "", ResourceLoader.CACHE_MODE_REPLACE)
	var node: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	node.name = nm
	node.transform = xf
	parent.add_child(node, true)
	node.owner = root


## Колбы на полках — экземпляры своих сцен: замена одной меняет все сразу.
func _fill_storage(root: Node3D) -> void:
	var jars := Node3D.new()
	jars.name = "Jars"
	root.add_child(jars)
	jars.owner = root
	var order := [["jar_culture", "flask_tall", "jar_sealed", "jar_culture", "", "flask_tall"],
		["jar_sealed", "jar_culture", "", "flask_tall", "jar_sealed", "jar_culture"],
		["flask_tall", "", "jar_culture", "jar_sealed", "flask_tall", "jar_sealed"]]
	for row in 3:
		for i in 6:
			var nm: String = order[row][i]
			if nm != "":
				_instance(root, jars, nm.to_pascal_case(), nm + ".tscn", Kit.pose(Vector3(-1.15 + 0.46 * i, 0.445 + 0.62 * row, 0.02), Vector3(0, [-14, 8, 20, -6][(i + row) % 4], 0)))


## Все предметы в ряд: посмотреть блокинг и примерить новую модель к соседям.
func _gallery() -> void:
	var root := Node3D.new()
	root.name = "PropsGallery"
	var x := 0.0
	var row := 0
	for nm: String in COLLISION:
		if nm == "separator" or nm == "sample_storage":
			row += 1
			x = 0.0
		var wide: float = {"separator": 5.8, "comms_terminal": 3.4, "electrical_panel": 2.2, "sample_storage": 3.0, "bioreactor": 2.6, "monitor_desk": 2.6, "station_map": 2.6}.get(nm, 1.6 if "jar" not in nm and "flask" not in nm else 0.6)
		_instance(root, root, nm.to_pascal_case(), nm + ".tscn", Kit.pose(Vector3(x + wide * 0.5, 0, row * 4.0)))
		x += wide
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	root.add_child(sun)
	sun.owner = root
	var world := WorldEnvironment.new()
	world.name = "Environment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.72, 0.73, 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	world.environment = env
	root.add_child(world)
	world.owner = root
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.transform = Transform3D(Basis.from_euler(Vector3(-0.35, 0, 0)), Vector3(7, 7.0, 19))
	root.add_child(camera)
	camera.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, PROPS + "props_gallery.tscn")
	root.free()


# =============================================================== материалы
## Создаются один раз; существующие файлы не перезаписываются.
func _paint(nm: String, color: Color, rough := 0.7, metal := 0.0, glow := 0.0, priority := 0) -> void:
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
	m.render_priority = priority
	ResourceSaver.save(m, path)


func _materials() -> void:
	_paint("frame_blue", Color(0.27, 0.35, 0.44), 0.6)
	_paint("navy", Color(0.1, 0.14, 0.21), 0.6)
	_paint("metal_dark", Color(0.24, 0.26, 0.29), 0.5, 0.3)
	_paint("cream", Color(0.82, 0.79, 0.71), 0.65)
	_paint("cloth_white", Color(0.84, 0.83, 0.79), 0.95)
	_paint("cloth_beige", Color(0.7, 0.64, 0.53), 0.95)
	_paint("cloth_blue", Color(0.16, 0.28, 0.46), 0.95)
	_paint("strap", Color(0.17, 0.2, 0.25), 0.9)
	_paint("paper", Color(0.9, 0.87, 0.78), 0.9)
	_paint("frost", Color(0.93, 0.97, 1.0), 0.95)
	_paint("lever", Color(0.86, 0.38, 0.1), 0.5)
	_paint("tag_red", Color(0.8, 0.25, 0.18), 0.7)
	_paint("tag_yellow", Color(0.88, 0.7, 0.22), 0.7)
	_paint("tag_green", Color(0.36, 0.66, 0.36), 0.7)
	_paint("tag_blue", Color(0.28, 0.5, 0.72), 0.7)
	_paint("lamp_on", Color(1.0, 0.82, 0.42), 0.4, 0.0, 2.4)
	_paint("lamp_off", Color(0.07, 0.07, 0.08), 0.25)
	_paint("image_blue", Color(0.12, 0.42, 0.56), 0.3, 0.0, 0.55)
	_paint("image_green", Color(0.12, 0.42, 0.27), 0.3, 0.0, 0.55)
	_paint("image_amber", Color(0.6, 0.28, 0.06), 0.3, 0.0, 0.6)
	_paint("image_violet", Color(0.32, 0.2, 0.5), 0.3, 0.0, 0.6)
	# Рисуется после жидкости, иначе комки культуры в ней не видны.
	_paint("culture", Color(0.62, 0.86, 0.3, 0.8), 0.6, 0.0, 0.35, 1)
	_paint("sediment", Color(0.72, 0.68, 0.56), 0.95)


# ============================================================ общие приёмы
## Профиль корпуса пульта (z, y), вытянутый на ширину w.
func _hull(material: String, profile: Array, w: float, taper := 0.0, bevel := 0.012) -> void:
	k.prism(material, PackedVector2Array(profile), w, Kit.pose(Vector3.ZERO, Vector3(0, -90, 0)), bevel, taper)


## Жидкость в колбе: тусклая всегда, светящаяся гаснет без питания.
func _liquid(material: String, r: float, y0: float, y1: float, at := Vector3.ZERO, part := "LiquidLit") -> void:
	k.use("LiquidIdle")
	k.cyl("liquid_idle", r * 0.98, y1 - y0, at + Vector3(0, (y0 + y1) * 0.5, 0), Vector3.ZERO, -1.0, 28)
	k.use(part, Vector3.ZERO, Vector3.ZERO, "", true)
	k.cyl(material, r, y1 - y0, at + Vector3(0, (y0 + y1) * 0.5, 0), Vector3.ZERO, -1.0, 28)


func _bubbles(r: float, y0: float, y1: float, count: int, size := 0.02, at := Vector3.ZERO) -> void:
	for i in count:
		var a := i * 2.4
		var s := size * (0.6 + 0.35 * (i % 3))
		k.ball("glass_tank", Vector3.ONE * s * 2.0, at + Vector3(sin(a) * r * 0.75, lerpf(y0, y1, (i + 0.5) / count), absf(cos(a)) * r * 0.75), Vector3.ZERO, 1.0, 8)


# =========================================================== рабочие места
func _comms_terminal() -> void:
	var low := Vector2(0.33, 0.78)
	var bend := Vector2(0.1, 0.85)
	var top := Vector2(-0.24, 1.14)
	var sections := [["SectionCenter", Vector3.ZERO, 0.0], ["SectionLeft", Vector3(-0.985, 0, 0.31), 35.0], ["SectionRight", Vector3(0.985, 0, 0.31), -35.0]]
	for i in 3:
		var nm: String = sections[i][0]
		var taper := tan(deg_to_rad(17.5))
		k.use(nm, sections[i][1], Vector3(0, sections[i][2], 0))
		_hull("hull_mid", [Vector2(-0.4, 0.06), Vector2(0.06, 0.06), Vector2(0.06, 0.62), Vector2(-0.4, 0.62)], 1.16, 0.0)
		_hull("hull_light", [Vector2(-0.42, 0.6), Vector2(0.1, 0.6), Vector2(0.33, 0.68), low, bend, top, Vector2(-0.42, 1.14)], 0.98, taper)
		k.box("accent_bridge", Vector3(1.0, 0.11, 0.5), Vector3(0, 0.12, -0.17))
		k.box("metal_dark", Vector3(1.04, 0.07, 0.58), Vector3(0, 0.035, -0.16))
		k.panel("frame_blue", 0.8, 0.4, Vector3(0, 0.39, 0.063))
		k.rail(Vector3(-0.38, 0.725, 0.335), Vector3(0.38, 0.725, 0.335), Vector3(0, 0.0, 0.06), 0.017)
		k.tf = Kit.slope(bend, top)
		k.screen(0.46, 0.28, Vector3(0.0, 0.0, 0.012), Vector3.ZERO, 0.03)
		k.knob(-0.345, 0.075, 0.042)
		k.knob(-0.345, -0.075, 0.042)
		k.bolts(0.92, 0.38, Vector3(0, 0, 0.004), Vector3.ZERO, 0.009)
		if i == 2:
			k.slab("navy", Vector3(0.1, 0.13, 0.012), 0.02, Vector3(0.37, 0.09, 0.006))
			k.key("hull_mid", 0.37, -0.09, 0.07, 0.07)
		else:
			for s in 4:
				k.rocker(0.335 + 0.065 * (s % 2), 0.07 - 0.12 * (s / 2), 0.036, 0.07, s != 1)
		k.tf = Kit.slope(low, bend)
		if i == 0:
			k.keyboard(0.36, 0.16, -0.2, 0.0, 9, 3)
			for c in 6:
				k.key(["glow_bridge", "hull_mid", "navy", "hull_mid", "hull_mid", "hull_mid"][c], 0.1 + 0.1 * (c % 3), 0.04 - 0.085 * (c / 3), 0.07, 0.05)
		else:
			for s in 4:
				k.toggle(-0.34 + 0.07 * s, 0.0, s % 3 != 0)
			k.cyl("glow_bridge", 0.026, 0.02, Vector3(0.03, 0, 0.01), Vector3(90, 0, 0))
			k.key("hull_mid", 0.22, 0.0, 0.17, 0.11, 0.024)
		for foot: float in ([] if i == 0 else [-0.22, 0.22]):
			k.use(nm)
			k.foot_loop(foot, 0.31)
		# Терминал связи работает и при аварии, поэтому экраны не гаснут.
		k.use("Screen" + nm.trim_prefix("Section"), Vector3.ZERO, Vector3.ZERO, nm)
		k.tf = Kit.slope(bend, top)
		k.glow("image_blue", 0.45, 0.27, Vector3(0, 0, 0.014))
		k.graph("glow_bridge", 0.45, 0.27, Vector3(0, 0, 0.014), Vector3.ZERO, i * 2.0)
	for side: float in [-1.0, 1.0]:      # наружные боковины
		k.use("SectionRight" if side > 0.0 else "SectionLeft")
		k.box("hull_light", Vector3(0.03, 0.6, 0.5), Vector3(0.58 * side, 0.33, -0.17))
		k.panel("hull_mid", 0.36, 0.42, Vector3(0.598 * side, 0.36, -0.17), Vector3(0, 90 * side, 0))
		k.vents(0.12, 0.03, 4, Vector3(0.612 * side, 0.24, -0.1), Vector3(0, 90 * side, 0))
	k.use("Microphone", Vector3(1.22, 1.08, 0.02))
	k.cyl("metal_dark", 0.03, 0.04, Vector3(0, 0.0, 0))
	k.tube("metal_dark", [Vector3.ZERO, Vector3(0.02, 0.2, 0), Vector3(-0.06, 0.34, 0.06), Vector3(-0.16, 0.38, 0.12)], 0.009, 0.1)
	k.ball("rubber", Vector3(0.06, 0.06, 0.1), Vector3(-0.19, 0.39, 0.14), Vector3(10, -50, 0))
	k.use("Headset", Vector3(1.6, 0.92, 0.5), Vector3(0, 55, 0))
	k.tube("metal_dark", Kit.arc(Vector3(0, 0.02, 0), 0.1, 10, 170, 10), 0.014)
	for side: float in [-1.0, 1.0]:
		k.cyl("frame_blue", 0.065, 0.045, Vector3(0.1 * side, -0.04, 0), Vector3(0, 0, 90))
		k.cyl("rubber", 0.055, 0.03, Vector3(0.07 * side, -0.04, 0), Vector3(0, 0, 90))
	k.tube("metal_dark", [Vector3(0, 0.12, 0), Vector3(0, 0.15, -0.04), Vector3(-0.02, 0.13, -0.12)], 0.01)
	# Мачта, вилка и рама; кольца сигнала — отдельные узлы, их можно вращать.
	k.use("Mast")
	k.flange(0.17, 0.05, Vector3(0, 1.165, -0.33), 6, "metal_dark", 0.014)
	k.cyl("metal_dark", 0.085, 0.3, Vector3(0, 1.32, -0.33))
	k.cyl("metal", 0.105, 0.11, Vector3(0, 1.47, -0.33))
	k.tube("metal_dark", Kit.arc(Vector3(0, 2.22, -0.33), 0.76, 180, 360, 24), 0.033)
	for side: float in [-1.0, 1.0]:
		k.cyl("metal_dark", 0.05, 0.1, Vector3(0.74 * side, 2.22, -0.33), Vector3(0, 0, 90))
	k.tube("cable", [Vector3(-0.2, 1.54, -0.33), Vector3(-0.24, 1.3, -0.33), Vector3(-0.1, 1.18, -0.33)], 0.012, 0.1)
	k.use("SignalRing", Vector3(0, 2.22, -0.33))
	k.flat_ring("metal", 0.69, 0.625, 0.07, Vector3.ZERO, Vector3.ZERO, 44)
	for y: float in [-1.0, 1.0]:
		k.cyl("metal_dark", 0.025, 0.08, Vector3(0, 0.6 * y, 0))
	for layer: Array in [["LayerA", 0.55, Vector3(0, 62, 0)], ["LayerB", 0.5, Vector3(66, 0, 8)], ["LayerC", 0.43, Vector3(-38, -42, 0)]]:
		k.use(layer[0], Vector3.ZERO, layer[2], "SignalRing")
		k.flat_ring("metal", layer[1], layer[1] - 0.035, 0.05, Vector3.ZERO, Vector3.ZERO, 40)
		k.flat_ring("glow_bridge", layer[1] - 0.034, layer[1] - 0.046, 0.034, Vector3.ZERO, Vector3.ZERO, 40)
	k.use("Core", Vector3.ZERO, Vector3.ZERO, "SignalRing")
	k.ball("light_panel", Vector3.ONE * 0.2, Vector3.ZERO)


func _lab_terminal_bio() -> void:
	_lab_base("accent_bio")
	k.use("Console")
	k.tf = Kit.slope(Vector2(0.08, 0.98), Vector2(-0.2, 1.19))
	k.screen(0.36, 0.22, Vector3(0, 0, 0.012), Vector3.ZERO, 0.028)
	for x: float in [-0.335, 0.335]:
		k.knob(x, 0.07, 0.042)
		k.knob(x, -0.075, 0.042)
	k.tf = Kit.slope(Vector2(0.36, 0.89), Vector2(0.08, 0.98))
	k.keyboard(0.5, 0.2, -0.15, 0.0, 12, 4)
	for i in 6:
		k.key("frame_blue", 0.155 + 0.045 * (i % 3), 0.06 - 0.045 * (i / 3), 0.036, 0.034, 0.016)
	k.cyl("glow_bio", 0.03, 0.02, Vector3(0.17, -0.07, 0.01), Vector3(90, 0, 0))
	k.slab("metal_dark", Vector3(0.1, 0.15, 0.02), 0.02, Vector3(0.36, -0.01, 0.01))
	k.box("rubber", Vector3(0.05, 0.1, 0.02), Vector3(0.36, -0.01, 0.018))
	k.box("metal", Vector3(0.05, 0.03, 0.06), Vector3(0.36, 0.02, 0.045))
	k.use("Console")
	k.note(0.13, 0.2, Vector3(0.456, 0.83, 0.1), Vector3(0, 90, 4))
	# Голова на боковом шарнире.
	k.use("Head", Vector3(0, 1.585, -0.1), Vector3(-5, 0, 0))
	k.slab("hull_light", Vector3(1.0, 0.7, 0.34), 0.07, Vector3(0, 0, -0.02))
	k.frame("hull_light", Vector3(1.0, 0.7, 0.1), 0.07, 0.07, Vector3(0, 0, 0.19))
	k.screen(0.72, 0.46, Vector3(0, 0, 0.17), Vector3.ZERO, 0.055)
	k.bolts(0.92, 0.62, Vector3(0, 0, 0.243))
	k.use("Arm")
	k.cyl("frame_blue", 0.13, 0.05, Vector3(0.52, 1.6, -0.14), Vector3(0, 0, 90))
	k.cyl("frame_blue", 0.085, 0.07, Vector3(0.575, 1.6, -0.14), Vector3(0, 0, 90))
	k.box("frame_blue", Vector3(0.05, 0.46, 0.13), Vector3(0.575, 1.38, -0.14))
	k.slab("frame_blue", Vector3(0.24, 0.32, 0.09), 0.03, Vector3(0.5, 1.05, -0.14), Vector3(0, 90, 0))
	k.cyl("metal", 0.05, 0.02, Vector3(0.55, 1.03, -0.14), Vector3(0, 0, 90))
	k.cyl("navy", 0.2, 0.05, Vector3(0, 1.22, -0.14))
	k.box("navy", Vector3(0.16, 0.06, 0.16), Vector3(-0.33, 1.22, -0.16))
	k.tube("cable", [Vector3(0.48, 1.45, -0.28), Vector3(0.62, 1.4, -0.26), Vector3(0.6, 1.2, -0.28), Vector3(0.45, 1.12, -0.28)], 0.012, 0.08)
	k.use("ScreensLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.tf = Kit.slope(Vector2(0.08, 0.98), Vector2(-0.2, 1.19))
	k.glow("image_green", 0.35, 0.21, Vector3(0, 0, 0.014))
	k.graph("glow_bio", 0.35, 0.21, Vector3(0, 0, 0.014))
	k.tf = Kit.pose(Vector3(0, 1.585, -0.1), Vector3(-5, 0, 0))
	_lab_image("image_green", "glow_bio", 0.71, 0.45)


func _lab_terminal_micro() -> void:
	_lab_base("accent_micro")
	k.use("Console")
	k.tf = Kit.slope(Vector2(0.08, 0.98), Vector2(-0.2, 1.19))
	for i in 3:
		k.rocker(-0.14 + 0.075 * i, 0.03, 0.046, 0.1, i != 1)
	k.slab("hull_mid", Vector3(0.16, 0.12, 0.01), 0.015, Vector3(0.13, 0.03, 0.004))
	for i in 2:
		k.key("hull_light", 0.14, 0.055 - 0.05 * i, 0.08, 0.034)
	for i in 4:
		k.key("frame_blue", 0.28 + 0.065 * (i % 2), 0.06 - 0.06 * (i / 2), 0.055, 0.05)
	k.knob(-0.34, 0.06, 0.044)
	k.knob(-0.34, -0.09, 0.044)
	k.tf = Kit.slope(Vector2(0.36, 0.89), Vector2(0.08, 0.98))
	k.knob(-0.34, 0.03, 0.044)
	k.keyboard(0.66, 0.22, 0.07, 0.0, 15, 4)
	k.use("Console")
	k.note(0.13, 0.21, Vector3(-0.456, 0.95, -0.1), Vector3(0, -90, -3))
	k.slab("tag_yellow", Vector3(0.13, 0.22, 0.012), 0.01, Vector3(-0.46, 0.82, 0.14), Vector3(0, -90, 0))
	k.note(0.11, 0.17, Vector3(-0.468, 0.81, 0.14), Vector3(0, -90, 3))
	k.box("metal_dark", Vector3(0.02, 0.03, 0.06), Vector3(-0.47, 0.92, 0.14))
	# Голова в раме с зажимами, ручки и световые полосы по бокам экрана.
	k.use("Head", Vector3(0, 1.6, -0.1), Vector3(-5, 0, 0))
	k.slab("hull_light", Vector3(0.98, 0.66, 0.26), 0.09, Vector3(0, 0, 0))
	k.slab("frame_blue", Vector3(0.82, 0.52, 0.02), 0.04, Vector3(0, 0, 0.135))
	k.screen(0.6, 0.42, Vector3(0, 0, 0.15), Vector3.ZERO, 0.025)
	k.bolts(0.88, 0.56, Vector3(0, 0, 0.134))
	for x: float in [-1.0, 1.0]:
		k.slab("screen_off", Vector3(0.03, 0.34, 0.012), 0.014, Vector3(0.37 * x, 0, 0.146))
		k.rail(Vector3(0.49 * x, -0.17, -0.02), Vector3(0.49 * x, 0.17, -0.02), Vector3(0.08 * x, 0, 0), 0.02, "metal_dark")
		k.vents(0.1, 0.03, 6, Vector3(0.493 * x, 0, 0.07), Vector3(0, 90 * x, 0))
		for y: float in [-1.0, 1.0]:
			k.box("metal_dark", Vector3(0.1, 0.05, 0.3), Vector3(0.27 * x, 0.335 * y, 0.0))
			k.box("metal_dark", Vector3(0.1, 0.07, 0.03), Vector3(0.27 * x, 0.31 * y, 0.14))
	k.use("Arm")
	k.box("metal_dark", Vector3(0.34, 0.1, 0.22), Vector3(0, 1.23, -0.12))
	k.box("metal_dark", Vector3(0.05, 0.14, 0.2), Vector3(-0.13, 1.25, -0.1))
	k.box("metal_dark", Vector3(0.05, 0.14, 0.2), Vector3(0.13, 1.25, -0.1))
	k.use("ScreensLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.tf = Kit.pose(Vector3(0, 1.6, -0.1), Vector3(-5, 0, 0))
	for x: float in [-1.0, 1.0]:
		k.slab("glow_micro", Vector3(0.02, 0.32, 0.008), 0.01, Vector3(0.37 * x, 0, 0.152))
	_lab_image("image_violet", "glow_micro", 0.59, 0.41, 0.152)


func _lab_base(accent: String) -> void:
	k.use("Base")
	k.slab("metal_dark", Vector3(0.96, 0.72, 0.05), 0.05, Vector3(0, 0.025, 0.0), Vector3(-90, 0, 0))
	k.bolts(0.86, 0.62, Vector3(0, 0.052, 0.0), Vector3(-90, 0, 0), 0.016)
	k.box("navy", Vector3(0.7, 0.24, 0.5), Vector3(0, 0.16, -0.06), Vector3.ZERO, 0.02)
	for x: float in [-0.2, 0.2]:
		k.foot_loop(x, 0.4, 0.16)
	k.use("Column")
	k.box("hull_mid", Vector3(0.68, 0.52, 0.48), Vector3(0, 0.5, -0.06), Vector3.ZERO, 0.02)
	k.box(accent, Vector3(0.13, 0.66, 0.03), Vector3(0, 0.42, 0.185))
	k.slab(accent, Vector3(0.24, 0.13, 0.03), 0.03, Vector3(0, 0.69, 0.19))
	for x: float in [-0.21, 0.21]:
		k.panel("frame_blue", 0.22, 0.42, Vector3(x, 0.5, 0.18))
	for side: float in [-1.0, 1.0]:
		k.panel("hull_mid", 0.36, 0.42, Vector3(0.342 * side, 0.5, -0.06), Vector3(0, 90 * side, 0))
		k.vents(0.12, 0.03, 4, Vector3(0.355 * side, 0.42, 0.0), Vector3(0, 90 * side, 0))
	k.use("Console")
	_hull("hull_light", [Vector2(-0.3, 0.74), Vector2(0.14, 0.74), Vector2(0.36, 0.78), Vector2(0.36, 0.89), Vector2(0.08, 0.98), Vector2(-0.2, 1.19), Vector2(-0.3, 1.19)], 0.9)
	k.rail(Vector3(-0.35, 0.835, 0.36), Vector3(0.35, 0.835, 0.36), Vector3(0, 0, 0.065))
	for side: float in [-1.0, 1.0]:
		k.bolts(0.3, 0.12, Vector3(0.452 * side, 0.85, -0.1), Vector3(0, 90 * side, 0))


## Изображение большого экрана: поле, заголовок, график и строки данных.
func _lab_image(field: String, line: String, w: float, h: float, z := 0.17) -> void:
	k.glow(field, w, h, Vector3(0, 0, z))
	k.box(line, Vector3(w * 0.84, h * 0.05, 0.003), Vector3(0, h * 0.38, z + 0.011), Vector3.ZERO, 0.0)
	k.graph(line, w * 0.62, h * 0.8, Vector3(-w * 0.15, -h * 0.05, z))
	for i in 5:
		k.box(line, Vector3(w * (0.22 - 0.03 * (i % 3)), h * 0.04, 0.003), Vector3(w * 0.31, h * (0.2 - 0.12 * i), z + 0.011), Vector3.ZERO, 0.0)


func _electrical_panel() -> void:
	k.use("Cabinet")
	k.slab("frame_blue", Vector3(1.26, 0.74, 0.1), 0.08, Vector3(0, 0.05, 0), Vector3(-90, 0, 0))
	k.slab("hull_mid", Vector3(1.16, 0.64, 0.1), 0.05, Vector3(0, 0.15, 0), Vector3(-90, 0, 0))
	k.slab("hull_mid", Vector3(1.2, 0.68, 0.15), 0.06, Vector3(0, 1.895, 0), Vector3(-90, 0, 0))
	k.box("hull_mid", Vector3(1.1, 1.64, 0.04), Vector3(0, 1.0, -0.28))
	k.box("frame_blue", Vector3(1.02, 1.64, 0.03), Vector3(0, 1.0, -0.04))
	for side: float in [-1.0, 1.0]:
		k.box("hull_mid", Vector3(0.05, 1.64, 0.58), Vector3(0.53 * side, 1.0, 0.0))
		k.panel("hull_mid", 0.46, 1.4, Vector3(0.557 * side, 1.02, 0), Vector3(0, 90 * side, 0))
		for y: float in [0.5, 1.55]:
			k.vents(0.22, 0.04, 5, Vector3(0.572 * side, y, 0), Vector3(0, 90 * side, 0))
		k.bolts(0.94, 1.5, Vector3(0, 1.0, -0.022))
	k.bolts(1.08, 0.0, Vector3(0, 1.9, 0.343), Vector3.ZERO, 0.016)
	k.rail(Vector3(0.575, 0.96, -0.2), Vector3(0.575, 0.96, 0.2), Vector3(0.09, 0, 0), 0.02)
	k.use("WarningSign", Vector3(0.572, 1.28, 0.06), Vector3(0, 90, 0))
	k.prism("handrail", PackedVector2Array([Vector2(0.075, -0.05), Vector2(0, 0.085), Vector2(-0.075, -0.05)]), 0.008, Transform3D.IDENTITY)
	k.prism("rubber", PackedVector2Array([Vector2(0.012, 0.045), Vector2(-0.022, 0.0), Vector2(-0.002, 0.0), Vector2(-0.012, -0.035), Vector2(0.022, 0.01), Vector2(0.002, 0.01)]), 0.004, Kit.pose(Vector3(0, 0, 0.006)))

	# Рабочее поле мини-игры: 3 × 3 рычага. Рычаги и лампы — отдельные узлы.
	var grid := func(r: int, c: int) -> Vector3: return Vector3(-0.27 + 0.27 * c, 1.36 - 0.28 * r, 0.02)
	k.use("Board")
	k.slab("navy", Vector3(0.86, 0.9, 0.035), 0.03, Vector3(0, 1.1, 0.0))
	k.bolts(0.78, 0.82, Vector3(0, 1.1, 0.02), Vector3.ZERO, 0.014)
	for i in 3:
		k.box("copper", Vector3(0.54, 0.028, 0.012), grid.call(i, 1) + Vector3(0, -0.02, 0.002), Vector3.ZERO, 0.002)
		k.box("copper", Vector3(0.028, 0.6, 0.012), Vector3(-0.27 + 0.27 * i, 1.09, 0.021), Vector3.ZERO, 0.002)
	for r in 3:
		for c in 3:
			var at: Vector3 = grid.call(r, c) + Vector3(0, -0.02, 0)
			k.slab("frame_blue", Vector3(0.15, 0.16, 0.018), 0.018, at + Vector3(0, 0, 0.008))
			k.bolts(0.118, 0.128, at + Vector3(0, 0, 0.02), Vector3.ZERO, 0.007)
			k.cyl("copper", 0.038, 0.05, at + Vector3(0, 0, 0.035), Vector3(0, 0, 90), -1.0, 16)
			for side: float in [-1.0, 1.0]:
				k.cyl("metal_dark", 0.045, 0.014, at + Vector3(0.036 * side, 0, 0.035), Vector3(0, 0, 90), -1.0, 16)
			k.cyl("metal_dark", 0.026, 0.014, at + Vector3(0, 0.125, 0.004), Vector3(90, 0, 0), -1.0, 14)
	const LIT := [[1, 1, 0], [0, 1, 0], [0, 0, 1]]
	for r in 3:
		for c in 3:
			var at: Vector3 = grid.call(r, c) + Vector3(0, -0.02, 0.035)
			var down: bool = r == 2 and c == 1
			k.use("Lever_%d_%d" % [r + 1, c + 1], at, Vector3(150 if down else 35, 0, 0))
			for side: float in [-1.0, 1.0]:
				k.box("metal", Vector3(0.012, 0.1, 0.022), Vector3(0.036 * side, 0.05, 0))
			k.cyl("lever", 0.018, 0.105, Vector3(0, 0.1, 0), Vector3(0, 0, 90), -1.0, 14)
			k.use("Lamp_%d_%d" % [r + 1, c + 1], grid.call(r, c) + Vector3(0, 0.105, 0.014))
			k.ball("lamp_on" if LIT[r][c] else "lamp_off", Vector3(0.042, 0.042, 0.03), Vector3.ZERO, Vector3.ZERO, 1.0, 12)

	k.use("Instruments")
	for i in 3:
		k.gauge(0.075, Vector3(-0.38 + 0.18 * i, 1.67, 0.0), 35.0 - 60.0 * (i % 2) + 10.0 * i)
		k.slab("metal", Vector3(0.08, 0.022, 0.006), 0.004, Vector3(-0.38 + 0.18 * i, 1.575, -0.02))
	k.use("MainSwitch", Vector3(0.3, 1.67, 0.0))
	k.slab("metal", Vector3(0.19, 0.19, 0.03), 0.02, Vector3(0, 0, -0.01))
	k.bolts(0.15, 0.15, Vector3(0, 0, 0.008), Vector3.ZERO, 0.008)
	k.cyl("tag_red", 0.065, 0.05, Vector3(0, 0, 0.025), Vector3(90, 0, 0))
	k.box("tag_red", Vector3(0.2, 0.045, 0.03), Vector3(0, 0, 0.062))
	k.use("Breakers")
	for g: Array in [[-0.37, 3], [-0.15, 4], [0.14, 4], [0.36, 3]]:
		for i: int in g[1]:
			var x: float = g[0] + 0.046 * (i - (g[1] - 1) * 0.5)
			k.box("hull_light", Vector3(0.043, 0.15, 0.06), Vector3(x, 0.5, 0.0))
			k.box("navy", Vector3(0.022, 0.045, 0.03), Vector3(x, 0.5, 0.035))
			k.box("lever", Vector3(0.03, 0.006, 0.004), Vector3(x, 0.545, 0.031), Vector3.ZERO, 0.0)
			k.tube("cable", [Vector3(x, 0.57, 0.0), Vector3(x, 0.63, 0.015), Vector3(x * 0.96, 0.68, 0.0)], 0.009, 0.03, 0.0, false, 6)
			k.tube("cable", [Vector3(x, 0.43, 0.0), Vector3(g[0] + (x - g[0]) * 0.65, 0.35, 0.01), Vector3(g[0] + (x - g[0]) * 0.65, 0.2, 0.0)], 0.011, 0.04, 0.0, false, 6)
		k.box("metal_dark", Vector3(0.15, 0.03, 0.05), Vector3(g[0], 0.3, 0.005))

	for side: float in [-1.0, 1.0]:
		k.use("DoorLeft" if side < 0.0 else "DoorRight", Vector3(0.545 * side, 1.0, 0.3), Vector3(0, 130 * side, 0))
		var mid := -0.27 * side
		k.slab("hull_mid", Vector3(0.54, 1.62, 0.035), 0.02, Vector3(mid, 0, 0))
		k.frame("frame_blue", Vector3(0.53, 1.6, 0.025), 0.02, 0.035, Vector3(mid, 0, -0.025))
		for y: float in [-0.56, 0.56]:
			k.vents(0.24, 0.045, 5, Vector3(mid, y, -0.02), Vector3(0, 180, 0), "navy")
			k.vents(0.24, 0.045, 5, Vector3(mid, y, 0.02), Vector3.ZERO, "navy")
			k.cyl("metal_dark", 0.016, 0.14, Vector3(0, y, 0.0))
		k.slab("metal_dark", Vector3(0.05, 0.17, 0.02), 0.01, Vector3(-0.49 * side, 0, 0.022))
		k.box("metal", Vector3(0.11, 0.022, 0.02), Vector3(-0.45 * side, 0.03, 0.045))
		if side < 0.0:
			k.tube("metal_dark", [Vector3(0.48, -0.76, -0.04), Vector3(0.48, 0.76, -0.04)], 0.008, 0.0, 0.0, false, 6)
			k.box("metal_dark", Vector3(0.11, 0.022, 0.02), Vector3(0.43, 0.02, -0.06))
			k.slab("frame_blue", Vector3(0.26, 0.2, 0.05), 0.02, Vector3(0.25, -0.26, -0.05))
			k.note(0.17, 0.22, Vector3(0.27, -0.1, -0.035), Vector3(0, 180, -3))
			k.note(0.17, 0.2, Vector3(0.22, -0.11, -0.045), Vector3(0, 180, 4))
		else:
			k.cyl("rubber", 0.028, 0.26, Vector3(-0.38, -0.1, -0.06))
			k.cyl("rubber", 0.042, 0.08, Vector3(-0.38, 0.06, -0.06))
			k.cyl("navy", 0.018, 0.14, Vector3(-0.25, 0.0, -0.055))
			k.cyl("metal", 0.006, 0.2, Vector3(-0.25, -0.17, -0.055), Vector3.ZERO, -1.0, 8)
			k.box("metal_dark", Vector3(0.22, 0.04, 0.03), Vector3(-0.31, -0.04, -0.04))
	k.use("Conduits")
	for i in 3:
		var x := -0.28 + 0.28 * i
		k.cyl("metal_dark", 0.08, 0.05, Vector3(x, 1.99, -0.1), Vector3.ZERO, -1.0, 12)
		k.tube("metal", [Vector3(x, 2.0, -0.1), Vector3(x, 2.25, -0.1), Vector3(x * 0.7 + 0.06, 2.65, -0.14), Vector3(x * 0.7 + 0.04, 3.28, -0.16)], 0.06, 0.25, 0.035)
	k.tube("cable", [Vector3(-0.14, 1.98, -0.02), Vector3(-0.12, 2.4, -0.04), Vector3(-0.07, 3.28, -0.1)], 0.016, 0.2)
	k.tube("cable", [Vector3(0.42, 1.98, -0.02), Vector3(0.4, 2.35, -0.06), Vector3(0.3, 3.28, -0.1)], 0.016, 0.2)


func _monitor_desk() -> void:
	k.use("Desk")
	for side: float in [-1.0, 1.0]:
		var x := 0.8 * side
		k.box("hull_light", Vector3(0.62, 0.68, 0.7), Vector3(x, 0.48, 0.0), Vector3.ZERO, 0.02)
		k.box("frame_blue", Vector3(0.64, 0.14, 0.72), Vector3(x, 0.07, 0.0), Vector3.ZERO, 0.02)
		k.panel("hull_light", 0.56, 0.58, Vector3(0.8 * side + 0.312 * side, 0.48, 0), Vector3(0, 90 * side, 0))
		if side < 0.0:
			k.panel("hull_light", 0.52, 0.58, Vector3(x, 0.48, 0.352))
		else:
			k.panel("hull_light", 0.52, 0.18, Vector3(x, 0.7, 0.352))
			k.panel("hull_light", 0.52, 0.39, Vector3(x, 0.39, 0.352))
			k.slab("metal_dark", Vector3(0.2, 0.04, 0.02), 0.015, Vector3(x, 0.76, 0.36))
		k.slab("metal_dark", Vector3(0.05, 0.13, 0.02), 0.012, Vector3(x - 0.17 * side * side, 0.5 if side < 0.0 else 0.46, 0.365))
		k.foot_bar(x, 0.365, 0.28)
	k.box("hull_mid", Vector3(1.0, 0.62, 0.03), Vector3(0, 0.52, -0.24))
	k.use("Top")
	k.slab("frame_blue", Vector3(2.3, 0.82, 0.1), 0.07, Vector3(0, 0.865, 0.0), Vector3(-90, 0, 0))
	k.slab("hull_light", Vector3(2.2, 0.74, 0.012), 0.05, Vector3(0, 0.918, 0.0), Vector3(-90, 0, 0))
	k.rail(Vector3(-0.96, 0.865, 0.41), Vector3(0.96, 0.865, 0.41), Vector3(0, 0, 0.065), 0.021)
	k.use("MonitorStand")
	for side: float in [-1.0, 1.0]:
		k.slab("metal_dark", Vector3(0.18, 0.14, 0.02), 0.02, Vector3(1.02 * side, 0.93, -0.3), Vector3(-90, 0, 0))
		k.box("metal_dark", Vector3(0.07, 0.56 if side < 0.0 else 0.2, 0.07), Vector3(1.02 * side, 1.2 if side < 0.0 else 1.03, -0.3))
	k.box("metal_dark", Vector3(2.1, 0.06, 0.06), Vector3(0, 1.1, -0.3))
	k.box("metal_dark", Vector3(2.1, 0.05, 0.05), Vector3(0, 1.4, -0.3))
	for i in 3:
		k.box("frame_blue", Vector3(0.11, 0.1, 0.09), Vector3(-0.68 + 0.68 * i, 1.1, -0.29))
		k.box("metal_dark", Vector3(0.06, 0.4, 0.04), Vector3(-0.68 + 0.68 * i, 1.28, -0.25))
	for i in 3:
		var nm := "Monitor%d" % (i + 1)
		k.use(nm, Vector3(-0.68 + 0.68 * i, 1.42 + (0.07 if i == 1 else 0.0), -0.2 + (0.0 if i == 1 else 0.03)), Vector3(-4, 14.0 * (1 - i), 0))
		k.slab("frame_blue", Vector3(0.64, 0.48, 0.05), 0.04, Vector3(0, 0, -0.015))
		k.screen(0.54, 0.36, Vector3(0, 0.015, 0.015), Vector3.ZERO, 0.045, "frame_blue")
		for b in 3:
			k.slab("navy", Vector3(0.028, 0.012, 0.006), 0.004, Vector3(0.14 + 0.04 * b, -0.195, 0.031))
		if i != 1:
			for n: Array in ([[0.07, -0.22, "tag_yellow"]] if i == 0 else [[0.31, 0.1, "tag_yellow"], [0.315, 0.0, "tag_red"]]):
				k.box(n[2], Vector3(0.08, 0.08, 0.004), Vector3(n[0], n[1], 0.04), Vector3(-8, 0, 4), 0.0)
		k.use("Screen%dLit" % (i + 1), Vector3.ZERO, Vector3.ZERO, nm, true)
		k.glow("image_blue", 0.53, 0.35, Vector3(0, 0.015, 0.016))
		if i == 1:      # карта орбиты
			k.ring("glow_bridge", 0.1, 0.004, Vector3(0, 0.015, 0.028), Vector3.ZERO, 24, 4)
			k.tube("glow_bridge", Kit.arc(Vector3(0, 0.015, 0.028), 0.15, -40, 210, 18), 0.003, 0.0, 0.0, false, 4)
		else:
			k.graph("glow_bridge", 0.53, 0.35, Vector3(0, 0.015, 0.016), Vector3.ZERO, i * 1.3)
	k.use("DeskItems")
	k.tf = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.925, 0.0))   # плоскость столешницы: Y — от человека
	k.keyboard(0.56, 0.2, 0.02, -0.14, 14, 4)
	k.slab("frame_blue", Vector3(0.17, 0.2, 0.045), 0.04, Vector3(0.45, -0.1, 0.022))
	k.ball("image_blue", Vector3.ONE * 0.1, Vector3(0.45, -0.08, 0.05))
	k.slab("navy", Vector3(0.3, 0.2, 0.035), 0.015, Vector3(-0.62, -0.22, 0.018), Vector3(0, 0, -12))
	k.box("tag_red", Vector3(0.012, 0.205, 0.038), Vector3(-0.53, -0.24, 0.018), Vector3(0, 0, -12), 0.0)
	k.tf = Kit.pose(Vector3(-0.42, 0.925, -0.05))
	k.box("navy", Vector3(0.24, 0.05, 0.13), Vector3(0, 0.025, 0))
	k.slab("navy", Vector3(0.28, 0.2, 0.018), 0.015, Vector3(0, 0.13, -0.02), Vector3(-22, 0, 0))
	k.slab("screen_off", Vector3(0.25, 0.17, 0.004), 0.008, Vector3(0, 0.134, -0.01), Vector3(-22, 0, 0), 0.0)
	k.tf = Kit.pose(Vector3(0.78, 0.925, -0.1))
	k.cyl("navy", 0.075, 0.025, Vector3(0, 0.0125, 0))
	k.cyl("metal", 0.05, 0.13, Vector3(0, 0.09, 0))
	k.cyl("rubber", 0.054, 0.04, Vector3(0, 0.17, 0))
	k.tube("rubber", [Vector3(0.045, 0.14, 0), Vector3(0.1, 0.14, 0), Vector3(0.1, 0.05, 0), Vector3(0.045, 0.05, 0)], 0.01, 0.03)


func _pilot_console() -> void:
	var low := Vector2(0.34, 0.74)
	var top := Vector2(-0.2, 1.08)
	k.use("Body")
	k.box("frame_blue", Vector3(1.1, 0.12, 0.56), Vector3(0, 0.06, -0.06), Vector3.ZERO, 0.02)
	_hull("hull_light", [Vector2(-0.34, 0.11), Vector2(0.2, 0.11), Vector2(0.28, 0.66), low, top, Vector2(-0.34, 1.08)], 1.2)
	k.use("FrontPanel", Vector3(0, 0.39, 0.248), Vector3(-8.5, 0, 0))
	k.panel("hull_light", 0.96, 0.42, Vector3.ZERO)
	k.use("Trim")
	for side: float in [-1.0, 1.0]:
		k.prism("frame_blue", PackedVector2Array([Vector2(0.38, 0.62), Vector2(0.38, 0.76), Vector2(-0.18, 1.12), Vector2(-0.36, 1.12), Vector2(-0.36, 0.98), Vector2(-0.22, 0.98), Vector2(0.24, 0.66)]),
				0.09, Kit.pose(Vector3(0.62 * side, 0, 0), Vector3(0, -90, 0)), 0.02)
		k.panel("hull_light", 0.32, 0.56, Vector3(0.602 * side, 0.46, -0.08), Vector3(0, 90 * side, 0))
	k.box("frame_blue", Vector3(1.3, 0.13, 0.08), Vector3(0, 0.69, 0.35), Vector3.ZERO, 0.02)
	k.box("frame_blue", Vector3(1.3, 0.07, 0.18), Vector3(0, 1.09, -0.27), Vector3.ZERO, 0.02)
	k.use("Controls")
	k.tf = Kit.slope(low, top)
	k.bolts(1.1, 0.56, Vector3(0, 0, 0.004))
	for i in 3:
		k.screen(0.25, 0.17, Vector3(-0.36 + 0.34 * i, 0.16, 0.014), Vector3.ZERO, 0.035, "frame_blue")
	var colors := ["hull_mid", "tag_blue", "tag_yellow", "hull_mid", "hull_mid", "tag_blue", "tag_blue", "hull_mid", "hull_mid", "tag_blue", "tag_yellow", "tag_yellow"]
	for i in 12:
		k.key(colors[i], -0.14 + 0.105 * (i % 4), -0.04 - 0.085 * (i / 4), 0.08, 0.062, 0.028)
	k.slab("hull_light", Vector3(0.25, 0.22, 0.01), 0.02, Vector3(-0.37, -0.11, 0.004))
	for i in 2:
		var x := -0.425 + 0.11 * i
		k.slab("metal_dark", Vector3(0.07, 0.1, 0.014), 0.01, Vector3(x, -0.13, 0.012))
		k.toggle(x, -0.13, true, "tag_blue" if i == 0 else "tag_yellow")
		k.box("glass_tank", Vector3(0.07, 0.085, 0.04), Vector3(x, -0.05, 0.055), Vector3(62, 0, 0), 0.004)
	k.use("Joystick", Vector3.ZERO)
	k.tf = Kit.slope(low, top)
	k.slab("frame_blue", Vector3(0.21, 0.22, 0.02), 0.025, Vector3(0.42, -0.1, 0.01))
	k.cyl("navy", 0.07, 0.1, Vector3(0.42, -0.1, 0.02), Vector3(0, 0, 90))
	k.tube("metal", [Vector3(0.42, -0.1, 0.06), Vector3(0.42, -0.04, 0.2)], 0.016)
	k.ball("frame_blue", Vector3.ONE * 0.095, Vector3(0.42, -0.02, 0.23))
	k.use("Handles")
	for side: float in [-1.0, 1.0]:
		k.rail(Vector3(0.63 * side, 1.07, -0.1), Vector3(0.63 * side, 0.79, 0.33), Vector3(0, 0.11, 0.08), 0.021)
		k.foot_bar(0.33 * side, 0.235, 0.16)
	k.use("ScreensLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.tf = Kit.slope(low, top)
	for i in 3:
		k.glow("image_blue", 0.24, 0.16, Vector3(-0.36 + 0.34 * i, 0.16, 0.015))
		k.graph("glow_bridge", 0.24, 0.16, Vector3(-0.36 + 0.34 * i, 0.16, 0.015), Vector3.ZERO, i * 1.9)


# ====================================================== установки и колбы
func _separator() -> void:
	const X := [-2.1, -0.7, 0.7, 2.1]
	const LEVEL := [1.62, 1.7, 1.76, 1.82]
	const LIQUIDS := ["liquid_micro", "liquid_cyan", "liquid_pink", "liquid_micro"]
	for i in 4:
		var x: float = X[i]
		var at := Vector3(x, 0, 0)
		k.use("Base")
		k.box("hull_light", Vector3(1.3, 0.72, 0.92), at + Vector3(0, 0.46, 0), Vector3.ZERO, 0.03)
		k.box("accent_micro", Vector3(1.29, 0.13, 0.94), at + Vector3(0, 0.21, 0))
		k.box("accent_micro", Vector3(0.3, 0.07, 0.94), at + Vector3(0.47, 0.29, 0))
		k.bolts(1.12, 0.36, at + Vector3(0, 0.54, 0.464))
		k.rail(at + Vector3(-0.5, 0.75, 0.46), at + Vector3(0.5, 0.75, 0.46), Vector3(0, 0, 0.07), 0.02)
		k.screen(0.28, 0.17, at + Vector3(0, 0.55, 0.475), Vector3.ZERO, 0.035, "frame_blue", 0.04)
		k.slab("paper", Vector3(0.16, 0.05, 0.01), 0.006, at + Vector3(0, 0.365, 0.466))
		k.use("Chamber%d" % (i + 1))
		k.flange(0.44, 0.06, at + Vector3(0, 0.85, 0), 8, "metal_dark", 0.02)
		k.flange(0.41, 0.06, at + Vector3(0, 0.92, 0), 8, "metal_dark", 0.02)
		k.cyl("glass_tank", 0.32, 1.1, at + Vector3(0, 1.49, 0), Vector3.ZERO, -1.0, 32, 0.0)
		k.flange(0.41, 0.05, at + Vector3(0, 2.0, 0), 8, "metal", 0.022)
		k.flange(0.43, 0.05, at + Vector3(0, 2.07, 0), 8, "metal", 0.022)
		k.cyl("metal", 0.36, 0.08, at + Vector3(0, 2.13, 0), Vector3.ZERO, 0.14)
		k.cyl("metal_dark", 0.08, 0.2, at + Vector3(0, 2.24, 0))
		k.lathe("metal", [Vector2(0, -0.36), Vector2(0.12, -0.35), Vector2(0.19, -0.29), Vector2(0.2, -0.22), Vector2(0.2, 0.22), Vector2(0.19, 0.29), Vector2(0.12, 0.35), Vector2(0, 0.36)],
				at + Vector3(0, 2.47, 0), Vector3(0, 0, 90))
		for b: float in [-0.15, 0.15]:
			k.ring("metal_dark", 0.202, 0.008, at + Vector3(b, 2.47, 0), Vector3(0, 90, 0), 24, 5)
		k.cyl("metal_dark", 0.08, 0.2, at + Vector3(0, 2.74, 0))
		k.cyl("metal_dark", 0.1, 0.05, at + Vector3(0, 2.8, 0), Vector3.ZERO, -1.0, 12)
		for side: float in ([1.0] if i == 0 else ([-1.0] if i == 3 else [-1.0, 1.0])):
			k.cyl("metal_dark", 0.06, 0.06, at + Vector3(0.38 * side, 2.47, 0), Vector3(0, 0, 90), -1.0, 14)
			k.cyl("metal_dark", 0.06, 0.08, at + Vector3(0.34 * side, 1.82, 0), Vector3(0, 0, 90), -1.0, 14)
			k.tube("glass_tank", [at + Vector3(0.4 * side, 2.47, 0), at + Vector3(0.56 * side, 2.47, 0), at + Vector3(0.56 * side, 1.82, 0), at + Vector3(0.36 * side, 1.82, 0)], 0.045, 0.14, 0.0, false, 12)
		_liquid(LIQUIDS[i], 0.295, 0.95, LEVEL[i], at, "Liquid%dLit" % (i + 1))
		_bubbles(0.28, 1.0, LEVEL[i] - 0.05, 7, 0.016, at)
	k.use("Base")
	for x: float in [-2.8, -1.4, 0.0, 1.4, 2.8]:
		k.box("frame_blue", Vector3(0.13, 0.78, 1.0), Vector3(clampf(x, -2.76, 2.76), 0.47, 0), Vector3.ZERO, 0.025)
		for z: float in [-0.42, 0.42]:
			k.box("metal_dark", Vector3(0.22, 0.05, 0.24), Vector3(clampf(x, -2.7, 2.7), 0.025, z))
	k.box("frame_blue", Vector3(5.5, 0.08, 0.96), Vector3(0, 0.12, 0))
	k.vents(0.2, 0.04, 5, Vector3(2.827, 0.5, 0.1), Vector3(0, 90, 0))
	k.use("Header")
	k.tube("metal", [Vector3(X[0], 2.78, 0), Vector3(X[0], 2.96, 0), Vector3(X[3], 2.96, 0), Vector3(X[3], 2.78, 0)], 0.065, 0.16, 0.0, false, 14)
	for x: float in X.slice(1, 3):
		k.cyl("metal", 0.065, 0.16, Vector3(x, 2.86, 0), Vector3.ZERO, -1.0, 14)
	for x: float in [-1.88, -0.84, -0.56, 0.56, 0.84, 1.88]:
		k.cyl("metal_dark", 0.085, 0.05, Vector3(x, 2.96, 0), Vector3(0, 0, 90), -1.0, 14)
	for i in 3:
		var x: float = (X[i] + X[i + 1]) * 0.5
		k.use("Pipes")
		k.cyl("metal", 0.055, 0.8, Vector3(x, 1.2, 0), Vector3(0, 0, 90), -1.0, 14)
		for side: float in [-1.0, 1.0]:
			k.cyl("metal_dark", 0.085, 0.05, Vector3(x + 0.2 * side, 1.2, 0), Vector3(0, 0, 90), -1.0, 14)
			k.cyl("metal_dark", 0.085, 0.08, Vector3(x + 0.36 * side, 1.2, 0), Vector3(0, 0, 90), -1.0, 14)
		k.ball("metal", Vector3(0.22, 0.22, 0.22), Vector3(x, 1.2, 0))
		k.cyl("metal", 0.05, 0.38, Vector3(x, 1.0, 0), Vector3.ZERO, -1.0, 14)
		k.cyl("metal_dark", 0.1, 0.04, Vector3(x, 0.87, 0))
		k.cyl("metal_dark", 0.035, 0.2, Vector3(x, 1.36, 0), Vector3.ZERO, -1.0, 10)
		k.use("Valve%d" % (i + 1), Vector3(x, 1.2, 0.1))
		k.wheel(0.14, Vector3.ZERO)
		k.use("Valve%dTop" % (i + 1), Vector3(x, 1.42, 0))
		k.wheel(0.13, Vector3.ZERO, Vector3(-90, 0, 0))
	k.use("ScreensLit", Vector3.ZERO, Vector3.ZERO, "", true)
	for x: float in X:
		k.glow("image_violet", 0.27, 0.16, Vector3(x, 0.55, 0.476))
		k.graph("glow_micro", 0.27, 0.16, Vector3(x, 0.55, 0.476), Vector3.ZERO, x)


func _bioreactor() -> void:
	k.use("Base")
	k.cyl("metal_dark", 1.0, 0.1, Vector3(0, 0.05, 0), Vector3.ZERO, -1.0, 40)
	k.lathe("frame_blue", [Vector2(0, 0.08), Vector2(0.98, 0.08), Vector2(0.98, 0.27), Vector2(0.95, 0.3), Vector2(0.9, 0.3)], Vector3.ZERO, Vector3.ZERO, 40)
	k.lathe("hull_mid", [Vector2(0.92, 0.3), Vector2(0.89, 0.36), Vector2(0.66, 0.86), Vector2(0.66, 0.92), Vector2(0.0, 0.92)], Vector3.ZERO, Vector3.ZERO, 40)
	k.ring("frame_blue", 0.66, 0.05, Vector3(0, 0.92, 0), Vector3(90, 0, 0), 40)
	# Приборы на наклонной стенке основания: два вентиля, манометр, лючок.
	var wall := func(angle: float, up := 0.5) -> Transform3D:
		var lift := lerpf(0.36, 0.86, up)
		return Transform3D(Basis(Vector3.UP, deg_to_rad(angle)), Vector3.ZERO) * Kit.pose(Vector3(0, lift, lerpf(0.89, 0.66, up)), Vector3(-24.7, 0, 0))
	for a: float in [-52.0, -26.0]:
		k.use("ValveLeft" if a < -30.0 else "ValveRight")
		k.tf = wall.call(a)
		k.cyl("metal_dark", 0.07, 0.04, Vector3(0, 0, 0.01), Vector3(90, 0, 0))
		k.wheel(0.14, Vector3(0, 0, 0.01), Vector3.ZERO, "metal_dark", 3)
	k.use("Gauge")
	k.tf = wall.call(4.0)
	k.gauge(0.11, Vector3(0, 0, 0.02), -40.0)
	k.use("Hatch")
	k.tf = wall.call(36.0)
	k.slab("frame_blue", Vector3(0.34, 0.38, 0.05), 0.06, Vector3(0, 0, 0.0))
	k.slab("hull_mid", Vector3(0.27, 0.31, 0.03), 0.05, Vector3(0, 0, 0.03))
	k.rail(Vector3(-0.09, -0.05, 0.04), Vector3(-0.09, 0.05, 0.04), Vector3(0, 0, 0.035), 0.01, "metal_dark")
	for y: float in [-0.08, 0.08]:
		k.box("metal_dark", Vector3(0.08, 0.04, 0.03), Vector3(0.14, y, 0.045))
	k.use("Glass")
	k.cyl("glass_tank", 0.62, 1.86, Vector3(0, 1.84, 0), Vector3.ZERO, -1.0, 40, 0.0)
	k.use("Hoops")
	for y: float in [1.22, 1.74, 2.26]:
		k.lathe("metal_dark", [Vector2(0.63, -0.045), Vector2(0.69, -0.045), Vector2(0.69, 0.045), Vector2(0.63, 0.045), Vector2(0.63, -0.045)], Vector3(0, y, 0), Vector3.ZERO, 40)
		for i in 4:
			var a := TAU * (i + 0.5) / 4
			k.box("metal_dark", Vector3(0.13, 0.17, 0.1), Vector3(sin(a) * 0.68, y, cos(a) * 0.68), Vector3(0, rad_to_deg(a), 0), 0.02)
	k.use("Cap")
	k.cyl("metal_dark", 0.66, 0.07, Vector3(0, 2.76, 0), Vector3.ZERO, -1.0, 40)
	k.cyl("frame_blue", 0.75, 0.12, Vector3(0, 2.86, 0), Vector3.ZERO, -1.0, 40, 0.03)
	k.cyl("hull_mid", 0.71, 0.32, Vector3(0, 3.07, 0), Vector3.ZERO, 0.34, 40)
	k.cyl("frame_blue", 0.32, 0.08, Vector3(0, 3.25, 0), Vector3.ZERO, -1.0, 32)
	k.use("TopPipes")
	for i in 4:
		var d := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / 4)
		k.cyl("metal_dark", 0.1, 0.06, d * 0.52 + Vector3(0, 3.12, 0), Vector3.ZERO, -1.0, 16)
		if i in [0, 3]:      # передние выше: вниз уходят в крышку
			k.tube("metal", [d * 0.52 + Vector3(0, 3.1, 0), d * 0.52 + Vector3(0, 3.5, 0), d * 0.2 + Vector3(0, 3.5, 0), d * 0.2 + Vector3(0, 3.22, 0)], 0.068, 0.15, 0.0, false, 14)
		else:
			k.tube("metal", [d * 0.5 + Vector3(0, 3.1, 0), d * 0.62 + Vector3(0, 3.42, 0), d * 0.95 + Vector3(0, 3.42, 0), d * 0.95 + Vector3(0, 2.26, 0), d * 0.66 + Vector3(0, 2.26, 0)], 0.068, 0.16, 0.0, false, 14)
			k.cyl("metal_dark", 0.09, 0.07, d * 0.95 + Vector3(0, 2.95, 0), Vector3.ZERO, -1.0, 16)
	k.use("Handrail")
	k.tube("handrail", Kit.arc(Vector3(0, 0.78, 0), 1.06, 60, 320, 34, Vector3(90, 0, 0)), 0.035)
	for a: float in [60.0, 125.0, 190.0, 255.0, 320.0]:
		var d := Basis.from_euler(Vector3(PI / 2, 0, 0)) * Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0)
		k.cyl("handrail", 0.03, 0.68, d * 1.06 + Vector3(0, 0.45, 0), Vector3.ZERO, -1.0, 12)
		k.ball("handrail", Vector3.ONE * 0.085, d * 1.06 + Vector3(0, 0.78, 0))
		k.box("frame_blue", Vector3(0.2, 0.14, 0.26), d * 1.02 + Vector3(0, 0.07, 0), Vector3(0, rad_to_deg(atan2(d.x, d.z)), 0), 0.03)
	_liquid("liquid_bio", 0.585, 0.95, 2.5)
	_bubbles(0.5, 1.2, 2.4, 10, 0.025)
	k.use("Culture")
	for c: Array in [[Vector3(-0.2, 1.06, 0.2), Vector3(0.4, 0.3, 0.36)], [Vector3(0.2, 1.02, 0.1), Vector3(0.3, 0.16, 0.3)], [Vector3(0.18, 1.5, 0.22), Vector3(0.26, 0.24, 0.24)],
			[Vector3(0.28, 1.62, 0.2), Vector3(0.2, 0.2, 0.2)], [Vector3(-0.22, 2.06, 0.25), Vector3(0.17, 0.17, 0.17)], [Vector3(-0.1, 1.5, -0.25), Vector3(0.24, 0.2, 0.2)], [Vector3(0.15, 2.1, -0.25), Vector3(0.2, 0.18, 0.18)]]:
		k.ball("culture", c[1], c[0], Vector3(20, 40, 10), 0.9)
	k.use("BaseGlowLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.ring("glow_bio", 0.925, 0.022, Vector3(0, 0.33, 0), Vector3(90, 0, 0), 48)


func _filter_tank() -> void:
	k.use("Base")
	k.cyl("metal", 0.38, 0.09, Vector3(0, 0.5, 0), Vector3.ZERO, -1.0, 32)
	k.lathe("metal", [Vector2(0, 0.24), Vector2(0.28, 0.26), Vector2(0.36, 0.34), Vector2(0.37, 0.46)], Vector3.ZERO, Vector3.ZERO, 32)
	for i in 8:
		var a := TAU * (i + 0.5) / 8
		k.bolt(Vector3(sin(a) * 0.385, 0.5, cos(a) * 0.385), Vector3(0, rad_to_deg(a), 0), 0.026)
	for i in 3:
		var d := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3)
		k.cyl("metal_dark", 0.105, 0.04, d * 0.36 + Vector3(0, 0.33, 0), Vector3(90, rad_to_deg(atan2(d.x, d.z)), 0), -1.0, 18)
		k.tube("metal", [d * 0.3 + Vector3(0, 0.33, 0), d * 0.5 + Vector3(0, 0.33, 0), d * 0.5 + Vector3(0, 0.03, 0)], 0.078, 0.16, 0.0, false, 14)
		k.cyl("metal_dark", 0.105, 0.05, d * 0.5 + Vector3(0, 0.025, 0))
	k.use("Tag")
	k.tf = Kit.pose(Vector3.ZERO, Vector3(0, 38, 0))
	k.slab("accent_micro", Vector3(0.2, 0.1, 0.012), 0.01, Vector3(0, 0.39, 0.372))
	k.bolts(0.17, 0.07, Vector3(0, 0.39, 0.378), Vector3.ZERO, 0.006)
	k.use("Glass")
	k.cyl("glass_tank", 0.32, 1.22, Vector3(0, 1.15, 0), Vector3.ZERO, -1.0, 36, 0.0)
	k.use("Lid")
	k.flange(0.42, 0.08, Vector3(0, 1.78, 0), 10, "metal", 0.034)
	k.flange(0.42, 0.08, Vector3(0, 1.875, 0), 10, "metal", 0.034)
	k.cyl("metal", 0.27, 0.06, Vector3(0, 1.94, 0), Vector3.ZERO, 0.2, 32)
	k.use("Meshes")
	for y: float in [0.86, 1.14, 1.42]:
		k.lathe("metal_dark", [Vector2(0.265, -0.02), Vector2(0.3, -0.02), Vector2(0.3, 0.02), Vector2(0.265, 0.02), Vector2(0.265, -0.02)], Vector3(0, y, 0))
		for i in 9:
			var x := -0.24 + 0.06 * i
			var half := sqrt(0.27 * 0.27 - x * x)
			k.box("metal", Vector3(0.01, 0.006, half * 2.0), Vector3(x, y + 0.004, 0), Vector3.ZERO, 0.0)
			k.box("metal", Vector3(half * 2.0, 0.006, 0.01), Vector3(0, y, x), Vector3.ZERO, 0.0)
	k.use("Sediment")
	k.lathe("sediment", [Vector2(0, 0.54), Vector2(0.3, 0.54), Vector2(0.3, 0.6), Vector2(0.2, 0.62), Vector2(0.09, 0.67), Vector2(0, 0.68)], Vector3.ZERO)
	k.use("Tap")
	k.tf = Kit.pose(Vector3.ZERO, Vector3(0, -62, 0))
	k.cyl("metal_dark", 0.085, 0.06, Vector3(0, 0.78, 0.35), Vector3(90, 0, 0))
	k.cyl("metal_dark", 0.06, 0.1, Vector3(0, 0.78, 0.42), Vector3(90, 0, 0), -1.0, 6)
	k.tube("metal", [Vector3(0, 0.78, 0.4), Vector3(0, 0.78, 0.68), Vector3(0, 0.62, 0.68)], 0.045, 0.12, 0.0, false, 12)
	k.cyl("metal_dark", 0.058, 0.04, Vector3(0, 0.62, 0.68))
	k.cyl("metal_dark", 0.022, 0.14, Vector3(0, 0.88, 0.5), Vector3.ZERO, -1.0, 10)
	k.use("TapWheel", Kit.pose(Vector3.ZERO, Vector3(0, -62, 0)) * Vector3(0, 0.93, 0.5))
	k.wheel(0.1, Vector3.ZERO, Vector3(-90, 0, 0))
	k.use("LevelScale")
	k.tf = Kit.pose(Vector3.ZERO, Vector3(0, 78, 0))
	for y: float in [0.74, 1.56]:
		k.cyl("metal_dark", 0.045, 0.06, Vector3(0, y, 0.34), Vector3(90, 0, 0), -1.0, 12)
	k.tube("metal", [Vector3(0, 0.74, 0.32), Vector3(0, 0.74, 0.45), Vector3(0, 1.56, 0.45), Vector3(0, 1.56, 0.32)], 0.03, 0.06)
	k.box("hull_mid", Vector3(0.06, 0.74, 0.03), Vector3(0, 1.15, 0.47))
	for i in 13:
		k.box("navy", Vector3(0.045 if i % 4 == 0 else 0.026, 0.008, 0.004), Vector3(0, 0.85 + 0.05 * i, 0.487), Vector3.ZERO, 0.0)
	_liquid("liquid_cyan", 0.303, 0.62, 1.62)


func _jar_culture() -> void:
	k.use("Glass")
	k.lathe("glass_tank", [Vector2(0.0, 0.035), Vector2(0.125, 0.035), Vector2(0.135, 0.05), Vector2(0.135, 0.2), Vector2(0.128, 0.225), Vector2(0.108, 0.245), Vector2(0.106, 0.265)], Vector3.ZERO)
	k.use("Metal")
	k.cyl("metal_dark", 0.145, 0.038, Vector3(0, 0.019, 0), Vector3.ZERO, -1.0, 28)
	for i in 8:
		var a := TAU * i / 8
		k.bolt(Vector3(sin(a) * 0.145, 0.019, cos(a) * 0.145), Vector3(0, rad_to_deg(a), 0), 0.008, "metal")
	k.box("tag_yellow", Vector3(0.022, 0.05, 0.012), Vector3(0.09, 0.036, 0.12), Vector3(0, 36, 0))
	k.use("Lid")
	k.cyl("metal", 0.118, 0.062, Vector3(0, 0.29, 0), Vector3.ZERO, -1.0, 28, 0.006)
	k.cyl("metal", 0.042, 0.02, Vector3(0, 0.328, 0))
	for i in 14:
		var a := TAU * i / 14
		k.box("metal", Vector3(0.02, 0.06, 0.012), Vector3(sin(a) * 0.118, 0.29, cos(a) * 0.118), Vector3(0, rad_to_deg(a), 0))
	k.use("Label", Vector3.ZERO, Vector3(0, 22, 0))
	k.box("paper", Vector3(0.085, 0.052, 0.004), Vector3(0, 0.13, 0.136), Vector3.ZERO, 0.0)
	k.use("Culture")
	for c: Array in [[Vector3(-0.05, 0.085, 0.06), 0.055], [Vector3(0.05, 0.075, 0.05), 0.04], [Vector3(0.04, 0.165, 0.04), 0.06], [Vector3(-0.02, 0.13, 0.08), 0.03], [Vector3(-0.05, 0.17, -0.03), 0.045]]:
		k.ball("culture", Vector3(1.15, 0.9, 1.0) * c[1], c[0], Vector3(0, 30, 12), 0.9, 12)
	_liquid("liquid_bio", 0.127, 0.042, 0.185)


func _flask_tall() -> void:
	k.use("Glass")
	k.lathe("glass_tank", [Vector2(0.0, 0.04), Vector2(0.062, 0.04), Vector2(0.068, 0.05), Vector2(0.068, 0.26), Vector2(0.062, 0.295), Vector2(0.04, 0.325), Vector2(0.035, 0.345), Vector2(0.035, 0.4), Vector2(0.044, 0.405), Vector2(0.044, 0.415), Vector2(0.035, 0.42)], Vector3.ZERO, Vector3.ZERO, 24)
	for i in 9:
		k.box("navy", Vector3(0.026 if i % 4 == 0 else 0.013, 0.0025, 0.002), Vector3((0.026 if i % 4 == 0 else 0.013) * 0.5 - 0.035, 0.08 + 0.022 * i, 0.0595), Vector3(0, -24, 0), 0.0)
	k.use("Base")
	k.cyl("frame_blue", 0.09, 0.016, Vector3(0, 0.008, 0), Vector3.ZERO, -1.0, 28)
	k.cyl("frame_blue", 0.077, 0.034, Vector3(0, 0.03, 0), Vector3.ZERO, -1.0, 28)
	k.box("tag_red", Vector3(0.03, 0.03, 0.008), Vector3(0.035, 0.03, 0.07), Vector3(0, 26, 0))
	k.use("Stopper")
	k.cyl("rubber", 0.026, 0.045, Vector3(0, 0.425, 0), Vector3.ZERO, 0.037)
	k.use("Label", Vector3.ZERO, Vector3(0, 40, 0))
	k.box("paper", Vector3(0.055, 0.05, 0.003), Vector3(0, 0.15, 0.067), Vector3.ZERO, 0.0)
	_liquid("liquid_cyan", 0.062, 0.045, 0.225)
	_bubbles(0.05, 0.08, 0.21, 4, 0.005)


func _jar_sealed() -> void:
	k.use("Glass")
	k.lathe("glass_tank", [Vector2(0.0, 0.055), Vector2(0.11, 0.055), Vector2(0.118, 0.065), Vector2(0.118, 0.21), Vector2(0.11, 0.235), Vector2(0.095, 0.25)], Vector3.ZERO)
	k.use("Metal")
	k.cyl("navy", 0.12, 0.014, Vector3(0, 0.052, 0), Vector3.ZERO, -1.0, 28)
	k.cyl("hull_light", 0.126, 0.045, Vector3(0, 0.023, 0), Vector3.ZERO, -1.0, 28)
	k.cyl("navy", 0.112, 0.012, Vector3(0, 0.254, 0), Vector3.ZERO, -1.0, 28)
	k.cyl("hull_light", 0.126, 0.036, Vector3(0, 0.277, 0), Vector3.ZERO, -1.0, 28)
	k.cyl("accent_bio", 0.121, 0.01, Vector3(0, 0.298, 0), Vector3.ZERO, -1.0, 28)
	k.cyl("hull_light", 0.121, 0.016, Vector3(0, 0.309, 0), Vector3.ZERO, 0.1, 28)
	for i in 3:
		var a := TAU * i / 3
		var d := Vector3(sin(a), 0, cos(a)) * 0.138
		for y: float in [0.025, 0.277]:
			k.cyl("hull_light", 0.022, 0.034, d + Vector3(0, y, 0), Vector3.ZERO, -1.0, 12)
			k.cyl("metal_dark", 0.011, 0.054, d + Vector3(0, y, 0), Vector3.ZERO, -1.0, 6)
		k.cyl("metal", 0.006, 0.25, d + Vector3(0, 0.15, 0), Vector3.ZERO, -1.0, 8)
	k.box("tag_red", Vector3(0.022, 0.055, 0.012), Vector3(0.075, 0.05, 0.1), Vector3(0, 37, 0))
	k.cyl("metal_dark", 0.014, 0.016, Vector3(0.05, 0.322, 0.04), Vector3.ZERO, -1.0, 6)
	k.use("Handle")
	k.tube("metal", [Vector3(-0.06, 0.315, 0), Vector3(-0.06, 0.385, 0), Vector3(0.06, 0.385, 0), Vector3(0.06, 0.315, 0)], 0.008, 0.02)
	k.cyl("frame_blue", 0.014, 0.08, Vector3(0, 0.385, 0), Vector3(0, 0, 90), -1.0, 12)
	k.use("Label", Vector3.ZERO, Vector3(0, 22, 0))
	k.box("paper", Vector3(0.075, 0.05, 0.004), Vector3(0, 0.15, 0.12), Vector3.ZERO, 0.0)
	_liquid("liquid_bio", 0.111, 0.06, 0.195)
	_bubbles(0.09, 0.08, 0.18, 4, 0.006)


func _sample_storage() -> void:
	k.use("Shelf")
	k.slab("hull_mid", Vector3(2.8, 2.2, 0.06), 0.05, Vector3(0, 1.1, -0.27))
	for row in 4:
		var y := 0.42 + 0.62 * row
		if row < 3:
			k.box("hull_light", Vector3(2.7, 0.05, 0.5), Vector3(0, y, 0))
			k.box("accent_bio", Vector3(2.7, 0.03, 0.012), Vector3(0, y, 0.254))
			k.tube("metal", [Vector3(-1.35, y + 0.13, 0.22), Vector3(1.35, y + 0.13, 0.22)], 0.009, 0.0, 0.0, false, 6)
	for side: float in [-1.0, 1.0]:
		k.box("frame_blue", Vector3(0.07, 2.2, 0.54), Vector3(1.365 * side, 1.1, 0), Vector3.ZERO, 0.02)
	k.box("frame_blue", Vector3(2.7, 0.07, 0.54), Vector3(0, 2.165, 0), Vector3.ZERO, 0.02)
	for i in 3:
		k.panel("hull_light", 0.86, 0.3, Vector3(-0.89 + 0.89 * i, 0.22, 0.24))
		k.rail(Vector3(-1.0 + 0.89 * i, 0.24, 0.25), Vector3(-0.78 + 0.89 * i, 0.24, 0.25), Vector3(0, 0, 0.04), 0.012)
	k.box("hull_mid", Vector3(2.66, 0.38, 0.46), Vector3(0, 0.2, 0))


# ================================================================ скафандр
func _spacesuit_booth() -> void:
	k.use("Booth")
	k.cabinet(Vector3(1.3, 2.35, 0.72), -0.32, "hull_mid", "frame_blue", 0.08)
	k.cyl("metal_dark", 0.15, 0.04, Vector3(0, 2.24, 0.1))
	k.slab("tag_yellow", Vector3(0.02, 0.3, 0.2), 0.008, Vector3(0.565, 1.5, 0.14))
	k.note(0.17, 0.24, Vector3(0.552, 1.48, 0.14), Vector3(0, -90, 0))
	k.use("LampLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.cyl("light_panel", 0.11, 0.02, Vector3(0, 2.215, 0.1))
	k.use("Suit")
	for side: float in [-1.0, 1.0]:
		k.ball("hull_mid", Vector3(0.2, 0.14, 0.34), Vector3(0.15 * side, 0.15, 0.12), Vector3(0, 10 * side, 0), 0.7)
		k.ball("cloth_white", Vector3(0.2, 0.26, 0.24), Vector3(0.15 * side, 0.27, 0.06), Vector3.ZERO, 0.7)
		k.tube("cloth_white", [Vector3(0.15 * side, 0.3, 0.06), Vector3(0.15 * side, 0.62, 0.07), Vector3(0.12 * side, 0.98, 0.04)], 0.118, 0.1, 0.0, false, 16)
		for y: float in [0.42, 0.6, 0.66, 0.72]:
			k.ring("cloth_white", 0.112, 0.022, Vector3(0.15 * side, y, 0.066), Vector3(90, 0, 0), 20, 6)
		k.slab("cloth_beige", Vector3(0.12, 0.14, 0.02), 0.02, Vector3(0.14 * side, 0.82, 0.175))
		# Рука чуть отведена в сторону.
		k.ball("cloth_white", Vector3(0.27, 0.26, 0.27), Vector3(0.27 * side, 1.44, 0.04), Vector3.ZERO, 0.85)
		k.tube("cloth_white", [Vector3(0.29 * side, 1.42, 0.04), Vector3(0.38 * side, 1.16, 0.06), Vector3(0.42 * side, 0.96, 0.12)], 0.092, 0.1, 0.0, false, 14)
		for p: Vector3 in [Vector3(0.36, 1.22, 0.055), Vector3(0.38, 1.16, 0.06), Vector3(0.39, 1.1, 0.075)]:
			k.ring("cloth_white", 0.088, 0.02, p * Vector3(side, 1, 1), Vector3(90, 0, 20 * side), 18, 6)
		k.cyl("metal", 0.085, 0.035, Vector3(0.424 * side, 0.94, 0.125), Vector3(-12, 0, 10 * side))
		k.ball("tag_blue", Vector3(0.13, 0.19, 0.11), Vector3(0.435 * side, 0.83, 0.15), Vector3(-10, 0, 6 * side), 0.7)
		k.ball("tag_blue", Vector3(0.05, 0.1, 0.05), Vector3(0.37 * side, 0.84, 0.18), Vector3(0, 0, -20 * side))
		k.tube("strap", [Vector3(0.17 * side, 1.58, 0.06), Vector3(0.17 * side, 1.5, 0.2), Vector3(0.1 * side, 1.28, 0.25), Vector3(0.24 * side, 1.02, 0.12)], 0.02, 0.08, 0.0, false, 6)
	k.ball("cloth_white", Vector3(0.46, 0.34, 0.34), Vector3(0, 1.0, 0.04), Vector3.ZERO, 0.7)
	k.ball("cloth_white", Vector3(0.54, 0.62, 0.4), Vector3(0, 1.3, 0.04), Vector3.ZERO, 0.65, 24)
	k.ball("cloth_white", Vector3(0.46, 0.66, 0.2), Vector3(0, 1.36, -0.2), Vector3.ZERO, 0.4)
	k.cyl("metal", 0.17, 0.045, Vector3(0, 1.6, 0.04))
	k.lathe("strap", [Vector2(0.225, -0.025), Vector2(0.235, -0.025), Vector2(0.235, 0.025), Vector2(0.225, 0.025)], Vector3(0, 1.04, 0.04))
	k.box("metal", Vector3(0.08, 0.06, 0.02), Vector3(0, 1.04, 0.275))
	k.slab("tag_red", Vector3(0.012, 0.028, 0.1), 0.004, Vector3(-0.395, 1.475, 0.06), Vector3(0, 0, -14))
	k.slab("tag_green", Vector3(0.012, 0.028, 0.1), 0.004, Vector3(-0.402, 1.447, 0.06), Vector3(0, 0, -14))
	k.use("Helmet", Vector3(0, 1.8, 0.05))
	k.ball("cloth_white", Vector3(0.42, 0.42, 0.42), Vector3.ZERO, Vector3.ZERO, 1.0, 28)
	k.ball("hull_light", Vector3(0.37, 0.31, 0.2), Vector3(0, 0.0, 0.135), Vector3.ZERO, 0.9, 24)
	k.ball("foil", Vector3(0.33, 0.27, 0.2), Vector3(0, 0.0, 0.155), Vector3.ZERO, 0.9, 24)
	for side: float in [-1.0, 1.0]:
		k.cyl("hull_light", 0.06, 0.05, Vector3(0.2 * side, 0, 0.02), Vector3(0, 0, 90))
	k.use("ChestPack")
	k.slab("hull_light", Vector3(0.27, 0.19, 0.1), 0.02, Vector3(0, 1.4, 0.27))
	k.box("hull_mid", Vector3(0.05, 0.1, 0.02), Vector3(0.0, 1.41, 0.325))
	for p: Vector2 in [Vector2(-0.09, 1.44), Vector2(-0.09, 1.38), Vector2(0.09, 1.43)]:
		k.cyl("hull_mid", 0.02, 0.03, Vector3(p.x, p.y, 0.33), Vector3(90, 0, 0), -1.0, 12)
	for side: float in [-1.0, 1.0]:
		for row in 2:
			var y := 1.24 - 0.1 * row
			k.cyl("tag_blue" if row == 0 else "metal_dark", 0.034, 0.03, Vector3(0.1 * side, y, 0.25), Vector3(90, 0, 0), -1.0, 14)
			k.tube("tag_blue" if row == 0 else "metal", [Vector3(0.1 * side, y, 0.26), Vector3(0.16 * side, y - 0.03, 0.33), Vector3(0.29 * side, y - 0.06, 0.2), Vector3(0.27 * side, y - 0.02, -0.08)], 0.02, 0.1, 0.02)


# =================================================================== шкафы
func _instrument_rack() -> void:
	k.use("Frame")
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.19, 0.29]:
			k.box("hull_mid", Vector3(0.11, 2.2, 0.11), Vector3(0.545 * x, 1.15, z), Vector3.ZERO, 0.025)
		for y: float in [0.06, 2.24]:
			k.box("hull_mid", Vector3(0.11, 0.12, 0.58), Vector3(0.545 * x, y, 0.05), Vector3.ZERO, 0.025)
	for y: float in [0.06, 2.24]:
		k.box("hull_mid", Vector3(1.2, 0.12, 0.6), Vector3(0, y, 0.05), Vector3.ZERO, 0.03)
	k.bolts(1.1, 2.18, Vector3(0, 1.15, 0.352), Vector3.ZERO, 0.018)
	k.box("navy", Vector3(1.08, 2.1, 0.46), Vector3(0, 1.15, 0.0))
	k.use("Handrails")
	for x: float in [-1.0, 1.0]:
		k.rail(Vector3(0.545 * x, 0.3, 0.35), Vector3(0.545 * x, 2.0, 0.35), Vector3(0, 0, 0.07), 0.021, "handrail", "handrail")
	k.box("tag_red", Vector3(0.12, 0.11, 0.12), Vector3(-0.545, 0.27, 0.29))
	# Пять сменных блоков, сверху вниз; каждый — отдельная часть.
	var blocks := [["BlockSwitches", 1.99, 0.32], ["BlockScreen", 1.555, 0.49], ["BlockVents", 1.1, 0.36], ["BlockDrawer", 0.7, 0.38], ["BlockPower", 0.31, 0.34]]
	for b: Array in blocks:
		var h: float = b[2]
		k.use(b[0], Vector3(0, b[1], 0.3))
		k.slab("hull_light", Vector3(0.95, h, 0.1), 0.03, Vector3.ZERO, Vector3.ZERO, 0.02)
		k.bolts(0.86, h - 0.08, Vector3(0, 0, 0.052), Vector3.ZERO, 0.014)
		for side: float in [-1.0, 1.0]:
			k.slab("hull_light", Vector3(0.34, h, 0.03), 0.03, Vector3(0.595 * side, 0, -0.25), Vector3(0, 90 * side, 0))
		if b[0] in ["BlockSwitches", "BlockVents", "BlockPower"]:
			for side: float in [-1.0, 1.0]:
				k.rail(Vector3(0.39 * side, -h * 0.28, 0.05), Vector3(0.39 * side, h * 0.28, 0.05), Vector3(0, 0, 0.04), 0.011, "metal")
	k.use("BlockSwitches")
	k.slab("hull_mid", Vector3(0.68, 0.22, 0.012), 0.015, Vector3(0, 0, 0.054))
	k.tf = Kit.pose(Vector3(0, 0, 0.058))
	for i in 4:
		k.rocker(-0.27 + 0.085 * i, 0.03, 0.04, 0.075, i != 3)
		k.cyl("hull_light", 0.014, 0.014, Vector3(-0.27 + 0.085 * i, -0.065, 0.006), Vector3(90, 0, 0), -1.0, 10)
	for i in 6:
		if i % 3 < 2:
			k.cyl("metal_dark", 0.02, 0.02, Vector3(0.09 + 0.085 * (i % 3), 0.05 - 0.1 * (i / 3), 0.01), Vector3(90, 0, 0), -1.0, 12)
		else:
			k.knob(0.27, 0.05 - 0.1 * (i / 3), 0.028)
	k.use("BlockScreen")
	k.screen(0.36, 0.28, Vector3(-0.15, 0.0, 0.06), Vector3.ZERO, 0.045, "hull_mid", 0.05)
	k.slab("tag_blue", Vector3(0.19, 0.08, 0.006), 0.008, Vector3(0.28, 0.12, 0.053))
	k.tf = Kit.pose(Vector3(0, 0, 0.052))
	k.knob(0.16, -0.06, 0.03)
	k.knob(0.16, -0.15, 0.03)
	k.slab("metal_dark", Vector3(0.055, 0.17, 0.01), 0.015, Vector3(0.32, -0.1, 0.004))
	k.cyl("hull_mid", 0.03, 0.04, Vector3(0.32, -0.13, 0.02), Vector3(90, 0, 0))
	k.use("BlockVents")
	k.slab("hull_mid", Vector3(0.64, 0.26, 0.014), 0.02, Vector3(0, 0, 0.054))
	for x: float in [-0.15, 0.15]:
		k.vents(0.26, 0.032, 7, Vector3(x, 0, 0.063))
	k.use("BlockDrawer")
	k.slab("hull_light", Vector3(0.76, 0.28, 0.02), 0.025, Vector3(0, 0, 0.055))
	k.rail(Vector3(-0.17, 0.02, 0.065), Vector3(0.17, 0.02, 0.065), Vector3(0, 0, 0.06), 0.019, "handrail", "handrail")
	k.slab("paper", Vector3(0.14, 0.05, 0.006), 0.006, Vector3(0.24, -0.08, 0.067))
	k.use("BlockPower")
	k.slab("metal_dark", Vector3(0.14, 0.22, 0.03), 0.02, Vector3(-0.24, 0, 0.06))
	for y: float in [-0.05, 0.05]:
		k.cyl("hull_mid", 0.036, 0.04, Vector3(-0.23, y, 0.08), Vector3(90, 0, 0), -1.0, 14)
	k.slab("tag_blue", Vector3(0.1, 0.04, 0.006), 0.006, Vector3(-0.08, 0.06, 0.053))
	for y: float in [-0.07, 0.06]:
		k.flat_ring("metal_dark", 0.042, 0.026, 0.03, Vector3(0.28, y, 0.06), Vector3.ZERO, 18)
	k.use("ScreenLit", Vector3.ZERO, Vector3.ZERO, "BlockScreen", true)
	k.glow("image_blue", 0.35, 0.27, Vector3(-0.15, 0, 0.062))
	k.graph("glow_bridge", 0.35, 0.27, Vector3(-0.15, 0, 0.062))
	k.use("LampsLit", Vector3.ZERO, Vector3.ZERO, "BlockSwitches", true)
	for i in 3:
		k.ball("lamp_on" if i else "glow_bridge", Vector3.ONE * 0.022, Vector3(-0.27 + 0.085 * i, -0.065, 0.072), Vector3.ZERO, 1.0, 8)


func _cargo_rack() -> void:
	k.use("Frame")
	k.cabinet(Vector3(1.25, 2.3, 0.6), -0.25, "hull_mid")
	const SHELVES := [0.46, 0.86, 1.31, 1.75]
	const DIVIDER := [-0.19, 0.17, -0.19, 0.17]
	const TOPS := [0.83, 1.28, 1.72, 2.23]
	for i in 4:
		k.box("frame_blue", Vector3(1.12, 0.045, 0.54), Vector3(0, SHELVES[i], 0.06))
		k.box("frame_blue", Vector3(0.045, TOPS[i] - SHELVES[i], 0.54), Vector3(DIVIDER[i], (TOPS[i] + SHELVES[i]) * 0.5, 0.06))
	k.use("Drawers")
	k.box("frame_blue", Vector3(1.12, 0.38, 0.5), Vector3(0, 0.26, 0.05))
	for x: float in [-0.28, 0.28]:
		k.panel("frame_blue", 0.52, 0.34, Vector3(x, 0.255, 0.31))
		k.rail(Vector3(x - 0.13, 0.31, 0.32), Vector3(x + 0.13, 0.31, 0.32), Vector3(0, 0, 0.05), 0.017, "handrail", "handrail")
	k.use("Handrails")
	for side: float in [-1.0, 1.0]:
		k.rail(Vector3(0.59 * side, 0.98, 0.355), Vector3(0.59 * side, 1.5, 0.355), Vector3(0, 0, 0.07), 0.02, "handrail", "handrail")
	k.use("Bags")
	k.bag(Vector3(0.66, 0.36, 0.44), Vector3(-0.19, 1.965, 0.1), "cloth_white", "tag_red")
	k.bag(Vector3(0.3, 0.38, 0.42), Vector3(0.38, 1.97, 0.1), "cloth_beige", "", "v")
	k.bag(Vector3(0.3, 0.36, 0.42), Vector3(-0.38, 1.515, 0.1), "cloth_white", "", "v")
	k.bag(Vector3(0.68, 0.34, 0.42), Vector3(0.18, 1.505, 0.08), "cloth_beige", "tag_yellow")
	k.bag(Vector3(0.7, 0.37, 0.5), Vector3(-0.19, 1.07, 0.15), "cloth_white", "tag_yellow")
	k.bag(Vector3(0.3, 0.36, 0.42), Vector3(0.38, 1.07, 0.1), "cloth_beige", "", "v")
	k.bag(Vector3(0.29, 0.31, 0.42), Vector3(-0.38, 0.645, 0.08), "cloth_beige", "", "v")
	k.bag(Vector3(0.66, 0.31, 0.44), Vector3(0.18, 0.645, 0.1), "cloth_white", "tag_blue")
	k.use("Nets")
	k.net(0.72, 0.38, Vector3(0.18, 1.51, 0.325))
	k.net(0.32, 0.34, Vector3(-0.38, 0.65, 0.325), 4, 4)


func _crew_lockers() -> void:
	k.use("Frame")
	k.cabinet(Vector3(1.4, 2.05, 0.54), -0.22, "cream")
	for x: float in [-0.215, 0.215]:
		k.box("frame_blue", Vector3(0.04, 1.93, 0.5), Vector3(x, 1.025, 0.05))
	for i in 3:
		var nm: String = ["DoorDrawing", "DoorPhoto", "DoorCornflower"][i]
		var open := i == 2
		# Первые две дверцы закрыты, третья приоткрыта: петли у неё справа.
		k.use(nm, Vector3([-0.625, -0.195, 0.625][i], 1.025, 0.3), Vector3(0, 38 if open else 0, 0))
		var mid := 0.195 * (-1.0 if open else 1.0)
		k.slab("cream", Vector3(0.385, 1.86, 0.035), 0.04, Vector3(mid, 0, 0))
		k.bolts(0.31, 1.78, Vector3(mid, 0, 0.018))
		k.vents(0.2, 0.035, 4, Vector3(mid, -0.78, 0.018), Vector3.ZERO, "hull_mid")
		for y: float in [-0.66, 0.0, 0.66]:
			k.box("metal_dark", Vector3(0.08, 0.11, 0.02), Vector3(mid * 0.18, y, 0.022))
			k.cyl("metal_dark", 0.015, 0.11, Vector3(0, y, 0.022), Vector3.ZERO, -1.0, 10)
		k.rail(Vector3(mid * 1.65, -0.3, 0.02), Vector3(mid * 1.65, 0.12, 0.02), Vector3(0, 0, 0.065), 0.019)
		k.tf = Kit.pose(Vector3(mid * 0.92, 0.36, 0.02), Vector3(0, 0, -2 if i == 0 else 2))
		match i:
			0:      # детский рисунок: домик и солнце
				k.box("paper", Vector3(0.25, 0.29, 0.003), Vector3.ZERO, Vector3.ZERO, 0.0)
				k.box("tag_yellow", Vector3(0.12, 0.08, 0.003), Vector3(0, -0.05, 0.003), Vector3.ZERO, 0.0)
				k.prism("tag_red", PackedVector2Array([Vector2(0.08, 0), Vector2(0, 0.065), Vector2(-0.08, 0)]), 0.003, Kit.pose(Vector3(0, -0.01, 0.003)))
				k.box("tag_red", Vector3(0.026, 0.045, 0.003), Vector3(0.005, -0.068, 0.005), Vector3.ZERO, 0.0)
				k.box("tag_blue", Vector3(0.022, 0.022, 0.003), Vector3(-0.035, -0.045, 0.005), Vector3.ZERO, 0.0)
				k.box("tag_green", Vector3(0.21, 0.02, 0.003), Vector3(0, -0.1, 0.003), Vector3.ZERO, 0.0)
				k.cyl("handrail", 0.024, 0.003, Vector3(0.075, 0.095, 0.003), Vector3(90, 0, 0), -1.0, 14)
				k.ball("tag_blue", Vector3(0.07, 0.03, 0.004), Vector3(-0.065, 0.09, 0.003))
			1:      # фотография семьи без лиц
				k.box("paper", Vector3(0.19, 0.18, 0.003), Vector3.ZERO, Vector3.ZERO, 0.0)
				k.box("leaf", Vector3(0.16, 0.12, 0.003), Vector3(0, 0.015, 0.002), Vector3.ZERO, 0.0)
				for p: Array in [[-0.035, 0.06, "tag_blue"], [0.035, 0.055, "tag_red"], [0.0, 0.035, "tag_yellow"]]:
					k.box(p[2], Vector3(0.03, p[1], 0.003), Vector3(p[0], p[1] * 0.5 - 0.045, 0.004), Vector3.ZERO, 0.0)
					k.cyl("cloth_beige", 0.011, 0.003, Vector3(p[0], p[1] - 0.035, 0.004), Vector3(90, 0, 0), -1.0, 10)
			2:      # наклейка с васильком
				k.tube("leaf", [Vector3(0, 0.05, 0.004), Vector3(0.005, -0.04, 0.004), Vector3(0, -0.13, 0.004)], 0.004, 0.0, 0.0, false, 5)
				k.ball("leaf", Vector3(0.02, 0.07, 0.005), Vector3(0.018, -0.07, 0.004), Vector3(0, 0, -25))
				for p in 8:
					var d := Vector3.UP.rotated(Vector3.BACK, TAU * p / 8)
					k.ball("tag_blue", Vector3(0.026, 0.06, 0.006), Vector3(0, 0.07, 0.005) + d * 0.034, Vector3(0, 0, 45 * p))
				k.ball("accent_micro", Vector3(0.03, 0.03, 0.01), Vector3(0, 0.07, 0.007))
	k.use("Contents")
	k.box("frame_blue", Vector3(0.38, 0.03, 0.44), Vector3(0.43, 1.66, 0.03))
	k.ball("cloth_white", Vector3(0.32, 0.09, 0.34), Vector3(0.43, 1.79, 0.03), Vector3.ZERO, 0.4)
	k.ball("cloth_blue", Vector3(0.32, 0.09, 0.34), Vector3(0.43, 1.71, 0.03), Vector3.ZERO, 0.4)
	k.tube("metal", [Vector3(0.24, 1.58, 0.03), Vector3(0.62, 1.58, 0.03)], 0.009)
	k.ball("cloth_blue", Vector3(0.2, 0.62, 0.36), Vector3(0.42, 1.2, 0.03), Vector3.ZERO, 0.5)
	k.tube("cloth_blue", [Vector3(0.4, 1.45, 0.16), Vector3(0.38, 1.1, 0.2), Vector3(0.39, 0.84, 0.19)], 0.05, 0.1, 0.0, false, 12)
	for i in 4:
		k.ball("cloth_blue" if i % 2 == 0 else "cloth_white", Vector3(0.33, 0.1, 0.36), Vector3(0.43, 0.16 + 0.085 * i, 0.03), Vector3.ZERO, 0.4)
	k.net(0.36, 0.42, Vector3(0.43, 0.34, 0.24), 5, 5)


func _incubator() -> void:
	k.use("Body")
	k.cabinet(Vector3(1.1, 1.9, 0.66), -0.33, "hull_light")
	k.slab("hull_light", Vector3(0.98, 1.28, 0.5), 0.04, Vector3(0, 1.17, 0.09))
	k.bolts(0.9, 1.2, Vector3(0, 1.17, 0.342), Vector3.ZERO, 0.014)
	k.vents(0.13, 0.026, 5, Vector3(0.34, 0.62, 0.342), Vector3.ZERO, "hull_mid")
	for y: float in [0.72, 1.56]:
		k.slab("metal_dark", Vector3(0.11, 0.15, 0.016), 0.015, Vector3(-0.42, y, 0.345))
		k.slab("hull_mid", Vector3(0.045, 0.09, 0.016), 0.01, Vector3(-0.41, y, 0.354))
	k.rail(Vector3(0.515, 0.82, 0.335), Vector3(0.515, 1.42, 0.335), Vector3(0, 0, 0.08), 0.02)
	k.use("Door")
	var c := Vector3(0, 1.15, 0.34)
	k.cyl("frame_blue", 0.41, 0.03, c, Vector3(90, 0, 0), -1.0, 40)
	k.flat_ring("metal", 0.375, 0.285, 0.07, c + Vector3(0, 0, 0.035), Vector3.ZERO, 40)
	for i in 8:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 8 + 0.39) * 0.33
		k.bolt(c + d + Vector3(0, 0, 0.072), Vector3.ZERO, 0.016)
	k.cyl("metal_dark", 0.024, 0.34, c + Vector3(-0.43, 0, 0.03), Vector3.ZERO, -1.0, 14)
	for y: float in [-0.1, 0.1]:
		k.box("metal_dark", Vector3(0.14, 0.05, 0.04), c + Vector3(-0.38, y, 0.04))
	k.cyl("screen_off", 0.287, 0.012, c + Vector3(0, 0, 0.012), Vector3(90, 0, 0), -1.0, 36, 0.0)
	k.use("DishesLit", Vector3.ZERO, Vector3.ZERO, "", true)      # ряды чашек в зелёном свете
	k.cyl("image_green", 0.285, 0.008, c + Vector3(0, 0, 0.018), Vector3(90, 0, 0), -1.0, 36, 0.0)
	for r in 4:
		var y := -0.17 + 0.115 * r
		k.box("navy", Vector3(sqrt(0.28 * 0.28 - y * y) * 1.92, 0.01, 0.02), c + Vector3(0, y - 0.02, 0.03), Vector3.ZERO, 0.0)
		for i in 4 if r in [1, 2] else 2:
			var x := 0.12 * (i - (1.5 if r in [1, 2] else 0.5))
			k.cyl("culture", 0.048, 0.022, c + Vector3(x, y, 0.028), Vector3.ZERO, -1.0, 14)
	k.use("Window")
	k.cyl("glass_tank", 0.287, 0.01, c + Vector3(0, 0, 0.055), Vector3(90, 0, 0), -1.0, 36, 0.0)
	k.use("Display")
	k.slab("frame_blue", Vector3(0.34, 0.21, 0.05), 0.03, Vector3(0.0, 1.7, 0.355))
	k.slab("screen_off", Vector3(0.2, 0.14, 0.006), 0.012, Vector3(-0.045, 1.7, 0.381), Vector3.ZERO, 0.0)
	for i in 3:
		k.slab(["accent_bio", "hull_mid", "metal_dark"][i], Vector3(0.045, 0.034, 0.02), 0.008, Vector3(0.115, 1.755 - 0.055 * i, 0.385))
	k.tube("cable", [Vector3(0.17, 1.7, 0.36), Vector3(0.25, 1.71, 0.37), Vector3(0.28, 1.66, 0.36)], 0.006, 0.03, 0.0, false, 6)
	k.box("tag_green", Vector3(0.17, 0.1, 0.006), Vector3(0.3, 1.6, 0.348), Vector3(0, 0, -2), 0.0)
	k.use("Drawer")
	k.box("frame_blue", Vector3(0.98, 0.42, 0.5), Vector3(0, 0.29, 0.07))
	k.slab("hull_light", Vector3(0.95, 0.37, 0.03), 0.03, Vector3(0, 0.285, 0.325))
	k.frame("hull_light", Vector3(0.78, 0.25, 0.014), 0.03, 0.02, Vector3(0, 0.27, 0.345))
	k.slab("frame_blue", Vector3(0.36, 0.09, 0.02), 0.025, Vector3(0, 0.42, 0.345))
	k.rail(Vector3(-0.12, 0.42, 0.352), Vector3(0.12, 0.42, 0.352), Vector3(0, 0, 0.045), 0.014, "metal")
	k.bolts(0.88, 0.3, Vector3(0, 0.285, 0.342), Vector3.ZERO, 0.014)
	k.use("DisplayLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.slab("image_green", Vector3(0.19, 0.13, 0.004), 0.01, Vector3(-0.045, 1.7, 0.386), Vector3.ZERO, 0.0)
	k.box("glow_bio", Vector3(0.1, 0.07, 0.003), Vector3(-0.08, 1.71, 0.39), Vector3.ZERO, 0.0)
	for i in 3:
		k.box("glow_bio", Vector3(0.045, 0.012, 0.003), Vector3(0.015, 1.74 - 0.03 * i, 0.39), Vector3.ZERO, 0.0)


func _sample_freezer() -> void:
	k.use("Body")
	k.cabinet(Vector3(1.15, 2.1, 0.68), -0.34, "hull_light")
	k.slab("frame_blue", Vector3(1.02, 1.97, 0.5), 0.08, Vector3(0, 1.05, 0.07))
	for side: float in [-1.0, 1.0]:
		k.box("accent_micro", Vector3(0.024, 1.88, 0.17), Vector3(0.575 * side, 1.05, 0.02), Vector3.ZERO, 0.004)
	k.use("Seal")
	k.frame("rubber", Vector3(1.0, 1.92, 0.03), 0.09, 0.05, Vector3(0, 1.05, 0.33))
	k.use("Frost")      # иней у щелей и под окошком
	for f: Array in [[-0.47, 1.93, 0.1, 0.05], [0.36, 1.985, 0.2, 0.03], [-0.475, 1.2, 0.03, 0.36], [0.475, 0.66, 0.03, 0.3], [-0.3, 0.115, 0.34, 0.03], [0.44, 0.14, 0.12, 0.05], [-0.475, 0.5, 0.035, 0.22], [0.47, 1.8, 0.04, 0.14]]:
		k.ball("frost", Vector3(f[2] * 1.2, f[3] * 1.2, 0.035), Vector3(f[0], f[1], 0.345), Vector3.ZERO, 0.6, 12)
	k.use("Door", Vector3(-0.49, 1.05, 0.34))      # ось вращения — на петлях слева
	k.slab("hull_light", Vector3(0.89, 1.81, 0.07), 0.07, Vector3(0.49, 0, 0.02), Vector3.ZERO, 0.02)
	k.bolts(0.76, 1.68, Vector3(0.49, 0, 0.058), Vector3.ZERO, 0.018)
	for y: float in [-0.64, 0.64]:
		k.cyl("metal", 0.036, 0.22, Vector3(-0.01, y, 0.05), Vector3.ZERO, -1.0, 16)
		k.slab("metal", Vector3(0.2, 0.14, 0.03), 0.02, Vector3(0.12, y, 0.068))
		k.bolts(0.12, 0.08, Vector3(0.14, y, 0.085), Vector3.ZERO, 0.011)
	k.slab("metal", Vector3(0.19, 0.36, 0.03), 0.04, Vector3(0.24, 0.3, 0.062))
	k.slab("screen_off", Vector3(0.14, 0.3, 0.006), 0.025, Vector3(0.24, 0.3, 0.078), Vector3.ZERO, 0.0)
	k.ball("frost", Vector3(0.2, 0.06, 0.03), Vector3(0.24, 0.11, 0.06), Vector3.ZERO, 0.7, 12)
	for i in 5:
		var y := 0.42 - 0.062 * i
		k.slab("metal", Vector3(0.14, 0.048, 0.012), 0.006, Vector3(0.43, y, 0.06))
		k.box("paper", Vector3(0.1, 0.032, 0.004), Vector3(0.43, y, 0.068), Vector3.ZERO, 0.0)
		k.box(["tag_red", "tag_yellow", "tag_yellow", "tag_green", "tag_blue"][i], Vector3(0.1, 0.012, 0.004), Vector3(0.43, y + 0.01, 0.07), Vector3.ZERO, 0.0)
	k.use("DoorLever", Vector3(0.8, 0.0, 0.07), Vector3.ZERO, "Door")      # длинный рычаг
	k.box("metal", Vector3(0.05, 1.34, 0.035), Vector3(0, 0, 0.075))
	k.slab("metal_dark", Vector3(0.12, 0.2, 0.02), 0.015, Vector3(-0.01, 0, 0.0))
	k.cyl("metal", 0.045, 0.1, Vector3(0, 0, 0.05), Vector3(90, 0, 0))
	for y: float in [-0.56, 0.56]:
		k.slab("metal_dark", Vector3(0.16, 0.1, 0.02), 0.012, Vector3(-0.03, y, 0.0))
		k.box("metal", Vector3(0.1, 0.06, 0.08), Vector3(0, y, 0.05))
		k.box("metal", Vector3(0.14, 0.035, 0.025), Vector3(0.1, y, 0.035))
		k.box("metal_dark", Vector3(0.045, 0.14, 0.05), Vector3(0.155, y, 0.0))
	k.use("GaugeLit", Vector3.ZERO, Vector3.ZERO, "Door", true)
	k.frame("glow_bridge", Vector3(0.036, 0.24, 0.004), 0.018, 0.005, Vector3(0.215, 0.3, 0.083))
	k.slab("glow_bridge", Vector3(0.018, 0.12, 0.004), 0.009, Vector3(0.215, 0.245, 0.083), Vector3.ZERO, 0.0)
	for i in 10:
		k.box("glow_bridge", Vector3(0.03 if i % 3 == 0 else 0.018, 0.004, 0.003), Vector3(0.275, 0.2 + 0.0225 * i, 0.083), Vector3.ZERO, 0.0)


# ==================================================== стол с макетом станции
## Стол в центре узла. Макет повторяет план из build_station.gd в масштабе MAP,
## поэтому предмет нельзя поворачивать: модули макета смотрят на свои люки.
const MAP := 0.036
## Модуль: угол от севера по часовой, длина перехода, перепад высоты (как LINKS).
const MAP_LINKS := {"bridge": [0.0, 5.0, 0.0], "bio": [90.0, 6.0, 0.0], "tech": [150.0, 6.0, -1.2], "micro": [240.0, 5.5, 0.8]}
const MAP_IMAGES := {"bridge": "image_blue", "bio": "image_green", "tech": "image_amber", "micro": "image_violet"}


func _station_map() -> void:
	k.use("Pedestal")
	k.cyl("metal_dark", 0.64, 0.05, Vector3(0, 0.025, 0), Vector3.ZERO, -1.0, 40)
	k.lathe("frame_blue", [Vector2(0.58, 0.05), Vector2(0.58, 0.15), Vector2(0.54, 0.19), Vector2(0.42, 0.22)], Vector3.ZERO, Vector3.ZERO, 40)
	k.lathe("hull_mid", [Vector2(0.42, 0.2), Vector2(0.4, 0.3), Vector2(0.4, 0.56), Vector2(0.5, 0.68), Vector2(0.78, 0.8)], Vector3.ZERO, Vector3.ZERO, 40)
	for i in 6:
		k.tf = Kit.pose(Vector3.ZERO, Vector3(0, 15 + 60 * i, 0))
		k.panel("hull_light", 0.26, 0.26, Vector3(0, 0.43, 0.4))
		if i % 2:
			k.vents(0.13, 0.032, 4, Vector3(0, 0.43, 0.415))
		else:
			k.slab("metal_dark", Vector3(0.09, 0.03, 0.012), 0.01, Vector3(0, 0.49, 0.415))
		# Рёбра жёсткости держат столешницу.
		k.tf = Kit.pose(Vector3.ZERO, Vector3(0, 45 + 60 * i, 0))
		k.prism("frame_blue", PackedVector2Array([Vector2(0.38, 0.2), Vector2(0.46, 0.2), Vector2(0.46, 0.58), Vector2(0.8, 0.76), Vector2(0.8, 0.82), Vector2(0.38, 0.7)]), 0.05, Kit.pose(Vector3.ZERO, Vector3(0, -90, 0)), 0.01)
	k.use("FootLoops")
	for a: float in [75.0, 195.0, 285.0]:
		k.tf = Kit.pose(Vector3.ZERO, Vector3(0, 180.0 - a, 0))
		k.foot_loop(-0.13, 0.77, 0.12)
		k.foot_loop(0.13, 0.77, 0.12)

	k.use("Top")
	k.lathe("frame_blue", [Vector2(0.7, 0.78), Vector2(0.92, 0.79), Vector2(0.95, 0.82), Vector2(0.95, 0.87), Vector2(0.93, 0.89)], Vector3.ZERO, Vector3.ZERO, 56)
	k.lathe("hull_light", [Vector2(0.93, 0.885), Vector2(0.92, 0.905), Vector2(0.8, 0.905), Vector2(0.79, 0.885)], Vector3.ZERO, Vector3.ZERO, 56)
	k.cyl("navy", 0.8, 0.02, Vector3(0, 0.875, 0), Vector3.ZERO, -1.0, 56)
	for r: float in [0.26, 0.45, 0.64]:      # разметка поля
		k.ring("frame_blue", r, 0.003, Vector3(0, 0.885, 0), Vector3(90, 0, 0), 48, 4)
	for i in 12:
		k.tf = Kit.pose(Vector3.ZERO, Vector3(0, 30 * i, 0))
		k.box("frame_blue", Vector3(0.004, 0.004, 0.5), Vector3(0, 0.886, 0.52), Vector3.ZERO, 0.0)
		k.bolt(Vector3(0, 0.906, 0.86), Vector3(-90, 0, 0), 0.01)
	k.use("RimLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.ring("glow_bridge", 0.79, 0.008, Vector3(0, 0.892, 0), Vector3(90, 0, 0), 64, 6)

	# Поручень в промежутках между пультами.
	k.use("Handrails")
	for span: Vector2 in [Vector2(18, 42), Vector2(78, 132), Vector2(168, 252), Vector2(288, 342)]:
		k.tube("handrail", Kit.arc(Vector3(0, 0.84, 0), 1.02, span.x, span.y, 14, Vector3(90, 0, 0)), 0.018)
		for a: float in [span.x, span.y]:
			var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
			k.ball("handrail", Vector3.ONE * 0.036, d * 1.02 + Vector3(0, 0.84, 0), Vector3.ZERO, 1.0, 10)
			k.tube("handrail", [d * 0.94 + Vector3(0, 0.84, 0), d * 1.02 + Vector3(0, 0.84, 0)], 0.018)
			k.ball("metal_dark", Vector3(0.07, 0.07, 0.07), d * 0.94 + Vector3(0, 0.84, 0), Vector3.ZERO, 1.0, 10)

	# Пульт напротив каждого люка: экран состояния модуля и его цвет.
	for link: String in MAP_LINKS:
		var yaw: float = 180.0 - MAP_LINKS[link][0]
		var nm := link.capitalize()
		k.use("Console" + nm, Vector3.ZERO, Vector3(0, yaw, 0))
		k.prism("hull_light", PackedVector2Array([Vector2(0.83, 0.86), Vector2(0.83, 0.97), Vector2(0.87, 0.97), Vector2(1.0, 0.89), Vector2(1.0, 0.82), Vector2(0.93, 0.79)]), 0.36, Kit.pose(Vector3.ZERO, Vector3(0, -90, 0)), 0.01)
		k.box("accent_" + link, Vector3(0.37, 0.022, 0.012), Vector3(0, 0.85, 1.0))
		k.tf = Kit.slope(Vector2(1.0, 0.89), Vector2(0.87, 0.97))
		k.screen(0.17, 0.085, Vector3(-0.055, 0.004, 0.006), Vector3.ZERO, 0.014, "navy", 0.014)
		for i in 4:
			k.key("accent_" + link if i == 0 else "hull_mid", 0.075 + 0.04 * (i % 2), 0.025 - 0.04 * (i / 2), 0.03, 0.028, 0.012)
		k.knob(0.152, 0.004, 0.015)
		k.use("Screen" + nm + "Lit", Vector3.ZERO, Vector3.ZERO, "Console" + nm, true)
		k.tf = Kit.slope(Vector2(1.0, 0.89), Vector2(0.87, 0.97))
		k.glow(MAP_IMAGES[link], 0.165, 0.08, Vector3(-0.055, 0.004, 0.007))
		k.graph("glow_" + link, 0.165, 0.08, Vector3(-0.055, 0.004, 0.005), Vector3.ZERO, yaw)
		# Светящаяся стрелка на поле от макета к люку.
		k.use("WayLit", Vector3.ZERO, Vector3.ZERO, "", true)
		k.tf = Kit.pose(Vector3.ZERO, Vector3(0, yaw, 0))
		k.box("glow_" + link, Vector3(0.016, 0.005, 0.5), Vector3(0, 0.889, 0.46), Vector3.ZERO, 0.0)
		k.prism("glow_" + link, PackedVector2Array([Vector2(-0.035, 0), Vector2(0.035, 0), Vector2(0, -0.05)]), 0.005, Kit.pose(Vector3(0, 0.889, 0.71), Vector3(-90, 0, 0)))
	_map_model()


func _map_model() -> void:
	const FLOOR := 1.02
	var world := Transform3D(Basis.from_scale(Vector3.ONE * MAP), Vector3(0, FLOOR, 0))
	# Штыри, на которых держится макет.
	k.use("MapStand")
	for p: Vector3 in [Vector3(0, 0, 0), Vector3(0, 0, -14), Vector3(15.5, 0, 0), Vector3(9, -1.2, 15.5), Vector3(-11.3, 0.8, 6.5)]:
		var top := world * p
		k.cyl("metal", 0.007, top.y - 0.885, Vector3(top.x, (top.y + 0.885) * 0.5, top.z), Vector3.ZERO, -1.0, 8)
		k.cyl("metal_dark", 0.024, 0.01, Vector3(top.x, 0.89, top.z), Vector3.ZERO, -1.0, 14)

	# Дальше — в метрах станции: масштаб даёт tf.
	k.use("MapHub")
	k.tf = world
	k.cyl("hull_light", 4.66, 3.1, Vector3(0, 1.55, 0), Vector3(0, 15, 0), -1.0, 12, 0.12)
	k.cyl("hull_mid", 4.6, 1.8, Vector3(0, 4.0, 0), Vector3(0, 15, 0), 2.85, 12, 0.1)
	k.cyl("metal_dark", 4.75, 0.35, Vector3(0, 3.1, 0), Vector3(0, 15, 0), -1.0, 12)
	k.cyl("metal_dark", 4.75, 0.35, Vector3(0, 0.2, 0), Vector3(0, 15, 0), -1.0, 12)
	k.cyl("metal_dark", 2.95, 0.25, Vector3(0, 4.95, 0), Vector3(0, 15, 0), -1.0, 12)
	k.use("MapHubLit", Vector3.ZERO, Vector3.ZERO, "", true)
	k.tf = world
	k.cyl("light_panel", 2.6, 0.9, Vector3(0, 5.4, 0), Vector3(0, 15, 0), 1.15, 12, 0.05)

	var octagon := PackedVector2Array([Vector2(-3.8, 0), Vector2(3.8, 0), Vector2(3.8, 2.2), Vector2(2.9, 3.4), Vector2(1.2, 4.0), Vector2(-1.2, 4.0), Vector2(-2.9, 3.4), Vector2(-3.8, 2.2)])
	var tunnel := PackedVector2Array([Vector2(-2.1, 0), Vector2(2.1, 0), Vector2(3.0, 0.9), Vector2(3.0, 2.5), Vector2(2.1, 3.4), Vector2(-2.1, 3.4), Vector2(-3.0, 2.5), Vector2(-3.0, 0.9)])
	var fan := PackedVector2Array([Vector2(-2.0, 0), Vector2(2.0, 0), Vector2(5.2, 3.4), Vector2(5.2, 6.0), Vector2(3.2, 8.8), Vector2(-3.2, 8.8), Vector2(-5.2, 6.0), Vector2(-5.2, 3.4)])
	var core := PackedVector2Array([Vector2(-1.6, 4.5), Vector2(1.6, 4.5), Vector2(3.2, 6.6), Vector2(3.2, 8.8), Vector2(1.6, 10.6), Vector2(-1.6, 10.6), Vector2(-3.2, 8.8), Vector2(-3.2, 6.6)])
	for link: String in MAP_LINKS:
		var spec: Array = MAP_LINKS[link]
		var facet := world * Kit.pose(Vector3.ZERO, Vector3(0, -spec[0], 0)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -4.5))
		var room := facet * Transform3D(Basis.IDENTITY, Vector3(0, spec[2], -spec[1]))
		var accent := "accent_" + link
		var glow := "glow_" + link
		var nm: String = "Map" + link.capitalize()
		k.use(nm)
		k.tf = facet
		var from := Vector3(0, 1.4, 0.3)
		var to := Vector3(0, 1.4 + spec[2], -spec[1] - 0.3)
		k.tube("hull_mid", [from, to], 1.35, 0.0, 0.0, false, 12)
		for t: float in [0.12, 0.37, 0.63, 0.88]:
			var ring_at := from.lerp(to, t)
			k.ring("metal_dark", 1.38, 0.16, ring_at, Vector3.ZERO, 16, 6)
		for t: float in [0.06, 0.94]:
			k.ring(accent, 1.45, 0.24, from.lerp(to, t), Vector3.ZERO, 16, 6)
		k.tf = room
		match link:
			"bridge":      # веер к панорамному окну
				k.prism("hull_light", fan, 3.0, Kit.pose(Vector3(0, 1.5, 0), Vector3(-90, 0, 0)), 0.15)
				k.prism(accent, PackedVector2Array([Vector2(-1.6, 1.0), Vector2(1.6, 1.0), Vector2(3.9, 3.7), Vector2(3.9, 5.7), Vector2(2.4, 7.8), Vector2(-2.4, 7.8), Vector2(-3.9, 5.7), Vector2(-3.9, 3.7)]), 0.5, Kit.pose(Vector3(0, 3.15, 0), Vector3(-90, 0, 0)), 0.12)
				k.cyl("metal", 0.35, 1.0, Vector3(0, 3.8, -3.4), Vector3.ZERO, -1.0, 10)
				k.cyl("hull_light", 0.3, 0.6, Vector3(0, 4.5, -3.4), Vector3(-30, 0, 0), 1.5, 16)
			"bio":         # длинный высокий свод
				k.prism("hull_light", octagon, 10.5, Kit.pose(Vector3(0, 0, -5.25)), 0.15)
				for z: float in [-0.5, -3.6, -6.9, -10.0]:
					k.prism(accent, octagon, 0.4, Transform3D(Basis.from_scale(Vector3(1.06, 1.05, 1.0)), Vector3(0, -0.08, z)), 0.05)
			"tech":        # узкий проход и круглый зал
				k.box("hull_light", Vector3(2.8, 2.7, 4.8), Vector3(0, 1.35, -2.3), Vector3.ZERO, 0.15)
				k.box(accent, Vector3(3.0, 0.4, 4.0), Vector3(0, 1.4, -2.3), Vector3.ZERO, 0.05)
				k.prism("hull_light", core, 3.3, Kit.pose(Vector3(0, 1.65, 0), Vector3(-90, 0, 0)), 0.15)
				k.cyl(accent, 1.5, 0.6, Vector3(0, 3.5, -7.6), Vector3.ZERO, -1.0, 16)
				for i in 3:
					k.ring("copper", 1.0, 0.16, Vector3(0, 4.0 + 0.4 * i, -7.6), Vector3(90, 0, 0), 16, 6)
			"micro":       # тоннель поперёк входа
				k.prism("hull_light", tunnel, 11.0, Kit.pose(Vector3(1.5, 0, -3), Vector3(0, 90, 0)), 0.15)
				k.box("hull_light", Vector3(2.4, 2.5, 1.4), Vector3(0, 1.25, -0.5), Vector3.ZERO, 0.1)
				for x: float in [-3.5, 0.0, 3.4, 6.5]:
					k.prism(accent, tunnel, 0.4, Kit.pose(Vector3(x, -0.08, -3), Vector3(0, 90, 0)) * Transform3D(Basis.from_scale(Vector3(1.07, 1.06, 1.0)), Vector3.ZERO), 0.05)
				for i in 4:
					k.cyl("metal", 0.42, 1.0, Vector3(-1.7 + 1.4 * i, 3.7, -4.2), Vector3.ZERO, -1.0, 10)
		k.use(nm + "Lit", Vector3.ZERO, Vector3.ZERO, "", true)      # окна и линия маршрута
		k.tf = facet
		k.box(glow, Vector3(0.45, 0.12, 0.7), Vector3(0, 2.78 + spec[2] * 0.25, -spec[1] * 0.25), Vector3.ZERO, 0.0)
		k.box(glow, Vector3(0.45, 0.12, 0.7), Vector3(0, 2.78 + spec[2] * 0.5, -spec[1] * 0.5), Vector3.ZERO, 0.0)
		k.box(glow, Vector3(0.45, 0.12, 0.7), Vector3(0, 2.78 + spec[2] * 0.75, -spec[1] * 0.75), Vector3.ZERO, 0.0)
		k.tf = room
		match link:
			"bridge":
				k.box(glow, Vector3(5.6, 1.5, 0.1), Vector3(0, 1.7, -8.82), Vector3.ZERO, 0.0)
				for side: float in [-1.0, 1.0]:
					k.box(glow, Vector3(2.7, 1.5, 0.1), Vector3(4.22 * side, 1.7, -7.42), Vector3(0, -54.5 * side, 0), 0.0)
			"bio":
				k.box(glow, Vector3(4.0, 1.5, 0.1), Vector3(0, 1.9, -10.52), Vector3.ZERO, 0.0)
				k.box(glow, Vector3(1.0, 0.1, 8.4), Vector3(0, 4.02, -5.25), Vector3.ZERO, 0.0)
				for side: float in [-1.0, 1.0]:
					for z: float in [-2.05, -5.25, -8.45]:
						k.box(glow, Vector3(0.1, 0.8, 1.8), Vector3(3.81 * side, 1.4, z), Vector3.ZERO, 0.0)
			"tech":
				k.ring(glow, 2.3, 0.14, Vector3(0, 3.35, -7.6), Vector3(90, 0, 0), 24, 6)
				for side: float in [-1.0, 1.0]:
					k.box(glow, Vector3(0.1, 0.5, 1.4), Vector3(3.22 * side, 1.7, -7.7), Vector3.ZERO, 0.0)
			"micro":
				k.box(glow, Vector3(9.0, 0.1, 0.7), Vector3(1.5, 3.42, -2.4), Vector3.ZERO, 0.0)
				k.box(glow, Vector3(0.1, 1.3, 2.4), Vector3(7.02, 1.8, -3), Vector3.ZERO, 0.0)

	# Ферма с солнечными панелями, укороченная, чтобы не закрывать макет.
	k.use("MapSolar")
	k.tf = world * Kit.pose(Vector3(0, 9.5, 2.0), Vector3(0, 24, 0))
	for z: float in [-0.35, 0.35]:
		for y: float in [-0.35, 0.35]:
			k.tube("metal", [Vector3(-12, y, z), Vector3(12, y, z)], 0.13, 0.0, 0.0, false, 5)
	for i in 12:
		k.tube("metal", [Vector3(-12 + 2.0 * i, -0.35, 0.35), Vector3(-10 + 2.0 * i, 0.35, 0.35)], 0.08, 0.0, 0.0, false, 4)
		k.tube("metal", [Vector3(-12 + 2.0 * i, 0.35, -0.35), Vector3(-10 + 2.0 * i, -0.35, -0.35)], 0.08, 0.0, 0.0, false, 4)
	k.cyl("hull_mid", 0.45, 4.2, Vector3(0, -2.0, 0), Vector3.ZERO, -1.0, 10)
	for x: float in [-10.6, -7.2, 7.2, 10.6]:
		for wing: float in [-1.0, 1.0]:
			k.solar_sheet("solar_map", Vector3(2.7, 0.14, 6.45), Vector3(x, 0, wing * 4.225), Vector2i(4, 9))
			k.box("metal_dark", Vector3(2.78, 0.1, 6.53), Vector3(x, 0, wing * 4.225), Vector3.ZERO, 0.0)
			k.box("foil", Vector3(0.16, 0.24, 7.0), Vector3(x, 0, wing * 4.0), Vector3.ZERO, 0.0)
			for line in 4:
				k.box("metal", Vector3(2.7, 0.2, 0.09), Vector3(x, 0, wing * (1.0 + 2.15 * line)), Vector3.ZERO, 0.0)
