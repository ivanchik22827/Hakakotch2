extends "res://characters/interrogation/game/stage.gd"

const Clips = preload("res://chapters/vera/sounds/interrogation/clips.gd").BANK
const Library = preload("res://chapters/vera/scripts/sound_library.gd").SOUNDS
const REACTIONS := {
	"Посмотрите": 1, "Вы очнулись": 3, "Анна Сергеевна": 8,
	"Машину": 0, "Мне нужны": 2, "Sie ist": 6, "Noch nicht": 7,
	"Genug": 5, "Вы ничего": 9, "Знаете": 10, "Ваши люди": 12, "Что? Говорите": 4, "Wie Sie wollen": 11,
}
var bank: Node
var pulse_index := 0
var previous_clock := 0.0
var previous_position := Vector3.ZERO
var step_left := 0.18
var next_war := 16.0
var war_index := 0
var ending_audio := false

func sound(id: String) -> AudioStream:
	if id == "pistol_final":
		return Clips.shot
	if id == "glitch":
		pulse_index = (pulse_index + 1) % 3
		return Clips["pulse%d" % pulse_index]
	if Clips.has(id):
		return Clips[id]
	return bank.pick(id) if bank else Library[id][0]

func play_loop_2d(id: String, volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = sound(id)
	p.volume_db = volume - 7.0 + $SoundLevels.gain(id)
	if bank:
		p.bus = bank.bus
		if not Clips.has(id):
			p.volume_db += bank.gain(id)
	if id == "room":
		p.volume_db -= 7
	if id == "heart":
		var clip := p.stream as AudioStreamWAV
		clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	$Sfx.add_child(p)
	if sound_enabled:
		p.play()
	return p

func _ready() -> void:
	if is_instance_valid($HUD._type_player):
		$HUD._type_player.volume_db += $SoundLevels.gain("type")
		if bank:
			$HUD._type_player.volume_db += bank.gain("type")
	$HUD.spoken.connect(_reaction)
	super._ready()

func _reaction(text: String, _duration: float) -> void:
	for prefix in REACTIONS:
		if text.begins_with(prefix):
			play_2d("voice%02d" % REACTIONS[prefix], -10)
			return

func _process(delta: float) -> void:
	super._process(delta)
	var director = $Interrogation
	if not sound_enabled or ending_audio or not director.running:
		return
	var now: float = director.clock
	if debug_start == 0 and previous_clock < 5.87 and now >= 5.87:
		play_2d("spark", -6)
		play_2d("burn", -15)
	previous_clock = now
	var pos: Vector3 = director.general.global_position
	var stride := pos.distance_to(previous_position)
	previous_position = pos
	if director.walking_sideways and stride < 0.3:
		step_left -= stride
		if step_left <= 0:
			play_2d("step", -9)
			step_left += 0.53
	else:
		step_left = 0.18
	if play_time >= next_war and not director.ending:
		next_war += 15.0 + 2.0 * (war_index % 3)
		if war_index % 3 == 1:
			play_2d("siren", -35)
		else:
			play_2d("war" if war_index % 3 == 0 else "blast", -25)
			if not director.qte_active and not director._shake_tw:
				director._shake(0.065)
			elif not director.qte_active and not director._shake_tw.is_running():
				director._shake(0.065)
		war_index += 1

func ascii_exit() -> void:
	ending_audio = true
	silence_all()
	var tail := play_loop_2d("outro", -10)
	var fade := tail.create_tween()
	fade.tween_interval(0.95)
	fade.tween_property(tail, "volume_db", -65.0, 0.55)

func fire_final_shot() -> void:
	silence_all()
	super.fire_final_shot()
