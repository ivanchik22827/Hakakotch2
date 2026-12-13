extends Node3D
## Звуковой мир одной главы. Весь микс проходит через временную шину
## с ограничителем, громкостью Master по-прежнему управляет меню.
const Library := preload("res://chapters/vera/scripts/sound_library.gd")
## Поправки в дБ к текущему балансу сцены. 0 сохраняет текущую громкость.
## Изменения применяются при запуске сцены. Параметр Master в меню действует отдельно.
@export_group("Вера")
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var pistol_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var reload_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var hurt_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var step_vera_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var breath_run_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var breath_recover_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var heart_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var hit_body_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var hit_head_db := 0.0
@export_group("Другие персонажи")
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var step_others_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var rifle_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var enemy_hurt_db := 0.0
@export_group("Окружение")
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var wind_day_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var wind_night_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var front_far_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var fire_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var fire_small_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var engine_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var siren_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var train_horn_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var train_chug_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var grenade_blast_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var whistle_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var explosion_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var shell_whistle_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var shell_far_db := 0.0
@export_group("Сюжет и интерфейс")
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var paper_pass_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var cellar_door_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var thud_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var type_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var objective_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var checkpoint_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var room_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var slam_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var glitch_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var qte_tick_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var qte_ok_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var qte_miss_db := 0.0
@export_range(-60.0, 18.0, 0.5, "suffix:dB") var pistol_final_db := 0.0

const EXACT := ["whistle", "reload", "pistol_final", "glitch_rise", "train_horn", "thud"]
var bus: StringName
var rng := RandomNumberGenerator.new()
var last := {}
var active := true
var wind: AudioStreamPlayer
var pulse: AudioStreamPlayer
var tension: AudioStreamPlayer
var breath: AudioStreamPlayer
var siren_left := 24.0
var detail_left := 14.0
var walking := {}
var was_aiming := false
var was_low := false
var last_whizz := -1.0
var city_time := 0.0
var blast_duck := 0.0
var level: Node


func _ready() -> void:
	level = get_parent()
	for id in ["heart", "breath_run", "detect_rise", "searchlight_hum"]:
		var clip := Library.SOUNDS[id][0] as AudioStreamWAV
		clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	bus = "Vera_%d" % get_instance_id()
	var idx := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(idx, bus)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(idx, limiter)


func _exit_tree() -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx > 0:
		AudioServer.remove_bus(idx)


func pick(id: String) -> AudioStream:
	var options: Array = Library.SOUNDS[id]
	var i := rng.randi_range(0, options.size() - 1)
	if options.size() > 1 and i == last.get(id, -1):
		i = (i + 1) % options.size()
	last[id] = i
	return options[i]


func gain(id: String) -> float:
	var value = get(id + "_db")
	return float(value) if value != null else 0.0


func flat(id: String, db: float, loop := false, gain_id := "") -> AudioStreamPlayer:
	if not active:
		return null
	var p := AudioStreamPlayer.new()
	p.name = id
	p.stream = pick(id)
	p.bus = bus
	p.volume_db = db - 6.0 + gain(gain_id if gain_id != "" else id)
	add_child(p)
	if not loop:
		p.finished.connect(p.queue_free)
		if id not in EXACT and id != "step":
			p.pitch_scale = rng.randf_range(0.965, 1.035)
	p.play()
	return p


func spatial(id: String, pos: Vector3, db: float, distance: float, anchor: Node3D = null, clip: AudioStream = null) -> AudioStreamPlayer3D:
	if not active:
		return null
	var p := AudioStreamPlayer3D.new()
	p.name = id
	p.bus = bus
	p.stream = clip if clip else pick(id)
	p.volume_db = db - 6.0 + gain("step_others" if id == "step" else id)
	p.max_db = p.volume_db
	p.max_distance = distance
	p.unit_size = maxf(5.0, distance * 0.22)
	if id not in EXACT and id != "step":
		p.pitch_scale = rng.randf_range(0.964, 1.036)
	if anchor:
		anchor.add_child(p)
	else:
		add_child(p)
		p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p


func loop_at(id: String, anchor: Node3D, db: float, distance: float) -> AudioStreamPlayer3D:
	var p := spatial(id, Vector3.ZERO, db, distance, anchor)
	if p:
		p.seek(rng.randf() * p.stream.get_length())
	return p


func start_city() -> void:
	wind = flat("wind_day", -17, true)
	wind.volume_db = -55.0
	create_tween().tween_property(wind, "volume_db", -23.0 + gain("wind_day"), 1.6)
	flat("front_far", -25)


func night() -> void:
	if not active:
		return
	var old := wind
	wind = flat("wind_night", -50, true)
	var tw := create_tween()
	tw.tween_property(old, "volume_db", -65, 3.5)
	tw.parallel().tween_property(wind, "volume_db", -25 + gain("wind_night"), 3.5)
	tw.tween_callback(old.queue_free)
	loop_at("fire", level.get_node("World/State2/Fire1"), -7, 31)
	loop_at("fire", level.get_node("World/State2/Gate220"), -11, 19)

	loop_at("engine", level.car, -10, 30)


func depart_train() -> void:
	stop_train()
	loop_at("train_chug", level.get_node("Train/Loco"), -3, 110)


func stop_train() -> void:
	for p in level.train.find_children("*", "AudioStreamPlayer3D", true, false):
		p.stop()
		p.queue_free()


func fly(_duration: float) -> void:
	siren()


func siren() -> void:
	siren_left = rng.randf_range(55, 95)
	var a := rng.randf() * TAU
	var db := -16 if level.city_state == 2 else -11
	var origin: Vector3 = level.player.global_position
	spatial("siren", origin + Vector3(cos(a), 0.1, sin(a)) * 88, db, 400)
	await get_tree().create_timer(rng.randf_range(1.6, 3)).timeout
	if active:
		var p := spatial("siren", origin - Vector3(cos(a), -0.1, sin(a)) * 108, db - 5, 400)
		p.pitch_scale = 0.89




func footsteps(body: CharacterBody3D, group: String) -> void:
	if not active or not body.is_visible_in_tree():
		return
	var pos := body.global_position
	var id := body.get_instance_id()
	var prev: Vector3 = walking.get(id, pos)
	walking[id] = pos
	var distance := Vector2(pos.x - prev.x, pos.z - prev.z).length()
	if distance < 0.001 or distance > 1.0 or pos.distance_squared_to(level.player.global_position) > 1225:
		return
	var run := body.get_real_velocity().length() > 3.0
	var stride := 1.25 if run else 0.78
	var left := float(body.get_meta("step_left", 0.32)) - distance
	if left <= 0.0:
		left += stride
		if group == "vera":
			flat("step", -11 if run else -15, false, "step_vera")
		else:
			spatial("step", pos, -11 if run else -15, 23)

	body.set_meta("step_left", left)


func _layer(p: AudioStreamPlayer, id: String, intensity: float, db: float, dt: float) -> AudioStreamPlayer:
	if intensity > 0 and not is_instance_valid(p):
		p = flat(id, -55, true)
	if is_instance_valid(p):
		p.volume_db = move_toward(p.volume_db, db - 6 + gain(id) if intensity > 0 else -62.0, dt * 58)
		p.pitch_scale = 0.94 + intensity * 0.28
		if intensity <= 0 and p.volume_db < -60:
			p.queue_free()
			return null
	return p


func update_city(dt: float, suspicion: float) -> void:
	if not active:
		return
	city_time += dt
	var player = level.player
	var low: bool = player.stamina < 0.34 and player.sprinting
	if was_low and not low and player.exhausted and not player.dead:
		flat("breath_recover", -24)
	was_low = low

	was_aiming = player.is_aiming()
	breath = _layer(breath, "breath_run", 1.0 if low else 0.0, -24, dt)
	pulse = _layer(pulse, "heart", 1.0 if player.health < 25 and not player.dead else 0.0, -13, dt)

	blast_duck = maxf(0, blast_duck - dt)
	if wind and city_time > 2:
		var duck := 5.0 if level.hud.dialogue_visible() else 0.0
		wind.volume_db = move_toward(wind.volume_db, (-23.0 + gain("wind_day") if level.city_state == 1 else -25.0 + gain("wind_night")) - duck - blast_duck * 3, dt * 14)
	if not player.control:
		return
	siren_left -= dt
	detail_left -= dt
	if siren_left <= 0 and level.shelling_enabled:
		siren()
	if detail_left <= 0:
		detail_left = rng.randf_range(16, 25)
		flat("front_far", -25)
