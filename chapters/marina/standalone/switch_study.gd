extends ColorRect

var enabled := false
var position_ratio := 0.0
var brightness := 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()
	_process(0.0)


func _fit() -> void:
	var available := get_viewport_rect().size
	size = Vector2(212,266) * minf(available.x/212.,available.y/266.)
	position = (available-size)*.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		enabled = not enabled
		accept_event()


func _process(delta: float) -> void:
	position_ratio = move_toward(position_ratio,float(enabled),delta*5.)
	brightness = move_toward(brightness,float(position_ratio>.55),delta*8.)
	material.set_shader_parameter("travel",position_ratio)
	material.set_shader_parameter("light",brightness)
