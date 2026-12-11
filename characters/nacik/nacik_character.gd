extends CharacterBody3D

signal died(kind: StringName)

@export var walk_speed := 2.0
@export var run_speed := 4.2
@export var sprint_speed := 6.0
@export var crouch_speed := 1.2
@export var acceleration := 14.0
@export var facing_speed := 12.0

@onready var facing: Node3D = $Facing
@onready var tree: AnimationTree = $AnimationTree
@onready var anim_player: AnimationPlayer = $Facing/Model/AnimationPlayer

var move_direction := Vector3.ZERO
var sprinting := false
var crouching := false
var aiming := false
var dead := false

var _crouch_weight := 0.0
var _aim_weight := 0.0
var _jumping := false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

const DEATH_PARAMS := {
	&"death from front": "death_front",
	&"death from the front": "death_front",
	&"death from back": "death_back",
	&"death from the back": "death_back",
	&"death from right": "death_right",
	&"death from front headshot": "death_front_headshot",
	&"death from back headshot": "death_back_headshot",
	&"death crouching headshot front": "death_crouch_headshot",
}


func _ready() -> void:
	tree.active = true
	tree.set("parameters/locomotion/blend_position", Vector2.ZERO)
	tree.set("parameters/crouch/blend_position", Vector2.ZERO)
	tree.set("parameters/ground/blend_amount", 0.0)
	tree.set("parameters/base/blend_amount", 0.0)


func set_move_direction(direction: Vector3) -> void:
	move_direction = direction.limit_length(1.0)


func set_sprinting(value: bool) -> void:
	sprinting = value


func set_crouching(value: bool) -> void:
	crouching = value


func set_aiming(value: bool) -> void:
	aiming = value


func turn_left() -> void:
	_do_turn("turn_left", "turn 90 left", PI * 0.5)


func turn_right() -> void:
	_do_turn("turn_right", "turn 90 right", -PI * 0.5)


func crouch_turn_left() -> void:
	_do_turn("crouch_turn_left", "crouching turn 90 left", PI * 0.5)


func crouch_turn_right() -> void:
	_do_turn("crouch_turn_right", "crouching turn 90 right", -PI * 0.5)


func _do_turn(param: String, clip: StringName, yaw_delta: float) -> void:
	if dead:
		return
	tree.set("parameters/%s/request" % param, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	await get_tree().create_timer(_clip_length(clip) + 0.02).timeout
	if not dead:
		facing.rotation.y += yaw_delta


func jump() -> void:
	if dead or _jumping:
		return
	_jumping = true
	tree.set("parameters/jump_up/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	await get_tree().create_timer(_clip_length(&"jump up")).timeout
	if not dead:
		tree.set("parameters/jump_loop/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		await get_tree().create_timer(_clip_length(&"jump loop")).timeout
	if not dead:
		tree.set("parameters/jump_down/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		await get_tree().create_timer(_clip_length(&"jump down")).timeout
	_jumping = false


func die(kind: StringName = &"death from front") -> void:
	if dead:
		return
	dead = true
	sprinting = false
	crouching = false
	aiming = false
	move_direction = Vector3.ZERO
	var param: String = DEATH_PARAMS.get(kind, "death_front")
	tree.set("parameters/%s/request" % param, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	await get_tree().create_timer(_clip_length(kind) + 0.02).timeout
	if dead:
		tree.active = false
		died.emit(kind)


func reset_character() -> void:
	dead = false
	_jumping = false
	velocity = Vector3.ZERO
	tree.active = true
	for param in DEATH_PARAMS.values():
		tree.set("parameters/%s/request" % param, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	tree.set("parameters/locomotion/blend_position", Vector2.ZERO)
	tree.set("parameters/crouch/blend_position", Vector2.ZERO)
	tree.set("parameters/ground/blend_amount", 0.0)
	tree.set("parameters/base/blend_amount", 0.0)
	anim_player.play(&"idle")


func _clip_length(clip: StringName) -> float:
	var lib := anim_player.get_animation_library(&"")
	if lib and lib.has_animation(clip):
		return lib.get_animation(clip).length
	return 1.0


func _physics_process(delta: float) -> void:
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		velocity.y -= _gravity * delta
		move_and_slide()
		return

	var speed := walk_speed
	if crouching:
		speed = crouch_speed
	elif sprinting:
		speed = sprint_speed
	if aiming:
		speed = 0.0

	var desired := move_direction * speed
	velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)
	velocity.y -= _gravity * delta
	move_and_slide()

	if move_direction.length_squared() > 0.0001 and not aiming:
		var target_yaw := atan2(-move_direction.x, -move_direction.z)
		facing.rotation.y = lerp_angle(facing.rotation.y, target_yaw, 1.0 - exp(-facing_speed * delta))

	var target_crouch := 1.0 if crouching else 0.0
	var target_aim := 1.0 if aiming else 0.0
	_crouch_weight = move_toward(_crouch_weight, target_crouch, delta * 6.0)
	_aim_weight = move_toward(_aim_weight, target_aim, delta * 6.0)
	tree.set("parameters/ground/blend_amount", _crouch_weight)
	tree.set("parameters/base/blend_amount", _aim_weight)

	var planar := Vector3(velocity.x, 0.0, velocity.z)
	var local := facing.global_basis.inverse() * planar
	if crouching:
		var crouch_blend := Vector2(local.x, -local.z) / crouch_speed
		tree.set("parameters/crouch/blend_position", crouch_blend.limit_length(1.0))
		tree.set("parameters/locomotion/blend_position", Vector2.ZERO)
	else:
		var blend := Vector2(local.x, -local.z) / run_speed
		tree.set("parameters/locomotion/blend_position", blend.limit_length(1.5))
		tree.set("parameters/crouch/blend_position", Vector2.ZERO)
