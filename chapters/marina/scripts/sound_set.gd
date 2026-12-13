extends Node
## Звуки одной головоломки: по проигрывателю на каждый.
## Наследник перечисляет их в _sounds() в том же порядке, что и в своём enum:
## [файл или список вариантов, громкость в дБ]. Варианты чередуются случайно, высота чуть гуляет.

var voices: Array[AudioStreamPlayer] = []


func _sounds() -> Array:
	return []


func _ready() -> void:
	for row: Array in _sounds():
		var voice := AudioStreamPlayer.new()
		voice.stream = row[0] if row[0] is AudioStream else _any_of(row[0])
		voice.volume_db = row[1]
		voice.max_polyphony = 4    # частые щелчки не обрывают друг друга
		add_child(voice)
		voices.append(voice)


static func _any_of(takes: Array) -> AudioStreamRandomizer:
	var stream := AudioStreamRandomizer.new()
	stream.random_pitch = 1.05
	for take: AudioStream in takes:
		stream.add_stream(-1, take)
	return stream


func play(kind: int) -> void:
	voices[kind].play()


func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
