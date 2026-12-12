extends CanvasLayer
## Окно головоломки: 2D-сцена целиком выезжает снизу, а кадр станции тем временем
## рассыпается в ASCII. Край сцены растушёван: картинка → её же символы → символы станции.
##
## open() и close() проигрывают одну шкалу phase вперёд и назад, поэтому возврат зеркален
## появлению. Про прогресс и управление ничего не знает: порядок задаёт marina.gd,
## головоломку в screen кладёт puzzle_host.gd. Рисует всё один шейдер (puzzle_window.gdshader).

## Сцена внутри окна думает, что это весь экран такого размера.
const CANVAS := Vector2(1152, 648)

@export var scene_camera: Camera3D               ## камера уровня: её кадр превращается в ASCII
@export_range(0.5, 4.0) var duration := 1.6
@export_range(0.0, 0.25) var margin := 0.021     ## поле вокруг сцены, доля высоты экрана
@export_range(0.0, 120.0) var feather := 58.0    ## растушёвка края внутрь, пиксели сцены

@export_group("Лёгкая рамка")                    ## финальный сеанс
@export_range(0.0, 0.25) var light_margin := 0.004
@export_range(0.0, 120.0) var light_feather := 15.0

@onready var screen: SubViewport = $Frame/Screen  ## сюда кладут головоломку
@onready var _frame: SubViewportContainer = $Frame
@onready var _echo: SubViewport = $Echo
@onready var _echo_camera: Camera3D = $Echo/Camera
@onready var _effect: ShaderMaterial = $Effect.material

var active := false
var _light := false
var phase := 0.0: set = _set_phase


func _ready() -> void:
	_effect.set_shader_parameter("echo", _echo.get_texture())
	_effect.set_shader_parameter("scene", screen.get_texture())
	# Картинку сцены рисует шейдер, контейнер только передаёт в неё мышь и клавиши.
	_frame.self_modulate.a = 0.0
	screen.size_2d_override = Vector2i(CANVAS)
	screen.size_2d_override_stretch = true
	GraphicsSettings.changed.connect(_match_quality)
	get_viewport().size_changed.connect(_layout)
	_match_quality()
	_layout()
	_set_input(false)
	hide()


func _exit_tree() -> void:
	get_viewport().disable_3d = false


## Головоломка к этому моменту уже лежит в screen. light — едва заметная рамка.
func open(light := false) -> void:
	active = true
	_light = light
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
	for puzzle in screen.get_children():
		puzzle.queue_free()
	active = false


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
	var area := get_viewport().get_visible_rect().size
	var pixel := get_viewport().get_final_transform().get_scale()
	var room := (area - Vector2.ONE * 2.0 * (light_margin if _light else margin) * area.y).max(Vector2(64, 64))
	var zoom := minf(room.x / CANVAS.x, room.y / CANVAS.y)
	screen.size = Vector2i((CANVAS * zoom * pixel).round())
	_frame.size = screen.size
	_frame.scale = Vector2.ONE / pixel
	_effect.set_shader_parameter("feather", (light_feather if _light else feather) * zoom * pixel.y)
	_set_phase(phase)


## Отдельный SubViewport с 3D пресет графики не получает — передаём сами.
func _match_quality() -> void:
	var main := get_tree().root
	_echo.msaa_3d = main.msaa_3d
	_echo.mesh_lod_threshold = main.mesh_lod_threshold
	_echo.use_occlusion_culling = main.use_occlusion_culling
