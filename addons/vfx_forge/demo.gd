extends Node3D

func _ready() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 2.5, 8)
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -30, 0)
	add_child(light)
