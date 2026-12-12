extends "res://chapters/marina/puzzles/puzzle.gd"
## Головоломка, вставленная в экран прибора. Сама сцена головоломки не меняется: она лежит
## экземпляром в Stage/Screen/View и думает, что экран прибора — это весь её экран.
##
## Stage — холст размером с рамку (frame_size, группа «Окно»). Чтобы подогнать экран под другую
## рамку, поменяй картинку у Stage/Frame и прямоугольник Stage/Screen прямо в редакторе.

const Puzzle := preload("res://chapters/marina/puzzles/puzzle.gd")

@export_range(0.0, 120.0) var screen_radius := 44.0   ## скругление экрана, пиксели рамки

@onready var _stage: Control = $Stage
@onready var _screen: SubViewportContainer = $Stage/Screen
@onready var _view: SubViewport = $Stage/Screen/View
@onready var _area := Rect2(_screen.position, _screen.size)


func _ready() -> void:
	var puzzle := _view.get_child(0) as Puzzle
	puzzle.completed.connect(func(_id: StringName): complete())
	puzzle.exited.connect(func(_id: StringName): exit())
	_screen.stretch = false
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


## Экран рисуется в настоящих пикселях монитора, иначе мелкий текст мылится.
func _fit() -> void:
	var canvas := Vector2(frame_size)
	var zoom := minf(size.x / canvas.x, size.y / canvas.y)
	if zoom <= 0.0:
		return
	_stage.size = canvas
	_stage.scale = Vector2.ONE * zoom
	_stage.position = (size - canvas * zoom) * 0.5
	var pixel := zoom * get_viewport().get_final_transform().get_scale().x
	_view.size_2d_override = Vector2i(_area.size)
	_view.size = Vector2i((_area.size * pixel).round())
	_screen.position = _area.position
	_screen.size = _view.size
	_screen.scale = _area.size / Vector2(_view.size)
	_screen.material.set_shader_parameter("box", Vector2(_view.size))
	_screen.material.set_shader_parameter("radius", screen_radius * pixel)
