extends CharacterBody3D
## Евфросиния под управлением игрока. Ввод без InputMap (глава не зависит от
## настроек ввода проекта): WASD / стрелки, направление — от камеры.

@export var speed := 2.7
@export var turn_speed := 10.0

var control_enabled := false
var camera: Camera3D
var body: Node3D  # npc.gd
var _grav := 9.8
var _move_dir := Vector3.ZERO


func _ready() -> void:
	body = get_node_or_null("Body")
	collision_mask = 1 | 2  # стены и люди


## Перенести Евфросинию (смена локации).
func place(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation.y = yaw
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if control_enabled:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			input.y += 1
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			input.y -= 1
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			input.x -= 1
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			input.x += 1
	var dir := Vector3.ZERO
	if input != Vector2.ZERO and camera:
		var fwd := -camera.global_transform.basis.z
		fwd.y = 0
		fwd = fwd.normalized()
		var right := camera.global_transform.basis.x
		right.y = 0
		right = right.normalized()
		dir = (fwd * input.y + right * input.x).normalized()
	_move_dir = dir
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= _grav * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	if body:
		body.set("_walking", dir != Vector3.ZERO)
		if dir != Vector3.ZERO:
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0, 1))


func is_moving() -> bool:
	return _move_dir != Vector3.ZERO


## Шаги «по сценарию» — когда управление забрано режиссёром.
func step_to(target: Vector3, spd := 1.6) -> void:
	var flat := Vector3(target.x, global_position.y, target.z)
	var dist := global_position.distance_to(flat)
	if dist < 0.02:
		return
	face_toward(flat, 0.2)
	if body:
		body.set("_walking", true)
	var tw := create_tween()
	tw.tween_property(self, "global_position", flat, dist / spd)
	await tw.finished
	if body:
		body.set("_walking", false)


func face_toward(point: Vector3, dur := 0.3) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() < 0.01:
		return
	var target_yaw := atan2(-d.x, -d.z)
	target_yaw = rotation.y + wrapf(target_yaw - rotation.y, -PI, PI)
	if dur <= 0.0:
		rotation.y = target_yaw
	else:
		create_tween().tween_property(self, "rotation:y", target_yaw, dur).set_trans(Tween.TRANS_SINE)
