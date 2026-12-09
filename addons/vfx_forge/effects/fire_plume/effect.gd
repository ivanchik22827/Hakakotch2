extends Node3D
## A finite, local +Y plume. One clock drives every phase and resets on replay.

signal finished

const Values := preload("../recipe_values.gd")
const Volume := preload("plume.gdshader")
const VOLUME_CENTER := 1.75

var _duration := 2.6
var _size := 1.0
var _style := 0.42
var _smoke := 0.88
var _fire_color := Color(1.0, 0.32, 0.065)
var _smoke_color := Color(0.33, 0.30, 0.29)
var _elapsed := 0.0
var _pending_play := false
var _proxy: MeshInstance3D
var _material: ShaderMaterial


func _ready() -> void:
	if _pending_play:
		play()
	else:
		set_process(false)


func setup(recipe: Dictionary) -> void:
	_pending_play = false
	_stop()
	var values := Values.params(recipe)
	_duration = Values.number(values, "duration", 2.6, 0.5, 10.0)
	_size = Values.number(values, "scale", 1.0, 0.1, 10.0)
	_style = Values.number(values, "stylization", 0.42, 0.0, 1.0)
	_smoke = Values.number(values, "smoke_density", 0.88, 0.0, 1.5)
	_fire_color = Values.rgba(values, "fire_color", Color(1.0, 0.32, 0.065))
	_smoke_color = Values.rgba(values, "smoke_color", Color(0.33, 0.30, 0.29))


func play() -> void:
	if not is_node_ready():
		_pending_play = true
		return
	_pending_play = false
	if _proxy == null:
		_build_volume()
	_proxy.scale = Vector3.ONE * _size
	_proxy.position.y = VOLUME_CENTER * _size
	_material.set_shader_parameter("stylization", _style)
	_material.set_shader_parameter("smoke_density", _smoke)
	_material.set_shader_parameter("fire_color", _fire_color)
	_material.set_shader_parameter("smoke_color", _smoke_color)
	_elapsed = 0.0
	_material.set_shader_parameter("phase", 0.0)
	_proxy.show()
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		_stop()
		finished.emit()
		return
	_material.set_shader_parameter("phase", _elapsed / _duration)


func _stop() -> void:
	set_process(false)
	if _proxy != null:
		_proxy.hide()


func _build_volume() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(3.0, VOLUME_CENTER * 2.0, 3.0)
	_material = ShaderMaterial.new()
	_material.shader = Volume
	_proxy = MeshInstance3D.new()
	_proxy.name = "PlumeVolume"
	_proxy.mesh = box
	_proxy.material_override = _material
	_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_proxy)
