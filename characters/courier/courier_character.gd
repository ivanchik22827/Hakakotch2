extends CharacterBody3D

signal received
signal escaped

@export var exit_marker: Marker3D
@export_range(0.5, 4.0) var handover_radius := 2.2
@export_range(1.0, 7.0) var run_speed := 3.75

@onready var facing: Node3D = $Facing
@onready var playback: AnimationNodeStateMachinePlayback = $AnimationTree.get("parameters/playback")

var accepted := false
var destination: Vector3
var heading := 0.0

func can_receive(sender: Node3D) -> bool:
	return not accepted and global_position.distance_to(sender.global_position) <= handover_radius

func hand_over(sender: Node3D) -> bool:
	if not can_receive(sender):
		return false
	accepted = true
	destination = exit_marker.global_position if exit_marker else global_position - global_basis.z * 35.0
	_face(sender.global_position)
	playback.travel(&"salute")
	received.emit()
	return true

func _face(point: Vector3) -> void:
	var local := to_local(point)
	heading = atan2(local.x, local.z)

func _physics_process(delta: float) -> void:
	var motion := Vector3.ZERO
	if playback.get_current_node() == &"run":
		var offset := destination - global_position
		offset.y = 0.0
		if offset.length() < 0.05:
			hide()
			$Collision.set_deferred("disabled", true)
			$AnimationTree.active = false
			set_physics_process(false)
			escaped.emit()
			return
		_face(destination)
		var speed := move_toward(Vector2(velocity.x,velocity.z).length(), run_speed, delta * 12.0)
		motion = offset.normalized() * minf(speed, offset.length() / delta)
	facing.rotation.y = lerp_angle(facing.rotation.y, heading, 1.0-exp(-12.0*delta))
	velocity.x = motion.x
	velocity.z = motion.z
	velocity.y = -0.1 if is_on_floor() else velocity.y - get_gravity().length() * delta
	move_and_slide()
