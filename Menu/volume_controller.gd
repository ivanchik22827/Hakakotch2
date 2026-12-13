extends Node
## Debug-only master volume. Change the value in the remote inspector while the game runs.

@export_range(0.0, 200.0, 1.0) var volume := 100.0:
	set(value):
		volume = value
		AudioServer.set_bus_volume_linear(0, value / 100.0)


func _ready() -> void:
	volume = roundi(AudioServer.get_bus_volume_linear(0) * 100.0)
