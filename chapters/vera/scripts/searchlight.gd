extends Node3D
## Стационарный прожектор. Никто его не держит: по циклу переводит луч
## между точками (дочерние Marker3D узла Points), на каждой держится
## dwell секунд, переход занимает move секунд. Неосвещённые промежутки —
## окна для перебежки. Обнаружение — те же правила, что у фонарей.
## Узлы: Searchlight → Base (визуал), Head (поворотная часть) → Light.

signal detected(source: Node)

const Detect := preload("res://chapters/vera/scripts/detect.gd")
const Patrol := preload("res://chapters/vera/scripts/patrol.gd")

@export var dwell := 2.4
@export var move := 1.7
@export var light_range := 46.0
@export var half_angle := 7.5
@export var active := false

var level: Node
var player: Node3D
var suspicion := 0.0

var _points: Array = []
var _i := 0
var _t := 0.0
var _moving := false
var _dir := Vector3.FORWARD
var _from_dir := Vector3.FORWARD
var _fired := false
var head: Node3D
var light: SpotLight3D
var cone: MeshInstance3D
var indicator: Label3D
var yoke: Node3D


func _metal(tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://chapters/vera/shaders/searchlight_metal.gdshader")
	mat.set_shader_parameter("enamel", tint)
	return mat


func _drum(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	part.mesh = cyl
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part


func _ready() -> void:
	head = get_node_or_null("Head")
	if head == null:
		head = Node3D.new()
		head.name = "Head"
		head.position = Vector3(0, 1.5, 0)
		add_child(head)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.45
		cm.bottom_radius = 0.55
		cm.height = 0.9
		mi.mesh = cm
		mi.rotation = Vector3(PI / 2, 0, 0)
		var paint := _metal(Color("596047"))
		var iron := _metal(Color("383a38"))
		mi.material_override = paint
		head.add_child(mi)
		var stand := Node3D.new()
		stand.position.y = 0.5
		add_child(stand)
		_drum(stand, Vector3(0,0.06,0), 0.49, 0.12, iron)
		_drum(stand, Vector3(0,0.23,0), 0.23, 0.26, paint)
		_drum(stand, Vector3(0,0.38,0), 0.33, 0.09, iron)
		for i in 8:
			var a := TAU * i / 8.0
			_drum(stand, Vector3(cos(a)*0.39,0.13,sin(a)*0.39), 0.035, 0.04, paint)
		yoke = Node3D.new()
		stand.add_child(yoke)
		for side: float in [-1.0, 1.0]:
			var bracket := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.095,0.73,0.16)
			bracket.mesh = box
			bracket.material_override = paint
			bracket.position = Vector3(side*0.55,0.68,0)
			yoke.add_child(bracket)
			_drum(yoke,Vector3(side*0.41,0.39,0),0.09,0.38,iron).rotation.z = PI/2
			_drum(head,Vector3(side*0.55,0,0),0.13,0.19,iron).rotation.z = PI/2
		for z: float in [-0.42,-0.32,0.34,0.43]:
			_drum(head,Vector3(0,0,z),0.524-z*0.11,0.045,iron).rotation.x = PI/2
		var lens := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.4
		lm.bottom_radius = 0.4
		lm.height = 0.05
		lens.mesh = lm
		lens.rotation = Vector3(PI / 2, 0, 0)
		lens.position = Vector3(0, 0, -0.46)
		var le := StandardMaterial3D.new()
		le.emission_enabled = true
		le.emission = Color(1, 0.95, 0.8)
		le.emission_energy_multiplier = 6.0
		lens.material_override = le
		head.add_child(lens)
	light = SpotLight3D.new()
	light.name = "Light"
	light.light_color = Color(0.92, 0.95, 1.0)
	light.light_energy = 16.0
	light.spot_range = light_range + 6.0
	light.spot_angle = half_angle
	light.spot_attenuation = 0.4
	light.spot_angle_attenuation = 0.6
	light.shadow_blur = 2.0
	light.shadow_enabled = true
	light.position = Vector3(0, 0, -0.5)
	head.add_child(light)
	cone = Patrol.make_cone(light_range, half_angle, Color(0.85, 0.9, 1.0), 0.12)
	light.add_child(cone)
	indicator = Label3D.new()
	indicator.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	indicator.no_depth_test = true
	indicator.font_size = 72
	indicator.outline_size = 14
	indicator.pixel_size = 0.008
	indicator.position = Vector3(0, 2.6, 0)
	add_child(indicator)
	var pts := get_node_or_null("Points")
	if pts:
		for c in pts.get_children():
			if c is Node3D:
				_points.append((c as Node3D).global_position)
	reset()
	set_active(active)


func set_active(v: bool) -> void:
	active = v
	light.visible = v
	indicator.visible = v
	set_physics_process(v)


func reset() -> void:
	_i = 0
	_t = 0.0
	_moving = false
	suspicion = 0.0
	_fired = false
	if not _points.is_empty():
		_dir = ((_points[0] as Vector3) - head.global_position).normalized()
		_aim(_dir)


func _aim(d: Vector3) -> void:
	if absf(d.dot(Vector3.UP)) < 0.98:
		head.look_at(head.global_position + d, Vector3.UP)
		if yoke:
			yoke.rotation.y = head.rotation.y


func _physics_process(delta: float) -> void:
	if _points.is_empty():
		return
	_t += delta
	if not _moving:
		_dir = ((_points[_i] as Vector3) - head.global_position).normalized()
		if _t >= dwell:
			_t = 0.0
			_moving = true
			_from_dir = _dir
			_i = (_i + 1) % _points.size()
	else:
		var k := smoothstep(0.0, 1.0, clampf(_t / move, 0.0, 1.0))
		var to: Vector3 = (_points[_i] - head.global_position).normalized()
		_dir = _from_dir.slerp(to, k)
		if _t >= move:
			_t = 0.0
			_moving = false
	_aim(_dir)
	var seen := false
	var dist := 99.0
	if player and is_instance_valid(player) and not player.get("dead"):
		seen = Detect.sees(get_world_3d(), light.global_position, _dir, half_angle * 0.95, light_range, player)
		dist = light.global_position.distance_to(player.global_position)
	if seen:
		suspicion += Detect.fill_rate(dist * 0.5, light_range) * Detect.stealth_mult(player) * delta
	else:
		suspicion -= 0.5 * delta
	suspicion = clampf(suspicion, 0.0, 1.0)
	if suspicion >= 1.0 and not _fired:
		_fired = true
		detected.emit(self)
	if suspicion > 0.02:
		indicator.text = "?" if not _fired else "!"
		indicator.modulate = Color(1.0, lerpf(0.9, 0.3, suspicion), 0.2, 0.4 + 0.6 * suspicion)
	else:
		indicator.text = ""
