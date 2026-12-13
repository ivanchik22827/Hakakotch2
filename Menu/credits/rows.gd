extends Control
## Строки, которые собираются из букв и рассыпаются обратно.
## Общее для ленты титров (roll.gd) и исторических справок (history.gd).

const Text := preload("res://Menu/credits/credits_text.gd")
const MONO := preload("res://chapters/intro/fonts/JetBrainsMono-Medium.ttf")
const LIGHT := Color("fff3dc")
const IDLE := Color("aaa994")
const LINEN := Color("f5eace")
const RED := Color("f14939")
const NICK := Color("ff7a66")
const DIM := Color("a6a897")
const GLYPHS := "АЎІЖЗКЛМНПРСТШЯ×"
const INDENT := 51.0        ## отступ текста, как у кнопок меню
const WIDTH := 486.0        ## ширина текста: дальше аист

@export var heading_font: Font
@export var name_font: Font

var _rows: Array[Dictionary] = []


## Кладёт текст, при нужде переносит по словам. Возвращает y следующей строки.
func _row(text: String, y: float, font: Font, height: int, colour: Color) -> float:
	var line := ""
	for word in text.split(" "):
		var longer := word if line == "" else line + " " + word
		if line != "" and _length(longer, font, height) > WIDTH:
			_put(line, y, font, height, colour)
			y += height * 1.4
			line = word
		else:
			line = longer
	_put(line, y, font, height, colour)
	return y + height * 1.4


## Имена через запятую: переносятся целиком, никнейм (среднее слово) выделен цветом.
func _people(text: String, y: float, font: Font, height: int, colour: Color) -> float:
	var line := ""
	var nicks: Array[Vector2i] = []
	for person in text.split(", "):
		if line != "":
			line += ","
			if _length(line + " " + person, font, height) > WIDTH:
				_put(line, y, font, height, colour, nicks)
				y += height * 1.4
				line = ""
				nicks = []
			else:
				line += " "
		var words := person.split(" ")
		if words.size() == 3:
			var from := line.length() + words[0].length() + 1
			nicks.append(Vector2i(from, from + words[1].length()))
		line += person
	_put(line, y, font, height, colour, nicks)
	return y + height * 1.4


func _length(text: String, font: Font, height: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x


func _put(text: String, y: float, font: Font, height: int, colour: Color, nicks: Array[Vector2i] = []) -> void:
	var at := PackedFloat32Array()
	var ink := PackedColorArray()
	for i in text.length():
		at.append(_length(text.left(i), font, height))
		ink.append(colour)
	for nick in nicks:
		for i in range(nick.x, nick.y):
			ink[i] = NICK
	_rows.append({"text": text, "y": y, "font": font, "size": height, "at": at, "ink": ink})


## whole: 1 — строка собрана, 0 — рассыпалась совсем. over — цвет вместо своего.
func _draw_row(index: int, y: float, whole: float, over := Color.TRANSPARENT) -> void:
	if whole <= 0.0:
		return
	var row := _rows[index]
	var text: String = row.text
	var at := Vector2(INDENT, y + row.size * 0.36)
	if whole >= 1.0:
		var from := 0
		for i in range(1, text.length() + 1):
			if i == text.length() or row.ink[i] != row.ink[from]:
				draw_string(row.font, at + Vector2(row.at[from], 0.0), text.substr(from, i - from),
						HORIZONTAL_ALIGNMENT_LEFT, -1, row.size, over if over.a > 0.0 else row.ink[from])
				from = i
		return
	var tick := int(Time.get_ticks_msec() / 70.0)
	for i in text.length():
		if text[i] == " ":
			continue
		var colour: Color = over if over.a > 0.0 else row.ink[i]
		var seed_value := hash(Vector2i(i, index)) % 1000 / 1000.0
		var spot := at + Vector2(row.at[i], 0.0)
		if seed_value < whole:
			draw_char(row.font, spot, text[i], row.size, Color(colour, colour.a * minf(1.0, whole * 1.6)))
		elif hash(Vector3i(i, index, tick)) % 10 < 7:
			var glyph := GLYPHS[hash(Vector3i(tick, i, index)) % GLYPHS.length()]
			spot.y += (seed_value - 0.5) * 16.0 * (1.0 - whole)
			draw_char(MONO, spot, glyph, int(row.size * 0.8), Color(RED if seed_value > 0.6 else LINEN, whole * 0.9 * colour.a))


## Ромб слева — как у пунктов меню (Menu/choice.gd).
func _draw_mark(c: Vector2, lit: float, ink: Color) -> void:
	var a := 6.0 + lit * 2.0
	draw_polyline([c + Vector2.UP * a, c + Vector2.RIGHT * a, c + Vector2.DOWN * a, c + Vector2.LEFT * a, c + Vector2.UP * a], ink, 1.25, true)
	if lit > 0.01:
		draw_circle(c, 3.0, Color(ink, ink.a * lit), true, -1.0, true)
		for side: float in [-1.0, 1.0]:
			draw_line(c + Vector2(0, side * 10), c + Vector2(0, side * 15), Color(ink, ink.a * lit), 1.0)
