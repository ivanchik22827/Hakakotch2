extends CharacterBody3D

signal throw_released(at: Vector3)
signal escaped

enum State { WAIT, REST, MOVE, THROW, STAND, SALUTE, RUN, DONE }

@export_range(0.5, 8.0) var section_spacing := 2.0
@export var available_sections: Array[int] = [-1, 0, 1]
@export var pause_seconds := Vector2(3.5, 7.0)
@export_range(0.1, 4.0) var crouch_speed := 1.15
@export_range(0.1, 10.0) var run_speed := 3.7
@export var exit_marker: Marker3D
@export var player: Node3D

@onready var facing: Node3D = $Facing
@onready var tree: AnimationTree = $AnimationTree
@onready var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
@onready var skeleton: Skeleton3D = $Facing/Model/Skeleton3D
@onready var prop: MeshInstance3D = $Facing/Model/Skeleton3D/Hand/Placeholder
@onready var collision: CollisionShape3D = $Collision
@onready var head := skeleton.find_bone("mixamorig_Head")
@onready var center := global_position

var state := State.WAIT
var section := 0
var remaining := 0.0
var destination := Vector3.ZERO
var released := false
var move_time := 0.0

func _ready() -> void:
	playback.state_started.connect(_on_state_started)
	tree.active = true
	tree.advance(0.0)

func start_support() -> void:
	if state == State.WAIT:
		_rest()

func finish_support() -> void:
	if state >= State.STAND:
		return
	prop.hide()
	state = State.STAND
	playback.travel(&"stand")

func _rest() -> void:
	state = State.REST
	remaining = randf_range(pause_seconds.x, pause_seconds.y)
	if playback.get_current_node() != &"idle":
		playback.travel(&"idle")

func _choose() -> void:
	match randi_range(0, 2):
		0:
			_rest()
		1:
			var options := available_sections.filter(func(i): return i != section and abs(i) <= 1)
			if options.is_empty():
				_rest()
			else:
				move_to_section(options.pick_random())
		2:
			throw_placeholder()

func move_to_section(index: int) -> void:
	if state != State.REST or index not in available_sections or absi(index) > 1:
		return
	destination = center + global_basis.x * section_spacing * index
	if global_position.distance_to(destination) < 0.04:
		return
	state = State.MOVE
	move_time = global_position.distance_to(destination) / crouch_speed + 1.0
	playback.travel(&"move")

func throw_placeholder() -> void:
	if state != State.REST:
		return
	state = State.THROW
	released = false
	playback.travel(&"throw")

func _on_state_started(clip: StringName) -> void:
	match clip:
		&"idle":
			if state == State.THROW:
				_rest()
		&"salute":
			state = State.SALUTE
		&"run":
			state = State.RUN
			destination = exit_marker.global_position if exit_marker else global_position - global_basis.x * 35.0

func _physics_process(delta: float) -> void:
	var direction := global_basis.z
	var speed := 0.0
	match state:
		State.REST:
			remaining -= delta
			if remaining <= 0.0:
				_choose()
		State.MOVE, State.RUN:
			var offset := destination - global_position
			offset.y = 0.0
			move_time -= delta
			if offset.length() <= 0.04:
				if state == State.RUN:
					state = State.DONE
					velocity = Vector3.ZERO
					tree.active = false
					hide()
					collision.set_deferred("disabled", true)
					set_physics_process(false)
					escaped.emit()
					return
				section = roundi((destination - center).dot(global_basis.x) / section_spacing)
				_rest()
			elif state == State.MOVE and move_time <= 0.0:
				_rest()
			else:
				direction = offset.normalized()
				speed = minf(run_speed if state == State.RUN else crouch_speed, offset.length() / delta)
		State.THROW:
			var t := playback.get_current_play_position() if playback.get_current_node() == &"throw" else 0.0
			prop.visible = t >= 0.48 and t < 3.56
			if not released and t >= 3.56:
				released = true
				throw_released.emit(prop.global_position)
		State.STAND, State.SALUTE:
			if is_instance_valid(player):
				direction = player.global_position - global_position
	var local := global_basis.inverse() * direction
	if Vector2(local.x, local.z).length_squared() > 0.001:
		facing.rotation.y = lerp_angle(facing.rotation.y, atan2(local.x, local.z), 1.0 - exp(-11.0 * delta))
	var height := skeleton.to_global(skeleton.get_bone_global_pose(head).origin).y - global_position.y + 0.23
	var capsule := collision.shape as CapsuleShape3D
	capsule.height = move_toward(capsule.height, clampf(height, 1.0, 1.8), delta * 3.0)
	collision.position.y = capsule.height * 0.5
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = -0.1 if is_on_floor() else velocity.y - get_gravity().length() * delta
	move_and_slide()
