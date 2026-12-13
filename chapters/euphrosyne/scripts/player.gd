extends CharacterBody3D
## Евфросиния под управлением игрока: клавиши из настроек (по умолчанию WASD)
## или стрелки, направление — от камеры.

@export var speed := 2.7
@export var turn_speed := 10.0

var control_enabled := false
var camera: Camera3D
var body: Node3D  # npc.gd
var _grav := 9.8
var _move_dir := Vector3.ZERO
var _turn: Tween


func _ready() -> void:
	body = get_node_or_null("Body")
	collision_mask = 1 | 2  # стены и люди


## Перенести Евфросинию (смена локации).
func place(pos: Vector3, yaw: float) -> void:
	global_position = pos
	_stop_turn()
	rotation.y = yaw
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if control_enabled:
		if Input.is_action_pressed(&"ona_forward") or Input.is_physical_key_pressed(KEY_UP):
			input.y += 1
		if Input.is_action_pressed(&"ona_backward") or Input.is_physical_key_pressed(KEY_DOWN):
			input.y -= 1
		if Input.is_action_pressed(&"ona_left") or Input.is_physical_key_pressed(KEY_LEFT):
			input.x -= 1
		if Input.is_action_pressed(&"ona_right") or Input.is_physical_key_pressed(KEY_RIGHT):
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
			_stop_turn()
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0, 1))


func is_moving() -> bool:
	return _move_dir != Vector3.ZERO


## Шаги «по сценарию», когда управление забрано: пройти через точки одной плавной дугой и к концу пути повернуться к look_at.
## Поворот идёт вместе с ходьбой, всегда в ближнюю сторону.
func walk_around(points: Array[Vector3], look_at: Vector3, spd := 1.6) -> void:
	var stops := PackedVector3Array([global_position])
	for p in points:
		var flat := Vector3(p.x, global_position.y, p.z)
		if flat.distance_to(stops[-1]) > 0.02:
			stops.append(flat)
	var path := Curve3D.new()
	for i in stops.size():
		var bend := Vector3.ZERO
		if i > 0 and i < stops.size() - 1:
			bend = (stops[i + 1] - stops[i - 1]).normalized() * minf(stops[i].distance_to(stops[i - 1]), stops[i].distance_to(stops[i + 1])) * 0.4
		path.add_point(stops[i], -bend, bend)
	var length := path.get_baked_length()
	var to_look := look_at - stops[-1]
	var last_yaw := atan2(-to_look.x, -to_look.z)
	_stop_turn()
	if body:
		body.set("_walking", true)
	var gone := 0.0
	while gone < length or absf(angle_difference(rotation.y, last_yaw)) > 0.02:
		var delta := get_physics_process_delta_time()
		gone = minf(gone + spd * delta, length)
		global_position = path.sample_baked(gone, true)
		var ahead := path.sample_baked(minf(gone + 0.25, length), true) - global_position
		var yaw := atan2(-ahead.x, -ahead.z) if ahead.length() > 0.05 else last_yaw
		yaw = lerp_angle(yaw, last_yaw, smoothstep(length - 0.9, length - 0.15, gone))
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-7.0 * delta))
		if body and gone >= length:
			body.set("_walking", false)
		await get_tree().physics_frame
	if body:
		body.set("_walking", false)


func face_toward(point: Vector3, dur := 0.3) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() < 0.01:
		return
	var target_yaw := atan2(-d.x, -d.z)
	_stop_turn()
	if dur <= 0.0:
		rotation.y = target_yaw
		return
	# Начальный угол берём сразу: move_and_slide() переписывает rotation.y в −π…π,
	# и твин, начатый кадром позже, прокрутил бы Евфросинию на полный круг.
	var from := rotation.y
	_turn = create_tween()
	_turn.tween_method(func(k: float) -> void: rotation.y = lerp_angle(from, target_yaw, k), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)


func _stop_turn() -> void:
	if _turn:
		_turn.kill()
		_turn = null
