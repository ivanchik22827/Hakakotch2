extends Node3D
## Партизан у железной дороги: модель characters/partizan. Ходит и выбирает
## цели глава (ally.gd, vera.gd), здесь — его AnimationTree:
##   idle (сидит) ↔ move (гуськом), idle → throw → idle,
##   idle → stand → salute → run (прощание и уход).

signal throw_released(at: Transform3D)
signal farewell_done

## Когда в клипе throw граната покидает руку и когда он достаёт новую, с.
const RELEASE_AT := 3.56
const THROW_RATE := 1.3
const MOVE := 1.15
const RUN := 3.7

@onready var body: CharacterBody3D = $Body
@onready var tree: AnimationTree = $Body/AnimationTree
@onready var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
@onready var grenade: Node3D = $Body/Facing/Model/Skeleton3D/Hand/Placeholder
@onready var owner_body := get_parent() as CharacterBody3D

var _pose := "crouch"
var _released := false


func _ready() -> void:
	body.set_physics_process(false)
	body.collision_layer = 0
	body.collision_mask = 0
	($Body/Collision as CollisionShape3D).disabled = true
	# Свои реакции контроллера модели (уход к exit_marker) здесь не нужны.
	for c in playback.state_started.get_connections():
		playback.state_started.disconnect(c["callable"])
	playback.state_started.connect(_on_state)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func get_pose() -> String:
	return _pose


func clip() -> StringName:
	return playback.get_current_node()


func busy() -> bool:
	return _pose in ["throw", "farewell"]


## crouch — сидит; throw / crouch_throw — бросок; farewell — встаёт,
## отдаёт честь и бежит (сигнал farewell_done в начале бега).
func pose(p: String) -> void:
	match p:
		"throw", "crouch_throw":
			if _pose == "farewell" or clip() == &"throw":
				return
			_pose = "throw"
			_released = false
			grenade.show()
			playback.travel(&"throw")
		"farewell":
			if _pose == "farewell":
				return
			_pose = "farewell"
			grenade.hide()
			playback.travel(&"stand")
		_:
			if _pose == "farewell":
				return
			if _pose == "throw":
				_released = true
				playback.start(&"idle")
			_pose = "crouch"
			grenade.show()


func _on_state(state: StringName) -> void:
	if state == &"run":
		farewell_done.emit()
	elif state == &"idle":
		if _pose == "throw":
			_pose = "crouch"
		if _pose == "crouch":
			grenade.show()


func set_move(_kind: String, _speed := 0.0) -> void:
	pass


func _physics_process(delta: float) -> void:
	var v := owner_body.velocity if owner_body else Vector3.ZERO
	var speed := Vector2(v.x, v.z).length()
	var now := clip()
	var rate := 1.0
	if _pose == "crouch":
		if speed > 0.2 and now == &"idle":
			playback.travel(&"move")
		elif speed <= 0.2 and now == &"move":
			playback.travel(&"idle")
		if now == &"move":
			rate = clampf(speed / MOVE, 0.8, 1.7)
	elif now == &"throw":
		rate = THROW_RATE
	elif now == &"run":
		rate = clampf(speed / RUN, 0.8, 1.5)
	tree.advance(delta * rate)
	if _pose == "throw" and not _released and clip() == &"throw" \
			and playback.get_current_play_position() >= RELEASE_AT:
		_released = true
		throw_released.emit(grenade.get_node("Grenade").global_transform)
		grenade.hide()
