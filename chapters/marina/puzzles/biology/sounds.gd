extends "res://chapters/marina/scripts/sound_set.gd"
## Чашка с культурой.

enum { HUM, POP, GLASS, RUSTLE, BUTTON, WON, LOST }


func _sounds() -> Array:
	return [
		[preload("res://chapters/marina/sounds/freezer.ogg"), -17.0],   # термостат
		[[preload("res://chapters/marina/sounds/droplet_1.wav"), preload("res://chapters/marina/sounds/droplet_2.wav"), preload("res://chapters/marina/sounds/droplet_3.wav")], -5.0],   # капля культуры
		[preload("res://chapters/marina/sounds/freeze.ogg"), -5.0],   # ампула с холодом
		[[preload("res://chapters/marina/sounds/mold_1.ogg"), preload("res://chapters/marina/sounds/mold_2.ogg")], -4.0],   # плесень разрослась
		[preload("res://chapters/marina/sounds/button.wav"), -7.0],
		[preload("res://chapters/marina/sounds/solved.ogg"), -7.0],
		[preload("res://chapters/marina/sounds/failed.ogg"), -6.0],
	]


func _ready() -> void:
	super()
	voices[HUM].play()
