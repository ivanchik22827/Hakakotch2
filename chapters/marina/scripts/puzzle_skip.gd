extends Node
## Только для отладочных сборок. Второе нажатие завершает показ сразу.
const Demo := preload("res://chapters/marina/scripts/puzzle_demo.gd")
var _target: Callable


func _init(target: Callable) -> void:
	name = "PuzzleSkip"
	_target = target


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
		var view := puzzle.get_node_or_null("Stage/Screen/View")
		var screen: Node = view.get_child(0) if view else puzzle
		if screen.has_node("PuzzleDemo") or not Demo.supports(screen):
			puzzle.call("complete")
		else:
			screen.add_child(Demo.new())


func _held(code: Key) -> bool:
	return Input.is_physical_key_pressed(code) or Input.is_key_pressed(code)
