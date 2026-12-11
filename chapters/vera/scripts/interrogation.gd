extends Node3D
## Часть III. Допрос от первого лица. Комната внутри уровня (глубоко под
## картой). Вера сидит на стуле, руки в наручниках лежат перед ней
## (точка HandsAnchor — для будущей модели рук). Очнувшись, она сначала
## смотрит вниз на свои руки, потом поднимает взгляд. Офицер стоит у двери,
## генерал ходит по точкам GenPath и говорит. Жёсткий допрос — QTE
## «сохранить молчание» (Пробел), с каждым пройденным QTE растёт разрушение
## симуляции (ASCII). Финал: полный ASCII → выстрел и в тот же кадр чёрный
## экран → тишина → сигнал finished (уровень испускает chapter_finished).

signal finished

const Lines := preload("res://chapters/vera/lines_ru.gd")
const Figure := preload("res://chapters/vera/scripts/figure.gd")

@export var qte_duration := 2.4     ## время заполнения кольца
@export var qte_window := Vector2(0.62, 0.86)  ## окно нажатия (доли кольца)
@export var yaw_limit := 75.0
@export var pitch_limit := 35.0
@export var pitch_down_limit := 55.0  ## вниз — чтобы видеть руки на коленях/столе
@export var hands_pitch := -32.0     ## взгляд на руки при пробуждении
@export var sensitivity := 0.0022

var level: Node
var running := false
var qte_log: Array = []      # для проверки: результаты всех QTE
var qte_p := 0.0            # прогресс текущего QTE (0..1)
var qte_active := false
var black_at_shot := -1.0   # для проверки: затемнение в кадр выстрела

var _yaw := 0.0
var _pitch := 0.0
var _base_basis: Basis
var _look_enabled := false
var _qte_active := false
var _qte_pressed := false
var _walking := false
var _gen_target := Vector3.ZERO
var _gen_pause := 0.0
var _gen_i := 0
var _gen_look: Variant = null
var _path: Array = []
var _steps: AudioStreamPlayer3D
var _room: AudioStreamPlayer
var _heart: AudioStreamPlayer

@onready var cam: Camera3D = $Cam
@onready var general: Node3D = $General
@onready var officer: Node3D = $Officer
var gen_pistol: Node3D


func _ready() -> void:
	_base_basis = cam.basis
	for c in $GenPath.get_children():
		_path.append((c as Node3D).global_position)
	_gen_target = general.global_position
	gen_pistol = get_node_or_null("General/Visual/Body/ArmR/Hand/Pistol")
	if gen_pistol:
		gen_pistol.visible = false
	_steps = AudioStreamPlayer3D.new()
	general.add_child(_steps)
	set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseMotion and _look_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw = clampf(_yaw - m.relative.x * sensitivity, -deg_to_rad(yaw_limit), deg_to_rad(yaw_limit))
		_pitch = clampf(_pitch - m.relative.y * sensitivity, -deg_to_rad(pitch_down_limit), deg_to_rad(pitch_limit))
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		if _qte_active:
			_qte_pressed = true


func _process(delta: float) -> void:
	cam.basis = _base_basis * Basis.from_euler(Vector3(_pitch, _yaw, 0))
	# Генерал ходит по комнате.
	var d := _gen_target - general.global_position
	d.y = 0
	if d.length() > 0.08:
		general.global_position += d.normalized() * minf(d.length(), 1.05 * delta)
		_face_gen(general.global_position + d, delta)
		if not _steps.playing:
			_steps.play()
	else:
		if _steps.playing:
			_steps.stop()
		if _gen_look != null:
			_face_gen(_gen_look, delta)
		if _walking:
			_gen_pause -= delta
			if _gen_pause <= 0.0 and not _path.is_empty():
				_gen_i = (_gen_i + 1) % _path.size()
				_gen_target = _path[_gen_i]
				_gen_pause = randf_range(1.6, 3.0)


func _face_gen(p: Vector3, delta: float) -> void:
	var d := p - general.global_position
	d.y = 0
	if d.length() > 0.05:
		general.rotation.y = lerp_angle(general.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-delta * 5.0))


func _say(line: Array) -> void:
	var sp: String = line[0]
	if sp.begins_with("Офицер"):
		_gen_look = officer.global_position
	elif sp.begins_with("Генерал"):
		_gen_look = officer.global_position if sp.ends_with("|de") else cam.global_position
	await level.hud.say(sp, line[1], line[2])


func run() -> void:
	running = true
	set_process(true)
	var hud = level.hud
	var post = level.post
	cam.current = true
	_steps.stream = level.sound("steps")
	_steps.volume_db = -6.0
	_room = level.play_loop_2d("room", -10.0)
	_heart = level.play_loop_2d("heart", -14.0)
	post.eyes_enabled = true
	post.eyes_open = 0.0
	post.eyes_blur = 1.0
	# Очнулась, голова опущена: первое, что она видит, — свои руки.
	_yaw = 0.0
	_pitch = deg_to_rad(hands_pitch)
	await hud.fade_to(0.0, 0.0)
	await level.wait(2.2)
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
	tw.parallel().tween_property(post, "eyes_blur", 0.0, 1.6)
	_walking = true
	_gen_pause = 1.0
	await tw.finished
	post.eyes_enabled = false
	# Смотрит на руки, пока генерал говорит о «первой ночи».
	for line in Lines.L_INTERRO_HANDS:
		await _say(line)
		await level.wait(0.3)
	# Медленно поднимает голову.
	var tu := create_tween()
	tu.tween_property(self, "_pitch", deg_to_rad(-4.0), 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tu.finished
	_look_enabled = true
	hud.show_controls("Мышь — повернуть голову · Пробел — в QTE", 6.0)

	for line in Lines.L_INTERRO_INTRO:
		await _say(line)
		await level.wait(0.35)

	# ---- Жёсткий допрос ----
	_walking = false
	_gen_target = $Front.global_position
	_gen_look = cam.global_position
	await level.wait(1.6)
	level.play_2d("slam", 0.0)
	_shake(0.6)
	post.glitch = 0.12
	post.intensity = 0.04
	level.play_2d("glitch", -6.0)
	var steps := [0.2, 0.38, 0.56, 0.74]
	var glitches := [0.25, 0.4, 0.55, 0.72]
	for i in Lines.QTE.size():
		var q: Dictionary = Lines.QTE[i]
		while true:
			_gen_look = cam.global_position
			await hud.say("Генерал", q["ask"], 2.0)
			var res: String = await _qte()
			qte_log.append({"i": i, "res": res})
			if res == "ok":
				break
			await hud.say("Генерал", q["miss"], 2.4)
		# Пройдено: симуляция трещит сильнее.
		level.play_2d("glitch", -2.0)
		var t2 := create_tween()
		t2.tween_property(post, "intensity", steps[i], 1.0)
		t2.parallel().tween_property(post, "glitch", glitches[i], 0.4)
		if q["ok"] != "":
			await hud.say("Генерал", q["ok"], 2.6)
		else:
			await level.wait(1.0)
		if i == 1:
			for ml in Lines.L_INTERRO_MID:
				await _say(ml)
			_gen_target = $Front.global_position
		if i == 2:
			level.play_2d("slam", 0.0)
			_shake(0.8)

	# ---- Финал ----
	for line in Lines.L_FINAL:
		await _say(line)
	_gen_look = cam.global_position
	_gen_target = $Aim.global_position
	var gv := general.get_node_or_null("Visual")
	if gv and gv.has_method("pose"):
		gv.pose("aim")
	if gen_pistol:
		gen_pistol.visible = true
	_look_enabled = false
	# Камера сама смотрит на генерала.
	var tl := create_tween()
	tl.tween_property(self, "_yaw", 0.0, 1.2)
	tl.parallel().tween_property(self, "_pitch", deg_to_rad(4), 1.2)
	await level.wait(1.0)
	var tf := create_tween()
	tf.tween_property(post, "intensity", 1.0, 3.6).set_ease(Tween.EASE_IN)
	tf.parallel().tween_property(post, "glitch", 0.95, 3.6)
	await tf.finished
	# Только когда весь экран — ASCII.
	while not post.is_full_ascii():
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	hud.clear_subtitle()
	hud.set_hud_visible(false)
	# Выстрел — и в тот же кадр чёрный экран: её убивают.
	if _room:
		_room.stop()
	if _heart:
		_heart.stop()
	_steps.stop()
	level.fire_final_shot()
	hud.fade_to(1.0, 0.0)
	post.intensity = 0.0
	post.glitch = 0.0
	black_at_shot = hud.fade_alpha()
	# Тишина.
	await level.wait(2.6)
	level.silence_all()
	await get_tree().process_frame
	set_process(false)
	running = false
	finished.emit()


func _shake(a: float) -> void:
	var tw := create_tween()
	var base := cam.position
	for k in 6:
		tw.tween_property(cam, "position", base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.03 * a, 0.04)
	tw.tween_property(cam, "position", base, 0.05)


## Одно QTE. Возвращает "ok" (нажатие в окне), "early" (нажатие до окна),
## "skip" (не нажато / клавиша зажата заранее).
func _qte() -> String:
	var hud = level.hud
	hud.qte_show(Lines.QTE_KEY, Lines.QTE_PROMPT)
	_qte_pressed = false
	_qte_active = true
	qte_active = true
	qte_p = 0.0
	level.play_2d("qte_tick", -6.0)
	var t := 0.0
	var res := "skip"
	var a := qte_window.x
	var b := qte_window.y
	var ticked := false
	while t < qte_duration:
		await get_tree().process_frame
		t += get_process_delta_time()
		var p := t / qte_duration
		qte_p = p
		hud.qte_progress(clampf(p, 0.0, 1.0), a, b)
		if p >= a and not ticked:
			ticked = true
			level.play_2d("qte_tick", -2.0)
		if _qte_pressed:
			res = "ok" if (p >= a and p <= b) else "early" if p < a else "late"
			break
	_qte_active = false
	qte_active = false
	_qte_pressed = false
	hud.qte_result("ok" if res == "ok" else "miss")
	level.play_2d("qte_ok" if res == "ok" else "qte_miss", -4.0)
	await level.wait(0.6)
	hud.qte_hide()
	return res
