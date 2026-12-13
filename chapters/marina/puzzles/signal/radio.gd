extends "res://chapters/marina/scripts/sound_set.gd"
## Приёмник: эфирный шум и три канала — несущая, голос Земли, телеметрия.
## Чем точнее настройка, тем громче канал, чище голос и тише шум.

enum { NOISE, CARRIER, VOICE, DATA, KNOB, BUTTON, LOCK, WON }
const CHANNELS := 4
## Насколько ниже звучит канал, пока не пойман.
const DETUNE := [1.0, 0.93, 0.8, 0.9]


func _sounds() -> Array:
	return [
		[preload("res://chapters/marina/sounds/radio_noise.ogg"), -6.0],
		[preload("res://chapters/marina/sounds/radio_carrier.ogg"), -12.0],
		[preload("res://chapters/marina/sounds/radio_voice.ogg"), -4.0],
		[preload("res://chapters/marina/sounds/radio_data.ogg"), -12.0],
		[[preload("res://chapters/marina/sounds/knob_1.wav"), preload("res://chapters/marina/sounds/knob_2.wav"), preload("res://chapters/marina/sounds/knob_3.wav")], -12.0],
		[preload("res://chapters/marina/sounds/button.wav"), -8.0],
		[preload("res://chapters/marina/sounds/channel_lock.ogg"), -9.0],
		[preload("res://chapters/marina/sounds/solved.ogg"), -8.0],
	]

var _levels: Array[float] = []


func _ready() -> void:
	super()
	for i in CHANNELS:
		_levels.append(voices[i].volume_db)
		voices[i].volume_db = -60.0
		voices[i].play()


func tune(quality: Vector3) -> void:
	var noise := 1.0 - (quality.x + quality.y + quality.z) / 3.0
	for i in CHANNELS:
		var heard := pow(noise, 0.6) if i == NOISE else pow(maxf(0.0, quality[i - 1]), 2.5)
		voices[i].volume_db = _levels[i] + linear_to_db(maxf(0.001, heard))
		if i != NOISE:
			voices[i].pitch_scale = lerpf(DETUNE[i], 1.0, clampf(quality[i - 1], 0.0, 1.0))


func tick() -> void:
	play(BUTTON)
