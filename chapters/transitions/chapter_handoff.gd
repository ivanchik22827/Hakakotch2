extends Node
## Один запрос за раз. Удерживаем зависимости до сборки PackedScene,
## иначе кэш Godot может освободить их между кадрами.
const Veil := preload("res://chapters/transitions/vera_reveal.gd")
const GROUP_BUDGET_USEC := 1500
var _next: Node
var _busy := false
var _switching := false


static func load_groups(_tree: SceneTree, path: String) -> PackedScene:
	await Game.frame()
	var resources: Array[Resource] = []
	var paths := PackedStringArray()
	for dep in ResourceLoader.get_dependencies(path):
		var parts := dep.split("::")
		var file := parts[-1]
		if parts.size() > 1 and ResourceUID.has_id(ResourceUID.text_to_id(parts[0])):
			file = ResourceUID.get_id_path(ResourceUID.text_to_id(parts[0]))
		if not paths.has(file) and not ResourceLoader.has_cached(file):
			paths.append(file)
	var slice_start := Time.get_ticks_usec()
	for file in paths:
		var resource := await _load_one(file)
		if resource:
			resources.append(resource)
		# Не ждём по шесть кадров на файл. После тяжёлой загрузки
		# отдаём кадр рендеру, мелкие зависимости забираем вместе.
		if Time.get_ticks_usec() - slice_start >= GROUP_BUDGET_USEC:
			await Game.frame()
			slice_start = Time.get_ticks_usec()
	return await _load_one(path) as PackedScene


func prepare(path: String, factory := Callable()) -> void:
	if _busy or _next:
		return
	_busy = true
	var tree := get_tree()
	var scene := await load_groups(tree, path)
	if scene:
		await Game.frame()
		_next = factory.call(scene) if factory.is_valid() else scene.instantiate()
		if _next and _next.has_method("prepare_chapter"):
			await _next.prepare_chapter(tree)
	_busy = false


static func _load_one(path: String) -> Resource:
	if ResourceLoader.load_threaded_request(path, "", false) != OK:
		return null
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await Game.frame()
	return ResourceLoader.load_threaded_get(path)


func advance(path: String, use_veil := true) -> void:
	if _switching:
		return
	_switching = true
	prepare(path)
	var tree := get_tree()
	var veil: CanvasLayer
	if use_veil:
		veil = Veil.new()
		tree.root.add_child(veil)
		await veil.cover()
	while _busy:
		await Game.frame()
	if tree.paused:
		await Game.frame()
	if _next:
		var incoming := _next
		_next = null
		if veil:
			incoming.entry_veil = veil
		if tree.change_scene_to_node(incoming) == OK:
			return
		incoming.free()
	push_error("Не удалось открыть главу " + path)
	_switching = false
	if veil:
		veil.reveal()


func _exit_tree() -> void:
	if is_instance_valid(_next):
		_next.free()
