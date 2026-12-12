extends "res://chapters/marina/puzzles/puzzle.gd"
## Финальный сеанс связи с Землёй: три смысловых этапа и QTE. Пока заглушка.
##
## Когда этап пройден — вызвать finish_stage(). Уровень слушает stage_completed
## и усиливает глитчи симуляции. После третьего этапа complete() вызывается сам.

## stage — номер пройденного этапа, 1..STAGES.size().
signal stage_completed(stage: int)

const STAGES := [
	"Передача научных результатов",
	"Красота космоса и неизведанное",
	"Обращение к будущим поколениям",
]

var stage := 0


func _ready() -> void:
	_show_stage()


func finish_stage() -> void:
	if stage >= STAGES.size():
		return
	stage += 1
	stage_completed.emit(stage)
	if stage == STAGES.size():
		complete()
	else:
		_show_stage()


func _show_stage() -> void:
	%StageLabel.text = "Этап %d из %d\n%s" % [stage + 1, STAGES.size(), STAGES[stage]]
