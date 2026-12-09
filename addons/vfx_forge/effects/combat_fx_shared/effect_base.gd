@tool
extends Node3D

signal finished

const Values = preload("../recipe_values.gd")

var _tint := Color.WHITE
var _duration := 1.0
var _elapsed := 0.0
var _pending := false
var _instance: MeshInstance3D
var _mesh := ImmediateMesh.new()
var _ink := StandardMaterial3D.new()
var _glow := StandardMaterial3D.new()
var _positions := PackedVector3Array()
var _colors := PackedColorArray()
var _facing := Vector3.BACK


func _ready() -> void:
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink.vertex_color_use_as_albedo = true
	_ink.vertex_color_is_srgb = true
	_glow = _ink.duplicate()
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.render_priority = 1
	_instance = MeshInstance3D.new()
	_instance.name = "CombatGeometry"
	_instance.mesh = _mesh
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_instance, false, Node.INTERNAL_MODE_BACK)
	set_process(false)
	if _pending:
		play()


func setup(recipe: Dictionary) -> void:
	stop()
	_configure(Values.params(recipe))


func play() -> void:
	if not is_node_ready():
		_pending = true
		return
	_pending = false
	_elapsed = 0.0
	set_process(true)
	_render()


func stop() -> void:
	_pending = false
	set_process(false)
	_mesh.clear_surfaces()


func get_duration() -> float:
	return _duration


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		stop()
		finished.emit()
		return
	_render()


func _configure(_values: Dictionary) -> void:
	pass


func _draw(_seconds: float, _age: float) -> void:
	pass


func _render() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_facing = (global_transform.basis.inverse() * camera.global_basis.z).normalized()
	_mesh.clear_surfaces()
	_draw(_elapsed, _elapsed / _duration)
	_flush(_glow)


func _flush(material: Material) -> void:
	if _positions.is_empty():
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for index in _positions.size():
		_mesh.surface_set_color(_colors[index])
		_mesh.surface_add_vertex(_positions[index])
	_mesh.surface_end()
	_positions.clear()
	_colors.clear()


func _rgba(tint: Color, alpha: float) -> Color:
	return Color(tint, clampf(alpha, 0.0, 1.0) * tint.a)


func _core(tint: Color) -> Color:
	return tint.lerp(Color(Color.WHITE, tint.a), 0.84)


func _triangle(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_positions.append(a)
	_positions.append(b)
	_positions.append(c)
	_colors.append(ca)
	_colors.append(cb)
	_colors.append(cc)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_triangle(a, b, c, ca, cb, cc)
	_triangle(a, c, d, ca, cc, cd)


func _along(a: Vector3, b: Vector3, wa: float, wb: float, tint: Color, aa: float, ab: float) -> void:
	var tangent := (b - a).normalized()
	if tangent == Vector3.ZERO or maxf(aa, ab) < 0.006:
		return
	var side := tangent.cross(_facing).normalized()
	if side.length_squared() < 0.1:
		side = tangent.cross(Vector3.UP if absf(tangent.y) < 0.9 else Vector3.RIGHT).normalized()
	var ca := _rgba(tint, aa)
	var cb := _rgba(tint, ab)
	var edge := _rgba(tint, 0.0)
	_quad(a, b, b + side * wb, a + side * wa, ca, cb, edge, edge)
	_quad(a - side * wa, b - side * wb, b, a, edge, edge, cb, ca)


func _wire(a: Vector3, b: Vector3, wa: float, wb: float, alpha: float, tint: Color) -> void:
	_along(a, b, wa * 3.5, wb * 3.5, tint, alpha * 0.18, alpha * 0.18)
	_along(a, b, wa, wb, _core(tint), alpha, alpha)


func _disc(center: Vector3, axis_x: Vector3, axis_y: Vector3, tint: Color, alpha: float) -> void:
	if alpha < 0.006:
		return
	var inner := _rgba(tint, alpha)
	var outer := _rgba(tint, 0.0)
	for index in 16:
		var angle := TAU * index / 16.0
		var next := angle + TAU / 16.0
		var a := center + axis_x * cos(angle) + axis_y * sin(angle)
		var b := center + axis_x * cos(next) + axis_y * sin(next)
		_triangle(center, a, b, inner, outer, outer)


func _axes(axis: Vector3) -> Basis:
	var z := axis.normalized()
	if z == Vector3.ZERO:
		z = Vector3.BACK
	var reference := Vector3.UP if absf(z.y) < 0.91 else Vector3.RIGHT
	var x := reference.cross(z).normalized()
	return Basis(x, z.cross(x), z)


func _flare(at: Vector3, size: float, alpha: float, tint: Color) -> void:
	var axes := _axes(_facing)
	_disc(at, axes.x * size, axes.y * size, tint, alpha * 0.48)
	_disc(at, axes.x * size * 0.42, axes.y * size * 0.42, _core(tint), alpha)
	_along(at - axes.x * size, at, 0.0, size * 0.055, _core(tint), 0.0, alpha)
	_along(at, at + axes.x * size, size * 0.055, 0.0, _core(tint), alpha, 0.0)
	_along(at - axes.y * size * 0.68, at, 0.0, size * 0.045, _core(tint), 0.0, alpha)
	_along(at, at + axes.y * size * 0.68, size * 0.045, 0.0, _core(tint), alpha, 0.0)


func _ring(at: Vector3, axes: Basis, radius: float, width: float, tint: Color, alpha: float, gap: float = 0.0) -> void:
	if radius <= 0.0 or alpha < 0.006:
		return
	var edge := _rgba(tint, 0.0)
	var crest := _rgba(tint, alpha)
	for index in 48:
		var a := TAU * index / 48.0 + gap
		var b := a + TAU / 48.0 - gap * 2.0
		var ray_a := axes.x * cos(a) + axes.y * sin(a)
		var ray_b := axes.x * cos(b) + axes.y * sin(b)
		var inner := maxf(radius - width, 0.0)
		_quad(at + ray_a * inner, at + ray_b * inner, at + ray_b * radius,
			at + ray_a * radius, edge, edge, crest, crest)
		_quad(at + ray_a * radius, at + ray_b * radius, at + ray_b * (radius + width),
			at + ray_a * (radius + width), crest, crest, edge, edge)


func _noise(index: int) -> float:
	return fposmod(sin(float(index) * 12.9898 + 0.78) * 43758.5453, 1.0)
