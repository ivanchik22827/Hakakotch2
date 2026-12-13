extends SceneTree
## Технический прогон главы Веры без игрока (headless, ускоренно).
## Godot --headless --fixed-fps 60 --path . --script res://chapters/vera/tools/smoke_test.gd
## Проходит маршрут телепортами и симулированным вводом, проверяет приёмку.
## Это НЕ плейтест: баланс и читаемость он не оценивает.

const SCENE := "res://chapters/vera/vera.tscn"

var L: Node3D
var fails := 0
var checks := 0
var finished_signals := 0
var full_ascii_t := -1.0
var t := 0.0


func _initialize() -> void:
	_run()


var advance_story := true


func _process(delta: float) -> bool:
	t += delta
	if advance_story and is_instance_valid(L) and L.is_inside_tree() and L.hud.waiting_next and Engine.get_process_frames() % 45 == 0:
		L.hud.advance_line()
	if L and is_instance_valid(L) and L.is_inside_tree() and full_ascii_t < 0.0:
		if L.stage and L.stage.post.rupture_break > 0.9:
			full_ascii_t = L.play_time
	return false


func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  OK   ", what)
	else:
		fails += 1
		print("  FAIL ", what)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func secs(s: float) -> void:
	var end := t + s
	while t < end:
		await process_frame


func until(cond: Callable, timeout: float, what: String) -> bool:
	var end := t + timeout
	while t < end:
		if cond.call():
			return true
		await process_frame
	print("  ...таймаут: ", what)
	return false


func tp(pos: Vector3) -> void:
	L.debug_teleport(pos)
	await physics_frame
	await physics_frame


func key(k: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)
	await process_frame


func mouse_button(button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	await frames(2)


func tap(k: Key) -> void:
	await key(k, true)
	await key(k, false)


func mouse_x(dx: float) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(dx, 0)
	e.screen_relative = Vector2(dx, 0)
	Input.parse_input_event(e)
	await process_frame


## Мотать головой, пока шаг «нет» не закончится.
func do_shake() -> void:
	var ir: Node = L.interrogation
	var dir := 1.0
	var guard := 0
	while ir.shake_active and guard < 200:
		guard += 1
		await mouse_x(dir * ir.shake_px * 1.0)
		await mouse_x(dir * ir.shake_px * 1.0)
		dir = -dir
	await process_frame


## Пройти всю цепочку текущего вопроса.
func pass_chain(ir: Node, n0: int) -> void:
	var guard := t + 40.0
	while ir.qte_log.size() == n0 and t < guard:
		if ir.shake_active:
			await do_shake()
		elif ir.qte_active:
			var mid: float = (ir.qte_win.x + ir.qte_win.y) * 0.5
			await until(func() -> bool: return ir.qte_p >= mid or not ir.qte_active, 5.0, "окно")
			await tap(KEY_SPACE)
			await tap(KEY_SPACE)
			await until(func() -> bool: return not ir.qte_active, 3.0, "конец шага")
		else:
			await process_frame


func alive(group: String) -> int:
	var n := 0
	if L._encounters.has(group):
		for e in L._encounters[group]["enemies"]:
			if is_instance_valid(e) and not e.is_dead():
				n += 1
	return n


func marker(path: String) -> Vector3:
	return (L.get_node(path) as Node3D).global_position


func _run() -> void:
	print("=== VERA smoke test ===")
	var ps: PackedScene = load(SCENE)
	L = ps.instantiate()
	L.skip_title = true
	L.defense_duration = 30.0
	L.chapter_finished.connect(func() -> void: finished_signals += 1)
	root.add_child(L)
	await secs(3.0)

	print("[1] Старт и первый бой")
	ok(not L.car.get_node("Headlight0").visible and not L.car.get_node("Headlight1").visible and not L.car.has_node("Exhaust"), "Car off at dusk")
	ok(L.section == "start", "раздел start, objective задан")
	var ammo_before: int = L.player.mag
	await mouse_button(MOUSE_BUTTON_LEFT, true)
	await mouse_button(MOUSE_BUTTON_LEFT, false)
	L.player.try_fire()
	ok(L.player.mag == ammo_before and L.player._fire_cd == 0.0, "No shot without aim")
	for i in 2:
		await key(KEY_CTRL, true)
		await secs(0.08)
		await key(KEY_CTRL, false)
		await secs(0.065)
	await secs(1.3)
	var stable := true
	for i in 75:
		await physics_frame
		if L.player.crouching or L.player.visual._mode != "explore" or L.player.visual.tree.get("parameters/locomotion_mode/current_state") != "exp_mode":
			stable = false
	ok(stable, "Double Ctrl settles and stays standing")
	await key(KEY_CTRL, true)
	await key(KEY_W, true)
	await secs(0.3)
	ok(L.player.crouching and L.player._cap.height < 1.5, "Ctrl — присед (капсула %.2f)" % L.player._cap.height)
	ok(L.player.velocity.slide(Vector3.UP).length() < 0.01, "Ctrl + W")
	await key(KEY_CTRL, false)
	await secs(0.3)
	ok(not L.player.crouching and L.player.velocity.length() > 1.0, "Release Ctrl while holding W")
	await key(KEY_SPACE, true)
	await secs(0.1)
	ok(L.player.crouching and L.player.velocity.slide(Vector3.UP).length() < 0.01, "Space + W")
	await key(KEY_W, false)
	await key(KEY_SPACE, false)
	await secs(0.2)
	await tp(Vector3(26, 0, 0))
	await until(func() -> bool: return L.section == "e1", 3.0, "e1")
	await secs(0.5)
	ok(alive("E1") == 2, "E1: 2 противника")
	var street := []
	for enc in L.get_node("Encounters").get_children():
		for s in enc.get_children():
			if absf((s as Node3D).global_position.z) < 11.0:
				street.append("%s/%s" % [enc.name, s.name])
	ok(street.is_empty(), "все точки появления немцев — в переулках %s" % [street])
	print("[2] Смерть и откат в бою E1")
	L.player.take_damage(999.0)
	await secs(3.5)
	ok(L.deaths == 1, "смерть засчитана")
	ok(L.player.global_position.distance_to(marker("Checkpoints/CP_E1")) < 1.0, "игрок на чекпоинте CP_E1")
	ok(L.player.health == L.player.max_health and not L.player.dead, "здоровье восстановлено")
	ok(alive("E1") == 2, "E1 вернулся в исходное состояние")
	print("[2b] Хитбоксы, урон по Вере, кровь")
	var es: Array = L._encounters["E1"]["enemies"]
	var e0: Node = es[0]
	var e1: Node = es[1]
	await secs(0.2)
	# Настоящие лучи: в сферу головы и в капсулу туловища.
	var hc: Vector3 = (e1.get_node("HeadCol") as Node3D).global_position
	var side: Vector3 = (e1 as Node3D).global_basis.x * 3.0
	var dss := (e1 as Node3D).get_world_3d().direct_space_state
	var qh := PhysicsRayQueryParameters3D.create(hc + side, hc - side, 4)
	var hh := dss.intersect_ray(qh)
	ok(not hh.is_empty() and hh["collider"] == e1 and e1.is_head_hit(hh), "луч в голову → хитбокс головы")
	var bp: Vector3 = (e1 as Node3D).global_position + Vector3(0, 0.9, 0)
	var hb := dss.intersect_ray(PhysicsRayQueryParameters3D.create(bp + side, bp - side, 4))
	ok(not hb.is_empty() and hb["collider"] == e1 and not e1.is_head_hit(hb), "луч в туловище → не голова")
	e0.take_shot(false)
	e0.take_shot(false)
	ok(not e0.is_dead(), "два попадания в тело — ещё жив")
	e0.take_shot(false)
	ok(e0.is_dead(), "третье попадание в тело — убит")
	e1.take_shot(true)
	ok(e1.is_dead(), "одно попадание в голову — убит")
	ok(L.blood_spawned >= 4, "кровь при попаданиях (%d)" % L.blood_spawned)
	var h0: float = L.player.health
	L.player.take_damage(10.0)
	ok(absf(h0 - L.player.health - 10.0 * L.player.damage_taken_mult) < 0.01, "урон по Вере усилен (%.0f)" % (h0 - L.player.health))
	ok(L.player._slow_t > 0.0, "ранение замедляет Веру")
	ok(L.hud.blood_count() > 0, "кровь на экране")
	advance_story = false
	L.hud.say("Вера", "Проверка панели.", 0.5)
	await secs(1.0)
	ok(L.hud.waiting_next, "Manual dialogue stays open")
	ok(L.hud._vig == 0.0 and L.hud._vignette.visible, "Wound remains after pulse")
	ok(L.hud.dialogue_visible(), "реплика — в диалоговой панели")
	ok(L.find_children("*", "AudioStreamPlayer", true, false).is_empty(), "Silent dialogue")
	await tap(KEY_E)
	await frames(2)
	ok(not L.hud.dialogue_visible(), "E advances dialogue")
	L.hud.say("Вера", "Проверка", 0.2)
	await secs(4.0)
	ok(not L.hud.dialogue_visible(), "Story dialogue expires without input")
	L.hud.say("Вера", "Проверка", 0.2, true)
	await secs(4.0)
	ok(not L.hud.dialogue_visible(), "Combat line expires")
	L.hud.say("Вера", "Проверка", 0.2, true)
	await secs(1.0)
	await tap(KEY_E)
	await frames(2)
	ok(not L.hud.dialogue_visible(), "E skips a combat line")
	advance_story = true
	ok(L.find_children("AsciiBarrier_*", "", true, false).size() >= 8, "невидимые стены одеты в ASCII-барьеры (%d)" % L.find_children("AsciiBarrier_*", "", true, false).size())
	L.debug_kill_all()
	await secs(0.3)
	ok(L._enc_cleared("E1"), "E1 зачищен")

	print("[3] Блокпост, оборона, поезд")
	var par: Node3D = L.partisan
	ok(par.global_position.distance_to(marker("Marks/PartisanHide")) < 1.0, "партизан с начала стоит за мешками")
	ok(par.visual.get_pose() == "crouch" and par.visual.grenade.visible, "партизан ждёт за мешками с гранатой в руке")
	await tp(Vector3(68, 0, 0))
	await until(func() -> bool: return L._def.get("active", false), 25.0, "оборона")
	ok(L.defense_runs == 1, "оборона запущена один раз")
	L.player.invulnerable = true      # стоит в открытую: иначе её иногда убивают раньше проверки
	await secs(9.0)
	ok(L._defense_alive() > 0, "волна противников появилась")
	ok(L.taunts > 0, "немцы кричат, выбегая (%d)" % L.taunts)
	var runner := false
	for e in L._def_enemies:
		if is_instance_valid(e) and not e.is_dead() and e.speed >= 5.0:
			runner = true
	ok(runner, "враги бегают (speed ≥ 5)")
	ok(par.visual.get_pose() in ["crouch", "throw"], "партизан в обороне пригнувшись")
	await until(func() -> bool: return L.grenades_thrown > 0, 25.0, "граната партизана")
	ok(L.grenades_thrown > 0, "партизан бросает гранаты (%d)" % L.grenades_thrown)
	L.player.invulnerable = false
	L.player.take_damage(999.0)
	await secs(2.6)
	ok(L._respawning and not L.player.dead, "идёт возврат к точке")
	L.player.take_damage(999.0)
	ok(not L.player.dead, "во время возврата Веру не убить повторно")
	await secs(0.9)
	ok(L._def["t"] < 3.0 and L.defense_runs == 1, "смерть в обороне: таймер сброшен, повторного запуска нет")
	var guard := 0
	while not L._def.get("done", false) and guard < 400:
		L.debug_kill_all()
		await secs(0.5)
		guard += 1
	ok(L._def.get("done", false), "оборона завершена после добивания")
	await until(func() -> bool: return L.section == "after_train", 30.0, "after_train")
	ok(L.train_departures == 1, "поезд уехал один раз")
	await tp(Vector3(68, 0, 0))
	await secs(1.0)
	ok(L.defense_runs == 1 and L.train_departures == 1, "повторный заход за блокпост ничего не запускает")
	await secs(3.0)
	var loco: Node3D = L.train.get_node("Loco")
	ok(loco.global_position.distance_to(Vector3(80, 0, 26.5)) > 1.0, "поезд едет по кривой пути")
	await until(func() -> bool: return not L.train.visible, 30.0, "поезд ушёл")
	ok(not L.train.visible, "поезд ушёл с путей за поворот")
	ok(par.visual.get_pose() == "farewell" and par.global_position.distance_to(marker("Marks/PartisanHide")) > 4.0, "партизан попрощался и убегает (%s)" % par.visual.clip())

	print("[4] Переход и сопровождение")
	await tp(Vector3(96, 0, 0))
	ok(await until(func() -> bool: return alive("E2") == L.get_node("Encounters/E2").get_child_count(), 3.0, "E2"), "E2 spawned")
	ok(L.player_covers.size() >= 3, "у Веры за ж/д есть свои укрытия (%d)" % L.player_covers.size())
	var r0: int = L.reinforcements
	var k2 := 0
	for e in L._encounters["E2"]["enemies"]:
		if k2 < 1 and is_instance_valid(e) and not e.is_dead():
			e.take_damage(999.0)
			k2 += 1
	await secs(0.4)
	ok(L.reinforcements == r0 + 1 and alive("E2") >= 2 and not L._enc_cleared("E2"), "остался один — подбежало подкрепление (%d живых)" % alive("E2"))
	L.debug_kill_all()
	await secs(0.3)
	await tp(marker("Marks/A1_Man") + Vector3(0, 0, 1.4))
	await until(func() -> bool: return L._interact_current == "escort", 3.0, "подсказка сопровождения")
	await tap(KEY_E)
	await until(func() -> bool: return L._esc_stage == "wait", 20.0, "сопровождение")
	ok(L._esc_stage == "wait" and alive("EA2") == 2, "встреча: засада EA2 из 2 противников, пара ждёт")
	await secs(4.0)
	ok(L.man.visual.get_pose() == "crouch" and L.woman.visual.get_pose() == "crouch", "гражданские прячутся в укрытии")
	ok(L.man.global_position.distance_to(L._esc_hide_pos[0]) < 0.6, "пара сидит за ближайшим укрытием")
	var mp: Vector3 = L.man.global_position
	await secs(1.5)
	ok(L.man.global_position.distance_to(mp) < 0.2 and L._esc_stage == "wait", "пока идёт бой — ждут на месте")
	# Смерть во время боя.
	L.player.take_damage(999.0)
	await secs(3.5)
	ok(L._esc_stage == "wait" and alive("EA2") == 2 and L.man.global_position.distance_to(L._esc_hide_pos[0]) < 0.5,
		"смерть в бою сопровождения: засада и пара восстановлены")
	# Остаётся один из EA2 — появляется вторая группа.
	var killed := 0
	for e in L._encounters["EA2"]["enemies"]:
		if killed < 2 and is_instance_valid(e) and not e.is_dead():
			e.take_damage(999.0)
			killed += 1
	await secs(0.5)
	ok(L._esc_ea3 and alive("EA3") >= 2 and L._esc_stage == "wait", "вторая группа (EA3), пара всё ещё ждёт")
	L.debug_kill_all()
	await until(func() -> bool: return L._esc_stage == "walk", 3.0, "после зачистки")
	ok(L._esc_stage == "walk", "все перебиты — пара готова идти")
	# Вера далеко — пара стоит и зовёт, рядом — идёт.
	await tp(L.man.global_position + Vector3(-16, 0, 4))
	await secs(1.0)
	var wp: Vector3 = L.man.global_position
	await secs(4.0)
	ok(L._esc_waiting and L.man.global_position.distance_to(wp) < 0.2 and L._esc_call_i > 0, "Вера отошла — пара стоит и зовёт её")
	var t_end := 90.0
	while L._esc_stage == "walk" and t_end > 0.0:
		await tp(L.man.global_position + Vector3(-1.5, 0, 2.5))
		await secs(0.5)
		t_end -= 0.5
	await until(func() -> bool: return L._esc_stage == "done", 15.0, "A4")
	ok(L._esc_stage == "done" and not L.man.visible, "Вера рядом — пара дошла до подвала у аптеки")

	print("[5] Связной и первая бомбёжка")
	await until(func() -> bool: return L.section == "e3", 5.0, "e3")
	await tp(Vector3(200, 0, 0))
	await until(func() -> bool: return alive("E3") == 2, 3.0, "E3")
	L.debug_kill_all()
	await secs(0.5)
	await tp(marker("Marks/Contact") + Vector3(-1.6, 0, 0))
	await until(func() -> bool: return L._interact_current == "contact", 3.0, "подсказка связного")
	await tap(KEY_E)
	await until(func() -> bool: return L.section == "bomb1", 20.0, "bomb1")
	ok(L.cutscene_cam.current, "постановочная камера на бомбёжке")
	await until(func() -> bool: return L.section == "return", 30.0, "return")
	ok(L.city_state == 2 and L.city_state_switches == 1, "второе состояние города включено один раз")
	ok(L.cam_rig.camera.current and L.player.control, "управление вернулось игроку")
	ok(not L.get_node("World/Buildings/Target1").visible, "здание 1 обрушено, завал на месте")
	L._set_city_state(2)
	ok(L.city_state_switches == 1, "повторный вызов не переключает состояние")

	print("[6] Стелс: обнаружение и восстановление")
	await tp(Vector3(222, 0, -24))
	await until(func() -> bool: return L.section == "patrol1", 3.0, "patrol1")
	var p1: Node3D = L._patrols[0]
	# Короткое попадание в луч — шкала растёт и спадает, тревоги нет.
	var a0: int = L.alarms
	await tp(p1.global_position + (-p1.global_basis.z) * 5.0)
	await secs(0.25)
	var s1: float = p1.suspicion
	await tp(Vector3(222, 0, -12))
	await secs(3.0)
	ok(s1 > 0.0 and p1.suspicion < s1 and L.alarms == a0, "P1: короткий заход в луч — подозрение спало без тревоги (%.2f)" % s1)
	# Долго в луче — тревога и откат.
	p1 = L._patrols[0]
	await tp(p1.global_position + (-p1.global_basis.z) * 6.0)
	await until(func() -> bool: return L.alarms > a0, 6.0, "тревога P1")
	ok(L.alarms == a0 + 1, "P1: обнаружение → тревога")
	await secs(3.0)
	ok(L.player.global_position.distance_to(marker("Checkpoints/CP_Patrol1")) < 1.0, "P1: откат к чекпоинту")
	# Переулок.
	await tp(Vector3(160, 0, -24))
	await until(func() -> bool: return L.section == "lane", 3.0, "lane")
	var p2: Node3D = L._patrols[1]
	await secs(1.0)
	a0 = L.alarms
	var p2f: Vector3 = p2.global_position + (-p2.global_basis.z) * 5.0
	p2f.z = clampf(p2f.z, -25.2, -22.8)
	await tp(p2f)
	await until(func() -> bool: return L.alarms > a0, 6.0, "тревога P2")
	ok(L.alarms == a0 + 1, "P2 (переулок): обнаружение → тревога")
	await secs(3.0)
	ok(L.player.global_position.distance_to(marker("Checkpoints/CP_Lane")) < 1.0, "P2: откат к чекпоинту")
	# Выстрел привлекает патрульного.
	await mouse_button(MOUSE_BUTTON_RIGHT, true)
	await secs(0.25)
	var before_shot: int = L.player.mag
	await mouse_button(MOUSE_BUTTON_LEFT, true)
	await mouse_button(MOUSE_BUTTON_LEFT, false)
	if DisplayServer.get_name() == "headless":
		ok(L.player.mag == before_shot, "Uncaptured mouse cannot fire")
		L.player.fired.emit(L.player.global_position)
	else:
		ok(L.player.mag == before_shot - 1, "Aimed shot")
	await mouse_button(MOUSE_BUTTON_RIGHT, false)
	await secs(0.2)
	ok(L._patrols[1].state == L._patrols[1].INVESTIGATE or L._patrols[1].global_position.distance_to(L.player.global_position) > 35.0,
		"выстрел: ближний патрульный идёт проверить (или далеко)")

	print("[7] Вторая бомбёжка: без стены и телепорта")
	# Налёт начинается ещё на подходе к проспекту (у выхода из переулка).
	await tp(Vector3(105, 0, -17))
	await until(func() -> bool: return L.section == "bomb2", 3.0, "bomb2")
	ok(L.section == "bomb2", "налёт начался на подходе к проспекту")
	ok(not L.bomb2_safety.visible, "стены посреди проспекта нет")
	# Игрок забегает в зону обрушения прямо перед ударом — его никуда не кидает.
	await tp(Vector3(96, 0, 0))
	await until(func() -> bool: return L.rubble2.visible, 12.0, "завал 2")
	await secs(0.5)
	var pp: Vector3 = L.player.global_position
	ok(pp.distance_to(Vector3(96, 0, 0)) < 1.5, "игрока не телепортирует и не отбрасывает (%.1f, %.1f)" % [pp.x, pp.z])
	ok(not L.player.dead, "игрок жив после обрушения")
	await tp(Vector3(106, 0, -10))
	await secs(0.4)
	var rb: Array = L.rubble2.find_children("*", "CollisionObject3D", true, false)
	ok(rb.is_empty() or rb.all(func(b) -> bool: return b.process_mode == Node.PROCESS_MODE_INHERIT), "вышел из зоны — завал снова твёрдый")
	var before: Vector3 = L.player.global_position
	await key(KEY_D, true)
	await secs(0.6)
	await key(KEY_D, false)
	ok(L.player.global_position.distance_to(before) > 0.5, "игрок может двигаться (не застрял)")
	ok((L.get_node(L.TRUCK + "/Col") as CollisionShape3D).disabled, "грузовик опрокинут — обход открыт")

	print("[8] Перекрёсток: прожектор")
	await tp(Vector3(95, 0, -24))
	await until(func() -> bool: return L.section == "crossing", 3.0, "crossing")
	a0 = L.alarms
	ok(L.car.get_node("Headlight0").visible and L.car.get_node("Headlight1").visible and L.car.has_node("Exhaust"), "Car running at night")
	var sl: Node3D = L.searchlight
	# Встать в точку, где луч задерживается (в начале задержки).
	await until(func() -> bool: return not sl._moving and sl._t < 0.2, 10.0, "задержка луча")
	var aimp: Vector3 = sl._points[sl._i]
	await tp(Vector3(aimp.x, 0, aimp.z))
	await until(func() -> bool: return L.alarms > a0, 8.0, "тревога прожектора")
	ok(L.alarms > a0, "прожектор: обнаружение → тревога")
	await secs(3.0)
	ok(L.player.global_position.distance_to(marker("Checkpoints/CP_Crossing")) < 1.0, "прожектор: откат к чекпоинту")

	print("[9] Машина")
	await tp(Vector3(60, 0, 0))
	await until(func() -> bool: return L.section == "final", 3.0, "final")
	await tp(marker("Marks/CarDoor") + Vector3(0.3, 0, 0.5))
	await secs(2.0)
	ok(L.section == "final" and not L.car_triggered, "подход к машине без E ничего не запускает")
	ok(L._interact_current == "car", "подсказка [E] у двери")
	await tap(KEY_E)
	await tap(KEY_E)
	await secs(0.2)
	ok(L.car_presses == 1 and L.car_triggered, "двойное E сработало один раз")
	ok(L.hud.fade_alpha() < 0.01 and L.hud._fade.material is ShaderMaterial, "у машины началось плавное затемнение")
	await secs(0.75)
	var loss := float(L.hud._fade.material.get_shader_parameter("progress"))
	ok(loss > 0.1 and loss < 0.9, "потеря сознания в процессе")

	print("[10] Допрос и QTE")
	await until(func() -> bool: return L.section == "interro", 6.0, "interro")
	ok(L.hud.fade_alpha() > 0.99 and L.hud._fade.material == null, "затемнение завершено до допроса")
	var ir: Node = L.interrogation
	ok(L.stage.scene_file_path.ends_with("interrogation_game.tscn") and ir.running, "Game stage entered")
	# Вопрос 1, попытка 1: ничего не делать — голова не мотается, срыв.
	var n0: int = ir.qte_log.size()
	await until(func() -> bool: return L.stage.post.rupture_break > 0.05, 120.0, "начало жёсткого допроса")
	await until(func() -> bool: return ir.shake_active, 20.0, "первое QTE (мотать головой)")
	await until(func() -> bool: return ir.qte_log.size() > n0, 10.0, "результат QTE")
	ok(ir.qte_log.size() > n0 and ir.qte_log[-1]["res"] == "slow", "без движения мыши: не засчитано (%s)" % str(ir.qte_log[-1]["res"] if ir.qte_log.size() > 0 else "-"))
	# Попытка 2: мелкие движения мышью (не до края) — тоже срыв.
	n0 = ir.qte_log.size()
	await until(func() -> bool: return ir.shake_active, 20.0, "QTE повтор 2")
	for k in 20:
		await mouse_x(30.0 if k % 2 == 0 else -30.0)
	await until(func() -> bool: return ir.qte_log.size() > n0, 10.0, "результат QTE")
	ok(ir.qte_log[-1]["res"] == "slow", "мелкое ёрзанье мышью не считается кивком (%s, рывков %d, x=%.2f)" % [str(ir.qte_log[-1]["res"]), ir._shake_n, ir._shake_x])
	# Попытка 3: голова — да, Пробел рано — срыв.
	n0 = ir.qte_log.size()
	await until(func() -> bool: return ir.shake_active, 20.0, "QTE повтор 3")
	await do_shake()
	await until(func() -> bool: return ir.qte_active and not ir.shake_active, 5.0, "шаг Пробел")
	await secs(0.15)
	await tap(KEY_SPACE)
	await until(func() -> bool: return ir.qte_log.size() > n0, 10.0, "результат QTE")
	ok(ir.qte_log[-1]["res"] == "early", "раннее нажатие → промах, повтор")
	ok(ir.qte_log.filter(func(x) -> bool: return x["i"] == 0).size() == 3, "вопрос 1 повторён после трёх промахов")
	# Попадания по всем вопросам (двойное нажатие в окне не ломает счёт).
	for q in 4:
		n0 = ir.qte_log.size()
		await until(func() -> bool: return ir.qte_active, 30.0, "QTE %d" % q)
		await pass_chain(ir, n0)
		ok(ir.qte_log.size() == n0 + 1 and ir.qte_log[-1]["res"] == "ok", "вопрос %d: вся цепочка пройдена (%s)" % [q + 1, str(ir.qte_log[-1]["res"])])
	var ok_count: int = ir.qte_log.filter(func(x) -> bool: return x["res"] == "ok").size()
	ok(ok_count == 4, "все 4 вопроса пройдены, предательства нет")

	print("[11] Финал")
	# QTE «Ответить ему»: сначала не та клавиша — Краузе переспрашивает.
	await until(func() -> bool: return ir.key_need != 0, 120.0, "QTE ответа")
	await tap(KEY_Z)
	await until(func() -> bool: return ir.retort_log.size() > 0, 10.0, "промах ответа")
	ok(ir.retort_log.size() > 0 and ir.retort_log[-1] == "miss", "не та клавиша → переспрашивает")
	var rg := t + 90.0
	while ir.retort_log.size() < 2 and t < rg:
		if ir.key_need != 0:
			await tap(ir.key_need)
		else:
			await process_frame
	ok(ir.retort_log.size() == 2 and ir.retort_log[-1] == "ok", "Вера ответила ему (QTE клавишами)")
	ok(L.night_lights.size() >= 15, "ночные огни (%d)" % L.night_lights.size())
	ok(L.find_children("*", "AudioStreamPlayer3D", true, false).is_empty(), "Silent world")
	ok(L.shelling_count > 0, "внезапные обстрелы были (%d)" % L.shelling_count)
	await until(func() -> bool: return finished_signals > 0, 90.0, "chapter_finished")
	await secs(3.0)
	ok(finished_signals == 1 and L.finished_count == 1, "chapter_finished ровно один раз")
	ok(full_ascii_t >= 0.0 and full_ascii_t <= L.finished_time, "помехи съели экран (%.1f) до выстрела (%.1f)" % [full_ascii_t, L.finished_time])
	ok(L.finished_time - full_ascii_t >= 2.0, "пауза тишины после выстрела (%.1f с)" % (L.finished_time - full_ascii_t))
	var playing := 0
	for p in L.find_children("*", "AudioStreamPlayer", true, false):
		if (p as AudioStreamPlayer).playing:
			playing += 1
	for p in L.find_children("*", "AudioStreamPlayer3D", true, false):
		if (p as AudioStreamPlayer3D).playing:
			playing += 1
	ok(playing == 0, "после финала тишина (играет: %d)" % playing)
	ok(not ir.running and L.stage.post.rupture_break > 0.9, "Final rupture remains visible")
	print("    время по сценарию прогона: %.1f с (телепорты, не игровое время)" % L.play_time)

	print("[12] Удаление сцены посреди игры")
	root.remove_child(L)
	L.queue_free()
	await frames(5)
	var L2: Node3D = ps.instantiate()
	L2.skip_title = true
	L2.start_section = "blockpost"
	root.add_child(L2)
	await secs(2.0)
	L = L2
	await secs(14.0)
	print("    -- удаляю сцену посреди обороны (ошибки после этой строки = провал) --")
	root.remove_child(L2)
	ok(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "мышь освобождена при удалении")
	var p_after := 0
	for p in L2.find_children("*", "AudioStreamPlayer", true, false):
		if (p as AudioStreamPlayer).playing:
			p_after += 1
	for p in L2.find_children("*", "AudioStreamPlayer3D", true, false):
		if (p as AudioStreamPlayer3D).playing:
			p_after += 1
	ok(p_after == 0, "звук остановлен при удалении")
	L2.queue_free()
	L = null
	await secs(3.0)
	print("    -- конец проверки удаления --")

	print("=== ИТОГ: проверок %d, провалов %d ===" % [checks, fails])
	quit(1 if fails > 0 else 0)
