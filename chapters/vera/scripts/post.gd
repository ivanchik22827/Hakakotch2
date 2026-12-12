extends CanvasLayer
## Постобработка главы: «веки» при пробуждении (слой 43) и разрушение
## симуляции — глитч + ASCII (слой 45). Параметры 0..1:
## intensity — доля ASCII (1 — только символы), glitch, dissolve.

const AsciiShader := preload("res://chapters/vera/shaders/ascii_glitch.gdshader")
const EyesShader := preload("res://chapters/vera/shaders/eyes.gdshader")
const RuptureShader := preload("res://chapters/vera/shaders/rupture_glitch.gdshader")
const CinematicShader := preload("res://chapters/vera/shaders/cinematic_grade.gdshader")
const GlyphAtlas := preload("res://chapters/intro/belarusian_glyphs.png")

var intensity := 0.0:
	set(v):
		intensity = clampf(v, 0.0, 1.0)
		_sync()
var glitch := 0.0:
	set(v):
		glitch = clampf(v, 0.0, 1.0)
		_sync()
var dissolve := 0.0:
	set(v):
		dissolve = clampf(v, 0.0, 1.0)
		_sync()
var freeze := false:
	set(v):
		freeze = v
		_sync()
var eyes_open := 1.0:
	set(v):
		eyes_open = clampf(v, 0.0, 1.0)
		_sync_eyes()
var eyes_blur := 0.0:
	set(v):
		eyes_blur = clampf(v, 0.0, 1.0)
		_sync_eyes()
var eyes_lids := true:
	set(v):
		eyes_lids = v
		_sync_eyes()
var eyes_enabled := false:
	set(v):
		eyes_enabled = v
		_sync_eyes()

## Кинематографичная стилизация: тише, холоднее, с лёгкой виньеткой.
## Всё можно крутить на узле Post, а cinematic_enabled выключает слой целиком.
@export_group("Cinematic Grade")
@export var cinematic_enabled := true:
	set(v):
		cinematic_enabled = v
		_sync_cinematic()
@export_range(0.0, 1.0, 0.01) var cinematic_strength := 0.85:
	set(v):
		cinematic_strength = v
		_sync_cinematic()
@export_range(0.0, 1.5, 0.01) var cinematic_saturation := 0.85:
	set(v):
		cinematic_saturation = v
		_sync_cinematic()
@export_range(0.5, 1.5, 0.01) var cinematic_contrast := 1.04:
	set(v):
		cinematic_contrast = v
		_sync_cinematic()
@export_range(0.0, 0.1, 0.001) var cinematic_lift := 0.015:
	set(v):
		cinematic_lift = v
		_sync_cinematic()
@export_range(0.0, 1.0, 0.01) var cinematic_coolness := 0.5:
	set(v):
		cinematic_coolness = v
		_sync_cinematic()
@export_range(0.0, 1.0, 0.01) var cinematic_vignette := 0.12:
	set(v):
		cinematic_vignette = v
		_sync_cinematic()
@export_range(0.0, 0.05, 0.001) var cinematic_grain := 0.006:
	set(v):
		cinematic_grain = v
		_sync_cinematic()

## Помехи пыток — те же, что в главе Евфросинии (копия шейдера, слой 46).
## rupture_intensity / rupture / rupture_break — 0..1, как у _set_glitch там.
var rupture_intensity := 0.0:
	set(v):
		rupture_intensity = clampf(v, 0.0, 1.0)
		_sync_rupture()
var rupture := 0.0:
	set(v):
		rupture = clampf(v, 0.0, 1.0)
		_sync_rupture()
var rupture_break := 0.0:
	set(v):
		rupture_break = clampf(v, 0.0, 1.0)
		_sync_rupture()

var _ascii: ColorRect
var _ascii_mat: ShaderMaterial
var _cinematic_layer: CanvasLayer
var _cinematic: ColorRect
var _cinematic_mat: ShaderMaterial
var _rupt_layer: CanvasLayer
var _rupt: ColorRect
var _rupt_mat: ShaderMaterial
var _pulse_tw: Tween
var _pulse := 0.0:
	set(v):
		_pulse = v
		if _rupt_mat:
			_rupt_mat.set_shader_parameter("pulse", v)
var _eyes_layer: CanvasLayer
var _eyes: ColorRect
var _eyes_mat: ShaderMaterial


func _ready() -> void:
	layer = 45
	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(bb)
	_ascii = ColorRect.new()
	_ascii.name = "Ascii"
	_ascii.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ascii.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ascii_mat = ShaderMaterial.new()
	_ascii_mat.shader = AsciiShader
	_ascii.material = _ascii_mat
	add_child(_ascii)
	_eyes_layer = CanvasLayer.new()
	_eyes_layer.layer = 43
	add_child(_eyes_layer)
	_eyes = ColorRect.new()
	_eyes.name = "Eyes"
	_eyes.set_anchors_preset(Control.PRESET_FULL_RECT)
	_eyes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyes_mat = ShaderMaterial.new()
	_eyes_mat.shader = EyesShader
	_eyes.material = _eyes_mat
	_eyes_layer.add_child(_eyes)
	_rupt_layer = CanvasLayer.new()
	_rupt_layer.layer = 46
	add_child(_rupt_layer)
	var bb2 := BackBufferCopy.new()
	bb2.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_rupt_layer.add_child(bb2)
	_rupt = ColorRect.new()
	_rupt.name = "Rupture"
	_rupt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rupt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rupt_mat = ShaderMaterial.new()
	_rupt_mat.shader = RuptureShader
	_rupt_mat.set_shader_parameter("glyph_atlas", GlyphAtlas)
	_rupt.material = _rupt_mat
	_rupt_layer.add_child(_rupt)

	_cinematic_layer = CanvasLayer.new()
	_cinematic_layer.name = "CinematicGrade"
	_cinematic_layer.layer = 42
	add_child(_cinematic_layer)
	var bb_grade := BackBufferCopy.new()
	bb_grade.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_cinematic_layer.add_child(bb_grade)
	_cinematic = ColorRect.new()
	_cinematic.name = "Grade"
	_cinematic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinematic_mat = ShaderMaterial.new()
	_cinematic_mat.shader = CinematicShader
	_cinematic.material = _cinematic_mat
	_cinematic_layer.add_child(_cinematic)

	_sync()
	_sync_eyes()
	_sync_rupture()
	_sync_cinematic()


func _sync_cinematic() -> void:
	if _cinematic_mat == null:
		return
	_cinematic_mat.set_shader_parameter("strength", cinematic_strength)
	_cinematic_mat.set_shader_parameter("saturation", cinematic_saturation)
	_cinematic_mat.set_shader_parameter("contrast", cinematic_contrast)
	_cinematic_mat.set_shader_parameter("lift", cinematic_lift)
	_cinematic_mat.set_shader_parameter("coolness", cinematic_coolness)
	_cinematic_mat.set_shader_parameter("vignette", cinematic_vignette)
	_cinematic_mat.set_shader_parameter("grain", cinematic_grain)
	_cinematic_layer.visible = cinematic_enabled
	_cinematic.visible = cinematic_enabled


func _sync_rupture() -> void:
	if _rupt_mat == null:
		return
	_rupt_mat.set_shader_parameter("intensity", rupture_intensity)
	_rupt_mat.set_shader_parameter("rupture", rupture)
	_rupt_mat.set_shader_parameter("break_lvl", rupture_break)
	_rupt.visible = rupture_intensity > 0.001 or rupture > 0.001 or rupture_break > 0.001 \
		or _pulse > 0.001


## Одновременно задать все три уровня помех (как _set_glitch у Евфросинии).
func set_rupture(i: float, r: float, b := -1.0) -> void:
	rupture_intensity = i
	rupture = r
	if b >= 0.0:
		rupture_break = b


## Короткий всплеск помех (ударная волна + разрывы строк).
func pulse_rupture(strength := 1.0, dur := 0.32) -> void:
	if _rupt_mat == null:
		return
	if _pulse_tw:
		_pulse_tw.kill()
	_pulse = strength
	_rupt.visible = true
	_pulse_tw = create_tween()
	_pulse_tw.tween_property(self, "_pulse", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse_tw.tween_callback(_sync_rupture)


## Финальная стадия помех достигнута (экран целиком ушёл в символы).
func is_full_rupture() -> bool:
	return _rupt != null and _rupt.visible and rupture >= 0.999


func _sync() -> void:
	if _ascii_mat == null:
		return
	_ascii_mat.set_shader_parameter("intensity", intensity)
	_ascii_mat.set_shader_parameter("glitch", glitch)
	_ascii_mat.set_shader_parameter("dissolve", dissolve)
	_ascii_mat.set_shader_parameter("freeze", 1.0 if freeze else 0.0)
	_ascii.visible = intensity > 0.001 or glitch > 0.001 or dissolve > 0.001


func _sync_eyes() -> void:
	if _eyes_mat == null:
		return
	_eyes_mat.set_shader_parameter("open", eyes_open)
	_eyes_mat.set_shader_parameter("blur", eyes_blur)
	_eyes_mat.set_shader_parameter("lids", 1.0 if eyes_lids else 0.0)
	_eyes.visible = eyes_enabled


func is_full_ascii() -> bool:
	return _ascii.visible and intensity >= 0.999
