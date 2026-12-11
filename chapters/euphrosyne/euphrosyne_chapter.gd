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
## беседка, кросны, стройка) и разговор с каждым жителем → идти к храму: перед
## ним уже стоят все с мальчиком → дощечка-образец → скачок во времени: школа
## под открытым небом на месте кельи (парты, аналой) → слово (QTE) → разрыв НИТИ.
##
## Жители не ходят: до схода стоят на своих местах, а в постановке
## переносятся в нужную точку мгновенно (npc.walk_to — телепорт).

signal chapter_finished

const Lines := preload("res://chapters/euphrosyne/lines_ru.gd")
const Bank := preload("res://chapters/euphrosyne/scripts/audio_bank.gd")

const ACTION_KEYS := [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
const IDLE_HINT_TIME := 40.0
const QTE_WINDOW := 2.6
const ARRIVE_DIST := 12.0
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
const VSTATES := ["morning", "late", "crowd", "after"]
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
var _glitch := 0.0
var _rupture := 0.0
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
	_run_intro()


func _exit_tree() -> void:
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


## Одна реплика: печать по буквам + пауза по длине текста, клик/E/Space — дочитать быстрее.
func _line(sp: String, text: String, extra := 0.0) -> void:
	_line_gen += 1
	var gen := _line_gen
	hud.show_line(sp, text)
	_line_skip = false
	var dur := maxf(hud.get_reveal_duration(text) + 1.1, 1.5 + text.length() * 0.055 + extra)
	var t := 0.0
	while t < dur:
		await _wait(0.05)
		t += 0.05
		if gen != _line_gen:
			return
		if _line_skip and not hud.is_revealing():
			break
	_line_skip = false
	if gen == _line_gen:
		hud.hide_line()


func say(key: String) -> void:
	await say_lines(Lines.LINES.get(key, []))


func say_lines(lines: Array) -> void:
	for l in lines:
		await _line(l[0], l[1])


## Реплики «на ходу»: не блокируют игрока; уступают любой новой реплике.
func bark(key: String) -> void:
	_line_gen += 1
	var gen := _line_gen
	for l in Lines.LINES.get(key, []):
		if gen != _line_gen:
			return
		hud.show_line(l[0], l[1])
		await _wait(1.3 + String(l[1]).length() * 0.05)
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


## Все три дела сделаны и с каждым жителем поговорили.
func _village_done() -> bool:
	return _pois_done() == 3 and _met_count() == VILLAGERS_ALL.size()


# ================================================================ objective
func _update_objective() -> void:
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
				t += "\n  %s  %s" % [ok if flags.get(k, false) else "·", O[k]]
			var met := _met_count()
			t += "\n  %s  %s (%d/%d)" % [ok if met == VILLAGERS_ALL.size() else "·", O["talk_all"], met, VILLAGERS_ALL.size()]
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
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	return k.pressed and not k.echo and (k.physical_keycode in ACTION_KEYS or k.keycode in ACTION_KEYS)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and not _finished and phase != "intro" and not hud.is_title_playing() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if hud.is_title_playing():
		if not event.is_echo() and (event.is_action_pressed("ui_accept") or _is_action_key(event)):
			hud.skip_title_card()
			get_viewport().set_input_as_handled()
		return
	if not event.is_echo() and (event.is_action_pressed("ui_accept") or _is_action_key(event)):
		get_viewport().set_input_as_handled()
		_on_action()
		return
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().set_input_as_handled()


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
			_line_gen += 1
			hud.hide_line()


func _on_action() -> void:
	if hud.is_title_playing():
		hud.skip_title_card()
		return
	if _finished:
		return
	if _qte_state != "":
		if _qte_state == "window" and not _qte_pressed:
			hud.play_click()
			_qte_pressed = true
		return
	if hud.line_visible():
		if hud.is_revealing():
			hud.play_click()
			hud.complete_reveal()
			return
		if _busy:
			hud.play_click()
			_line_skip = true
			return
		if _target == null:
			hud.play_click()
			_line_gen += 1
			hud.hide_line()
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
		hud.qte_show(clampf(_qte_t / QTE_WINDOW, 0, 1), Lines.PROMPTS["qte"])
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
	if phase == "temple" and not flags.get("arrived", false) and pp.distance_to(mpos("IvasCenter")) < ARRIVE_DIST:
		flags["arrived"] = true
		_run_arrive()
	if _idle_t > IDLE_HINT_TIME and not hud.line_visible():
		_idle_t = 0.0
		var key := ""
		match phase:
			"village":
				key = "idle_village"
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
	cam.focus_on(n.global_position + Vector3(0, 1.0, 0))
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
		cam.focus_on(it.global_position, 0.35, 1.6)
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
	hud.fade_to(1.0, 0.0)
	_play_loop("Ambience", "room", -22.0)
	await hud.play_title_card()
	hud.fade_to(0.0, 1.2)
	await _wait(1.0)
	await say("intro")
	phase = "village"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_seq_end()


# ======================================================= 1. писчая беседка
func _run_slide_board() -> void:
	_seq_begin()
	_progress()
	flags["board_slid"] = true
	var board := prop("SampleBoard")
	await player.step_to(mpos("BoardPush"))
	player.face_toward(board.global_position)
	cam.focus_on(mpos("BoardSlid"), 0.4)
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
	u.set_pose("bend", 0.5)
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
	cam.focus_on(mpos("BoardSlid"), 0.4)
	var u = npc("Ulita")
	u.gesture("write")
	_sfx("scratch", -8.0)
	await _wait(0.6)
	_sfx("scratch", -10.0)
	var letter := prop("TabletLetter") as Label3D
	create_tween().tween_property(letter, "modulate:a", 1.0, 1.0)
	await _wait(1.1)
	u.set_pose("sit", 0.5)
	u.look_at_point(eu().head_top())
	flags["poi_ulita"] = true
	_progress()
	await say("ulita_wrote")
	u.look_at_point(prop("TabletLetter").global_position)
	u.set("idle_style", "fidget")
	_seq_end()


# ================================================================ 2. кросны
func _run_loom_call() -> void:
	_seq_begin()
	_progress()
	var m = npc("Marylya")
	var k = npc("Ksenya")
	player.face_toward(m.global_position)
	cam.focus_on(mpos("LoomCenter"), 0.4)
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
	cam.focus_on(mpos("LoomCenter"), 0.4)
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
	_progress()
	var lines: Array = Lines.LINES["ksenya_wove"]
	await _line(lines[0][0], lines[0][1])
	m.look_at_point(k.head_top())
	m.gesture("nod")
	await _line(lines[1][0], lines[1][1])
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
	await player.step_to(mpos("StakeSpot"))
	player.face_toward(mpos("StakeA"))
	cam.focus_on(mpos("RopeMid"), 0.5)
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
	await say("rope_done")
	io.look_at_point(null)
	_seq_end()
	# Возвращается к своим чертежам.
	await io.walk_path([mpos("IoannPath"), _home["Ioann"][0]], 1.3)
	io.rotation.y = _home["Ioann"][1]


# ======================================================= 4. к храму
func _delayed_to_temple() -> void:
	await _wait(1.5)
	while _busy:
		await _wait(0.2)
	_run_to_temple()


## Всё сделано — пора к храму. Пока Евфросиния идёт, перед храмом уже
## стоят все с мальчиком (их переносит сюда сразу, без ходьбы).
func _run_to_temple() -> void:
	_seq_begin()
	await say("all_done")
	var near: bool = player.global_position.distance_to(mpos("IvasCenter")) < GATHER_HIDE_DIST
	if near:
		hud.fade_to(1.0, 0.35)
		await _wait(0.4)
	_gather_crowd()
	if near:
		hud.fade_to(0.0, 0.5)
	phase = "temple"
	_seq_end()


## Подошла к храму: круг людей вокруг мальчика, крик.
func _run_arrive() -> void:
	_seq_begin()
	_progress()
	phase = "square"
	var center := mpos("IvasCenter")
	_sfx3d("shout", center + Vector3(0, 1.6, 0), 10.0)
	_sfx("shout", -14.0)
	player.face_toward(center)
	cam.focus_on(center, 0.0, 1.5)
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
	_seq_begin()
	_progress()
	flags["beside"] = true
	var center := mpos("IvasCenter")
	await player.step_to(mpos("BesideSpot"), 1.8)
	player.face_toward(npc("Zhdan").global_position)
	cam.focus_on(npc("Zhdan").global_position + Vector3(0, 1, 0), 0.5)
	# Круг расступается: шаг назад, взгляды на Евфросинию.
	for n in CIRCLE:
		var p = npc(n)
		var away: Vector3 = p.global_position - center
		away.y = 0
		var tw := create_tween()
		tw.tween_property(p, "global_position", p.global_position + away.normalized() * 0.45, 0.6).set_trans(Tween.TRANS_SINE)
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
	await player.step_to(mpos("KneelSpot"))
	player.face_toward(b.global_position)
	cam.focus_on(b.global_position + Vector3(0, 0.6, 0), 0.6)
	eu().set_pose("crouch", 0.5)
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
	_seq_begin()
	_progress()
	var center := mpos("IvasCenter")
	await player.step_to(mpos("BesideSpot"))
	player.face_toward(npc("Zhdan").global_position)
	cam.focus_on(center + Vector3(0, 1.0, 0), 0.6)
	var lines: Array = Lines.LINES["speak_people"]
	var z = npc("Zhdan")
	var g = npc("Gordey")
	var u = npc("Ustinya")
	var e = npc("Evsey")
	for n in CIRCLE:
		npc(n).look_at_point(eu().head_top())
	await _line(lines[0][0], lines[0][1])
	g.arm_pose("r", "down", 0.6)
	g.walk_to(g.global_position + (g.global_position - center).normalized() * 0.6, 0.8)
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
	cam.focus_on(center + Vector3(0, 0.8, 0), 0.6)
	z.walk_to(center + (z.global_position - center).normalized() * 0.75, 0.8)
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
	ivas.set_pose("stand", 0.5)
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
	b.set_pose("sit", 0.0)
	flags["ivas_at_bench"] = true


# ================================================================ 6. дощечка
func _run_take_board() -> void:
	_seq_begin()
	_progress()
	var u = npc("Ulita")
	player.face_toward(u.global_position)
	u.face_toward(player.global_position)
	cam.focus_on(u.global_position + Vector3(0, 0.8, 0), 0.4)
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
	await player.step_to(mpos("IvasBenchSpot"))
	player.face_toward(b.global_position)
	cam.focus_on(b.global_position + Vector3(0, 0.5, 0), 0.5)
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
	cam.focus_on(mpos("IvasBoardTop"), 0.5)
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
	cam.focus_on(mpos("WorksBoard"), 0.3, 1.8)
	await _wait(0.6)
	await say("works")
	_seq_end()


func _run_speech() -> void:
	_seq_begin()
	_progress()
	phase = "speech"
	_update_objective()
	await player.step_to(mpos("SpeechSpot"))
	player.face_toward(mpos("S_Kid2"))
	cam.focus_on(mpos("KidsCenter"), 0.5)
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
	cam.focus_on(target_pos + Vector3(0, 0.9, 0), 0.55, 1.8)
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
		hud.show_line("eu", first, "Договорить")
		hud.set_line_text(first, 0)
		hud.start_typing_sound()
		for c in first.length() + 1:
			hud.set_line_text(first, c)
			await _wait(0.045)
		hud.stop_typing_sound()
		_qte_state = "pre"
		await _wait(0.55)
		# Окно: пауза, знак, колокольчик, золотой цвет строки, гул стихает.
		hud.set_line_text(first, -1, Color(0.88, 0.75, 0.45))
		_sfx("bell", -10.0)
		_fade_player("Hum", -34.0, 0.3)
		_qte_t = 0.0
		_qte_pressed = false
		_qte_state = "window"
		while _qte_t < QTE_WINDOW and not _qte_pressed:
			await _wait(0.02)
		if _qte_pressed:
			_qte_state = "done"
			hud.qte_hide(true)
			_sfx("bell", -16.0, 1.5)
			var second := String(ph["second"])
			var full := first + " " + second
			hud.start_typing_sound()
			for c in range(first.length() + 1, full.length() + 1):
				hud.set_line_text(full, c)
				await _wait(0.04)
			hud.stop_typing_sound()
			hud.set_line_text(full, -1)
			_after_phrase(i)
			await _wait(2.4 + second.length() * 0.03)
			_qte_state = ""
			hud.hide_line()
			return
		# Пропуск — мягкий повтор той же мысли.
		_qte_state = "retry"
		hud.qte_hide(false)
		hud.show_line("", Lines.SPEECH_RETRY_NOTE)
		_fade_player("Hum", -26.0, 0.8)
		await _wait(1.5)
		attempt += 1


func _after_phrase(i: int) -> void:
	_set_glitch([0.12, 0.24, 0.38][i], 0.0)
	hud.set("nit_sync", [91.4, 83.7, 74.2][i])
	_sfx("glitch", -18.0 + i * 3.0)
	cam.shake(0.25 + i * 0.15)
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


func _run_rupture() -> void:
	_finished = true
	player.set("control_enabled", false)
	cam.set("input_enabled", false)
	hud.clear_prompt()
	hud.set_objective("")
	await _wait(1.2)
	_sfx("rupture", -4.0)
	_fade_player("Hum", -12.0, 1.5)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _set_glitch(maxf(_glitch, v), v), 0.0, 1.0, 2.4)
	cam.shake(1.5)
	await _wait(2.5)
	for p in _all_players():
		p.stop()
	_set_glitch(0.0, 0.0)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_final(Lines.CARDS["end_title"], Lines.CARDS["end_sub"])
	await _wait(0.4)
	if not _signal_sent:
		_signal_sent = true
		chapter_finished.emit()


# ==================================================================== audio
func _make_sounds() -> void:
	_streams["room"] = Bank.room_tone()
	_streams["slide"] = Bank.wood_slide()
	_streams["scratch"] = Bank.scratch()
	_streams["crowd"] = Bank.murmur(false)
	_streams["kids"] = Bank.murmur(true)
	_streams["shout"] = Bank.shout()
	_streams["bell"] = Bank.bell()
	_streams["glitch"] = Bank.glitch()
	_streams["rupture"] = Bank.rupture()
	_streams["whoosh"] = Bank.whoosh()
	_streams["hum"] = Bank.hum()
	_streams["birds"] = [Bank.bird_chirp(1), Bank.bird_chirp(2), Bank.bird_chirp(3)]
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


# =================================================================== glitch
func _set_glitch(intensity: float, rupture: float) -> void:
	_glitch = intensity
	_rupture = rupture
	var m := glitch_rect.material as ShaderMaterial
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("rupture", rupture)
	glitch_rect.visible = intensity > 0.001 or rupture > 0.001
