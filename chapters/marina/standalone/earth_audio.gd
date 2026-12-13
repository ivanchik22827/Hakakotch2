extends "res://chapters/marina/scripts/sound_set.gd"
## Сеанс с Землёй. AIR, PAD, PULSE и MELODY — четыре дорожки одной песни: они звучат
## вместе с начала, mix_stage() открывает их по очереди.

enum { AIR, PAD, PULSE, MELODY, CHIME, STATIC, BREATH, KEY }
const SILENT := -60.0
var mix_tween: Tween
var _levels: Array[float] = []


func _sounds() -> Array:
	return [
		[preload("res://chapters/marina/sounds/contact_air.ogg"), -3.0],
		[preload("res://chapters/marina/sounds/contact_pad.ogg"), -5.0],
		[preload("res://chapters/marina/sounds/contact_pulse.ogg"), -5.0],
		[preload("res://chapters/marina/sounds/contact_melody.ogg"), -4.0],
		[preload("res://chapters/marina/sounds/solved.ogg"), -12.0],   # верный ответ
		[preload("res://chapters/marina/sounds/contact_static.ogg"), -6.0],   # помеха в конце
		[preload("res://chapters/marina/sounds/breath.wav"), -8.0],   # Марина сбилась
		[preload("res://chapters/marina/sounds/type_key.wav"), -10.0],   # последние слова по букве
	]


func _ready() -> void:
	super()
	for i in range(AIR, MELODY + 1):
		_levels.append(voices[i].volume_db)
		voices[i].volume_db = SILENT
		voices[i].play()


func mix_stage(stage: int) -> void:
	if mix_tween:
		mix_tween.kill()
	mix_tween = create_tween().set_parallel()
	for i in _levels.size():
		mix_tween.tween_property(voices[i], "volume_db", _levels[i] if i <= stage + 1 else SILENT, 0.8)


func silence() -> void:
	if mix_tween:
		mix_tween.kill()
	for voice in voices:
		voice.stop()
