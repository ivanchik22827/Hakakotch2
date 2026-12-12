extends Control
## Standalone presentation only. The four Buttons have no game actions.

@onready var art := $Print
@onready var choices := $Print/Actions.get_children()
@onready var screen: ShaderMaterial = $Signal.material

var selected := -1
var pulse: Tween
var reveal: Tween


func _ready() -> void:
	for i in choices.size():
		var button: Button = choices[i]
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.focus_neighbor_top = button.get_path_to(choices[i - 1])
		button.focus_neighbor_bottom = button.get_path_to(choices[(i + 1) % choices.size()])
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(_highlight.bind(i))
		button.button_down.connect(_press_effect)
	choices[0].grab_focus()
	$Wind.finished.connect($Wind.play)
	$Hum.finished.connect($Hum.play)
	_play($Wind)
	_play($Hum)
	_glitch(.85)
	screen.set_shader_parameter("dissolve", 1.)
	reveal = create_tween()
	reveal.tween_property(screen, "shader_parameter/dissolve", 0., .78)


func _exit_tree() -> void:
	for player in [$Wind, $Hum, $Click, $Tick, $Break]:
		player.stop()
		player.stream = null


func _play(player: AudioStreamPlayer) -> void:
	if DisplayServer.get_name() != "headless":
		player.play()


func _highlight(index: int) -> void:
	if selected == index:
		return
	if selected >= 0:
		choices[selected].selected = false
		$Tick.pitch_scale = 1.18 - index * .065
		_play($Tick)
		_glitch(.38)
	selected = index
	var button := choices[index] as Button
	button.selected = true
	art.target_y = $Print/Actions.position.y + button.position.y + button.size.y * .5


func _press_effect() -> void:
	_play($Click)
	_play($Break)
	_glitch(.85)
	if reveal:
		reveal.kill()
	reveal = create_tween()
	reveal.tween_property(screen, "shader_parameter/dissolve", .38, .11)
	reveal.tween_property(screen, "shader_parameter/dissolve", 0., .32)


func _glitch(strength: float) -> void:
	art.disturbance = strength
	if pulse:
		pulse.kill()
	screen.set_shader_parameter("glitch", strength)
	pulse = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pulse.tween_property(screen, "shader_parameter/glitch", 0., .31)
