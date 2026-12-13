extends Control
## Channel 01. The glass in the room and the full-screen feed share this one timeline.

signal studio_covered
signal finished

enum Phase { OFF, STANDBY, OPEN, FILM, FEATURE }

const DESIGN := Vector2(1600, 900)
const BEAK := Vector3(0, 0.04568, 0.42814) # Tip in the supplied mesh's rest space.
const PLUMAGE := preload("res://chapters/outro/air/plumage.gdshader")
const OPEN_LENGTH := 3.28
# Two simultaneous views per story. Adjacent pairs share a half-second wipe.
const HOLD := 6.4
const STEP := HOLD - 0.5
const SHOTS := [
	preload("res://chapters/outro/air/meadow.ogv"),
	preload("res://chapters/outro/air/circle.ogv"),
	preload("res://chapters/outro/air/night.ogv"),
	preload("res://chapters/outro/air/forest.ogv"),
	preload("res://chapters/outro/air/tree.ogv"),
]
const TITLES := [
	["НАСЛЕДИЕ БЕЛАРУСИ", "20 лет институту «ОНА»"],
	["ВЯЗЫНКА    /    ИЗ АРХИВА «ОНА»", "Бабушки учат внучек хороводу"],
	["РАКОВ    /    ИЗ АРХИВА «ОНА»", "Купалье в рассказах жительниц"],
	["БЕЛОВЕЖСКАЯ ПУЩА    /    12 ДЕКАБРЯ", "«ОНА» записывает истории лесничих"],
	["МИНСК    /    ИНСТИТУТ «ОНА»", "Семейные реликвии на новогодней ёлке"],
]
const DURATION := 30.0
const SIGN_OFF := DURATION - 1.55

@onready var sky: ShaderMaterial = $Sky.material
@onready var ink: ShaderMaterial = $Design/Stork.material
@onready var film: ShaderMaterial = $Film.material
@onready var decks: Array[VideoStreamPlayer] = [$VideoA, $VideoB]
@onready var flight: AnimationPlayer = $Flight/Bird/AnimationPlayer
@onready var bird: Skeleton3D = $Flight/Bird/ARM_Stork/Skeleton3D
@onready var head := bird.find_bone("Head")
@onready var tip := bird.get_bone_global_rest(head).affine_inverse() * BEAK

var phase := Phase.OFF
var playing: bool:
	get: return phase in [Phase.OPEN, Phase.FILM, Phase.FEATURE]
var clock := 0.0
var covered := false
var shot_index := -1
var spread := 0.0
var overscan := 1.0


func _ready() -> void:
	set_process(false)
	var mesh: MeshInstance3D = $Flight/Bird/ARM_Stork/Skeleton3D/Stork
	var feathers := ShaderMaterial.new()
	feathers.shader = PLUMAGE
	feathers.set_shader_parameter("pigment", mesh.get_active_material(0).albedo_texture)
	mesh.material_override = feathers
	$Design/Stork.texture = $Flight.get_texture()
	flight.process_priority = -1 # Update the skeleton before tracing the thread.
	$Feature.finished.connect(skip)
	if get_tree().current_scene == self:
		resized.connect(func(): fit_to(size))
		fit_to(size)
		stand_by()
		opening()
		await finished
		story()


func fit_to(area: Vector2) -> void:
	var zoom := minf(area.x / DESIGN.x, area.y / DESIGN.y)
	if zoom <= 0.0:
		return
	var page := size / zoom
	var extra := (area / zoom - DESIGN).max(Vector2.ZERO)
	spread = minf(extra.x * 0.22, 185.0)
	$Design.scale = Vector2.ONE * zoom
	$Design.position = (size - DESIGN * zoom) * 0.5
	$Design/Type.position.x = 176.0 - spread
	$Design/Print.position.x = 808.0 + spread
	$Design/LowerThird.position.y = 652.0 + 0.34 * extra.y
	sky.set_shader_parameter("page", page)
	sky.set_shader_parameter("spread", spread)
	sky.set_shader_parameter("river", 809.0 + 0.34 * extra.y)
	film.set_shader_parameter("page", page)
	film.set_shader_parameter("visible_fraction", area / size)
	# Keep the entire leftward pass on the canvas, even when the titles move inward.
	overscan = maxf(page.x / DESIGN.x, page.y / DESIGN.y)
	$Design/Stork.position = DESIGN * (1.0 - overscan) * 0.5
	$Design/Stork.size = DESIGN * overscan
	$Flight/Camera.size = DESIGN.y * overscan / 780.0
	$Flight/Camera.position.x = -spread / 780.0
	if phase == Phase.STANDBY:
		$Flight.render_target_update_mode = SubViewport.UPDATE_ONCE


func stand_by() -> void:
	# The doctor can speak for as long as needed. Hold the rig at the start of the pass.
	phase = Phase.STANDBY
	show()
	set_process(true)
	flight.play(&"Flight")
	flight.advance(0.0)
	flight.pause()
	$Flight.render_target_update_mode = SubViewport.UPDATE_ONCE
	_trace_beak()


func tune_in() -> void:
	if DisplayServer.get_name() != "headless":
		$Station.play()


func opening() -> void:
	phase = Phase.OPEN
	$Flight.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	flight.play()
	# F6 on report.tscn has no approaching camera. Cue the downbeat directly.
	var cue: float = $Station.stream.get_length() - OPEN_LENGTH
	if DisplayServer.get_name() != "headless" and absf($Station.get_playback_position() - cue) > 0.16:
		$Station.play(cue)


func _trace_beak() -> void:
	var pos := bird.to_global(bird.get_bone_global_pose(head) * tip)
	var point: Vector2 = $Design/Stork.position + $Flight/Camera.unproject_position(pos) * overscan
	$Design/Type.trace(point, clock)


func _process(delta: float) -> void:
	clock += delta
	sky.set_shader_parameter("clock", clock)
	if phase == Phase.FILM:
		_update_film()
		return
	if phase == Phase.STANDBY:
		_trace_beak()
		return
	var t := flight.current_animation_position
	ink.set_shader_parameter("flight", t)
	var exit := smoothstep(1.88, 2.43, t)
	$Design/Type.modulate.a = 1.0 - exit
	$Design/Type.position.x = 176.0 - spread - 82.0 * exit
	if t < 2.43:
		_trace_beak()
	sky.set_shader_parameter("wipe", smoothstep(2.24, 3.18, t))
	if t >= OPEN_LENGTH or not flight.is_playing():
		skip()


func story(feature: VideoStream = null) -> void:
	show()
	$Sky.hide()
	$Design/Type.hide()
	$Design/Stork.hide()
	if feature:
		phase = Phase.FEATURE
		$Feature.stream = feature
		$Feature.show()
		$Feature.play()
		studio_covered.emit()
		return

	phase = Phase.FILM
	clock = 0.0
	shot_index = -1
	covered = false
	$Film.show()
	$Design/LowerThird.show()
	sky.set_shader_parameter("sign_off", true)
	$Design/Type/Overline.text = "СА СВЯТАМ,"
	$Design/Type/Headline.text = "БЕЛАРУСЬ!"
	$Design/Type/Headline.add_theme_font_size_override("font_size", 112)
	$Design/Type/Dateline.text = "МІНСК     /     12 СНЕЖНЯ 20YX"
	if DisplayServer.get_name() != "headless":
		$Jubilee.play()
	_update_film()
	set_process(true)


func _update_film() -> void:
	var index := mini(floori(clock / STEP), SHOTS.size() - 1)
	if index != shot_index:
		$Design/LowerThird/Section.text = TITLES[index][0]
		$Design/LowerThird/Lead.text = TITLES[index][1]
		var incoming := decks[index % 2]
		incoming.stream = SHOTS[index]
		incoming.play()
		var outgoing := decks[shot_index % 2] if shot_index >= 0 else incoming
		film.set_shader_parameter("previous", outgoing.get_video_texture())
		film.set_shader_parameter("shot", incoming.get_video_texture())
		film.set_shader_parameter("index", index)
		shot_index = index

	film.set_shader_parameter("elapsed", clock)
	film.set_shader_parameter("local_time", clock - index * STEP)
	var local := clock - index * STEP
	if not covered and clock >= 0.9:
		covered = true
		studio_covered.emit()
	var end := SIGN_OFF if index == SHOTS.size() - 1 else (index + 1) * STEP
	var label := smoothstep(0.66 if index == 0 else 0.26, 0.91, local)
	label *= 1.0 - smoothstep(end - 0.36, end, clock)
	film.set_shader_parameter("caption", label)
	$Design/LowerThird.position.x = 125.0 - spread - (1.0 - label) * 75.0
	$Design/LowerThird.modulate.a = label
	if clock >= SIGN_OFF:
		_sign_off(clock - SIGN_OFF)
		if clock >= SIGN_OFF + 0.72:
			$Film.hide()
	if clock >= DURATION:
		skip()


func _sign_off(t: float) -> void:
	var fade := smoothstep(0.23, 0.94, t)
	$Sky.show()
	sky.set_shader_parameter("wipe", 1.0 - smoothstep(0.0, 0.71, t))
	$Design/Type.show()
	$Design/Type.position.x = 176.0 - spread - 57.0 * (1.0 - fade)
	$Design/Type.modulate.a = fade
	$Design/Type.trace(Vector2(815.0 + spread, 560.0), clock)
	$Design/Print.show()
	$Design/Print.modulate.a = smoothstep(0.18, 0.83, t)


func skip() -> void:
	match phase:
		Phase.OPEN:
			_fade_out($Station)
			flight.stop()
			$Flight.render_target_update_mode = SubViewport.UPDATE_DISABLED
			hide()
		Phase.FILM:
			_fade_out($Jubilee)
			# Retain a composed last frame while Game covers the scene.
			_sign_off(1.0)
			$Film.hide()
			$Design/LowerThird.hide()
			for deck in decks:
				deck.stop()
				deck.stream = null
		Phase.FEATURE:
			$Feature.stop()
		_:
			return
	phase = Phase.OFF
	set_process(false)
	finished.emit()


func _fade_out(player: AudioStreamPlayer) -> void:
	if player.playing:
		var release := create_tween()
		release.tween_property(player, "volume_db", -60.0, 0.09)
		release.tween_callback(player.stop)
