extends Node3D
## Часть III. Допрос от первого лица. Комната внутри уровня (глубоко под
## картой). Вера сидит на стуле, руки в наручниках лежат перед ней
## (точка HandsAnchor — для будущей модели рук). Очнувшись, она сначала
## смотрит вниз на свои руки, потом поднимает взгляд. Офицер стоит у двери,
## штурмбаннфюрер Краузе (узел General) ходит по точкам GenPath и говорит.
## Жёсткий допрос — цепочки QTE «сохранить молчание»: мотать головой «нет»
## (мышь влево-вправо) и Пробел в узком окне. С каждым шагом растут помехи
## (тот же ASCII-глитч, что у Евфросинии, копия шейдера). Камера «ватная»:
## взгляд догоняет мышь с запаздыванием и плывёт в расфокусе — Вера ещё не
## пришла в себя. Финал: Краузе оскорбляет её, QTE клавишами «Ответить ему»
## — Вера отвечает; Краузе поднимает пистолет, помехи съедают экран →
## ASCII → импульс → глаз и василёк → сигнал finished.

signal finished

const Lines := preload("res://characters/interrogation/game/lines_ru.gd")

@export var qte_duration := 1.9     ## время кольца по умолчанию
@export var qte_window := Vector2(0.66, 0.82)  ## окно нажатия по умолчанию (доли кольца)
@export var shake_px := 220.0       ## сдвиг мыши от центра до края шкалы «нет»
@export var shake_edge := 0.7      ## докуда довернуть голову, чтобы рывок засчитался
@export var shake_yaw := 30.0       ## поворот головы на краю шкалы, градусы
@export var shot_delay := 1.0       ## время в ASCII перед финальным импульсом
@export var daze_follow := 2.2      ## как быстро взгляд догоняет мышь (меньше — «ватнее»)
@export var daze_follow_qte := 5.0  ## то же во время «нет»: плавно, но без отставания
@export var daze_blur := 0.065       ## постоянный лёгкий расфокус после пробуждения
@export var daze_motion_blur := 0.35 ## добавка расфокуса при повороте головы
@export var retort_key_time := 1.875 ## время на каждую клавишу ответа
@export var yaw_limit := 75.0
@export var pitch_limit := 35.0
@export var pitch_down_limit := 81.0  ## вниз — чтобы видеть руки на коленях/столе
@export var hands_pitch := -76.0     ## взгляд на руки при пробуждении
@export var sensitivity := 0.0022

var level: Node
var running := false
var qte_log: Array = []      # для проверки: результаты всех QTE
var qte_p := 0.0            # прогресс текущего QTE (0..1)
var qte_active := false
var shake_active := false   # для проверки: идёт QTE «мотать головой»
var shake_need_dir := 0     # для проверки: какую сторону ждём (-1/1, 0 — любую)
var qte_win := Vector2.ZERO # для проверки: окно текущего QTE «Пробел»
var key_need := 0           # для проверки: какую клавишу ждёт QTE ответа (0 — никакую)
var retort_log: Array = []  # для проверки: результаты QTE ответа
var view_speed := 0.0       # для проверки: угловая скорость взгляда, рад/с

var _yaw := 0.0
var _pitch := 0.0
var _base_basis: Basis
var _base_pitch := 0.0
var _base_yaw := 0.0
var _look_enabled := false
var _qte_active := false
var _qte_pressed := false
var _shake_x := 0.0          # положение головы на шкале -1..1
var _shake_n := 0
var _shake_last := 0         # сторона последнего засчитанного рывка
var _shake_tw: Tween
var _view_yaw := 0.0
var _view_pitch := 0.0
var _view_shake_x := 0.0
var _daze := false
var _key_pressed := 0
const RETORT_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_Q, KEY_F, KEY_R]
var _cam_pos := Vector3.ZERO
var _shake_offset := Vector3.ZERO
var _impact := 0.0
var _focus_yaw := 0.0
var _pressure_time := 0.0
var _room: AudioStreamPlayer
var _heart: AudioStreamPlayer

@onready var cam: Camera3D = $Cam
@onready var general: Node3D = $General
@onready var officer: Node3D = $Officer


func _ready() -> void:
	_base_basis = cam.basis
	# Базовый взгляд камеры — как рысканье + тангаж без крена. Поворот головы
	# строится от них заново, иначе рысканье вокруг наклонённой оси даёт крен.
	var be := cam.basis.get_euler(EULER_ORDER_YXZ)
	_base_pitch = be.x
	_base_yaw = be.y
	_cam_pos = cam.position
	_fix_room_light()
	set_process(false)


## Лампа висела почти у фуражки Краузе: подходя к столу, он закрывал её
## собой, и тень накрывала полкомнаты чернотой. Лампа — под потолок, фигуры
## допрашивающих теней не отбрасывают, плюс слабый заполняющий свет.
func _fix_room_light() -> void:
	var bulb := get_node_or_null("Bulb") as OmniLight3D
	if bulb:
		bulb.position.y = 2.62
		bulb.omni_range = 8.0
		bulb.shadow_bias = 0.08
	var bm := get_node_or_null("BulbMesh") as Node3D
	if bm:
		bm.position.y = 2.72
	var cord := get_node_or_null("Cord") as Node3D
	if cord:
		cord.position.y = 2.86
		cord.scale.y = 0.4
	for fig in [general, officer]:
		for g in (fig as Node).find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color(1.0, 0.82, 0.6)
	fill.light_energy = 0.23
	fill.omni_range = 6.0
	fill.shadow_enabled = false
	fill.position = Vector3(0, 1.0, 1.0)
	add_child(fill)


func _unhandled_input(event: InputEvent) -> void:
	if not running:
		return
	# Во время QTE буквы — это ответы, а не «дальше».
	if key_need == 0 and not qte_active and Game.is_next(event):
		level.hud.advance_line()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and shake_active:
		# screen_relative — пиксели экрана, не зависят от растяжения вьюпорта.
		var mm := event as InputEventMouseMotion
		_shake_motion(mm.screen_relative.x if mm.screen_relative != Vector2.ZERO else mm.relative.x)
		return
	if event is InputEventMouseMotion and _look_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw = clampf(_yaw - m.relative.x * sensitivity, -deg_to_rad(yaw_limit), deg_to_rad(yaw_limit))
		_pitch = clampf(_pitch - m.relative.y * sensitivity, -deg_to_rad(pitch_down_limit), deg_to_rad(pitch_limit))
	if event is InputEventKey and event.pressed and not event.echo:
		if key_need != 0:
			_key_pressed = event.physical_keycode
		elif event.physical_keycode == KEY_SPACE and _qte_active:
			_qte_pressed = true


func _process(delta: float) -> void:
	# Взгляд догоняет цель с запаздыванием: даже резкий рывок мышью — плавный поворот.
	var follow := daze_follow_qte if shake_active else daze_follow
	var k := 1.0 - exp(-delta * follow)
	var py := _view_yaw
	var pp := _view_pitch
	_view_yaw = lerpf(_view_yaw, _yaw, k)
	_view_pitch = lerpf(_view_pitch, _pitch, k)
	_view_shake_x = lerpf(_view_shake_x, _shake_x, 1.0 - exp(-delta * 9.0))
	view_speed = Vector2(_view_yaw - py, _view_pitch - pp).length() / maxf(delta, 0.0001)
	_pressure_time += delta
	var pressure := smoothstep(0.35, 0.94, float(level.post.rupture_intensity))
	var t := _pressure_time
	var vibration := Vector3(sin(67*t)+0.4*sin(131*t), sin(81*t)+0.35*cos(115*t), sin(46*t))
	var kick := _impact * cos((1.0-_impact)*6.0)
	var angles := Vector3(_base_pitch + _view_pitch, _base_yaw + _view_yaw + _focus_yaw, 0.0)
	angles += vibration * pressure * 0.022 + Vector3(-0.042,0.012,0.018) * kick
	var lean := smoothstep(deg_to_rad(31.0), deg_to_rad(76.0), -_view_pitch)
	cam.position = _cam_pos + Vector3(0, -0.035, -0.23) * lean + _shake_offset
	cam.basis = Basis.from_euler(angles, EULER_ORDER_YXZ)
	cam.fov = 62.0 + kick * 6.0
	_impact = maxf(0.0, _impact - delta * 3.8)
	if _daze and level:
		# Расфокус: постоянный лёгкий + сильнее, пока голова поворачивается.
		var post = level.post
		var want := daze_blur + clampf(view_speed * 0.22, 0.0, 1.0) * daze_motion_blur
		post.eyes_blur = lerpf(post.eyes_blur, want, 1.0 - exp(-delta * 6.0))


func _say(line: Array) -> void:
	await level.hud.say(line[0], line[1], line[2])


func wait_for_draw() -> void:
	await level.wait(4.2)

func begin_performance() -> void:
	pass

const PEAK := Vector3(0.94, 0.64, 1.0)
@export_range(0.1, 0.15, 0.01) var residual_glitch := 0.12

func run(start_at := 0) -> void:
	running = true
	set_process(true)
	var hud = level.hud
	var post = level.post
	cam.current = true
	_room = level.play_loop_2d("room", -10.0)
	_heart = level.play_loop_2d("heart", -14.0)
	post.eyes_enabled = true
	if start_at == 0:
		await _intro(hud, post)
	else:
		_look_enabled = true
		_daze = true
		_pitch = deg_to_rad(6.0)
		_view_pitch = _pitch
		post.eyes_lids = false
		post.eyes_open = 1.0
		post.eyes_blur = daze_blur
		general.global_position = $Front.global_position
		await hud.fade_to(0.0, 0.0)
	if start_at <= 1:
		await _questions(hud, post, start_at == 1)
	if start_at <= 2:
		post.set_rupture(PEAK.x, PEAK.y, PEAK.z)
		await _reply(post)
	else:
		post.set_rupture(PEAK.x * residual_glitch, PEAK.y * residual_glitch, residual_glitch)
	await _finale(hud, post, start_at == 4)

func _intro(hud, post) -> void:
	post.eyes_open = 0.0
	post.eyes_blur = 1.0
	# Очнулась, голова опущена: первое, что она видит, — свои руки.
	_yaw = 0.0
	_pitch = deg_to_rad(hands_pitch)
	_view_yaw = _yaw
	_view_pitch = _pitch
	await hud.fade_to(0.0, 0.0)
	await level.wait(2.2)
	if level.has_method("ascii_exit"):
		level.play_2d("breath_recover", -13)
	# Веки: приоткрыть, закрыть, моргнуть, открыть.
	var tw := create_tween()
	tw.tween_property(post, "eyes_open", 0.3, 1.3)
	tw.parallel().tween_property(post, "eyes_blur", 0.8, 1.3)
	tw.tween_property(post, "eyes_open", 0.04, 0.5)
	tw.tween_interval(0.6)
	tw.tween_property(post, "eyes_open", 0.6, 1.4)
	tw.parallel().tween_property(post, "eyes_blur", 0.45, 1.4)
	tw.tween_property(post, "eyes_open", 0.1, 0.18)
	tw.tween_property(post, "eyes_open", 0.75, 0.5)
	tw.tween_interval(0.5)
	tw.tween_property(post, "eyes_open", 1.0, 1.2)
	tw.parallel().tween_property(post, "eyes_blur", daze_blur + 0.1, 1.6)
	await tw.finished
	# Веки открыты, но в голове туман: остаётся только расфокус.
	post.eyes_lids = false
	_daze = true
	# Медленно поднимает голову.
	var tu := create_tween()
	tu.tween_property(self, "_pitch", deg_to_rad(6.0), 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tu.finished
	while absf(_view_pitch - _pitch) > 0.004:
		await Game.frame()
	_look_enabled = true
	begin_performance()
	await level.wait(0.8)
	for line in Lines.L_INTERRO_HANDS:
		await _say(line)
		await level.wait(0.45)
	await level.wait(1.8)

	for line in Lines.L_INTERRO_INTRO:
		await _say(line)
		await level.wait(0.35)

func _questions(hud, post, skip_first_line: bool) -> void:
	# ---- Жёсткий допрос ----
	if not skip_first_line:
		await level.wait(1.6)
	level.play_2d("slam", 0.0)
	_shake(0.6)
	post.set_rupture(0.12, 0.0, 0.12)
	post.pulse_rupture(0.9, 0.4)
	level.play_2d("glitch", -6.0)
	var ints := [0.18, 0.26, 0.34, 0.44]
	var breaks := [0.30, 0.50, 0.68, 0.86]
	for i in Lines.QTE.size():
		var q: Dictionary = Lines.QTE[i]
		while true:
			if skip_first_line:
				skip_first_line = false
			else:
				await hud.say(Lines.INTERROGATOR, q["ask"], 2.0)
			var res: String = await _qte_chain(i, q["steps"])
			qte_log.append({"i": i, "res": res})
			if res == "ok":
				break
			# Сорвалась: помехи откатываются к уровню вопроса.
			post.set_rupture(ints[i - 1] if i > 0 else 0.12, 0.0, breaks[i - 1] if i > 0 else 0.12)
			await hud.say(Lines.INTERROGATOR, q["miss"], 2.4)
		# Пройдено: симуляция трещит сильнее.
		level.play_2d("glitch", -2.0)
		post.set_rupture(ints[i], 0.0, breaks[i])
		post.pulse_rupture(1.0, 0.42)
		_shake(0.5 + i * 0.2)
		if q["ok"] != "":
			await hud.say(Lines.INTERROGATOR, q["ok"], 2.6)
		else:
			await level.wait(1.0)
		if i == 1:
			for ml in Lines.L_INTERRO_MID:
				await _say(ml)
		if i == 2:
			level.play_2d("slam", 0.0)
			_shake(0.8)

	# ---- Финал ----
	for index in Lines.L_FINAL.size():
		var line: Array = Lines.L_FINAL[index]
		if index == 2:
			post.transition_to(Vector3(0.68, 0.28, 0.93), line[2])
		elif index == 3:
			post.transition_to(Vector3(0.94, 0.64, 1.0), line[2] - 0.15)
		await _say(line)

func _reply(post) -> void:
	# Вера отвечает ему: QTE клавишами, каждая клавиша — кусок ответа.
	while true:
		var rr: String = await _qte_retort()
		retort_log.append(rr)
		if rr == "ok":
			break
		_heart.volume_db = -14.0
		post.transition_to(PEAK, 0.7)
		await _say(Lines.RETORT_MISS)
	await level.wait(0.6)

func _finale(hud, post, shot_only: bool) -> void:
	if shot_only:
		_pitch = deg_to_rad(5.0)
		_view_pitch = _pitch
	else:
		for line in Lines.L_AFTER_RETORT:
			await _say(line)
	_look_enabled = false
	# Камера сама смотрит на Краузе.
	var tl := create_tween()
	tl.tween_property(self, "_yaw", 0.0, 1.2)
	tl.parallel().tween_property(self, "_pitch", deg_to_rad(5), 1.2)
	await wait_for_draw()
	hud.clear_subtitle()
	hud.set_hud_visible(false)
	_daze = false
	post.eyes_enabled = false
	if level.has_method("ascii_exit"):
		level.ascii_exit()
	post.transition_to(Vector3(0.96, 0.8, 1.0), 0.52)
	await level.wait(0.55)
	_room.stop()
	_heart.stop()
	await level.wait(shot_delay)
	level.fire_final_shot()
	await post.final_impact()
	await level.wait(2.6)
	level.silence_all()
	await Game.frame()
	set_process(false)
	running = false
	finished.emit()


func _shake(a: float) -> void:
	if _shake_tw:
		_shake_tw.kill()
	var tw := create_tween()
	_shake_tw = tw
	var base := Vector3.ZERO
	for k in 6:
		tw.tween_property(self, "_shake_offset", base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.03 * a, 0.04)
	tw.tween_property(self, "_shake_offset", base, 0.05)


## Цепочка QTE одного вопроса. Возвращает "ok", если пройдены все шаги,
## иначе результат сорванного шага: "early"/"late" (Пробел мимо окна),
## "skip" (не нажато / клавиша зажата заранее), "slow" (не успела мотнуть головой).
func _qte_chain(qi: int, steps: Array) -> String:
	for si in steps.size():
		var st: Dictionary = steps[si]
		var res: String
		if st["type"] == "shake":
			res = await _qte_shake(int(st["n"]), float(st["t"]), si, steps.size())
		else:
			res = await _qte(float(st.get("dur", qte_duration)), st.get("win", qte_window), si, steps.size())
		if res != "ok":
			return res
		# Шаг пройден — помехи подрастают внутри вопроса (как у Евфросинии).
		var f := float(si + 1) / float(steps.size())
		_post_step(qi, f)
	return "ok"


func _play_qte_result(result: String, step: int, steps: int, volume := -4.0) -> void:
	if result != "ok":
		level.play_2d("qte_miss", volume)
	elif step + 1 >= steps:
		level.play_2d("qte_ok", volume)
	else:
		level.play_2d("qte_step", volume)


func _post_step(qi: int, f: float) -> void:
	var post = level.post
	var bi: float = [0.12, 0.30, 0.50, 0.68][qi]
	var gi: float = [0.16, 0.20, 0.18, 0.18][qi]
	post.set_rupture(clampf(post.rupture_intensity + 0.025, 0.0, 0.5), 0.0, clampf(bi + gi * f, 0.0, 0.9))
	post.pulse_rupture(0.82 + 0.18 * f, 0.30)
	_shake(0.3 + f * 0.4)


## QTE «нет»: мотать головой (мышь влево-вправо) — need рывков от края до края
## за time_limit секунд. Голова сама тянется к центру, поэтому рывки должны быть резкими.
func _qte_shake(need: int, time_limit: float, step: int, steps: int) -> String:
	var hud = level.hud
	hud.qte_show_shake(Lines.QTE_SHAKE_PROMPT, need, step, steps)
	_shake_x = _yaw / deg_to_rad(shake_yaw) if shake_yaw > 0.0 else 0.0
	_shake_x = clampf(_shake_x, -1.0, 1.0)
	_shake_n = 0
	_shake_last = 0
	shake_need_dir = 0
	_qte_pressed = false
	qte_active = true
	shake_active = true
	qte_p = 0.0
	level.play_2d("qte_tick", -6.0)
	var t := 0.0
	var sounded := 0
	var res := "slow"
	while t < time_limit:
		await Game.frame()
		var dt := get_process_delta_time()
		t += dt
		qte_p = t / time_limit
		# Голову тянет обратно к центру.
		_shake_x = lerpf(_shake_x, 0.0, 1.0 - exp(-dt * 0.8))
		_yaw = _shake_x * deg_to_rad(shake_yaw)
		hud.qte_shake(1.0 - t / time_limit, _shake_n, _view_shake_x, shake_need_dir)
		if _shake_n >= need:
			res = "ok"
			break
		if sounded != _shake_n:
			sounded = _shake_n
			level.play_2d("qte_step", -10.0)
	shake_active = false
	qte_active = false
	shake_need_dir = 0
	hud.qte_result("ok" if res == "ok" else "miss")
	_play_qte_result(res, step, steps)
	# Голова возвращается к центру.
	var tw := create_tween()
	tw.tween_property(self, "_yaw", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	await level.wait(0.45)
	hud.qte_hide()
	return res


## QTE «Ответить ему»: клавиши по очереди, на каждую — retort_key_time.
## Верная клавиша — следующий кусок ответа Веры появляется в субтитре.
## Не та клавиша или не успела — "miss" (Краузе переспрашивает, повтор).
func _qte_retort() -> String:
	var hud = level.hud
	var parts: Array = Lines.RETORT
	var keys: Array = []
	var last := 0
	for i in parts.size():
		var kk: int = RETORT_KEYS[randi() % RETORT_KEYS.size()]
		while kk == last:
			kk = RETORT_KEYS[randi() % RETORT_KEYS.size()]
		keys.append(kk)
		last = kk
	var said := ""
	var res := "ok"
	for i in keys.size():
		var kc: int = keys[i]
		hud.qte_show(OS.get_keycode_string(kc), Lines.QTE_RETORT_PROMPT, i, keys.size(), keys)
		_key_pressed = 0
		key_need = kc
		qte_active = true
		level.play_2d("qte_tick", -6.0)
		var t := 0.0
		var got := false
		while t < retort_key_time:
			await Game.frame()
			t += get_process_delta_time()
			qte_p = t / retort_key_time
			hud.qte_progress(clampf(qte_p, 0.0, 1.0), 0.0, 1.0)
			if _key_pressed != 0:
				got = _key_pressed == kc
				break
		key_need = 0
		qte_active = false
		if not got:
			res = "miss"
			hud.qte_result("miss")
			level.play_2d("qte_miss", -4.0)
			await level.wait(0.4)
			hud.qte_hide()
			hud.clear_subtitle()
			return res
		said += String(parts[i])
		hud.qte_result("ok")
		_play_qte_result("ok", i, keys.size(), -6.0)
		var remaining := 1.0 - float(i + 1) / keys.size()
		_impact = 1.0
		level.post.repel(PEAK * lerpf(residual_glitch, 1.0, remaining), PEAK * residual_glitch)
		_heart.volume_db = lerpf(-30.0, -14.0, remaining)
		_say_hold("Вера", said)
		await level.wait(0.12)
	hud.qte_hide()
	# Дать дочитать весь ответ.
	await level.hud.say("Вера", said, 3.2 + said.length() * 0.02)
	return res


## Показать реплику без ожидания (она висит, пока её не заменят).
func _say_hold(sp: String, text: String) -> void:
	level.hud.say(sp, text, 30.0)
	level.hud._next.text = ""   # во время QTE реплику не пролистать


func _shake_motion(dx: float) -> void:
	_shake_x = clampf(_shake_x + dx / shake_px, -1.0, 1.0)
	var side := 0
	if _shake_x >= shake_edge:
		side = 1
	elif _shake_x <= -shake_edge:
		side = -1
	if side != 0 and side != _shake_last:
		_shake_last = side
		_shake_n += 1
		shake_need_dir = -side
		var post = level.post
		post.pulse_rupture(0.45, 0.2)


## Одно QTE «Пробел» в окне кольца. Возвращает "ok" (нажатие в окне),
## "early"/"late" (мимо окна), "skip" (не нажато / клавиша зажата заранее).
func _qte(duration: float, window: Vector2, step := 0, steps := 0) -> String:
	var hud = level.hud
	hud.qte_show(Lines.QTE_KEY, Lines.QTE_PROMPT, step, steps)
	_qte_pressed = false
	_qte_active = true
	qte_active = true
	qte_p = 0.0
	level.play_2d("qte_tick", -6.0)
	var t := 0.0
	var res := "skip"
	var a := window.x
	var b := window.y
	qte_win = window
	var ticked := false
	while t < duration:
		await Game.frame()
		# Judge the cursor on the frame the player saw.
		if _qte_pressed:
			res = "ok" if a <= qte_p and qte_p <= b else "early" if qte_p < a else "late"
			break
		t += get_process_delta_time()
		var p := t / duration
		qte_p = p
		hud.qte_progress(clampf(p, 0.0, 1.0), a, b)
		if p >= a and not ticked:
			ticked = true
			level.play_2d("qte_tick", -2.0)
	_qte_active = false
	qte_active = false
	_qte_pressed = false
	hud.qte_result("ok" if res == "ok" else "miss")
	_play_qte_result(res, step, steps)
	await level.wait(0.45)
	hud.qte_hide()
	return res
