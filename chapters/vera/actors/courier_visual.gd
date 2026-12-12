extends Node3D
## Связной: модель characters/courier. Стоит и разговаривает (idle), по
## pose("salute") отдаёт честь, а по окончании дерево само переходит в бег —
## тогда приходит farewell_done, и глава уводит его.

signal farewell_done

const RUN := 3.75

@onready var body: CharacterBody3D = $Body
@onready var tree: AnimationTree = $Body/AnimationTree
@onready var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
@onready var owner_body := get_parent() as CharacterBody3D

var _pose := "stand"


func _ready() -> void:
	body.set_physics_process(false)
	body.collision_layer = 0
	body.collision_mask = 0
	($Body/Collision as CollisionShape3D).disabled = true
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	playback.state_started.connect(func(s: StringName) -> void:
		if s == &"run":
			farewell_done.emit())


func get_pose() -> String:
	return _pose


func clip() -> StringName:
	return playback.get_current_node()


func pose(p: String) -> void:
	if p == "salute" and _pose != "salute":
		_pose = p
		playback.travel(&"salute")


func set_move(_kind: String, _speed := 0.0) -> void:
	pass


func _physics_process(delta: float) -> void:
	var v := owner_body.velocity if owner_body else Vector3.ZERO
	var rate := 1.0
	if clip() == &"run":
		rate = clampf(Vector2(v.x, v.z).length() / RUN, 0.8, 1.4)
	tree.advance(delta * rate)
