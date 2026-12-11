extends CanvasLayer

const SECOND_START := 0.69
const REVEAL := 1.25
const DURATION := 1.95

const SND_SNAP := preload("res://chapters/intro/sounds/503850__geoffaturax__glitch_0048.wav")
const SND_BURST := preload("res://chapters/intro/sounds/592341__tieswijnen__glitch-5.wav")
const SND_WIND := preload("res://chapters/intro/sounds/784341__newlocknew__winddsgn_before-the-stormwild-fielddist-treesstrong-windguststhunder-rollsbirds.mp3")

const GLITCH_BUS := &"GlitchEcho"

var snap_player: AudioStreamPlayer
var burst_player: AudioStreamPlayer
var wind_player: AudioStreamPlayer
var cut_index := 0


func _ready() -> void:
	_ensure_glitch_bus()
	snap_player = _make_player(SND_SNAP, -10.0, GLITCH_BUS)
	burst_player = _make_player(SND_BURST, -15.0, GLITCH_BUS)
	wind_player = _make_player(SND_WIND, -24.5)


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


func play_clip(clip: VideoStream, echo: VideoStream, reveal: Callable = Callable(), density: float = 1.0) -> void:
	var effect: ShaderMaterial = $Image.material
	$Video.stream = clip
	$EchoVideo.stream = echo
	$Video.play()
	effect.set_shader_parameter("frame", $Video.get_video_texture())
	effect.set_shader_parameter("echo_frame", $Video.get_video_texture())
	effect.set_shader_parameter("elapsed", 0.0)
	effect.set_shader_parameter("density_scale", density)
	show()

	var wind_offsets := [4.0, 32.0, 68.0, 105.0, 142.0]
	var wind_start: float = wind_offsets[cut_index % wind_offsets.size()]
	cut_index += 1
	snap_player.play()
	wind_player.volume_db = -26.5
	wind_player.play(wind_start)
	var wind_tw := create_tween()
	wind_tw.tween_property(wind_player, "volume_db", -9.5, 0.45).set_trans(Tween.TRANS_SINE)
	wind_tw.tween_interval(0.95)
	wind_tw.tween_property(wind_player, "volume_db", -36.5, 0.55).set_trans(Tween.TRANS_SINE)

	var elapsed := 0.0
	var burst_started := false
	while elapsed < DURATION:
		await get_tree().process_frame
		var previous := elapsed
		elapsed += get_process_delta_time()
		if previous < SECOND_START and elapsed >= SECOND_START:
			$EchoVideo.play()
			effect.set_shader_parameter("echo_frame", $EchoVideo.get_video_texture())
			burst_player.volume_db = -14.0
			burst_player.play(0.35)
			burst_started = true
		if burst_started and elapsed > 1.35:
			burst_player.volume_db = lerpf(-14.0, -42.0, clampf((elapsed - 1.35) / 0.55, 0.0, 1.0))
		if previous < REVEAL and elapsed >= REVEAL and reveal.is_valid():
			reveal.call()
		effect.set_shader_parameter("elapsed", elapsed)

	hide()
	$Video.stop()
	$EchoVideo.stop()
	snap_player.stop()
	burst_player.stop()
	wind_player.stop()
