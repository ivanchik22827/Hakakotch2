@tool
extends Node3D

signal finished

const VALUES := preload("res://addons/vfx_forge/effects/recipe_values.gd")
const RIBBON := preload("res://addons/vfx_forge/effects/nature_fx_shared/ribbon.gdshader")
const DROPLET := preload("res://addons/vfx_forge/effects/nature_fx_shared/droplet.gdshader")

var radius: float = 2.0
var height: float = 2.0
var duration: float = 2.0
var tint: Color = Color.WHITE
var foam: Color = Color.WHITE
var samples: Array[Vector4] = []
var age: float = 0.0

var _mesh := ImmediateMesh.new()
var _materials: Dictionary = {}
var _surface_started: bool = false
var _surface_material: ShaderMaterial
var _right := Vector3.RIGHT
var _up := Vector3.UP
var _view := Vector3.BACK
var _playing: bool = false


func _ready() -> void:
	var view_mesh := MeshInstance3D.new()
	view_mesh.mesh = _mesh
	view_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view_mesh)
	set_process(_playing)


func configure(params: Dictionary, dimensions: Vector3, colors: Array[Color], default_count: int) -> void:
	stop()
	radius = VALUES.number(params, "radius", dimensions.x, 0.35, 8.0)
	height = VALUES.number(params, "height", dimensions.y, 0.15, 7.0)
	duration = VALUES.number(params, "duration", dimensions.z, 0.35, 12.0)
	tint = VALUES.rgba(params, "tint", colors[0])
	foam = VALUES.rgba(params, "highlight", colors[1])
	var count := int(VALUES.number(params, "count", default_count, 4, 160))
	var random := RandomNumberGenerator.new()
	random.seed = int(VALUES.number(params, "seed", 17, 0, 99999))
	samples.clear()
	for index in count:
		samples.append(Vector4(random.randf(), random.randf(), random.randf(), random.randf()))


func play() -> void:
	age = 0.0
	_playing = true
	set_process(true)
	_rebuild()


func stop() -> void:
	_playing = false
	set_process(false)
	_mesh.clear_surfaces()


func _process(delta: float) -> void:
	if not _playing:
		return
	age += delta / duration
	if age >= 1.0:
		stop()
		finished.emit()
		return
	_rebuild()


func _rebuild() -> void:
	if is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var inverse := global_basis.inverse()
			_right = (inverse * camera.global_basis.x).normalized()
			_up = (inverse * camera.global_basis.y).normalized()
			_view = (inverse * camera.global_basis.z).normalized()
	_mesh.clear_surfaces()
	_draw_effect()
	_close_surface()


func _draw_effect() -> void:
	pass


func batch(shader: Shader, priority: int = 0) -> ShaderMaterial:
	_close_surface()
	var key := [shader, priority]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = shader
		material.render_priority = priority
		_materials[key] = material
	_surface_material = _materials[key]
	return _surface_material


func _close_surface() -> void:
	if _surface_started:
		_mesh.surface_end()
		_surface_started = false


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, start_color: Color, end_color: Color) -> void:
	# UV.x spans the width. UV.y runs from the start of the segment to its end.
	if not _surface_started:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _surface_material)
		_surface_started = true
	_vertex(a, Vector2(0, 0), start_color)
	_vertex(b, Vector2(1, 0), start_color)
	_vertex(c, Vector2(1, 1), end_color)
	_vertex(a, Vector2(0, 0), start_color)
	_vertex(c, Vector2(1, 1), end_color)
	_vertex(d, Vector2(0, 1), end_color)


func _vertex(point: Vector3, uv: Vector2, color: Color) -> void:
	_mesh.surface_set_uv(uv)
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(point)


func billboard(point: Vector3, half_width: float, half_height: float, color: Color) -> void:
	var x := _right * half_width
	var y := _up * half_height
	quad(point - x + y, point + x + y, point + x - y, point - x - y, color, color)


func streak(from: Vector3, to: Vector3, from_width: float, to_width: float, from_color: Color, to_color: Color) -> void:
	var side := (to - from).cross(_view).normalized()
	quad(from - side * from_width, from + side * from_width,
		to + side * to_width, to - side * to_width, from_color, to_color)


func ring(center: Vector3, size: float, width: float, color: Color, phase: float, coverage: float, wave: float = 0.0) -> void:
	var segments := maxi(4, ceili(44.0 * coverage))
	for i in segments:
		var a := float(i) / segments
		var b := float(i + 1) / segments
		var angle_a := phase + TAU * coverage * a
		var angle_b := phase + TAU * coverage * b
		var axis_a := planar(angle_a)
		var axis_b := planar(angle_b)
		var r_a := size * (1.0 + sin(angle_a * 5.0 + phase) * wave)
		var r_b := size * (1.0 + sin(angle_b * 5.0 + phase) * wave)
		var weight_a := smoothstep(0.0, 0.11, a) * (1.0 - smoothstep(0.81, 1.0, a))
		var weight_b := smoothstep(0.0, 0.11, b) * (1.0 - smoothstep(0.81, 1.0, b))
		quad(center + axis_a * (r_a - width), center + axis_a * (r_a + width),
			center + axis_b * (r_b + width), center + axis_b * (r_b - width),
			fade(color, weight_a), fade(color, weight_b))


static func planar(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


static func fade(color: Color, weight: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * clampf(weight, 0.0, 1.0))


static func envelope(t: float, attack: float, release: float) -> float:
	return smoothstep(0.0, attack, t) * (1.0 - smoothstep(release, 1.0, t))
