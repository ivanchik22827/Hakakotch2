extends "res://Menu/credits/rows.gd"
## Лента титров. Заголовки выглядят как пункты главного меню, у верхнего и нижнего
## края строки рассыпаются в буквы. Прокруткой, началом и концом управляет credits.gd.

## Между TOP и BOTTOM текст собран, дальше за FADE пикселей рассыпается. Верх — под лентой рушника.
const TOP := 118.0
const BOTTOM := 520.0
const FADE := 58.0
const TITLE := Vector2(106.0, 170.0)   ## верх и высота слова «ОНА» в начале
const CLOSING_Y := 432.0    ## подпись под «ОНА» на последнем экране

var scroll := 0.0: set = _set_scroll
var finish := 0.0           ## scroll, на котором лента вся ушла вверх
var active := -1            ## номер заголовка, к которому привязана нить
var bright := true          ## нить дошла до заголовка: он горит
var age := 0.0              ## сколько лента на экране: в начале строки собираются по очереди
var finale := 0.0           ## 0…1, последний экран
var headings: Array[Dictionary] = []
var _lit: Array[float] = []
var _tail := 0.0            ## последняя строка ленты
var _closing := 0           ## номер подписи, она не едет с лентой


func _ready() -> void:
	var y := _row(Text.OPENING, TITLE.x + TITLE.y + 34.0, name_font, 19, LINEN)
	y += 66.0
	for section: Array in Text.SECTIONS:
		if section[0] == "":
			y -= 46.0       # продолжение прошлого раздела
		else:
			_heading(section[0], y)
			y += 46.0
		for line: Variant in section.slice(1):
			if line is String:
				y = _people(line, y, name_font, 19, LINEN)
				continue
			if line[0] != "":
				y = _row(line[0], y, name_font, 19, LINEN) - 2.0
			y = _row(line[1], y, MONO, 12, DIM) + 7.0
		y += 46.0
	_tail = _rows[-1].y
	finish = _tail - (TOP - FADE)
	_closing = _rows.size()
	_row(Text.CLOSING, CLOSING_Y, name_font, 19, LINEN)


func _heading(text: String, y: float) -> void:
	headings.append({"y": y, "row": _rows.size()})
	_lit.append(0.0)
	_row(text, y, heading_font, 20, IDLE)


func _set_scroll(value: float) -> void:
	scroll = value
	# Нить держит заголовок, который ближе к середине экрана.
	var nearest := INF
	for i in headings.size():
		var away := absf(heading_y(i) - 300.0)
		if away < nearest:
			nearest = away
			active = i
	queue_redraw()


func heading_y(index: int) -> float:
	return headings[index].y - scroll


func tail_y() -> float:
	return _tail - scroll


## 1 — строка собрана, 0 — рассыпалась совсем.
static func solid(y: float) -> float:
	return minf(smoothstep(TOP - FADE, TOP, y), smoothstep(BOTTOM + FADE, BOTTOM, y))


func _shown(index: int, y: float) -> float:
	return minf(solid(y), clampf((age - 0.07 * mini(index, 12)) / 0.6, 0.0, 1.0))


func _process(delta: float) -> void:
	for i in _lit.size():
		_lit[i] = move_toward(_lit[i], 1.0 if i == active and bright else 0.0, delta / 0.2)
	queue_redraw()


func _draw() -> void:
	for i in _closing:
		var y: float = _rows[i].y - scroll
		_draw_row(i, y, _shown(i, y))
	for i in headings.size():
		var y := heading_y(i)
		var whole := _shown(headings[i].row, y)
		if whole <= 0.0:
			continue
		if _lit[i] > 0.0:
			_draw_row(headings[i].row, y, whole, Color(LIGHT, _lit[i]))
		_draw_mark(Vector2(26.0, y), _lit[i], Color(IDLE.lerp(LIGHT, _lit[i]), whole))
	# Подпись собирается последней, когда слово уже читается.
	for i in range(_closing, _rows.size()):
		_draw_row(i, _rows[i].y, clampf(finale * 2.5 - 1.5, 0.0, 1.0))
