extends CanvasLayer
## Esc freezes the last presented viewport. Instanced once by the Game autoload,
## which decides when a pause is allowed. F6 runs it alone over a preview.

const SettingsScreen := preload("res://Menu/settings menu/settings.tscn")

@onready var still: TextureRect = $Still
@onready var loom := $Still/Loom
@onready var actions := $Still/Loom/Actions.get_children()
@onready var noise: Button = $Still/Loom/Noise
var previous_mouse: Input.MouseMode
var previous_focus: Control
var transition: Tween
var settings: Control
var leaving := false
var highlight := 0.0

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
	noise.toggled.connect(_mute_noise)
	for button in actions:
		button.focus_neighbor_right = button.get_path_to(noise)
	noise.focus_neighbor_left = noise.get_path_to(actions[0])
	noise.draw.connect(_draw_noise_icon)
	if get_tree().current_scene == self:
		# Only F6 gets a moving backdrop. The overlay never samples a predefined image.
		var preview := load("res://Menu/pause menu/preview.gd").new() as ColorRect
		preview.name = "Preview"
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(preview)
		move_child(preview, 0)

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if still.visible:
		# The settings screen, when open, takes Esc first.
		get_viewport().set_input_as_handled()
		_resume()
	elif get_tree().current_scene == self:
		get_viewport().set_input_as_handled()
		freeze()

func freeze() -> void:
	if still.visible or DisplayServer.get_name() == "headless":
		return
	# Synchronous, once per pause, before showing UI or drawing another frame.
	var image := get_viewport().get_texture().get_image()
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
	if not noise.button_pressed:
		$Hum.play()
	still.material.set_shader_parameter("reveal", 0.0)
	loom.modulate.a = 0.0
	transition = create_tween().set_parallel()
	transition.tween_property(still.material, "shader_parameter/reveal", 1.0, .52)
	transition.tween_property(loom, "modulate:a", 1.0, .32).set_delay(.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _process(delta: float) -> void:
	if not noise.is_visible_in_tree():
		return
	var target := float(noise.is_hovered() or noise.has_focus())
	if highlight != target:
		highlight = move_toward(highlight, target, delta * 8.0)
		noise.queue_redraw()


func _draw_noise_icon() -> void:
	var c := noise.size * 0.5
	var ink := Color("f6ead0bf").lerp(Color("fff3dc"), highlight)
	var r := 13.0 + highlight * 3.0
	var x := Vector2(r, 0)
	var y := Vector2(0, r)
	var diamond := PackedVector2Array([c-y, c+x, c+y, c-x])
	noise.draw_colored_polygon(diamond, Color("100f0a99").lerp(Color("972c1feb"), highlight))
	diamond.append(c-y)
	noise.draw_polyline(diamond, Color(ink, .24 + highlight * .6), 1.0, true)
	noise.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-6,-2), c + Vector2(-3,-2), c + Vector2(0,-5),
		c + Vector2(0,5), c + Vector2(-3,2), c + Vector2(-6,2)
	]), ink)
	if noise.button_pressed:
		for side in [-1, 1]:
			noise.draw_line(c + Vector2(2,-2*side), c + Vector2(6,2*side),
					Color("ff927a").lerp(ink, highlight), 1.4, true)
	else:
		for radius in [3, 6]:
			noise.draw_arc(c, radius, -.72, .72, 10, ink, 1.25, true)


func _mute_noise(muted: bool) -> void:
	noise.tooltip_text = "Включить шум паузы" if muted else "Выключить шум паузы"
	noise.queue_redraw()
	if muted:
		$Hum.stop()
	elif still.visible and loom.visible:
		$Hum.play()

func _select(index: int) -> void:
	if index == loom.selected:
		return
	loom.select(index)
	$Tick.pitch_scale = 1.18 - index * .07
	$Tick.play()

func _press(index: int) -> void:
	if leaving:
		return
	if index == 0:
		_resume()
		return
	loom.pulse = 1.0
	$Click.play()
	$Cut.play()
	if index == 1:
		_open_settings()
	else:
		leaving = true
		Game.to_menu()

func _open_settings() -> void:
	settings = SettingsScreen.instantiate()
	settings.closed.connect(_close_settings)
	loom.hide()
	$Hum.stop()
	add_child(settings)

func _close_settings() -> void:
	settings.queue_free()
	settings = null
	loom.show()
	if not noise.button_pressed:
		$Hum.play()
	actions[1].grab_focus()

## Drops the overlay without sound: the Game autoload is already changing scenes.
func dismiss() -> void:
	leaving = false
	if not still.visible:
		return
	if settings:
		settings.queue_free()
		settings = null
		loom.show()
	transition.kill()
	for player in [$Hum, $Cut, $Tick]:
		player.stop()
	still.hide()
	still.texture = null
	previous_focus = null
	get_tree().paused = false

func _resume() -> void:
	if not still.visible or leaving:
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
