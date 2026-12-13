extends CharacterBody3D
## Немецкий патрульный с фонарём на поясе (SpotLight3D + видимый конус).
## Луч всегда смотрит прямо по корпусу: чтобы посветить в сторону, солдат
## поворачивается сам.
## Маршрут — узел route: его дочерние Marker3D по порядку, по кругу.
## Метаданные точки: wait (сек стоять), sweep (амплитуда, град),
## speed (м/с). Дочерний Marker3D «Look» — куда светить, стоя в точке.
## Обнаружение: игрок в конусе И луч не перекрыт → растёт подозрение.
## Шкала полна → сигнал detected (один раз). Выстрел рядом — investigate().
## Хитбоксы как у солдат (scripts/hitbox.gd): в голову — сразу насмерть,
## в тело — body_shots попаданий, а раненый патрульный сразу поднимает
## тревогу. Модель — patrol_visual у уровня или узел «Visual».

signal detected(source: Node)
signal died(patrol: Node)

const Detect := preload("res://chapters/vera/scripts/detect.gd")
const Figure := preload("res://chapters/vera/scripts/figure.gd")
const ConeShader := preload("res://chapters/vera/shaders/light_cone.gdshader")
const Hitbox := preload("res://chapters/vera/scripts/hitbox.gd")
const Loco := preload("res://chapters/vera/scripts/locomotion.gd")

enum { ROUTE, INVESTIGATE, ALARM, DEAD }

@export var lamp_range := 13.0
@export var lamp_half_angle := 21.0
@export var walk_speed := 1.55
@export var speed_mult := 1.0      ## общий множитель скорости обхода (и точек маршрута)
@export var run_speed := 4.6       ## бег к месту шума/выстрела
@export var max_health := 40.0
@export var body_shots := 3
@export var head_y := 1.6

var level: Node
var player: Node3D
var route: Array = []          # [{pos, wait, sweep, speed, look}]
var step_i := 0
var state := ROUTE
var suspicion := 0.0
var health := 40.0

var lamp_pivot: Node3D
var lamp: SpotLight3D
var cone: MeshInstance3D
var indicator: Label3D
var visual: Node3D
var _head_col: CollisionShape3D
var _head_ref: Variant = null

var _arrived := false
var _wait_t := 0.0
var _t := 0.0
var _cur_dir := Vector3.FORWARD
var _last_seen: Variant = null
var _inv_pos := Vector3.ZERO
var _inv_t := 0.0
var _inv_dir := Vector3.FORWARD
var _wait_dir := Vector3.FORWARD
var _inv_arrived := false
var _alerted := false
var _questioned := false
var _fired_detect := false
var _hit_head := false


func setup_route(route_node: Node3D) -> void:
	route.clear()
	for c in route_node.get_children():
		if c is Marker3D:
			var look: Variant = null
			var ln := c.get_node_or_null("Look")
			if ln:
				look = (ln as Node3D).global_position
			route.append({
				"pos": (c as Node3D).global_position,
				"wait": float(c.get_meta("wait", 0.0)),
				"sweep": float(c.get_meta("sweep", 0.0)),
				"speed": float(c.get_meta("speed", walk_speed)) * speed_mult,
				"look": look,
			})
	if not route.is_empty():
		global_position = route[0]["pos"]
		step_i = 1 % route.size()
		var d: Vector3 = route[step_i]["pos"] - global_position
		d.y = 0
		if d.length() > 0.01:
			rotation.y = atan2(-d.x, -d.z)
			_cur_dir = d.normalized()


func _ready() -> void:
	collision_layer = Detect.L_ENEMY
	collision_mask = Detect.L_WORLD
	health = max_health
	if get_node_or_null("Col") == null:
		var c := CollisionShape3D.new()
		c.name = "Col"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = Hitbox.BODY_STAND
		c.shape = cap
		c.position = Vector3(0, Hitbox.BODY_STAND * 0.5, 0)
		add_child(c)
	visual = get_node_or_null("Visual")
	if visual == null:
		var vs: PackedScene = level.patrol_visual if level and level.get("patrol_visual") else null
		if vs:
			visual = vs.instantiate()
		else:
			var f := Figure.new()
			f.coat = Color(0.33, 0.36, 0.3)
			f.trousers = Color(0.27, 0.29, 0.25)
			f.hat = "helmet"
			f.hat_color = Color(0.3, 0.33, 0.29)
			f.prop = "lamp"
			visual = f
		visual.name = "Visual"
		add_child(visual)
	if visual.has_method("pose"):
		visual.pose("lamp")
	_head_col = Hitbox.add_head(self, head_y)
	(_head_col.shape as SphereShape3D).radius = Hitbox.radius_for(visual)
	_head_ref = Hitbox.find_head(visual)
	lamp_pivot = Node3D.new()
	lamp_pivot.name = "LampPivot"
	lamp_pivot.position = Vector3(0.0, 1.0, -0.4)
	add_child(lamp_pivot)
	lamp = SpotLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = Color(1.0, 0.88, 0.62)
	lamp.light_energy = 6.0
	lamp.spot_range = lamp_range + 6.0
	lamp.spot_angle = lamp_half_angle + 4.0
	lamp.spot_attenuation = 0.6
	# Мягкий край: яркость плавно падает от центра к краю, без резкой кромки.
	lamp.spot_angle_attenuation = 0.45
	lamp.shadow_enabled = true
	lamp.shadow_blur = 2.5
	if visual.get("PATROL_LAYER") != null:
		lamp.shadow_caster_mask = 0xFFFFFFFF & ~int(visual.PATROL_LAYER)
	lamp_pivot.add_child(lamp)
	cone = make_cone(lamp_range, lamp_half_angle, Color(1.0, 0.88, 0.6), 0.1)
	lamp.add_child(cone)
	indicator = Label3D.new()
	indicator.name = "Indicator"
	indicator.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	indicator.no_depth_test = true
	indicator.font_size = 72
	indicator.outline_size = 14
	indicator.pixel_size = 0.006
	indicator.position = Vector3(0, 2.3, 0)
	indicator.text = ""
	add_child(indicator)


## Луч выходит из стекла фонаря на поясе модели, ровно вперёд.
func _beam() -> void:
	if visual.has_method("lamp_forward"):
		_cur_dir = visual.lamp_forward()
		lamp_pivot.global_position = visual.glass_position() + _cur_dir * 0.05
	else:
		_cur_dir = (-global_basis.z).normalized()
	lamp_pivot.look_at(lamp_pivot.global_position + _cur_dir, Vector3.UP)


static func make_cone(length: float, half_angle: float, col: Color, strength: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Cone"
	var cm := CylinderMesh.new()
	cm.height = length
	cm.top_radius = tan(deg_to_rad(half_angle)) * length
	cm.bottom_radius = 0.02
	cm.radial_segments = 24
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	var m := ShaderMaterial.new()
	m.shader = ConeShader
	m.set_shader_parameter("color", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("cone_height", length)
	mi.material_override = m
	mi.rotation = Vector3(-PI / 2, 0, 0)
	mi.position = Vector3(0, 0, -length * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func investigate(pos: Vector3) -> void:
	if state == DEAD or state == ALARM:
		return
	state = INVESTIGATE
	_inv_pos = pos
	_inv_t = 4.0
	_inv_arrived = false
	_alerted = true


func _physics_process(delta: float) -> void:
	if state == DEAD:
		return
	Hitbox.follow(_head_col, _head_ref, head_y)
	_t += delta
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	var hv := Vector3.ZERO
	match state:
		ROUTE:
			if suspicion > 0.35 and _last_seen != null:
				_face(_last_seen, delta)
			else:
				hv = _route_step(delta)
		INVESTIGATE:
			var d := _inv_pos - global_position
			d.y = 0
			if not _inv_arrived and d.length() > 1.5:
				hv = d.normalized() * run_speed
				_face(global_position + d, delta)
			else:
				if not _inv_arrived:
					_inv_arrived = true
					_inv_dir = -global_basis.z
				_inv_t -= delta
				# Осматривается: поворачивается на месте влево и вправо.
				_face(global_position + _inv_dir.rotated(Vector3.UP, sin(_t * 1.8) * deg_to_rad(45)), delta)
				if _inv_t <= 0.0:
					state = ROUTE
					_arrived = false
		ALARM:
			if player:
				_face(player.global_position, delta)
	velocity.x = hv.x
	velocity.z = hv.z
	move_and_slide()
	if level:
		level.mix.footsteps(self, "guard")
	var sp := Vector2(hv.x, hv.z).length()
	Loco.drive(visual, ("run" if sp > 3.0 else "walk") if sp > 0.2 else "idle", sp)
	if visual.has_method("set_pitch"):
		visual.pose("aim" if state == ALARM else "lamp")
	_beam()
	_detect(delta)


## Обход: возвращает скорость, по пути поворачивает корпус.
func _route_step(delta: float) -> Vector3:
	if route.is_empty():
		return Vector3.ZERO
	var s: Dictionary = route[step_i]
	var pos: Vector3 = s["pos"]
	if not _arrived:
		var d := pos - global_position
		d.y = 0
		if d.length() < 0.3:
			_arrived = true
			_wait_t = s["wait"]
			_wait_dir = -global_basis.z
		else:
			_face(global_position + d, delta)
			return d.normalized() * float(s["speed"])
	if _wait_t > 0.0:
		_wait_t -= delta
		var dir := _wait_dir
		if s["look"] != null:
			dir = (s["look"] as Vector3) - global_position
		_face(global_position + dir.rotated(Vector3.UP, sin(_t * 2.1) * deg_to_rad(float(s["sweep"]))), delta)
		return Vector3.ZERO
	step_i = (step_i + 1) % route.size()
	_arrived = false
	return Vector3.ZERO


func _face(p: Vector3, delta: float) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() > 0.05:
		var yaw := atan2(-d.x, -d.z)
		if Vector2(velocity.x, velocity.z).length() < 0.1 and visual.has_method("try_turn") \
				and visual.try_turn(angle_difference(rotation.y, yaw)):
			return
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-delta * 5.0))


func _detect(delta: float) -> void:
	var seen := false
	var dist := 99.0
	if player and is_instance_valid(player) and not player.get("dead"):
		seen = Detect.sees(get_world_3d(), lamp.global_position, _cur_dir, lamp_half_angle * 0.92,
			lamp_range, player)
		dist = lamp.global_position.distance_to(player.global_position)
	if seen:
		_last_seen = player.global_position
		suspicion += Detect.fill_rate(dist, lamp_range) * Detect.stealth_mult(player) * delta * (1.5 if _alerted else 1.0)
	else:
		suspicion -= 0.45 * delta
		if suspicion <= 0.0:
			_last_seen = null
	suspicion = clampf(suspicion, 0.0, 1.0)
	if level and suspicion > 0.33 and not _questioned:
		_questioned = true
	elif level and _questioned and suspicion <= 0.0:
		_questioned = false
	if suspicion >= 1.0 and not _fired_detect:
		_fired_detect = true
		state = ALARM
		detected.emit(self)
	_update_indicator()


func _update_indicator() -> void:
	if state == ALARM:
		indicator.text = "!"
		indicator.modulate = Color(1.0, 0.25, 0.2)
	elif suspicion > 0.02:
		var n := int(round(suspicion * 5.0))
		indicator.text = "?\n" + "▮".repeat(n) + "▯".repeat(5 - n)
		indicator.modulate = Color(1.0, lerpf(0.9, 0.35, suspicion), 0.2, 0.4 + 0.6 * suspicion)
	elif state == INVESTIGATE:
		indicator.text = "?"
		indicator.modulate = Color(0.9, 0.9, 0.9, 0.6)
	else:
		indicator.text = ""


## Выстрел Веры: в голову — сразу насмерть, в тело — 1/body_shots здоровья.
func take_shot(head: bool, from: Node = null) -> void:
	if state == DEAD:
		return
	if level and level.has_method("spawn_blood"):
		level.spawn_blood(_head_col.global_position if head else global_position + Vector3(0, 1.1, 0), head)
	_hit_head = head
	take_damage(max_health * 10.0 if head else max_health / float(maxi(body_shots, 1)) + 0.01, from)


func is_head_hit(hit: Dictionary) -> bool:
	return Hitbox.is_head_hit(self, hit)


func take_damage(amount: float, from: Node = null) -> void:
	if state == DEAD:
		return
	health -= amount
	if health > 0 and level:
		level.play_3d("enemy_hurt", global_position, -16, 48)
	if health <= 0.0:
		state = DEAD
		suspicion = 0.0
		collision_layer = 0
		($Col as CollisionShape3D).disabled = true
		_head_col.disabled = true
		indicator.text = ""
		if visual and visual.has_method("die"):
			visual.die((from as Node3D).global_position if from is Node3D else null, _hit_head)
		elif visual and visual.has_method("pose"):
			visual.pose("dead")
		Loco.drive(visual, "dead")
		# Фонарь падает на землю и светит вбок.
		lamp_pivot.position = Vector3(0.6, 0.15, -0.8)
		lamp_pivot.rotation = Vector3(0, randf() * TAU, 0)
		lamp.light_energy = 2.5
		cone.visible = false
		if visual.get("lamp") != null:
			visual.drop_lamp(lamp_pivot)
		if level:
			level.enemy_fall(global_position, _hit_head)
		died.emit(self)
	elif state != ALARM and player:
		# Ранен, но жив: сразу понимает, откуда стреляли, — почти тревога.
		suspicion = maxf(suspicion, 0.8)
		_last_seen = player.global_position
		investigate(player.global_position)


func is_dead() -> bool:
	return state == DEAD
