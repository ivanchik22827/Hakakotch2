extends Node3D

@onready var npc: CharacterBody3D = $Nacik
@onready var camera: Camera3D = $Camera3D
@onready var state_label: Label = $HUD/State
@onready var target: StaticBody3D = $Target

var crouching := false
var aiming := false
var ai_mode := true
var feedback: Tween
var camera_yaw := 0.0
@onready var spawn_transform := npc.transform

const CAMERA_OFFSET := Vector3(3.2, 2.2, 4.2)


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	npc.target_group = &"target"
	npc.target_height = 0.0
	npc.auto_engage = ai_mode
	npc.set_target(target)
	npc.fired.connect(_on_fired)
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode:
		KEY_T:
			ai_mode = not ai_mode
			npc.auto_engage = ai_mode
			if ai_mode:
				crouching = false
				aiming = false
				npc.set_crouching(false)
				npc.set_aiming(false)
				npc.set_target(target)
			else:
				npc.target = null
				npc.set_move_direction(Vector3.ZERO)
				npc.set_aiming(false)
		KEY_C:
			if not ai_mode:
				crouching = not crouching
		KEY_R:
			if not ai_mode:
				aiming = not aiming
		KEY_Q:
			if not ai_mode:
				if crouching:
					npc.crouch_turn_left()
				else:
					npc.turn_left()
		KEY_E:
			if not ai_mode:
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
			camera_yaw = 0.0
			npc.transform = spawn_transform
			npc.facing.rotation.y = 0.0
			npc.reset_character()
			crouching = false
			aiming = false
			if ai_mode:
				npc.set_target(target)


func _physics_process(_delta: float) -> void:
	if not ai_mode and not npc.dead:
		npc.set_crouching(crouching)
		npc.set_aiming(aiming)
		var input := Vector2(
			int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
		)
		var forward := -camera.global_basis.z
		forward.y = 0.0
		var direction := camera.global_basis.x * input.x - forward.normalized() * input.y
		npc.set_move_direction(direction.normalized() if direction.length() > 0.01 else Vector3.ZERO)
		npc.set_sprinting(Input.is_physical_key_pressed(KEY_SHIFT))
	_update_camera(_delta)
	_update_state()


func _update_camera(delta := 0.0) -> void:
	if ai_mode:
		var direction := target.global_position - npc.global_position
		var yaw := atan2(-direction.x, -direction.z)
		camera_yaw = lerp_angle(camera_yaw, yaw, 1.0 - exp(-5.0 * delta))
	camera.global_position = npc.global_position + CAMERA_OFFSET.rotated(Vector3.UP, camera_yaw)
	camera.look_at(npc.global_position + Vector3(0.0, 0.95, 0.0))


func _update_state() -> void:
	var state := "Стоит"
	if npc.dead:
		state = "Погиб"
	elif npc.aiming:
		state = "Прицел сидя" if npc.crouching else "Прицел"
	elif npc.crouching:
		state = "Присед"
	elif npc.get_real_velocity().length() > 0.2:
		state = "Спринт" if npc.sprinting else "Ходьба"
	var branch := "crouch" if npc.crouching else "locomotion"
	var blend: Vector2 = npc.tree.get("parameters/%s/blend_position" % branch)
	var mode := "ИИ" if ai_mode else "Вручную"
	state_label.text = "%s  |  %s  |  blend %.2f, %.2f" % [mode, state, blend.x, blend.y]


func _on_fired(hit: Dictionary) -> void:
	if hit.get("collider") != target:
		return
	var disc := target.get_node("Disc") as MeshInstance3D
	var material := disc.material_override as StandardMaterial3D
	if material == null:
		return
	if feedback:
		feedback.kill()
	material.emission_energy_multiplier = 3.0
	feedback = create_tween()
	feedback.tween_property(material, "emission_energy_multiplier", 0.12, 0.28)
