extends Node3D
## Глава «Евфросиния Полоцкая». Точка входа: res://chapters/euphrosyne/euphrosyne.tscn
##
## Контракт с оболочкой:
##  * глава стартует сама при добавлении в дерево (_ready);
##  * в конце, на устойчивом финальном кадре, ровно один раз испускает
##    chapter_finished (без аргументов) и больше не принимает ввод;
##  * своя камера (от третьего лица), ввод (клавиатура и мышь, без InputMap),
##    HUD, звук;
##  * мышь захватывается для обзора (Esc — отпустить, клик — снова захватить);
##    на финале и при удалении главы из дерева мышь отпускается, звук гаснет,
##    таймеры и твины принадлежат узлам главы.
## Реплики — lines_ru.gd. Сюжет главы и реплики — художественный вымысел.
##
## Ход главы: старт у входа в храм → утренний обход (в любом порядке: писчая
## беседка, кросны, стройка) и необязательные разговоры с жителями → идти к храму: перед
## ним уже стоят все с мальчиком → дощечка-образец → скачок во времени: школа
## под открытым небом на месте кельи (парты, аналой) → слово (QTE) → разрыв НИТИ.
##
## Жители не ходят: до схода стоят на своих местах, а в постановке
## переносятся в нужную точку мгновенно (npc.walk_to — телепорт).

signal chapter_finished

const Lines := preload("res://chapters/euphrosyne/lines_ru.gd")
const VILLAGE_SOUNDS := preload("res://chapters/euphrosyne/scripts/village_sounds.res")
const SND_WALL_CRACK := preload("res://chapters/intro/sounds/503850__geoffaturax__glitch_0048.wav")
const SND_WALL_SHATTER := preload("res://chapters/intro/sounds/592341__tieswijnen__glitch-5.wav")
const SND_WALL_WIND := preload("res://chapters/intro/sounds/784341__newlocknew__winddsgn_before-the-stormwild-fielddist-treesstrong-windguststhunder-rollsbirds.mp3")
const SND_WALL_BEEP := preload("res://chapters/intro/sounds/ekg_beep.wav")

const IDLE_HINT_TIME := 40.0
const QTE_WINDOWS := [3.8, 4.4, 5.2]
const QTE_PULL_TARGET := 90.0
const QTE_SEQUENCES := [
	[
		{"key": KEY_E, "label": "E", "mode": "tap"},
		{"key": KEY_R, "label": "R", "mode": "tap"},
		{"key": KEY_E, "label": "E", "mode": "tap"},
	],
	[
		{"key": KEY_Q, "label": "Q", "mode": "tap"},
		{"key": KEY_E, "label": "E ×2", "mode": "double"},
		{"key": KEY_F, "label": "F", "mode": "tap"},
	],
	[
		{"key": KEY_E, "label": "E", "mode": "tap"},
		{"key": KEY_F, "label": "F ×2", "mode": "double"},
		{"key": KEY_Q, "label": "Q", "mode": "tap"},
		{"key": KEY_SPACE, "label": "SPACE + ↓ МЫШЬ", "mode": "hold_pull"},
	],
]
const QTE_KEY_POOL := [KEY_Q, KEY_E, KEY_R, KEY_F, KEY_SPACE]
const QTE_HINTS := ["договорить", "удержать слово", ""]
const ARRIVE_DIST := 12.0
## По дороге от храма на торг: мысль вскоре после выхода и ещё одна на подходе.
const ROAD_START_DIST := 6.0
const ROAD_NEAR_DIST := 24.0
## Дальше этого собеседника уже не спросить о мальчике — остаётся только мысль.
const LEAD_DIST := 12.0
## Если Евфросиния ближе — сход у храма собирается под короткое затемнение.
const GATHER_HIDE_DIST := 30.0

## id точки разговора → узел в Actors.
const TALKERS := {
	"fekla": "Fekla", "alena": "Alena", "stepan": "Stepan", "lukash": "Lukash",
	"dobrynya": "Dobrynya", "zhdan": "Zhdan", "ustinya": "Ustinya", "gordey": "Gordey",
	"evsey": "Evsey", "ulita": "Ulita", "marylya": "Marylya", "ksenya": "Ksenya",
	"ioann": "Ioann", "ivas": "Ivas",
}
## Кто стоит в круге на торгу. Первые четыре — «стороны», их выслушивают.
const CIRCLE := ["Zhdan", "Gordey", "Dobrynya", "Alena", "Ustinya", "Evsey"]
const LISTENERS := ["zhdan", "ustinya", "gordey", "evsey"]
const VSTATES := ["morning", "late", "search", "road", "crowd", "after"]
## С кем нужно поговорить до похода к храму (вдобавок к трём делам).
const VILLAGERS_ALL := ["fekla", "alena", "stepan", "lukash", "dobrynya", "zhdan", "ustinya", "gordey", "evsey"]

## Файлы звуков вместо процедурных заменителей: ключи slide, scratch, shout,
## bell, glitch, rupture, whoosh, room, crowd, kids, hum.
@export var sound_overrides: Dictionary = {}

@onready var player = $Actors/Player
@onready var cam = $Camera
@onready var hud = $HUD/Root
@onready var glitch_rect: ColorRect = $Glitch/Overlay
@onready var marks: Node3D = $Marks
@onready var actors: Node3D = $Actors
@onready var props: Node3D = $Props
@onready var audio: Node = $Audio
@onready var level: Node3D = $Level

var flags := {}
var phase := "intro"
var _busy := false
var _finished := false
var _signal_sent := false
var _interacts: Array = []
var _target = null
var _cooldown := 0.0
var _line_skip := false
var _line_gen := 0
var _idle_t := 0.0
var _bark_cd := 0.0
var _qte_state := ""
var _qte_pressed := false
var _qte_t := 0.0
var _qte_hits := 0
var _qte_sub_hits := 0
var _qte_pull_px := 0.0
var _qte_hold_ok := false
var _qte_goal := 1
var _qte_window := 3.0
var _qte_hint := "договорить"
var _qte_phrase_idx := 0
var _glitch := 0.0
var _rupture := 0.0
var _break_lvl := 0.0
var _pulse_tween: Tween
var _last_poi := ""      # "ulita" | "loom" | "build" — у кого закончилось последнее дело
var _road_from := Vector3.ZERO
var _waiting_who := ""   # "ulita" | "ksenya" | "ivas" — ждём, пока ребёнок сделает сам
var _wait_left := 0.0
var _talking_to := ""
var _home := {}
var _vcount := {}
var _streams := {}
var _bird_t := 3.0
var _rng := RandomNumberGenerator.new()


# ================================================================ lifecycle
func _ready() -> void:
	_rng.randomize()
	for c in $Interact.get_children():
		if c.has_method("anchor"):
			_interacts.append(c)
	player.set("camera", cam)
	cam.set("follow", player)
	cam.current = true
	cam.snap()
	hud.action_pressed.connect(_on_hud_action)
	_make_sounds()
	_set_glitch(0.0, 0.0)
	for a in actors.get_children():
		if a != player:
			_home[String(a.name)] = [a.global_position, a.rotation.y]
	# Предметы в руках и позы.
	npc("Ivas").hold_prop(prop("Bread"), Vector3(0, 0.02, -0.05))
	npc("Ivas").arm_pose("r", "chest", 0.0)
	npc("Ulita").arm_pose("r", "table", 0.0)
	npc("Ioann").hold_prop(prop("Plan"), Vector3(0, 0.0, -0.08), Vector3(deg_to_rad(-60), 0, 0))
	npc("Ioann").arm_pose("r", "hold", 0.0)
	npc("Lukash").hold_prop(prop("CarryLog"), Vector3(0, 0.05, -0.12), Vector3(0, deg_to_rad(90), 0))
	npc("Lukash").arm_pose("r", "hold", 0.0)
	npc("Stepan").arm_pose("r", "table", 0.0)
	npc("Marylya").arm_pose("r", "table", 0.0)
	npc("Marylya").arm_pose("l", "table", 0.0)
	var tree := get_tree()
	var jump := int(tree.get_meta("euph_debug_jump", 0))
	if jump != 0:
		tree.remove_meta("euph_debug_jump")
	var saved := Game.take_resume(&"euphrosyne")
	if not saved.is_empty() and jump == 0:
		_restore(saved)
		return
	if jump == 0:
		Game.save_point(&"euphrosyne")
		_run_intro()
		return
	hud.fade_to(0.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_play_loop("Ambience", "room", -22.0)
	if jump == 1:
		player.place(mpos("IvasCenter") + Vector3(-3, 0, 3), 0.0)
		cam.snap()
		flags["arrived"] = true
		_run_arrive()
	else:
		_setup_school()
		phase = "school"
		player.set("control_enabled", true)
		hud.clear_prompt()
		_update_objective()


# =============================================================== сохранение
## Записываем, когда управление возвращается к игроку. Сцена на площади и речь
## в школе после загрузки начинаются сначала: в них слишком много расставлено вручную.
func _save() -> void:
	if get_tree().current_scene != self or phase not in ["village", "temple_door", "temple", "square", "school"]:
		return
	var pos: Vector3 = player.global_position
	Game.save_point(&"euphrosyne", {
		"phase": phase,
		"flags": flags,
		"last_poi": _last_poi,
		"talks": _vcount,
		"pos": [pos.x, pos.y, pos.z],
		"yaw": player.rotation.y,
	})


func _restore(state: Dictionary) -> void:
	phase = String(state.get("phase", "village"))
	flags = state.get("flags", {})
	_last_poi = String(state.get("last_poi", ""))
	_vcount = state.get("talks", {})
	# Это выставит сама сцена, когда до неё снова дойдёт.
	for key: String in flags.keys():
		if key in ["beside", "convinced", "ulita_arrived"] or key.begins_with("heard_"):
			flags.erase(key)
	if phase == "village":
		flags.erase("to_temple")

	hud.fade_to(0.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_play_loop("Ambience", "room", -22.0)
	if phase == "school":
		_setup_school()
	else:
		_restore_village()
		var pos: Array = state.get("pos", [])
		if pos.size() == 3:
			player.place(Vector3(pos[0], pos[1], pos[2]), float(state.get("yaw", 0.0)))
	if phase == "square":
		player.place(mpos("IvasCenter") + Vector3(-3, 0, 3), 0.0)
		cam.snap()
		flags["arrived"] = true
		_run_arrive()
		return
	if phase == "temple":
		_road_from = player.global_position
		_gather_crowd()
		_play_loop("Crowd", "crowd", -30.0)
	cam.snap()
	player.set("control_enabled", true)
	hud.clear_prompt()
	_update_objective()


## Люди и предметы там, где их оставили сделанные дела.
func _restore_village() -> void:
	if flags.get("poi_ulita", false):
		var board := prop("SampleBoard")
		board.global_position = mpos("BoardSlid")
		board.global_rotation = mark("BoardSlid").global_rotation
		var u = npc("Ulita")
		u.set_pose("sit", 0.0)
		u.look_at_point(board.global_position)
		u.set("idle_style", "fidget")
	if flags.get("poi_loom", false):
		var loom := mpos("LoomCenter")
		_place("Marylya", "MarylyaAside", "stand")
		_place("Ksenya", "LoomSeat", "sit")
		for n in ["Marylya", "Ksenya"]:
			npc(n).face_toward(loom, 0.0)
			npc(n).look_at_point(loom + Vector3(0, 0.8, 0))
		npc("Marylya").arm_pose("r", "down", 0.0)
		npc("Marylya").arm_pose("l", "down", 0.0)
		npc("Ksenya").arm_pose("r", "table", 0.0)
		prop("NewRow").visible = true
	if flags.get("talked_ioann", false):
		var built: bool = flags.get("poi_build", false)
		_place("Ioann", "IoannStake", "stand" if built else "crouch")
		npc("Ioann").face_toward(mpos("StakeB"), 0.0)
		npc("Ioann").arm_pose("r", "hold" if built else "forward", 0.0)
		prop("Rope").visible = built
		flags["ioann_at_stake"] = true


func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_1, KEY_2]:
			get_viewport().set_input_as_handled()
			get_tree().set_meta("euph_debug_jump", 1 if event.keycode == KEY_1 else 2)
			get_tree().change_scene_to_file.call_deferred(scene_file_path)


func _exit_tree() -> void:
	if is_instance_valid(_vera_pending):
		_vera_pending.free()
	for p in _all_players():
		p.stop()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _all_players() -> Array:
	var out := []
	for c in audio.get_children():
		if c is AudioStreamPlayer or c is AudioStreamPlayer3D:
			out.append(c)
	return out


func npc(n: String):
	return actors.get_node(n)


func prop(n: String) -> Node3D:
	return find_child(n, true, false) as Node3D


func mark(n: String) -> Node3D:
	return marks.get_node(n) as Node3D


func mpos(n: String) -> Vector3:
	return mark(n).global_position


func eu():
	return player.get_node("Body")


# ================================================================== helpers
func _wait(sec: float) -> void:
	var tm := Timer.new()
	tm.one_shot = true
	tm.wait_time = maxf(sec, 0.01)
	add_child(tm)
	tm.start()
	await tm.timeout
	tm.queue_free()


func _seq_begin(lock := true) -> void:
	_busy = true
	if lock:
		player.set("control_enabled", false)
	hud.clear_prompt()


func _seq_end() -> void:
	_busy = false
	_cooldown = 0.3
	_idle_t = 0.0
	cam.clear_focus()
	if not _finished:
		player.set("control_enabled", true)
	_update_objective()
	_save()


## Одна реплика: печать по буквам + пауза по длине текста, клик/E/Space — дочитать быстрее.
func _line(sp: String, text: String, extra := 0.0) -> void:
	eu().set_speaking(sp == "eu")
	_line_gen += 1
	var gen := _line_gen
	hud.show_line(sp, text)
	await _hold_line(gen, Game.read_time(text) + extra)
	if gen == _line_gen:
		eu().set_speaking(false)
		hud.hide_line()


## Реплика на экране, пока не вышло время, не нажали «дальше» или её не сменила другая.
func _hold_line(gen: int, dur: float) -> void:
	_line_skip = false
	var t := 0.0
	while t < dur and gen == _line_gen and not _line_skip:
		await _wait(0.05)
		t += 0.05
	_line_skip = false


func say(key: String) -> void:
	await say_lines(Lines.LINES.get(key, []))


func say_lines(lines: Array) -> void:
	for l in lines:
		await _line(l[0], l[1])


## Реплики «на ходу»: не блокируют игрока; уступают любой новой реплике.
## E листает их по одной, если рядом нет действия.
func bark(key: String) -> void:
	_line_gen += 1
	var gen := _line_gen
	for l in Lines.LINES.get(key, []):
		if gen != _line_gen:
			return
		hud.show_line(l[0], l[1])
		await _hold_line(gen, Game.read_time(l[1]))
		if gen != _line_gen:
			return
	hud.hide_line()


func _progress() -> void:
	_idle_t = 0.0


func _pois_done() -> int:
	return int(flags.get("poi_ulita", false)) + int(flags.get("poi_loom", false)) + int(flags.get("poi_build", false))


func _met_count() -> int:
	var n := 0
	for id in VILLAGERS_ALL:
		if flags.get("met_" + id, false):
			n += 1
	return n


## Для продолжения достаточно трёх основных дел.
func _village_done() -> bool:
	return _pois_done() == 3


# ================================================================ objective
const QUEST_SPARKLE := preload("res://vfx_baked/reeboo/addons/reeboo_vfx/effects/pickup_sparkle.tscn")

func _refresh_quest_sparkles() -> void:
	var active: Array[String] = []
	match phase:
		"village":
			for row in [["Ulita", "poi_ulita", "talked_ulita", "SampleBoard"], ["Marylya", "poi_loom", "talked_marylya", "LoomCenter"], ["Ioann", "poi_build", "talked_ioann", "StakeB"]]:
				if not flags.get(row[1], false):
					active.append(row[3] if flags.get(row[2], false) else row[0])
		"square":
			for pair in [["Ivas", "heard_ivas"], ["Zhdan", "heard_zhdan"]]:
				if not flags.get(pair[1], false):
					active.append(pair[0])
		"board":
			active.append("Ivas" if flags.get("has_board", false) or flags.get("board_placed", false) else "Ulita")
	var targets := actors.get_children()
	targets.append_array([prop("SampleBoard"), mark("LoomCenter"), mark("StakeB")])
	for actor in targets:
		var marker := actor.get_node_or_null("QuestSparkle")
		if String(actor.name) not in active:
			if marker:
				actor.remove_child(marker)
				marker.queue_free()
		elif not marker:
			var fx := QUEST_SPARKLE.instantiate() as Node3D
			fx.name = "QuestSparkle"
			fx.scale = Vector3.ONE * 0.42
			if actor.get_parent() == actors:
				fx.position.y = float(actor.get("height")) - 0.07
			elif actor == mark("StakeB"):
				fx.position.y = 0.7
			fx.get_node("Light").visible = false
			fx.get_node("Twinkles").amount = 4
			fx.get_node("Motes").amount = 3
			actor.add_child(fx)


func _update_objective() -> void:
	_refresh_quest_sparkles()
	if _finished:
		hud.set_objective("")
		return
	var O := Lines.OBJECTIVES
	var t := ""
	match phase:
		"intro":
			t = ""
		"village":
			var ok: String = "✓" if ThemeDB.fallback_font.has_char(0x2713) else "+"
			t = O["village"]
			for k in ["poi_ulita", "poi_loom", "poi_build"]:
				if not flags.get(k, false):
					t += "\n  ·  " + String(O[k])
			var met := _met_count()
			t += "\n  %s  %s (%d/%d)" % [ok if met == VILLAGERS_ALL.size() else "·", O["talk_all"], met, VILLAGERS_ALL.size()]
		"temple_door":
			t = O["temple_door"]
		"temple":
			t = O["temple"]
		"square":
			t = O["square"]
		"board":
			if flags.get("board_placed", false):
				t = O["board_wait"]
			elif flags.get("has_board", false):
				t = O["board_place"]
			else:
				t = O["board_take"]
		"school":
			t = O["school"]
		"speech":
			t = O["speech"]
	hud.set_objective(t)


# ==================================================================== input
func _is_action_key(event: InputEvent) -> bool:
	return Game.is_next(event) or event.is_action_pressed("ui_accept")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and not _finished and phase != "intro" and not hud.is_title_playing() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if hud.is_title_playing():
		if _is_action_key(event):
			hud.skip_title_card()
			get_viewport().set_input_as_handled()
		return
	if _qte_state == "window" and not _qte_pressed:
		var seq: Array = QTE_SEQUENCES[_qte_phrase_idx]
		if _qte_hits < seq.size():
			var step_cfg: Dictionary = seq[_qte_hits]
			var mode := String(step_cfg.get("mode", "tap"))
			var expected: int = int(step_cfg.get("key", KEY_E))
			if mode == "hold_pull" and event is InputEventMouseMotion:
				var m := event as InputEventMouseMotion
				if _qte_hold_ok and m.relative.y > 0.0:
					_qte_pull_px += m.relative.y
					if _qte_pull_px >= QTE_PULL_TARGET:
						get_viewport().set_input_as_handled()
						_register_qte_hit()
						return
			if event is InputEventKey:
				var k_qte := event as InputEventKey
				if k_qte.pressed and not k_qte.echo:
					var code := k_qte.physical_keycode
					var matches := (code == expected or k_qte.keycode == expected)
					if mode == "hold_pull":
						if matches:
							get_viewport().set_input_as_handled()
							_qte_hold_ok = true
							return
						elif code in QTE_KEY_POOL or k_qte.keycode in QTE_KEY_POOL:
							get_viewport().set_input_as_handled()
							_register_qte_miss()
							return
					elif mode == "double":
						if matches:
							get_viewport().set_input_as_handled()
							_qte_sub_hits += 1
							if _qte_sub_hits >= 2:
								_qte_sub_hits = 0
								_register_qte_hit()
							else:
								hud.play_click()
								hud.qte_hit()
								cam.shake(0.18)
								_play_one_shot(SND_WALL_CRACK, -11.0, 0.92)
							return
						elif code in QTE_KEY_POOL or k_qte.keycode in QTE_KEY_POOL:
							get_viewport().set_input_as_handled()
							_qte_sub_hits = 0
							_register_qte_miss()
							return
					else:
						if matches:
							get_viewport().set_input_as_handled()
							_register_qte_hit()
							return
						elif code in QTE_KEY_POOL or k_qte.keycode in QTE_KEY_POOL:
							get_viewport().set_input_as_handled()
							_register_qte_miss()
							return
	if _is_action_key(event):
		if _qte_state == "window":
			return
		get_viewport().set_input_as_handled()
		_on_action()


func _on_hud_action() -> void:
	if hud.is_title_playing():
		hud.skip_title_card()
		return
	if _qte_state != "" or _busy:
		_on_action()
		return
	if hud.line_visible():
		hud.play_click()
		if hud.is_revealing():
			hud.complete_reveal()
		else:
			_line_skip = true


func _on_action() -> void:
	if hud.is_title_playing():
		hud.skip_title_card()
		return
	if _finished:
		return
	if _qte_state != "":
		if _qte_state == "window" and not _qte_pressed:
			_register_qte_hit()
		elif _cooldown <= 0.0:
			_line_skip = true
		return
	if hud.line_visible():
		if hud.is_revealing():
			hud.play_click()
			hud.complete_reveal()
			return
		if _busy or _target == null:
			hud.play_click()
			_line_skip = true
			return
	if _busy or not bool(player.get("control_enabled")) or _cooldown > 0.0:
		return
	if _target:
		_cooldown = 0.35
		_activate(String(_target.get("id")))


# ================================================================ per frame
func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_bark_cd = maxf(0.0, _bark_cd - delta)
	if _qte_state == "window":
		_qte_t += delta
		var seq: Array = QTE_SEQUENCES[clampi(_qte_phrase_idx, 0, QTE_SEQUENCES.size() - 1)]
		if _qte_hits < seq.size():
			var st: Dictionary = seq[_qte_hits]
			if String(st.get("mode", "tap")) == "hold_pull":
				var exp_k: int = int(st.get("key", KEY_SPACE))
				_qte_hold_ok = Input.is_physical_key_pressed(exp_k) or Input.is_key_pressed(exp_k)
				if not _qte_hold_ok:
					_qte_pull_px = maxf(0.0, _qte_pull_px - delta * 80.0)
			else:
				_qte_hold_ok = false
		var charge := float(_qte_hits) / float(maxi(_qte_goal, 1))
		hud.qte_show(clampf(_qte_t / _qte_window, 0.0, 1.0), _qte_hint, charge, _qte_ui_steps(_qte_phrase_idx), _qte_hits)
	_update_audio(delta)
	if _finished:
		return
	_update_waiting(delta)
	if _busy or not bool(player.get("control_enabled")):
		_target = null
		return
	_update_target()
	_update_rules(delta)


func _update_target() -> void:
	var best = null
	var best_d := 1e9
	var pp: Vector3 = player.global_position
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for it in _interacts:
		var fn = it.get("_follow_node")
		if fn != null and not (fn as Node3D).is_visible_in_tree():
			continue
		var d: float = it.distance_to_point(pp)
		if d > float(it.radius):
			continue
		if absf(it.global_position.y - pp.y) > 2.5:
			continue
		var st: Array = _istate(String(it.id))
		if st[0] == 0:
			continue
		# Доступное действие важнее сделанного, сделанное — важнее недоступного;
		# из близких — тот, к кому Евфросиния повернулась.
		var score: float = d + [0.0, 0.0, 1.2, 0.8][int(st[0])]
		var to: Vector3 = it.global_position - pp
		to.y = 0.0
		if to.length() > 0.05:
			score += (1.0 - fwd.dot(to.normalized())) * 0.5
		if score < best_d:
			best_d = score
			best = it
	_target = best
	if best == null:
		hud.clear_prompt()
		return
	var st2: Array = _istate(String(best.id))
	var a: Vector3 = best.anchor()
	if cam.is_position_behind(a):
		hud.clear_prompt()
		return
	hud.set_prompt(st2[1], st2[0], cam.unproject_position(a))


func _update_waiting(delta: float) -> void:
	if _waiting_who == "":
		return
	_wait_left -= delta
	if _wait_left <= 0.0:
		var who := _waiting_who
		_waiting_who = ""
		match who:
			"ulita":
				_run_ulita_writes()
			"ksenya":
				_run_ksenya_weaves()
			_:
				_run_ivas_writes()


func _update_rules(delta: float) -> void:
	_idle_t += delta
	var pp: Vector3 = player.global_position
	if phase == "village" and _village_done() and not flags.get("to_temple", false):
		flags["to_temple"] = true
		_delayed_to_temple()
	if phase == "temple" and not flags.get("arrived", false):
		var left := pp.distance_to(mpos("IvasCenter"))
		if left < ARRIVE_DIST:
			flags["arrived"] = true
			_run_arrive()
			return
		if not hud.line_visible():
			if left < ROAD_NEAR_DIST:
				if not flags.get("road_near", false):
					flags["road_near"] = true
					bark("road_near")
			elif not flags.get("road_start", false) and pp.distance_to(_road_from) > ROAD_START_DIST:
				flags["road_start"] = true
				bark("road_start")
	if _idle_t > IDLE_HINT_TIME and not hud.line_visible():
		_idle_t = 0.0
		var key := ""
		match phase:
			"village":
				key = "idle_village"
			"temple_door":
				key = "idle_temple_door"
			"temple":
				key = "idle_temple"
			"square":
				key = "idle_square2" if flags.get("beside", false) else "idle_square"
			"board":
				key = "idle_board2" if flags.get("has_board", false) else "idle_board"
			"school":
				key = "idle_school"
		if key != "":
			bark(key)


# ============================================================ interactions
func _vstate() -> String:
	if flags.get("convinced", false):
		return "after"
	if phase == "square":
		return "crowd"
	if phase == "temple_door":
		return "search"
	if phase == "temple":
		return "road"
	return "late" if _pois_done() >= 2 else "morning"


func _vtalked(id: String) -> bool:
	return flags.get("v_%s_%s" % [id, _vstate()], false)


func _pre_school() -> bool:
	return phase in ["village", "temple", "square", "board"]


## Возвращает [состояние, текст]: 0 скрыто, 1 доступно, 2 недоступно, 3 сделано.
func _istate(id: String) -> Array:
	var P := Lines.PROMPTS
	match id:
		"plinth":
			return [3, P["look"]] if _pre_school() else [0, ""]
		"ulita":
			if phase == "village":
				if _waiting_who == "ulita":
					return [2, P["wait"]]
				return [3 if flags.get("poi_ulita", false) else 1, P["talk"]]
			if phase == "board" and flags.get("ulita_arrived", false) and not flags.get("has_board", false) and not flags.get("board_placed", false):
				return [1, P["take_board"]]
			if phase == "school":
				return [3 if flags.get("s_ulita", false) else 1, P["talk"]]
			return [3, P["talk"]] if _pre_school() else [0, ""]
		"board":
			if phase != "village":
				return [0, ""]
			if flags.get("board_slid", false):
				return [2, P["wait"]] if _waiting_who == "ulita" else [3, P["board_done"]]
			return [1, P["board_slide"]]
		"marylya", "ksenya":
			if phase == "school":
				return [3 if flags.get("s_" + id, false) else 1, P["talk"]]
			if _waiting_who == "ksenya":
				return [2, P["wait"]]
			if id == "marylya":
				return [3 if flags.get("talked_marylya", false) else 1, P["talk"]]
			return [3 if flags.get("talked_ksenya", false) else 1, P["talk"]]
		"loom":
			if not _pre_school():
				return [0, ""]
			if flags.get("poi_loom", false):
				return [3, P["look"]]
			if _waiting_who == "ksenya":
				return [2, P["wait"]]
			if flags.get("talked_marylya", false):
				return [1, P["loom_call"]]
			# До разговора с Марылей — просто посмотреть (не перебивает её).
			return [3, P["look"]]
		"ioann":
			if phase == "school":
				return [3 if flags.get("s_ioann", false) else 1, P["talk"]]
			return [3 if flags.get("talked_ioann", false) else 1, P["talk"]]
		"stake":
			if not _pre_school() or flags.get("poi_build", false):
				return [0, ""]
			if flags.get("ioann_at_stake", false):
				return [1, P["stake_pull"]]
			if flags.get("talked_ioann", false):
				return [2, P["stake_pull"]]
			return [2, P["stake_locked"]]
		"fekla", "alena", "stepan", "lukash", "dobrynya", "zhdan", "ustinya", "gordey", "evsey":
			var node_name: String = TALKERS[id]
			if phase == "school":
				if id in ["fekla", "zhdan"]:
					return [3 if flags.get("s_" + id, false) else 1, P["talk"]]
				return [0, ""]
			if node_name in CIRCLE and phase in ["temple", "square"] and not flags.get("convinced", false):
				if not flags.get("beside", false):
					return [2, P["listen"]]
				if id in LISTENERS:
					return [3 if flags.get("heard_" + id, false) else 1, P["listen"]]
				return [3 if _vtalked(id) else 1, P["talk"]]
			return [3 if _vtalked(id) else 1, P["talk"]]
		"ivas":
			if phase in ["temple", "square"] and not flags.get("convinced", false):
				if not flags.get("beside", false):
					return [2, P["kneel"]]
				return [3 if flags.get("heard_ivas", false) else 1, P["kneel"] if not flags.get("heard_ivas", false) else P["talk"]]
			if phase == "board":
				if _waiting_who == "ivas":
					return [2, P["wait"]]
				return [3, P["talk"]]
			if phase == "school":
				return [3 if flags.get("s_ivas", false) else 1, P["talk"]]
			return [0, ""]
		"beside":
			if phase != "square" or flags.get("convinced", false):
				return [0, ""]
			if not flags.get("beside", false):
				return [1, P["beside"]]
			if flags.get("heard_zhdan", false) and flags.get("heard_ivas", false):
				return [1, P["speak_people"]]
			return [2, P["speak_locked"]]
		"ivas_bench":
			if phase != "board" or not flags.get("ivas_at_bench", false) or flags.get("board_placed", false):
				return [0, ""]
			return [1, P["place_board"]] if flags.get("has_board", false) else [2, P["place_board"]]
		"works":
			if phase != "school":
				return [0, ""]
			return [3 if flags.get("saw_works", false) else 1, P["works"]]
		"speech":
			if phase != "school":
				return [0, ""]
			return [1, P["speech"]] if flags.get("saw_works", false) else [2, P["speech_locked"]]
	return [0, ""]


func _activate(id: String) -> void:
	var st: Array = _istate(id)
	if st[0] == 0:
		return
	match id:
		"plinth":
			await _look(id, "plinth_look")
		"ulita":
			if phase == "village":
				if _waiting_who == "ulita":
					_wait_left = maxf(_wait_left, 3.0)
					await _look("board", "wait_again")
				elif flags.get("poi_ulita", false):
					await _talk("Ulita", "ulita_after")
				else:
					flags["talked_ulita"] = true
					_progress()
					await _talk("Ulita", "ulita_need")
					npc("Ulita").look_at_point(prop("SampleBoard").global_position)
			elif phase == "school":
				flags["s_ulita"] = true
				await _talk("Ulita", "s_ulita")
			elif st[1] == Lines.PROMPTS["take_board"]:
				await _run_take_board()
			elif flags.get("ulita_arrived", false) or flags.get("has_board", false) or flags.get("board_placed", false):
				await _talk("Ulita", "ulita_bring_again")
			else:
				bark("ulita_running")
		"board":
			if not flags.get("board_slid", false):
				await _run_slide_board()
			elif _waiting_who == "ulita":
				_wait_left = maxf(_wait_left, 3.0)
				await _look("board", "wait_hint")
			else:
				await _look("board", "board_done")
		"marylya":
			if phase == "school":
				flags["s_marylya"] = true
				await _talk("Marylya", "s_marylya")
			elif _waiting_who == "ksenya":
				_wait_left = maxf(_wait_left, 3.0)
				await _look("loom", "wait_hint")
			elif flags.get("poi_loom", false):
				await _talk("Marylya", "marylya_after")
			elif flags.get("talked_marylya", false):
				await _talk("Marylya", "marylya_again")
			else:
				flags["talked_marylya"] = true
				_progress()
				await _talk("Marylya", "marylya_need")
		"ksenya":
			if phase == "school":
				flags["s_ksenya"] = true
				await _talk("Ksenya", "s_ksenya")
			elif _waiting_who == "ksenya":
				_wait_left = maxf(_wait_left, 3.0)
				await _look("loom", "wait_hint")
			else:
				flags["talked_ksenya"] = true
				await _talk("Ksenya", "ksenya_after" if flags.get("poi_loom", false) else "ksenya_before")
		"loom":
			if _waiting_who == "ksenya":
				_wait_left = maxf(_wait_left, 3.0)
				await _look("loom", "wait_hint")
			elif st[1] == Lines.PROMPTS["loom_call"]:
				await _run_loom_call()
			else:
				await _look("loom", "loom_look")
		"ioann":
			if phase == "school":
				flags["s_ioann"] = true
				await _talk("Ioann", "s_ioann")
			elif flags.get("poi_build", false):
				await _talk("Ioann", "ioann_after")
			elif flags.get("talked_ioann", false):
				await _talk("Ioann", "ioann_wait")
			else:
				await _run_ioann_asks()
		"stake":
			if st[0] == 2:
				await _look("stake", "stake_locked" if not flags.get("talked_ioann", false) else "ioann_wait")
			else:
				await _run_pull_rope()
		"fekla", "alena", "stepan", "lukash", "dobrynya", "zhdan", "ustinya", "gordey", "evsey":
			var node_name: String = TALKERS[id]
			if phase == "school":
				flags["s_" + id] = true
				await _talk(node_name, "s_" + id)
			elif node_name in CIRCLE and phase in ["temple", "square"] and not flags.get("convinced", false):
				if st[0] == 2:
					await _look("", "crowd_locked")
				elif id in LISTENERS:
					var first: bool = not flags.get("heard_" + id, false)
					flags["heard_" + id] = true
					_progress()
					await _talk(node_name, id + ("_listen" if first else "_again"))
				else:
					await _villager_talk(id)
			else:
				await _villager_talk(id)
		"ivas":
			if phase in ["temple", "square"]:
				if st[0] == 2:
					await _look("", "boy_before")
				elif not flags.get("heard_ivas", false):
					await _run_kneel()
				else:
					await _talk("Ivas", "boy_again")
			elif phase == "board":
				if _waiting_who == "ivas":
					_wait_left = maxf(_wait_left, 3.5)
					await _look("ivas_bench", "wait_hint")
				else:
					await _look("", "ivas_bench_wait")
			elif phase == "school":
				flags["s_ivas"] = true
				await _talk("Ivas", "s_ivas")
		"beside":
			if not flags.get("beside", false):
				await _run_beside()
			elif st[0] == 2:
				await _look("", "speak_locked")
			else:
				await _run_convince()
		"ivas_bench":
			if st[0] == 2:
				await _look("", "ivas_bench_wait")
			else:
				await _run_place_board()
		"works":
			await _run_works()
		"speech":
			if st[0] == 2:
				await _look("", "speech_locked")
			else:
				await _run_speech()


## Разговор: игрок стоит, оба смотрят друг на друга, камера — из-за плеча.
func _talk(npc_name: String, key: String) -> void:
	await _talk_lines(npc_name, Lines.LINES.get(key, []))


func _talk_lines(npc_name: String, lines: Array) -> void:
	_seq_begin()
	_talking_to = npc_name
	var n = npc(npc_name)
	player.face_toward(n.global_position)
	n.look_at_point(eu().head_top())
	await say_lines(lines)
	n.look_at_point(null)
	_talking_to = ""
	_seq_end()


## Осмотр / мысль: короткая блокировка, камера смотрит на предмет.
func _look(interact_id: String, key: String) -> void:
	_seq_begin()
	var it := get_node_or_null("Interact/I_" + interact_id) as Node3D
	if it:
		player.face_toward(it.global_position)
	await say(key)
	_seq_end()


func _villager_talk(id: String) -> void:
	var st := _vstate()
	var tbl: Dictionary = Lines.VILLAGERS.get(id, {})
	var idx := VSTATES.find(st)
	var key := ""
	for j in range(idx, -1, -1):
		if tbl.has(VSTATES[j]):
			key = VSTATES[j]
			break
	if key == "":
		for j in range(idx, VSTATES.size()):
			if tbl.has(VSTATES[j]):
				key = VSTATES[j]
				break
	if key == "":
		return
	var variants: Array = tbl[key]
	var ck := id + "/" + key
	var n := int(_vcount.get(ck, 0))
	_vcount[ck] = n + 1
	flags["v_%s_%s" % [id, st]] = true
	var first_meet: bool = phase == "village" and not flags.get("met_" + id, false)
	flags["met_" + id] = true
	if first_meet:
		_progress()
	await _talk_lines(TALKERS[id], variants[n % variants.size()])


# ================================================================ 0. intro
func _run_intro() -> void:
	_seq_begin()
	phase = "intro"
	hud.fade_to(0.0, 0.0)
	_play_loop("Ambience", "room", -22.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	phase = "village"
	_seq_end()
	if get_tree().root.has_node("ImmersionCut"):
		await get_tree().root.get_node("ImmersionCut").tree_exited
	hud.show_location_caption()
	if phase != "village" or _busy:
		return
	# Не say: если игрок уже с кем-то заговорил, мысли уступят разговору.
	await bark("intro")


# ======================================================= 1. писчая беседка
func _run_slide_board() -> void:
	_seq_begin()
	_progress()
	flags["board_slid"] = true
	var board := prop("SampleBoard")
	player.face_toward(board.global_position)
	eu().arm_pose("r", "forward", 0.3)
	await _wait(0.35)
	_sfx("slide", -6.0)
	var target := mark("BoardSlid")
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(board, "global_position", target.global_position, 0.9)
	tw.tween_property(board, "global_rotation", target.global_rotation, 0.9)
	await _wait(0.5)
	eu().arm_pose("r", "down", 0.4)
	var u = npc("Ulita")
	u.look_at_point(target.global_position)
	u.set_pose("sit", 0.5)
	await _wait(0.6)
	await say("wait_hint")
	# Теперь игрок ждёт: ребёнок проведёт черту сам.
	_waiting_who = "ulita"
	_wait_left = 4.5
	_seq_end()


func _run_ulita_writes() -> void:
	if _finished:
		return
	while _busy:
		await _wait(0.2)
	_seq_begin()
	var u = npc("Ulita")
	u.gesture("write")
	_sfx("scratch", -8.0)
	await _wait(0.6)
	_sfx("scratch", -10.0)
	await _wait(1.1)
	u.set_pose("sit", 0.5)
	u.look_at_point(eu().head_top())
	flags["poi_ulita"] = true
	_last_poi = "ulita"
	_progress()
	await say("ulita_wrote")
	u.look_at_point(prop("SampleBoard").global_position)
	u.set("idle_style", "fidget")
	_seq_end()


# ================================================================ 2. кросны
func _run_loom_call() -> void:
	_seq_begin()
	_progress()
	var m = npc("Marylya")
	var k = npc("Ksenya")
	player.face_toward(m.global_position)
	m.look_at_point(eu().head_top())
	var lines: Array = Lines.LINES["loom_call"]
	await _line(lines[0][0], lines[0][1])
	k.look_at_point(eu().head_top())
	await _line(lines[1][0], lines[1][1])
	await _line(lines[2][0], lines[2][1])
	# Марыля уступает место дочери.
	m.set_pose("stand", 0.4)
	m.arm_pose("r", "down", 0.3)
	m.arm_pose("l", "down", 0.3)
	await _wait(0.4)
	await m.walk_to(mpos("MarylyaAside"), 1.1)
	m.face_toward(mpos("LoomCenter"))
	m.look_at_point(mpos("LoomCenter") + Vector3(0, 0.9, 0))
	await k.walk_to(mpos("LoomSeat"), 1.0)
	k.face_toward(mpos("LoomCenter"), 0.3)
	k.set_pose("sit", 0.4)
	create_tween().tween_property(k, "global_position:y", mpos("LoomSeat").y, 0.4)
	k.arm_pose("r", "table", 0.4)
	k.look_at_point(mpos("LoomCenter") + Vector3(0, 0.8, 0))
	await _wait(0.5)
	await say("wait_hint")
	_waiting_who = "ksenya"
	_wait_left = 5.0
	_seq_end()


func _run_ksenya_weaves() -> void:
	if _finished:
		return
	while _busy:
		await _wait(0.2)
	_seq_begin()
	var k = npc("Ksenya")
	var m = npc("Marylya")
	k.gesture("write")
	_sfx("slide", -14.0, 1.6)
	await _wait(0.7)
	_sfx("slide", -14.0, 1.4)
	var row := prop("NewRow")
	row.visible = true
	row.scale = Vector3(0.05, 1, 1)
	create_tween().tween_property(row, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_SINE)
	await _wait(1.3)
	k.look_at_point(m.head_top())
	flags["poi_loom"] = true
	_last_poi = "loom"
	_progress()
	var lines: Array = Lines.LINES["ksenya_wove"]
	await _line(lines[0][0], lines[0][1])
	m.look_at_point(k.head_top())
	m.gesture("nod")
	await _line(lines[1][0], lines[1][1])
	m.look_at_point(eu().head_top())
	await say_lines(lines.slice(2))
	m.look_at_point(k.head_top())
	k.look_at_point(mpos("LoomCenter") + Vector3(0, 0.8, 0))
	k.set("idle_style", "fidget")
	_seq_end()


# ================================================================ 3. стройка
func _run_ioann_asks() -> void:
	flags["talked_ioann"] = true
	_progress()
	await _talk("Ioann", "ioann_need")
	# Иоанн идёт к своему колышку и ждёт там (игрок свободен).
	var io = npc("Ioann")
	await io.walk_path([mpos("IoannPath"), mpos("IoannStake")], 1.4)
	io.face_toward(mpos("StakeB"))
	io.set_pose("crouch", 0.4)
	io.arm_pose("r", "forward", 0.3)
	flags["ioann_at_stake"] = true


func _run_pull_rope() -> void:
	_seq_begin()
	_progress()
	player.face_toward(mpos("StakeA"))
	eu().set_pose("crouch", 0.5)
	eu().arm_pose("r", "forward", 0.4)
	await _wait(0.6)
	var rope := prop("Rope")
	rope.visible = true
	rope.scale = Vector3(1, 1, 0.02)
	_sfx("scratch", -14.0, 0.7)
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(rope, "scale", Vector3.ONE, 0.9)
	await _wait(1.0)
	eu().set_pose("stand", 0.5)
	eu().arm_pose("r", "down", 0.4)
	var io = npc("Ioann")
	io.set_pose("stand", 0.4)
	io.arm_pose("r", "hold", 0.3)
	io.look_at_point(eu().head_top())
	flags["poi_build"] = true
	_last_poi = "build"
	await say("rope_done")
	io.look_at_point(null)
	_seq_end()
	io.face_toward(mpos("StakeB"))


# ========================================= 4. по следам мальчика: храм, торг
func _delayed_to_temple() -> void:
	await _wait(1.5)
	while _busy:
		await _wait(0.2)
	_run_to_temple()


## Все три дела сделаны. Евфросиния расспрашивает о мальчике того, у кого
## закончила последнее дело, и сама решает поискать его у храма.
func _run_to_temple() -> void:
	var who: String = {"ulita": "Ulita", "loom": "Marylya", "build": "Ioann"}.get(_last_poi, "")
	phase = "temple_door"
	_progress()
	var lines: Array = Lines.LINES["all_done"]
	if who != "" and player.global_position.distance_to(npc(who).global_position) < LEAD_DIST:
		await _talk_lines(who, Lines.LINES["lead_" + _last_poi] + lines)
	else:
		_seq_begin()
		await say_lines(lines)
		_seq_end()


## У двери храма мальчика уже нет — только след. Фёкла подсказывает, куда он
## убежал, и с площади доносится шум. Круг собирается, пока Евфросиния далеко.
func _run_temple_door() -> void:
	_seq_begin()
	_progress()
	phase = "temple"
	_road_from = player.global_position
	_gather_crowd()
	var f = npc("Fekla")
	var lines: Array = Lines.LINES["temple_door"]
	await _line(lines[0][0], lines[0][1])
	player.face_toward(f.global_position)
	await _line(lines[1][0], lines[1][1])
	# Оборачивается на оклик всем корпусом: поворот одной головы на модели не виден.
	f.face_toward(player.global_position, 0.6)
	await _wait(0.4)
	await say_lines(lines.slice(2))
	f.face_toward(f.global_position - Basis(Vector3.UP, _home["Fekla"][1]).z, 0.8)
	_play_loop("Crowd", "crowd", -44.0)
	_fade_player("Crowd", -30.0, 3.0)
	player.face_toward(mpos("IvasCenter"))
	await say("temple_noise")
	_seq_end()


## Подошла к площади: круг людей вокруг мальчика, крик.
func _run_arrive() -> void:
	_seq_begin()
	_progress()
	phase = "square"
	_gather_crowd()
	var center := mpos("IvasCenter")
	_sfx3d("shout", center + Vector3(0, 1.6, 0), 10.0)
	_sfx("shout", -14.0)
	player.face_toward(center)
	_play_loop("Crowd", "crowd", -30.0)
	_fade_player("Crowd", -4.0, 3.0)
	await _line("torg", Lines.LINES["shout"][0][1])
	await say("shout_thought")
	_seq_end()
	bark("crowd_barks")


func _gather_crowd() -> void:
	var center := mpos("IvasCenter")
	var b = npc("Ivas")
	b.global_position = center
	b.rotation.y = mark("IvasCenter").rotation.y
	b.set_present(true)
	b.set_pose("kneel", 0.0)
	for n in CIRCLE:
		var p = npc(n)
		p.set_pose("stand", 0.0)
		p.global_position = mpos("C_" + n)
		p.face_toward(center, 0.0)
		p.look_at_point(center + Vector3(0, 0.5, 0), 0.0)
	npc("Gordey").arm_pose("r", "up", 0.0)
	npc("Zhdan").arm_pose("r", "forward", 0.0)
	# Улита с дощечкой-образцом — рядом, у края круга.
	var u = npc("Ulita")
	u.set_pose("stand", 0.0)
	u.look_at_point(null, 0.0)
	u.arm_pose("r", "hold", 0.0)
	u.hold_prop(prop("SampleBoard"), Vector3(0, 0.05, -0.12), Vector3(deg_to_rad(-70), 0, 0))
	u.global_position = mpos("UlitaWait")
	u.rotation.y = mark("UlitaWait").rotation.y
	u.set("idle_style", "fidget")
	flags["ulita_arrived"] = true


# ================================================================ 5. торг
func _run_beside() -> void:
	var center := mpos("IvasCenter")
	_seq_begin()
	_progress()
	flags["beside"] = true
	player.face_toward(npc("Zhdan").global_position)
	for n in CIRCLE:
		var p = npc(n)
		p.look_at_point(eu().head_top())
	npc("Zhdan").arm_pose("r", "down", 0.5)
	npc("Gordey").arm_pose("r", "forward", 0.6)
	npc("Ivas").look_at_point(eu().head_top())
	_fade_player("Crowd", -14.0, 1.2)
	await _wait(1.6)
	await say("beside_reaction")
	for n in CIRCLE:
		npc(n).look_at_point(center + Vector3(0, 0.6, 0))
	npc("Ivas").look_at_point(null)
	_seq_end()


func _run_kneel() -> void:
	_seq_begin()
	_progress()
	flags["heard_ivas"] = true
	var b = npc("Ivas")
	player.face_toward(b.global_position)
	eu().set_pose("kneel_idle", 0.5)
	b.gesture("flinch")
	await _wait(1.0)
	b.look_at_point(eu().head_top())
	var lines: Array = Lines.LINES["boy_listen"]
	for i in lines.size():
		if i == 4:
			# Своё решение мальчика: протягивает хлеб Ждану.
			b.face_toward(npc("Zhdan").global_position, 0.4)
			b.arm_pose("r", "offer", 0.5)
			npc("Zhdan").look_at_point(b.head_top())
		await _line(lines[i][0], lines[i][1])
		if i == 1:
			b.look_at_point(null)
	eu().set_pose("stand", 0.5)
	await _wait(0.4)
	_seq_end()


func _run_convince() -> void:
	var center := mpos("IvasCenter")
	_seq_begin()
	_progress()
	var toward_crowd: Vector3 = npc("Zhdan").global_position - player.global_position
	player.face_toward(player.global_position + toward_crowd.rotated(Vector3.UP, deg_to_rad(30.0)))
	var lines: Array = Lines.LINES["speak_people"]
	var z = npc("Zhdan")
	var g = npc("Gordey")
	var u = npc("Ustinya")
	var e = npc("Evsey")
	for n in CIRCLE:
		npc(n).look_at_point(eu().head_top())
	await _line(lines[0][0], lines[0][1])
	g.arm_pose("r", "down", 0.6)
	await _line(lines[1][0], lines[1][1])
	z.look_at_point(npc("Ivas").head_top())
	await _line(lines[2][0], lines[2][1])
	u.look_at_point(u.global_position + (center - u.global_position).normalized() * 1.0)
	e.gesture("nod")
	await _line(lines[3][0], lines[3][1])
	await _line(lines[4][0], lines[4][1])
	# Пауза: гул стихает, никто не говорит.
	_fade_player("Crowd", -26.0, 1.5)
	await _wait(1.8)
	# Ждан берёт хлеб, ломает и отдаёт половину.
	var ivas = npc("Ivas")
	var bread := prop("Bread")
	await _wait(0.8)
	z.hold_prop(bread, Vector3(0, 0.02, -0.05))
	z.arm_pose("r", "forward", 0.3)
	ivas.arm_pose("r", "down", 0.4)
	await _wait(0.8)
	bread.visible = false
	var half := prop("BreadHalf")
	half.visible = true
	z.hold_prop(half, Vector3(0, 0.02, -0.05))
	_sfx("scratch", -18.0)
	await _wait(0.5)
	await _line(Lines.LINES["crowd_after"][0][0], Lines.LINES["crowd_after"][0][1])
	ivas.hold_prop(half, Vector3(0, 0.02, -0.05))
	ivas.arm_pose("r", "chest", 0.4)
	z.arm_pose("r", "down", 0.4)
	ivas.gesture("nod")
	flags["convinced"] = true
	ivas.look_at_point(eu().head_top())
	await _line(Lines.LINES["crowd_after"][1][0], Lines.LINES["crowd_after"][1][1])
	eu().gesture("beckon")
	ivas.look_at_point(null)
	_fade_player("Crowd", -32.0, 4.0)
	await _wait(1.0)
	# Круг расходится — каждый сразу на своём месте (под короткое затемнение).
	hud.fade_to(1.0, 0.35)
	await _wait(0.4)
	for n in CIRCLE:
		_go_home(n)
	_ivas_to_bench()
	cam.clear_focus()
	hud.fade_to(0.0, 0.5)
	phase = "board"
	await _wait(0.5)
	_seq_end()


func _go_home(n: String) -> void:
	var p = npc(n)
	p.look_at_point(null, 0.0)
	p.arm_pose("r", "down", 0.0)
	p.global_position = _home[n][0]
	p.rotation.y = _home[n][1]
	if n == "Evsey":
		p.set_pose("sit", 0.0)


func _ivas_to_bench() -> void:
	var b = npc("Ivas")
	b.set("idle_style", "still")
	b.global_position = mpos("IvasBench")
	b.rotation.y = mark("IvasBench").rotation.y
	b.set_pose("kneel", 0.0)
	flags["ivas_at_bench"] = true


# ================================================================ 6. дощечка
func _run_take_board() -> void:
	_seq_begin()
	_progress()
	var u = npc("Ulita")
	player.face_toward(u.global_position)
	u.face_toward(player.global_position)
	u.look_at_point(eu().head_top())
	u.arm_pose("r", "offer", 0.4)
	await say("ulita_bring")
	eu().hold_prop(prop("SampleBoard"), Vector3(0, 0.05, -0.12), Vector3(deg_to_rad(-70), 0, 0))
	eu().arm_pose("r", "hold", 0.3)
	u.arm_pose("r", "down", 0.4)
	u.gesture("nod")
	flags["has_board"] = true
	u.look_at_point(npc("Ivas").head_top())
	_seq_end()


func _run_place_board() -> void:
	_seq_begin()
	_progress()
	var b = npc("Ivas")
	player.face_toward(b.global_position)
	var board := prop("SampleBoard")
	var top := mark("IvasBoardTop")
	var gxf := board.global_transform
	board.get_parent().remove_child(board)
	props.add_child(board)
	board.global_transform = gxf
	eu().set_pose("crouch", 0.4)
	eu().arm_pose("r", "forward", 0.3)
	_sfx("slide", -8.0)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(board, "global_position", top.global_position, 0.8)
	tw.tween_property(board, "global_rotation", top.global_rotation, 0.8)
	await _wait(0.9)
	eu().arm_pose("r", "down", 0.4)
	eu().set_pose("stand", 0.4)
	flags["has_board"] = false
	flags["board_placed"] = true
	b.look_at_point(top.global_position)
	await _wait(0.5)
	await say("ivas_board_wait")
	_waiting_who = "ivas"
	_wait_left = 5.5
	_seq_end()


func _run_ivas_writes() -> void:
	if _finished:
		return
	while _busy:
		await _wait(0.2)
	_seq_begin()
	var b = npc("Ivas")
	b.look_at_point(eu().head_top())
	await _wait(0.8)
	b.look_at_point(mpos("IvasBoardTop"))
	b.arm_pose("r", "table", 0.5)
	await _wait(0.5)
	_sfx("scratch", -10.0)
	var glow := prop("BoardTrace") as Label3D
	create_tween().tween_property(glow, "modulate:a", 1.0, 1.4)
	await _wait(1.5)
	b.arm_pose("r", "down", 0.4)
	b.look_at_point(eu().head_top())
	flags["ivas_wrote"] = true
	await say("ivas_wrote")
	await _run_timeskip()


func _run_timeskip() -> void:
	_seq_begin()
	_sfx("whoosh", -6.0)
	_sfx("glitch", -14.0)
	_set_glitch(0.35, 0.0)
	hud.fade_to(1.0, 1.2)
	await _wait(1.3)
	_set_glitch(0.0, 0.0)
	hud.show_card(Lines.CARDS["skip_title"], Lines.CARDS["skip_sub"], "", 0.6)
	_setup_school()
	await _wait(2.8)
	hud.hide_card(0.6)
	hud.fade_to(0.0, 1.4)
	phase = "school"
	await _wait(1.2)
	_seq_end()


## Печать речи по буквам, начиная с from. E допечатывает сразу.
func _type_speech(text: String, from: int, step: float) -> void:
	_line_skip = false
	eu().set_speaking(true)
	hud.start_typing_sound()
	for c in range(from, text.length() + 1):
		if _line_skip:
			break
		hud.set_line_text(text, c)
		await _wait(step)
	hud.stop_typing_sound()
	eu().set_speaking(false)
	hud.set_line_text(text, -1)


## Школа при обители, годы спустя: под открытым небом, на месте кельи —
## парты, аналой и полка с работами (Level/Village/SchoolYard).
func _setup_school() -> void:
	hud.set_place_label("ПОЛОЦК · ШКОЛА ПРИ ОБИТЕЛИ")
	for p in ["Crowd", "Birds"]:
		var pl := audio.get_node_or_null(p)
		if pl:
			pl.stop()
	_play_loop("Kids", "kids", -18.0)
	var yard := level.get_node("Village/SchoolYard") as Node3D
	yard.visible = true
	yard.process_mode = Node.PROCESS_MODE_INHERIT
	var sun := $Sun as DirectionalLight3D
	sun.rotation_degrees = Vector3(-28, -60, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	# Дощечка-образец — на полке среди работ учеников.
	var board := prop("SampleBoard")
	if board.get_parent() != props:
		board.get_parent().remove_child(board)
		props.add_child(board)
	board.global_transform = mark("WorksBoard").global_transform
	var cast := {
		"Ulita": ["S_Ulita", "stand"], "Ivas": ["S_Ivas", "sit"], "Ksenya": ["S_Kid1", "sit"],
		"Kid2": ["S_Kid2", "sit"], "Kid3": ["S_Kid3", "sit"], "Zhdan": ["S_Zhdan", "stand"],
		"Marylya": ["S_Marylya", "stand"], "Ioann": ["S_Ioann", "stand"], "Fekla": ["S_Fekla", "stand"],
	}
	for a in actors.get_children():
		if a == player:
			continue
		var nm := String(a.name)
		if cast.has(nm):
			a.set_present(true)
			_place(nm, cast[nm][0], cast[nm][1])
		else:
			a.set_present(false)
	prop("BreadHalf").visible = false
	for n in ["Ivas", "Ksenya", "Kid2", "Kid3"]:
		npc(n).arm_pose("r", "table", 0.0)
	npc("Zhdan").hold_prop(prop("Basket"), Vector3(0, -0.05, -0.12))
	npc("Zhdan").arm_pose("r", "hold", 0.0)
	npc("Ioann").arm_pose("r", "down", 0.0)
	prop("Plan").visible = false
	npc("Marylya").arm_pose("r", "down", 0.0)
	npc("Marylya").arm_pose("l", "down", 0.0)
	npc("Ulita").arm_pose("r", "down", 0.0)
	npc("Ulita").set("idle_style", "watch")
	npc("Ivas").set("idle_style", "hunch")
	player.place(mpos("S_Player"), mark("S_Player").rotation.y)
	eu().arm_pose("r", "down", 0.0)
	eu().set_pose("stand", 0.0)
	cam.clear_focus()
	cam.snap()


func _place(n: String, m: String, pose: String) -> void:
	var a = npc(n)
	var mk := mark(m)
	a.global_position = mk.global_position
	a.rotation.y = mk.global_rotation.y
	a.set_pose(pose, 0.0)
	a.look_at_point(null, 0.0)


# =============================================================== 7. школа
func _run_works() -> void:
	_seq_begin()
	_progress()
	flags["saw_works"] = true
	player.face_toward(mpos("WorksBoard"))
	await _wait(0.6)
	await say("works")
	_seq_end()


func _run_speech() -> void:
	_prepare_vera()
	_seq_begin()
	_progress()
	phase = "speech"
	_update_objective()
	player.face_toward(mpos("S_Kid2"))
	for n in ["Ulita", "Ivas", "Ksenya", "Zhdan", "Marylya", "Ioann", "Fekla", "Kid2", "Kid3"]:
		npc(n).look_at_point(eu().head_top())
	await say("speech_hush")
	# Тишина перед речью.
	_fade_player("Kids", -60.0, 1.6)
	_fade_player("Ambience", -40.0, 1.6)
	_play_loop("Hum", "hum", -60.0)
	_fade_player("Hum", -26.0, 2.0)
	await _wait(2.0)
	for i in Lines.SPEECH.size():
		await _speech_phrase(i)
	await _run_rupture()


func _speech_phrase(i: int) -> void:
	var ph: Dictionary = Lines.SPEECH[i]
	var addr := String(ph["addressee"])
	var target_pos: Vector3
	match addr:
		"zhdan":
			target_pos = npc("Zhdan").global_position
		"ivas":
			target_pos = npc("Ivas").global_position
		_:
			target_pos = mpos("KidsCenter")
	player.face_toward(target_pos, 0.5)
	await _wait(0.7)
	var cue: Array = ph["cue"]
	if addr == "ivas":
		npc("Ivas").look_at_point(npc("Ivas").global_position + Vector3(0, 0.3, -0.6))
	await _line(cue[0], cue[1], 0.4)
	if addr == "ivas":
		await _wait(1.0)  # его молчание
	var attempt := 0
	while true:
		var first := String(ph["first"] if attempt == 0 else ph["retry"])
		# Первая половина звучит сама.
		_qte_state = "typing"
		_line_gen += 1
		hud.show_line("eu", first, "")
		await _type_speech(first, 0, 0.045)
		_qte_state = "pre"
		await _wait(0.55)
		# Окно: пауза, знак, колокольчик, золотой цвет строки, гул стихает.
		hud.set_line_text(first, -1, Color(0.88, 0.75, 0.45))
		_sfx("bell", -10.0)
		_fade_player("Hum", -34.0, 0.3)
		_qte_t = 0.0
		_qte_hits = 0
		_qte_sub_hits = 0
		_qte_pull_px = 0.0
		_qte_hold_ok = false
		_qte_phrase_idx = i
		var seq: Array = QTE_SEQUENCES[i]
		_qte_goal = seq.size()
		_qte_window = float(QTE_WINDOWS[i])
		_qte_hint = String(QTE_HINTS[i])
		_qte_pressed = false
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_qte_state = "window"
		hud.qte_show(0.0, _qte_hint, 0.0, _qte_ui_steps(i), 0)
		var base_glitch: float = [0.12, 0.20, 0.31][i]
		_set_glitch(base_glitch, 0.0, [0.12, 0.34, 0.58][i])
		while _qte_t < _qte_window and not _qte_pressed:
			await _wait(0.02)
		if _qte_pressed:
			_qte_state = "done"
			_cooldown = 0.5   # последнее нажатие QTE не должно пролистнуть фразу
			hud.qte_hide(true)
			_sfx("bell", -16.0, 1.45 + i * 0.12)
			var second := String(ph["second"])
			var full := first + " " + second
			await _type_speech(full, first.length() + 1, 0.04)
			_after_phrase(i)
			await _hold_line(_line_gen, Game.read_time(full))
			_qte_state = ""
			hud.hide_line()
			return
		# Пропуск — мягкий повтор той же мысли.
		_qte_state = "retry"
		_set_glitch(i * 0.05, 0.0, i * 0.16)
		hud.qte_hide(false)
		hud.show_line("Она", Lines.SPEECH_RETRY_NOTE)
		_fade_player("Hum", -26.0, 0.8)
		await _hold_line(_line_gen, Game.read_time(Lines.SPEECH_RETRY_NOTE))
		attempt += 1


func _qte_ui_steps(phrase_idx: int) -> Array:
	var seq: Array = QTE_SEQUENCES[clampi(phrase_idx, 0, QTE_SEQUENCES.size() - 1)]
	var steps: Array = []
	for idx in seq.size():
		var item: Dictionary = seq[idx]
		var mode := String(item.get("mode", "tap"))
		var sub := 0.0
		var held := false
		if idx == _qte_hits:
			if mode == "double":
				sub = float(_qte_sub_hits) * 0.5
			elif mode == "hold_pull":
				sub = clampf(_qte_pull_px / QTE_PULL_TARGET, 0.0, 1.0)
				held = _qte_hold_ok
		steps.append({
			"label": String(item.get("label", "E")),
			"mode": mode,
			"sub": sub,
			"held": held,
		})
	return steps


func _register_qte_hit() -> void:
	if _qte_hits >= _qte_goal:
		return
	_qte_hits += 1
	_qte_sub_hits = 0
	_qte_pull_px = 0.0
	_qte_hold_ok = false
	hud.play_click()
	hud.qte_hit()
	var step := float(_qte_hits) / float(maxi(_qte_goal, 1))
	var base_break: float = [0.12, 0.34, 0.58][_qte_phrase_idx]
	var gain: float = [0.14, 0.22, 0.26][_qte_phrase_idx]
	var next_break := clampf(base_break + step * gain, 0.0, 0.90)
	var base_int: float = [0.12, 0.20, 0.31][_qte_phrase_idx]
	var next_intensity := clampf(base_int + step * 0.14, 0.0, 0.48)
	_set_glitch(next_intensity, 0.0, next_break)
	_pulse_glitch(0.82 + 0.18 * step, 0.30)
	cam.shake(0.30 + float(_qte_hits) * 0.12)
	_play_one_shot(SND_WALL_CRACK, -9.0 + float(_qte_hits) * 1.2, 0.95 + float(_qte_hits) * 0.08)
	_sfx("bell", -18.0, 1.2 + float(_qte_hits) * 0.10)
	if _qte_hits >= _qte_goal:
		_qte_pressed = true


func _register_qte_miss() -> void:
	hud.qte_miss()
	_qte_t += 0.22
	cam.shake(0.22)
	_play_one_shot(SND_WALL_CRACK, -10.0, 0.62)


func _after_phrase(i: int) -> void:
	_set_glitch([0.10, 0.18, 0.29][i], 0.0, [0.24, 0.52, 0.80][i])
	_pulse_glitch(1.0, 0.42)
	hud.set("nit_sync", [88.4, 69.2, 41.8][i])
	_sfx("glitch", -16.0 + i * 2.5)
	_play_one_shot(SND_WALL_CRACK, -6.0, 0.88)
	cam.shake(0.45 + i * 0.2)
	for wall in find_children("NitWall*", "", true, false):
		if wall.has_method("set_strength"):
			wall.call("set_strength", 0.62 + 0.15 * (i + 1))
	match i:
		0:
			npc("Zhdan").gesture("nod")
		1:
			npc("Ivas").look_at_point(eu().head_top())
		2:
			npc("Ulita").gesture("nod")
			npc("Kid2").gesture("nod")


const VERA_PATH := "res://chapters/vera/vera.tscn"


var _vera_pending: Node
var _preparing := false


func _prepare_vera() -> void:
	var tree := get_tree()
	if tree.current_scene != self or _preparing or _vera_pending:
		return
	if ResourceLoader.load_threaded_request(VERA_PATH, "PackedScene") != OK:
		return
	_preparing = true
	while ResourceLoader.load_threaded_get_status(VERA_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	var packed := ResourceLoader.load_threaded_get(VERA_PATH) as PackedScene
	if packed:
		_vera_pending = packed.instantiate()
		await tree.process_frame
		await _vera_pending.prepare_collision(tree)
	_preparing = false


func _run_rupture() -> void:
	_prepare_vera()
	_finished = true
	player.set("control_enabled", false)
	cam.set("input_enabled", false)
	hud.clear_prompt()
	hud.set_objective("")
	hud.set("nit_alert", "НИТЬ ПАМЯТИ · СБОЙ МАТРИЦЫ")

	# Фаза 1 (0..1.4с): напряжение, сбой синхронизации, фигуры начинают мигать в ASCII, камера ближе.
	for wall in find_children("NitWall*", "", true, false):
		if wall.has_method("set_strength"):
			wall.call("set_strength", 1.15)
	var rise := create_tween()
	var initial := Vector3(_glitch, _rupture, _break_lvl)
	rise.tween_method(func(v: float) -> void:
		var state := initial.lerp(Vector3(0.52, 0.04, 0.84), v)
		_set_glitch(state.x, state.y, state.z)
	, 0.0, 1.0, 1.05)
	var cam_tw := create_tween().set_parallel(true)
	cam_tw.tween_property(cam, "distance", 2.25, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_tw.tween_property(cam, "fov", 63.0, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade_player("Hum", -14.0, 1.8)
	var hum_p := audio.get_node_or_null("Hum") as AudioStreamPlayer
	if hum_p:
		create_tween().tween_property(hum_p, "pitch_scale", 1.38, 4.0)

	for step_i in 3:
		_play_one_shot(SND_WALL_BEEP, -12.0 + step_i * 2.0, 1.08 + step_i * 0.14)
		_pulse_glitch(0.38 + step_i * 0.15, 0.28)
		cam.shake(0.35 + step_i * 0.15)
		hud.set("nit_sync", [31.5, 14.2, 0.0][step_i])
		await _wait(0.45 - step_i * 0.08)

	# Фаза 2 (1.4..4.0с): разрывы матрицы и силуэты распадаются в белорусский ASCII-поток и сандевистан.
	hud.set("nit_alert", "РАЗРЫВ НИТИ · РАСПАД ПОТОКА")
	_sfx("rupture", -5.0)
	var shatter_p := _play_one_shot(SND_WALL_SHATTER, -7.0, 1.0)
	var wind_p := _play_one_shot(SND_WALL_WIND, -10.0, 1.0, 35.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _set_glitch(lerpf(0.52, 0.94, v), lerpf(0.04, 0.64, v), lerpf(0.84, 1.0, v)), 0.0, 1.0, 2.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for hit_i in 5:
		_pulse_glitch(0.72 + hit_i * 0.07, 0.34)
		_play_one_shot(SND_WALL_CRACK if hit_i % 2 == 0 else SND_WALL_BEEP, -9.0, 1.15 + hit_i * 0.08)
		cam.shake(0.75 + hit_i * 0.25)
		await _wait(0.50)

	# Фаза 3 (4.0..5.2с): финальный пролом и вспышка в титр.
	var tw_end := create_tween()
	glitch_rect.material = glitch_rect.material.duplicate()
	tw_end.tween_method(func(v: float) -> void:
		_set_glitch(lerpf(0.94, 1.0, v), lerpf(0.64, 0.81, v), 1.0)
		glitch_rect.material.set_shader_parameter("detach_world", v)
	, 0.0, 1.0, 1.15).set_trans(Tween.TRANS_SINE)
	cam.shake(2.0)
	if shatter_p:
		create_tween().tween_property(shatter_p, "volume_db", -38.0, 1.0)
	if wind_p:
		create_tween().tween_property(wind_p, "volume_db", -38.0, 1.0)
	await _wait(1.25)

	for p in _all_players():
		p.stop()
	_set_glitch(1.0, 0.81, 1.0)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_tree().current_scene == self:
		while _preparing or get_tree().paused:
			await get_tree().process_frame
		if _vera_pending:
			var tree := get_tree()
			var veil := preload("res://chapters/transitions/vera_reveal.gd").new()
			tree.root.add_child(veil)
			glitch_rect.hide()
			await tree.process_frame
			await tree.process_frame
			var next := _vera_pending
			_vera_pending = null # change_scene_to_node exits this chapter immediately.
			if tree.change_scene_to_node(next) == OK:
				_signal_sent = true
				chapter_finished.emit()
				return
			next.free()
			veil.queue_free()
			glitch_rect.show()
		push_error("Не удалось открыть главу Веры")
	hud.show_final(Lines.CARDS["end_title"], Lines.CARDS["end_sub"])
	await _wait(0.4)
	if not _signal_sent:
		_signal_sent = true
		chapter_finished.emit()


# ==================================================================== audio
func _make_sounds() -> void:
	_streams = VILLAGE_SOUNDS.get_meta("streams").duplicate()
	for k in sound_overrides:
		if sound_overrides[k] is AudioStream:
			_streams[k] = sound_overrides[k]


## Петля: если у узла уже есть stream (файл художника) — играет его.
func _play_loop(node_name: String, key: String, db: float) -> void:
	var p := audio.get_node_or_null(node_name)
	if p == null:
		return
	if p.stream == null:
		p.stream = _streams[key]
	p.volume_db = db
	if not p.playing:
		p.play()


func _fade_player(node_name: String, db: float, dur: float) -> void:
	var p := audio.get_node_or_null(node_name)
	if p == null:
		return
	create_tween().tween_property(p, "volume_db", db, dur)


func _sfx(key: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _streams[key]
	p.volume_db = db
	p.pitch_scale = pitch
	audio.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _sfx3d(key: String, pos: Vector3, db := 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _streams[key]
	p.volume_db = db
	p.unit_size = 12.0
	audio.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func _update_audio(delta: float) -> void:
	if _finished or phase in ["speech", "school"]:
		return
	# Птицы — то тут, то там вокруг Евфросинии.
	_bird_t -= delta
	if _bird_t <= 0.0:
		_bird_t = _rng.randf_range(3.0, 7.0)
		var b := audio.get_node_or_null("Birds") as AudioStreamPlayer3D
		if b:
			var a := _rng.randf() * TAU
			b.global_position = player.global_position + Vector3(cos(a) * 7.0, 4.0, sin(a) * 7.0)
			b.stream = _streams["birds"][_rng.randi() % 3]
			b.pitch_scale = _rng.randf_range(0.9, 1.15)
			b.play()


func _play_one_shot(stream: AudioStream, db := -8.0, pitch := 1.0, from_sec := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	audio.add_child(p)
	p.finished.connect(p.queue_free)
	p.play(from_sec)
	return p


# =================================================================== glitch
func _set_glitch(intensity: float, rupture: float, break_lvl := -1.0) -> void:
	_glitch = intensity
	_rupture = rupture
	if break_lvl >= 0.0:
		_break_lvl = break_lvl
	var m := glitch_rect.material as ShaderMaterial
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("rupture", rupture)
	m.set_shader_parameter("break_lvl", _break_lvl)
	glitch_rect.visible = intensity > 0.001 or rupture > 0.001 or _break_lvl > 0.001


func _pulse_glitch(strength := 1.0, dur := 0.32) -> void:
	var m := glitch_rect.material as ShaderMaterial
	if _pulse_tween:
		_pulse_tween.kill()
	m.set_shader_parameter("pulse", strength)
	glitch_rect.visible = true
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(m, "shader_parameter/pulse", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
