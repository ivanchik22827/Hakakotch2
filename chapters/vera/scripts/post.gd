extends CanvasLayer
## Постобработка главы: «веки» при пробуждении (слой 43) и разрушение
## симуляции — глитч + ASCII (слой 45). Параметры 0..1:
## intensity — доля ASCII (1 — только символы), glitch, dissolve.

const AsciiShader := preload("res://chapters/vera/shaders/ascii_glitch.gdshader")
const EyesShader := preload("res://chapters/vera/shaders/eyes.gdshader")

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
var eyes_enabled := false:
	set(v):
		eyes_enabled = v
		_sync_eyes()

var _ascii: ColorRect
var _ascii_mat: ShaderMaterial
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
	_sync()
	_sync_eyes()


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
	_eyes.visible = eyes_enabled


func is_full_ascii() -> bool:
	return _ascii.visible and intensity >= 0.999
