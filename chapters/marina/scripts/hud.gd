extends CanvasLayer
## HUD главы: цель, состояние станции, метки целей, подсказка у терминала, реплики,
## сообщения и затемнение. Устроен как в прошлых главах, но в холодной космической гамме.
## Вид — hud.tscn и hud_theme.tres, тексты — lines_ru.gd.
##
## Ничего не решает сам: что показать, говорит marina.gd.

const Lines := preload("res://chapters/marina/lines_ru.gd")

const CALM := Color(0.5, 0.82, 1.0)
const ALARM := Color(1.0, 0.5, 0.34)
const GOOD := Color(0.55, 0.9, 0.66)
const PROMPT_COLORS := {
	available = Color(0.87, 0.95, 1.0),
	blocked = Color(0.98, 0.74, 0.5),
	done = GOOD,
}
@onready var dialogue: Control = %Dialogue
@onready var waypoints: Control = %Waypoints
@onready var _prompt: Label = %Prompt
@onready var _controls: Label = %Controls
@onready var _notice: Control = %Notice
@onready var _notice_text: Label = %NoticeText
@onready var _fade: ColorRect = %Fade

var _accent := CALM
var _notice_tween: Tween


func _ready() -> void:
	_prompt.hide()
	_notice.modulate.a = 0.0
	_controls.modulate.a = 0.0


## Цель, подсказки и реплики не нужны поверх головоломки и финала.
func set_exploring(on: bool) -> void:
	%Explore.visible = on
	if not on:
		dialogue.stop()


# ==================================================================== цель
func set_objective(goal: String, text: String) -> void:
	%Objective.visible = text != ""
	%Goal.text = goal
	%Task.text = text


# ======================================================== состояние станции
func set_station(link: bool, power: bool) -> void:
	_accent = CALM if power else ALARM
	%Status.text = Lines.STATUS % [Lines.LINK[int(link)], Lines.POWER[int(power)]]
	%Status.add_theme_color_override("font_color", GOOD if link and power else ALARM)
	%Goal.add_theme_color_override("font_color", _accent)


# =============================================================== подсказки
## Клавиша показана только там, где её можно нажать: во время разговора E листает реплики.
func show_prompt(text: String, style: StringName) -> void:
	_prompt.text = ("[%s] " % Game.key_label(&"ona_interact") if style == &"available" and not dialogue.active else "") + text
	_prompt.add_theme_color_override("font_color", PROMPT_COLORS[style])
	_center(_prompt)
	_prompt.show()


func clear_prompt() -> void:
	_prompt.hide()


func prompt_text() -> String:
	return _prompt.text if _prompt.visible else ""


## Управление строкой вверху экрана, потом само гаснет.
func show_controls(text: String, seconds := 10.0) -> void:
	_controls.text = Game.with_keys(text)
	_flash(_controls, seconds)


# =============================================================== сообщения
## Короткое сообщение станции вверху экрана.
func notice(text: String, seconds := 3.5) -> void:
	_notice_text.text = text
	_notice_text.add_theme_color_override("font_color", _accent)
	_center(_notice)
	if _notice_tween:
		_notice_tween.kill()
	_notice_tween = _flash(_notice, seconds)


func show_location(title: String, note: String) -> void:
	var body := FontVariation.new()
	body.base_font = preload("res://chapters/intro/fonts/Jura-Variable.ttf")
	body.variation_opentype = {&"wght": 500}
	var tag := FontVariation.new()
	tag.base_font = body.base_font
	tag.variation_opentype = {&"wght": 600}
	tag.spacing_glyph = 1
	preload("res://chapters/transitions/location_caption.gd").display(
		%Explore, title, note, body, tag, %Explore.theme)


## Плашка по размеру текста: после reset_size() она остаётся у левого края прежней.
func _center(node: Control) -> void:
	node.reset_size()
	node.position.x = (node.get_parent_area_size().x - node.size.x) * 0.5


func _flash(node: Control, seconds: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", 1.0, 0.4)
	tween.tween_interval(seconds)
	tween.tween_property(node, "modulate:a", 0.0, 0.7)
	return tween


func fade_to(alpha: float, seconds: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, seconds)
	return tween
