extends "res://characters/interrogation/game/hud.gd"

signal spoken(text: String, duration: float)

func say(speaker: String, text: String, dur: float) -> void:
	spoken.emit(text, dur)
	await super.say(speaker, text, dur)
