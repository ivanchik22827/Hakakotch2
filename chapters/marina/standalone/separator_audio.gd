extends Node

enum { FLOW, VALVE, HIT, ERROR, TICK, BREAK }
const RATE := 22050
var players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	for kind in 6:
		var count := RATE if kind == FLOW else int(RATE * 0.45)
		var data := PackedByteArray()
		data.resize(count * 2)
		var noise := 0.0
		for n in count:
			var t := float(n) / RATE
			var phase := TAU * t
			noise = lerpf(noise, rng.randf_range(-1, 1), 0.12)
			var value := 0.0
			match kind:
				FLOW: value = (noise * 1250 + sin(phase*95)*110) * (0.8 + 0.2*sin(phase*2))
				VALVE: value = (noise*9000 + sin(phase*235)*2800) * exp(-42*t)
				HIT: value = (sin(phase*660) + 0.55*sin(phase*990)) * 2800 * exp(-10*t)
				ERROR: value = (sin(phase*132)*5200 + sin(phase*198)*2800 + noise*1100)*exp(-9*t)
				BREAK: value = (noise*11000 + 3200*sin(phase*1540)) * exp(-20*t)
				TICK: value = 2500 * sin(phase*880) * exp(-45*t)
			data.encode_s16(n*2, int(value))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.data = data
		if kind == FLOW:
			wav.loop_end = count
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var player := AudioStreamPlayer.new()
		player.stream = wav
		add_child(player)
		players.append(player)


func flow(active: bool) -> void:
	if active != players[FLOW].playing:
		players[FLOW].playing = active


func play(kind: int) -> void:
	players[kind].play()


func _exit_tree() -> void:
	for player in players:
		player.stop()
