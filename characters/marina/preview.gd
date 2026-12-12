extends Node3D

@onready var player := $Marina
@onready var contact := $Terminal/Contact


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for i in range(-8, 9):
		for axis in 2:
			if i == 0 and axis == 0:
				continue
			var line := $Floor/GridLine.duplicate() as MeshInstance3D
			$Floor.add_child(line)
			line.rotation.y = axis * PI / 2
			line.position += line.basis.z * i * 2.0


func _physics_process(_delta: float) -> void:
	var offset: Vector3 = player.global_position - contact.global_position
	player.near_handhold = offset.length() <= 1.4 and offset.z > -0.5
	var hint := "WASD  /  Mouse  /  R  Reset  /  Esc"
	if not player.control_enabled:
		hint += "\n[E]  Release"
	elif player.near_handhold:
		hint += "\n[E]  Dock"
	$Hint.text = hint


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		KEY_R:
			player.body.release()
			player.control_enabled = true
			player.place(Vector3.ZERO, 0.0)
			player.yaw = 0.0
			player.pitch = -0.16
		KEY_E:
			if not player.control_enabled:
				player.body.release()
				player.control_enabled = true
			elif player.near_handhold and player.body.reach_enabled:
				player.control_enabled = false
				player.body.approach(contact)
