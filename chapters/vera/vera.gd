extends Node3D
## Глава «Вера Хоружая». Корень уровня: запускается сам при добавлении в
## дерево. Ведёт сюжет по разделам (ORDER), чекпоинты, оборону блокпоста,
## сопровождение, два состояния города, бомбардировки, машину и допрос.
## Выход — chapter_finished (без аргументов, ровно один раз, после
## выстрела в финале). Пути соседних сцен уровень не знает.
##
## Художественная постановка по мотивам работы Веры Хоружей в подполье.
## События и реплики вымышлены.

signal chapter_finished
signal _tick

const Lines := preload("res://chapters/vera/lines_ru.gd")
const Audio := preload("res://chapters/vera/scripts/audio_bank.gd")
const Enemy := preload("res://chapters/vera/scripts/enemy.gd")
const Patrol := preload("res://chapters/vera/scripts/patrol.gd")
const Detect := preload("res://chapters/vera/scripts/detect.gd")

## Длительность обороны блокпоста (сек), 30–60.
@export_range(30.0, 60.0, 1.0) var defense_duration := 45.0
## Отладка: начать с раздела (имя из ORDER), пусто — с начала.
@export var start_section := ""
@export var skip_title := false
## Модели на замену фигурам-заглушкам (корень сцены — ступни, перёд -Z).
@export var soldier_visual: PackedScene
@export var patrol_visual: PackedScene

const ORDER := ["start", "e1", "blockpost", "after_train", "escort", "e3", "contact", "bomb1",
	"return", "patrol1", "lane", "bomb2", "crossing", "final", "car", "interro"]
const JUMP_CP := {
	"start": "CP_Start", "e1": "CP_Start", "blockpost": "CP_Block", "after_train": "CP_Train",
	"escort": "CP_Escort", "e3": "CP_E3", "contact": "CP_B", "bomb1": "CP_B", "return": "CP_Return",
	"patrol1": "CP_Patrol1", "lane": "CP_Lane", "bomb2": "CP_Avenue", "crossing": "CP_Crossing",
	"final": "CP_Final", "car": "CP_Final", "interro": "CP_Final",
}

@onready var player: CharacterBody3D = $Player
@onready var cam_rig: Node3D = $CamRig
@onready var hud: CanvasLayer = $HUD
@onready var post: CanvasLayer = $Post
@onready var env: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var sun: DirectionalLight3D = $Sun
@onready var train: Node3D = $Train
@onready var car: StaticBody3D = $Car
@onready var bomber: Node3D = $Bomber
@onready var cutscene_cam: Camera3D = $CutsceneCam
@onready var interrogation: Node3D = $Interrogation
@onready var partisan: CharacterBody3D = $Allies/Partisan
@onready var man: CharacterBody3D = $Allies/Man
@onready var woman: CharacterBody3D = $Allies/Woman
@onready var contact: CharacterBody3D = $Allies/ContactMan
@onready var state2: Node3D = $World/State2
@onready var rubble2: Node3D = $World/Rubble2Group
@onready var searchlight: Node3D = $World/State2/Searchlight
@onready var bomb2_safety: StaticBody3D = $World/Bomb2Safety

# ---- Состояние (публичное — для проверок и отладки) ----
var section := ""
var city_state := 1
var city_state_switches := 0
var defense_runs := 0
var train_departures := 0
var car_triggered := false
var car_presses := 0
var finished_count := 0
var deaths := 0
var alarms := 0
var story_done := false
var play_time := 0.0
var section_log: Array = []
var final_shot_time := -1.0
var finished_time := -1.0

var _checkpoint: Marker3D
var _encounters := {}
var _patrols: Array = []
var _interact := {}
var _interacted := ""
var _interact_current := ""
var _respawning := false
var _alarm_running := false
var _loops: Array = []
var _sfx_root: Node3D
var _runtime: Node3D
var _facade_mats: Array = []
var _mouse_wanted := false
var _running := false

var _def := {}
var _def_enemies: Array = []
var _partisan_t := 0.0
var _grenades: Array = []
var grenades_thrown := 0
var grenade_kills := 0

var _esc_stage := ""
var _esc_follow_t := 0.0

var _engine_snd: AudioStreamPlayer3D
var _amb: AudioStreamPlayer
var _drone: AudioStreamPlayer3D
var _r1_active := false


# =====================================================================
# Запуск
# =====================================================================

func _ready() -> void:
	_sfx_root = Node3D.new()
	_sfx_root.name = "Sfx"
	add_child(_sfx_root)
	_runtime = Node3D.new()
	_runtime.name = "Runtime"
	add_child(_runtime)
	player.level = self
	player.cam_rig = cam_rig
	cam_rig.setup(player)
	cam_rig.camera.current = true
	hud.camera = cam_rig.camera
	player.died.connect(_on_player_died)
	player.fired.connect(_on_player_fired)
	interrogation.level = self
	_collect_facades($World/Buildings)
	_set_active(state2, false)
	_set_active(rubble2, false)
	_set_active(bomb2_safety, false)
	searchlight.level = self
	searchlight.player = player
	searchlight.detected.connect(_on_detected)
	_interact = {
		"escort": {"node": man, "radius": 2.6, "hint": Lines.HINT_ESCORT, "enabled": false},
		"contact": {"node": contact, "radius": 2.6, "hint": Lines.HINT_HANDOVER, "enabled": false},
		"car": {"node": $Marks/CarDoor, "radius": 2.0, "hint": Lines.HINT_CAR, "enabled": false},
	}
	_engine_snd = play_loop_3d("engine", car, -6.0, 30.0)
	_amb = play_loop_2d("wind_day", -16.0)
	_apply_daylight(1.0)
	hud.fade_to(1.0, 0.0)
	hud.set_suspicion(0.0)
	call_deferred("_begin")


func _begin() -> void:
	var idx := maxi(0, ORDER.find(start_section)) if start_section != "" else 0
	_prepare_from(idx)
	_running = true
	_run_story(idx)


func _run_story(from: int) -> void:
	for i in range(from, ORDER.size()):
		if not is_inside_tree():
			return
		var nm: String = ORDER[i]
		section_log.append([nm, snappedf(play_time, 0.1)])
		print("VERA: раздел %s, t=%.1f" % [nm, play_time])
		match nm:
			"start": await _s_start()
			"e1": await _s_e1()
			"blockpost": await _s_blockpost()
			"after_train": await _s_after_train()
			"escort": await _s_escort()
			"e3": await _s_e3()
			"contact": await _s_contact()
			"bomb1": await _s_bomb1()
			"return": await _s_return()
			"patrol1": await _s_patrol1()
			"lane": await _s_lane()
			"bomb2": await _s_bomb2()
			"crossing": await _s_crossing()
			"final": await _s_final()
			"car": await _s_car()
			"interro": await _s_interro()


## Подготовка мира, если глава начинается не с начала (отладка, F6 с раздела).
func _prepare_from(idx: int) -> void:
	var nm: String = ORDER[idx]
	if idx > ORDER.find("blockpost"):
		_train_gone()
		_set_active(partisan, false)
	if idx > ORDER.find("escort"):
		_set_active(man, false)
		_set_active(woman, false)
	if idx > ORDER.find("contact"):
		_set_active(contact, false)
	if idx > ORDER.find("bomb1"):
		_apply_daylight(0.0)
		_set_active($World/Buildings/Target1, false)
		_set_city_state(2)
	if idx > ORDER.find("bomb2"):
		_set_active($World/Buildings/Target2, false)
		_set_active(rubble2, true)
		_set_active($World/State2/Fence104, false)
	_set_checkpoint(JUMP_CP[nm], false)
	player.respawn(_checkpoint.global_transform)
	if idx > 0:
		hud.fade_to(0.0, 0.4)
		_mouse_wanted = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# =====================================================================
# Разделы сюжета
# =====================================================================

func _s_start() -> void:
	section = "start"
	_set_checkpoint("CP_Start", false)
	player.control = false
	hud.set_objective("")
	if not skip_title:
		await hud.title(Lines.TITLE, Lines.DISCLAIMER, 3.2)
	await hud.fade_to(0.0, 1.2)
	player.control = true
	_mouse_wanted = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_controls(Lines.CONTROLS, 10.0)
	hud.set_objective(Lines.OBJ_START)
	hud.set_marker($Marks/Partisan.global_position)
	_say_lines(Lines.L_START)
	await _wait_trigger("T_E1")


func _s_e1() -> void:
	section = "e1"
	_set_checkpoint("CP_E1")
	_spawn_encounter("E1")
	await _wait_trigger("T_Blockpost")


func _s_blockpost() -> void:
	section = "blockpost"
	_set_checkpoint("CP_Block")
	hud.set_objective(Lines.OBJ_BLOCKPOST)
	hud.set_marker(null)
	partisan.face_point(player.global_position)
	await _say_lines(Lines.L_PARTISAN)
	_start_defense()
	hud.set_objective(Lines.OBJ_DEFEND)
	while not _def.get("done", false):
		await _tick
	_depart_train()
	hud.set_objective(Lines.OBJ_AFTER_TRAIN)
	await _say_lines(Lines.L_TRAIN_GO)
	partisan.walk_path([Vector3(72, 0, -4), Vector3(80, 0, -12), Vector3(80, 0, -36)], 3.4)


func _s_after_train() -> void:
	section = "after_train"
	_set_checkpoint("CP_Train")
	hud.set_objective(Lines.OBJ_AFTER_TRAIN)
	hud.set_marker($Marks/A1_Man.global_position)
	await _wait_trigger("T_E2")
	_spawn_encounter("E2")


func _s_escort() -> void:
	section = "escort"
	hud.set_objective(Lines.OBJ_ESCORT_MEET)
	hud.set_marker($Marks/A1_Man.global_position + Vector3(0, 1.8, 0))
	man.face_point(player.global_position)
	await _wait_interact("escort")
	_set_checkpoint("CP_Escort")
	hud.set_marker(null)
	man.face_point(player.global_position)
	woman.face_point(player.global_position)
	await _say_lines(Lines.L_ESCORT_MEET)
	_esc_begin()
	while _esc_stage != "done":
		await _tick


func _s_e3() -> void:
	section = "e3"
	hud.set_objective(Lines.OBJ_TO_CONTACT)
	hud.set_marker($Marks/Contact.global_position + Vector3(0, 1.8, 0))
	await _wait_trigger("T_E3")
	_set_checkpoint("CP_E3")
	_spawn_encounter("E3")
	await _wait_cleared("E3")
	_set_checkpoint("CP_B")
	hud.set_objective(Lines.OBJ_HANDOVER)
	await _wait_interact("contact")


func _s_contact() -> void:
	section = "contact"
	player.control = false
	hud.hide_hint()
	hud.set_marker(null)
	contact.face_point(player.global_position)
	await _say_lines(Lines.L_CONTACT)
	contact.pose("salute")
	await wait(1.6)
	contact.pose("stand")
	contact.walk_to($Marks/ContactExit.global_position, 2.6)
	hud.set_objective(Lines.OBJ_RETURN)
	player.control = true
	await wait(2.5)


func _s_bomb1() -> void:
	section = "bomb1"
	_despawn_alive_enemies()
	player.control = false
	hud.set_objective("")
	player.invulnerable = true
	hud.set_combat_visible(false)
	hud.hide_hint()
	cutscene_cam.current = true
	hud.camera = cutscene_cam
	# Нарастающий гул.
	var from := Vector3(340, 50, -80)
	var to := Vector3(80, 50, 95)
	_drone_start(from)
	var tn := create_tween()
	tn.tween_method(_apply_daylight, 1.0, 0.0, 9.0)
	await wait(1.5)
	_say_lines(Lines.L_BOMB_1)
	_fly_plane(from, to, 15.0)
	await wait(6.0)
	await _drop_bomb(bomber.global_position, $Marks/Bomb1Target.global_position, cutscene_cam)
	_collapse($World/Buildings/Target1, 17.0, 2.6)
	await wait(0.5)
	_set_city_state(2)
	await wait(3.6)
	_drone_fade(4.5)
	await wait(2.5)
	if contact.visible:
		_set_active(contact, false)
	cam_rig.camera.current = true
	hud.camera = cam_rig.camera
	cam_rig.snap_behind()
	hud.set_combat_visible(true)
	player.invulnerable = false
	player.control = true


func _s_return() -> void:
	section = "return"
	_set_checkpoint("CP_Return")
	hud.set_objective(Lines.OBJ_DETOUR_1)
	hud.set_marker($Marks/Detour1.global_position)
	_say_lines(Lines.L_AFTER_BOMB_1)
	await _wait_trigger("T_Patrol1")


func _s_patrol1() -> void:
	section = "patrol1"
	_set_checkpoint("CP_Patrol1")
	hud.set_objective(Lines.OBJ_PATROL_1)
	hud.set_marker($Marks/Patrol1Goal.global_position)
	_say_lines([Lines.L_PATROL_1])
	await _wait_trigger("T_Lane")


func _s_lane() -> void:
	section = "lane"
	_set_checkpoint("CP_Lane")
	hud.set_objective(Lines.OBJ_LANE)
	hud.set_marker($Marks/LaneExit.global_position)
	_say_lines([Lines.L_LANE])
	await _wait_trigger("T_Bomb2")


func _s_bomb2() -> void:
	section = "bomb2"
	_set_checkpoint("CP_Avenue")
	hud.set_objective(Lines.OBJ_AVENUE)
	hud.set_marker(null)
	# Безопасный барьер: в зону обрушения больше не войти.
	_set_active(bomb2_safety, true)
	_keep_out_of_zone()
	player.invulnerable = true
	var from := Vector3(-90, 38, 26)
	var to := Vector3(250, 38, -10)
	_drone_start(from)
	await wait(2.0)
	_say_lines([Lines.L_BOMB_2])
	_fly_plane(from, to, 17.0)
	await wait(7.4)
	await _drop_bomb(bomber.global_position, $Marks/Bomb2Target.global_position, null)
	_collapse($World/Buildings/Target2, 15.0, 2.4)
	_knock_fence()
	await wait(0.45)
	_keep_out_of_zone()
	_set_active(rubble2, true)
	play_loop_3d("fire", $World/Rubble2Group/Fire2, -6.0, 25.0)
	_set_active(bomb2_safety, false)
	_keep_out_of_zone()
	player.invulnerable = false
	await wait(1.2)
	_say_lines([Lines.L_AFTER_BOMB_2])
	hud.set_objective(Lines.OBJ_DETOUR_2)
	hud.set_marker($Marks/FenceSpot.global_position)
	_drone_fade(5.0)
	await _wait_trigger("T_Crossing")


func _s_crossing() -> void:
	section = "crossing"
	_set_checkpoint("CP_Crossing")
	hud.set_objective(Lines.OBJ_CROSSING)
	hud.set_marker($Marks/CrossingGoal.global_position)
	_say_lines([Lines.L_CROSSING])
	await _wait_trigger("T_Final")


func _s_final() -> void:
	section = "final"
	_set_checkpoint("CP_Final")
	hud.set_objective(Lines.OBJ_CAR)
	hud.set_marker($Marks/CarDoor.global_position + Vector3(0, 1.2, 0))
	_say_lines([Lines.L_CAR])
	_spawn_encounter("R1", false)
	_r1_active = false
	await _wait_interact("car")


func _s_car() -> void:
	section = "car"
	car_triggered = true
	player.control = false
	player.invulnerable = true
	hud.hide_hint()
	hud.set_marker(null)
	# Один глухой удар — и сразу темнота.
	silence_all()
	play_2d("thud", 2.0)
	hud.fade_to(1.0, 0.0)
	hud.set_hud_visible(false)
	await wait(2.8)


func _s_interro() -> void:
	section = "interro"
	_despawn_alive_enemies()
	for p in _patrols:
		if is_instance_valid(p):
			p.queue_free()
	_patrols.clear()
	searchlight.set_active(false)
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	cam_rig.process_mode = Node.PROCESS_MODE_DISABLED
	sun.visible = false
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.2, 0.16)
	env.ambient_light_energy = 0.35
	env.fog_enabled = false
	hud.set_combat_visible(false)
	hud.set_objective("")
	hud.set_suspicion(0.0)
	hud.set_hud_visible(true)
	await interrogation.run()
	_finish()


func _finish() -> void:
	if finished_count > 0:
		return
	finished_count += 1
	finished_time = play_time
	story_done = true
	_mouse_wanted = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("VERA: chapter_finished, время %.1f с, смертей %d, тревог %d" % [play_time, deaths, alarms])
	chapter_finished.emit()


# =====================================================================
# Ожидания, ввод, взаимодействие
# =====================================================================

func wait(t: float) -> void:
	var tw := create_tween()
	tw.tween_interval(maxf(0.0, t))
	await tw.finished


func _wait_trigger(nm: String) -> void:
	var a := get_node("Triggers/" + nm) as Area3D
	while not a.overlaps_body(player):
		await _tick


func _wait_interact(id: String) -> void:
	_interact[id]["enabled"] = true
	while _interacted != id:
		await _tick
	_interacted = ""


func _wait_cleared(nm: String) -> void:
	while not _enc_cleared(nm):
		await _tick


func _say_lines(arr: Array) -> void:
	for l in arr:
		await hud.say(l[0], l[1], l[2])


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and _mouse_wanted \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		if _interact_current != "" and player.control and not player.dead:
			var id := _interact_current
			if id == "car":
				car_presses += 1
			_interact[id]["enabled"] = false
			_interact_current = ""
			hud.hide_hint()
			_interacted = id


func _update_interact() -> void:
	var best := ""
	var best_d := 1e9
	if player.control and not player.dead:
		for id in _interact:
			var it: Dictionary = _interact[id]
			if not it["enabled"]:
				continue
			var n: Node3D = it["node"]
			var d := Vector2(n.global_position.x - player.global_position.x, n.global_position.z - player.global_position.z).length()
			if d < it["radius"] and d < best_d:
				best = id
				best_d = d
	if best != _interact_current:
		_interact_current = best
		if best == "":
			hud.hide_hint()
		else:
			hud.show_hint(_interact[best]["hint"])


func _process(delta: float) -> void:
	if _running and not story_done:
		play_time += delta
	_update_interact()
	var sus := 0.0
	if city_state == 2 and not story_done:
		for p in _patrols:
			if is_instance_valid(p) and not p.is_dead():
				sus = maxf(sus, p.suspicion)
		if searchlight.active:
			sus = maxf(sus, searchlight.suspicion)
		if not _alarm_running:
			hud.set_suspicion(sus)


func _physics_process(delta: float) -> void:
	_defense_tick(delta)
	_escort_tick(delta)
	_r1_tick()
	for nm in _encounters:
		var e: Dictionary = _encounters[nm]
		if e["active"] and not e["cleared"] and _all_dead(e["enemies"]):
			e["cleared"] = true
	_tick.emit()


# =====================================================================
# Чекпоинты, смерть, тревога
# =====================================================================

func _set_checkpoint(nm: String, notify := true) -> void:
	var m := get_node("Checkpoints/" + nm) as Marker3D
	if m == _checkpoint:
		return
	_checkpoint = m
	if notify:
		hud.notice(Lines.CHECKPOINT, 1.0, Color(0.7, 0.68, 0.6))


func _on_player_died() -> void:
	if _respawning or story_done:
		return
	_respawning = true
	deaths += 1
	hud.notice(Lines.DEAD, 1.8, Color(0.86, 0.3, 0.22))
	await wait(1.3)
	await hud.fade_to(1.0, 0.5)
	_rollback()
	await wait(0.4)
	await hud.fade_to(0.0, 0.6)
	_respawning = false


func _on_detected(src: Node) -> void:
	if _alarm_running or _respawning or story_done or city_state != 2:
		return
	_alarm_running = true
	alarms += 1
	hud.set_suspicion(1.0, true)
	play_3d("alarm", (src as Node3D).global_position, 2.0, 80.0)
	hud.notice(Lines.DETECTED + "\n" + Lines.DETECTED_NOTE, 2.2, Color(0.86, 0.3, 0.22))
	player.control = false
	await wait(1.5)
	await hud.fade_to(1.0, 0.4)
	player.control = true
	_rollback()
	await wait(0.3)
	await hud.fade_to(0.0, 0.5)
	hud.set_suspicion(0.0)
	_alarm_running = false


## Откат к последнему чекпоинту: игрок, бой/оборона/сопровождение текущего
## участка, патрули и прожектор возвращаются в исходное состояние.
func _rollback() -> void:
	player.respawn(_checkpoint.global_transform)
	if _def.get("active", false):
		_reset_defense()
	if _esc_stage == "wait":
		_esc_reset()
	_reset_active_encounters()
	if city_state == 2:
		_spawn_patrols()
		searchlight.reset()
	if section == "final":
		_r1_active = false


func _on_player_fired(pos: Vector3) -> void:
	for p in _patrols:
		if is_instance_valid(p) and not p.is_dead() and p.global_position.distance_to(pos) < 35.0:
			p.investigate(pos)
	if _encounters.has("R1") and _encounters["R1"]["active"]:
		for e in _encounters["R1"]["enemies"]:
			if is_instance_valid(e) and e.global_position.distance_to(pos) < 45.0:
				_r1_active = true


# =====================================================================
# Бои
# =====================================================================

func _spawn_encounter(nm: String, activate := true) -> void:
	if _encounters.has(nm) and _encounters[nm]["cleared"]:
		return
	_free_enemies(nm)
	var list: Array = []
	for s in get_node("Encounters/" + nm).get_children():
		var covers: Array = []
		for c in s.get_children():
			covers.append((c as Node3D).global_position)
		list.append(_make_enemy((s as Node3D).global_position, covers, nm, activate))
	_encounters[nm] = {"enemies": list, "active": true, "cleared": false, "auto": activate}


func _make_enemy(pos: Vector3, covers: Array, group: String, activate: bool) -> Node:
	var en := Enemy.new()
	en.level = self
	en.player = player
	en.group_id = group
	en.covers = covers
	_runtime.add_child(en)
	en.global_position = pos
	if not covers.is_empty():
		var d: Vector3 = covers[0] - pos
		en.rotation.y = atan2(-d.x, -d.z)
	if activate:
		en.activate()
	return en


func _free_enemies(nm: String) -> void:
	if not _encounters.has(nm):
		return
	for e in _encounters[nm]["enemies"]:
		if is_instance_valid(e):
			e.queue_free()
	_encounters[nm]["enemies"] = []


func _all_dead(list: Array) -> bool:
	for e in list:
		if is_instance_valid(e) and not e.is_dead():
			return false
	return true


func _enc_cleared(nm: String) -> bool:
	return _encounters.has(nm) and _encounters[nm]["cleared"]


func _reset_active_encounters() -> void:
	for nm in _encounters.keys():
		var e: Dictionary = _encounters[nm]
		if e["active"] and not e["cleared"]:
			_spawn_encounter(nm, e["auto"])


func _despawn_alive_enemies() -> void:
	for nm in _encounters:
		for e in _encounters[nm]["enemies"]:
			if is_instance_valid(e) and not e.is_dead():
				e.queue_free()
		_encounters[nm]["active"] = false
	for e in _def_enemies:
		if is_instance_valid(e) and not e.is_dead():
			e.queue_free()
	_def_enemies.clear()


func _r1_tick() -> void:
	if not _encounters.has("R1") or not _encounters["R1"]["active"]:
		return
	for e in _encounters["R1"]["enemies"]:
		if not is_instance_valid(e) or e.is_dead():
			continue
		if not _r1_active and e.global_position.distance_to(player.global_position) < 24.0:
			_r1_active = true
		if _r1_active and e.state == Enemy.IDLE:
			e.activate()


# ---------------- оборона блокпоста ----------------

func _start_defense() -> void:
	if defense_runs > 0:
		return
	defense_runs += 1
	_def = {"active": true, "t": 0.0, "wave_t": 1.0, "time_up": false, "done": false,
		"said_mid": false, "said_end": false, "wave": 0}
	partisan.teleport($Marks/PartisanHide.global_position)
	partisan.face_point(Vector3(40, 0, 0))
	partisan.pose("crouch")
	_partisan_t = 4.0


func _reset_defense() -> void:
	for e in _def_enemies:
		if is_instance_valid(e):
			e.queue_free()
	_def_enemies.clear()
	for g in _grenades:
		if is_instance_valid(g):
			g.queue_free()
	_grenades.clear()
	_partisan_t = 3.0
	_def["t"] = 0.0
	_def["wave_t"] = 2.0
	_def["time_up"] = false
	_def["wave"] = 0


func _defense_alive() -> int:
	var n := 0
	for e in _def_enemies:
		if is_instance_valid(e) and not e.is_dead():
			n += 1
	return n


func _defense_tick(delta: float) -> void:
	if not _def.get("active", false):
		return
	if _respawning:
		return
	_def["t"] += delta
	var alive := _defense_alive()
	if not _def["time_up"]:
		_def["wave_t"] -= delta
		if _def["wave_t"] <= 0.0 and alive < 5:
			_spawn_wave()
			_def["wave_t"] = 8.0
		if _def["t"] >= defense_duration * 0.5 and not _def["said_mid"]:
			_def["said_mid"] = true
			_say_lines([Lines.L_DEFEND_MID])
		var left := maxf(0.0, defense_duration - _def["t"])
		hud.set_objective("%s — %d с" % [Lines.OBJ_DEFEND, int(ceil(left))])
		if _def["t"] >= defense_duration:
			_def["time_up"] = true
			hud.set_objective(Lines.OBJ_DEFEND_CLEAR)
			if not _def["said_end"]:
				_def["said_end"] = true
				_say_lines([Lines.L_DEFEND_END])
	else:
		hud.set_objective("%s: %d" % [Lines.OBJ_DEFEND_CLEAR, alive])
		if alive == 0:
			_def["active"] = false
			_def["done"] = true
			partisan.pose("stand")
	# Партизан помогает гранатами: кидает в противников за укрытиями.
	_partisan_t -= delta
	if _partisan_t <= 0.0:
		_partisan_t = randf_range(4.5, 6.5)
		var best: Node3D = null
		var best_n := 0
		for e in _def_enemies:
			if not is_instance_valid(e) or e.is_dead():
				continue
			var d: float = (e as Node3D).global_position.distance_to(partisan.global_position)
			if d < 8.0 or d > 34.0 or (e as Node3D).global_position.distance_to(player.global_position) < 7.0:
				continue
			# Цель — где рядом больше противников.
			var n := 0
			for o in _def_enemies:
				if is_instance_valid(o) and not o.is_dead() and (o as Node3D).global_position.distance_to((e as Node3D).global_position) < 5.0:
					n += 1
			if n > best_n:
				best_n = n
				best = e
		if best:
			_throw_grenade(best.global_position)


## Партизан бросает гранату: замах, полёт по дуге, падение, взрыв.
func _throw_grenade(target: Vector3) -> void:
	grenades_thrown += 1
	partisan.face_point(target)
	partisan.pose("throw")
	await wait(0.35)
	if not _def.get("active", false):
		partisan.pose("stand")
		return
	var g: Node3D = ($Protos/Grenade as Node3D).duplicate()
	g.visible = true
	_sfx_root.add_child(g)
	_grenades.append(g)
	var from := partisan.global_position + Vector3(0, 1.9, 0)
	var to := target + Vector3(randf_range(-1.0, 1.0), 0.05, randf_range(-1.0, 1.0))
	var dist := from.distance_to(to)
	var flight := clampf(dist / 14.0, 0.7, 1.6)
	var peak := 2.0 + dist * 0.22
	var arc := func(t: float) -> void:
		if not is_instance_valid(g):
			return
		var p := from.lerp(to, t)
		p.y += sin(t * PI) * peak
		g.global_position = p
		g.rotation = Vector3(t * 9.0, 0, t * 3.0)
	var tw := create_tween()
	tw.tween_method(arc, 0.0, 1.0, flight)
	partisan.pose("crouch")
	await tw.finished
	await wait(0.7)
	if not is_instance_valid(g):
		return
	var at := g.global_position
	g.queue_free()
	_grenades.erase(g)
	_grenade_blast(at)


func _grenade_blast(pos: Vector3) -> void:
	play_3d("explosion", pos, -2.0, 140.0)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.65, 0.3)
	flash.light_energy = 14.0
	flash.omni_range = 14.0
	_sfx_root.add_child(flash)
	flash.global_position = pos + Vector3(0, 1, 0)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.4)
	tw.tween_callback(flash.queue_free)
	var dust := _dust_puff(pos)
	var tc := create_tween()
	tc.tween_interval(4.0)
	tc.tween_callback(dust.queue_free)
	for e in _def_enemies:
		if is_instance_valid(e) and not e.is_dead():
			var d: float = (e as Node3D).global_position.distance_to(pos)
			if d < 5.5:
				e.take_damage(150.0 * (1.0 - d / 6.0), partisan)
				if e.is_dead():
					grenade_kills += 1
	if player.global_position.distance_to(pos) < 26.0:
		cam_rig.shake(0.5)


func _dust_puff(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.8
	sm.height = 1.6
	sm.radial_segments = 6
	sm.rings = 3
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	sm.material = smat
	p.mesh = sm
	p.amount = 18
	p.lifetime = 2.5
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, 0.6, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.9, 0.55, 0.25, 0.7))
	ramp.set_color(1, Color(0.22, 0.21, 0.2, 0.0))
	ramp.add_point(0.12, Color(0.3, 0.28, 0.26, 0.55))
	p.color_ramp = ramp
	_sfx_root.add_child(p)
	p.global_position = pos
	p.emitting = true
	return p


func _spawn_wave() -> void:
	var spawns := get_node("Encounters/Defense").get_children()
	spawns.shuffle()
	var n := 2 + (1 if _def["wave"] % 2 == 1 else 0)
	_def["wave"] += 1
	for i in mini(n, spawns.size()):
		var s: Node3D = spawns[i]
		var covers: Array = []
		for c in s.get_children():
			covers.append((c as Node3D).global_position + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.3, 0.3)))
		_def_enemies.append(_make_enemy(s.global_position, covers, "Defense", true))


# ---------------- поезд ----------------

func _depart_train() -> void:
	if train_departures > 0:
		return
	train_departures += 1
	var loco := train.get_node("Loco") as Node3D
	play_3d("train_horn", loco.global_position + Vector3(0, 3, 0), 4.0, 150.0)
	var chug := play_loop_3d("train_chug", loco, 0.0, 90.0)
	var smoke := _smoke_emitter(train.find_child("SmokePoint") as Node3D)
	# Вагоны едут по кривой пути (Railway/Path): прямо на север, потом
	# поворот за домами — край карты не виден.
	var path := $World/Railway/Path as Path3D
	var curve := path.curve
	var total := curve.get_baked_length()
	var cars: Array = []
	for c in train.get_children():
		if c is Node3D:
			var off := curve.get_closest_offset(path.to_local((c as Node3D).global_position))
			cars.append([c, off])
	var move := func(d: float) -> void:
		for pair in cars:
			var n: Node3D = pair[0]
			if not is_instance_valid(n):
				continue
			var off: float = pair[1] + d
			if off >= total - 0.5:
				n.visible = false
				continue
			n.global_transform = path.global_transform * curve.sample_baked_with_rotation(off, true, true)
	var tw := create_tween()
	tw.tween_method(move, 0.0, total, 24.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(chug):
			chug.stop()
		if is_instance_valid(smoke):
			smoke.emitting = false
		_train_gone())


func _train_gone() -> void:
	_set_active(train, false)


# ---------------- сопровождение ----------------

## Сопровождение: пара прячется у дверей, пока Вера не перебьёт всех
## (две группы: EA2 сразу, EA3 — когда от EA2 остаётся один), потом сама
## идёт по точкам A2 → A3 → A4 и заходит в подвал у аптеки.
const ESC_STOPS := ["A2", "A3", "A4"]
var _esc_ea3 := false


func _esc_begin() -> void:
	_esc_ea3 = false
	_spawn_encounter("EA2")
	_say_lines([Lines.L_ESCORT_A2])
	_esc_hide()
	hud.set_objective(Lines.OBJ_ESCORT_FIGHT)
	_esc_stage = "wait"


func _esc_hide() -> void:
	man.walk_to($Marks/H1_Man.global_position, 3.6)
	woman.walk_to($Marks/H1_Woman.global_position, 3.6)
	_crouch_on_arrival(man)
	_crouch_on_arrival(woman)


func _esc_alive(nm: String) -> int:
	if not _encounters.has(nm):
		return 0
	var n := 0
	for e in _encounters[nm]["enemies"]:
		if is_instance_valid(e) and not e.is_dead():
			n += 1
	return n


func _escort_tick(delta: float) -> void:
	if _esc_stage == "" or _esc_stage == "done" or _respawning:
		return
	match _esc_stage:
		"wait":
			if not _esc_ea3 and _esc_alive("EA2") <= 1:
				_esc_ea3 = true
				_spawn_encounter("EA3")
				_say_lines([Lines.L_ESCORT_A3])
			if _esc_ea3 and _enc_cleared("EA2") and _enc_cleared("EA3"):
				_set_checkpoint("CP_EscortA3")
				_say_lines([Lines.L_ESCORT_CLEAR])
				man.pose("stand")
				woman.pose("stand")
				var pts: Array = []
				for nm in ESC_STOPS:
					pts.append(get_node("Marks/" + nm).global_position)
				man.walk_path(pts, 2.5)
				hud.set_objective(Lines.OBJ_ESCORT)
				hud.set_marker($Marks/A4.global_position + Vector3(0, 1.8, 0))
				_esc_stage = "walk"
		"walk":
			_esc_follow_t -= delta
			if _esc_follow_t <= 0.0:
				_esc_follow_t = 0.4
				var back := man.global_position + man.global_basis.z * 1.3 + man.global_basis.x * 0.5
				if woman.global_position.distance_to(back) > 0.8:
					woman.walk_to(back, 2.9)
			var target: Vector3 = $Marks/A4.global_position
			var flat := Vector2(target.x - man.global_position.x, target.z - man.global_position.z)
			if flat.length() < 0.7:
				man.stop()
				woman.stop()
				hud.set_marker(null)
				_esc_stage = "enter"
				_esc_enter()


func _crouch_on_arrival(a: CharacterBody3D) -> void:
	await a.arrived
	if _esc_stage == "wait":
		a.pose("crouch")
		a.face_point(a.global_position + Vector3(0, 0, 1))


func _esc_enter() -> void:
	var door: Vector3 = $Marks/A4_Door.global_position
	await _say_lines(Lines.L_ESCORT_DONE)
	man.walk_to(door, 2.0)
	woman.walk_to(door + Vector3(0.6, 0, 0), 2.0)
	await wait(2.2)
	_set_active(man, false)
	_set_active(woman, false)
	_esc_stage = "done"


## Откат во время перестрелки: пара снова в укрытии, засады — заново
## (их пересоздаёт _reset_active_encounters). На ходу пару не трогаем.
func _esc_reset() -> void:
	if _esc_stage == "wait":
		man.teleport($Marks/H1_Man.global_position)
		woman.teleport($Marks/H1_Woman.global_position)
		man.pose("crouch")
		woman.pose("crouch")


# ---------------- патрули ----------------

func _spawn_patrols() -> void:
	for p in _patrols:
		if is_instance_valid(p):
			p.queue_free()
	_patrols.clear()
	for route in $Patrols.get_children():
		var p := Patrol.new()
		p.level = self
		p.player = player
		p.lamp_range = float(route.get_meta("lamp_range", 13.0))
		p.lamp_half_angle = float(route.get_meta("lamp_half_angle", 21.0))
		p.name = "Patrol_" + route.name
		_runtime.add_child(p)
		p.setup_route(route)
		p.detected.connect(_on_detected)
		_patrols.append(p)


# =====================================================================
# Состояния города, бомбардировки
# =====================================================================

## Второе состояние: завалы, заграждения, патрули, прожектор, ночь.
## Включается ровно один раз.
func _set_city_state(s: int) -> void:
	if s != 2 or city_state == 2:
		return
	city_state = 2
	city_state_switches += 1
	_set_active(state2, true)
	searchlight.set_active(true)
	_set_active(partisan, false)
	if train.visible:
		_train_gone()
	_spawn_patrols()
	if _amb:
		_amb.stop()
	_amb = play_loop_2d("wind_night", -14.0)
	play_loop_3d("fire", $World/State2/Fire1, -4.0, 30.0)
	play_loop_3d("fire", $World/State2/Gate220, -10.0, 18.0)


func _apply_daylight(k: float) -> void:
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color(0.015, 0.02, 0.04).lerp(Color(0.42, 0.47, 0.52), k)
	sky.sky_horizon_color = Color(0.05, 0.06, 0.09).lerp(Color(0.68, 0.64, 0.58), k)
	sky.ground_horizon_color = Color(0.03, 0.03, 0.04).lerp(Color(0.5, 0.47, 0.43), k)
	sky.ground_bottom_color = Color(0.01, 0.01, 0.01).lerp(Color(0.2, 0.19, 0.18), k)
	sun.light_energy = lerpf(0.07, 1.1, k)
	sun.light_color = Color(0.55, 0.65, 0.95).lerp(Color(1.0, 0.86, 0.7), k)
	env.ambient_light_energy = lerpf(0.1, 0.7, k)
	env.fog_light_color = Color(0.03, 0.035, 0.05).lerp(Color(0.6, 0.6, 0.6), k)
	env.fog_density = lerpf(0.016, 0.006, k)
	for m in _facade_mats:
		(m as ShaderMaterial).set_shader_parameter("night", 1.0 - k)


func _collect_facades(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.material_override is ShaderMaterial:
			if not _facade_mats.has(c.material_override):
				_facade_mats.append(c.material_override)
		_collect_facades(c)


func _drone_start(at: Vector3) -> void:
	bomber.global_position = at
	if _drone == null or not is_instance_valid(_drone):
		_drone = AudioStreamPlayer3D.new()
		_drone.stream = Audio.get_sound("drone")
		_drone.max_distance = 600.0
		_drone.unit_size = 60.0
		_drone.attenuation_model = AudioStreamPlayer3D.ATTENUATION_LOGARITHMIC
		bomber.add_child(_drone)
	_drone.volume_db = -40.0
	_drone.play()
	var tw := create_tween()
	tw.tween_property(_drone, "volume_db", 4.0, 3.5)


func _drone_fade(dur: float) -> void:
	if _drone and is_instance_valid(_drone):
		var tw := create_tween()
		tw.tween_property(_drone, "volume_db", -60.0, dur)
		tw.tween_callback(_drone.stop)


## Пролёт самолёта по прямой. Возвращает сигнал окончания.
func _fly_plane(from: Vector3, to: Vector3, dur: float) -> Signal:
	bomber.visible = true
	bomber.global_position = from
	bomber.look_at(to, Vector3.UP)
	var tw := create_tween()
	tw.tween_property(bomber, "global_position", to, dur)
	tw.tween_callback(func() -> void: bomber.visible = false)
	return tw.finished


## Бомба: свист ~2.6 с, падение к цели, взрыв. cam — постановочная камера
## для тряски (null — трясётся камера игрока).
func _drop_bomb(from: Vector3, target: Vector3, cam: Camera3D) -> void:
	var bomb: Node3D = ($Protos/Bomb as Node3D).duplicate()
	bomb.visible = true
	_sfx_root.add_child(bomb)
	bomb.global_position = from
	play_3d("whistle", target + Vector3(0, 10, 0), 6.0, 300.0)
	var fall := func(t: float) -> void:
		var p := from.lerp(target, t)
		p.y = lerpf(from.y, target.y, t * t)
		var v := p - bomb.global_position
		bomb.global_position = p
		# Нос бомбы (−Z) — по направлению полёта.
		if v.length() > 0.001:
			var up := Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT
			bomb.global_basis = Basis.looking_at(v.normalized(), up)
	var tw := create_tween()
	tw.tween_method(fall, 0.0, 1.0, 2.6)
	await tw.finished
	bomb.queue_free()
	_explode(target)
	if cam:
		_shake_camera(cam, 1.0, 1.6)
	else:
		cam_rig.shake(1.6)


func _explode(pos: Vector3) -> void:
	play_3d("explosion", pos, 8.0, 400.0)
	play_3d("collapse", pos, 4.0, 200.0)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.65, 0.3)
	flash.light_energy = 40.0
	flash.omni_range = 60.0
	_sfx_root.add_child(flash)
	flash.global_position = pos + Vector3(0, 2, 0)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.9)
	tw.tween_callback(flash.queue_free)
	# Обломки.
	var deb := CPUParticles3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.6, 0.4, 0.5)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.35, 0.3, 0.27)
	dm.material = dmat
	deb.mesh = dm
	deb.amount = 70
	deb.lifetime = 3.0
	deb.one_shot = true
	deb.explosiveness = 0.95
	deb.direction = Vector3.UP
	deb.spread = 75.0
	deb.initial_velocity_min = 8.0
	deb.initial_velocity_max = 22.0
	deb.gravity = Vector3(0, -18, 0)
	deb.angular_velocity_min = -360.0
	deb.angular_velocity_max = 360.0
	deb.scale_amount_min = 0.5
	deb.scale_amount_max = 2.2
	_sfx_root.add_child(deb)
	deb.global_position = pos
	deb.emitting = true
	# Дым и пыль.
	var smoke := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.0
	sm.height = 4.0
	sm.radial_segments = 8
	sm.rings = 4
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color(0.45, 0.4, 0.36, 0.55)
	sm.material = smat
	smoke.mesh = sm
	smoke.amount = 40
	smoke.lifetime = 7.0
	smoke.one_shot = true
	smoke.explosiveness = 0.8
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 5.0
	smoke.direction = Vector3.UP
	smoke.spread = 60.0
	smoke.initial_velocity_min = 2.0
	smoke.initial_velocity_max = 6.0
	smoke.gravity = Vector3(0, 0.4, 0)
	smoke.damping_min = 1.0
	smoke.damping_max = 2.0
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.7, 0.4, 0.9))
	ramp.set_color(1, Color(0.4, 0.38, 0.36, 0.0))
	ramp.add_point(0.15, Color(0.5, 0.45, 0.4, 0.8))
	smoke.color_ramp = ramp
	_sfx_root.add_child(smoke)
	smoke.global_position = pos
	smoke.emitting = true
	var tc := create_tween()
	tc.tween_interval(9.0)
	tc.tween_callback(func() -> void:
		deb.queue_free()
		smoke.queue_free())


func _smoke_emitter(at: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	sm.radial_segments = 6
	sm.rings = 3
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color(0.3, 0.3, 0.3, 0.6)
	sm.material = smat
	p.mesh = sm
	p.amount = 24
	p.lifetime = 3.0
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, 0.5, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.35, 0.35, 0.35, 0.7))
	ramp.set_color(1, Color(0.3, 0.3, 0.3, 0.0))
	p.color_ramp = ramp
	at.add_child(p)
	p.emitting = true
	return p


## Обрушение здания: проседает и кренится, затем узел выключается
## (место занимает завал). Коллизия здания уходит вместе с ним.
func _collapse(b: Node3D, depth: float, dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(b, "position:y", b.position.y - depth, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(b, "rotation:z", deg_to_rad(randf_range(-6, 6)), dur)
	tw.parallel().tween_property(b, "rotation:x", deg_to_rad(randf_range(-4, 4)), dur)
	tw.tween_callback(func() -> void: _set_active(b, false))


func _knock_fence() -> void:
	var f := get_node_or_null("World/State2/Fence104") as Node3D
	if f == null or not f.visible:
		return
	var col := f.get_node("Col") as CollisionShape3D
	col.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(f, "rotation:z", deg_to_rad(84), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(f, "position:y", 0.2, 0.6)


## Безопасный триггер второй бомбы: игрок не может оказаться внутри завала.
func _keep_out_of_zone() -> void:
	var z := $Triggers/Z_Rubble2 as Area3D
	var p := player.global_position
	var inside := z.overlaps_body(player) or (p.x > 87.5 and p.x < 104.4 and absf(p.z) < 9.5)
	if inside:
		var m := $Marks/SafeBomb2 as Marker3D
		player.global_position = m.global_position
		player.velocity = Vector3.ZERO


func _shake_camera(cam: Camera3D, amount: float, dur: float) -> void:
	var tw := create_tween()
	var steps := int(dur / 0.05)
	for i in steps:
		var a := amount * (1.0 - float(i) / steps) * 0.25
		tw.tween_property(cam, "h_offset", randf_range(-a, a), 0.05)
		tw.parallel().tween_property(cam, "v_offset", randf_range(-a, a), 0.05)
	tw.tween_property(cam, "h_offset", 0.0, 0.05)
	tw.parallel().tween_property(cam, "v_offset", 0.0, 0.05)


# =====================================================================
# Звук и эффекты (используют персонажи)
# =====================================================================

func sound(nm: String) -> AudioStream:
	return Audio.get_sound(nm)


func play_2d(nm: String, vol := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = Audio.get_sound(nm)
	p.volume_db = vol
	_sfx_root.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


func play_3d(nm: String, pos: Vector3, vol := 0.0, max_d := 70.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = Audio.get_sound(nm)
	p.volume_db = vol
	p.max_distance = max_d
	p.unit_size = 8.0
	_sfx_root.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
	return p


func play_loop_2d(nm: String, vol := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = Audio.get_sound(nm)
	p.volume_db = vol
	_sfx_root.add_child(p)
	p.play()
	_loops.append(p)
	return p


func play_loop_3d(nm: String, parent: Node3D, vol := 0.0, max_d := 50.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = Audio.get_sound(nm)
	p.volume_db = vol
	p.max_distance = max_d
	p.unit_size = 6.0
	parent.add_child(p)
	p.play()
	_loops.append(p)
	return p


## Тишина: останавливает все звуки главы.
func silence_all() -> void:
	for p in find_children("*", "AudioStreamPlayer", true, false):
		(p as AudioStreamPlayer).stop()
	for p in find_children("*", "AudioStreamPlayer3D", true, false):
		(p as AudioStreamPlayer3D).stop()


func fire_final_shot() -> void:
	final_shot_time = play_time
	play_2d("pistol_final", 4.0)


func spawn_tracer(a: Vector3, b: Vector3, color := Color(1.0, 0.92, 0.65)) -> void:
	var len := a.distance_to(b)
	if len < 0.1:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, len)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sfx_root.add_child(mi)
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.09)
	tw.tween_callback(mi.queue_free)


func muzzle_flash(pos: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 3.0
	l.omni_range = 5.0
	_sfx_root.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(l.queue_free)


func spawn_impact(pos: Vector3, _normal: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.12)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.9, 0.85, 0.7)
	mi.material_override = m
	_sfx_root.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(mi.queue_free)


func hit_marker(_head: bool) -> void:
	play_2d("qte_tick", -18.0)


# =====================================================================
# Служебное
# =====================================================================

func _set_active(n: Node, on: bool) -> void:
	n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if n is Node3D:
		(n as Node3D).visible = on


func _exit_tree() -> void:
	silence_all()
	_mouse_wanted = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Отладка/проверки: убить всех живых противников.
func debug_kill_all() -> void:
	for e in _runtime.get_children():
		if e.has_method("take_damage") and e.has_method("is_dead") and not e.is_dead():
			if e.get_script() == Enemy:
				e.take_damage(9999.0, null)


## Отладка/проверки: поставить игрока на маркер/точку.
func debug_teleport(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
