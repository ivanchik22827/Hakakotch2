extends CharacterBody3D
## Марина в невесомости: плывёт во все стороны, держит инерцию, мягко
## отталкивается от стен. Гравитации и пола нет.
##
## Снаружи ведёт себя как chapters/euphrosyne/scripts/player.gd (control_enabled,
## camera, speed, place, is_moving), поэтому marina.gd и камера от замены не зависят.
##
## Фигура Body (characters/marina/marina_body.gd) смешивает клипы «висит» и «плывёт».
## В клипе плавания корпус уже лежит под углом swim_lean, поэтому контроллер передаёт
## в animate() только долю плавания, покачивание и остаток наклона.

signal bumped(impact: float)            ## ударилась о стену, м/с
signal pushed_off(direction: Vector3)   ## поплыла с места

## Центр тела над узлом игрока: вокруг него поворачиваются фигура и капсула.
const CENTER := Vector3(0, 0.84, 0)

@export var speed := 1.3              ## предельная скорость, м/с
@export var acceleration := 4.5       ## разгон и доворот, м/с²
## Сопротивление без ввода, 1/с. Проплывёт по инерции примерно speed / drift_damping метров.
@export var drift_damping := 1.1
## То же рядом с терминалом: Марина придерживается за поручень, и её не уносит от клавиши E.
@export var hold_damping := 4.0
@export_range(0.0, 1.0) var bounce := 0.3   ## доля скорости после удара о стену по инерции
@export var turn_speed := 5.0         ## разворот корпуса, 1/с

@export_group("Направление взгляда")
## Камера обычно смотрит чуть сверху. Этот наклон считается «прямо», иначе W топил бы в пол.
@export_range(-45.0, 45.0, 0.1, "radians_as_degrees") var level_pitch := deg_to_rad(-9.0)
## В этих пределах от level_pitch W ведёт строго горизонтально.
@export_range(0.0, 45.0, 0.1, "radians_as_degrees") var level_zone := deg_to_rad(10.0)
## За пределами зоны направление уходит вверх или вниз быстрее взгляда.
@export var pitch_gain := 1.5

@export_group("Поза")
@export_range(0.0, 90.0, 0.1, "radians_as_degrees") var swim_lean := deg_to_rad(72.0)
@export var lean_speed := 3.5
@export var sway := 0.035             ## покачивание на месте, м

var control_enabled := false:
	set(value):
		control_enabled = value
		if not value:
			velocity = Vector3.ZERO   # у терминала Марина держится за поручень
			_wish = Vector3.ZERO
## Рядом есть терминал. Выставляет marina.gd.
var near_handhold := false
var camera: Camera3D
var body: Node3D

var _wish := Vector3.ZERO
var _lean := 0.0
var _time := 0.0

@onready var _shape: CollisionShape3D = $Collision


func _ready() -> void:
	body = get_node_or_null("Body")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING


## Перенести Марину. Она появляется стоя и без скорости.
func place(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	_wish = Vector3.ZERO
	_lean = 0.0
	_pose(0.0)


func is_moving() -> bool:
	return _wish != Vector3.ZERO


## Насколько тело вытянуто вдоль движения: 0 — вертикально, 1 — плывёт лёжа.
func lean_amount() -> float:
	return _lean / swim_lean


## Расстояние от точки до оси тела (камере нужно знать, не внутри ли она фигуры).
func distance_to_body(point: Vector3) -> float:
	var axis := global_basis * Basis(Vector3.RIGHT, -_lean) * Vector3.UP * 0.6
	var center := to_global(CENTER)
	return point.distance_to(Geometry3D.get_closest_point_to_segment(point, center - axis, center + axis))


func _physics_process(delta: float) -> void:
	_time += delta
	var resting := _wish == Vector3.ZERO and velocity.length() < 0.2
	_wish = _read_wish() if control_enabled else Vector3.ZERO
	if resting and _wish != Vector3.ZERO:
		pushed_off.emit(_wish)
	if _wish != Vector3.ZERO:
		velocity = velocity.move_toward(_wish * speed, acceleration * delta)
	else:
		velocity *= exp(-(hold_damping if near_handhold else drift_damping) * delta)
		if velocity.length() < 0.02:
			velocity = Vector3.ZERO

	var before := velocity
	move_and_slide()
	if get_slide_collision_count() > 0:
		var normal := get_slide_collision(0).get_normal()
		var impact := -before.dot(normal)
		if impact > 0.3:
			bumped.emit(impact)
			if _wish == Vector3.ZERO:
				velocity += normal * impact * bounce

	var flat := Vector3(_wish.x, 0, _wish.z)
	if flat.length() > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-turn_speed * delta))
	_lean = lerpf(_lean, _wanted_lean(), 1.0 - exp(-lean_speed * delta))
	_pose(delta)


func _read_wish() -> Vector3:
	if camera == null:
		return Vector3.ZERO
	var forward := _held(&"ona_forward", KEY_UP) - _held(&"ona_backward", KEY_DOWN)
	var side := _held(&"ona_right", KEY_RIGHT) - _held(&"ona_left", KEY_LEFT)
	var lift := float(Input.is_physical_key_pressed(KEY_SPACE)) \
			- float(Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C))
	var view := camera.global_basis.get_euler()
	var look := Basis.from_euler(Vector3(swim_pitch(view.x), view.y, 0))
	return (-look.z * forward + look.x * side + Vector3.UP * lift).limit_length()


func _held(action: StringName, arrow: Key) -> float:
	return float(Input.is_action_pressed(action) or Input.is_physical_key_pressed(arrow))


## Под каким углом к горизонту поплывёт Марина при таком наклоне камеры.
func swim_pitch(view_pitch: float) -> float:
	var off := view_pitch - level_pitch
	return clampf(signf(off) * maxf(0.0, absf(off) - level_zone) * pitch_gain, -PI * 0.47, PI * 0.47)


## Тело ложится вдоль движения. Перед стеной выпрямляется, чтобы голова в неё не вошла.
func _wanted_lean() -> float:
	var ahead := -global_basis.z
	var along := clampf(velocity.dot(ahead) / speed, 0.0, 1.0)
	if along < 0.05:
		return 0.0
	var center := to_global(CENTER)
	var ray := PhysicsRayQueryParameters3D.create(center, center + ahead * 1.6, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		along *= smoothstep(0.45, 1.4, center.distance_to(hit.position))
	# Вверх — круче, вниз — положе.
	return clampf(swim_lean * along - velocity.y / speed * 0.5 * along, 0.0, deg_to_rad(95.0))


func _pose(delta: float) -> void:
	var tilt := Basis(Vector3.RIGHT, -_lean)
	_shape.transform = Transform3D(tilt, CENTER)
	if body == null:
		return
	var calm := 1.0 - lean_amount() * 0.6
	var drift := Vector3(sin(_time * 0.7) * 0.5, sin(_time * 1.1), 0) * sway * calm
	var roll := Basis.from_euler(Vector3(sin(_time * 0.6) * 0.04, 0, sin(_time * 0.8 + 1.0) * 0.05) * calm)
	var swim := smoothstep(0.0, 1.0, lean_amount())
	body.animate(delta, swim, Basis(Vector3.RIGHT, swim_lean * swim - _lean) * roll, drift)
