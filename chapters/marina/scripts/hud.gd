extends CanvasLayer
## Временный HUD блокинга: цель, подсказка у терминала, название модуля,
## уведомления, затемнение и финальная карточка.

const COLORS := {
	available = Color(0.62, 0.9, 1.0),
	blocked = Color(0.84, 0.87, 0.9),
	done = Color(0.56, 0.86, 0.62),
}

@onready var _objective: Label = %Objective
@onready var _prompt: Control = %Prompt
@onready var _prompt_key: Label = %PromptKey
@onready var _prompt_text: Label = %PromptText
@onready var _place: Label = %Place
@onready var _notice: Control = %Notice
@onready var _notice_text: Label = %NoticeText
@onready var _fade: ColorRect = %Fade
@onready var _end: Control = %End

var _notice_tween: Tween
var _place_tween: Tween


func _ready() -> void:
	_prompt.hide()
	_end.hide()
	_notice.modulate.a = 0.0
	_place.modulate.a = 0.0


## Цель, подсказка и уведомления не нужны поверх головоломки и финала.
func set_exploring(on: bool) -> void:
	%Explore.visible = on
	if not on:
		if _notice_tween:
			_notice_tween.kill()
		_notice.modulate.a = 0.0


func set_objective(text: String) -> void:
	_objective.text = text


## Клавиша E показана только там, где её можно нажать.
func show_prompt(text: String, style: StringName, at: Vector2) -> void:
	_prompt_text.text = text
	_prompt_text.modulate = COLORS[style]
	_prompt_key.modulate = COLORS[style]
	_prompt_key.visible = style == &"available"
	_prompt.reset_size()
	var area := get_viewport().get_visible_rect().size - _prompt.size
	_prompt.position = (at - _prompt.size * 0.5).clamp(Vector2.ZERO, area)
	_prompt.show()


func clear_prompt() -> void:
	_prompt.hide()


func prompt_text() -> String:
	return _prompt_text.text if _prompt.visible else ""


func notice(text: String, seconds := 5.0) -> void:
	_notice_text.text = text
	_notice_tween = _flash(_notice, _notice_tween, seconds)


func show_place(text: String) -> void:
	_place.text = text
	_place_tween = _flash(_place, _place_tween, 2.2)


func _flash(node: Control, old: Tween, seconds: float) -> Tween:
	if old:
		old.kill()
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", 1.0, 0.3)
	tween.tween_interval(seconds)
	tween.tween_property(node, "modulate:a", 0.0, 0.6)
	return tween


func fade_to(alpha: float, seconds: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, seconds)
	return tween


func show_end(title: String, note: String) -> void:
	%Explore.hide()
	_end.get_node("Title").text = title
	_end.get_node("Note").text = note
	_end.show()
