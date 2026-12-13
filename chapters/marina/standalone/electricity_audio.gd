extends "res://chapters/marina/scripts/sound_set.gd"
## Электрощит.

enum { HUM, SWITCH, TRIP, VENT, RESET, PASSED, WON }


func _sounds() -> Array:
	return [
		[preload("res://chapters/marina/sounds/power_core.ogg"), -15.0],   # щит гудит
		[[preload("res://chapters/marina/sounds/switch_1.wav"), preload("res://chapters/marina/sounds/switch_2.wav"), preload("res://chapters/marina/sounds/switch_3.wav")], -8.0],   # тумблер
		[preload("res://chapters/marina/sounds/breaker_trip.ogg"), -7.0],   # автомат выбило
		[preload("res://chapters/marina/sounds/fans_start.ogg"), -7.0],   # вентиляторы раскручиваются
		[preload("res://chapters/marina/sounds/reset_crank.wav"), -9.0],   # ручка «Сброс»
		[preload("res://chapters/marina/sounds/channel_lock.ogg"), -8.0],   # первый щит собран
		[preload("res://chapters/marina/sounds/solved.ogg"), -9.0],
	]


func _ready() -> void:
	super()
	voices[HUM].play()


func reset() -> void:
	voices[VENT].stop()
