extends "res://chapters/marina/scripts/sound_set.gd"
## Сепаратор.

enum { FLOW, VALVE, HIT, ERROR, TICK, BREAK, BUTTON, WAVE, WON, LOST }


func _sounds() -> Array:
	return [
		[preload("res://chapters/marina/sounds/flow.ogg"), -14.0],   # раствор бежит по трубкам
		[[preload("res://chapters/marina/sounds/valve_1.wav"), preload("res://chapters/marina/sounds/valve_2.wav"), preload("res://chapters/marina/sounds/valve_3.wav")], -8.0],   # колено повернулось
		[preload("res://chapters/marina/sounds/sample_ok.ogg"), -7.0],
		[preload("res://chapters/marina/sounds/sample_error.ogg"), -7.0],
		[preload("res://chapters/marina/sounds/countdown.wav"), -8.0],   # последние секунды
		[preload("res://chapters/marina/sounds/shatter.ogg"), -4.0],   # примесь разбита
		[preload("res://chapters/marina/sounds/button.wav"), -7.0],
		[preload("res://chapters/marina/sounds/new_wave.ogg"), -8.0],   # следующая серия
		[preload("res://chapters/marina/sounds/solved.ogg"), -7.0],
		[preload("res://chapters/marina/sounds/failed.ogg"), -6.0],
	]


func flow(active: bool) -> void:
	if active != voices[FLOW].playing:
		voices[FLOW].playing = active
