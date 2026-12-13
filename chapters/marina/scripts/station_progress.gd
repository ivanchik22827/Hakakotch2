extends Node
## Сюжетный прогресс уровня: какие задания выполнены и какие доступны.
## Не знает ни о головоломках, ни о 3D-сцене, поэтому проверяется отдельно.
##
##   связь → две лаборатории в любом порядке → финальный сеанс
##                └ после первой — авария → электрощит ┘

enum State { LOCKED, AVAILABLE, DONE }

signal changed
signal emergency_started
signal emergency_resolved

const SIGNAL := &"signal"
const BIOLOGY := &"biology"
const MICROBIOLOGY := &"microbiology"
const ELECTRICITY := &"electricity"
const FINAL := &"final"
const SCIENCE: Array[StringName] = [BIOLOGY, MICROBIOLOGY]

## Станция обесточена прямо сейчас.
var emergency := false
var _done: Array[StringName] = []


func is_done(task: StringName) -> bool:
	return task in _done


func done() -> Array[StringName]:
	return _done.duplicate()


## Продолжение игры: задания уже выполнены, сигналы об этом не нужны.
func restore(tasks: Array) -> void:
	_done.assign(tasks)
	emergency = SCIENCE.any(is_done) and not is_done(ELECTRICITY)


func science_done() -> bool:
	return SCIENCE.all(is_done)


func state_of(task: StringName) -> State:
	if is_done(task):
		return State.DONE
	var open := false
	match task:
		SIGNAL:
			open = true
		BIOLOGY, MICROBIOLOGY:
			open = is_done(SIGNAL) and not emergency
		ELECTRICITY:
			open = emergency
		FINAL:
			open = science_done() and is_done(ELECTRICITY)
	return State.AVAILABLE if open else State.LOCKED


## Засчитать задание. Недоступное или уже выполненное не засчитывается.
func complete(task: StringName) -> bool:
	if state_of(task) != State.AVAILABLE:
		return false
	_done.append(task)
	if task in SCIENCE and not is_done(ELECTRICITY):
		# Вторая лаборатория во время аварии закрыта, поэтому сбой случается один раз.
		emergency = true
		emergency_started.emit()
	elif task == ELECTRICITY:
		emergency = false
		emergency_resolved.emit()
	changed.emit()
	return true
