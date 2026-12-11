extends Node3D

@onready var npc: CharacterBody3D = $Nacik
@onready var camera: Camera3D = $Camera3D
@onready var state_label: Label = $HUD/State

var crouching := false
var aiming := false

const CAMERA_OFFSET := Vector3(3.2, 2.2, 4.2)


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_C:
			crouching = not crouching
		KEY_R:
			aiming = not aiming
		KEY_SPACE:
			npc.jump()
		KEY_Q:
			if crouching:
				npc.crouch_turn_left()
			else:
				npc.turn_left()
		KEY_E:
			if crouching:
				npc.crouch_turn_right()
			else:
				npc.turn_right()
		KEY_F:
			npc.die(&"death from front")
		KEY_1:
			npc.die(&"death from back")
		KEY_2:
			npc.die(&"death from right")
		KEY_3:
			npc.die(&"death from front headshot")
		KEY_4:
			npc.die(&"death from back headshot")
		KEY_5:
			npc.die(&"death crouching headshot front")
		KEY_X:
			npc.reset_character()
			crouching = false
			aiming = false


func _physics_process(_delta: float) -> void:
	npc.set_crouching(crouching)
	npc.set_aiming(aiming)
	var input := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	var direction := camera.global_basis * Vector3(input.x, 0.0, input.y)
	direction.y = 0.0
	npc.set_move_direction(direction.normalized() if direction.length() > 0.01 else Vector3.ZERO)
	npc.set_sprinting(Input.is_physical_key_pressed(KEY_SHIFT))
	_update_camera()
	_update_state()


func _update_camera() -> void:
	camera.global_position = npc.global_position + CAMERA_OFFSET
	camera.look_at(npc.global_position + Vector3(0.0, 0.95, 0.0))


func _update_state() -> void:
	var state := "idle"
	if npc.dead:
		state = "dead"
	elif aiming:
		state = "aim"
	elif crouching:
		state = "crouch"
	elif npc.get_real_velocity().length() > 0.2:
		state = "sprint" if npc.sprinting else "move"
	var blend: Vector2 = npc.get_node("AnimationTree").get("parameters/locomotion/blend_position")
	state_label.text = "%s  |  blend %.2f, %.2f" % [state, blend.x, blend.y]
