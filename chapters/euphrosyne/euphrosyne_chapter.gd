extends Node3D
## Глава «Евфросиния Полоцкая». Точка входа: res://chapters/euphrosyne/euphrosyne.tscn
##
## Контракт с оболочкой:
##  * глава стартует сама при добавлении в дерево (_ready);
##  * в конце, на устойчивом финальном кадре, ровно один раз испускает
##    chapter_finished (без аргументов) и больше не принимает ввод;
##  * своя камера, ввод (клавиатура, без InputMap), HUD, звук;
##  * при удалении из дерева гасит свой звук; таймеры — дочерние узлы;
##    мышь глава не захватывает.
## Реплики — lines_ru.gd. Сюжет с мальчиком и реплики — художественный вымысел.

signal chapter_finished

const Lines := preload("res://chapters/euphrosyne/lines_ru.gd")
const Bank := preload("res://chapters/euphrosyne/scripts/audio_bank.gd")

const ACTION_KEYS := [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
const IDLE_HINT_TIME := 35.0
const QTE_WINDOW := 2.6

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
var _shot_override := ""
var _qte_state := ""
var _qte_pressed := false
var _qte_t := 0.0
var _glitch := 0.0
var _rupture := 0.0
var _waiting_who := ""   # "ulita" | "ivas" — ждём, пока ребёнок сам проведёт черту
var _wait_left := 0.0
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
	_make_sounds()
	_set_glitch(0.0, 0.0)
	# Хлеб в руках у мальчика, корзина с полотном — у Агафьи.
	npc("Ivas").hold_prop(prop("Bread"), Vector3(0, 0.02, -0.05))
	npc("Agafya").hold_prop(prop("Basket"), Vector3(0, -0.05, -0.12))
	npc("Agafya").arm_pose("r", "hold", 0.0)
	npc("Ivas").arm_pose("r", "chest", 0.0)
	npc("Gordey").arm_pose("r", "up", 0.0)
	npc("Zhdan").arm_pose("r", "forward", 0.0)
	npc("Ulita").arm_pose("r", "table", 0.0)
	_run_intro()


func _exit_tree() -> void:
	for p in _all_players():
		p.stop()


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
	_shot_override = ""
	_cooldown = 0.3
	_idle_t = 0.0
	if not _finished:
		player.set("control_enabled", true)


## Одна реплика: держится по длине текста, E — дочитать быстрее.
func _line(sp: String, text: String, extra := 0.0) -> void:
	_line_gen += 1
	var gen := _line_gen
	hud.show_line(sp, text)
	_line_skip = false
	var dur := 1.5 + text.length() * 0.055 + extra
	var t := 0.0
	while t < dur:
		await _wait(0.05)
		t += 0.05
		if gen != _line_gen:
			return
		if _line_skip and t > 0.6:
			break
	_line_skip = false
	if gen == _line_gen:
		hud.hide_line()


func say(key: String) -> void:
	for l in Lines.LINES.get(key, []):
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


func _zone(p: Vector3) -> String:
	if p.z > -4.2:
		return "room"
	if p.z > -16.0:
		return "yard"
	return "square"


# ==================================================================== input
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if not (k.physical_keycode in ACTION_KEYS or k.keycode in ACTION_KEYS):
		return
	get_viewport().set_input_as_handled()
	_on_action()


func _on_action() -> void:
	if _finished:
		return
	if _qte_state != "":
		if _qte_state == "window" and not _qte_pressed:
			_qte_pressed = true
		return
	if hud.line_visible():
		_line_skip = true
		if _busy:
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
	_update_camera()
	_update_audio(delta)
	if _finished:
		return
	_update_waiting(delta)
	if _busy or not bool(player.get("control_enabled")):
		_target = null
		return
	_update_target()
	_update_ambient_rules(delta)


func _update_target() -> void:
	var best = null
	var best_d := 1e9
	var pp: Vector3 = player.global_position
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for it in _interacts:
		var st: Array = _istate(String(it.id))
		if st[0] == 0:
			continue
		var d: float = it.distance_to_point(pp)
		if d > float(it.radius):
			continue
		# Доступное действие важнее сделанного, сделанное — важнее недоступного;
		# из близких — тот, к кому Евфросиния повернулась.
		var score: float = d + [0.0, 0.0, 1.2, 0.8][int(st[0])]
		var to: Vector3 = it.global_position - pp
		to.y = 0.0
		if to.length() > 0.05:
			score += (1.0 - fwd.dot(to.normalized())) * 0.35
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


func _update_camera() -> void:
	var shot := _shot_override
	if shot == "":
		var z := _zone(player.global_position)
		match z:
			"room":
				shot = "School_Wide" if phase in ["school", "speech"] else "Room_Wide"
			"yard":
				shot = "Yard_Wide"
			"square":
				var near_boy: bool = player.global_position.distance_to(mpos("IvasCenter")) < 6.5
				shot = "Square_Circle" if (flags.get("beside", false) and not flags.get("convinced", false) and near_boy) else "Square_Wide"
	cam.use_shot(shot, false, 2.6)


func _update_waiting(delta: float) -> void:
	if _waiting_who == "":
		return
	_wait_left -= delta
	if _wait_left <= 0.0:
		var who := _waiting_who
		_waiting_who = ""
		if who == "ulita":
			_run_ulita_writes()
		else:
			_run_ivas_writes()


func _update_ambient_rules(delta: float) -> void:
	_idle_t += delta
	var pp: Vector3 = player.global_position
	# Дверь до крика: Агафья в проёме объясняет, почему не пройти.
	if phase == "room" and _bark_cd <= 0.0 and pp.distance_to(mpos("DoorIn")) < 1.2 and player.is_moving():
		_bark_cd = 7.0
		bark("agafya_block_ulita" if not flags.get("ulita_wrote", false) else "agafya_block_ganna")
	# После крика, если игрок вернулся в комнату.
	if phase == "to_square" and _zone(pp) == "room" and pp.z < 1.5 and _bark_cd <= 0.0 and not flags.get("room_go", false):
		flags["room_go"] = true
		_bark_cd = 6.0
		bark("room_go")
	# Первый выход на площадь.
	if phase == "to_square" and pp.z < -17.0 and not flags.get("arrived", false):
		flags["arrived"] = true
		phase = "square"
		_progress()
		bark("crowd_barks")
	if _idle_t > IDLE_HINT_TIME and not hud.line_visible():
		_idle_t = 0.0
		var key := ""
		match phase:
			"room":
				key = "idle_room"
			"to_square":
				key = "idle_shout"
			"square":
				key = "idle_square2" if flags.get("beside", false) else "idle_square"
			"board":
				key = "idle_board2" if flags.get("has_board", false) else "idle_board"
			"school":
				key = "idle_school"
		if key != "":
			bark(key)


# ============================================================ interactions
## Возвращает [состояние, текст]: 0 скрыто, 1 доступно, 2 недоступно, 3 сделано.
func _istate(id: String) -> Array:
	var P := Lines.PROMPTS
	match id:
		"ulita":
			if phase == "room":
				if _waiting_who == "ulita":
					return [2, "Не торопить"]
				if flags.get("ulita_wrote", false):
					return [3, P["talk"]]
				return [1, P["talk"]]
			if phase == "board":
				if flags.get("has_board", false) or flags.get("board_placed", false):
					return [3, P["talk"]]
				if flags.get("ulita_in_yard", false):
					return [1, P["take_board"]]
				return [0, ""]
			if phase == "school":
				return [3 if flags.get("s_ulita", false) else 1, P["talk"]]
			return [0, ""]
		"board":
			if phase != "room":
				return [0, ""]
			if flags.get("board_slid", false):
				return [3, P["board_done"]]
			return [1, P["board_slide"]]
		"ganna":
			if phase == "room":
				if flags.get("ganna_bandaged", false):
					return [3, P["talk"]]
				if flags.get("ganna_seated", false) and flags.get("has_linen", false):
					return [1, P["ganna_bandage"]]
				return [1, P["talk"]]
			if phase == "school":
				return [3 if flags.get("s_ganna", false) else 1, P["talk"]]
			return [0, ""]
		"mikula":
			if phase != "room":
				return [0, ""]
			if flags.get("mikula_moved", false):
				return [3, P["talk"]]
			if flags.get("talked_ganna", false):
				return [1, P["mikula_ask"]]
			return [1, P["talk"]]
		"agafya":
			if phase == "room":
				if flags.get("talked_ganna", false) and not flags.get("has_linen", false) and not flags.get("ganna_bandaged", false):
					return [1, P["agafya_linen"]]
				return [3 if flags.get("has_linen", false) or flags.get("ganna_bandaged", false) else 1, P["talk"]]
			if phase == "school":
				return [3, P["talk"]]
			return [0, ""]
		"lectern":
			return [3, P["look"]] if phase == "room" else [0, ""]
		"fekla":
			return [1, P["talk"]] if phase in ["to_square", "square", "board"] else [0, ""]
		"beside":
			if phase != "square":
				return [0, ""]
			if not flags.get("beside", false):
				return [1, P["beside"]]
			if flags.get("convinced", false):
				return [0, ""]
			if flags.get("heard_zhdan", false) and flags.get("heard_ivas", false):
				return [1, P["speak_people"]]
			return [2, P["speak_locked"]]
		"zhdan", "ustinya", "gordey", "evsey":
			if phase == "square" and not flags.get("convinced", false):
				if not flags.get("beside", false):
					return [2, P["listen"]]
				return [3 if flags.get("heard_" + id, false) else 1, P["listen"]]
			if id == "zhdan" and phase == "school":
				return [3 if flags.get("s_zhdan", false) else 1, P["talk"]]
			return [0, ""]
		"ivas":
			if phase == "square" and not flags.get("convinced", false):
				if not flags.get("beside", false):
					return [2, P["kneel"]]
				return [3 if flags.get("heard_ivas", false) else 1, P["kneel"] if not flags.get("heard_ivas", false) else P["talk"]]
			if phase == "board" and flags.get("ivas_at_bench", false):
				if _waiting_who == "ivas":
					return [2, "Не торопить"]
				return [3, P["talk"]]
			if phase == "school":
				return [3 if flags.get("s_ivas", false) else 1, P["talk"]]
			return [0, ""]
		"yard_table":
			if phase != "board" or not flags.get("ivas_at_bench", false) or flags.get("board_placed", false):
				return [0, ""]
			if flags.get("has_board", false):
				return [1, P["place_board"]]
			return [2, P["place_board"]]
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
		"ulita":
			if phase == "room":
				if _waiting_who == "ulita":
					_wait_left = maxf(_wait_left, 3.0)
					npc("Ulita").look_at_point(eu().head_top())
					await say("wait_again")
					npc("Ulita").look_at_point(mpos("BoardSlid"))
				elif flags.get("ulita_wrote", false):
					await _talk("Ulita", "ulita_after")
				else:
					flags["talked_ulita"] = true
					await _talk("Ulita", "ulita_need")
					npc("Ulita").look_at_point(prop("SampleBoard").global_position)
			elif phase == "board":
				if flags.get("has_board", false) or flags.get("board_placed", false):
					await _talk("Ulita", "ulita_bring_again")
				else:
					await _run_take_board()
			elif phase == "school":
				flags["s_ulita"] = true
				await _talk("Ulita", "s_ulita")
		"board":
			if not flags.get("board_slid", false):
				await _run_slide_board()
			elif _waiting_who == "ulita":
				_wait_left = maxf(_wait_left, 3.0)
				await say("wait_hint")
			else:
				await say("board_done")
		"ganna":
			if phase == "school":
				flags["s_ganna"] = true
				await _talk("Ganna", "s_ganna")
			elif flags.get("ganna_bandaged", false):
				await _talk("Ganna", "ganna_after")
			elif not flags.get("talked_ganna", false):
				flags["talked_ganna"] = true
				_progress()
				await _talk("Ganna", "ganna_need")
				npc("Ganna").look_at_point(mpos("GannaBench") + Vector3(0, 0.5, 0))
			elif not flags.get("ganna_seated", false):
				await _talk("Ganna", "ganna_need_again")
			elif not flags.get("has_linen", false):
				await _talk("Ganna", "ganna_no_linen")
			else:
				await _run_bandage()
		"mikula":
			if flags.get("mikula_moved", false):
				await _talk("Mikula", "mikula_after")
			elif flags.get("talked_ganna", false):
				await _run_mikula_moves()
			else:
				await _talk("Mikula", "mikula_idle")
		"agafya":
			if phase == "school":
				await _talk("Agafya", "s_agafya")
			elif st[1] == Lines.PROMPTS["agafya_linen"]:
				await _run_take_linen()
			elif flags.get("has_linen", false) or flags.get("ganna_bandaged", false):
				await _talk("Agafya", "agafya_after_linen")
			else:
				await _talk("Agafya", "agafya_idle")
		"lectern":
			await say("lectern")
		"fekla":
			await _talk("Fekla", "fekla_point")
		"beside":
			if not flags.get("beside", false):
				await _run_beside()
			elif st[0] == 2:
				await say("speak_locked")
			else:
				await _run_convince()
		"zhdan", "ustinya", "gordey", "evsey":
			if phase == "school":
				flags["s_zhdan"] = true
				await _talk("Zhdan", "s_zhdan")
			elif st[0] == 2:
				await say("crowd_locked")
			else:
				var first: bool = not flags.get("heard_" + id, false)
				flags["heard_" + id] = true
				var nn: String = id.capitalize()
				if id == "evsey":
					await _talk(nn, "evsey_line")
				elif first:
					_progress()
					await _talk(nn, id + "_listen")
				else:
					await _talk(nn, id + "_again")
		"ivas":
			if phase == "square":
				if st[0] == 2:
					await say("boy_before")
				elif not flags.get("heard_ivas", false):
					await _run_kneel()
				else:
					await _talk("Ivas", "boy_again")
			elif phase == "board":
				if _waiting_who == "ivas":
					_wait_left = maxf(_wait_left, 3.5)
					await say("wait_hint")
				else:
					await say("ivas_bench_wait")
			elif phase == "school":
				flags["s_ivas"] = true
				await say("s_ivas")
		"yard_table":
			if st[0] == 2:
				await say("ivas_bench_wait")
			else:
				await _run_place_board()
		"works":
			await _run_works()
		"speech":
			if st[0] == 2:
				await say("speech_locked")
			else:
				await _run_speech()


## Короткий разговор: блокирует игрока, оба смотрят друг на друга.
func _talk(npc_name: String, key: String) -> void:
	_seq_begin()
	var n = npc(npc_name)
	player.face_toward(n.global_position)
	n.look_at_point(eu().head_top())
	await say(key)
	n.look_at_point(null)
	_seq_end()


# ================================================================ 0. intro
func _run_intro() -> void:
	_seq_begin()
	phase = "intro"
	hud.fade_to(1.0, 0.0)
	_shot_override = "Room_Open"
	cam.use_shot("Room_Open", true)
	_play_loop("Ambience", "room", -20.0)
	hud.show_card(Lines.CARDS["open_title"], Lines.CARDS["open_sub"], Lines.CARDS["open_note"], 0.8)
	await _wait(3.6)
	hud.hide_card(0.8)
	hud.fade_to(0.0, 1.6)
	await _wait(1.2)
	_shot_override = "Room_Wide"
	await _wait(1.0)
	phase = "room"
	_seq_end()


# ================================================================ 1. table
func _run_slide_board() -> void:
	_seq_begin()
	_progress()
	flags["board_slid"] = true
	_shot_override = "Room_Table"
	var board := prop("SampleBoard")
	await player.step_to(mpos("BoardPush"))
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
	var was_busy := _busy
	if not was_busy:
		_seq_begin()
	_shot_override = "Room_Table"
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
	flags["ulita_wrote"] = true
	_progress()
	await say("ulita_wrote")
	u.look_at_point(prop("TabletLetter").global_position)
	u.set("idle_style", "fidget")
	if not was_busy:
		_seq_end()
	_check_room_done()


# ================================================================ 2. bench
func _run_mikula_moves() -> void:
	_seq_begin()
	_progress()
	_shot_override = "Room_Bench"
	var m = npc("Mikula")
	var g = npc("Ganna")
	m.look_at_point(eu().head_top())
	await say("mikula_moves")
	m.look_at_point(null)
	m.set_pose("stand", 0.4)
	await _wait(0.4)
	var sack := prop("Sack")
	m.hold_prop(sack, Vector3(0, 0.0, -0.15))
	m.arm_pose("r", "hold", 0.3)
	await m.walk_to(mpos("MikulaCorner"), 1.2)
	# Мешок — на пол в углу, сам встаёт к стене.
	sack.get_parent().remove_child(sack)
	props.add_child(sack)
	sack.global_position = mpos("SackCorner")
	sack.rotation = Vector3.ZERO
	m.arm_pose("r", "down", 0.3)
	m.face_toward(g.global_position)
	m.set("idle_style", "watch")
	m.gesture("hand_chest")
	flags["mikula_moved"] = true
	await _wait(0.6)
	g.look_at_point(null)
	await g.walk_to(mpos("GannaBench"), 0.7)
	g.face_toward(g.global_position + Vector3(-1, 0, 0), 0.4)
	g.set_pose("sit", 0.6)
	g.set("idle_style", "breathe")
	flags["ganna_seated"] = true
	await _wait(0.6)
	g.gesture("nod")
	_seq_end()


func _run_take_linen() -> void:
	_seq_begin()
	_progress()
	var a = npc("Agafya")
	player.face_toward(a.global_position)
	a.look_at_point(eu().head_top())
	a.gesture("bow")
	await say("agafya_give")
	var linen := prop("Linen")
	eu().hold_prop(linen, Vector3(0, 0, -0.06))
	eu().arm_pose("r", "hold", 0.3)
	flags["has_linen"] = true
	a.look_at_point(null)
	_seq_end()


func _run_bandage() -> void:
	_seq_begin()
	_progress()
	_shot_override = "Room_Bench"
	var g = npc("Ganna")
	await player.step_to(mpos("BenchSpot"))
	player.face_toward(g.global_position)
	eu().set_pose("crouch", 0.5)
	eu().arm_pose("r", "forward", 0.4)
	g.arm_pose("r", "forward", 0.4)
	g.look_at_point(eu().head_top())
	await _wait(1.0)
	# Полотно уходит на руку Ганны: рука становится белой.
	var linen := prop("Linen")
	linen.visible = false
	g.set_hand_color(Color(0.97, 0.97, 0.95))
	_sfx("scratch", -16.0)
	await _wait(0.9)
	eu().arm_pose("r", "down", 0.4)
	eu().set_pose("stand", 0.5)
	flags["has_linen"] = false
	flags["ganna_bandaged"] = true
	await say("ganna_done")
	g.gesture("raise_hand")
	await _wait(1.2)
	g.arm_pose("r", "chest", 0.4)
	g.look_at_point(null)
	_seq_end()
	_check_room_done()


func _check_room_done() -> void:
	if flags.get("ulita_wrote", false) and flags.get("ganna_bandaged", false) and not flags.get("shout", false):
		flags["shout"] = true
		await _wait(3.0)
		while _busy:
			await _wait(0.2)
		_run_shout()


# ================================================================ 3. shout
func _run_shout() -> void:
	_seq_begin()
	phase = "shout"
	var gate := mpos("GatePoint")
	var door := mpos("DoorIn")
	_sfx3d("shout", gate + Vector3(0, 1.6, -3), 4.0)
	await _wait(0.3)
	_line("yard", Lines.LINES["shout"][0][1])
	for n in ["Ulita", "Ganna", "Mikula"]:
		npc(n).look_at_point(door + Vector3(0, 1.4, 0))
	player.face_toward(door)
	var a = npc("Agafya")
	a.face_toward(gate, 0.5)
	_play_loop("Crowd", "crowd", -30.0)
	_fade_player("Crowd", -6.0, 3.0)
	await _wait(1.4)
	# Ворота распахиваются — привратница выглядывает наружу.
	_open_gate()
	_sfx3d("shout", gate + Vector3(1, 1.6, -6), 2.0)
	await _wait(0.6)
	_shot_override = "Room_Door"
	cam.use_shot("Room_Door", true)
	await _wait(0.8)
	# Агафья отходит от двери — за ней двор, ворота и толпа.
	await a.walk_to(mpos("AgafyaAside"), 1.3)
	a.face_toward(door)
	a.look_at_point(eu().head_top())
	await _wait(1.6)
	await say("agafya_reveal")
	a.gesture("beckon")
	var f = npc("Fekla")
	f.face_toward(mpos("IvasCenter"))
	f.arm_pose("r", "point", 0.4)
	_shot_override = ""
	phase = "to_square"
	_seq_end()


func _open_gate() -> void:
	var gl := prop("GateL")
	var gr := prop("GateR")
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(gl, "rotation:y", deg_to_rad(-100), 1.2)
	tw.tween_property(gr, "rotation:y", deg_to_rad(100), 1.2)


# ================================================================ 4. square
func _run_beside() -> void:
	_seq_begin()
	_progress()
	flags["beside"] = true
	_shot_override = "Square_Circle"
	var center := mpos("IvasCenter")
	await player.step_to(mpos("BesideSpot"), 1.8)
	player.face_toward(npc("Zhdan").global_position)
	# Круг расступается: шаг назад, взгляды на Евфросинию.
	for n in ["Zhdan", "Ustinya", "Gordey", "Evsey", "Extra1", "Extra2"]:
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
	for n in ["Zhdan", "Ustinya", "Gordey", "Evsey"]:
		npc(n).look_at_point(center + Vector3(0, 0.6, 0))
	npc("Ivas").look_at_point(null)
	_seq_end()


func _run_kneel() -> void:
	_seq_begin()
	_progress()
	flags["heard_ivas"] = true
	_shot_override = "Square_Boy"
	var b = npc("Ivas")
	await player.step_to(mpos("KneelSpot"))
	player.face_toward(b.global_position)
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
	_shot_override = "Square_Circle"
	var center := mpos("IvasCenter")
	await player.step_to(mpos("BesideSpot"))
	player.face_toward(npc("Zhdan").global_position)
	var lines: Array = Lines.LINES["speak_people"]
	var z = npc("Zhdan")
	var g = npc("Gordey")
	var u = npc("Ustinya")
	var e = npc("Evsey")
	for n in [z, g, u, e]:
		n.look_at_point(eu().head_top())
	await _line(lines[0][0], lines[0][1])
	g.arm_pose("r", "down", 0.6)
	g.walk_to(g.global_position + (g.global_position - center).normalized() * 0.6, 0.8)
	await _line(lines[1][0], lines[1][1])
	z.look_at_point(npc("Ivas").head_top())
	await _line(lines[2][0], lines[2][1])
	u.look_at_point(u.global_position + Vector3(0, 0, 0) + (center - u.global_position).normalized() * 1.0)
	e.gesture("nod")
	await _line(lines[3][0], lines[3][1])
	await _line(lines[4][0], lines[4][1])
	# Пауза: гул стихает, никто не говорит.
	_fade_player("Crowd", -26.0, 1.5)
	await _wait(1.8)
	# Ждан берёт хлеб, ломает и отдаёт половину.
	var ivas = npc("Ivas")
	var bread := prop("Bread")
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
	# Круг расходится.
	g.walk_to(mpos("GordeyAfter"), 1.1)
	u.walk_to(mpos("UstinyaAfter"), 1.0)
	e.walk_to(mpos("EvseyAfter"), 0.7)
	npc("Extra1").walk_to(mpos("Extra1After"), 1.0)
	npc("Extra2").walk_to(mpos("Extra2After"), 1.1)
	await _wait(0.6)
	z.walk_to(mpos("ZhdanAfter"), 0.9)
	ivas.set_pose("stand", 0.5)
	ivas.look_at_point(eu().head_top())
	await _line(Lines.LINES["crowd_after"][1][0], Lines.LINES["crowd_after"][1][1])
	eu().gesture("beckon")
	ivas.look_at_point(null)
	_fade_player("Crowd", -32.0, 4.0)
	_ivas_to_bench()
	_ulita_to_yard()
	phase = "board"
	_shot_override = "Square_Wide"
	await _wait(1.2)
	_seq_end()


func _ivas_to_bench() -> void:
	var b = npc("Ivas")
	b.set("idle_style", "still")
	await b.walk_path([mpos("GatePoint") + Vector3(0, 0, -0.6), mpos("GatePoint") + Vector3(0, 0, 1.2), mpos("IvasBench")], 1.25)
	b.face_toward(b.global_position + Vector3(0, 0, 1), 0.4)
	b.set_pose("sit", 0.5)
	flags["ivas_at_bench"] = true


func _ulita_to_yard() -> void:
	var u = npc("Ulita")
	u.set_pose("stand", 0.0)
	u.look_at_point(null)
	u.set("idle_style", "fidget")
	u.global_position = mpos("DoorOut") + Vector3(0, 0, 0.4)
	u.hold_prop(prop("SampleBoard"), Vector3(0, 0.05, -0.12), Vector3(deg_to_rad(-70), 0, 0))
	u.arm_pose("r", "hold", 0.0)
	await u.walk_to(mpos("UlitaYard"), 1.0)
	u.face_toward(mpos("GatePoint"))
	flags["ulita_in_yard"] = true


# ================================================================ 5. board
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
	_shot_override = "Yard_Bench"
	var b = npc("Ivas")
	await player.step_to(mpos("YardTableSpot"))
	player.face_toward(b.global_position)
	var board := prop("SampleBoard")
	var top := mark("YardTableTop")
	var gxf := board.global_transform
	board.get_parent().remove_child(board)
	props.add_child(board)
	board.global_transform = gxf
	eu().arm_pose("r", "forward", 0.3)
	_sfx("slide", -8.0)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(board, "global_position", top.global_position, 0.8)
	tw.tween_property(board, "global_rotation", top.global_rotation, 0.8)
	await _wait(0.9)
	eu().arm_pose("r", "down", 0.4)
	flags["has_board"] = false
	flags["board_placed"] = true
	b.look_at_point(top.global_position)
	b.set_pose("sit", 0.3)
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
	_shot_override = "Yard_Bench"
	var b = npc("Ivas")
	b.look_at_point(eu().head_top())
	await _wait(0.8)
	b.look_at_point(mpos("YardTableTop"))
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
	_shot_override = "School_Wide"
	cam.use_shot("School_Wide", true)
	hud.fade_to(0.0, 1.4)
	phase = "school"
	await _wait(1.2)
	_seq_end()


func _setup_school() -> void:
	_fade_player("Crowd", -60.0, 0.1)
	_play_loop("Kids", "kids", -18.0)
	var school := find_child("School", true, false) as Node3D
	school.visible = true
	_set_school_colliders(true)
	# Свет: тёплый поздний день.
	var sun := $Sun as DirectionalLight3D
	sun.rotation_degrees = Vector3(-28, -60, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	# Дощечка-образец — на полке среди работ учеников.
	var board := prop("SampleBoard")
	if board.get_parent() != props:
		board.get_parent().remove_child(board)
		props.add_child(board)
	board.global_transform = mark("WorksBoard").global_transform
	# Расстановка.
	_place("Ulita", "S_Ulita", "stand")
	_place("Ivas", "S_Ivas", "sit")
	_place("Ganna", "S_Ganna", "sit")
	_place("Zhdan", "S_Zhdan", "stand")
	_place("Agafya", "S_Agafya", "stand")
	_place("Ustinya", "S_Ustinya", "stand")
	for k in ["Kid1", "Kid2", "Kid3"]:
		npc(k).visible = true
		_place(k, "S_" + k, "sit")
	for n in ["Mikula", "Gordey", "Evsey", "Fekla"]:
		npc(n).visible = false
		var blk = npc(n).get_node_or_null("Blocker") as CollisionObject3D
		if blk:
			blk.collision_layer = 0
	npc("Ivas").hold_prop(prop("BreadHalf"), Vector3.ZERO)
	prop("BreadHalf").visible = false
	npc("Ivas").arm_pose("r", "table", 0.0)
	npc("Zhdan").hold_prop(prop("Basket"), Vector3(0, -0.05, -0.12))
	prop("Linen").visible = false
	npc("Zhdan").arm_pose("r", "hold", 0.0)
	npc("Agafya").arm_pose("r", "down", 0.0)
	npc("Ulita").arm_pose("r", "down", 0.0)
	npc("Ulita").set("idle_style", "watch")
	npc("Ivas").set("idle_style", "hunch")
	player.global_position = mpos("S_Player")
	player.rotation.y = mark("S_Player").rotation.y
	eu().arm_pose("r", "down", 0.0)
	eu().set_pose("stand", 0.0)


func _place(n: String, m: String, pose: String) -> void:
	var a = npc(n)
	var mk := mark(m)
	a.global_position = mk.global_position
	a.rotation.y = mk.global_rotation.y
	a.set_pose(pose, 0.0)
	a.look_at_point(null, 0.0)


func _set_school_colliders(on: bool) -> void:
	var school := find_child("School", true, false)
	for c in school.find_children("*", "CollisionObject3D", true, false):
		(c as CollisionObject3D).collision_layer = 1 if on else 0


# =============================================================== 6. school
func _run_works() -> void:
	_seq_begin()
	_progress()
	flags["saw_works"] = true
	_shot_override = "School_Works"
	player.face_toward(mpos("WorksBoard"))
	await _wait(0.6)
	await say("works")
	_seq_end()


func _run_speech() -> void:
	_seq_begin()
	_progress()
	phase = "speech"
	await player.step_to(mpos("SpeechSpot"))
	player.face_toward(mpos("S_Kid2"))
	_shot_override = "School_Speech3"
	for n in ["Ulita", "Ivas", "Ganna", "Zhdan", "Agafya", "Ustinya", "Kid1", "Kid2", "Kid3"]:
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
	var shot: String = ["School_Speech1", "School_Speech2", "School_Speech3"][i]
	_shot_override = shot
	var target_pos: Vector3
	match addr:
		"zhdan":
			target_pos = npc("Zhdan").global_position
		"ivas":
			target_pos = npc("Ivas").global_position
		_:
			target_pos = mpos("S_Kid2")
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
		hud.show_line("eu", first)
		hud.set_line_text(first, 0)
		for c in first.length() + 1:
			hud.set_line_text(first, c)
			await _wait(0.045)
		_qte_state = "pre"
		await _wait(0.55)
		# Окно: пауза, знак, колокольчик, золотой цвет строки, гул стихает.
		hud.set_line_text(first, -1, Color(0.98, 0.84, 0.45))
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
			for c in range(first.length() + 1, full.length() + 1):
				hud.set_line_text(full, c)
				await _wait(0.04)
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
	var wall := find_child("NitWall", true, false)
	if wall:
		wall.call("set_strength", 0.5 + 0.18 * (i + 1))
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
	hud.clear_prompt()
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
	p.unit_size = 8.0
	audio.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func _update_audio(delta: float) -> void:
	if _finished or phase in ["speech"]:
		return
	# Птицы за окном — утро и день.
	_bird_t -= delta
	if _bird_t <= 0.0:
		_bird_t = _rng.randf_range(3.5, 8.0)
		var b := audio.get_node_or_null("Birds") as AudioStreamPlayer3D
		if b:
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
