extends Control
## Общий контракт 2D-головоломок главы Марины.
##
## Корень каждой головоломки — Control со скриптом, который наследует этот файл.
## Наружу головоломка сообщает только две вещи: completed или exited. Про
## 3D-уровень, менеджер и другие головоломки она ничего не знает.
##
##   complete() — решено: прогресс засчитывается, окно закрывается;
##   exit()     — закрыть без результата, прогресс не засчитывается.
##
## Оба метода срабатывают один раз за открытие: после первого вызова второй
## ничего не делает. Закрывает окно и возвращает управление puzzle_host.gd.

signal completed(puzzle_id: StringName)
signal exited(puzzle_id: StringName)

## Уникальный id. Должен совпадать с ключом в puzzle_host.gd.
@export var puzzle_id: StringName

## Как сцена стоит в окне станции (scripts/puzzle_window.gd). На запуск по F6 не влияет.
@export_group("Окно")
@export var frame_size := Vector2i(1152, 648)          ## размер «экрана», на который рассчитана сцена
@export_range(0.0, 0.25) var frame_margin := 0.004     ## поле глитча вокруг, доля высоты экрана
@export_range(0.0, 120.0) var frame_feather := 15.0    ## насколько край тает в символах, пиксели сцены
@export_range(0.0, 120.0) var frame_creep := 0.0       ## насколько полупрозрачный глитч заползает на рамку прибора

var _closed := false


func _notification(what: int) -> void:
	# Запуск по F6: в игре Tab+Shift слушает puzzle_host.gd.
	if what == NOTIFICATION_READY and OS.is_debug_build() and get_tree().current_scene == self:
		add_child(preload("res://chapters/marina/scripts/puzzle_skip.gd").new(func() -> Control: return self))


func complete() -> void:
	_close_with(completed, "completed")


func exit() -> void:
	_close_with(exited, "exited")


func _close_with(result: Signal, result_name: String) -> void:
	if _closed:
		return
	_closed = true
	result.emit(puzzle_id)
	# Сцена запущена сама по себе (F6): закрывать её некому.
	if is_inside_tree() and get_tree().current_scene == self:
		print("[%s] %s" % [puzzle_id, result_name])
		get_tree().quit()
