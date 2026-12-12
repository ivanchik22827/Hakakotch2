extends CanvasLayer
## Открывает и закрывает 2D-головоломки внутри окна (puzzle_window.gd). Одновременно открыта
## только одна. Про сюжет и прогресс ничего не знает: сообщает уровню, что
## открылось и чем закончилось. Управление персонажем, камеру и захват мыши
## после закрытия возвращает уровень (marina.gd).
##
## Сцены грузятся по пути в момент открытия, поэтому сломанная или удалённая
## головоломка не мешает запустить уровень и остальные головоломки.

signal opened(puzzle_id: StringName, puzzle: Control)
signal closed(puzzle_id: StringName, completed: bool)

@export var scene_paths: Dictionary[StringName, String] = {
	&"signal": "res://chapters/marina/framed/signal_framed.tscn",
	&"biology": "res://chapters/marina/framed/biology_framed.tscn",
	&"microbiology": "res://chapters/marina/framed/separator_framed.tscn",
	&"electricity": "res://chapters/marina/framed/electricity_framed.tscn",
	&"final": "res://chapters/marina/standalone/earth_contact.tscn",
}

var current: Control


func _ready() -> void:
	if OS.is_debug_build():
		add_child(preload("res://chapters/marina/scripts/puzzle_skip.gd").new(_skippable))


## Что можно засчитать клавишами отладки. Пока окно едет, нельзя — как и выйти по Esc.
func _skippable() -> Control:
	return current if is_processing_unhandled_key_input() else null


func is_open() -> bool:
	return current != null


## Возвращает false, если уже открыта другая головоломка или сцена не подходит.
## screen — куда её положить. После закрытия убирает её владелец screen: она уезжает вместе с окном.
func open(puzzle_id: StringName, screen: Node) -> bool:
	if is_open():
		return false
	var puzzle := _instantiate(puzzle_id)
	if puzzle == null:
		return false
	current = puzzle
	puzzle.connect("completed", _finish.bind(true), CONNECT_ONE_SHOT)
	puzzle.connect("exited", _finish.bind(false), CONNECT_ONE_SHOT)
	screen.add_child(puzzle)
	puzzle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	opened.emit(puzzle_id, puzzle)
	return true


func _instantiate(puzzle_id: StringName) -> Control:
	var path: String = scene_paths.get(puzzle_id, "")
	var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
	if scene == null:
		push_error("Головоломка «%s»: сцена не загрузилась (%s)" % [puzzle_id, path])
		return null
	var root := scene.instantiate()
	if not (root is Control and root.has_signal("completed") and root.has_signal("exited")):
		push_error("Головоломка «%s»: корень должен наследовать puzzles/puzzle.gd" % puzzle_id)
		root.free()
		return null
	if root.get("puzzle_id") != puzzle_id:
		push_error("Головоломка «%s»: в сцене указан другой puzzle_id (%s)" % [puzzle_id, root.get("puzzle_id")])
		root.free()
		return null
	return root


func _finish(puzzle_id: StringName, completed: bool) -> void:
	if current == null:
		return
	current = null
	closed.emit(puzzle_id, completed)


## Esc — выход из любой головоломки. Головоломка получает клавишу раньше
## и может забрать её себе (set_input_as_handled).
func _unhandled_key_input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		current.call("exit")
