extends SceneTree
## Материалы станции: какой набор карт из textures/ и какой цвет у каждого.
##
##   GODOT --headless --path . --script res://chapters/marina/tools/build_materials.gd
##
## Перезаписывает материалы из таблиц ниже. Сами карты рисуют make_textures.py и
## make_earth.py. Материалы, которых здесь нет (glow_*, image_*, screen_*, lamp_*), —
## ровное свечение без рисунка, их правят в инспекторе.

const DIR := "res://chapters/marina/materials/"
const TEX := "res://chapters/marina/textures/"

## Средняя яркость и шероховатость карт: на них делится цвет и шероховатость из
## таблиц, чтобы в кадре получалось именно то, что написано в таблице.
const SETS := {
	"hull": {"light": 0.745, "rough": 0.632},
	"floor": {"light": 0.69, "rough": 0.758},
	"paint": {"light": 0.83, "rough": 0.66, "tile": 1.0},
	"metal": {"light": 0.715, "rough": 0.47, "tile": 0.6},
	"rubber": {"light": 0.565, "rough": 0.75, "tile": 0.16},
	"fabric": {"light": 0.586, "rough": 0.908, "tile": 0.3},
	"foil": {"light": 0.641, "rough": 0.323, "tile": 1.0},
	"solar": {"light": 1.0, "rough": 0.315, "tile": 1.2},
	"soil": {"light": 1.0, "rough": 0.943, "tile": 0.5},
}

## Обшивка: плиты из атласа (surface в station_kit.gd берёт panel_<имя>).
const PANELS := {
	"hull_light": ["hull", Color(0.78, 0.81, 0.83), 0.6],
	"hull_mid": ["hull", Color(0.46, 0.53, 0.58), 0.62],
	"hull_warm": ["hull", Color(0.75, 0.76, 0.68), 0.62],
	"hull_violet": ["hull", Color(0.42, 0.42, 0.56), 0.58],
	"hull_industrial": ["hull", Color(0.36, 0.34, 0.32), 0.68],
	"hull_dark": ["hull", Color(0.16, 0.19, 0.225), 0.75],
	"floor": ["floor", Color(0.25, 0.29, 0.335), 0.72],
	"handrail": ["hull", Color(0.95, 0.7, 0.16), 0.5],
	"skin": ["hull", Color(0.66, 0.67, 0.68), 0.6],      # наружная сторона корпуса и тёмное дно швов
}

## Детали: [набор карт, цвет, шероховатость, металл, прочие параметры шейдера].
const SURFACES := {
	# краска
	"hull_light": ["paint", Color(0.78, 0.81, 0.83), 0.58],
	"hull_mid": ["paint", Color(0.46, 0.53, 0.58), 0.62],
	"hull_dark": ["paint", Color(0.11, 0.135, 0.165), 0.72, 0.0, {"wear_amount": 0.35, "edge_light": 0.5}],
	"hull_warm": ["paint", Color(0.75, 0.76, 0.68), 0.6],
	"hull_violet": ["paint", Color(0.42, 0.42, 0.56), 0.58],
	"hull_industrial": ["paint", Color(0.36, 0.34, 0.32), 0.68, 0.0, {"wear_amount": 0.75, "grime": 0.6}],
	"white": ["paint", Color(0.88, 0.89, 0.88), 0.48, 0.0, {"wear_amount": 0.3, "grime": 0.25}],
	"cream": ["paint", Color(0.82, 0.79, 0.71), 0.6],
	"navy": ["paint", Color(0.1, 0.14, 0.21), 0.58],
	"frame_blue": ["paint", Color(0.27, 0.35, 0.44), 0.56, 0.0, {"edge_light": 0.45}],
	"accent_bridge": ["paint", Color(0.2, 0.55, 0.78), 0.5],
	"accent_bio": ["paint", Color(0.3, 0.62, 0.34), 0.5],
	"accent_micro": ["paint", Color(0.48, 0.34, 0.78), 0.5],
	"accent_tech": ["paint", Color(0.88, 0.48, 0.12), 0.5, 0.0, {"wear_amount": 0.7}],
	"handrail": ["paint", Color(0.95, 0.7, 0.16), 0.46, 0.0, {"wear_amount": 0.7, "tile": 0.5}],
	"lever": ["paint", Color(0.86, 0.38, 0.1), 0.48, 0.0, {"wear_amount": 0.7}],
	"tag_red": ["paint", Color(0.8, 0.25, 0.18), 0.65, 0.0, {"wear_amount": 0.2}],
	"tag_yellow": ["paint", Color(0.88, 0.7, 0.22), 0.65, 0.0, {"wear_amount": 0.2}],
	"tag_green": ["paint", Color(0.36, 0.66, 0.36), 0.65, 0.0, {"wear_amount": 0.2}],
	"tag_blue": ["paint", Color(0.28, 0.5, 0.72), 0.65, 0.0, {"wear_amount": 0.2}],
	"paper": ["paint", Color(0.9, 0.87, 0.78), 0.9, 0.0, {"wear_amount": 0.0, "edge_light": 0.0}],
	"sign_face": ["paint", Color(0.028, 0.04, 0.056), 0.95, 0.0, {"wear_amount": 0.0, "edge_light": 0.0, "grime": 0.0}],   # матовый: лампы не бликуют на надписях
	"frost": ["paint", Color(0.93, 0.97, 1.0), 0.95, 0.0, {"wear_amount": 0.0, "edge_light": 0.0}],
	"leaf": ["paint", Color(0.28, 0.5, 0.2), 0.7, 0.0, {"wear_amount": 0.0, "edge_light": 0.0}],
	# металл
	"metal": ["metal", Color(0.56, 0.59, 0.62), 0.4, 0.6, {"wear_amount": 0.0, "edge_light": 0.4}],
	"metal_dark": ["metal", Color(0.24, 0.26, 0.29), 0.46, 0.35, {"wear_amount": 0.35, "edge_light": 0.5}],
	"copper": ["metal", Color(0.75, 0.42, 0.22), 0.34, 0.7, {"wear_amount": 0.0, "tile": 0.35}],
	"foil": ["foil", Color(0.85, 0.62, 0.25), 0.3, 0.7, {"wear_amount": 0.0, "grime": 0.15, "relief": 1.3}],
	# резина и провода
	"rubber": ["rubber", Color(0.055, 0.063, 0.074), 0.78, 0.0, {"wear_amount": 0.0, "edge_light": 0.4}],
	"cable": ["rubber", Color(0.12, 0.13, 0.15), 0.62, 0.0, {"wear_amount": 0.0, "edge_light": 0.0, "tile": 0.1}],
	# ткань
	"fabric": ["fabric", Color(0.2, 0.27, 0.36), 0.95, 0.0, {"wear_amount": 0.0, "edge_radius": 0.03, "edge_light": 0.15}],
	"cloth_white": ["fabric", Color(0.84, 0.83, 0.79), 0.95, 0.0, {"wear_amount": 0.0, "edge_light": 0.0}],
	"cloth_beige": ["fabric", Color(0.7, 0.64, 0.53), 0.95, 0.0, {"wear_amount": 0.0, "edge_light": 0.0}],
	"cloth_blue": ["fabric", Color(0.16, 0.28, 0.46), 0.95, 0.0, {"wear_amount": 0.0, "edge_light": 0.0}],
	"strap": ["fabric", Color(0.17, 0.2, 0.25), 0.9, 0.0, {"wear_amount": 0.0, "edge_light": 0.0, "tile": 0.1}],
	# цвет этих карт уже настоящий
	"solar": ["solar", Color.WHITE, 0.26, 1.0, {"wear_amount": 0.0, "grime": 0.15, "edge_light": 0.0}],
	"soil": ["soil", Color(1.0, 0.92, 0.85), 0.94, 0.0, {"wear_amount": 0.0, "edge_light": 0.0, "grime": 0.0, "relief": 1.6}],
	"sediment": ["soil", Color(1.9, 1.75, 1.5), 0.94, 0.0, {"wear_amount": 0.0, "edge_light": 0.0}],
}

const LIQUIDS := {
	"liquid_idle": [Color(0.2, 0.3, 0.24, 0.6), 0.04],
	"liquid_bio": [Color(0.35, 0.95, 0.4, 0.55), 0.8],
	"liquid_micro": [Color(0.65, 0.35, 1.0, 0.6), 1.0],
	"liquid_cyan": [Color(0.25, 0.85, 1.0, 0.6), 0.9],
	"liquid_pink": [Color(1.0, 0.4, 0.7, 0.6), 0.9],
}

const GUIDES := {
	"bridge": Color(0.35, 0.85, 1.0), "bio": Color(0.4, 1.0, 0.45),
	"tech": Color(1.0, 0.55, 0.12), "micro": Color(0.7, 0.45, 1.0),
}


func _init() -> void:
	for nm: String in PANELS:
		_panel(nm)
	for nm: String in SURFACES:
		_surface(nm)
	for nm: String in LIQUIDS:
		_save(_shader("station_liquid", {"tint": LIQUIDS[nm][0], "energy": LIQUIDS[nm][1], "wear_map": _tex("wear_mask")}), nm)
	_glass()
	_lights()
	_pictures()
	_earth()
	quit()


func _tex(nm: String) -> Texture2D:
	return load(TEX + nm + ".png")


func _shader(file: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + file + ".gdshader")
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m


func _save(m: Material, nm: String) -> void:
	var path := DIR + nm + ".tres"
	m.take_over_path(path)
	var err := ResourceSaver.save(m, path)
	if err != OK:
		push_error("%s: %s" % [path, error_string(err)])
	print(nm)


## Цвет, который после умножения на карту даст в среднем color.
func _tint(color: Color, light: float) -> Color:
	var c := color.srgb_to_linear()
	return Color(c.r / light, c.g / light, c.b / light).linear_to_srgb()


func _maps(prefix: String, color: Color, rough: float) -> Dictionary:
	return {
		"tint": _tint(color, SETS[prefix].light),
		"albedo_map": _tex(prefix + "_albedo"), "normal_map": _tex(prefix + "_normal"), "orm_map": _tex(prefix + "_orm"),
		"wear_map": _tex("wear_mask"),
		"roughness_scale": snappedf(rough / SETS[prefix].rough, 0.01),
	}


func _panel(nm: String) -> void:
	var spec: Array = PANELS[nm]
	var values := _maps(spec[0], spec[1], spec[2])
	values["grid"] = Vector2i(2, 2) if spec[0] == "floor" else Vector2i(4, 2)
	_save(_shader("station_panel", values), "panel_" + nm)


func _surface(nm: String) -> void:
	var spec: Array = SURFACES[nm]
	var values := _maps(spec[0], spec[1], spec[2])
	values["metallic_scale"] = spec[3] if spec.size() > 3 else 0.0
	values["tile"] = SETS[spec[0]].tile
	if spec.size() > 4:
		values.merge(spec[4], true)
	_save(_shader("station_surface", values), nm)


func _glass() -> void:
	_save(_shader("station_glass", {"tint": Color(0.4, 0.55, 0.7, 0.025), "rim_color": Color(0.6, 0.82, 1.0, 0.22), "wear_map": _tex("wear_mask"),
		"scratches": 0.25, "dust": 0.0, "shine": 0.08}), "glass")
	_save(_shader("station_glass", {"tint": Color(0.75, 0.95, 1.0, 0.12), "rim_color": Color(0.8, 0.97, 1.0, 0.6), "wear_map": _tex("wear_mask"),
		"scratches": 0.4, "dust": 0.2}), "glass_tank")


func _lights() -> void:
	var maps := {"emission_map": _tex("light_emission"), "normal_map": _tex("light_normal"), "tile": 0.6}
	_save(_shader("station_light", maps.merged({"tint": Color(1.0, 0.98, 0.94), "energy": 3.4})), "light_panel")
	_save(_shader("station_light", maps.merged({"tint": Color(1.0, 0.16, 0.08), "energy": 3.4})), "light_emergency")
	for accent: String in GUIDES:
		_save(_shader("station_light", {"emission_map": _tex("guide_emission"), "tint": GUIDES[accent], "energy": 1.6,
			"tile": 0.4, "only_top": true}), "guide_" + accent)


## Готовые картинки на брусьях: у BoxMesh развёртка 3 × 2, uv1_scale возвращает грани целую картинку.
func _picture(albedo: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if albedo != "":
		m.albedo_texture = _tex(albedo)
	m.uv1_scale = Vector3(3, 2, 1)
	return m


func _pictures() -> void:
	var photo := _picture("photo_albedo")
	photo.roughness = 0.35
	_save(photo, "photo")

	var warning := _picture("warning_albedo")
	warning.roughness = 0.5
	_save(warning, "warning")

	var display := _picture("")
	display.albedo_color = Color(0.01, 0.03, 0.02)
	display.roughness = 0.2
	display.emission_enabled = true
	display.emission_texture = _tex("screen_bio_emission")
	display.emission_energy_multiplier = 1.5
	_save(display, "screen_bio")

	var leaves := StandardMaterial3D.new()
	leaves.albedo_texture = _tex("leaves_albedo")
	leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaves.alpha_scissor_threshold = 0.45
	leaves.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.normal_enabled = true
	leaves.normal_texture = _tex("leaves_normal")
	leaves.roughness_texture = _tex("leaves_orm")
	leaves.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	leaves.ao_enabled = true
	leaves.ao_texture = _tex("leaves_orm")
	leaves.backlight_enabled = true
	leaves.backlight = Color(0.16, 0.28, 0.05)
	_save(leaves, "leaves")


func _earth() -> void:
	_save(_shader("earth", {"albedo_map": _tex("earth_albedo"), "normal_map": _tex("earth_normal"), "orm_map": _tex("earth_orm"),
		"city_map": _tex("earth_emission"), "cloud_map": _tex("clouds_albedo"), "detail_map": _tex("wear_mask")}), "earth")
	var clouds := _shader("earth_clouds", {"cloud_map": _tex("clouds_albedo"), "normal_map": _tex("clouds_normal"), "detail_map": _tex("wear_mask")})
	_save(clouds, "earth_clouds")
	var air := _shader("earth_air", {"tint": Color(0.3, 0.6, 1.0)})
	air.render_priority = 1
	_save(air, "earth_air")
