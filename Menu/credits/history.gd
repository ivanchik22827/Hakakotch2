extends "res://Menu/credits/rows.gd"
## Исторические справки перед титрами: по карточке на каждую героиню, тексты — Text.WOMEN.
## Время идёт через advance(), её вызывает credits.gd.

signal turned               ## открылась новая карточка

const KICKER := "ИСТОРИЧЕСКАЯ СПРАВКА · %d ИЗ %d"
const NAME_Y := 156.0       ## середина имени: сюда привязана нить
const GATHER := 0.6         ## за сколько собирается строка, с
const STAGGER := 0.07       ## и насколько она отстаёт от предыдущей
const SCATTER := 0.45       ## за сколько карточка рассыпается

var card := -1
var _age := 0.0
var _hold := 0.0            ## сколько карточка стоит вместе со сборкой
var _leaving := false
var _skipped := false


func open(index: int) -> void:
	card = index
	_age = 0.0
	_leaving = false
	_rows.clear()
	var woman: Array = Text.WOMEN[card]
	_row(KICKER % [card + 1, Text.WOMEN.size()], NAME_Y - 44.0, MONO, 12, DIM)
	_row(woman[0], NAME_Y, heading_font, 25, LIGHT)
	_row(woman[1], NAME_Y + 46.0, MONO, 13, DIM)
	var y := NAME_Y + 94.0
	for paragraph: String in woman.slice(2):
		y = _row(paragraph, y, name_font, 18, LINEN) + 13.0
	_hold = Game.read_time(" ".join(woman))
	turned.emit()


## false — карточки кончились.
func advance(delta: float) -> bool:
	_age += delta
	if _leaving:
		if _age >= SCATTER:
			if _skipped or card + 1 >= Text.WOMEN.size():
				return false
			open(card + 1)
	elif _age >= _hold:
		_leave()
	queue_redraw()
	return true


## Первое нажатие показывает текст целиком, следующее листает.
func next() -> void:
	if _leaving:
		return
	var gathered := GATHER + STAGGER * _rows.size()
	if _age < gathered:
		_age = gathered
	else:
		_leave()


## Esc: карточка рассыпается, остальные не показываем.
func skip() -> void:
	_skipped = true
	if not _leaving:
		_leave()


func _leave() -> void:
	_leaving = true
	_age = 0.0


func _draw() -> void:
	if card < 0:
		return
	var shown := 1.0
	for i in _rows.size():
		var whole := 1.0 - _age / SCATTER if _leaving else clampf((_age - STAGGER * i) / GATHER, 0.0, 1.0)
		if i == 1:
			shown = whole
		_draw_row(i, _rows[i].y, whole)
	_draw_mark(Vector2(26.0, NAME_Y), shown, Color(LIGHT, shown))
	# Сколько карточке осталось.
	var left := Vector2(INDENT, NAME_Y + 66.0)
	var part := 1.0 if _leaving else _age / _hold
	draw_line(left, left + Vector2(WIDTH, 0.0), Color(LINEN, 0.16 * shown), 1.0)
	draw_line(left, left + Vector2(WIDTH * part, 0.0), Color(RED, 0.8 * shown), 1.0)
