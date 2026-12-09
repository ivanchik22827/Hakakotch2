extends Node3D
## One-shot surface pulse. Local +Y is the surface normal.

signal finished

const RING_SHADER := preload("surface.gdshader")
const BODY_COLOR := Color(0.06, 0.73, 0.86, 1.0)
const EDGE_COLOR := Color(0.90, 1.0, 0.80, 1.0)

var _radius := 3.4
var _width := 0.09
var _duration := 1.15
var _expansion := 0.64
var _erosion := 0.91
var _erosion_start := 0.31
var _noise_scale := 8.0
var _body_color := BODY_COLOR
var _edge_color := EDGE_COLOR
var _intensity := 1.0

var _play_on_ready := false
var _elapsed := 0.0
var _surface: MeshInstance3D
var _material: ShaderMaterial


func _ready() -> void:
	if _play_on_ready:
		_begin()
	else:
		_stop()


func setup(recipe: Dictionary) -> void:
	_stop()
	var params: Variant = recipe.get("params")
	var values: Dictionary = params if params is Dictionary else {}
	_radius = _number(values, "radius", 3.4, 0.25, 40.0)
	_width = _number(values, "width", 0.09, 0.025, 0.30)
	_duration = _number(values, "duration", 1.15, 0.16, 8.0)
	_expansion = _number(values, "expansion", 0.64, 0.22, 0.90)
	_erosion = _number(values, "erosion", 0.91, 0.0, 1.0)
	_erosion_start = _number(values, "erosion_start", 0.31, 0.0, 0.85)
	_noise_scale = _number(values, "noise_scale", 8.0, 2.0, 24.0)
	_body_color = _color(values.get("color"), BODY_COLOR)
	_edge_color = _color(values.get("edge_color"), EDGE_COLOR)
	_intensity = _number(values, "intensity", 1.0, 0.0, 3.0)


func play() -> void:
	if is_queued_for_deletion():
		return
	if not is_node_ready():
		_play_on_ready = true
		return
	_begin()


func _begin() -> void:
	_play_on_ready = false
	if _surface == null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(2.0, 2.0)
		_material = ShaderMaterial.new()
		_material.shader = RING_SHADER
		_surface = MeshInstance3D.new()
		_surface.name = "PulseSurface"
		_surface.mesh = plane
		_surface.material_override = _material
		_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_surface, false, Node.INTERNAL_MODE_BACK)

	_surface.scale = Vector3(_radius, 1.0, _radius)
	_surface.position.y = clampf(_radius * 0.005, 0.008, 0.03)
	_material.set_shader_parameter("ring_width", _width)
	_material.set_shader_parameter("expansion", _expansion)
	_material.set_shader_parameter("erosion", _erosion)
	_material.set_shader_parameter("erosion_start", _erosion_start)
	_material.set_shader_parameter("noise_scale", _noise_scale)
	_material.set_shader_parameter("body_color", _body_color)
	_material.set_shader_parameter("edge_color", _edge_color)
	_material.set_shader_parameter("intensity", _intensity)
	_elapsed = 0.0
	_material.set_shader_parameter("phase", 0.0)
	_surface.show()
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		_stop()
		finished.emit()
		return
	_material.set_shader_parameter("phase", _elapsed / _duration)


func _stop() -> void:
	_play_on_ready = false
	set_process(false)
	if _surface != null:
		_surface.hide()


func _number(values: Dictionary, key: String, fallback: float, lower: float, upper: float) -> float:
	var value: Variant = values.get(key)
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), lower, upper)
	return fallback


func _color(value: Variant, fallback: Color) -> Color:
	if value is Color:
		value = [value.r, value.g, value.b, value.a]
	if value is Array and value.size() == 4:
		for component: Variant in value:
			if not (component is float or component is int) or not is_finite(float(component)):
				return fallback
		return Color(clampf(value[0], 0.0, 1.0), clampf(value[1], 0.0, 1.0),
			clampf(value[2], 0.0, 1.0), clampf(value[3], 0.0, 1.0))
	return fallback
