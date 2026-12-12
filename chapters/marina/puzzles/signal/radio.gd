extends Node
## Локальные петли приёмника. Речь имитируют меняющиеся форманты гласных.

const RATE := 16000
var channels: Array[AudioStreamPlayer] = []
var click: AudioStreamPlayer


func _ready() -> void:
	var buffers: Array[PackedByteArray] = []
	for i in 5:
		var data := PackedByteArray()
		data.resize(2 * (1600 if i == 4 else RATE * 2))
		buffers.append(data)
	var vowels := [Vector2(500, 1400), Vector2(700, 1100), Vector2(300, 2200),
		Vector2(400, 900), Vector2(600, 1700), Vector2(300, 800)]
	var rng := RandomNumberGenerator.new()
	for n in RATE * 2:
		var t := float(n) / RATE
		var phase := TAU * t
		var noise := rng.randf_range(-1, 1)
		var pulse := float(fmod(t, 0.25) < 0.09 and t < 1.4)
		var voice: Vector2 = vowels[int(t * 5) % vowels.size()]
		var envelope := sin(phase * 2.5) ** 2 * minf(1, (2 - t) * 3)
		var vowel := sin(phase * voice.x) + 0.45 * sin(phase * voice.y)
		buffers[0].encode_s16(2*n, int(noise * 3300))
		buffers[1].encode_s16(2*n, int(sin(phase * 196) * 3400))
		buffers[2].encode_s16(2*n, int(envelope * (vowel + noise * 0.4) * (1 + sin(phase * 115)) * 1700))
		buffers[3].encode_s16(2*n, int(pulse * sin(phase * 840) * 2400))
		if n < 1600:
			buffers[4].encode_s16(2*n, int((noise + sin(phase * 980)) * exp(-55*t) * 11000))
	for i in 5:
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.data = buffers[i]
		var player := AudioStreamPlayer.new()
		player.stream = wav
		add_child(player)
		if i == 4:
			click = player
		else:
			wav.loop_end = RATE * 2
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			channels.append(player)
			player.volume_db = -60
			player.play()


func tune(quality: Vector3) -> void:
	var noise := 1.0 - (quality.x + quality.y + quality.z) / 3.0
	for i in 4:
		var level := noise if i == 0 else quality[i - 1]
		channels[i].volume_db = linear_to_db(maxf(0.001, level * 0.5))


func tick() -> void:
	click.volume_db = -12
	click.play()

func _exit_tree() -> void:
	for player in channels:
		player.stop()
	click.stop()
