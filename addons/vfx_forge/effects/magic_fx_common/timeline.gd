@tool
extends Node3D

signal finished

const Values := preload("res://addons/vfx_forge/effects/recipe_values.gd")
const Palette := preload("ribbon.gdshader")

var radius: float
var height: float
var duration: float
var primary: Color
var accent: Color

var _mesh := ImmediateMesh.new()
var _ribbon_material: ShaderMaterial
var _elapsed := 0.0
var _configured := false
var _play_on_ready := false
var _has_geometry := false


func _ready() -> void:
	if _play_on_ready:
		play()
	else:
		stop()


func setup(recipe: Dictionary) -> void:
	stop()
	_configure(Values.params(recipe))
	_configured = true


func play() -> void:
	if not is_node_ready():
		_play_on_ready = true
		return
	if not _configured:
		setup({})
	if _ribbon_material == null:
		var visuals := MeshInstance3D.new()
		visuals.name = "AnimatedGeometry"
		visuals.mesh = _mesh
		visuals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(visuals)
		_ribbon_material = ShaderMaterial.new()
		_ribbon_material.shader = Palette
		_build()
	_elapsed = 0.0
	show()
	_render(0.0)
	set_process(true)


func stop() -> void:
	_play_on_ready = false
	set_process(false)
	hide()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= duration:
		stop()
		finished.emit()
		return
	_render(_elapsed / duration)


func _render(t: float) -> void:
	_mesh.clear_surfaces()
	_has_geometry = false
	_pose(t)
	if _has_geometry:
		_mesh.surface_end()


func _configure(_params: Dictionary) -> void:
	pass


func _build() -> void:
	pass


func _pose(_t: float) -> void:
	pass


func polar(angle: float, distance: float, altitude: float) -> Vector3:
	return Vector3(cos(angle) * distance, altitude, sin(angle) * distance)


func tone(base: Color, opacity: float) -> Color:
	return Color(base.r, base.g, base.b, clampf(base.a * opacity, 0.0, 1.0))


func pulse(t: float, attack: float, release: float) -> float:
	return smoothstep(0.0, attack, t) * (1.0 - smoothstep(release, 1.0, t))


func band(a: Vector3, b: Vector3, side_a: Vector3, side_b: Vector3, ca: Color, cb: Color) -> void:
	if maxf(ca.a, cb.a) < 0.003:
		return
	if not _has_geometry:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _ribbon_material)
		_has_geometry = true
	var ea := tone(ca, 0.0)
	var eb := tone(cb, 0.0)
	_triangle(a - side_a, b - side_b, a, ea, eb, ca)
	_triangle(a, b - side_b, b, ca, eb, cb)
	_triangle(a, b, b + side_b, ca, cb, eb)
	_triangle(a, b + side_b, a + side_a, ca, eb, ea)


func stroke(a: Vector3, b: Vector3, normal: Vector3, width: float, color: Color) -> void:
	var side := normal.cross(b - a).normalized() * width
	band(a, b, side, side, color, color)


func arc(distance: float, altitude: float, start: float, sweep: float, width: float, color: Color) -> void:
	if distance <= 0.0 or color.a < 0.003:
		return
	var steps := maxi(3, ceili(absf(sweep) * 8.0))
	for i in steps:
		var angle_a := start + sweep * float(i) / steps
		var angle_b := start + sweep * float(i + 1) / steps
		band(polar(angle_a, distance, altitude), polar(angle_b, distance, altitude),
			polar(angle_a, width, 0.0), polar(angle_b, width, 0.0), color, color)


func kite(center: Vector3, long_axis: Vector3, short_axis: Vector3, color: Color) -> void:
	var tip := tone(color, 0.0)
	band(center - long_axis, center, Vector3.ZERO, short_axis, tip, color)
	band(center, center + long_axis, short_axis, Vector3.ZERO, color, tip)


func _triangle(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_mesh.surface_set_color(ca)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(cb)
	_mesh.surface_add_vertex(b)
	_mesh.surface_set_color(cc)
	_mesh.surface_add_vertex(c)
