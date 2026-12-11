extends CanvasLayer

const DURATION := 10.0
const REVEAL_AT := 7.5
const CLIP_STEP := 1.65
const CROSSFEED := 0.45

const CLIPS := [
	preload("res://chapters/transitions/clips/ornament.ogv"),
	preload("res://chapters/transitions/clips/bison.ogv"),
	preload("res://chapters/transitions/clips/rakov_fire.ogv"),
	preload("res://chapters/transitions/clips/storks_sky.ogv"),
	preload("res://chapters/transitions/clips/loom.ogv"),
	preload("res://chapters/transitions/clips/flax.ogv"),
]

const SND_GLITCH := preload("res://chapters/intro/sounds/592341__tieswijnen__glitch-5.wav")
const SND_HUM := preload("res://chapters/intro/sounds/799662__lukacafuka__analog-video-hum-2.wav")
const SND_STORM := preload("res://chapters/intro/sounds/784341__newlocknew__winddsgn_before-the-stormwild-fielddist-treesstrong-windguststhunder-rollsbirds.mp3")
const SND_DATA := preload("res://chapters/intro/sounds/686797__newlocknew__comtelm_data-read-out-with-on-screen-text-6artificial_em.mp3")
const SND_BEEP := preload("res://chapters/intro/sounds/ekg_beep.wav")

const GLITCH_BUS := &"GlitchEcho"

var glitch_player: AudioStreamPlayer
var hum_player: AudioStreamPlayer
var storm_player: AudioStreamPlayer
var data_player: AudioStreamPlayer
var beep_player: AudioStreamPlayer


func _ready() -> void:
	_ensure_glitch_bus()
	glitch_player = _make_player(SND_GLITCH, -18.0, GLITCH_BUS)
	hum_player = _make_player(SND_HUM, -23.5)
	storm_player = _make_player(SND_STORM, -20.5)
	data_player = _make_player(SND_DATA, -20.0)
	beep_player = _make_player(SND_BEEP, -14.5)


func _ensure_glitch_bus() -> void:
	if AudioServer.get_bus_index(GLITCH_BUS) != -1:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, GLITCH_BUS)
	var fx := AudioEffectDelay.new()
	fx.tap1_active = true
	fx.tap1_delay_ms = 140.0
	fx.tap1_level_db = -7.0
	fx.tap1_pan = -0.35
	fx.tap2_active = true
	fx.tap2_delay_ms = 270.0
	fx.tap2_level_db = -11.0
	fx.tap2_pan = 0.35
	fx.feedback_active = true
	fx.feedback_delay_ms = 220.0
	fx.feedback_level_db = -9.0
	fx.dry = 0.85
	AudioServer.add_bus_effect(idx, fx)


func _make_player(stream: AudioStream, volume_db: float, bus: StringName = &"Master") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.bus = bus
	add_child(p)
	return p


func play_immersion(reveal: Callable = Callable()) -> void:
	var effect: ShaderMaterial = $Effect.material
	effect.set_shader_parameter("assemble_world", reveal.is_valid())
	var clip_idx := 0
	var active_a := true
	$VideoA.stream = CLIPS[0]
	$VideoB.stream = CLIPS[1]
	$VideoA.play()
	$VideoB.play()
	effect.set_shader_parameter("frame_a", $VideoA.get_video_texture())
	effect.set_shader_parameter("frame_b", $VideoB.get_video_texture())
	effect.set_shader_parameter("elapsed", 0.0)
	effect.set_shader_parameter("duration", DURATION)
	effect.set_shader_parameter("clip_mix", 0.0)
	show()

	glitch_player.volume_db = -16.0
	glitch_player.play()
	hum_player.volume_db = -23.5
	hum_player.pitch_scale = 0.88
	hum_player.play()
	storm_player.volume_db = -20.5
	storm_player.play(35.0)
	var data_started := false
	var beep_timer := 1.2

	var elapsed := 0.0
	var next_switch := CLIP_STEP
	var mix_val := 0.0
	var target_mix := 0.0

	while elapsed < DURATION:
		await get_tree().process_frame
		var previous := elapsed
		var delta := get_process_delta_time()
		elapsed += delta

		if elapsed >= next_switch and clip_idx + 1 < CLIPS.size():
			clip_idx += 1
			next_switch += CLIP_STEP
			active_a = not active_a
			if active_a:
				$VideoA.stream = CLIPS[clip_idx]
				$VideoA.play()
				effect.set_shader_parameter("frame_a", $VideoA.get_video_texture())
				target_mix = 0.0
			else:
				$VideoB.stream = CLIPS[clip_idx]
				$VideoB.play()
				effect.set_shader_parameter("frame_b", $VideoB.get_video_texture())
				target_mix = 1.0

		if not data_started and elapsed >= 1.2:
			data_started = true
			data_player.pitch_scale = 1.16
			data_player.volume_db = -17.0
			data_player.play()

		# Escalate sound chaos toward the 5..9s climax, then collapse cleanly at 9.25..10s.
		var mania := clampf((elapsed - 0.5) / 6.5, 0.0, 1.0)
		var fade_out := clampf((elapsed - 9.25) / 0.75, 0.0, 1.0)
		glitch_player.volume_db = lerpf(lerpf(-16.0, -5.0, mania), -46.0, fade_out)
		hum_player.pitch_scale = lerpf(0.88, 1.48, mania)
		hum_player.volume_db = lerpf(lerpf(-23.5, -13.5, mania), -46.0, fade_out)
		storm_player.volume_db = lerpf(lerpf(-20.5, -5.5, mania), -46.0, fade_out)
		if data_player.playing:
			data_player.volume_db = lerpf(lerpf(-17.0, -12.0, mania), -46.0, fade_out)

		if elapsed >= 1.4 and elapsed < 9.15:
			beep_timer -= delta
			if beep_timer <= 0.0:
				beep_player.pitch_scale = lerpf(1.04, 1.42, mania)
				beep_player.volume_db = lerpf(-16.5, -10.5, mania)
				beep_player.play()
				beep_timer = lerpf(0.55, 0.22, mania)

		mix_val = move_toward(mix_val, target_mix, delta / CROSSFEED)
		if previous < REVEAL_AT and elapsed >= REVEAL_AT and reveal.is_valid():
			reveal.call()
		effect.set_shader_parameter("clip_mix", mix_val)
		effect.set_shader_parameter("elapsed", elapsed)

	hide()
	$VideoA.stop()
	$VideoB.stop()
	glitch_player.stop()
	hum_player.stop()
	storm_player.stop()
	data_player.stop()
	beep_player.stop()
	if get_parent() == get_tree().root:
		queue_free()
