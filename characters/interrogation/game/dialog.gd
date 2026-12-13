extends "res://characters/interrogation/game/hud.gd"

signal spoken(text: String, duration: float)
signal line_over

func say(speaker: String, text: String, dur: float) -> void:
	dur = Game.read_time(text, dur)
	spoken.emit(text, dur)
	await super.say(speaker, text, dur)
	line_over.emit()
