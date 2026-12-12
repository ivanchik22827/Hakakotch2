extends Node

enum { HUM, POP, GLASS, RUSTLE }
const RATE := 22050
var voices: Array[AudioStreamPlayer] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	var noise := 0.0
	for kind in 4:
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		var bytes := PackedByteArray()
		var count := RATE if kind == HUM else int(RATE * 0.4)
		bytes.resize(count * 2)
		for n in count:
			var t := float(n) / RATE
			var phase := TAU * t
			var value := 0.0
			match kind:
				HUM:
					value = 210 * sin(phase * 82) + 110 * sin(phase * 164)
				POP:
					value = 6000 * sin(phase * (240 + 1550 * t)) * exp(-26*t)
				GLASS:
					value = 2800 * (sin(phase * 975) + 0.5 * sin(phase * 1680)) * exp(-12*t)
				RUSTLE:
					noise = lerpf(noise, rng.randf_range(-1, 1), 0.17)
					value = 3200 * noise * sin(PI * n / count)
			bytes.encode_s16(n * 2, int(value))
		wav.data = bytes
		var player := AudioStreamPlayer.new()
		player.stream = wav
		add_child(player)
		voices.append(player)
		if kind == HUM:
			wav.loop_end = count
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			player.play()


func play(kind: int) -> void:
	voices[kind].play()


func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
