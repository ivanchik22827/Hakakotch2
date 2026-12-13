extends Node3D
## Глава «Марина Василевская». Точка входа: res://chapters/marina/marina.tscn
##
## Контракт с оболочкой тот же, что у других глав: глава стартует сама,
## в конце ровно один раз испускает chapter_finished и больше не принимает ввод.
##
## Скрипт связывает готовые части: прогресс (station_progress.gd), головоломки
## (puzzle_host.gd), модули станции (station_module.gd), игрока, HUD и реплики (story.gd).
## Как подключать головоломки — README.md.

signal chapter_finished

const Lines := preload("res://chapters/marina/lines_ru.gd")
const Progress := preload("res://chapters/marina/scripts/station_progress.gd")
const Story := preload("res://chapters/marina/scripts/story.gd")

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
## Последняя часть финального сеанса: дальше он идёт на весь экран.
const FINAL_CUT := 3
## Какой переход ведёт к отсеку.
const PASSAGES := {
	&"CommandBridge": "PassageBridge",
	&"BioLab": "PassageBio",
	&"MicroLab": "PassageMicro",
	&"TechModule": "PassageTech",
}
## Метка пути висит на уровне глаз, а не на полу.
const WAY_HEIGHT := Vector3.UP * 1.5
## Первая реплика звучит, когда уходит плашка с местом действия, с.
const INTRO_DELAY := 4.2

@onready var player: CharacterBody3D = $Actors/Player
@onready var camera: Camera3D = $Camera
@onready var _body: Node3D = $Actors/Player/Body
@onready var hud: CanvasLayer = $HUD
@onready var host: CanvasLayer = $PuzzleHost
@onready var window: CanvasLayer = $PuzzleWindow
@onready var progress: Progress = $Progress
@onready var audio: Node3D = $Audio
@onready var _environment: Environment = $WorldEnvironment.environment.duplicate()
@onready var _ambient := _environment.ambient_light_energy

const Handoff := preload("res://chapters/transitions/chapter_handoff.gd")
var _final_puzzle: PackedScene
var _modules: Array[Node] = []
var _points: Array[Node] = []
var _target: Node3D
var _cooldown := 0.0
const OUTRO := "res://chapters/outro/outro.tscn"
var entry_veil: CanvasLayer
var handoff: Node
var _finished := false
var _debug_final := false
var _power_tween: Tween
var _story: Story
var _blackout := false       ## свет уже погас (прогресс узнаёт об аварии чуть раньше)
var _atlas: Array[int] = []


## Раньше детей: окно головоломки перенимает настройки теней в своём _ready.
func _enter_tree() -> void:
	_pin_shadows()


# Копия таблицы ресурсов только для перехода. Сцена в редакторе и в кэше
# остаётся полной. В оболочке сохраняются имена, порядок и позы отсеков.
var _sections := {}


static func station_shell(scene: PackedScene) -> Node:
	var data := scene._bundled
	var variants: Array = data.variants.duplicate()
	var sections := {}
	for i in variants.size():
		var section = variants[i]
		if section is PackedScene and section.resource_path.begins_with("res://chapters/marina/modules/"):
			var marker := Node3D.new()
			marker.set_meta("section_id", i)
			var stub := PackedScene.new()
			stub.pack(marker)
			marker.free()
			variants[i] = stub
			sections[i] = section
	data.variants = variants
	var shell := PackedScene.new()
	shell._bundled = data
	var chapter := shell.instantiate()
	chapter.scene_file_path = scene.resource_path
	chapter._sections = sections
	return chapter


func _ready() -> void:
	if not _sections.is_empty():
		# Пока ASCII полностью закрывает кадр, добавляем по одному отсеку
		# с его физикой и освещением. Камера и ввод включатся после сборки.
		for marker in $Station.get_children() + get_children():
			if marker.has_meta("section_id"):
				await get_tree().process_frame
				var section: Node3D = _sections[marker.get_meta("section_id")].instantiate()
				section.name = marker.name
				section.transform = marker.transform
				marker.replace_by(section)
				marker.free()
		_sections.clear()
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

	_story = Story.new(hud.dialogue)
	add_child(_story)
	hud.waypoints.camera = camera

	progress.restore(Game.take_resume(&"marina").get("done", []))
	if progress.emergency:
		_blackout = true
		set_emergency_lighting(true)
	progress.changed.connect(_save)
	_save()

	_refresh()
	hud.dialogue.spoke.connect(func(who: String) -> void:
		if who == Lines.EARTH:
			audio.earth_speaks())
	audio.start(progress.emergency, progress.is_done(Progress.SIGNAL))
	if entry_veil:
		_set_control(false)
		hud.fade_to(0.0, 0.0)
		await entry_veil.reveal()
		entry_veil = null
	else:
		hud.fade_to(0.0, 1.2)
	_set_control(true)
	if _debug_final:
		_debug_play_final.call_deferred()
		return
	if get_tree().current_scene == self:
		_prefetch_final()
	hud.show_location(Lines.PLACE, Lines.PLACE_NOTE)
	hud.show_controls(Lines.CONTROLS)
	create_tween().tween_callback(_begin_story).set_delay(INTRO_DELAY)


## Запоминаются выполненные задания. После «Продолжить» Марина снова у пульта связи.
func _save() -> void:
	if not progress.is_done(Progress.FINAL):
		Game.save_point(&"marina", {"done": progress.done()})


## Марина начинает у пульта связи: сначала помехи в эфире, затем — что с ними делать.
func _begin_story() -> void:
	_story.begun = true
	if _has_control() and not progress.is_done(Progress.SIGNAL):
		_story.say_once(Lines.INTRO)
		_on_module_entered(_here())


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in _atlas.size():
		get_viewport().set_positional_shadow_atlas_quadrant_subdiv(i, _atlas[i])


## По умолчанию Godot меняет размер карты теней лампы, когда меняется её доля в кадре:
## тени в комнате прыгали при каждом повороте камеры. Равные ячейки держат размер постоянным.
## Места хватает на восемь ламп с тенями, на станции их пять.
func _pin_shadows() -> void:
	for i in 4:
		_atlas.append(get_viewport().get_positional_shadow_atlas_quadrant_subdiv(i))
		get_viewport().set_positional_shadow_atlas_quadrant_subdiv(i, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)


# ============================================================== управление
## Отдать или забрать у игрока персонажа и камеру.
func _set_control(on: bool) -> void:
	player.set("control_enabled", on)
	camera.set("input_enabled", on)
	hud.set_exploring(on)
	_story.listening = on
	_cooldown = 0.3
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_target = null
		_body.visible = true
		hud.clear_prompt()


func _has_control() -> bool:
	return player.get("control_enabled")


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_END or _debug_final or _finished or get_tree().current_scene != self:
		return
	if not entry_veil and not _has_control():
		return
	get_viewport().set_input_as_handled()
	_debug_final = true
	if not entry_veil:
		_debug_play_final.call_deferred()


func _debug_play_final() -> void:
	_set_control(false)
	await _open_puzzle(Progress.FINAL)
	if host.current and host.current.has_method("_sign_off"):
		host.current._sign_off()
	_debug_final = false


func _unhandled_input(event: InputEvent) -> void:
	if not _has_control():
		return
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif Game.is_next(event) and hud.dialogue.active:
		get_viewport().set_input_as_handled()
		hud.dialogue.advance()
	elif event.is_action_pressed(&"ona_interact") and _cooldown <= 0.0:
		get_viewport().set_input_as_handled()
		_use()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		_story.hint()


## E, когда никто не говорит: терминал, который ждёт, или почему он закрыт.
func _use() -> void:
	if _ready_to_use():
		_activate(_target)
	elif _target and progress.state_of(task_at(_target)) == Progress.State.LOCKED:
		audio.denied()
		_story.say(_lock_talk(task_at(_target)))


func _ready_to_use() -> bool:
	return _target != null and progress.state_of(task_at(_target)) == Progress.State.AVAILABLE


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _has_control():
		_update_target()
		_update_waypoints()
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
	if _target == null:
		hud.clear_prompt()
		return
	var task := task_at(_target)
	match progress.state_of(task):
		Progress.State.AVAILABLE:
			hud.show_prompt(Lines.PROMPTS[task], &"available")
		Progress.State.DONE:
			hud.show_prompt(Lines.PROMPT_DONE, &"done")
		_:
			hud.show_prompt(_lock_reason(task), &"blocked")


func _lock_reason(task: StringName) -> String:
	if task == Progress.FINAL:
		return Lines.LOCK_PROGRAM
	if task == Progress.ELECTRICITY:
		return Lines.LOCK_POWER_OK
	return Lines.LOCK_NO_POWER if progress.emergency else Lines.LOCK_NO_LINK


## То же словами Марины — с направлением, куда плыть вместо этого.
func _lock_talk(task: StringName) -> Array:
	if task == Progress.FINAL:
		return Lines.TOO_EARLY
	if task == Progress.ELECTRICITY:
		return Lines.POWER_OK
	return Lines.NO_POWER if progress.emergency else Lines.NO_LINK


# ==================================================================== путь
func _update_waypoints() -> void:
	var here := _here()
	var targets := {}
	_story.here = &""
	for point in _points:
		var task := task_at(point)
		# Авария началась, но свет ещё горит: о щите пока никто не знает.
		var known: bool = task != Progress.ELECTRICITY or _blackout
		if known and point != _target and progress.state_of(task) == Progress.State.AVAILABLE:
			var arrived: bool = point.owner == here
			targets[task] = _way_to(point, here)
			if arrived:
				_story.here = task
	hud.waypoints.set_targets(targets)


## Где сейчас Марина. На стыке важнее отсек, потом переход, потом узел.
func _here() -> Node3D:
	var found: Node3D = $Station/Hub
	for module in _modules:
		if module != $Station/Hub and module.get_node("Triggers/Zone").overlaps_body(player):
			if PASSAGES.has(module.name):
				return module
			found = module
	return found


## Следующая точка пути к терминалу: сам терминал, вход в отсек, переход или выход в узел.
func _way_to(point: Node3D, here: Node3D) -> Vector3:
	var room: Node3D = point.owner
	var passage: Node3D = $Station.get_node(PASSAGES[room.name])
	if here == room:
		return point.anchor()
	if here == passage:
		return room.to_global(WAY_HEIGHT)
	if here == $Station/Hub:
		return _middle(passage)
	if PASSAGES.has(here.name):
		return _middle($Station.get_node(PASSAGES[here.name]))
	return $Station/Hub.to_global(WAY_HEIGHT)


func _middle(passage: Node3D) -> Vector3:
	return passage.get_node("Markers/Passage_Center").global_position + WAY_HEIGHT


# =============================================================== терминал
func _activate(point: Node3D) -> void:
	var task := task_at(point)
	# Сначала Марина подплывает и берётся за край, потом появляется головоломка.
	_set_control(false)
	_body.approach(point.get_node("Grip"))
	var tween := create_tween()
	tween.tween_interval(_body.reach_duration * 0.7)
	tween.tween_callback(audio.grip)
	tween.tween_interval(_body.reach_duration * 0.3)
	tween.tween_callback(_open_puzzle.bind(task))


func _open_puzzle(task: StringName) -> void:
	if not host.open(task, window.screen):
		_leave_terminal()
		hud.notice(Lines.BROKEN, 5.0)
		return
	audio.open_window()
	if task == Progress.FINAL:
		audio.hush()
	# Пока окно едет, Esc не работает.
	host.set_process_unhandled_key_input(false)
	await window.open(host.current)
	host.set_process_unhandled_key_input(true)


## Управление вернётся, когда окно уедет и мир соберётся обратно.
func _leave_terminal() -> void:
	await _close_window()
	_body.release()
	_set_control(true)


func _close_window() -> void:
	if window.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		audio.close_window()
		await window.close()


# ============================================================= головоломки
func _prefetch_final() -> void:
	var path: String = host.scene_paths.get(Progress.FINAL, "")
	if not path.is_empty():
		_final_puzzle = await Handoff.load_groups(get_tree(), path)


func _prepare_outro() -> void:
	if not handoff and get_tree().current_scene == self:
		handoff = Handoff.new()
		add_child(handoff)
		handoff.prepare(OUTRO)


func _on_puzzle_opened(task: StringName, puzzle: Control) -> void:
	if task == Progress.FINAL:
		_prepare_outro()
	_set_control(false)
	if puzzle.has_signal("stage_completed"):
		puzzle.connect("stage_completed", _on_final_stage)
	if puzzle.has_signal("signing_off"):
		puzzle.connect("signing_off", window.fill_screen)


func _on_puzzle_closed(task: StringName, completed: bool) -> void:
	if task == Progress.FINAL and completed:
		progress.complete(task)
		_run_finale()
		return
	await _leave_terminal()
	if not completed:
		return
	progress.complete(task)      # авария и починка запускаются отсюда же
	if task != Progress.ELECTRICITY:
		hud.notice(Lines.SAVED[task])
		audio.notice()
	if task == Progress.SIGNAL:
		audio.tuned()
		_story.say(Lines.LINKED)
	elif task in Progress.SCIENCE and progress.science_done():
		_story.say(Lines.LAST[task])


# ================================================================= прогресс
func _refresh() -> void:
	if progress.emergency and not _blackout:
		return   # ждём, пока погаснет свет
	for point in _points:
		point.get_node("Beacon").visible = progress.state_of(task_at(point)) == Progress.State.AVAILABLE
	hud.set_station(progress.is_done(Progress.SIGNAL) and not _blackout, not _blackout)

	_story.goal = _goal()
	hud.set_objective(Lines.GOAL_EMERGENCY if _blackout else Lines.GOAL, Lines.TASKS.get(_story.goal, ""))


## Текущая цель: задание, &"program" (открыты обе лаборатории) или пусто.
func _goal() -> StringName:
	if progress.is_done(Progress.FINAL):
		return &""
	if not progress.is_done(Progress.SIGNAL):
		return Progress.SIGNAL
	if _blackout:
		return Progress.ELECTRICITY
	var left := _science_left()
	if left.is_empty():
		return Progress.FINAL
	return left[0] if left.size() == 1 else &"program"


func _science_left() -> Array:
	return Progress.SCIENCE.filter(func(task: StringName) -> bool: return not progress.is_done(task))


## Первый раз в отсеке Марина говорит, что здесь делать или почему пока рано.
func _on_module_entered(module: Node3D) -> void:
	if module.display_name == "" or _finished:
		return
	for point in _points:
		if point.owner == module:
			var task := task_at(point)
			match progress.state_of(task):
				Progress.State.AVAILABLE:
					_story.say_once(Lines.ARRIVED[task])
				Progress.State.LOCKED:
					_story.say_once(_lock_talk(task))


# =================================================================== авария
func set_emergency_lighting(on: bool) -> void:
	for module in _modules:
		module.emergency = on
	_environment.ambient_light_energy = _ambient * (EMERGENCY_AMBIENT if on else 1.0)


## Земля хвалит за первый опыт и обрывается на полуслове — вместе с питанием.
func _run_power_failure() -> void:
	_story.say(Lines.FIRST[Progress.BIOLOGY if progress.is_done(Progress.BIOLOGY) else Progress.MICROBIOLOGY])
	await hud.dialogue.finished
	_blackout = true
	audio.earth_lost()
	audio.power_off()
	var tween := _new_power_tween()
	tween.tween_callback(camera.shake.bind(0.7))
	_flicker(tween, true)
	tween.tween_callback(_refresh)
	tween.tween_interval(1.4)
	tween.tween_callback(_story.say.bind(Lines.BLACKOUT))


func _run_power_restore() -> void:
	_blackout = false
	audio.power_on()
	var tween := _new_power_tween()
	_flicker(tween, false)
	tween.tween_callback(hud.notice.bind(Lines.SAVED[Progress.ELECTRICITY]))
	tween.tween_callback(audio.notice)
	tween.tween_callback(_story.say.bind(Lines.POWERED[_science_left()[0]]))


func _new_power_tween() -> Tween:
	if _power_tween:
		_power_tween.kill()
	_power_tween = create_tween()
	return _power_tween


func _flicker(tween: Tween, emergency: bool) -> void:
	var on := emergency
	for pause: float in FLICKER:
		tween.tween_callback(set_emergency_lighting.bind(on))
		tween.tween_callback(audio.flicker)
		tween.tween_interval(pause)
		on = not on
	tween.tween_callback(set_emergency_lighting.bind(emergency))


# ==================================================================== финал
## Помехи, разрыв симуляции и обратный переход рисует сама сцена сеанса (standalone/earth_contact.tscn).
## Уровень только убирает рамку на словах «Конец связи», до финальных помех.
func _retire_station() -> void:
	player.set_physics_process(false)   # тело ещё держится за ручку терминала
	for module in _modules:
		await get_tree().process_frame
		module.queue_free()
	_modules.clear()


func _on_final_stage(stage: int) -> void:
	if stage == FINAL_CUT:
		# Сеанс уже сыгран: отсюда Esc — обычная пауза, а не выход к терминалу.
		host.set_process_unhandled_key_input(false)
		window.fill_screen()


func _run_finale() -> void:
	if _finished:
		return
	_finished = true
	_prepare_outro()
	_set_control(false)
	window.hide()
	hud.fade_to(1.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	chapter_finished.emit()
	if handoff and is_inside_tree():
		await _retire_station()
		handoff.advance(OUTRO, false)
