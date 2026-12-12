extends CharacterBody3D
## Марина в невесомости: плывёт на одной высоте, держит инерцию, мягко
## отталкивается от стен. Гравитации и пола нет.

## Центр тела над узлом игрока: вокруг него поворачиваются фигура и капсула.
const CENTER := Vector3(0, 0.84, 0)

@export var speed := 1.05              ## предельная скорость, м/с
@export var acceleration := 2.5       ## разгон и доворот, м/с²
## Сопротивление без ввода, 1/с. Проплывёт по инерции примерно speed / drift_damping метров.
@export var drift_damping := 1.85
## То же рядом с терминалом: Марина придерживается за поручень, и её не уносит от клавиши E.
@export var hold_damping := 4.0
@export_range(0.0, 1.0) var bounce := 0.3   ## доля скорости после удара о стену по инерции
@export var turn_speed := 5.0         ## разворот корпуса, 1/с

@export_group("Поза")
@export_range(1.0, 90.0, 0.1, "radians_as_degrees") var swim_lean := deg_to_rad(72.0)
@export var lean_speed := 5.2
@export var sway := 0.035             ## покачивание на месте, м

var control_enabled := false:
	set(value):
		control_enabled = value
		if not value:
			velocity = Vector3.ZERO   # у терминала Марина держится за поручень
			_wish = Vector3.ZERO

var near_handhold := false
var camera: Camera3D
var body: Node3D

var _wish := Vector3.ZERO
var _lean := 0.0
var _time := 0.0

@onready var _shape: CollisionShape3D = $Collision


func _ready() -> void:
	body = $Body
	camera = $Camera
	control_enabled = true
	_update_camera()
	axis_lock_linear_y = true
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
	_wish = _read_wish() if control_enabled else Vector3.ZERO
	if _wish != Vector3.ZERO:
		velocity = velocity.move_toward(_wish * speed, acceleration * delta)
	else:
		velocity *= exp(-(hold_damping if near_handhold else drift_damping) * delta)
		if velocity.length() < 0.02:
			velocity = Vector3.ZERO

	velocity.y = 0.0
	var before := velocity
	move_and_slide()
	if _wish == Vector3.ZERO and get_slide_collision_count() > 0:
		var normal := get_slide_collision(0).get_normal()
		var impact := -before.dot(normal)
		if impact > 0.3:
			velocity += normal * impact * bounce

	velocity.y = 0.0
	var flat := _wish
	if flat.length() > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-turn_speed * delta))
	var weight := 1.0 - exp(-lean_speed * delta)
	var desired := _wanted_lean()
	_lean = lerpf(_lean, desired, weight)
	_pose(delta)


func _read_wish() -> Vector3:
	if camera == null:
		return Vector3.ZERO
	var forward := _axis([KEY_W, KEY_UP], [KEY_S, KEY_DOWN])
	var side := _axis([KEY_D, KEY_RIGHT], [KEY_A, KEY_LEFT])
	var look := Basis(Vector3.UP, yaw)
	return (-look.z * forward + look.x * side).limit_length()


func _axis(plus: Array[Key], minus: Array[Key]) -> float:
	return float(plus.any(Input.is_physical_key_pressed)) - float(minus.any(Input.is_physical_key_pressed))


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
	return swim_lean * along


func _pose(delta: float) -> void:
	var tilt := Basis(Vector3.RIGHT, -_lean)
	_shape.transform = Transform3D(tilt, CENTER)
	if body == null:
		return
	var calm := 1.0 - lean_amount() * 0.6
	var drift := Vector3(sin(_time * 0.7) * 0.5, 0, 0) * sway * calm
	var roll := Basis.from_euler(Vector3(sin(_time * 0.6) * 0.04, 0, sin(_time * 0.8 + 1.0) * 0.05) * calm)
	var swim := smoothstep(0.0, 1.0, lean_amount())
	var tilt_offset := swim_lean * swim - _lean
	body.animate(delta, swim, Basis(Vector3.RIGHT, tilt_offset) * roll, drift)

var yaw := 0.0
var pitch := -0.16
var zoom := 3.5


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch - event.relative.y * 0.003, -1.35, 1.35)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(1.6, zoom - 0.25)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(7.0, zoom + 0.25)


func _process(_delta: float) -> void:
	_update_camera()


func _update_camera() -> void:
	var pivot := global_position + Vector3.UP * 1.08
	var view := Basis.from_euler(Vector3(pitch, yaw, 0))
	var eye := pivot + view.z * zoom
	var query := PhysicsRayQueryParameters3D.create(pivot, eye, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		eye = hit.position + hit.normal * 0.12
	camera.global_transform = Transform3D(view, eye)
