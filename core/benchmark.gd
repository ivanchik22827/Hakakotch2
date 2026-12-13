extends CanvasLayer
## Тест производительности: при первом запуске, до меню, выбирает пресет графики.
##
## ПЕРЕД СБОРКОЙ: включить ENABLED. Пока он выключен, игра берёт GraphicsSettings.DEFAULT_PRESET.
## Проверить без включения:  godot --path . -- --benchmark
##
## Рисует самую тяжёлую локацию игры (деревня Евфросинии) в разрешении экрана игрока с пресетом
## NORMAL и меряет время видеокарты и процессора на кадр. Укладывается в BUDGET_MS — остаётся
## NORMAL, до двойного бюджета — BALANCED, выше — PERFORMANCE. Выбор запоминается в user://graphics.cfg, второй раз тест не идёт.
## Если игрок раньше сам поменял графику в настройках, тест тоже не нужен.

signal finished

const ENABLED := false
const ARGUMENT := "--benchmark"
const SCENE := "res://chapters/euphrosyne/euphrosyne.tscn"
## Сюжет, персонажи и интерфейс в замере не участвуют.
const EXTRA := ["Interact", "Audio", "Glitch", "HUD", "Actors", "Camera"]
## Ракурсы: откуда и куда смотреть. Улица, храм, площадь.
const VIEWS := [
	[Vector3(0.5, 2.2, 0.0), Vector3(0.0, 1.6, -40.0)],
	[Vector3(-9.0, 2.4, 10.0), Vector3(11.0, 4.0, 10.0)],
	[Vector3(-8.0, 2.6, -38.0), Vector3(1.0, 1.2, -49.0)],
]
## Больше этого на кадр — до 60 кадров в секунду не хватит запаса на персонажей и эффекты.
const BUDGET_MS := 13.0
## Первые кадры ракурса не считаются: в них собираются шейдеры и подгружаются текстуры.
const WARMUP_FRAMES := 20
const WARMUP_SECONDS := 1.0
const SAMPLE_SECONDS := 1.5
const SAMPLE_FRAMES := 30
## Очень слабый ПК: один ракурс не дольше этого, с.
const VIEW_LIMIT := 8.0

## Итог последнего теста: для проверки и журнала.
var frame_ms := 0.0
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _screen := preload("res://core/loading_screen.gd").new()


static func needed() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return ARGUMENT in OS.get_cmdline_user_args() or ENABLED and not GraphicsSettings.is_chosen()


func _ready() -> void:
	layer = 126
	_screen.title = "ПОДБИРАЕМ ГРАФИКУ"
	add_child(_screen)
	_screen.show()
	_run()


func _run() -> void:
	var before: int = GraphicsSettings.preset
	GraphicsSettings.apply_preset(GraphicsSettings.Preset.NORMAL)
	var packed := await Game.load_scene(SCENE, func(amount: float) -> void: _screen.set_progress(amount * 0.6))
	if packed == null:
		GraphicsSettings.apply_preset(before)
		finished.emit()
		return
	var village := packed.instantiate()
	village.set_script(null)
	for part in EXTRA:
		var node := village.get_node_or_null(part)
		if node:
			node.free()
	_setup_viewport()
	_view.add_child(village)
	_camera.far = 400.0
	_view.add_child(_camera)
	_camera.make_current()

	var worst := 0.0
	for i in VIEWS.size():
		_camera.look_at_from_position(VIEWS[i][0], VIEWS[i][1])
		var view_ms := await _measure()
		print("Тест графики: ракурс %d — %.1f мс" % [i + 1, view_ms])
		worst = maxf(worst, view_ms)
		_screen.set_progress(0.6 + 0.4 * (i + 1) / VIEWS.size())
	frame_ms = worst
	_view.queue_free()

	var choice := GraphicsSettings.Preset.NORMAL
	if frame_ms > BUDGET_MS:
		choice = GraphicsSettings.Preset.BALANCED if frame_ms <= BUDGET_MS * 2.0 else GraphicsSettings.Preset.PERFORMANCE
	GraphicsSettings.recommended = choice
	GraphicsSettings.apply_preset(choice)
	GraphicsSettings.save()
	print("Тест графики: худший ракурс %.1f мс, %s, пресет %s" % [
		frame_ms, _view.size, GraphicsSettings.Preset.find_key(choice)])
	finished.emit()


## Отдельный вьюпорт в размер экрана: маленькое окно не завысит оценку.
func _setup_viewport() -> void:
	_view.own_world_3d = true
	_view.size = DisplayServer.screen_get_size()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.msaa_3d = GraphicsSettings.get_option("msaa")
	_view.mesh_lod_threshold = GraphicsSettings.get_option("lod_threshold")
	_view.use_occlusion_culling = GraphicsSettings.get_option("occlusion_culling")
	_view.scaling_3d_scale = GraphicsSettings.get_option("render_scale")
	_view.positional_shadow_atlas_size = get_tree().root.positional_shadow_atlas_size
	add_child(_view)
	RenderingServer.viewport_set_measure_render_time(_view.get_viewport_rid(), true)


## Медиана кадра: редкий рывок системы её не сдвинет.
func _measure() -> float:
	var tree := get_tree()
	var rid := _view.get_viewport_rid()
	var start := Time.get_ticks_msec()
	var frames := 0
	while frames < WARMUP_FRAMES or Time.get_ticks_msec() - start < WARMUP_SECONDS * 1000.0:
		await tree.process_frame
		frames += 1
		if Time.get_ticks_msec() - start > VIEW_LIMIT * 500.0:
			break
	var samples: Array[float] = []
	start = Time.get_ticks_msec()
	while samples.size() < SAMPLE_FRAMES or Time.get_ticks_msec() - start < SAMPLE_SECONDS * 1000.0:
		await tree.process_frame
		samples.append(maxf(RenderingServer.viewport_get_measured_render_time_gpu(rid),
			RenderingServer.viewport_get_measured_render_time_cpu(rid)))
		if Time.get_ticks_msec() - start > VIEW_LIMIT * 500.0:
			break
	samples.sort()
	return samples[samples.size() / 2]
