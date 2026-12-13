extends Node
## Настройки графики всей игры (автозагрузка GraphicsSettings).
##
## Поменять качество по умолчанию: DEFAULT_PRESET.
## Поменять содержимое пресета: таблица PRESETS.
## Выбор игрока:           Menu/settings menu/settings.gd
## Выбор по железу:        core/benchmark.gd — выключен, перед сборкой включить ENABLED
## Запуск с пресетом:      godot --path . -- --graphics=performance

signal changed

enum Preset { BALANCED, NORMAL, PERFORMANCE }

const DEFAULT_PRESET := Preset.NORMAL
const SAVE_PATH := "user://graphics.cfg"

## Список параметров одинаков во всех пресетах.
const PRESETS := {
	Preset.NORMAL: {
		"render_scale": 1.0,  # ниже 1.0 включается апскейл FSR
		"msaa": Viewport.MSAA_2X,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
		"ssao_half_size": true,
		"ssil_quality": RenderingServer.ENV_SSIL_QUALITY_MEDIUM,
		"ssil_half_size": true,
		"lod_threshold": 1.0,  # допустимая ошибка LOD в пикселях; больше — быстрее и грубее
		"occlusion_culling": true,
		"reduced_effects": false,
	},
	Preset.BALANCED: {
		"render_scale": 0.77,
		"msaa": Viewport.MSAA_2X,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
		"ssao_half_size": true,
		"ssil_quality": RenderingServer.ENV_SSIL_QUALITY_MEDIUM,
		"ssil_half_size": true,
		"lod_threshold": 2.0,
		"occlusion_culling": true,
		"reduced_effects": false,
	},
	Preset.PERFORMANCE: {
		"render_scale": 0.55,
		"msaa": Viewport.MSAA_DISABLED,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_VERY_LOW,
		"ssao_half_size": true,
		"ssil_quality": RenderingServer.ENV_SSIL_QUALITY_VERY_LOW,
		"ssil_half_size": true,
		"lod_threshold": 4.0,
		"occlusion_culling": true,
		"reduced_effects": true,
	},
}

var preset: Preset = DEFAULT_PRESET
## Что вернёт «Сбросить» в настройках: выбор теста железа или DEFAULT_PRESET, если теста не было.
var recommended: Preset = DEFAULT_PRESET
var _options: Dictionary = {}
var _normal_atlas: int
var _reduced := false
# Слабые ссылки не удерживают окружения предыдущих глав в памяти.
var _environments := {}
const HEAVY_EFFECTS := [&"ssao_enabled", &"ssil_enabled", &"ssr_enabled",
	&"volumetric_fog_enabled", &"glow_enabled", &"sdfgi_enabled"]


func _ready() -> void:
	_normal_atlas = get_tree().root.positional_shadow_atlas_size
	_load()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--graphics="):
			var key := arg.get_slice("=", 1).to_upper()
			if Preset.has(key):
				preset = Preset[key]
				_options = PRESETS[preset].duplicate()
			else:
				push_warning("Неизвестный пресет графики: " + key)
	_apply()


## Включить пресет целиком; ручные изменения сбрасываются.
func apply_preset(value: Preset) -> void:
	preset = value
	_options = PRESETS[value].duplicate()
	_apply()


## Изменить один параметр поверх пресета.
func set_option(key: String, value: Variant) -> void:
	assert(_options.has(key), "Нет параметра графики: " + key)
	_options[key] = value
	_apply()


func get_option(key: String) -> Variant:
	return _options[key]


## Пресет уже выбирал игрок или тест железа.
func is_chosen() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Запомнить выбор для следующих запусков.
func save() -> void:
	var file := ConfigFile.new()
	file.set_value("graphics", "version", 2)
	file.set_value("graphics", "preset", Preset.find_key(preset))
	file.set_value("graphics", "recommended", Preset.find_key(recommended))
	for key: String in _options:
		if _options[key] != PRESETS[preset][key]:
			file.set_value("overrides", key, _options[key])
	var error := file.save(SAVE_PATH)
	if error != OK:
		push_warning("Не удалось сохранить настройки графики: " + error_string(error))


func _saved_preset(file: ConfigFile, field: String) -> Preset:
	var key: String = file.get_value("graphics", field, "")
	# Старый PERFORMANCE имел тот же набор параметров, что и нынешний BALANCED.
	if key == "PERFORMANCE" and file.get_value("graphics", "version", 1) < 2:
		return Preset.BALANCED
	return Preset.get(key, DEFAULT_PRESET)


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		preset = _saved_preset(file, "preset")
		recommended = _saved_preset(file, "recommended")
	_options = PRESETS[preset].duplicate()
	if file.has_section("overrides"):
		for key in file.get_section_keys("overrides"):
			if _options.has(key):
				_options[key] = file.get_value("overrides", key)


func _apply() -> void:
	var view := get_tree().root
	var scale: float = _options["render_scale"]
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale
	view.msaa_3d = _options["msaa"]
	view.mesh_lod_threshold = _options["lod_threshold"]
	view.use_occlusion_culling = _options["occlusion_culling"]
	# Остальные аргументы — значения Godot по умолчанию.
	RenderingServer.environment_set_ssao_quality(_options["ssao_quality"], _options["ssao_half_size"], 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(_options["ssil_quality"], _options["ssil_half_size"], 0.5, 4, 50.0, 300.0)
	_set_reduced_effects(_options["reduced_effects"])
	changed.emit()


func _set_reduced_effects(enabled: bool) -> void:
	if enabled == _reduced:
		return
	_reduced = enabled
	var tree := get_tree()
	var path := "rendering/lights_and_shadows/directional_shadow/"
	tree.root.positional_shadow_atlas_size = 1024 if enabled else _normal_atlas
	RenderingServer.directional_shadow_atlas_set_size(
		1024 if enabled else int(ProjectSettings.get_setting(path + "size")),
		ProjectSettings.get_setting(path + "16_bits"))
	if enabled:
		tree.node_added.connect(_on_added)
		for kind in ["WorldEnvironment", "Camera3D"]:
			for node in tree.root.find_children("*", kind, true, false):
				_trim_environment(node)
	else:
		tree.node_added.disconnect(_on_added)
		for saved in _environments.values():
			var env: Environment = saved.ref.get_ref()
			if env:
				for effect in saved.enabled:
					env.set(effect, true)
		_environments.clear()


func _on_added(node: Node) -> void:
	if node is WorldEnvironment or node is Camera3D:
		# Вера и Марина настраивают окружение в _ready родительской сцены.
		_trim_environment.call_deferred(node)


func _trim_environment(node: Node) -> void:
	if not _reduced or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var env: Environment = node.get("environment")
	if not env:
		return
	var id := env.get_instance_id()
	if _environments.has(id):
		return
	for key in _environments.keys():
		if not _environments[key].ref.get_ref():
			_environments.erase(key)
	var enabled := []
	for effect in HEAVY_EFFECTS:
		if env.get(effect):
			enabled.append(effect)
			env.set(effect, false)
	_environments[id] = {"ref": weakref(env), "enabled": enabled}
