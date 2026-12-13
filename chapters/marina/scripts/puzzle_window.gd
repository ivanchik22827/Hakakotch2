extends CanvasLayer
## Окно головоломки: 2D-сцена целиком выезжает снизу, а кадр станции тем временем
## рассыпается в ASCII. Край сцены растушёван: картинка → её же символы → символы станции.
##
## open() и close() проигрывают одну шкалу phase вперёд и назад, поэтому возврат зеркален
## появлению. Про прогресс и управление ничего не знает: порядок задаёт marina.gd,
## головоломку в screen кладёт puzzle_host.gd. Размер и рамку задаёт сама головоломка
## (группа «Окно» в puzzles/puzzle.gd). Рисует всё один шейдер (puzzle_window.gdshader).

const Puzzle := preload("res://chapters/marina/puzzles/puzzle.gd")

@export var scene_camera: Camera3D               ## камера уровня: её кадр превращается в ASCII
@export_range(0.5, 4.0) var duration := 1.6

@onready var screen: SubViewport = $Frame/Screen  ## сюда кладут головоломку
@onready var _frame: SubViewportContainer = $Frame
@onready var _echo: SubViewport = $Echo
@onready var _echo_camera: Camera3D = $Echo/Camera
@onready var _effect: ShaderMaterial = $Effect.material

var active := false
var _puzzle: Puzzle
var _fill := 0.0      ## 0 — окно с тающим краем, 1 — сцена закрывает экран целиком
var _fill_tween: Tween
var phase := 0.0: set = _set_phase


func _ready() -> void:
	_effect.set_shader_parameter("echo", _echo.get_texture())
	_effect.set_shader_parameter("scene", screen.get_texture())
	# Картинку сцены рисует шейдер, контейнер только передаёт в неё мышь и клавиши.
	_frame.self_modulate.a = 0.0
	screen.size_2d_override_stretch = true
	GraphicsSettings.changed.connect(_match_quality)
	get_viewport().size_changed.connect(_layout)
	_match_quality()
	_set_input(false)
	hide()


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func open(puzzle: Puzzle) -> void:
	active = true
	_puzzle = puzzle
	if _fill_tween:
		_fill_tween.kill()
	_fill = 0.0
	_layout()
	_echo_camera.global_transform = scene_camera.global_transform
	_echo_camera.fov = scene_camera.fov
	_echo_camera.far = scene_camera.far
	_echo.render_target_update_mode = SubViewport.UPDATE_ONCE
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	phase = 0.0
	show()
	# Загрузка сцены даёт один длинный кадр: он не должен съесть начало движения.
	await get_tree().process_frame
	await get_tree().process_frame
	await _play(1.0)
	# Станцию за сплошным ASCII не видно, рисовать её незачем.
	get_viewport().disable_3d = true
	_set_input(true)


func close() -> void:
	_set_input(false)
	get_viewport().disable_3d = false
	await _play(0.0)
	hide()
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_puzzle.queue_free()
	_puzzle = null
	active = false


## Сцена плавно занимает весь экран, какой бы формы он ни был: тающий край и поля
## по бокам уходят. Повторный вызов ничего не меняет.
func fill_screen(seconds := 0.6) -> void:
	if _fill > 0.0 or _puzzle == null:
		return
	_fill_tween = _puzzle.create_tween()
	_fill_tween.tween_method(_set_fill, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)


func _set_fill(value: float) -> void:
	_fill = value
	_layout()


func _play(to: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, "phase", to, duration)
	await tween.finished


## Пока окно едет, сцена не получает ни мышь, ни клавиши.
func _set_input(on: bool) -> void:
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	screen.gui_disable_input = not on


func _set_phase(value: float) -> void:
	phase = value
	var rise := 1.0 - pow(1.0 - clampf((phase - 0.08) / 0.92, 0.0, 1.0), 3.0)
	var area := get_viewport().get_visible_rect().size
	var pixel := get_viewport().get_final_transform().get_scale()
	var shown := Vector2(screen.size) / pixel
	var at := Vector2((area.x - shown.x) * 0.5, lerpf(area.y * 1.06, (area.y - shown.y) * 0.5, rise))
	# По целым пикселям: иначе текст в сцене мылится.
	_frame.position = (at * pixel).round() / pixel
	_effect.set_shader_parameter("rect", Vector4(_frame.position.x, _frame.position.y, shown.x, shown.y) \
			/ Vector4(area.x, area.y, area.x, area.y))
	_effect.set_shader_parameter("progress", clampf(phase / 0.9, 0.0, 1.0))
	# Помехи: больше всего в середине перехода, в покое — чуть-чуть.
	_effect.set_shader_parameter("storm", sin(phase * PI))


func _layout() -> void:
	if _puzzle == null:
		return
	var canvas := Vector2(_puzzle.frame_size)
	var area := get_viewport().get_visible_rect().size
	var pixel := get_viewport().get_final_transform().get_scale()
	# На весь экран холст дорастает до его пропорций, иначе остались бы поля.
	var cover := Vector2(maxf(canvas.x, canvas.y * area.x / area.y), maxf(canvas.y, canvas.x * area.y / area.x))
	canvas = canvas.lerp(cover, _fill).round()
	var room := (area - Vector2.ONE * 2.0 * _puzzle.frame_margin * (1.0 - _fill) * area.y).max(Vector2(64, 64))
	var zoom := minf(room.x / canvas.x, room.y / canvas.y)
	screen.size_2d_override = Vector2i(canvas)
	screen.size = Vector2i((canvas * zoom * pixel).round())
	if _fill >= 1.0:
		screen.size = Vector2i((area * pixel).ceil()) + Vector2i(2, 2)   # с запасом: край не должен мелькнуть
	_frame.size = screen.size
	_frame.scale = Vector2.ONE / pixel
	_effect.set_shader_parameter("feather", lerpf(_puzzle.frame_feather, 0.5, _fill) * zoom * pixel.y)
	_effect.set_shader_parameter("creep_reach", _puzzle.frame_creep * (1.0 - _fill) * zoom * pixel.y)
	_set_phase(phase)


## Отдельный SubViewport с 3D пресет графики не получает — передаём сами.
func _match_quality() -> void:
	var main := get_tree().root
	_echo.msaa_3d = main.msaa_3d
	_echo.mesh_lod_threshold = main.mesh_lod_threshold
	_echo.use_occlusion_culling = main.use_occlusion_culling
	for i in 4:
		_echo.set_positional_shadow_atlas_quadrant_subdiv(i, main.get_positional_shadow_atlas_quadrant_subdiv(i))
