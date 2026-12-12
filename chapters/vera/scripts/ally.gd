extends CharacterBody3D
## Союзник (партизан, гражданские, связной). Неуязвим: лежит на слое 4,
## который не задевают ни выстрелы игрока, ни выстрелы врагов.
## walk_to / walk_path — прямые перемещения по точкам; arrived — по прибытии.

signal arrived

const Detect := preload("res://chapters/vera/scripts/detect.gd")
const Figure := preload("res://chapters/vera/scripts/figure.gd")
const Loco := preload("res://chapters/vera/scripts/locomotion.gd")

@export var role := "civilian"   ## partisan | man | woman | contact
@export var speed := 3.0
## Последние метры пути — гуськом (пара пробирается к укрытию), м.
var sneak_end := 0.0
## Последние метры пути — шагом (пара подходит к двери), м.
var slow_end := 0.0
## Всегда пригнувшись: сидит в присяди и ходит гуськом (партизан у ж/д).
@export var always_crouch := false
@export var crouch_speed := 2.1

## Остановился посреди пути и ждёт (смотрит на face_point); путь не теряется.
var paused := false

var _path: Array = []
var _face_target: Variant = null
var _stuck_t := 0.0
var _stuck_count := 0
var _side := 1.0
var _sneaking := false
var visual: Node3D


func _ready() -> void:
	collision_layer = Detect.L_ALLY
	collision_mask = Detect.L_WORLD
	if get_node_or_null("Col") == null:
		var c := CollisionShape3D.new()
		c.name = "Col"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.32
		cap.height = 1.75
		c.shape = cap
		c.position = Vector3(0, 0.875, 0)
		add_child(c)
	visual = get_node_or_null("Visual")
	if visual == null:
		var f := Figure.new()
		match role:
			"partisan":
				f.coat = Color(0.35, 0.27, 0.18)
				f.hat = "cap"
				f.hat_color = Color(0.2, 0.2, 0.18)
				f.prop = "rifle"
			"man":
				f.coat = Color(0.3, 0.3, 0.33)
				f.hat = "cap"
				f.hat_color = Color(0.25, 0.22, 0.2)
			"woman":
				f.coat = Color(0.4, 0.22, 0.2)
				f.trousers = Color(0.3, 0.2, 0.18)
				f.hat = "scarf"
				f.hat_color = Color(0.7, 0.6, 0.45)
				f.height = 1.65
			"contact":
				f.coat = Color(0.2, 0.22, 0.27)
				f.hat = "cap"
				f.hat_color = Color(0.15, 0.15, 0.17)
		f.name = "Visual"
		visual = f
		add_child(f)


func walk_to(p: Vector3, spd := -1.0) -> void:
	walk_path([p], spd)


func walk_path(points: Array, spd := -1.0) -> void:
	_path = points.duplicate()
	paused = false
	_stuck_t = 0.0
	_stuck_count = 0
	if spd > 0.0:
		speed = spd
	if always_crouch:
		pose("crouch")
	elif visual and visual.has_method("pose") and visual.get_pose() == "crouch":
		visual.pose("stand")
	_sneaking = false


func stop() -> void:
	_path.clear()


func is_moving() -> bool:
	return not _path.is_empty()


func face_point(p: Variant) -> void:
	_face_target = p


func pose(p: String) -> void:
	if always_crouch:
		p = {"stand": "crouch", "throw": "crouch_throw", "aim": "crouch", "point": "crouch"}.get(p, p)
	if visual and visual.has_method("pose"):
		visual.pose(p)


func set_always_crouch(on: bool) -> void:
	always_crouch = on
	var c := get_node_or_null("Col") as CollisionShape3D
	if c and c.shape is CapsuleShape3D:
		c.shape = c.shape.duplicate()
		(c.shape as CapsuleShape3D).height = 1.15 if on else 1.75
		c.position.y = (c.shape as CapsuleShape3D).height * 0.5
	pose("crouch" if on else "stand")


func teleport(p: Vector3) -> void:
	_path.clear()
	paused = false
	global_position = p
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	if _path.is_empty() or paused:
		velocity.x = 0
		velocity.z = 0
		if _face_target != null:
			_face(_face_target, delta)
	else:
		var t: Vector3 = _path[0]
		var d := t - global_position
		d.y = 0
		if d.length() < 0.35:
			_path.pop_front()
			_stuck_t = 0.0
			if _path.is_empty():
				velocity.x = 0
				velocity.z = 0
				arrived.emit()
		else:
			if sneak_end > 0.0 and not _sneaking and _path.size() == 1 and d.length() < sneak_end:
				_sneaking = true
				pose("crouch")
			var v := d.normalized() * _pace(d.length())
			velocity.x = v.x
			velocity.z = v.z
			_face(global_position + d, delta)
	move_and_slide()
	var sp := Vector2(velocity.x, velocity.z).length()
	if always_crouch:
		Loco.drive(visual, "crouch_walk" if sp > 0.2 else "crouch_idle", sp)
	else:
		Loco.drive(visual, ("run" if sp > 3.8 else "walk") if sp > 0.2 else "idle", sp)
	# Упёрлись в препятствие: шаг в сторону, после нескольких попыток — к цели.
	if not _path.is_empty() and not paused:
		var hv := get_real_velocity()
		hv.y = 0
		if hv.length() < _pace(global_position.distance_to(_path[0])) * 0.3:
			_stuck_t += delta
			if _stuck_t > 0.7:
				_stuck_t = 0.0
				_stuck_count += 1
				var t: Vector3 = _path[0]
				if _stuck_count > 5:
					global_position = Vector3(t.x, global_position.y, t.z)
				else:
					var dir := t - global_position
					dir.y = 0
					dir = dir.normalized()
					var side := dir.cross(Vector3.UP) * _side
					_side = -_side if _stuck_count % 2 == 0 else _side
					_path.push_front(global_position + side * 1.8 * (1 + _stuck_count / 2) + dir * 0.4)
		else:
			_stuck_t = 0.0


## Скорость сейчас: гуськом, шагом у цели или заданная.
func _pace(left: float) -> float:
	if always_crouch or _sneaking:
		return minf(speed, crouch_speed)
	if slow_end > 0.0 and _path.size() == 1 and left < slow_end:
		return minf(speed, 1.5)
	return speed


func _face(p: Vector3, delta: float) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-delta * 7.0))
