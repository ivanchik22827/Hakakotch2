extends Node3D
## Гражданские (characters/civilians): idle, walk, run, crouch_idle,
## crouch_walk. Состояние выбирается по скорости и позе, темп клипа — по
## скорости, чтобы ноги не скользили.

const SPEED := {&"walk": 1.5, &"crouch_walk": 1.3, &"run": 3.7}

@onready var body: CharacterBody3D = $Body
@onready var tree: AnimationTree = $Body/AnimationTree
@onready var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
@onready var owner_body := get_parent() as CharacterBody3D

var _pose := "stand"


func _ready() -> void:
	body.collision_layer = 0
	body.collision_mask = 0
	($Body/Collision as CollisionShape3D).disabled = true
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.advance(0.0)
	tree.advance(randf() * 1.5)


func get_pose() -> String:
	return _pose


func clip() -> StringName:
	return playback.get_current_node()


func pose(p: String) -> void:
	_pose = p


func set_move(_kind: String, _speed := 0.0) -> void:
	pass


func _physics_process(delta: float) -> void:
	var v := owner_body.velocity if owner_body else Vector3.ZERO
	var speed := Vector2(v.x, v.z).length()
	var want := &"idle"
	if _pose == "crouch":
		want = &"crouch_walk" if speed > 0.2 else &"crouch_idle"
	elif speed > 2.6:
		want = &"run"
	elif speed > 0.2:
		want = &"walk"
	var now := clip()
	if now != want and playback.get_travel_path().is_empty():
		playback.travel(want)
	tree.advance(delta * (clampf(speed / float(SPEED[now]), 0.7, 1.6) if SPEED.has(now) else 1.0))
