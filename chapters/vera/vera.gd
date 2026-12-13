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
const Enemy := preload("res://chapters/vera/scripts/enemy.gd")
const Patrol := preload("res://chapters/vera/scripts/patrol.gd")
const Detect := preload("res://chapters/vera/scripts/detect.gd")
const AsciiBarrier := preload("res://chapters/vera/scripts/ascii_barrier.gd")
const MeshCollision := preload("res://chapters/vera/scripts/mesh_collision.gd")
const TwoSided := preload("res://chapters/vera/scripts/two_sided.gd")
const WarFX := preload("res://chapters/vera/scripts/war_fx.gd")
## Огонь в бочках — костёр из набора Emberset, взрыв бомб — VFX Forge.
const BarrelFireFX := preload("res://vfx_baked/emberset/addons/emberset/effects/fire/campfire.tscn")
const ForgeExplosion := preload("res://addons/vfx_forge/effects/explosion/effect.gd")

## Длительность обороны блокпоста (сек), 30–60.
@export_range(30.0, 60.0, 1.0) var defense_duration := 45.0
## Отладка: начать с раздела (имя из ORDER), пусто — с начала.
@export var start_section := ""
@export var skip_title := false
## Модели на замену фигурам-заглушкам (корень сцены — ступни, перёд -Z).
@export var soldier_visual: PackedScene
@export var patrol_visual: PackedScene
## Пауза между гранатами партизана у железной дороги, сек (мин, макс).
@export var grenade_interval := Vector2(12.0, 17.0)
## С какого расстояния до выхода из переулка начинается вторая бомбёжка, м.
@export var bomb2_trigger_dist := 13.0
## Внезапные обстрелы (только звук и тряска): пауза между сериями, сек.
@export var shelling_interval := Vector2(35.0, 70.0)
@export var shelling_enabled := true
## Пауза между сиренами воздушной тревоги за кварталами, сек.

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
var war_fx: WarFX            ## дым, пепел, пожары, зарницы (scripts/war_fx.gd)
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
# Стабильные ключи не зависят от временных имён экземпляров и порядка shuffle.
var _defeated := {}
var _saved_section := ""
var _patrols: Array = []
var _interact := {}
var _interacted := ""
var _interact_current := ""
var _respawning := false
var _alarm_running := false
@onready var mix: Node3D = $Soundscape
var _sfx_root: Node3D
var _runtime: Node3D
var _facade_mats: Array = []
var _mouse_wanted := false
var _running := false

var _def := {}
var _def_enemies: Array = []
var _partisan_t := 0.0
var _partisan_side := false
var _grenade_at := Vector3.ZERO
var _grenades: Array = []
var grenades_thrown := 0
var grenade_kills := 0

var _esc_stage := ""

var _r1_active := false


# =====================================================================
# Запуск
# =====================================================================

var _collision_ready := false


func prepare_collision(clock: SceneTree = null) -> void:
	await MeshCollision.apply($World, clock)
	await MeshCollision.apply($Train, clock)
	MeshCollision.add_lamp_posts($World)
	if clock:
		await MeshCollision.warm_shapes(self, clock)
	_collision_ready = true


func _ready() -> void:
	hud.mix = mix
	_car_power(false)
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
	_setup_decal_layers()
	_set_active(state2, false)
	_set_active(rubble2, false)
	_set_active(bomb2_safety, false)
	# Невидимые стены → ASCII-барьеры, как граница «НИТЬ» у Евфросинии.
	# Барьер второй бомбёжки больше не используется (стена посреди проспекта).
	AsciiBarrier.dress_all($World/Boundary.get_children())
	for face: MeshInstance3D in $World/Boundary.find_children("Face*", "MeshInstance3D", true, false):
		_barrier_materials.append(face.material_override)
	if not _collision_ready:
		prepare_collision()
	war_fx = WarFX.new()
	war_fx.name = "WarFX"
	war_fx.level = self
	add_child(war_fx)
	TwoSided.watch(self)
	_light_barrels()
	# ОТЛАДКА: клавиши 1–9 и 0 — удалить эти 3 строки перед финальной сборкой.
	var dbg: Node = load("res://chapters/vera/scripts/debug_keys.gd").new()
	dbg.set("level", self); add_child(dbg)
	# Партизан с самого начала сидит с гранатой за мешками у блокпоста —
	# там, откуда потом кидает.
	_add_player_cover()
	partisan.crouch_speed = 1.6
	partisan.set_always_crouch(true)
	partisan.visual.throw_released.connect(_on_grenade_released)
	partisan.face_point(Vector3(40, 0, -4))
	searchlight.level = self
	searchlight.player = player
	searchlight.detected.connect(_on_detected)
	_interact = {
		"escort": {"node": man, "radius": 2.6, "hint": Lines.HINT_ESCORT, "enabled": false},
		"contact": {"node": contact, "radius": 2.6, "hint": Lines.HINT_HANDOVER, "enabled": false},
		"car": {"node": $Marks/CarDoor, "radius": 2.0, "hint": Lines.HINT_CAR, "enabled": false},
	}
	_apply_daylight(1.0)
	hud.fade_to(1.0, 0.0)
	hud.set_suspicion(0.0)
	call_deferred("_begin")


func _begin() -> void:
	var resume := Game.take_resume(&"vera")
	start_section = resume.get("section", start_section)
	if resume.get("defeated") is Dictionary:
		_defeated = resume["defeated"].duplicate()
	var idx := maxi(0, ORDER.find(start_section)) if start_section != "" else 0
	mix.start_city()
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
		_saved_section = nm
		_save_progress()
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
		_truck_wrecked()
		mix.loop_at("fire", $World/Rubble2Group/Fire2, -6, 26)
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
	hud.fade_to(0.0, 0.0)
	if not skip_title:
		hud.set_hud_visible(false)
		var veil := get_tree().root.get_node_or_null("VeraReveal")
		if not veil:
			veil = preload("res://chapters/transitions/vera_reveal.gd").new()
			add_child(veil)
		await veil.reveal()
		hud.set_hud_visible(true)
		hud.announce_location()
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
	_dialog_epoch += 1
	hud.clear_subtitle()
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
	_partisan_leave()


## Прощание: партизан встаёт, отдаёт честь и убегает за дома.
func _partisan_leave() -> void:
	partisan.stop()
	partisan.face_point(player.global_position)
	partisan.pose("farewell")
	await partisan.visual.farewell_done
	partisan.set_always_crouch(false)
	partisan.walk_path([Vector3(72, 0, -4), Vector3(80, 0, -12), Vector3(80, 0, -36)], 3.7)
	await partisan.arrived
	_set_active.call_deferred(partisan, false)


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
	_fade_sky(0.66, 14.0)
	hud.set_objective(Lines.OBJ_TO_CONTACT)
	hud.set_marker($Marks/Contact.global_position + Vector3(0, 1.8, 0))
	# Пока гражданские уходят, игрок может пересечь всю зону до начала раздела.
	# Единый выход из цикла исключает двойной запуск. play_time стоит на паузе.
	var deadline := play_time + 4.0
	while _respawning or (not $Triggers/T_E3.overlaps_body(player) and play_time < deadline):
		await _tick
	_set_checkpoint("CP_E3")
	_spawn_encounter("E3")
	await _wait_cleared("E3")
	_set_checkpoint("CP_B")
	hud.set_objective(Lines.OBJ_HANDOVER)
	await _wait_interact("contact")


func _s_contact() -> void:
	section = "contact"
	play_2d("paper_pass", -10)
	player.control = false
	hud.hide_hint()
	hud.set_marker(null)
	contact.face_point(player.global_position)
	await _say_lines(Lines.L_CONTACT)
	# Отдаёт честь и убегает (когда бежать, решает клип модели).
	contact.pose("salute")
	await contact.visual.farewell_done
	contact.arrived.connect(_set_active.bind(contact, false), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	# За угол, в проход между домами: на глазах у Веры он не исчезает.
	contact.walk_path([$Marks/ContactExit.global_position, Vector3(254, 0, 7), Vector3(254, 0, 13.5)], 3.75)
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
	var from := Vector3(52, 50, -24)
	var to := Vector3(337, 50, 44)
	bomber.global_position = from
	_fade_sky(0.0, 19.0)
	await wait(1.5)
	_say_lines(Lines.L_BOMB_1)
	await _fly_plane(from, to, 15.0, 6.0, $Marks/Bomb1Target.global_position)
	_light_blast = true
	await _drop_bomb(bomber.to_global(Vector3(0, -1.72, 0)), $Marks/Bomb1Target.global_position, cutscene_cam)
	_light_blast = false
	# Дом не падает на глазах: пыль на миг закрывает его целиком (и завал перед
	# ним), и под ней дом сразу меняется на развалины.
	_dust(BOMB1_DUST)
	await wait(0.45)
	_set_active($World/Buildings/Target1, false)
	_set_city_state(2)
	await wait(3.75)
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
	_say_lines(Lines.L_AFTER_BOMB_1 + Lines.L_HEADSHOT)
	hud.show_controls(Lines.HINT_HEADSHOT, 9.0)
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
	# Налёт начинается, когда Вера только подходит к выходу на проспект:
	# самолёт уже летит, дом рушится у неё на глазах, а не под ногами.
	var exit_p: Vector3 = ($Marks/LaneExit as Node3D).global_position
	var trig := $Triggers/T_Bomb2 as Area3D
	while player.global_position.distance_to(exit_p) > bomb2_trigger_dist and not trig.overlaps_body(player):
		await _tick


func _s_bomb2() -> void:
	section = "bomb2"
	hud.set_objective(Lines.OBJ_AVENUE)
	hud.set_marker(null)
	# Без барьеров и телепортов: самолёт уже над кварталом, бомба падает,
	# пока Вера ещё выходит из переулка.
	player.invulnerable = true
	var from := Vector3(30, 38, 24)
	var to := Vector3(250, 38, -10)
	bomber.global_position = from
	_say_lines([Lines.L_BOMB_2])
	await _fly_plane(from, to, 11.0, 2.6, $Marks/Bomb2Target.global_position)
	await _drop_bomb(bomber.to_global(Vector3(0, -1.72, 0)), $Marks/Bomb2Target.global_position, null)
	_dust(BOMB2_DUST)
	_flip_truck()
	await wait(0.45)
	_set_active($World/Buildings/Target2, false)
	_show_rubble_safely()
	mix.loop_at("fire", $World/Rubble2Group/Fire2, -6, 26)
	player.invulnerable = false
	# Чекпоинт проспекта — только когда дом уже рухнул.
	_set_checkpoint("CP_Avenue")
	await wait(1.2)
	_say_lines([Lines.L_AFTER_BOMB_2])
	hud.set_objective(Lines.OBJ_DETOUR_2)
	hud.set_marker($Marks/FenceSpot.global_position)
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
	_dialog_epoch += 1
	hud.clear_subtitle()
	car_triggered = true
	player.control = false
	player.invulnerable = true
	hud.hide_hint()
	hud.set_marker(null)
	silence_all()
	mix.active = false
	hud.set_hud_visible(false)
	_car_sounds()
	await hud.blackout()


func _car_sounds() -> void:
	await wait(1.0)
	var impact := AudioStreamPlayer.new()
	impact.stream = mix.pick("thud")
	impact.bus = mix.bus
	impact.volume_db = -6.0 + mix.gain("thud")
	mix.add_child(impact)
	impact.finished.connect(impact.queue_free)
	impact.play()
	var reaction := AudioStreamPlayer.new()
	reaction.stream = mix.pick("hurt")
	reaction.bus = mix.bus
	reaction.volume_db = -24.0 + mix.gain("hurt")
	mix.add_child(reaction)
	reaction.finished.connect(reaction.queue_free)
	reaction.create_tween().tween_interval(0.5).finished.connect(reaction.play)


const MARINA := "res://chapters/marina/marina.tscn"
var handoff: Node
var stage: Node3D
var _debug_final := false


func _s_interro() -> void:
	section = "interro"
	silence_all()
	mix.active = false
	_mouse_wanted = false
	set_process_input(false)
	set_process_unhandled_input(false)
	set_physics_process(false)
	_dialog_epoch += 1
	hud.clear_subtitle()
	# Отдельная сцена владеет своей камерой, окружением, HUD и вводом.
	for child in get_children():
		child.process_mode = Node.PROCESS_MODE_DISABLED
		if child is Node3D:
			child.hide()
	for layer in find_children("*", "CanvasLayer", true, false):
		layer.hide()
	$WorldEnvironment.environment = null
	stage = preload("res://characters/interrogation/game/interrogation_game.tscn").instantiate()
	stage.bank = mix
	stage.sound_enabled = true
	if OS.is_debug_build() and _debug_final:
		stage.debug_start = 4 # Shot
	interrogation = stage.get_node("Interrogation")
	add_child(stage)
	if get_tree().current_scene == self:
		handoff = preload("res://chapters/transitions/chapter_handoff.gd").new()
		add_child(handoff)
		handoff.prepare(MARINA, preload("res://chapters/marina/marina.gd").station_shell)
		_retire_city()
	await stage.finished
	_finish()


# После входа в допрос возврата на улицу нет. Освобождаем скрытый город
# небольшими частями, пока работает отдельная сцена со своей камерой.
func _retire_city() -> void:
	for group in $World.get_children():
		for child in group.get_children():
			if not is_inside_tree():
				return
			child.queue_free()
			await Game.frame()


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
	if handoff and is_inside_tree():
		handoff.advance(MARINA)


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


var _dialog_epoch := 0


func _say_lines(arr: Array, automatic := false) -> void:
	if automatic and hud.waiting_next:
		return
	_dialog_epoch += 1
	var epoch := _dialog_epoch
	for l in arr:
		if epoch != _dialog_epoch:
			return
		await hud.say(l[0], l[1], l[2], automatic)


func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_END and get_tree().current_scene == self:
		get_viewport().set_input_as_handled()
		set_process_input(false)
		_debug_restart_at_final.call_deferred()
		return
	if _interact_current.is_empty() and Game.is_next(event) and hud.skip():
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and _mouse_wanted \
			and not hud.waiting_next and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _debug_restart_at_final() -> void:
	# Новый экземпляр отменяет ожидания и таймеры текущей сюжетной ветки.
	var chapter := (load(scene_file_path) as PackedScene).instantiate()
	chapter.start_section = "interro"
	chapter._debug_final = true
	if get_tree().change_scene_to_node(chapter) != OK:
		chapter.free()
		set_process_input(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ona_interact"):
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
	if section == "interro":
		return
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
	if _running:
		mix.update_city(delta, sus)


func _physics_process(delta: float) -> void:
	_shelling_tick(delta)
	for ally in [partisan, man, woman, contact]:
		mix.footsteps(ally, "ally")
	_defense_tick(delta)
	_escort_tick(delta)
	_r1_tick()
	_reinforce_tick()
	for nm in _encounters:
		var e: Dictionary = _encounters[nm]
		if e["active"] and not e["cleared"] and int(e.get("waves", 0)) <= 0 and _all_dead(e["enemies"]):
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
		play_2d("checkpoint", -18)
		hud.notice(Lines.CHECKPOINT, 1.0, Color(0.7, 0.68, 0.6))


func _on_player_died() -> void:
	if _respawning or story_done:
		return
	_respawning = true
	deaths += 1
	hud.notice(Lines.DEAD, 1.8, Color(0.86, 0.3, 0.22))
	await wait(1.8)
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

func _save_progress() -> void:
	if not _saved_section.is_empty() and not story_done:
		Game.save_point(&"vera", {"section": _saved_section, "defeated": _defeated})


func _remember_defeat(_actor: Node, key: String) -> void:
	if not _defeated.has(key):
		_defeated[key] = true
		_save_progress()


func _spawn_encounter(nm: String, activate := true) -> void:
	if _encounters.has(nm) and _encounters[nm]["cleared"]:
		return
	_free_enemies(nm)
	var list: Array = []
	for s in get_node("Encounters/" + nm).get_children():
		var key := "%s/base/%s" % [nm, s.name]
		if _defeated.has(key):
			continue
		var actor := _make_enemy((s as Node3D).global_position, _spawn_points(s, "C"), nm, activate,
			_spawn_points(s, "V"))
		actor.died.connect(_remember_defeat.bind(key))
		list.append(actor)
	_encounters[nm] = {"enemies": list, "active": true, "cleared": false, "auto": activate,
		"waves": int(REINFORCE.get(nm, 0)), "reinforced": 0}
	if activate:
		_taunt(list, Lines.L_TAUNTS)


## Выбегая из переулков, немцы выкрикивают гадости: один-два из группы,
## с паузой. Фразы не повторяются, пока не прозвучат все.
const TAUNT_FIRST := Vector2(0.4, 1.0)
const TAUNT_NEXT := Vector2(2.8, 3.8)
var taunts := 0
var _taunt_bags := {}


func _taunt(squad: Array, lines: Array) -> void:
	var men := squad.duplicate()
	for i in mini(men.size(), 2):
		var gap := TAUNT_FIRST if i == 0 else TAUNT_NEXT
		await wait(randf_range(gap.x, gap.y))
		while _respawning:
			await _tick
		var alive := men.filter(func(e) -> bool: return is_instance_valid(e) and not e.is_dead())
		if alive.is_empty() or story_done:
			return
		var bag: Array = _taunt_bags.get_or_add(lines, [])
		if bag.is_empty():
			bag.append_array(lines)
			bag.shuffle()
		var line: Array = bag.pop_back()
		taunts += 1
		hud.bark(line[0], line[1])


## Подкрепления: когда в стычке остаётся один живой, из тех же точек
## подбегает ещё волна (столько раз, сколько указано). Стычки дольше.
const REINFORCE := {"E1": 1, "E2": 1, "E3": 1, "EA2": 1, "EA3": 1}
var reinforcements := 0


func _reinforce_tick() -> void:
	if _respawning:
		return
	for nm in _encounters:
		var e: Dictionary = _encounters[nm]
		if not e["active"] or e["cleared"] or not e["auto"] or int(e.get("waves", 0)) <= 0:
			continue
		var alive := 0
		for en in e["enemies"]:
			if is_instance_valid(en) and not en.is_dead():
				alive += 1
		if alive > 1:
			continue
		e["waves"] = int(e["waves"]) - 1
		e["reinforced"] = int(e["reinforced"]) + 1
		reinforcements += 1
		var spawns := get_node("Encounters/" + nm).get_children()
		spawns.shuffle()
		var n := mini(spawns.size(), 3 if spawns.size() >= 3 else 2)
		var squad: Array = []
		for i in n:
			var sp := spawns[i] as Node3D
			# Подкрепление появляется глубже в том же переулке.
			var exits := _spawn_points(sp, "V")
			var back := sp.global_position + Vector3(0, 0, signf(sp.global_position.z) * 3.0)
			var key := "%s/reinforce/%d/%d" % [nm, e["reinforced"], i]
			if _defeated.has(key):
				continue
			var actor := _make_enemy(back, _spawn_points(sp, "C", 0.4), nm, true, exits)
			actor.died.connect(_remember_defeat.bind(key))
			squad.append(actor)
		if squad.is_empty():
			continue
		e["enemies"].append_array(squad)
		_taunt(squad, Lines.L_TAUNTS)
		if nm.begins_with("EA") or randf() < 0.6:
			_say_lines([Lines.L_REINFORCE.pick_random()], true)


## Немцы появляются только в переулках. У точки S* дети V* — выход на проспект
## (по порядку), C* — укрытия от дальнего к ближнему. spread — разброс, м.
func _spawn_points(spawn: Node, kind: String, spread := 0.0) -> Array:
	var out: Array = []
	for c in spawn.get_children():
		if c.name.begins_with(kind):
			out.append((c as Node3D).global_position
				+ Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread)))
	return out


func _make_enemy(pos: Vector3, covers: Array, group: String, activate: bool, exits: Array = []) -> Node:
	var en := Enemy.new()
	en.level = self
	en.player = player
	en.group_id = group
	en.covers = covers
	en.exits = exits
	_runtime.add_child(en)
	en.global_position = pos
	if not (exits + covers).is_empty():
		var d: Vector3 = (exits + covers)[0] - pos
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
	var woken: Array = []
	for e in _encounters["R1"]["enemies"]:
		if not is_instance_valid(e) or e.is_dead():
			continue
		if not _r1_active and e.global_position.distance_to(player.global_position) < 20.0:
			_r1_active = true
		if _r1_active and e.state == Enemy.IDLE:
			e.activate()
			woken.append(e)
	if not woken.is_empty():
		_taunt(woken, Lines.L_TAUNTS)


# ---------------- оборона блокпоста ----------------

## Второе место партизана за мешками относительно PartisanHide.
const PARTISAN_SHIFT := Vector3(0, 0, -2.4)


func _start_defense() -> void:
	if defense_runs > 0:
		return
	defense_runs += 1
	_def = {"active": true, "t": 0.0, "wave_t": 1.0, "time_up": false, "done": false,
		"said_mid": false, "said_end": false, "wave": 0}
	partisan.teleport($Marks/PartisanHide.global_position)
	partisan.face_point(Vector3(40, 0, 0))
	partisan.set_always_crouch(true)
	partisan.pose("crouch")
	_partisan_t = 2.5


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
	_partisan_side = false
	partisan.teleport($Marks/PartisanHide.global_position)
	partisan.pose("crouch")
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
		if _def["wave_t"] <= 0.0 and alive < 7:
			_spawn_wave()
			_def["wave_t"] = 7.0
		if _def["t"] >= defense_duration * 0.5 and not _def["said_mid"]:
			_def["said_mid"] = true
			_say_lines([Lines.L_DEFEND_MID], true)
		var left := maxf(0.0, defense_duration - _def["t"])
		hud.set_objective("%s — %d с" % [Lines.OBJ_DEFEND, int(ceil(left))])
		if _def["t"] >= defense_duration:
			_def["time_up"] = true
			hud.set_objective(Lines.OBJ_DEFEND_CLEAR)
			if not _def["said_end"]:
				_def["said_end"] = true
				_say_lines([Lines.L_DEFEND_END], true)
	else:
		hud.set_objective("%s: %d" % [Lines.OBJ_DEFEND_CLEAR, alive])
		if alive == 0:
			_def["active"] = false
			_def["done"] = true
	# Партизан помогает гранатами: кидает в противников за укрытиями.
	_partisan_t -= delta
	if _partisan_t <= 0.0 and not partisan.visual.busy():
		_partisan_t = randf_range(grenade_interval.x, grenade_interval.y)
		var best := _grenade_target()
		if best:
			_throw_grenade(best.global_position)


## Противник, рядом с которым больше всего своих, — туда и граната.
func _grenade_target() -> Node3D:
	var best: Node3D = null
	var best_n := 0
	for e in _def_enemies:
		if not is_instance_valid(e) or e.is_dead():
			continue
		var d: float = (e as Node3D).global_position.distance_to(partisan.global_position)
		if d < 8.0 or d > 34.0 or (e as Node3D).global_position.distance_to(player.global_position) < 7.0:
			continue
		var n := 0
		for o in _def_enemies:
			if is_instance_valid(o) and not o.is_dead() and (o as Node3D).global_position.distance_to((e as Node3D).global_position) < 5.0:
				n += 1
		if n > best_n:
			best_n = n
			best = e
	return best


## Партизан замахивается; граната вылетит, когда клип броска дойдёт до
## момента отпускания (сигнал throw_released модели).
func _throw_grenade(target: Vector3) -> void:
	_grenade_at = target
	partisan.stop()
	partisan.face_point(target)
	partisan.pose("throw")


## Граната покинула руку: полёт по дуге из кисти, падение, взрыв.
## Цель за время замаха могла уйти или погибнуть — выбирается заново.
func _on_grenade_released(at: Transform3D) -> void:
	if not _def.get("active", false) or _respawning:
		return
	var best := _grenade_target()
	var target := best.global_position if best else _grenade_at
	if target.distance_to(player.global_position) < 5.0:
		return
	grenades_thrown += 1
	var g: Node3D = ($Protos/Grenade as Node3D).duplicate()
	g.visible = true
	_sfx_root.add_child(g)
	_grenades.append(g)
	var from := at.origin
	var held := at.basis.orthonormalized()
	var to := target + Vector3(randf_range(-1.0, 1.0), 0.05, randf_range(-1.0, 1.0))
	var dist := from.distance_to(to)
	var flight := clampf(dist / 14.0, 0.7, 1.6)
	var peak := 2.0 + dist * 0.22
	# Кувыркается через голову вдоль полёта и ложится на землю плашмя.
	var axis := Vector3(to.x - from.x, 0, to.z - from.z).normalized().cross(Vector3.UP)
	var arc := func(t: float) -> void:
		if not is_instance_valid(g):
			return
		var p := from.lerp(to, t)
		p.y += sin(t * PI) * peak
		g.global_transform = Transform3D(Basis(axis, -t * 13.0) * held, p)
	var tw := create_tween()
	tw.tween_method(arc, 0.0, 1.0, flight)
	_partisan_shift()
	await tw.finished
	if is_instance_valid(g):
		var flat := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		g.global_transform = Transform3D(flat, to)
	await wait(0.7)
	if not is_instance_valid(g):
		return
	var pos := g.global_position
	g.queue_free()
	_grenades.erase(g)
	_grenade_blast(pos)


## После броска партизан гуськом меняет место за теми же мешками.
func _partisan_shift() -> void:
	await wait(3.2)
	if not _def.get("active", false) or _respawning or partisan.visual.busy():
		return
	var home: Vector3 = $Marks/PartisanHide.global_position
	_partisan_side = not _partisan_side
	partisan.walk_to(home + (PARTISAN_SHIFT if _partisan_side else Vector3.ZERO))


## Взрыв гранаты из VFX Forge: огонь, дым, осколки и небольшая волна по земле.
func _grenade_blast(pos: Vector3) -> void:
	play_3d("grenade_blast", pos, -2.0, 140.0)
	_forge_explosion(Vector3(pos.x, 0.02, pos.z), 1.1, 1.5, 0.75)
	for e in _def_enemies:
		if is_instance_valid(e) and not e.is_dead():
			var d: float = (e as Node3D).global_position.distance_to(pos)
			if d < 5.5:
				e.take_damage(150.0 * (1.0 - d / 6.0), partisan, pos)
				if e.is_dead():
					grenade_kills += 1
	var far := player.global_position.distance_to(pos)
	if far < 30.0:
		cam_rig.shake(lerpf(0.65, 0.15, far / 30.0))


const COVER_INSIDE := 1.15     ## от середины стенки до бойца внутри угла
const COVER_OUTSIDE := 1.55    ## то же с лицевой стороны, за ящиками


## Свободное укрытие для перебежки врага: за мешками/машинами/танком со стороны,
## противоположной Вере. null — подходящего рядом нет.
func cover_spot_for(who: Node3D) -> Variant:
	var me := who.global_position
	var pp := player.global_position
	var taken: Array = []
	for e in _runtime.get_children():
		if e != who and e.get_script() == Enemy and not e.is_dead():
			taken.append(e.global_position)
			taken.append(e.claimed_spot())
	var space := get_world_3d().direct_space_state
	var found: Array = []
	for b in $World.find_children("*", "StaticBody3D", true, false):
		if not String(b.get_meta("model", "")) in COVER_MODELS or not b.has_meta("col_size") \
				or not (b as Node3D).is_visible_in_tree():
			continue
		var c: Vector3 = (b as Node3D).global_position
		c.y = me.y
		if c.distance_to(me) > 18.0:
			continue
		var away := Vector3(c.x - pp.x, 0, c.z - pp.z).normalized()
		var sz: Vector3 = b.get_meta("col_size")
		var bx: Basis = (b as Node3D).global_basis
		var spot: Vector3
		if String(b.get_meta("model")) == "Мешки":
			# Укрепление уголком: длинная стенка вдоль X, лицо — к +Z (ящики),
			# защитник — внутри угла, с −Z. Торцом к Вере — не прикроет.
			var back := -bx.z.normalized()
			if absf(away.dot(back)) < 0.5:
				continue
			spot = c + back * (COVER_INSIDE if away.dot(back) > 0.0 else -COVER_OUTSIDE)
		else:
			var ext := absf(away.dot(bx.x.normalized())) * sz.x * 0.5 + absf(away.dot(bx.z.normalized())) * sz.z * 0.5
			spot = c + away * (ext + 0.55)
		var d := spot.distance_to(me)
		var dp := spot.distance_to(pp)
		if d < 2.5 or d > 15.0 or dp < 8.0 or dp > 40.0 or absf(spot.z) > 27.0:
			continue
		var busy := false
		for t in taken:
			if (t as Vector3).distance_to(spot) < 1.8:
				busy = true
				break
		if busy:
			continue
		# Дорога туда свободна на уровне груди (стены и дома не обойти напрямик),
		# и поверх укрытия можно стрелять стоя.
		var q := PhysicsRayQueryParameters3D.create(me + Vector3(0, 1.45, 0), spot + Vector3(0, 1.45, 0), Detect.L_WORLD)
		var over := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.4, 0), spot - away * 3.0 + Vector3(0, 1.4, 0), Detect.L_WORLD)
		var room := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.36
		room.shape = ball
		room.collision_mask = Detect.L_WORLD
		room.transform.origin = spot + Vector3(0, 0.7, 0)
		if space.intersect_ray(q).is_empty() and space.intersect_ray(over).is_empty() \
				and space.intersect_shape(room, 1).is_empty():
			found.append(spot)
	if found.is_empty():
		return null
	return found[randi() % found.size()]


func _spawn_wave() -> void:
	var spawns := get_node("Encounters/Defense").get_children()
	spawns.shuffle()
	var n := 3 + (1 if _def["wave"] % 2 == 1 else 0)
	_def["wave"] += 1
	var squad: Array = []
	for i in mini(n, spawns.size()):
		var s: Node3D = spawns[i]
		var key := "Defense/%d/%d" % [_def["wave"], i]
		if _defeated.has(key):
			continue
		var actor := _make_enemy(s.global_position, _spawn_points(s, "C", 0.25), "Defense", true,
			_spawn_points(s, "V"))
		actor.died.connect(_remember_defeat.bind(key))
		squad.append(actor)
	_def_enemies.append_array(squad)
	_taunt(squad, Lines.L_TAUNTS_TRAIN if int(_def["wave"]) % 2 == 1 else Lines.L_TAUNTS)


# ---------------- поезд ----------------

func _depart_train() -> void:
	if train_departures > 0:
		return
	train_departures += 1
	mix.depart_train()
	var loco := train.get_node("Loco") as Node3D
	play_3d("train_horn", loco.global_position + Vector3(0, 3, 0), -2.0, 150.0)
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
		if is_instance_valid(smoke):
			smoke.emitting = false
		_train_gone())


func _train_gone() -> void:
	mix.stop_train()
	_set_active(train, false)


# ---------------- сопровождение ----------------

## Сопровождение: пара прячется у дверей, пока Вера не перебьёт всех
## (две группы: EA2 сразу, EA3 — когда от EA2 остаётся один), потом идёт
## по точкам A2 → A3 → A4 и заходит в подвал у аптеки. Идёт, только пока
## Вера рядом; отошла — оба останавливаются, смотрят на неё и зовут.
const ESC_STOPS := ["A2", "A3", "A4"]
## Полоса тротуара, по которой идёт пара (проверена: препятствий нет).
const ESC_LANE_Z := -8.15
const ESC_SPEED := 2.4        ## чуть медленнее шага Веры
const ESC_SLOW := 1.4        ## шаг, когда Вера поодаль
const ESC_NEAR := 5.0        ## ближе — идут полным шагом, м
const ESC_STOP := 10.0       ## дальше — останавливаются
const ESC_RESUME := 7.0      ## подошла на столько — идут дальше
const ESC_CALL_GAP := 6.5    ## пауза между призывами, с
var _esc_waiting := false
var _esc_call_t := 0.0
var _esc_call_i := 0
var _esc_ea3 := false


func _esc_begin() -> void:
	_esc_ea3 = false
	_spawn_encounter("EA2")
	_say_lines([Lines.L_ESCORT_A2], true)
	_esc_hide()
	hud.set_objective(Lines.OBJ_ESCORT_FIGHT)
	_esc_stage = "wait"


var _esc_hide_pos: Array = []   # [мужчина, женщина]
var _esc_hide_face := Vector3.ZERO


## Пара садится за своё укрытие (Мешки_Esc_Pair) — точки заданы метками,
## путь туда — фиксированный.
func _esc_hide() -> void:
	_esc_hide_pos = [$Marks/H1_Man.global_position, $Marks/H1_Woman.global_position]
	_esc_hide_face = _esc_hide_pos[0] + Vector3(10, 0, 0)
	for a in [man, woman]:
		a.crouch_speed = 1.6
		a.slow_end = 0.0
		a.sneak_end = 1.5
	man.walk_path([_esc_hide_pos[0]], 4.2)
	woman.walk_path([Vector3(127.5, 0, -7.6), _esc_hide_pos[1]], 4.2)
	_crouch_on_arrival(man)
	_crouch_on_arrival(woman)


const COVER_MODELS := ["Мешки", "Завал", "Грузовик", "Машина", "Танк_PzIV", "Танк_Т34"]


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
				_say_lines([Lines.L_ESCORT_A3], true)
			if _esc_ea3 and _enc_cleared("EA2") and _enc_cleared("EA3"):
				_set_checkpoint("CP_EscortA3")
				_say_lines([Lines.L_ESCORT_CLEAR])
				man.pose("stand")
				woman.pose("stand")
				_esc_walk()
				hud.set_objective(Lines.OBJ_ESCORT)
				hud.set_marker($Marks/A4.global_position + Vector3(0, 1.8, 0))
				_esc_stage = "walk"
				_esc_waiting = false
				# Первый призыв — не поверх реплики Веры.
				_esc_call_t = 2.8
		"walk":
			_esc_follow(delta)
			var target: Vector3 = $Marks/A4.global_position
			var flat := Vector2(target.x - man.global_position.x, target.z - man.global_position.z)
			if flat.length() < 0.7 and not woman.is_moving():
				man.stop()
				woman.stop()
				hud.set_marker(null)
				_esc_stage = "enter"
				_esc_enter()


func _flat_dist(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


## Пара держится Веры: рядом — идёт, поодаль — сбавляет шаг, далеко — ждёт.
func _esc_follow(delta: float) -> void:
	var dist := minf(_flat_dist(man, player), _flat_dist(woman, player))
	_esc_call_t = maxf(0.0, _esc_call_t - delta)
	if _esc_waiting and dist < ESC_RESUME:
		_esc_waiting = false
		hud.set_objective(Lines.OBJ_ESCORT)
		hud.set_marker($Marks/A4.global_position + Vector3(0, 1.8, 0))
		if not hud.waiting_next:
			_say_lines([Lines.L_ESCORT_GO.pick_random()])
		_esc_call_t = 2.5
	elif not _esc_waiting and dist > ESC_STOP:
		_esc_waiting = true
		hud.set_objective(Lines.OBJ_ESCORT_BACK)
	if _esc_waiting:
		hud.set_marker(man.global_position + Vector3(0, 1.8, 0))
		if _esc_call_t <= 0.0:
			_esc_call_t = ESC_CALL_GAP
			if not hud.waiting_next:
				_say_lines([Lines.L_ESCORT_CALL[_esc_call_i % Lines.L_ESCORT_CALL.size()]])
			_esc_call_i += 1
	# У самого темпа тоже есть запас, чтобы не дёргались между шагом и бегом.
	var pace: float = man.speed
	if dist < ESC_NEAR:
		pace = ESC_SPEED
	elif dist > ESC_NEAR + 1.5:
		pace = ESC_SLOW
	for a in [man, woman]:
		a.paused = _esc_waiting
		a.speed = pace
		a.face_point(player.global_position)


## Оба бегут по одним и тем же точкам: мужчина впереди, женщина следом;
## последние метры до двери — шагом.
func _esc_walk() -> void:
	for a in [man, woman]:
		a.sneak_end = 0.0
		a.slow_end = 3.5
	var pts: Array = [Vector3(man.global_position.x, 0, ESC_LANE_Z)]
	for nm in ESC_STOPS:
		pts.append(get_node("Marks/" + nm).global_position)
	man.walk_path(pts, ESC_SPEED)
	# Женщина выходит на ту же полосу левее и трогается чуть позже.
	await wait(0.7)
	if _esc_stage != "walk":
		return
	var wpts: Array = [Vector3(127.6, 0, -6.6), Vector3(127.6, 0, ESC_LANE_Z)]
	wpts.append_array(pts.slice(1, pts.size() - 1))
	wpts.append(($Marks/A4 as Node3D).global_position + Vector3(-1.3, 0, 0))
	woman.walk_path(wpts, ESC_SPEED)


func _crouch_on_arrival(a: CharacterBody3D) -> void:
	await a.arrived
	if _esc_stage == "wait":
		a.pose("crouch")
		a.face_point(_esc_hide_face)


func _esc_enter() -> void:
	var door: Vector3 = $Marks/A4_Door.global_position
	await _say_lines(Lines.L_ESCORT_DONE)
	play_3d("cellar_door", door, -6, 30)
	man.walk_to(door, 1.5)
	woman.walk_to(door + Vector3(-0.4, 0, 0), 1.5)
	await wait(1.6)
	_set_active(man, false)
	_set_active(woman, false)
	_esc_stage = "done"


## Откат во время перестрелки: пара снова в укрытии, засады — заново
## (их пересоздаёт _reset_active_encounters). На ходу пару не трогаем.
func _esc_reset() -> void:
	if _esc_stage == "wait":
		var hp: Array = _esc_hide_pos if _esc_hide_pos.size() == 2 else [$Marks/H1_Man.global_position, $Marks/H1_Woman.global_position]
		man.teleport(hp[0])
		woman.teleport(hp[1])
		man.pose("crouch")
		woman.pose("crouch")
		man.face_point(_esc_hide_face)
		woman.face_point(_esc_hide_face)


# ---------------- патрули ----------------

func _spawn_patrols() -> void:
	for p in _patrols:
		if is_instance_valid(p):
			p.queue_free()
	_patrols.clear()
	for route in $Patrols.get_children():
		var key := "Patrol/%s" % route.name
		if _defeated.has(key):
			continue
		var p := Patrol.new()
		p.died.connect(_remember_defeat.bind(key))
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
## Укрытия для Веры за железной дорогой: немцы E2 сидят за мешками у
## x 112–121, а у Веры на подходе (x≈96) прятаться было не за что.
## Копии мешков E2_A; во втором состоянии города (там завал) убираются.
const PLAYER_COVER := [
	[Vector3(101.0, 0, -4.2), 90.0], [Vector3(101.5, 0, 4.6), 90.0],
	[Vector3(106.0, 0, 0.6), 90.0], [Vector3(97.5, 0, 8.4), 90.0],
]
var player_covers: Array = []


func _add_player_cover() -> void:
	var src := get_node_or_null("World/Props/Мешки_E2_A") as Node3D
	if src == null:
		return
	for i in PLAYER_COVER.size():
		var c: Node3D = src.duplicate()
		c.name = "Мешки_Vera_%d" % i
		src.get_parent().add_child(c)
		c.global_position = PLAYER_COVER[i][0]
		c.rotation_degrees = Vector3(0, PLAYER_COVER[i][1], 0)
		player_covers.append(c)


func _car_power(on: bool) -> void:
	for name_ in ["Headlight0", "Headlight1"]:
		var lamp := car.get_node(name_) as SpotLight3D
		lamp.visible = on
		for light in lamp.find_children("*", "Light3D", true, false):
			light.visible = on
	if not on or car.has_node("Exhaust"):
		return
	var exhaust := war_fx._plume(Vector2(0.32,0.32), 26, 1.85, 0.6, Color(0.45,0.47,0.5,0.32), Color(0.59,0.62,0.7,0.38))
	exhaust.name = "Exhaust"
	exhaust.position = Vector3(-0.48,0.24,2.2)
	exhaust.local_coords = false
	exhaust.visibility_range_end = 42.0
	exhaust.visibility_aabb = AABB(Vector3(-2,-1,-1),Vector3(4,4,5))
	var pm := exhaust.process_material as ParticleProcessMaterial
	pm.direction = Vector3(0,0.12,1)
	pm.gravity = Vector3(0.12,0.37,0)
	pm.emission_sphere_radius = 0.025
	car.add_child(exhaust)
	var body := car.get_node("Visual") as Node3D
	var rest := body.position
	var idle := body.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle.tween_property(body, "position", rest + Vector3(0.001,0.004,0), 0.055)
	idle.tween_property(body, "position", rest + Vector3(-0.001,-0.002,0), 0.065)
	idle.tween_property(body, "position", rest + Vector3(0,0.002,0), 0.05)
	idle.tween_property(body, "position", rest, 0.07)


func _set_city_state(s: int) -> void:
	if s != 2 or city_state == 2:
		return
	city_state = 2
	mix.night()
	_car_power(true)
	city_state_switches += 1
	_clear_corpses()
	_set_active(state2, true)
	for c in player_covers:
		if is_instance_valid(c):
			c.queue_free()
	player_covers.clear()
	searchlight.set_active(true)
	_set_active(partisan, false)
	if train.visible:
		_train_gone()
	_spawn_patrols()
	_add_night_lights()


## Убитые дневных боёв к ночи убраны.
func _clear_corpses() -> void:
	for e in _runtime.get_children():
		if e.has_method("is_dead") and e.is_dead():
			e.queue_free()


var night_lights: Array = []


## Ночные фонари (модель fonar со светящейся лампой) стоят в State2/NightLamps
## и включаются вместе с ним; здесь только собираем их источники света.
func _add_night_lights() -> void:
	if not night_lights.is_empty():
		return
	var root := state2.get_node_or_null("NightLamps")
	if root == null:
		return
	for l in root.find_children("Light", "OmniLight3D", true, false):
		night_lights.append(l)


func _flicker(l: OmniLight3D) -> void:
	var base := l.light_energy
	var tw := l.create_tween().set_loops()
	for k in 4:
		tw.tween_property(l, "light_energy", base * randf_range(0.7, 1.15), randf_range(0.12, 0.3))


## Небо — шейдер плагина Stylized Skies со своими военными пресетами: сначала
## тучи и гарь на закате (sky/war_dusk.tres), к ночи — sky/war_night.tres; промежуточные значения смешивает StylizedSky.blend.
const StylizedSkyLib := preload("res://addons/stylized_skies/stylized_sky.gd")
const SKY_SUNSET := "res://chapters/vera/sky/war_dusk.tres"
const SKY_NIGHT := "res://chapters/vera/sky/war_night.tres"
## Поправки к яркости из пресетов (крутить здесь, если темно или светло).
const SUNSET_LIGHT_SCALE := 1.0
const SUNSET_AMBIENT_SCALE := 1.0
const NIGHT_LIGHT_BOOST := 1.0
const NIGHT_AMBIENT_BOOST := 1.0
## Гарь в воздухе: плотность тумана днём и ночью; выцветшие цвета.
const FOG_DUSK := 0.013
const FOG_NIGHT := 0.011
const SATURATION := 0.94
const CONTRAST := 1.05

var _sky_a: ShaderMaterial
var _sky_b: ShaderMaterial
var _sky_mix: ShaderMaterial


## Параметры облаков, умножаемые на время или задающие их форму: если их
## смешивать, облака прыгают и перемешиваются.
const SKY_CLOUD_PREFIXES := ["cloud_", "bank_", "cumulus_", "cirrus_"]
## Насколько «проматывается» ветер за переход — облака один раз отплывают.
const SKY_DRIFT := 3.0


func _blend_sky(t: float) -> void:
	var skip: Array = ["time_offset", "time_scale", "moon_direction", "moon_size", "moon_phase"]
	for u in _sky_a.shader.get_shader_uniform_list():
		var n := String(u["name"])
		for pre in SKY_CLOUD_PREFIXES:
			if n.begins_with(pre) and not n.ends_with("color"):
				skip.append(u["name"])
	StylizedSkyLib.blend(_sky_mix, _sky_a, _sky_b, t, skip)
	# Луна и облака берутся целиком: луна — ночная, форма облаков — закатная.
	for u in _sky_a.shader.get_shader_uniform_list():
		var n: StringName = u["name"]
		if n in skip:
			var src := _sky_b if String(n).begins_with("moon_") else _sky_a
			var v: Variant = StylizedSkyLib.get_param(src, n)
			if v != null:
				_sky_mix.set_shader_parameter(n, v)
	var dusk := sin(t * PI)
	_sky_mix.set_shader_parameter("sun_direction", Vector3(0.94, lerpf(0.19, -0.16, t), -0.31).normalized())
	_sky_mix.set_shader_parameter("sun_intensity", 1.3 * (1.0 - smoothstep(0.18, 0.6, t)))
	_sky_mix.set_shader_parameter("sun_glow_intensity", 0.49 * (1.0 - smoothstep(0.15, 0.76, t)))
	_sky_mix.set_shader_parameter("star_intensity", 0.14 * smoothstep(0.7, 1.0, t))
	_sky_mix.set_shader_parameter("star_density", 0.065)
	_sky_mix.set_shader_parameter("horizon_color", Color(0.8, 0.46, 0.44).lerp(Color(0.38, 0.38, 0.54), t).lerp(Color(0.62, 0.36, 0.49), dusk * 0.55))
	var gone := smoothstep(0.0, 0.75, t)
	for n in [&"cloud_coverage", &"bank_coverage", &"cirrus_coverage"]:
		var v: Variant = StylizedSkyLib.get_param(_sky_a, n)
		if v != null:
			_sky_mix.set_shader_parameter(n, lerpf(float(v), float(v) * 0.75, gone))
	_sky_mix.set_shader_parameter("time_offset", smoothstep(0.0, 1.0, t) * SKY_DRIFT)


## k = 1 — закат (первая часть), 0 — ночь.
var _barrier_materials: Array[ShaderMaterial] = []
var _daylight := 1.0
var _sky_tween: Tween


func _fade_sky(to: float, seconds: float) -> void:
	if _sky_tween:
		_sky_tween.kill()
	_sky_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sky_tween.tween_method(_apply_daylight, _daylight, to, seconds)


func _apply_daylight(k: float) -> void:
	_daylight = k
	if _sky_mix == null:
		_sky_a = load(SKY_SUNSET)
		_sky_b = load(SKY_NIGHT)
		_sky_mix = ShaderMaterial.new()
		_sky_mix.shader = _sky_a.shader
		if env.sky == null:
			env.sky = Sky.new()
		env.sky.sky_material = _sky_mix
		env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		env.background_mode = Environment.BG_SKY
		env.fog_sky_affect = 0.0
		env.ssao_enabled = true
		env.ssao_radius = 1.15
		env.ssao_intensity = 1.35
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0011
		env.volumetric_fog_length = 48.0
		env.volumetric_fog_sky_affect = 0.0
		env.volumetric_fog_gi_inject = 0.0
		env.volumetric_fog_ambient_inject = 0.32
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var t := 1.0 - clampf(k, 0.0, 1.0)
	_blend_sky(t)
	for wall in _barrier_materials:
		wall.set_shader_parameter("night", t)
	var da: Vector3 = _sky_a.get_meta("light_direction")
	var db: Vector3 = _sky_b.get_meta("light_direction")
	StylizedSkyLib.orient_light(sun, da.lerp(db, t).normalized())
	sun.light_color = (_sky_a.get_meta("light_color") as Color).lerp(_sky_b.get_meta("light_color"), t)
	sun.light_energy = lerpf(float(_sky_a.get_meta("light_energy")) * SUNSET_LIGHT_SCALE,
		float(_sky_b.get_meta("light_energy")) * NIGHT_LIGHT_BOOST, t)
	env.ambient_light_energy = lerpf(float(_sky_a.get_meta("ambient_energy")) * SUNSET_AMBIENT_SCALE,
		float(_sky_b.get_meta("ambient_energy")) * NIGHT_AMBIENT_BOOST, t)
	env.fog_light_color = (_sky_a.get_meta("fog_color") as Color).lerp(_sky_b.get_meta("fog_color"), t)
	env.fog_density = lerpf(FOG_DUSK, FOG_NIGHT, t)
	env.adjustment_enabled = true
	env.adjustment_saturation = SATURATION
	env.adjustment_contrast = CONTRAST
	if war_fx:
		war_fx.set_night(t)
	for m in _facade_mats:
		(m as ShaderMaterial).set_shader_parameter("night", t)


# Дополнительные слои отрисовки только для проекции декалей города.
func _setup_decal_layers() -> void:
	const WALL := 1 << 18
	const ROAD := 1 << 19
	for group in [$World/Buildings, $World/Ground, $World/Streets]:
		for mesh: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
			mesh.layers |= WALL if group == $World/Buildings else ROAD
	for decal: Decal in $World/WarDressing/Decals.get_children():
		decal.cull_mask = ROAD if absf(decal.global_basis.y.y) > 0.9 else WALL


func _collect_facades(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.material_override is ShaderMaterial:
			if not _facade_mats.has(c.material_override):
				_facade_mats.append(c.material_override)
		_collect_facades(c)



## Пролёт самолёта по прямой. Возвращает сигнал окончания.
const FALL_TIME := 2.6


func _fly_plane(from: Vector3, to: Vector3, dur: float, release: float, target: Vector3) -> void:
	# Оба отрезка проходят с одной скоростью. Сигнал сброса совпадает с кадром пролёта.
	var velocity := (to - from) / dur
	var drop := Vector3(target.x, from.y, target.z) - velocity * FALL_TIME
	bomber.global_position = drop - velocity * release
	bomber.look_at(drop, Vector3.UP)
	bomber.visible = true
	mix.fly(dur)
	var approach := create_tween()
	approach.tween_property(bomber, "global_position", drop, release)
	await approach.finished
	var depart := create_tween()
	depart.tween_property(bomber, "global_position", drop + velocity * (dur - release), dur - release)
	depart.tween_callback(bomber.hide)


func _drop_bomb(from: Vector3, target: Vector3, cam: Camera3D) -> void:
	var bomb: Node3D = ($Protos/Bomb as Node3D).duplicate()
	bomb.visible = true
	_sfx_root.add_child(bomb)
	bomb.global_position = from
	play_3d("whistle", target + Vector3(0, 10, 0), 6.0, 300.0)
	var fall := func(t: float) -> void:
		var p := from.lerp(target, t)
		p.y = lerpf(from.y, target.y, t * t)
		var v := Vector3(target.x - from.x, 2.0 * t * (target.y - from.y), target.z - from.z)
		bomb.global_position = p
		# Нос бомбы (−Z) — по направлению полёта.
		if v.length() > 0.001:
			var up := Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT
			bomb.global_basis = Basis.looking_at(v.normalized(), up)
	var tw := create_tween()
	fall.call(0.0)
	tw.tween_method(fall, 0.0, 1.0, FALL_TIME)
	await tw.finished
	bomb.queue_free()
	_explode(target)
	if cam == null:
		# Снимок после прозрачных частиц грузовика, до цветокоррекции и HUD.
		var layer := CanvasLayer.new()
		layer.layer = 40
		add_child(layer)
		var screen := ColorRect.new()
		screen.set_anchors_preset(Control.PRESET_FULL_RECT)
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://chapters/vera/shaders/truck_impact.gdshader")
		screen.material = mat
		layer.add_child(screen)
		var pulse := layer.create_tween()
		pulse.tween_method(func(t: float) -> void: mat.set_shader_parameter("phase", t), 0.0, 1.0, 0.36)
		pulse.tween_callback(layer.queue_free)
	else:
		var impact := preload("res://vfx_baked/vera_impact/VFX/Impact Frames/Particles/VFX_Impact_Frame_01.tscn").instantiate()
		_sfx_root.add_child(impact)
		impact.global_position = target + Vector3.UP * 2.0
		var frame := impact.get_node("Impact Frame") as GPUParticles3D
		frame.speed_scale = 0.825
		frame.restart()
		get_tree().create_timer(0.65, false).timeout.connect(impact.queue_free)
	if cam:
		_shake_camera(cam, 1.0, 1.6)
	else:
		cam_rig.shake(1.6)


## Первая бомбёжка смотрится камерой катсцены: взрыв в ней ещё меньше.
var _light_blast := false


func _explode(pos: Vector3) -> void:
	play_3d("explosion", pos, 3.0, 400.0)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.65, 0.3)
	flash.light_energy = 40.0
	flash.omni_range = 60.0
	_sfx_root.add_child(flash)
	flash.global_position = pos + Vector3(0, 2, 0)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.9)
	tw.tween_callback(flash.queue_free)
	# Огненный взрыв с дымом и обломками из плагина VFX Forge, без ударной волны.
	_forge_explosion(pos, 2.0 if _light_blast else 3.0, 1.6)


## wave — радиус волны по земле (в единицах эффекта), 0 — без неё.
func _forge_explosion(pos: Vector3, size: float, duration: float, wave := 0.0) -> void:
	var fx := Node3D.new()
	fx.set_script(ForgeExplosion)
	fx.position = pos
	_sfx_root.add_child(fx)
	fx.setup({"params": {"scale": size, "duration": duration, "shockwave_radius": maxf(0.1, wave)}})
	fx.play()
	if wave <= 0.0:
		# Нулевая взрывная волна: кольцо на земле не рисуется вовсе.
		fx._wave_mesh.layers = 0
	fx.finished.connect(fx.queue_free)


## Все бочки горят: пламя из горловины и тёплый мерцающий свет.
func _light_barrels() -> void:
	for b in $World.find_children("*", "Node3D", true, false):
		if String(b.get_meta("model", "")) != "Бочка":
			continue
		var fire := BarrelFireFX.instantiate() as Node3D
		fire.name = "Flame"
		fire.position = Vector3(0, 0.52, 0)
		fire.scale = Vector3.ONE * 0.6
		b.add_child(fire)
		mix.loop_at("fire_small", b, -15, 14)
		var l := OmniLight3D.new()
		l.name = "FireGlow"
		l.position = Vector3(0, 0.94, 0)
		l.light_color = Color(1.0, 0.52, 0.18)
		l.light_energy = 2.2
		l.omni_range = 8.0
		b.add_child(l)
		var tw := l.create_tween().set_loops()
		for i in 6:
			tw.tween_property(l, "light_energy", randf_range(1.6, 2.9), randf_range(0.07, 0.18))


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

## Где встают клубы первой бомбёжки: две стены дома, которые видит камера
## катсцены (уличная z=9 и восточная x=226), в два яруса, и низ — над завалом.
const BOMB1_DUST := [
	Vector3(206.5, 3.5, 8.6), Vector3(211, 3.5, 8.6), Vector3(215.5, 3.5, 8.6), Vector3(220, 3.5, 8.6), Vector3(224.5, 3.5, 8.6),
	Vector3(206.5, 9.8, 8.6), Vector3(211, 9.8, 8.6), Vector3(215.5, 9.8, 8.6), Vector3(220, 9.8, 8.6), Vector3(224.5, 9.8, 8.6),
	Vector3(226.6, 3.5, 13), Vector3(226.6, 9.8, 13), Vector3(226.6, 3.5, 18.5), Vector3(226.6, 9.8, 18.5),
	Vector3(221, 1.4, -6), Vector3(221, 1.4, -2), Vector3(221, 1.4, 2), Vector3(221, 1.4, 6),
]
## Вторая: Вера смотрит из переулка — стены дома z=9 и x=99 и низ у выхода на проспект.
const BOMB2_DUST := [
	Vector3(89.5, 3.5, 8.6), Vector3(94, 3.5, 8.6), Vector3(98, 3.5, 8.6),
	Vector3(89.5, 9.8, 8.6), Vector3(94, 9.8, 8.6), Vector3(98, 9.8, 8.6),
	Vector3(99.6, 3.5, 13), Vector3(99.6, 9.8, 13), Vector3(99.6, 3.5, 18.5), Vector3(99.6, 9.8, 18.5),
	Vector3(93, 1.4, -8.5), Vector3(97, 1.4, -8.5), Vector3(101, 1.4, -8.5), Vector3(104, 1.4, -8.5),
]


## Клубы пыли по точкам; низкие (над завалом) вдвое меньше — стена там не нужна.
func _dust(points: Array) -> void:
	for at: Vector3 in points:
		_smoke_cover(at, Vector3(0.8, 0.6, 0.8), 4.5, 3, 0.55 if at.y < 2.0 else 1.0)


func _smoke_cover(center: Vector3, half: Vector3, life := 14.0, amount := 110, puff := 1.0) -> void:
	var p := CPUParticles3D.new()
	# Мягкие клубы: плоскости к камере с рваной круглой текстурой.
	var sm := QuadMesh.new()
	sm.size = Vector2(8.0, 7.0) * puff
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _puff_texture()
	# Клубы без освещения: ночью их надо притемнить, иначе белеют.
	var lit := lerpf(1.0, 0.42, war_fx.night if war_fx else 0.0)
	mat.albedo_color = Color(0.82 * lit, 0.76 * lit, 0.69 * lit)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.particles_anim_h_frames = 1
	mat.particles_anim_v_frames = 1
	sm.material = mat
	p.mesh = sm
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = half
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.damping_min = 0.1
	p.damping_max = 0.3
	p.gravity = Vector3(0, 0.02, 0)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.45
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.62, 0.54, 0.46, 0.0))
	ramp.set_color(1, Color(0.4, 0.38, 0.36, 0.0))
	ramp.add_point(0.025, Color(0.56, 0.5, 0.44, 0.98))
	ramp.add_point(0.55, Color(0.45, 0.42, 0.39, 0.92))
	p.color_ramp = ramp
	# Выпуск только после постановки на место: иначе вспышка в начале координат.
	p.emitting = false
	p.position = center
	_sfx_root.add_child(p)
	p.restart()
	var tc := create_tween()
	tc.tween_interval(life + 1.0)
	tc.tween_callback(p.queue_free)


var _puff_tex: ImageTexture


## Круглый рваный клуб: белый, плотный в середине, с шумом по краю.
func _puff_texture() -> ImageTexture:
	if _puff_tex:
		return _puff_tex
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.035
	n.fractal_octaves = 4
	var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var k := n.get_noise_2d(x, y)
			var a := 1.0 - smoothstep(0.45, 1.0, d + k * 0.35)
			var v := 0.88 + n.get_noise_2d(x + 300, y) * 0.3 - (y / 128.0 - 0.5) * 0.25
			img.set_pixel(x, y, Color(v, v, v, a))
	img.generate_mipmaps()
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex


## Дом проседает строго вниз (без поворота), целиком уходит под землю в дыму
## и только там выключается.
func _sink(b: Node3D, dur: float) -> void:
	var y := b.position.y
	var tw := create_tween()
	tw.tween_property(b, "position:y", y - 24.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_set_active(b, false)
		b.position.y = y)


## Немецкий грузовик, перегородивший заднюю улицу. Вторая волна взрыва
## подбрасывает его, он ложится на бок у южной стены и горит, а вдоль
## северной стены остаётся проход ~2,5 м — тот самый обход.
const TRUCK := "World/State2/Грузовик_Поперёк"
const TRUCK_WRECK_POS := Vector3(96.3, 1.12, -24.1)
const TRUCK_WRECK_YAW := 7.0


func _truck_wreck_pose() -> Transform3D:
	# На боку: борт вниз, крыша — к южной стене, кабина вдоль улицы.
	var side := Basis(Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(TRUCK_WRECK_YAW)) * side, TRUCK_WRECK_POS)


func _flip_truck() -> void:
	var truck := get_node_or_null(TRUCK) as Node3D
	if truck == null:
		return
	# Сплошная коробка держала Веру, пока он стоял поперёк; дальше — по мешу.
	(truck.get_node("Col") as CollisionShape3D).set_deferred("disabled", true)
	var bodies := truck.find_children("Hit", "StaticBody3D", true, false)
	for b in bodies:
		(b as CollisionObject3D).collision_layer = 0
	var from := truck.global_transform
	var to := _truck_wreck_pose()
	_forge_explosion(from.origin + Vector3(0.6, 0.4, 2.6), 1.5, 1.3)
	var q0 := from.basis.get_rotation_quaternion()
	var q1 := to.basis.get_rotation_quaternion()
	var fly := func(t: float) -> void:
		var p := from.origin.lerp(to.origin, t)
		p.y += sin(t * PI) * 1.9
		truck.global_transform = Transform3D(Basis(q0.slerp(q1, t)), p)
	var tw := create_tween()
	tw.tween_method(fly, 0.0, 1.0, 0.85)
	tw.tween_callback(func() -> void:
		_smoke_cover(to.origin, Vector3(2.6, 0.3, 1.0), 4.0, 5, 0.5))
	# Ударился, качнулся и лёг.
	tw.tween_property(truck, "global_position:y", to.origin.y + 0.22, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(truck, "global_position:y", to.origin.y, 0.14).set_ease(Tween.EASE_IN)
	await tw.finished
	_burn_truck(truck)
	# Если Вера подошла вплотную, столкновения ждут, пока она отойдёт.
	while is_inside_tree() and player.global_position.distance_to(to.origin) < 4.2:
		await _tick
	for b in bodies:
		if is_instance_valid(b):
			(b as CollisionObject3D).collision_layer = Detect.L_WORLD


## Глава начата позже второй бомбы: грузовик уже лежит и горит.
func _truck_wrecked() -> void:
	var truck := get_node_or_null(TRUCK) as Node3D
	if truck == null:
		return
	(truck.get_node("Col") as CollisionShape3D).set_deferred("disabled", true)
	truck.global_transform = _truck_wreck_pose()
	_burn_truck(truck)


func _burn_truck(truck: Node3D) -> void:
	mix.loop_at("fire", truck, -7, 30)
	WarFX.char_model(truck)
	var at := truck.global_position
	for o: Vector3 in [Vector3(-1.9, 0.5, -0.9), Vector3(0.3, 0.9, -1.2), Vector3(2.0, 0.4, -0.6)]:
		war_fx.add_fire(at + o, 0.9, o.x < 0.0)


## Безопасный триггер второй бомбы: игрок не может оказаться внутри завала.
## Завал появляется сразу, но его столкновения включаются, только когда
## Веры нет в зоне обрушения: никаких толчков и телепортов.
func _show_rubble_safely() -> void:
	_set_active(rubble2, true)
	var bodies := rubble2.find_children("*", "CollisionObject3D", true, false)
	if rubble2 is CollisionObject3D:
		bodies.append(rubble2)
	if not _in_rubble_zone():
		return
	for b in bodies:
		(b as Node).process_mode = Node.PROCESS_MODE_DISABLED
	while is_inside_tree() and _in_rubble_zone():
		await _tick
	for b in bodies:
		(b as Node).process_mode = Node.PROCESS_MODE_INHERIT


func _in_rubble_zone() -> bool:
	var z := $Triggers/Z_Rubble2 as Area3D
	var p := player.global_position
	return z.overlaps_body(player) or (p.x > 87.5 and p.x < 104.4 and absf(p.z) < 9.5)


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

func play_2d(nm: String, vol := 0.0) -> void:
	mix.flat(nm, vol)


func play_3d(nm: String, pos: Vector3, vol := 0.0, max_d := 70.0) -> void:
	mix.spatial(nm, pos, vol, max_d)


func enemy_fall(_pos: Vector3, head: bool) -> void:
	if head:
		play_2d("hit_head", -12)


## Тишина: останавливает все звуки главы.
func silence_all() -> void:
	for p in find_children("*", "AudioStreamPlayer", true, false):
		(p as AudioStreamPlayer).stop()
	for p in find_children("*", "AudioStreamPlayer3D", true, false):
		(p as AudioStreamPlayer3D).stop()


func fire_final_shot() -> void:
	final_shot_time = play_time
	play_2d("pistol_final", 0.0)


func muzzle_flash(pos: Vector3, automatic := false) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.74, 0.48)
	l.light_energy = randf_range(0.46, 0.78) if automatic else 0.95
	l.omni_range = 1.75
	_sfx_root.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.045 if automatic else 0.064).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)


func enemy_streak(start: Vector3, end: Vector3) -> void:
	var delta := end - start
	if delta.length() < 0.4:
		return
	var streak := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.021
	mesh.bottom_radius = 0.002
	mesh.height = minf(1.8, delta.length() * 0.18)
	mesh.radial_segments = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.4, 1.04, 0.32)
	mesh.material = mat
	streak.mesh = mesh
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sfx_root.add_child(streak)
	var tail := delta.normalized() * mesh.height * 0.5
	streak.global_position = start + tail
	streak.quaternion = Quaternion(Vector3.UP, delta.normalized())
	var tw := streak.create_tween()
	tw.tween_property(streak, "global_position", end - tail, clampf(delta.length() * 0.006, 0.07, 0.16))
	tw.tween_callback(streak.queue_free)


func spawn_impact(pos: Vector3, normal: Vector3, surface: Node = null) -> void:
	var material := "stone"
	if surface:
		var label := (String(surface.name) + str(surface.get_meta("model", ""))).to_lower()
		for tag in ["мешк", "sandbag"]:
			if tag in label:
				material = "sand"
		for tag in ["car", "auto", "truck", "танк", "бочка", "lamp", "вагон", "panzer", "машин", "грузовик"]:
			if tag in label:
				material = "metal"
	_burst(pos + normal * 0.02, normal, 6, 0.009, 3.5, Color("ffb353"), 0.18, true)
	_burst(pos + normal * 0.02, normal, 10, 0.014, 2.1, Color("92806b"), 0.28)


# ---------------- внезапные обстрелы ----------------
## Где-то за кварталами бьёт артиллерия: свист, глухие разрывы, тряска.
## Ничего не ломает и не ранит — только звук и камера.
const SHELLING_OFF := ["bomb1", "bomb2", "car", "interro"]
var shelling_count := 0
var _shell_t := 25.0
var _shelling := false


func _shelling_tick(delta: float) -> void:
	if not shelling_enabled or _shelling or not _running or story_done:
		return
	if section in SHELLING_OFF or not player.control or player.dead or hud.fade_alpha() > 0.5:
		return
	_shell_t -= delta
	if _shell_t <= 0.0:
		_shell_t = randf_range(shelling_interval.x, shelling_interval.y)
		_shelling_barrage()


func _shelling_barrage() -> void:
	_shelling = true
	shelling_count += 1
	var n := randi_range(2, 4)
	for i in n:
		if not is_inside_tree() or section in SHELLING_OFF:
			break
		var ang := randf() * TAU
		var dist := randf_range(35.0, 90.0)
		var pos := player.global_position + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		if i == 0:
			play_3d("shell_whistle", pos + Vector3(0, 12, 0), -12.0, 250.0)
			await wait(randf_range(0.7, 1.1))
		play_3d("shell_far", pos, lerpf(2.0, -6.0, (dist - 35.0) / 55.0), 400.0)
		if cam_rig and cam_rig.camera.current:
			cam_rig.shake(lerpf(0.9, 0.35, (dist - 35.0) / 55.0))
		await wait(randf_range(0.5, 1.6))
	_shelling = false


## Кровь при попадании: брызги в точке попадания + пятно на земле
## (запечённый эффект Vefects Free Blood из плагина VFX Pack Manager).
const BLOOD_SPLATS := [
	"res://vfx_baked/vefects/Vefects/Free Blood VFX/VFX/Particles/Once/VFX_Splat_Directional_01_Floor_Once.tscn",
	"res://vfx_baked/vefects/Vefects/Free Blood VFX/VFX/Particles/Once/VFX_Splat_01_Floor_Rot_Once.tscn",
]
var blood_spawned := 0
var _blood_scenes: Array = []


func spawn_blood(pos: Vector3, big := false) -> void:
	blood_spawned += 1
	# Крупные брызги и облачко кровавой пыли — видно и издалека.
	var spray := Vector3(randf_range(-1, 1), 0.32, randf_range(-1, 1)).normalized()
	_burst(pos, spray, 23 if big else 15, 0.016, 2.9, Color("671720"), 0.34)
	_burst(pos, spray, 32 if big else 20, 0.008, 3.7, Color("882327"), 0.24)
	if _blood_scenes.is_empty():
		for path in BLOOD_SPLATS:
			if ResourceLoader.exists(path):
				_blood_scenes.append(load(path))
	if _blood_scenes.is_empty() or not is_inside_tree():
		return
	var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3(0, -4.0, 0), Detect.L_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var fx: Node3D = (_blood_scenes[randi() % _blood_scenes.size()] as PackedScene).instantiate()
	_sfx_root.add_child(fx)
	fx.global_position = (hit["position"] as Vector3) + Vector3(0, 0.02, 0)
	fx.rotation.y = randf() * TAU
	fx.scale = Vector3.ONE * (0.82 if big else 0.54)
	for gp in fx.find_children("*", "GPUParticles3D", true, false):
		(gp as GPUParticles3D).restart()
	var tf := fx.create_tween()
	tf.tween_interval(6.0)
	tf.tween_callback(fx.queue_free)


func _burst(pos: Vector3, axis: Vector3, count: int, radius: float, speed: float, tint: Color, life: float, spark := false) -> void:
	var pr := GPUParticles3D.new()
	pr.emitting = false
	pr.one_shot = true
	pr.explosiveness = 1.0
	pr.amount = count
	pr.lifetime = life
	pr.fixed_fps = 0
	pr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = axis
	pm.spread = 49.0
	pm.initial_velocity_min = speed * 0.28
	pm.initial_velocity_max = speed
	pm.gravity = Vector3.DOWN * 9.8
	pm.particle_flag_align_y = true
	pm.scale_min = 0.35
	pm.scale_max = 1.15
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(0.58, 0.7))
	curve.add_point(Vector2(1, 0))
	var taper := CurveTexture.new()
	taper.curve = curve
	pm.scale_curve = taper
	pr.process_material = pm
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 3.7
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.74
	if spark:
		mesh.height = radius * 10.0
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 2.6
	mesh.material = mat
	pr.draw_pass_1 = mesh
	_sfx_root.add_child(pr)
	pr.global_position = pos
	pr.finished.connect(pr.queue_free)
	pr.restart()


func hit_marker(head: bool) -> void:
	if not head:
		play_2d("hit_body", -12)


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
	for nm in _encounters:
		_encounters[nm]["waves"] = 0
	for e in _runtime.get_children():
		if e.has_method("take_damage") and e.has_method("is_dead") and not e.is_dead():
			if e.get_script() == Enemy:
				e.take_damage(9999.0, null)


## Отладка/проверки: поставить игрока на маркер/точку.
func debug_teleport(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
