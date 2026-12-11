extends Node

# Temporary synthesized placeholders; motifs contain no speech.
signal sound_cue(cue: StringName, subtitle: String)

const SOUNDS: Dictionary = {
	&"footstep": preload("res://chapters/vera/audio/footstep.wav"),
	&"knock": preload("res://chapters/vera/audio/knock.wav"),
	&"impact": preload("res://chapters/vera/audio/impact.wav"),
	&"gunshot": preload("res://chapters/vera/audio/gunshot.wav"),
	&"motif_a": preload("res://chapters/vera/audio/motif_a.wav"),
	&"motif_b": preload("res://chapters/vera/audio/motif_b.wav"),
	&"motif_c": preload("res://chapters/vera/audio/motif_c.wav"),
	&"room": preload("res://chapters/vera/audio/room.wav"),
	&"courtyard": preload("res://chapters/vera/audio/courtyard.wav"),
}
const SUBTITLES: Dictionary = {
	&"footstep": "[Шаги]", &"knock": "[Стук в дверь]",
	&"impact": "[Глухой удар]", &"gunshot": "[Выстрел]",
	&"motif_a": "[Знакомый звуковой мотив]", &"motif_b": "[Знакомый звуковой мотив]",
	&"motif_c": "[Знакомый звуковой мотив]",
}

@export var effects_volume_db: float = -6.0
@export var ambience_volume_db: float = -15.0
var _effects: Array[AudioStreamPlayer] = []
var _ambience: AudioStreamPlayer
var _next_effect: int = 0

func _ready() -> void:
	for i: int in range(6):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(player)
		_effects.append(player)
	_ambience = AudioStreamPlayer.new()
	add_child(_ambience)

func play_cue(cue: StringName) -> void:
	if not SOUNDS.has(cue) or cue == &"room" or cue == &"courtyard":
		push_warning("Unknown sound cue: %s" % cue)
		return
	var player: AudioStreamPlayer = _effects[_next_effect]
	_next_effect = (_next_effect + 1) % _effects.size()
	player.stream = SOUNDS[cue]
	player.volume_db = effects_volume_db
	player.play()
	sound_cue.emit(cue, SUBTITLES.get(cue, ""))

func set_ambience(cue: StringName) -> void:
	if cue == &"":
		_ambience.stop()
		return
	if cue != &"room" and cue != &"courtyard":
		push_warning("Unknown ambience: %s" % cue)
		return
	var stream: AudioStreamWAV = SOUNDS[cue].duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = -1
	_ambience.stream = stream
	_ambience.volume_db = ambience_volume_db
	_ambience.play()

func stop_all() -> void:
	_ambience.stop()
	for player: AudioStreamPlayer in _effects:
		player.stop()
