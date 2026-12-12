extends Node

enum { AIR, PAD, PULSE, MELODY, CHIME, STATIC, BREATH, KEY }
const RATE := 12000
var tracks: Array[AudioStreamPlayer] = []
var mix_tween: Tween


static var _streams: Array[AudioStreamWAV] = []


# Синтезируем короткими блоками во время исследования станции.
# При прямом запуске головоломки готовим недостающие дорожки сразу.
static func prepare_audio(chapter: Node = null) -> void:
	var rng := RandomNumberGenerator.new()
	for layer in range(_streams.size(), 8):
		var count := RATE*8 if layer in [PAD,PULSE,MELODY] else RATE
		var bytes := PackedByteArray()
		bytes.resize(count*2)
		var filtered := 0.0
		for n in count:
			if chapter and n % 1536 == 0:
				await chapter.get_tree().process_frame
				if not is_instance_valid(chapter) or not chapter.is_inside_tree() or _streams.size() > layer:
					return
			var t := float(n)/RATE
			var phase := TAU*t
			var value := 0.0
			match layer:
				PAD:
					var f: float = [147,110,131,98][int(t/2)]
					value = (sin(phase*f)+0.6*sin(phase*f*1.5)+0.3*sin(phase*f*2))*sin(PI*fmod(t,2)/2)
				PULSE:
					var f: float = [294,440,330,440,262,392,294,392][int(t)]
					value = sin(phase*f)*sin(PI*fmod(t,1))*0.55
				MELODY:
					var f: float = [587,659,784,880,784,659,587,494][int(t)]
					value = sin(phase*f)*exp(-3*fmod(t,1))*0.62
				KEY:
					value = (sin(phase*740)+0.4*sin(phase*1110))*exp(-26*t)
				CHIME:
					value = (sin(phase*587)+sin(phase*880)*0.55)*exp(-5*t)
				_:
					filtered = lerpf(filtered,rng.randf_range(-1,1),0.23)
					if layer==AIR: value = filtered*0.52
					if layer==STATIC: value = filtered*3.1*exp(-5*t)
					if layer==BREATH: value = filtered*sin(PI*t)*1.1
			bytes.encode_s16(n*2,int(value*3400))
		var stream := AudioStreamWAV.new()
		stream.mix_rate = RATE
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.data = bytes
		if layer<=MELODY:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = count
		_streams.append(stream)


func _ready() -> void:
	prepare_audio()
	for layer in _streams.size():
		var player := AudioStreamPlayer.new()
		player.stream = _streams[layer]
		add_child(player)
		tracks.append(player)
		if layer<=MELODY:
			player.volume_db = -60
			player.play()


func mix_stage(stage: int) -> void:
	if mix_tween:
		mix_tween.kill()
	mix_tween = create_tween().set_parallel()
	for i in 4:
		var level := -6.0 if i<=stage+1 else -60.0
		mix_tween.tween_property(tracks[i],"volume_db",level,0.8)


func cue(index: int) -> void:
	tracks[index].play()


func silence() -> void:
	if mix_tween:
		mix_tween.kill()
	for player in tracks:
		player.stop()


func _exit_tree() -> void:
	silence()
