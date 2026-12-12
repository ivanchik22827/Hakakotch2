extends Node3D
## Глава «Марина Василевская». Точка входа: res://chapters/marina/marina.tscn
##
## Контракт с оболочкой тот же, что у других глав: глава стартует сама,
## в конце ровно один раз испускает chapter_finished и больше не принимает ввод.
##
## Скрипт связывает готовые части: прогресс (station_progress.gd), головоломки
## (puzzle_host.gd), модули станции (station_module.gd), игрока и HUD.
## Как подключать головоломки — README.md.

signal chapter_finished

const Lines := preload("res://chapters/marina/lines_ru.gd")
const Progress := preload("res://chapters/marina/scripts/station_progress.gd")

## Точка взаимодействия терминала связи: сначала настройка сигнала, в конце сеанс.
const COMMS_POINT := "comms"
## Первый кадр: взгляд почти по горизонту, терминал связи на фоне Земли.
const START_PITCH := deg_to_rad(-5.0)
## Во сколько раз слабее рассеянный свет в аварийном режиме.
const EMERGENCY_AMBIENT := 0.5
## Ближе этого расстояния от плеч до камеры (м) фигура закрывает экран и прячется.
const BODY_HIDE_DISTANCE := 0.75
## То же для вытянутого в полёте тела: от его оси до камеры (м).
const BODY_AXIS_DISTANCE := 0.45
## Паузы между переключениями света при сбое и при восстановлении, с.
const FLICKER := [0.07, 0.11, 0.05, 0.22, 0.06, 0.09, 0.04]
## Сила глитча после 1-го, 2-го и 3-го этапа финального сеанса.
const FINAL_GLITCH := [0.12, 0.26, 0.45]

@onready var player: CharacterBody3D = $Actors/Player
@onready var camera: Camera3D = $Camera
@onready var _body: Node3D = $Actors/Player/Body
@onready var hud: CanvasLayer = $HUD
@onready var host: CanvasLayer = $PuzzleHost
@onready var window: CanvasLayer = $PuzzleWindow
@onready var progress: Progress = $Progress
@onready var _glitch: ColorRect = $Glitch/Overlay
@onready var _environment: Environment = $WorldEnvironment.environment.duplicate()
@onready var _ambient := _environment.ambient_light_energy

var _modules: Array[Node] = []
var _points: Array[Node] = []
var _target: Node3D
var _cooldown := 0.0
var _finished := false
var _power_tween: Tween


func _ready() -> void:
	$WorldEnvironment.environment = _environment
	_modules = $Station.get_children()
	for module in _modules:
		_points.append_array(module.get_node("Interaction").get_children())
		module.player_entered.connect(_on_module_entered)

	host.opened.connect(_on_puzzle_opened)
	host.closed.connect(_on_puzzle_closed)
	progress.changed.connect(_refresh)
	progress.emergency_started.connect(_run_power_failure)
	progress.emergency_resolved.connect(_run_power_restore)

	var spawn: Marker3D = $Markers/PlayerSpawn
	player.set("camera", camera)
	player.place(spawn.global_position, spawn.global_rotation.y)
	camera.set("follow", player)
	camera.set("pitch", START_PITCH)
	camera.snap()
	camera.current = true

	_set_glitch(0.0)
	_refresh()
	_set_control(true)
	hud.fade_to(0.0, 1.2)
	hud.show_place(Lines.PLACE)
	hud.notice(Lines.NOTICE_CONTROLS, 7.0)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ============================================================== управление
## Отдать или забрать у игрока персонажа и камеру.
func _set_control(on: bool) -> void:
	player.set("control_enabled", on)
	camera.set("input_enabled", on)
	hud.set_exploring(on)
	_cooldown = 0.3
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_target = null
		_body.visible = true
		hud.clear_prompt()


func _has_control() -> bool:
	return player.get("control_enabled")


func _unhandled_input(event: InputEvent) -> void:
	if not _has_control():
		return
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_E and _target and _cooldown <= 0.0:
			get_viewport().set_input_as_handled()
			_activate(_target)


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _has_control():
		_update_target()
		var shoulders: Vector3 = player.global_position + Vector3.UP * camera.pivot_height
		var eye := camera.global_position
		_body.visible = eye.distance_to(shoulders) > BODY_HIDE_DISTANCE and player.distance_to_body(eye) > BODY_AXIS_DISTANCE


# ========================================================== взаимодействие
## Какое задание сейчас стоит за точкой взаимодействия.
func task_at(point: Node3D) -> StringName:
	if point.id != COMMS_POINT:
		return StringName(point.id)
	return Progress.FINAL if progress.is_done(Progress.SIGNAL) else Progress.SIGNAL


func _update_target() -> void:
	_target = null
	var best := INF
	for point in _points:
		var distance: float = point.distance_to_point(player.global_position)
		if distance <= point.radius and distance < best:
			best = distance
			_target = point
	player.near_handhold = _target != null
	if _target == null or camera.is_position_behind(_target.anchor()):
		hud.clear_prompt()
		return
	var task := task_at(_target)
	var at := camera.unproject_position(_target.anchor())
	match progress.state_of(task):
		Progress.State.AVAILABLE:
			hud.show_prompt(Lines.PROMPTS[task], &"available", at)
		Progress.State.DONE:
			hud.show_prompt(Lines.PROMPT_DONE, &"done", at)
		_:
			hud.show_prompt(_lock_reason(task), &"blocked", at)


func _lock_reason(task: StringName) -> String:
	if task == Progress.FINAL:
		return Lines.LOCK_PROGRAM
	if task == Progress.ELECTRICITY:
		return Lines.LOCK_POWER_OK
	return Lines.LOCK_NO_POWER if progress.emergency else Lines.LOCK_NO_LINK


func _activate(point: Node3D) -> void:
	var task := task_at(point)
	if progress.state_of(task) != Progress.State.AVAILABLE:
		return
	# Сначала Марина подплывает и берётся за край, потом появляется головоломка.
	_set_control(false)
	_body.approach(point.get_node("Grip"))
	var tween := create_tween()
	tween.tween_interval(_body.reach_duration)
	tween.tween_callback(_open_puzzle.bind(task))


func _open_puzzle(task: StringName) -> void:
	if not host.open(task, window.screen):
		_leave_terminal()
		hud.notice(Lines.NOTICE_BROKEN)
		return
	# Пока окно едет, Esc не работает.
	host.set_process_unhandled_key_input(false)
	# У финального сеанса рамка едва заметная: его глитчи нарастают сами.
	await window.open(task == Progress.FINAL)
	host.set_process_unhandled_key_input(true)


## Управление вернётся, когда окно уедет и мир соберётся обратно.
func _leave_terminal() -> void:
	await _close_window()
	_body.release()
	_set_control(true)


func _close_window() -> void:
	if window.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await window.close()


# ============================================================= головоломки
func _on_puzzle_opened(_task: StringName, puzzle: Control) -> void:
	_set_control(false)
	if puzzle.has_signal("stage_completed"):
		puzzle.connect("stage_completed", _on_final_stage)


func _on_puzzle_closed(task: StringName, completed: bool) -> void:
	if task == Progress.FINAL and completed:
		progress.complete(task)
		await _close_window()
		_run_finale()
		return
	_set_glitch(0.0)
	await _leave_terminal()
	if not completed:
		return
	progress.complete(task)
	if task == Progress.SIGNAL:
		hud.notice(Lines.NOTICE_LINK, 6.0)
	elif task in Progress.SCIENCE:
		hud.notice(Lines.NOTICE_READY if progress.science_done() else Lines.NOTICE_SCIENCE)


# ================================================================= прогресс
func _refresh() -> void:
	hud.set_objective(_objective_text())
	for point in _points:
		point.get_node("Beacon").visible = progress.state_of(task_at(point)) == Progress.State.AVAILABLE


func _objective_text() -> String:
	if progress.is_done(Progress.FINAL):
		return ""
	if not progress.is_done(Progress.SIGNAL):
		return Lines.TASKS[Progress.SIGNAL]
	if progress.emergency:
		return "%s\n  ·  %s" % [Lines.OBJECTIVE_EMERGENCY, Lines.TASKS[Progress.ELECTRICITY]]
	if progress.science_done():
		return Lines.TASKS[Progress.FINAL]
	var text := Lines.OBJECTIVE_PROGRAM
	for task in Progress.SCIENCE:
		text += "\n  %s  %s" % ["+" if progress.is_done(task) else "·", Lines.TASKS[task]]
	return text


func _on_module_entered(module: Node3D) -> void:
	if module.display_name != "" and not _finished:
		hud.show_place(module.display_name)


# =================================================================== авария
func set_emergency_lighting(on: bool) -> void:
	for module in _modules:
		module.emergency = on
	_environment.ambient_light_energy = _ambient * (EMERGENCY_AMBIENT if on else 1.0)


func _run_power_failure() -> void:
	var tween := _new_power_tween()
	tween.tween_interval(1.6)
	tween.tween_callback(camera.shake.bind(0.7))
	_flicker(tween, true)
	tween.tween_callback(hud.notice.bind(Lines.NOTICE_EMERGENCY))


func _run_power_restore() -> void:
	var tween := _new_power_tween()
	_flicker(tween, false)
	tween.tween_callback(hud.notice.bind(Lines.NOTICE_POWER))


func _new_power_tween() -> Tween:
	if _power_tween:
		_power_tween.kill()
	_power_tween = create_tween()
	return _power_tween


func _flicker(tween: Tween, emergency: bool) -> void:
	var on := emergency
	for pause: float in FLICKER:
		tween.tween_callback(set_emergency_lighting.bind(on))
		tween.tween_interval(pause)
		on = not on
	tween.tween_callback(set_emergency_lighting.bind(emergency))


# ==================================================================== финал
func _set_glitch(intensity: float, rupture := 0.0) -> void:
	var material: ShaderMaterial = _glitch.material
	material.set_shader_parameter("intensity", intensity)
	material.set_shader_parameter("rupture", rupture)
	material.set_shader_parameter("break_lvl", intensity)
	_glitch.visible = intensity > 0.001


func _on_final_stage(stage: int) -> void:
	_set_glitch(FINAL_GLITCH[stage - 1])


## Последний глитч: симуляция рвётся, экран гаснет, глава закончена.
func _run_finale() -> void:
	_finished = true
	_set_control(false)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void: _set_glitch(lerpf(FINAL_GLITCH[-1], 1.0, t), t), 0.0, 1.0, 2.6) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tween.finished
	await hud.fade_to(1.0, 0.5).finished
	_set_glitch(0.0)
	hud.show_end(Lines.END_TITLE, Lines.END_NOTE)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	chapter_finished.emit()
