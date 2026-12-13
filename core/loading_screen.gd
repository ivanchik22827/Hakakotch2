extends CanvasLayer
## Чёрный экран с полосой загрузки поверх всей игры. Показывает и убирает его game.gd.

const FADE := 0.35
const LINEN := Color("f6ead0")
const RED := Color("f34936")
const BAR := Vector2(280, 2)

var title := "ЗАГРУЗКА":
	set(text):
		title = text
		_label.text = text
var _label := Label.new()
var _back := ColorRect.new()
var _fill := ColorRect.new()
var _tween: Tween


func _init() -> void:
	name = "LoadingScreen"
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_back.color = Color("0b0c0b")
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_back)

	var face := FontVariation.new()
	face.base_font = preload("res://chapters/intro/fonts/Jura-Variable.ttf")
	face.variation_opentype = {&"wght": 600}
	face.spacing_glyph = 4
	_label.text = title
	_label.add_theme_font_override("font", face)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(LINEN, 0.8))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.offset_top = -34
	_label.offset_bottom = -10
	_back.add_child(_label)

	var rail := ColorRect.new()
	rail.color = Color(LINEN, 0.18)
	rail.set_anchors_preset(Control.PRESET_CENTER)
	rail.offset_left = -BAR.x * 0.5
	rail.offset_right = BAR.x * 0.5
	rail.offset_bottom = BAR.y
	_back.add_child(rail)
	_fill.color = RED
	_fill.size = Vector2(0, BAR.y)
	rail.add_child(_fill)


func set_progress(amount: float) -> void:
	_fill.size.x = BAR.x * clampf(amount, 0.0, 1.0)


func cover() -> void:
	set_progress(0.0)
	if not visible:
		_back.modulate.a = 0.0
	show()
	_fade_to(1.0)
	await _tween.finished


func reveal() -> void:
	_fade_to(0.0)
	_tween.tween_callback(hide)


func _fade_to(alpha: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_back, "modulate:a", alpha, FADE)
