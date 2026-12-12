extends Node

enum { HUM, SWITCH, TRIP, VENT }
const RATE := 22050
var voices: Array[AudioStreamPlayer] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	for effect in 4:
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		var bytes := PackedByteArray()
		var count := RATE if effect != SWITCH else RATE / 4
		bytes.resize(count*2)
		var air := 0.0
		for n in count:
			var t := float(n)/RATE
			var phase := TAU*t
			var noise := rng.randf_range(-1,1)
			air = lerpf(air,noise,0.12)
			var sample := 0.0
			match effect:
				HUM:
					sample = 300*sin(phase*100) + 145*sin(phase*150)
				SWITCH:
					var contact := exp(-90*t) + 0.65*exp(-100*absf(t-0.042))
					sample = contact*(6200*noise + 4800*sin(phase*690)) + 6000*sin(phase*105)*exp(-23*t)
				TRIP:
					sample = exp(-6*t)*(9000*air + 4200*sin(phase*(235-103*t)))
					if t > 0.16 and t < 0.49:
						sample += 1700*sin(phase*360)*sin(PI*(t-0.16)/0.33)
				VENT:
					sample = 4400*air*(0.78+0.22*sin(phase*7)) + 650*sin(phase*75)
			bytes.encode_s16(n*2,int(sample))
		wav.data = bytes
		if effect in [HUM, VENT]:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = count
		var voice := AudioStreamPlayer.new()
		voice.stream = wav
		add_child(voice)
		voices.append(voice)
	voices[HUM].play()


func play(effect: int) -> void:
	var voice := voices[effect]
	if effect == VENT:
		voice.volume_db = -36
		voice.pitch_scale = 0.5
		var start := create_tween().set_parallel()
		start.tween_property(voice,"volume_db",-3.0,0.65)
		start.tween_property(voice,"pitch_scale",1.0,0.9)
	voice.play()


func reset() -> void:
	voices[VENT].stop()


func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
