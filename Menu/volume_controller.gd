extends VBoxContainer
## Master volume on the main menu. Uses the same saved value as the settings screen.

const SETTINGS_PATH := "user://ona_settings.cfg"

@onready var slider: HSlider = $Slider


func _ready() -> void:
	sync_from_bus()
	slider.value_changed.connect(_on_value_changed)
	slider.drag_ended.connect(_on_drag_ended)
	slider.focus_exited.connect(_save)


func sync_from_bus() -> void:
	slider.set_value_no_signal(roundi(AudioServer.get_bus_volume_linear(0) * 100.0))


func _on_value_changed(value: float) -> void:
	AudioServer.set_bus_volume_linear(0, value / 100.0)


func _on_drag_ended(_changed: bool) -> void:
	_save()


func _save() -> void:
	var file := ConfigFile.new()
	file.load(SETTINGS_PATH)
	file.set_value("audio", "volume", int(slider.value))
	file.save(SETTINGS_PATH)
