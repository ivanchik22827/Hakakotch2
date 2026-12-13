extends Node
## Ход всей игры (автозагрузка Game): меню → главы → титры → меню, сохранение, пауза, экран загрузки.
##
## Порядок глав задают сами главы. Здесь то, что нужно каждой из них:
##   Game.save_point(&"vera", {"section": "lane"})   запомнить место
##   Game.take_resume(&"vera")                       состояние, если игрок нажал «Продолжить»
##   Game.finish()                                   конец игры: сохранение стирается, идут справки и титры, потом меню
##   Game.show_credits()                             одни титры, из главного меню
##   Game.is_next(event), Game.read_time(text)       реплики: клавиша «дальше» и время до автолистания
##   await Game.frame()                              следующий кадр; на паузе ждёт
##
## Сохранение — user://save.json. Глава, запущенная из редактора по F6, его не трогает.

const MENU := "res://Menu/menu.tscn"
const CREDITS := "res://Menu/credits/credits.tscn"
const CHAPTERS := {
	&"intro": "res://chapters/intro/intro.tscn",
	&"euphrosyne": "res://chapters/euphrosyne/euphrosyne.tscn",
	&"vera": "res://chapters/vera/vera.tscn",
	&"marina": "res://chapters/marina/marina.tscn",
	&"outro": "res://chapters/outro/outro.tscn",
}
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1

## Сколько реплика висит, если не нажимать «дальше»: запас, с, и скорость чтения, знаков в секунду.
const READ_PAUSE := 2.5
const READ_CPS := 14.0

const Settings := preload("res://Menu/settings menu/settings.gd")
const PauseMenu := preload("res://Menu/pause menu/pause_menu.tscn")
const LoadingScreen := preload("res://core/loading_screen.gd")

## Игра начата из меню: можно сохранять.
var session := false
## Показать перед титрами исторические справки. Из главного меню — сразу титры.
var history_first := true
var _resume := {}
var _loading := false
var _screen: LoadingScreen
var _pause: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.apply_saved()
	_screen = LoadingScreen.new()
	add_child(_screen)
	_pause = PauseMenu.instantiate()
	add_child(_pause)


# ================================================================ сохранение
func has_save() -> bool:
	return not read_save().is_empty()


## Пустой словарь, если сохранения нет или файл испорчен.
func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SAVE_PATH)) != OK or not json.data is Dictionary:
		push_warning("Сохранение повреждено: " + SAVE_PATH)
		return {}
	var data: Dictionary = json.data
	if int(data.get("version", 0)) != SAVE_VERSION or not CHAPTERS.has(StringName(str(data.get("chapter", "")))):
		return {}
	if not data.get("state") is Dictionary:
		data["state"] = {}
	return data


## state — только простые значения: числа, строки, массивы, словари. Числа вернутся дробными.
func save_point(chapter: StringName, state := {}) -> void:
	if not session:
		return
	# Сначала рядом, потом на место: сбой посреди записи не испортит прошлое сохранение.
	var draft := SAVE_PATH + ".tmp"
	var file := FileAccess.open(draft, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось сохранить игру: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"chapter": chapter,
		"state": state,
		"saved_at": Time.get_datetime_string_from_system(),
	}, "\t"))
	file.close()
	var error := DirAccess.rename_absolute(draft, SAVE_PATH)
	if error != OK:
		push_warning("Не удалось сохранить игру: " + error_string(error))


func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


## Отдаёт состояние один раз и только той главе, с которой продолжают.
func take_resume(chapter: StringName) -> Dictionary:
	if _resume.get("chapter", &"") != chapter:
		return {}
	var state: Dictionary = _resume["state"]
	_resume = {}
	return state


# ================================================================== переходы
func start_new() -> void:
	_resume = {}
	session = true
	save_point(&"intro")
	_open(CHAPTERS[&"intro"])


func continue_saved() -> void:
	var data := read_save()
	if data.is_empty():
		return
	var chapter := StringName(str(data["chapter"]))
	_resume = {"chapter": chapter, "state": data["state"]}
	session = true
	_open(CHAPTERS[chapter])


func to_menu() -> void:
	session = false
	_resume = {}
	_open(MENU)


func finish() -> void:
	if session:
		clear_save()
	session = false
	_resume = {}
	history_first = true
	_open(CREDITS)


func show_credits() -> void:
	history_first = false
	_open(CREDITS)


func in_menu() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == MENU


func is_loading() -> bool:
	return _loading


func _open(path: String) -> void:
	if _loading:
		return
	_loading = true
	var tree := get_tree()
	# Меню лёгкое. Начинаем чтение уже во время затемнения, без второго
	# запроса к тому же ресурсу. Две игровые главы здесь не совмещаем.
	var requested := in_menu() and ResourceLoader.load_threaded_request(path, "PackedScene") == OK
	await _screen.cover()
	_pause.dismiss()
	# Старая глава уходит до загрузки новой: вместе они могут не поместиться в память.
	tree.change_scene_to_node(Node.new())
	await tree.process_frame
	for leftover in ["VeraReveal", "ImmersionCut"]:
		var node := tree.root.get_node_or_null(leftover)
		if node:
			node.queue_free()
	await tree.process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var packed := await load_scene(path, _screen.set_progress, requested)
	if packed == null:
		push_error("Не удалось открыть сцену " + path)
		packed = load(MENU)
		session = false
	var scene := packed.instantiate()
	if scene.has_method("prepare_collision"):
		await scene.prepare_collision(tree)
	_screen.set_progress(1.0)
	tree.change_scene_to_node(scene)
	# Первые кадры новой сцены самые долгие, пусть пройдут под экраном загрузки.
	for i in 4:
		await tree.process_frame
	_loading = false
	_screen.reveal()


## Загрузка в фоне: окно продолжает отвечать. progress(0..1) вызывается каждый кадр.
func load_scene(path: String, progress := Callable(), requested := false) -> PackedScene:
	if not requested and ResourceLoader.load_threaded_request(path) != OK:
		return load(path) as PackedScene
	var done := []
	while ResourceLoader.load_threaded_get_status(path, done) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if progress.is_valid():
			progress.call(done[0])
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
		return ResourceLoader.load_threaded_get(path) as PackedScene
	return load(path) as PackedScene


# ===================================================================== пауза
func can_pause() -> bool:
	return not _loading and not get_tree().paused and get_tree().current_scene != null and not in_menu()


## Сцена получает Esc раньше: головоломка, например, закрывается, и паузы не будет.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and can_pause():
		get_viewport().set_input_as_handled()
		_pause.freeze()


func frame() -> void:
	await get_tree().process_frame
	while get_tree().paused:
		await get_tree().process_frame


# =================================================================== реплики
## Клавиша «Действие» (по умолчанию E) или Enter. Пробел не входит: в главах он занят.
func is_next(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ona_interact"):
		return true
	var key := event as InputEventKey
	return key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]


## Надпись на кнопке «дальше» вместе с клавишей.
func next_label(text := "Дальше") -> String:
	return "%s  [%s]" % [text, key_label(&"ona_interact")]


## Время показа реплики вместе с печатью. authored — сколько просит автор сцены, с.
func read_time(text: String, authored := 0.0) -> float:
	return maxf(authored, READ_PAUSE + text.length() / READ_CPS)


# ================================================================ управление
func key_label(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode)
	return "?"


## Подсказки написаны для клавиш по умолчанию. Подставляет те, что выбраны в настройках.
func with_keys(text: String) -> String:
	var move := PackedStringArray()
	for action: StringName in [&"ona_forward", &"ona_left", &"ona_backward", &"ona_right"]:
		move.append(key_label(action))
	var short := Array(move).all(func(label: String) -> bool: return label.length() == 1)
	var use := key_label(&"ona_interact")
	return text.replace("WASD", ("" if short else "/").join(move)) \
		.replace("Shift —", key_label(&"ona_sprint") + " —") \
		.replace("[E]", "[%s]" % use).replace("E — действие", use + " — действие")
