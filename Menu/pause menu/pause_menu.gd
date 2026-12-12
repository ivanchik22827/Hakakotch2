extends CanvasLayer
## Esc freezes the last presented viewport. No scene changes or global registrations.

@onready var still: TextureRect = $Still
@onready var loom := $Still/Loom
@onready var actions := $Still/Loom/Actions.get_children()
var previous_mouse: Input.MouseMode
var previous_focus: Control
var transition: Tween

func _ready() -> void:
	for i in actions.size():
		var button: Button = actions[i]
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.focus_neighbor_top = button.get_path_to(actions[i - 1])
		button.focus_neighbor_bottom = button.get_path_to(actions[(i + 1) % actions.size()])
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(_select.bind(i))
		button.pressed.connect(_press.bind(i))
	$Hum.finished.connect($Hum.play)
	if get_tree().current_scene == self:
		# Only F6 gets a moving backdrop. The overlay never samples a predefined image.
		var preview := load("res://Menu/pause menu/preview.gd").new() as ColorRect
		preview.name = "Preview"
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(preview)
		move_child(preview, 0)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (still.visible or not get_tree().paused):
		get_viewport().set_input_as_handled()
		if still.visible:
			_resume()
		else:
			_freeze()

func _freeze() -> void:
	# Synchronous, once per pause, before showing UI or drawing another frame.
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	if image.get_format() == Image.FORMAT_RGB8:
		image.convert(Image.FORMAT_RGBA8)
	still.texture = ImageTexture.create_from_image(image)
	previous_mouse = Input.mouse_mode
	previous_focus = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	still.show()
	loom.reset()
	actions[0].grab_focus()
	$Cut.play()
	$Hum.play()
	still.material.set_shader_parameter("reveal", 0.0)
	loom.modulate.a = 0.0
	transition = create_tween().set_parallel()
	transition.tween_property(still.material, "shader_parameter/reveal", 1.0, .52)
	transition.tween_property(loom, "modulate:a", 1.0, .32).set_delay(.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _select(index: int) -> void:
	if index == loom.selected:
		return
	loom.select(index)
	$Tick.pitch_scale = 1.18 - index * .07
	$Tick.play()

func _press(index: int) -> void:
	if index == 0:
		_resume()
	else:
		# Local feedback only until the team connects the two destinations.
		loom.pulse = 1.0
		$Click.play()
		$Cut.play()

func _resume() -> void:
	if not still.visible:
		return
	transition.kill()
	$Hum.stop()
	$Tick.stop()
	$Cut.stop()
	$Click.play()
	still.hide()
	still.texture = null
	_restore()

func _restore() -> void:
	get_tree().paused = false
	Input.mouse_mode = previous_mouse
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	previous_focus = null

func _exit_tree() -> void:
	if still.visible:
		_restore()
	for player in [$Hum, $Cut, $Tick, $Click]:
		player.stop()
		player.stream = null
