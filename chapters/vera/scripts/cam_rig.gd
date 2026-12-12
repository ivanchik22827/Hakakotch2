extends Node3D
## Камера от третьего лица на SpringArm3D: пружина не пускает камеру в
## стены (слой 1). Мышь (в захвате) крутит камеру. ПКМ — прицел: камера
## подходит ближе к плечу. Тряска — shake().
## Узлы: CamRig (этот) → Arm (SpringArm3D) → Camera (Camera3D).

@export var sensitivity := 0.0024
@export var length := 3.4
@export var aim_length := 1.55
@export var shoulder := 0.45
@export var aim_shoulder := 0.72
@export var pivot_height := 1.55

var target: Node3D
var yaw := 0.0
var pitch := deg_to_rad(-10.0)
var aiming := false
var aim := 0.0
var input_enabled := true

var shot_kick := 0.0
var _shake := 0.0
var _crouch_k := 0.0
@onready var arm: SpringArm3D = $Arm
@onready var camera: Camera3D = $Arm/Camera


func _ready() -> void:
	arm.collision_mask = 1
	arm.margin = 0.15
	if arm.shape == null:
		var s := SphereShape3D.new()
		s.radius = 0.22
		arm.shape = s


func setup(t: Node3D) -> void:
	target = t
	if t is CollisionObject3D:
		arm.add_excluded_object((t as CollisionObject3D).get_rid())
	snap_behind()


func snap_behind() -> void:
	if target:
		yaw = target.global_rotation.y
		_follow(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		var s := sensitivity * lerpf(1.0, 0.6, aim)
		yaw -= m.relative.x * s
		pitch = clampf(pitch - m.relative.y * s, deg_to_rad(-60), deg_to_rad(35))


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Луч прицела: [начало, направление].
func aim_ray() -> Array:
	return [camera.global_position, -camera.global_basis.z]


func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func right_flat() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))


func _process(delta: float) -> void:
	aim = move_toward(aim, 1.0 if aiming else 0.0, delta * 6.0)
	_follow(delta)


func _follow(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	# Присед: камера плавно опускается.
	var want_c := 1.0 if target.get("crouching") else 0.0
	_crouch_k = move_toward(_crouch_k, want_c, delta * 5.0) if delta < 1.0 else want_c
	var pivot := target.global_position + Vector3(0, pivot_height - 0.5 * _crouch_k, 0)
	global_position = pivot
	rotation = Vector3(0, yaw, 0)
	# Плечо не должно уходить в стену: проверка лучом вбок.
	var want_side := lerpf(shoulder, aim_shoulder, aim)
	var side_dir := right_flat()
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pivot, pivot + side_dir * (want_side + 0.25), 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		want_side = maxf(0.0, pivot.distance_to(hit["position"]) - 0.3)
	arm.position = Vector3(want_side, 0, 0)
	shot_kick *= exp(-delta * 15.0)
	arm.rotation = Vector3(pitch + shot_kick, 0, 0)
	arm.spring_length = lerpf(length, aim_length, aim)
	camera.fov = lerpf(70.0, 52.0, aim)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 1.5)
		camera.h_offset = randf_range(-1, 1) * _shake * 0.12
		camera.v_offset = randf_range(-1, 1) * _shake * 0.12
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
