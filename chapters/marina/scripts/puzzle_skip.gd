extends CanvasLayer
## Отладка: Tab+Shift в любом порядке засчитывает открытую головоломку, как будто её решили.
## Работает в редакторе и отладочных сборках; в релизной этот узел не создаётся.
## В игре его добавляет puzzle_host.gd, при запуске головоломки по F6 — puzzles/puzzle.gd.

const HINT := "Отладка: Tab+Shift — пройти"

## Возвращает головоломку, которую сейчас можно засчитать, или null.
var _target: Callable
var _hint := Label.new()


func _init(target: Callable) -> void:
	name = "PuzzleSkip"
	layer = 100
	_target = target
	_hint.text = HINT
	_hint.add_theme_font_size_override("font_size", 14)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.65)
	back.set_content_margin_all(6)
	_hint.add_theme_stylebox_override("normal", back)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 10)
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_hint)


func _process(_delta: float) -> void:
	_hint.visible = _target.call() != null


## Именно _input: иначе Shift+Tab раньше заберёт переход фокуса по кнопкам.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var tab := key.physical_keycode == KEY_TAB or key.keycode in [KEY_TAB, KEY_BACKTAB]
	var shift := key.physical_keycode == KEY_SHIFT or key.keycode == KEY_SHIFT
	if not (tab and (key.shift_pressed or _held(KEY_SHIFT)) or shift and _held(KEY_TAB)):
		return
	var puzzle: Node = _target.call()
	if puzzle != null:
		get_viewport().set_input_as_handled()
		puzzle.call("complete")


func _held(code: Key) -> bool:
	return Input.is_physical_key_pressed(code) or Input.is_key_pressed(code)
