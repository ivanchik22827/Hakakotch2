extends Control
## The game starts here. Scene changes and the save file belong to the Game autoload.

const SettingsScreen := preload("res://Menu/settings menu/settings.tscn")
const Benchmark := preload("res://core/benchmark.gd")
const RESTART := "НАЧАТЬ ЗАНОВО?"

@onready var art := $Print
@onready var choices := $Print/Actions.get_children()
@onready var new_game: Button = $Print/Actions/NewGame
@onready var resume: Button = $Print/Actions/Continue
@onready var new_game_text := new_game.text
@onready var screen: ShaderMaterial = $Signal.material

var selected := -1
var pulse: Tween
var reveal: Tween
var settings: Control


func _sync_stork() -> void:
	var amount := 0.0
	if GraphicsSettings.preset == GraphicsSettings.Preset.BALANCED:
		amount = 0.5
	elif GraphicsSettings.preset == GraphicsSettings.Preset.PERFORMANCE:
		amount = 1.0
	$Memory.material.set_shader_parameter("ascii_amount", amount)


func _ready() -> void:
	GraphicsSettings.changed.connect(_sync_stork)
	_sync_stork()
	if Benchmark.needed():
		var test := Benchmark.new()
		add_child(test)
		await test.finished
		test.queue_free()
	resume.disabled = not Game.has_save()
	var open := choices.filter(func(button: Button) -> bool: return not button.disabled)
	for i in choices.size():
		var button: Button = choices[i]
		if button.disabled:
			button.focus_mode = Control.FOCUS_NONE
			continue
		var place := open.find(button)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.focus_neighbor_top = button.get_path_to(open[place - 1])
		button.focus_neighbor_bottom = button.get_path_to(open[(place + 1) % open.size()])
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(_highlight.bind(i))
		button.button_down.connect(_press_effect)
	new_game.pressed.connect(_start_new)
	new_game.focus_exited.connect(func() -> void: new_game.text = new_game_text)
	resume.pressed.connect(Game.continue_saved)
	$Print/Actions/Settings.pressed.connect(_open_settings)
	$Print/Actions/Credits.pressed.connect(Game.show_credits)
	$Print/Actions/Quit.pressed.connect(get_tree().quit)
	(new_game if resume.disabled else resume).grab_focus()
	$Wind.finished.connect($Wind.play)
	$Hum.finished.connect($Hum.play)
	$Music.finished.connect($Music.play)
	_play($Wind)
	_play($Hum)
	_play($Music)
	_glitch(.85)
	screen.set_shader_parameter("dissolve", 1.)
	reveal = create_tween()
	reveal.tween_property(screen, "shader_parameter/dissolve", 0., .78)


func _exit_tree() -> void:
	for player in [$Music, $Wind, $Hum, $Click, $Tick, $Break]:
		player.stop()
		player.stream = null


## A new game erases the save, so the first press only asks.
func _start_new() -> void:
	if not resume.disabled and new_game.text != RESTART:
		new_game.text = RESTART
		return
	Game.start_new()


func _open_settings() -> void:
	settings = SettingsScreen.instantiate()
	settings.closed.connect(_close_settings)
	art.hide()
	add_child(settings)


func _close_settings() -> void:
	settings.queue_free()
	settings = null
	art.show()
	$Print/Actions/Settings.grab_focus()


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
