extends Node3D

signal chapter_finished

enum Beat { NOTE, ORGANIZE, CART, BRIDGE, NETWORK, WITNESS, COVER, QUAY, CROSSING, LANE, REPORT, GIVE, GATE, CAPTURE, QUESTION, END }

# All positions, scenery, actors and interaction anchors are authored in vera.tscn.
@onready var player: CharacterBody3D = $Actors/Vera
@onready var figure: Node3D = $Actors/Vera/Figure
@onready var orbit: Node3D = $Actors/Vera/Orbit
@onready var arm: SpringArm3D = $Actors/Vera/Orbit/SpringArm
@onready var camera: Camera3D = $Actors/Vera/Orbit/SpringArm/Camera
@onready var audio = $ChapterAudio
@onready var courier: Node3D = $Actors/Courier
@onready var patrol: Node3D = $Actors/Patrol
@onready var cart: Node3D = $Props/Handcart
@onready var bridge: Node3D = $Props/MillBridge
@onready var pool: MeshInstance3D = $Props/SearchlightPool
@onready var mark: Label3D = $ObjectiveMarker
@onready var goal: Label = $HUD/Panel/Objective
@onready var caption: Label = $HUD/CaptionPlate/Caption
@onready var hint: Label = $HUD/CaptionPlate/Hint
@onready var fade: ColorRect = $HUD/Blackout
@onready var way: Node3D = $Waypoints

const OBJECTIVES := [
	"Разверните карту городского подполья", "Найдите связную южного квартала",
	"Сдвиньте гружёную тележку у мастерской", "Опустите настил восточной переправы",
	"Соедините группы северного берега", "Соберите связных в мельничном дворе",
	"Прикройте связную до выхода со двора", "Вернитесь через укрытие у складов",
	"Пересеките западную переправу", "Пройдите вдоль трамвайных путей",
	"Соберите городскую сводку для передачи", "Передайте сложенное донесение",
	"Откройте ворота, откуда слышен стук", "", "Выдержите допрос", ""
]
const TARGETS := [
	"Props/Desk","Actors/Witness","Props/Handcart","Waypoints/BridgeCrank",
	"Waypoints/Scar","Actors/MillWitness","Actors/Patrol","Waypoints/CoverOne",
	"Waypoints/CoverTwo","Waypoints/CoverThree","Props/Desk","Actors/Courier","Waypoints/Gate"
]
const QUESTIONS := ["Кто ждал тебя у ворот?", "Кто собирал для тебя сведения в депо?", "Назови хотя бы одно имя."]
const ECHOES := ["«Я зашью твою варежку…»", "«В ведомости опять пустая строка».", "«Я дождусь. Возвращайся»."]

var beat := Beat.NOTE
var elapsed := 0.0
var gait := 0.0
var last_step := 0
var progress := 0.0
var crank_right := true
var shots := 0
var cover_time := 0.0
var exposure := 0.0
var safe: Vector3
var q_index := 0
var q_time := 0.0
const CELL_PATHS := ["Underground/Quay","Underground/Depot","Underground/Press"]
const CELL_NAMES := ["Пристань","Депо","Печатный двор"]
const MESSENGERS := ["Actors/QuayWorker","Actors/RailWorker","Actors/Printer"]
const RETURNS := ["С пристани пришёл ответ: рабочие ищут семьи людей, которых забрали с набережной.", "Депо передало ведомость: после ночной смены несколько человек не вернулись.", "Печатники сняли оттиск приказа оккупационной управы. Теперь понятно, почему опустели дворы."]
var linked := [false,false,false]
var report_parts := [false,false,false]
var selected := 0
var press_strokes := 0
var folded := false
var cart_start: Vector3
var bridge_angle: float
var courier_home: Vector3
var patrol_home: Vector3

func _ready() -> void:
	cart_start = cart.position
	bridge_angle = bridge.rotation.x
	courier_home = courier.position
	patrol_home = patrol.position
	safe = player.position
	arm.add_excluded_object(player.get_rid())
	patrol.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	audio.set_ambience(&"courtyard")
	enter(Beat.NOTE, "Связная штопает Верину варежку. «У пристани, в депо и печатном дворе есть наши люди. Друг о друге они ещё не знают».")

func target() -> Node3D:
	if beat == Beat.NETWORK:
		return get_node(CELL_PATHS[selected])
	return get_node(TARGETS[beat]) if beat < TARGETS.size() else null

func enter(next: Beat, line: String) -> void:
	beat = next
	progress = 0
	exposure = 0
	caption.text = line
	goal.text = OBJECTIVES[beat]
	refresh_network()
	mark.visible = beat < Beat.CAPTURE and beat != Beat.COVER
	$HUD/Reticle.visible = beat == Beat.COVER
	$Actors/Vera/Figure/RightArm/Pistol.visible = beat == Beat.COVER

func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x, a.z-b.z).length()

func near() -> bool:
	return target() != null and flat_distance(player.position,target().global_position) < 3.3

func down(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and beat < Beat.CAPTURE:
		orbit.rotate_y(-event.screen_relative.x*.0024)
		arm.rotation.x = clampf(arm.rotation.x-event.screen_relative.y*.002, -1.05, .45)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif beat == Beat.COVER:
			fire()
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if key == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		if beat == Beat.QUESTION and key == KEY_E:
			if q_time >= 2 and q_time <= 5:
				q_index += 1
				if q_index == QUESTIONS.size():
					finish_chapter()
				else:
					question()
			return
		if beat == Beat.NETWORK and key == KEY_TAB:
			select_next_cell()
			return
		if beat == Beat.COVER and key == KEY_R:
			start_cover()
		elif near():
			interact(key)

func interact(key: Key) -> void:
	match beat:
		Beat.NOTE:
			if key == KEY_E:
				$Props/Note.hide()
				enter(Beat.ORGANIZE,"Три отметки на карте. Вера: «Пока каждый двор знает только своё. Кто возьмёт южный берег?»")
		Beat.ORGANIZE:
			if key == KEY_E:
				enter(Beat.CART,"«Южный беру я. Сведи людей за рекой. Тогда у тех, кто ждёт вестей из города, будет кому ответить».")
		Beat.BRIDGE:
			if key == (KEY_D if crank_right else KEY_A):
				crank_right = not crank_right
				progress += 1
				bridge.rotation.x = lerpf(bridge_angle,0,progress/8.0)
				$Props/Winch/Handle.rotate_x(PI/4)
				audio.play_cue(&"knock")
				if progress >= 8:
					safe = way.get_node("BridgeCrank").position
					enter(Beat.NETWORK,"Северный берег открыт. Выберите, с кем установить связь первым.")
		Beat.NETWORK:
			if selected == 0 and key == KEY_E:
				link_cell()
			elif selected == 1:
				if key == KEY_2:
					link_cell()
				elif key == KEY_1:
					caption.text = "Список прибывших пуст. Дежурная разворачивает второй лист: кто не вернулся со смены?"
			elif selected == 2 and key == (KEY_E if press_strokes % 2 == 0 else KEY_SPACE):
				press_strokes += 1
				$Underground/Press/Lever.rotation.z = -.55 if press_strokes%2 else .5
				$Underground/Press/Platen.position.y = 1.01 if press_strokes%2 else 1.14
				audio.play_cue(&"knock")
				if press_strokes >= 4:
					link_cell()
		Beat.WITNESS:
			if key == KEY_E:
				start_cover()
		Beat.REPORT:
			if key in [KEY_1,KEY_2,KEY_3]:
				var index := int(key-KEY_1)
				report_parts[index] = true
				caption.text = RETURNS[index]
				if not report_parts.has(false):
					folded = true
					enter(Beat.GIVE,"Приказ, ведомость и вести с пристани сложились в одну картину. Сводка готова к отправке за город.")
		Beat.GIVE:
			if key == KEY_E and folded:
				enter(Beat.GATE,"«Сводку приняла. Следующую смену встречу сама». За воротами грохочут сапоги. Три коротких удара.")
				audio.play_cue(&"knock")
				create_tween().tween_property(courier,"position",courier_home+Vector3(-4,0,-12),3)
		Beat.GATE:
			if key == KEY_E:
				capture()

func _physics_process(delta: float) -> void:
	elapsed += delta
	if beat >= Beat.CAPTURE:
		if beat == Beat.QUESTION:
			q_time += delta
			if q_time > 5:
				q_time = 0
				caption.text = "Вера переводит дыхание. " + QUESTIONS[q_index]
			hint.text = "E   •   Сохранить молчание" if q_time >= 2 else "Прислушайтесь…"
		return
	var working := near() and ((beat == Beat.CART and down(KEY_E)) or beat == Beat.BRIDGE)
	var axis := Vector3(int(down(KEY_D))-int(down(KEY_A)),0,int(down(KEY_S))-int(down(KEY_W)))
	if working:
		if beat == Beat.BRIDGE:
			axis.x = 0
		else:
			axis = Vector3.ZERO
	var direction := orbit.basis * axis.normalized()
	var speed := 5.1 if down(KEY_SHIFT) else 3.45
	player.velocity.x = direction.x*speed
	player.velocity.z = direction.z*speed
	player.velocity.y -= 20*delta
	player.move_and_slide()
	if direction.length_squared() > .01:
		figure.rotation.y = lerp_angle(figure.rotation.y,atan2(-direction.x,-direction.z),minf(1,delta*12))
		gait += delta*speed*2.45
		var step := floori(gait/PI)
		if step != last_step:
			last_step = step
			audio.play_cue(&"footstep")
	var swing := sin(gait)*.47 if axis.length_squared() > 0 else 0.0
	figure.get_node("LeftLeg").rotation.x = swing
	figure.get_node("RightLeg").rotation.x = -swing
	figure.get_node("LeftArm").rotation.x = -swing
	figure.get_node("RightArm").rotation.x = -1.45 if beat == Beat.COVER else swing
	if player.position.y < -1.2:
		player.position = safe+Vector3.UP*.16
		player.velocity = Vector3.ZERO
		caption.text = "Край осыпался. Вера выбирается обратно на берег."
	update_action(delta)
	update_hint()

func update_action(delta: float) -> void:
	match beat:
		Beat.CART:
			if near() and down(KEY_E) and down(KEY_D):
				progress = minf(1,progress+delta*.24)
				var dest: Vector3 = way.get_node("CartEnd").position
				var shift := cart_start.lerp(dest,progress)-cart.position
				cart.position += shift
				player.position += shift
				if progress >= 1:
					audio.play_cue(&"impact")
					enter(Beat.BRIDGE,"Тележка сошла с рельса. Теперь связная сможет провести людей через двор. Осталось опустить мост.")
		Beat.COVER:
			cover_time += delta
			var fraction := minf(1,cover_time/16.0)
			courier.position = way.get_node("CourierStart").position.lerp(way.get_node("CourierExit").position,fraction)
			courier.rotation.y = PI/2
			courier.get_node("Figure/LeftLeg").rotation.x = sin(cover_time*9)*.5
			courier.get_node("Figure/RightLeg").rotation.x = -sin(cover_time*9)*.5
			if shots >= 2 and fraction >= 1:
				safe = way.get_node("CourierExit").position
				patrol.hide()
				pool.show()
				enter(Beat.QUAY,"Связная скрылась за аркой. На обратном пути фонарь прочёсывает мостовую.")
			elif cover_time > 23:
				start_cover()
				caption.text = "Патруль отрезал проход. Вера снова у двора — связная ждёт прикрытия."
		Beat.QUAY, Beat.CROSSING, Beat.LANE:
			var dest := target().global_position
			pool.position = dest+Vector3(sin(elapsed*1.1)*10,.09,1.8)
			var rel := player.position-pool.position
			if Vector2(rel.x/6,rel.z/3).length() < 1:
				exposure += delta
				if exposure > .95:
					player.position = safe + Vector3.UP*.1
					exposure = 0
					caption.text = "Свет зацепил пальто. Вера отступила к последнему укрытию."
			else:
				exposure = maxf(0,exposure-2*delta)
				if near():
					safe = dest
					if beat == Beat.LANE:
						pool.hide()
						courier.position = courier_home
						enter(Beat.REPORT,"На столе уже лежат ответы трёх групп. Вера собирает их в одно донесение.")
					else:
						enter(Beat.CROSSING if beat == Beat.QUAY else Beat.LANE,"Свет скользнул дальше. Сейчас можно пересечь улицу.")

func update_hint() -> void:
	if target() == null:
		return
	mark.position = target().global_position+Vector3.UP*(2.4+.12*sin(elapsed*3))
	var offset := target().global_position-player.position
	var local := orbit.basis.inverse()*offset
	var bearing := "впереди" if local.z < 0 else "сзади"
	if absf(local.x) > absf(local.z)*.7:
		bearing = "справа" if local.x > 0 else "слева"
	var action := "WASD — идти    Shift — бежать    Мышь — обзор"
	if near():
		match beat:
			Beat.NOTE: action = "E — развернуть карту"
			Beat.ORGANIZE: action = "E — поручить связной южный берег"
			Beat.WITNESS: action = "E — собрать донесения групп"
			Beat.CART: action = "Удерживайте E + D — толкать тележку вправо   %d%%" % int(progress*100)
			Beat.BRIDGE: action = "Лебёдка   •   Нажмите %s   •   %d / 8" % ["D" if crank_right else "A",int(progress)]
			Beat.NETWORK:
				match selected:
					0: action = "E — принять пачку писем и позвать людей пристани"
					1: action = "Какую ведомость взять?   1 — прибывшие    2 — не вышедшие со смены"
					2: action = "Ручной пресс   •   %s   •   %d / 2 оттисков" % ["E — прижать" if press_strokes%2==0 else "Пробел — поднять",floori(press_strokes/2.0)]
			Beat.REPORT: action = "Вложите листы:  1 — письма   2 — ведомость   3 — приказ      %d / 3" % report_parts.count(true)
			Beat.GIVE: action = "E — передать донесение"
			Beat.GATE: action = "E — отворить ворота"
	if beat == Beat.NETWORK and not near():
		action = "Tab — сменить группу    •    Сейчас: " + CELL_NAMES[selected]
	if beat == Beat.COVER:
		action = "Наведите точку на патруль • ЛКМ — прикрыть • R — повтор   |   %d/2   •   %d с" % [shots,maxi(0,ceili(23-cover_time))]
	elif exposure > .05:
		action = "В свету! Уйдите с освещённой полосы."
	hint.text = "%s     ·     %d м, %s" % [action,roundi(flat_distance(player.position,target().global_position)),bearing]

func refresh_network() -> void:
	$HUD/Network.visible = beat >= Beat.CART and beat < Beat.CAPTURE
	var lines := PackedStringArray(["ВИТЕБСКОЕ ПОДПОЛЬЕ"])
	for i in CELL_NAMES.size():
		lines.append(("%s   ●" if linked[i] else "%s   ○") % CELL_NAMES[i])
	$HUD/Network.text = "\n".join(lines)
	if beat == Beat.NETWORK:
		goal.text = "Установите связь: " + CELL_NAMES[selected]

func select_next_cell() -> void:
	for i in CELL_PATHS.size():
		selected = (selected+1)%CELL_PATHS.size()
		if not linked[selected]:
			break
	refresh_network()

func link_cell() -> void:
	var desk := target()
	var runner: Node3D = get_node(MESSENGERS[selected])
	linked[selected] = true
	desk.get_node("Packet").hide()
	var dest: Vector3 = desk.get_node("RelayDestination").global_position
	runner.look_at(Vector3(dest.x,runner.position.y,dest.z))
	create_tween().tween_property(runner,"position",dest,4.0)
	audio.play_cue(&"motif_b")
	caption.text = RETURNS[selected]
	if linked.has(false):
		select_next_cell()
	else:
		enter(Beat.WITNESS,"Три района на связи. В мельничном дворе связная ждёт первую общую передачу.")

func start_cover() -> void:
	var is_retry := beat == Beat.COVER
	enter(Beat.COVER,"Из-за арки раздаётся окрик. Связная прижимает к себе три пачки: «Если я доберусь до прохода, бумаги уйдут сегодня!»")
	if is_retry:
		player.position = $Actors/MillWitness.position+Vector3(-1,.1,2)
	player.velocity = Vector3.ZERO
	patrol.position = patrol_home
	patrol.show()
	courier.position = way.get_node("CourierStart").position
	cover_time = 0
	shots = 0
	var offset := patrol.position-player.position
	orbit.rotation.y = atan2(-offset.x,-offset.z)
	arm.rotation.x = -.055
	figure.rotation.y = orbit.rotation.y
	audio.play_cue(&"impact")
	if not is_retry:
		var fall := create_tween()
		fall.tween_property($Props/LooseMasonry,"position:y",.6,.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func fire() -> void:
	if shots >= 2:
		return
	audio.play_cue(&"gunshot")
	var aim := patrol.global_position+Vector3.UP-camera.global_position
	if (-camera.global_basis.z).angle_to(aim) < .095:
		var query := PhysicsRayQueryParameters3D.create(camera.global_position,patrol.global_position+Vector3.UP)
		query.exclude = [player.get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			shots += 1
			patrol.position.x += 1.8
			if shots == 2:
				patrol.hide()
				caption.text = "Патруль отступил. Связная пересекает двор."
	else:
		caption.text = "Выстрел ушёл в кладку. Связная ещё во дворе."

func capture() -> void:
	enter(Beat.CAPTURE,"")
	hint.text = ""
	$Props/Gate.rotation.y = .8
	audio.set_ambience(&"")
	audio.play_cue(&"impact")
	fade.modulate.a = 1
	$HUD/FinalText.text = "[Глухой удар]"
	await get_tree().create_timer(1.8).timeout
	$HUD/FinalText.text = ""
	player.position = way.get_node("Captive").position
	orbit.rotation.y = -.7
	arm.rotation.x = -.2
	fade.modulate.a = .55
	$HUD/Panel.hide()
	$HUD/CaptionPlate.move_to_front()
	enter(Beat.QUESTION,"")
	question()

func question() -> void:
	q_time = 0
	audio.play_cue([&"motif_a",&"motif_b",&"motif_c"][q_index])
	caption.text = "%s     %s" % [ECHOES[q_index],QUESTIONS[q_index]]
	fade.color = Color(.09*q_index,.06,.07)
	fade.modulate.a = .48+.13*q_index

func finish_chapter() -> void:
	enter(Beat.END,"")
	$HUD/CaptionPlate.hide()
	fade.color = Color.BLACK
	fade.modulate.a = 1
	await get_tree().create_timer(1).timeout
	audio.stop_all()
	audio.play_cue(&"gunshot")
	$HUD/FinalText.text = "[Выстрел]"
	await get_tree().create_timer(2).timeout
	$Underground/EpilogueCamera.current = true
	$Actors/Relay/Dispatch.show()
	$Actors/Relay.look_at($Actors/Relay.position+Vector3.LEFT)
	$HUD/FinalText.text = ""
	fade.modulate.a = 0
	$HUD/CaptionPlate.show()
	caption.text = "Утро. Во дворе снова ждут вестей. На этот раз сводку несёт другая женщина."
	hint.text = ""
	var relay_walk := create_tween()
	relay_walk.tween_property($Actors/Relay,"position",$Actors/Relay.position+Vector3.LEFT*5,4.0)
	await relay_walk.finished
	fade.modulate.a = 1
	$HUD/CaptionPlate.hide()
	$HUD/FinalText.text = "Витебское подполье\nПамяти Веры Хоружей и её товарищей"
	var memory_cut = preload("res://chapters/transitions/memory_cut.tscn").instantiate()
	add_child(memory_cut)
	await memory_cut.play_clip(preload("res://chapters/transitions/clips/loom.ogv"), preload("res://chapters/transitions/clips/flax.ogv"))
	memory_cut.queue_free()
	chapter_finished.emit()
