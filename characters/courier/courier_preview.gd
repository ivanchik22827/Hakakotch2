extends Node3D

@onready var courier = $Courier

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: courier.hand_over($Vera)
			KEY_R: get_tree().reload_current_scene()

func _process(_delta: float) -> void:
	if courier.accepted:
		$HUD/Prompt.text = "Сведения переданы"
	elif courier.can_receive($Vera):
		$HUD/Prompt.text = "[E]  Передать сведения"
	else:
		$HUD/Prompt.text = "Подойдите к связному"
