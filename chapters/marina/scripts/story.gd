extends Node
## Ведёт игрока словами: говорит нужную реплику вовремя, не повторяется, а если
## игрок надолго застрял — подсказывает, куда дальше. Что когда сказать, решает marina.gd,
## сами слова — в lines_ru.gd, показывает их панель scripts/dialogue.gd.

const Lines := preload("res://chapters/marina/lines_ru.gd")

## Через сколько секунд тишины прозвучит подсказка: первая и следующие.
const REMIND_AFTER := [40.0, 60.0]

var listening := false     ## игрок управляет Мариной, значит подсказка уместна
var begun := false         ## первая реплика главы уже прозвучала, до неё все молчат
var here := &""            ## задание, которое ждёт в этом же отсеке
var goal := &"":           ## ключ в Lines.HINTS
	set(value):
		if goal != value:
			goal = value
			_given = 0
			_silence = 0.0

var _dialogue: Control
var _told: Array = []
var _given := 0
var _silence := 0.0


func _init(dialogue: Control) -> void:
	name = "Story"
	_dialogue = dialogue


## Сказать сейчас же, даже поверх другого разговора.
func say(lines: Array) -> void:
	_dialogue.play(lines)


## Сказать один раз за главу, после текущего разговора.
func say_once(lines: Array) -> void:
	if begun and lines not in _told:
		_told.append(lines)
		_dialogue.enqueue(lines)


func hint() -> void:
	var hints: Array = Lines.HINTS.get(here if here else goal, [])
	if hints.is_empty():
		return
	say(hints[-1] if here else hints[mini(_given, hints.size() - 1)])
	_given += 1


func _process(delta: float) -> void:
	if not listening or _dialogue.active:
		_silence = 0.0
		return
	_silence += delta
	if _silence > REMIND_AFTER[mini(_given, REMIND_AFTER.size() - 1)]:
		hint()
