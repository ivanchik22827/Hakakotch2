extends SceneTree
## Технический прогон главы Марины без игрока.
##
##   GODOT --headless --fixed-fps 60 --path . --script res://chapters/marina/tools/smoke_test.gd
##
## Плавает по станции настоящим контроллером (клавиша W), открывает терминалы
## клавишей E, нажимает тестовые кнопки мышью. Проверяет проходимость, камеру,
## обе последовательности заданий, аварию и финал. Удобство игры не оценивает.

const DIR := "res://chapters/marina/"
const PUZZLES := {
	&"signal": "framed/signal_framed.tscn",
	&"biology": "framed/biology_framed.tscn",
	&"microbiology": "framed/separator_framed.tscn",
	&"electricity": "framed/electricity_framed.tscn",
	&"final": "standalone/earth_contact.tscn",
}
## Терминал: [переход, грань узла, точка взаимодействия]. Грани — как в build_station.gd.
const ROUTES := {
	&"signal": ["PassageBridge", 0, "comms"],
	&"final": ["PassageBridge", 0, "comms"],
	&"biology": ["PassageBio", 3, "biology"],
	&"electricity": ["PassageTech", 5, "electricity"],
	&"microbiology": ["PassageMicro", 8, "microbiology"],
}
const BUTTONS := {"CompleteButton": "complete", "ExitButton": "exit"}
const CELL := 0.25
const HOVER := 0.35     ## высота ступней над полом на маршрутах

var level: Node3D
var fails := 0
var checks := 0
var finished_count := 0
var camera_inside := 0
var camera_samples := 0
var where := -1        ## грань узла, за которой сейчас игрок


func _initialize() -> void:
	_run()


func _run() -> void:
	_check_scripts()
	_check_puzzles()
	_check_progress()
	await _start_level()
	await _check_space()
	await _check_flight()
	await _start_level()
	print("— Прохождение: сначала биология")
	await _playthrough(&"biology", &"microbiology", true)
	await _start_level()
	print("— Прохождение: сначала микробиология")
	await _playthrough(&"microbiology", &"biology", false)
	print("ИТОГ: проверок %d, ошибок %d" % [checks, fails])
	quit(1 if fails > 0 else 0)


func ok(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		fails += 1
	print("  %s  %s" % ["OK  " if condition else "FAIL", what])


func seconds(amount: float) -> void:
	for i in roundi(amount * 60.0):
		await physics_frame


# ================================================================ по частям
func _check_scripts(dir := "res://chapters/marina") -> void:
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in ["gd", "gdshader", "tres", "tscn"] and file != "smoke_test.gd":
			var path := dir.path_join(file)
			var resource := load(path)
			if resource == null or (resource is GDScript and not resource.can_instantiate()):
				ok(false, "не загружается " + path)
	for sub in DirAccess.get_directories_at(dir):
		_check_scripts(dir.path_join(sub))


func _check_puzzles() -> void:
	print("— Сцены головоломок по отдельности")
	for id: StringName in PUZZLES:
		var puzzle: Control = load(DIR + PUZZLES[id]).instantiate()
		root.add_child(puzzle)
		var log: Array = []
		puzzle.completed.connect(func(from: StringName) -> void: log.append(["completed", from]))
		puzzle.exited.connect(func(from: StringName) -> void: log.append(["exited", from]))
		puzzle.exit()
		puzzle.complete()
		ok(log == [["exited", id]], "%s: запускается сама, сигнал один и с верным id" % id)
		puzzle.free()


func _check_progress() -> void:
	print("— Прогресс без 3D-сцены")
	var script: GDScript = load(DIR + "scripts/station_progress.gd")
	for order: Array in [[&"biology", &"microbiology"], [&"microbiology", &"biology"]]:
		var p: Node = script.new()
		var alarms: Array = []
		p.emergency_started.connect(func() -> void: alarms.append(1))
		var locked: bool = not p.complete(order[0]) and not p.complete(&"electricity") and not p.complete(&"final")
		p.complete(&"signal")
		p.complete(order[0])
		var blocked: bool = p.emergency and not p.complete(order[1]) and not p.complete(&"final")
		p.complete(&"electricity")
		p.complete(order[1])
		ok(locked and blocked and not p.emergency and alarms.size() == 1 and p.complete(&"final") and not p.complete(&"final"),
				"порядок «%s → %s»: замки, одна авария, финал один раз" % order)
		p.free()


func _start_level() -> void:
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
	level = load(DIR + "marina.tscn").instantiate()
	finished_count = 0
	where = 0
	level.chapter_finished.connect(func() -> void: finished_count += 1)
	root.add_child(level)
	current_scene = level
	await seconds(0.5)


# =================================================== проходимость и границы
## Заливка пола от точки появления капсулой игрока: все терминалы должны быть
## достижимы, а наружу и в пустоту не должно быть ни одного выхода.
func _check_space() -> void:
	print("— Пространство")
	var space := level.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 3
	var start: Vector3 = level.player.global_position
	start.y = 0.0   # пол рубки, игрок появляется над ним
	var seen := {Vector2i.ZERO: start.y}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var holes := 0
	var outside := 0
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if seen.has(next):
				continue
			var at := Vector3(start.x + next.x * CELL, seen[cell], start.z + next.y * CELL)
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.7, 3)
			var hit := space.intersect_ray(ray)
			query.transform.origin = (hit.position if hit else at) + Vector3.UP * 0.87
			if not space.intersect_shape(query, 1).is_empty():
				continue
			if hit.is_empty():
				holes += 1
				continue
			if Vector2(at.x, at.z).length() > 24.0:
				outside += 1
				continue
			seen[next] = hit.position.y
			queue.append(next)
	ok(holes == 0 and outside == 0, "оболочка замкнута, дыр в полу нет (пройдено %d м²)" % roundi(seen.size() * CELL * CELL))
	for module in level.get_node("Station").get_children():
		for point in module.get_node("Interaction").get_children():
			var near := Vector2i(roundi((point.global_position.x - start.x) / CELL), roundi((point.global_position.z - start.z) / CELL))
			ok(seen.has(near) and absf(seen[near] - point.global_position.y) < 0.1, "терминал «%s» достижим" % point.id)
		var center: Vector3 = module.get_node("Triggers/Zone").global_position
		var reached := false
		for cell: Vector2i in seen:
			if Vector2(start.x + cell.x * CELL - center.x, start.z + cell.y * CELL - center.z).length() < 1.6:
				reached = true
				break
		ok(reached, "модуль %s доступен" % module.name)
	_check_volume(space, start)
	await _check_camera(seen, start)


## То же в объёме: компактное тело заливает станцию по всем высотам. Прямой между
## соседними ячейками не должно быть выхода наружу через потолок, окно или купол.
func _check_volume(space: PhysicsDirectSpaceState3D, start: Vector3) -> void:
	const STEP := 0.3
	var ball := SphereShape3D.new()
	ball.radius = 0.26
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 3
	var origin := start + Vector3.UP * 0.9
	var seen := {Vector3i.ZERO: true}
	var queue: Array[Vector3i] = [Vector3i.ZERO]
	var outside := 0
	var top := -INF
	while not queue.is_empty() and outside == 0:
		var cell: Vector3i = queue.pop_back()
		for step: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			var next := cell + step
			if seen.has(next):
				continue
			var from := origin + Vector3(cell) * STEP
			var at := origin + Vector3(next) * STEP
			query.transform.origin = at
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 3)).is_empty() or not space.intersect_shape(query, 1).is_empty():
				continue
			if Vector2(at.x, at.z).length() > 24.0 or at.y > 7.0 or at.y < -2.0:
				outside += 1
				break
			top = maxf(top, at.y)
			seen[next] = true
			queue.append(next)
	ok(outside == 0 and top > 4.5, "полёт не выводит за оболочку (%d м³, до высоты %.1f м)" % [roundi(seen.size() * pow(STEP, 3)), top])


## Невесомость: висит, держит инерцию, плывёт вверх и вниз, стены останавливают.
func _check_flight() -> void:
	print("— Невесомость")
	var player: CharacterBody3D = level.player
	var at := Vector3(0, 0.6, 2.2)   # центральный модуль, в стороне от стола
	player.place(at, 0.0)
	await seconds(2.0)
	ok(player.global_position.distance_to(at) < 0.01, "без ввода висит на месте и не падает")
	await key(KEY_SPACE, true)
	await seconds(0.6)
	await key(KEY_SPACE, false)
	var released := player.global_position.y
	await seconds(0.5)
	ok(released > at.y + 0.3 and player.global_position.y > released + 0.3, "Пробел поднимает, дальше летит по инерции")
	await key(KEY_SPACE, true)
	await seconds(4.0)
	await key(KEY_SPACE, false)
	ok(player.global_position.y + 0.84 < 5.8, "купол останавливает (ступни на %.2f м)" % player.global_position.y)
	await key(KEY_CTRL, true)
	await seconds(4.0)
	await key(KEY_CTRL, false)
	ok(absf(player.global_position.y) < 0.1, "Ctrl опускает до пола, не глубже (%.2f м)" % player.global_position.y)
	player.place(at, 0.0)
	level.camera.yaw = 0.0
	level.camera.pitch = _view_pitch(deg_to_rad(45.0))
	await key(KEY_W, true)
	await seconds(0.8)
	ok(player.global_position.y > at.y + 0.3 and player.lean_amount() > 0.1, "W ведёт по взгляду вверх, тело наклоняется")
	await key(KEY_W, false)


## Камера в случайных местах и под случайными углами, в том числе спиной к стене.
func _check_camera(floor_cells: Dictionary, start: Vector3) -> void:
	const SAMPLES := 3000
	# Под скосами потолка тело может не поместиться: такие места игроку недоступны.
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = level.player.get_node("Collision").shape
	fit.collision_mask = 3
	fit.margin = -0.02
	var tested := 0
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var cells := floor_cells.keys()
	var spawn: Vector3 = level.player.global_position
	var view: float = level.camera.pitch
	level.player.control_enabled = false
	camera_inside = 0
	for i in SAMPLES:
		var cell: Vector2i = cells[random.randi() % cells.size()]
		var spot := Vector3(start.x + cell.x * CELL, floor_cells[cell], start.z + cell.y * CELL)
		# Половина ракурсов — под самым потолком этого места.
		if i % 2:
			var up := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.84, spot + Vector3.UP * 8.0, 1)
			var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(up)
			if not hit.is_empty():
				spot.y = maxf(spot.y, hit.position.y - 1.7)
		fit.transform.origin = spot + Vector3.UP * 0.84
		if not level.get_world_3d().direct_space_state.intersect_shape(fit, 1).is_empty():
			continue
		tested += 1
		level.player.place(spot, random.randf() * TAU)
		level.camera.pitch = random.randf_range(level.camera.MIN_PITCH, level.camera.MAX_PITCH)
		level.camera.snap()
		_sample_camera()
	ok(camera_inside == 0 and tested > SAMPLES / 2, "камера не проходит сквозь стены (%d случайных ракурсов, в стене %d)" % [tested, camera_inside])
	camera_inside = 0
	camera_samples = 0
	level.player.place(spawn, 0.0)
	level.camera.pitch = view
	level.camera.snap()
	level.player.control_enabled = true
	await seconds(0.2)


# =============================================================== управление
func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame


func tap(code: Key) -> void:
	await key(code, true)
	await key(code, false)


## Пока идёт разговор, E листает реплики, а не открывает терминал.
func _hush() -> void:
	level.hud.dialogue.stop()


## Нажать E и дождаться, пока Марина возьмётся за терминал и головоломка откроется.
func use_terminal() -> void:
	_hush()
	await tap(KEY_E)
	if not level.player.control_enabled:
		await seconds(level.player.body.reach_duration + 0.2)
	if level.window.active and level.window.phase < 1.0:
		await seconds(level.window.duration + 0.1)


## Дождаться, пока окно уедет.
func leave_window() -> void:
	if level.window.active and not level.host.is_open():
		await seconds(level.window.duration + 0.6)


## Центр кнопки на экране: головоломка может стоять в окне со своим SubViewport.
func _on_screen(button: Control) -> Vector2:
	var at := button.get_global_rect().get_center()
	var view := button.get_viewport()
	if view != root:
		at = view.get_parent().get_global_transform() * (view.get_final_transform() * at)
	return at


## Нажать тестовую кнопку. Если в готовой головоломке её уже убрали,
## вызывается метод контракта, который стоял за кнопкой.
func click(button_name: String) -> void:
	var button := level.host.current.find_child(button_name, true, false) as Button
	if button == null or not button.is_visible_in_tree():
		level.host.current.call(BUTTONS[button_name])
		await process_frame
		await leave_window()
		return
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = _on_screen(button)
		event.global_position = event.position
		root.push_input(event, true)
		await process_frame
	await process_frame
	await leave_window()


## Наклон камеры, при котором W поведёт под этим углом к горизонту.
func _view_pitch(angle: float) -> float:
	var player: CharacterBody3D = level.player
	if absf(angle) < 0.01:
		return player.level_pitch
	return player.level_pitch + signf(angle) * (player.level_zone + absf(angle) / player.pitch_gain)


## Доплыть до точки на полу: камера смотрит на цель, зажата W.
func walk_to(target: Vector3, stop := 0.25) -> bool:
	var player: CharacterBody3D = level.player
	var limit: float = player.global_position.distance_to(target) / player.speed * 2.5 + 2.0
	await key(KEY_W, true)
	var time := 0.0
	var arrived := false
	while time < limit and not arrived:
		var to := target - player.global_position
		level.camera.yaw = atan2(-to.x, -to.z)
		level.camera.pitch = _view_pitch(clampf(atan2(to.y + HOVER, Vector2(to.x, to.z).length()), -1.0, 1.0))
		await physics_frame
		time += 1.0 / 60.0
		_sample_camera()
		arrived = Vector2(to.x, to.z).length() < stop
	await key(KEY_W, false)
	return arrived


func _sample_camera() -> void:
	camera_samples += 1
	var query := PhysicsPointQueryParameters3D.new()
	query.position = level.camera.global_position
	query.collision_mask = 1
	if not level.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty():
		camera_inside += 1


func _facet_point(facet: float) -> Vector3:
	var angle := TAU * facet / 12.0
	return Vector3(sin(angle), 0, -cos(angle)) * 2.5


## Маршрут к терминалу: назад в узел, вокруг стола, через нужный переход.
func go(task: StringName) -> void:
	var route: Array = ROUTES[task]
	var began := Engine.get_physics_frames()
	var reached := true
	if where != route[1]:
		for link: StringName in ROUTES:
			if ROUTES[link][1] == where and link != &"final":
				reached = await walk_to(_passage(ROUTES[link][0])) and reached
		var turn := wrapi(route[1] - where, -5, 7)
		for i in absi(turn) + 1:
			reached = await walk_to(_facet_point(where + i * signi(turn)), 0.35) and reached
		reached = await walk_to(_passage(route[0])) and reached
		where = route[1]
	reached = await walk_to(_point(route[2]).global_position) and reached
	ok(reached, "доплыли до «%s» за %.1f с" % [task, (Engine.get_physics_frames() - began) / 60.0])


func _passage(nm: String) -> Vector3:
	return level.get_node("Station/%s/Markers/Passage_Center" % nm).global_position


func _point(id: String) -> Node3D:
	return level.find_child("I_" + id, true, false)


# ============================================================== прохождение
func _playthrough(first: StringName, second: StringName, thorough: bool) -> void:
	var host: CanvasLayer = level.host
	if thorough:
		await go(first)
		await use_terminal()
		ok(not host.is_open(), "без связи лаборатория закрыта: «%s»" % level.hud.prompt_text())

	await go(&"signal")
	if thorough:
		await _check_interface()
	await _solve(&"signal")
	ok(level.progress.is_done(&"signal"), "связь установлена")

	await go(first)
	await _solve(first)
	ok(_lighting(false) and level.hud.dialogue.active, "Земля отвечает на первый опыт, свет ещё горит")
	await _talk_ends()
	await seconds(1.0)
	ok(_lighting(true), "Земля обрывается на полуслове — авария во всех модулях")
	await use_terminal()
	await go(second)
	await use_terminal()
	ok(not host.is_open(), "вторая лаборатория обесточена: «%s»" % level.hud.prompt_text())

	await go(&"electricity")
	await _solve(&"electricity")
	await seconds(1.2)
	ok(_lighting(false), "питание восстановлено")
	await use_terminal()
	ok(not host.is_open(), "электрощит второй раз не открывается")

	if thorough:
		await go(&"signal")
		await use_terminal()
		ok(not host.is_open(), "финал закрыт до конца программы: «%s»" % level.hud.prompt_text())
	await go(second)
	await _solve(second)
	await seconds(3.2)
	ok(_lighting(false), "второй опыт аварию не повторяет")

	await go(&"final")
	await _finale(thorough)
	ok(camera_inside == 0, "камера ни разу не оказалась в стене (%d замеров)" % camera_samples)


## Разговор сам доходит до конца, клавиши не нужны.
func _talk_ends() -> void:
	var left := 60.0
	while level.hud.dialogue.active and left > 0.0:
		await seconds(0.1)
		left -= 0.1
	ok(left > 0.0, "разговор закончился сам")


func _solve(task: StringName) -> void:
	await use_terminal()
	ok(level.host.is_open() and level.host.current.puzzle_id == task, "E открывает «%s»" % task)
	if level.host.is_open():
		await _skip()
	ok(not level.host.is_open() and level.progress.is_done(task), "Tab+Shift засчитывает «%s», окно закрыто" % task)


## Клавиши отладки: решает головоломку тем же путём, что и разработчик (scripts/puzzle_skip.gd).
func _skip(first := KEY_SHIFT, second := KEY_TAB) -> void:
	await key(first, true)
	await key(second, true)
	await key(second, false)
	await key(first, false)
	var left := 120.0
	while is_instance_valid(level) and level.host.is_open() and left > 0.0:
		await seconds(0.25)
		left -= 0.25
	if is_instance_valid(level):
		await leave_window()


## Открытие и закрытие: ввод, положение игрока, выход без результата.
func _check_interface() -> void:
	var host: CanvasLayer = level.host
	var player: CharacterBody3D = level.player
	await seconds(4.0)   # инерция после прилёта гаснет
	var before := player.global_transform
	var view: float = level.camera.yaw
	await use_terminal()
	ok(host.is_open() and not host.open(&"biology", level.window.screen) and level.window.screen.get_child_count() == 1, "вторая головоломка поверх первой не открывается")
	await key(KEY_W, true)
	await seconds(0.5)
	await key(KEY_W, false)
	ok(player.global_position.distance_to(before.origin) < 0.01, "пока открыта головоломка, персонаж стоит")
	await click("ExitButton")
	ok(not host.is_open() and not level.progress.is_done(&"signal"), "выход кнопкой не засчитывает задание")
	await seconds(0.4)
	_hush()
	await tap(KEY_E)
	await seconds(player.body.reach_duration + 0.5)
	await tap(KEY_ESCAPE)
	ok(host.is_open() and level.window.phase < 1.0, "пока окно выезжает, Esc не срабатывает")
	await seconds(level.window.duration)
	ok(level.window.phase == 1.0 and root.disable_3d, "окно на месте, станция за ним не рисуется")
	await tap(KEY_ESCAPE)
	ok(not player.control_enabled, "пока окно уезжает, управления нет")
	await leave_window()
	ok(not host.is_open() and not level.progress.is_done(&"signal"), "выход по Esc не засчитывает задание")
	ok(not level.window.visible and level.window.phase == 0.0 and not root.disable_3d and level.window.screen.get_child_count() == 0, "окно убрано, станция снова рисуется")
	ok(player.global_position.distance_to(before.origin) < 0.01 and is_equal_approx(view, level.camera.yaw), "положение игрока и камера сохранены")
	ok(player.control_enabled and level.camera.input_enabled, "управление вернулось")
	var path: String = host.scene_paths[&"signal"]
	host.scene_paths[&"signal"] = "res://нет_такой_сцены.tscn"
	print("  (следующая ошибка в журнале — ожидаемая)")
	await seconds(0.4)
	await use_terminal()
	await leave_window()
	ok(not host.is_open() and player.control_enabled, "сломанная головоломка не ломает уровень")
	host.scene_paths[&"signal"] = path
	await seconds(0.4)


func _lighting(emergency: bool) -> bool:
	for module in level.get_node("Station").get_children():
		if module.emergency != emergency or module.get_node("Lighting/Emergency").visible != emergency \
				or module.get_node("Lighting/Normal").visible == emergency:
			return false
	for node: Node3D in get_nodes_in_group(&"marina_main_power"):
		if node.visible == emergency:
			return false
	return true


func _finale(by_stages: bool) -> void:
	await use_terminal()
	ok(level.host.is_open() and level.host.current.puzzle_id == &"final", "открылся финальный сеанс")
	if by_stages:
		ok(level.host.current.scene_file_path.ends_with("standalone/earth_contact.tscn"), "играет сеанс с Землёй из standalone")
		level.host.current.signing_off.emit()
		await seconds(0.8)
		var shown: Rect2 = level.window.get_node("Frame").get_global_rect()
		ok(level.window.active and shown.encloses(level.window.get_viewport().get_visible_rect()), "на «Конец связи» сеанс занимает весь экран")
		level.host.current.stage_completed.emit(3)
		await click("ExitButton")
		ok(not level.progress.is_done(&"final"), "выход из сеанса не засчитывает финал")
		await seconds(0.4)
		await use_terminal()
		await _skip(KEY_TAB, KEY_SHIFT)
	else:
		await click("CompleteButton")
	# Фоновая загрузка эпилога идёт в реальном времени даже при --fixed-fps.
	var deadline := Time.get_ticks_msec() + 20000
	while (is_instance_valid(level) or not current_scene) and Time.get_ticks_msec() < deadline:
		await process_frame
	ok(finished_count == 1, "chapter_finished испущен один раз")
	ok(not is_instance_valid(level) and current_scene != null and current_scene.scene_file_path == "res://chapters/outro/outro.tscn",
			"станция выгружена, управление перешло в эпилог")
