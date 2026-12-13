extends Control
## Only Save commits the draft; Cancel and Esc drop it and emit closed.
## Whoever opened the screen removes it. Run alone with F6, it stays open.
## The Game autoload calls apply_saved() at startup, so saved keys and volume
## work without opening this screen.

signal closed

const PATH := "user://ona_settings.cfg"
const ACTIONS := [&"ona_forward", &"ona_left", &"ona_backward", &"ona_right", &"ona_sprint", &"ona_interact"]
const DEFAULTS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_E]
const LABELS := ["Вперёд", "Влево", "Назад", "Вправо", "Бег", "Действие"]
## Taken by the chapters themselves: jump, crouch, reload, hint.
const RESERVED := [KEY_SPACE, KEY_CTRL, KEY_C, KEY_R, KEY_H]
const PRESETS := [GraphicsSettings.Preset.PERFORMANCE, GraphicsSettings.Preset.BALANCED, GraphicsSettings.Preset.NORMAL]

@onready var panel := $Panel
@onready var mode: HSlider = $Panel/Mode
@onready var volume: HSlider = $Panel/Volume

var controls: Array[Control] = []
var keys := DEFAULTS.duplicate()
var saved_keys: Array
var saved_volume: int
var listening := -1
var sound_delay := 0.0

static func apply_saved() -> void:
	var file := ConfigFile.new()
	var bound := DEFAULTS.duplicate()
	if file.load(PATH) == OK:
		var candidate: Array = []
		for i in ACTIONS.size():
			var code = file.get_value("keys", ACTIONS[i], DEFAULTS[i])
			if typeof(code) != TYPE_INT or not _valid_key(code) or code in candidate:
				break
			candidate.append(code)
		if candidate.size() == ACTIONS.size():
			bound = candidate
		var level = file.get_value("audio", "volume", 100)
		if typeof(level) == TYPE_INT:
			_set_volume(clampi(level,0,100))
	_apply_keys(bound)

static func _bound_key(action: StringName) -> int:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event.physical_keycode
	return KEY_NONE

func _ready() -> void:
	keys.assign(ACTIONS.map(_bound_key))
	saved_volume = roundi(AudioServer.get_bus_volume_linear(0)*100.)
	saved_keys = keys.duplicate()
	mode.value = PRESETS.find(GraphicsSettings.preset)
	$Evening.material.set_shader_parameter("ascii_amount", 1.0 - mode.ratio)
	volume.value = saved_volume
	for child in panel.get_children():
		if child is Button or child is HSlider:
			controls.append(child)
	for i in controls.size():
		var item := controls[i]
		item.focus_entered.connect(_focused.bind(i))
		item.mouse_entered.connect(_hover.bind(item))
		item.focus_neighbor_top = item.get_path_to(controls[[8,0,1,1,2,3,4,5,6,6,7][i]])
		item.focus_neighbor_bottom = item.get_path_to(controls[[1,2,4,5,6,7,8,10,0,0,0][i]])
		if i >= 2 and i < 8:
			item.pressed.connect(_listen.bind(i-2))
			item.accessibility_name = LABELS[i-2]
	mode.accessibility_name = "Режим графики"
	volume.accessibility_name = "Общая громкость"
	$Panel/Save.accessibility_name = "Сохранить"
	$Panel/Reset.accessibility_name = "Сбросить"
	$Panel/Cancel.accessibility_name = "Отменить"
	mode.value_changed.connect(_mode_changed)
	volume.value_changed.connect(_volume_changed)
	$Panel/Save.pressed.connect(_save)
	$Panel/Reset.pressed.connect(_reset)
	$Panel/Cancel.pressed.connect(_cancel)
	$Hum.finished.connect($Hum.play)
	$Hum.play()
	mode.grab_focus()
	modulate.a = 0.
	create_tween().tween_property(self,"modulate:a",1.,.32)

func _process(delta: float) -> void:
	sound_delay = maxf(0., sound_delay - delta)

func _hover(item: Control) -> void:
	if listening < 0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		item.grab_focus()

func _focused(index: int) -> void:
	panel.highlight(index)
	_tick()

func _tick() -> void:
	if sound_delay <= 0.:
		$Tick.play()
		sound_delay = .09

func _mode_changed(_value: float) -> void:
	panel.notify("")
	panel.glitch = .32
	$Click.play()

## Bus 0 is always Master.
static func _set_volume(value: float) -> void:
	AudioServer.set_bus_volume_linear(0, value / 100.)

func _volume_changed(value: float) -> void:
	_set_volume(value)
	panel.notify("")
	_tick()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if listening >= 0:
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				_capture(event)
		elif event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			_stop_listening()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()
	elif mode.has_focus() and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		mode.value = (int(mode.value) + 1) % PRESETS.size()
	elif event is InputEventKey and event.pressed and not event.echo:
		var index := keys.find(event.physical_keycode if event.physical_keycode else event.keycode)
		if index >= 0:
			panel.flash(index)

func _listen(index: int) -> void:
	listening = index
	panel.notify("Нажмите клавишу   ·   Esc — отмена")
	$Click.play()

func _stop_listening() -> void:
	listening = -1
	panel.notify("")

static func _valid_key(code: int) -> bool:
	return code > 0 and code not in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_TAB,KEY_META,KEY_ALT,KEY_UNKNOWN] and code not in RESERVED and not OS.get_keycode_string(code).is_empty()

func _capture(event: InputEventKey) -> void:
	var code := event.physical_keycode if event.physical_keycode else event.keycode
	if code == KEY_ESCAPE:
		_stop_listening()
		return
	if not _valid_key(code) or event.alt_pressed or event.meta_pressed:
		panel.notify("Эта клавиша недоступна   ·   Esc — отмена",true)
		return
	var other := keys.find(code)
	if other >= 0 and other != listening:
		panel.notify("Уже занято — «%s»   ·   Esc — отмена" % LABELS[other],true)
		return
	keys[listening] = code
	panel.flash(listening)
	_stop_listening()
	$Click.play()

## Every chapter reads these actions, so a new key works everywhere at once.
static func _apply_keys(codes: Array) -> void:
	for i in ACTIONS.size():
		var action: StringName = ACTIONS[i]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for old in InputMap.action_get_events(action):
			if old is InputEventKey:
				InputMap.action_erase_event(action,old)
		var event := InputEventKey.new()
		event.physical_keycode = codes[i]
		InputMap.action_add_event(action,event)

func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("audio","volume",int(volume.value))
	for i in ACTIONS.size():
		file.set_value("keys",ACTIONS[i],keys[i])
	if file.save(PATH) != OK:
		panel.notify("Не удалось сохранить настройки",true)
		return
	saved_volume = int(volume.value)
	saved_keys = keys.duplicate()
	_apply_keys(keys)
	var preset: int = PRESETS[int(mode.value)]
	if GraphicsSettings.preset != preset:
		GraphicsSettings.apply_preset(preset)
		GraphicsSettings.save()
	$Click.play()
	panel.notify("Настройки сохранены")

func _cancel() -> void:
	keys = saved_keys.duplicate()
	mode.value = PRESETS.find(GraphicsSettings.preset)
	volume.value = saved_volume
	$Click.play()
	if get_tree().current_scene == self:
		panel.notify("Изменения отменены")
	else:
		closed.emit()

func _reset() -> void:
	keys = DEFAULTS.duplicate()
	mode.value = PRESETS.find(GraphicsSettings.recommended)
	volume.value = 100
	$Click.play()
	panel.notify("Исходные значения восстановлены   ·   Сохраните изменения")

func _exit_tree() -> void:
	if volume.value != saved_volume:
		_set_volume(saved_volume)
	for player in [$Tick,$Click,$Hum]:
		player.stop()
		player.stream = null
