extends Node3D

const LABELS := ["Ждёт разговора", "В укрытии", "Меняет позицию", "Бросок", "Встаёт", "Отдаёт честь", "Убегает", "Покинул карту"]
@onready var npc = $Partizan
var yaw := 0.36
var pitch := 0.26
var distance := 5.4

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.008
		pitch = clampf(pitch + event.relative.y * 0.006, 0.04, 1.35)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(1.9, distance - 0.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(10.0, distance + 0.4)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: npc.start_support()
			KEY_F: npc.finish_support()
			KEY_R: get_tree().reload_current_scene()
			KEY_1, KEY_2, KEY_3: npc.move_to_section(KEY_2 - event.physical_keycode)
			KEY_G: npc.throw_placeholder()

func _process(_delta: float) -> void:
	var target := Vector3(0, 0.83, 0)
	$Camera.position = target + Vector3(sin(yaw)*cos(pitch), sin(pitch), -cos(yaw)*cos(pitch)) * distance
	$Camera.look_at(target)
	$HUD/Status.text = "Партизан    /    " + LABELS[npc.state]
	if npc.state == npc.State.REST:
		$HUD/Status.text += "    %.1f с" % npc.remaining
