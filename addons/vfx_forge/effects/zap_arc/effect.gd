extends Node3D
## Local two-point discharge. Assign start and end before calling play().

signal finished

const ARC_SHADER := preload("arc.gdshader")
const DEFAULT_START := Vector3(-2.0, 0.85, 0.0)
const DEFAULT_END := Vector3(2.0, 1.2, 0.0)
const DEFAULT_COLOR := Color(0.31, 0.69, 1.0, 1.0)
const MAX_PULSES := 6

@export var start: Vector3 = DEFAULT_START
@export var end: Vector3 = DEFAULT_END

var _width := 0.095
var _jaggedness := 0.32
var _smoothing := 0.46
var _branch_count := 3
var _contact_size := 0.39
var _pulse_duration := 0.46
var _leader_fraction := 0.27
var _pulse_count := 2
var _interval := 0.29
var _repeat_strength := 0.43
var _color := DEFAULT_COLOR

var _elapsed := 0.0
var _active_count := 0
var _play_on_ready := false
var _layers: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []


func _ready() -> void:
	if _play_on_ready:
		_begin()
	else:
		_stop()


func setup(recipe: Dictionary) -> void:
	_stop()
	var params: Variant = recipe.get("params")
	var values: Dictionary = params if params is Dictionary else {}
	start = _point(values.get("start"), start)
	end = _point(values.get("end"), end)
	_width = _number(values, "width", 0.095, 0.005, 0.5)
	_jaggedness = _number(values, "jaggedness", 0.32, 0.0, 3.0)
	_smoothing = _number(values, "smoothing", 0.46, 0.0, 1.0)
	_branch_count = roundi(_number(values, "branch_count", 3, 0, 6))
	_contact_size = _number(values, "contact_size", 0.39, 0.02, 2.0)
	_pulse_duration = _number(values, "pulse_duration", 0.46, 0.09, 2.0)
	_leader_fraction = _number(values, "leader_fraction", 0.27, 0.10, 0.65)
	_pulse_count = roundi(_number(values, "pulse_count", 2, 1, MAX_PULSES))
	_interval = _number(values, "interval", 0.29, 0.03, 3.0)
	_repeat_strength = _number(values, "repeat_strength", 0.43, 0.0, 1.0)
	_color = _tint(values.get("color"))


func play() -> void:
	if is_queued_for_deletion():
		return
	if not is_node_ready():
		_play_on_ready = true
		return
	_begin()


func _begin() -> void:
	_play_on_ready = false
	_active_count = 1
	# Stop scheduling pulses once the geometric falloff makes them invisible.
	while _active_count < _pulse_count and pow(_repeat_strength, _active_count) >= 0.004:
		_active_count += 1

	var geometry := _build_arc(_point(start, DEFAULT_START), _point(end, DEFAULT_END))
	for index in _active_count:
		if index == _layers.size():
			var material := ShaderMaterial.new()
			material.shader = ARC_SHADER
			var layer := MeshInstance3D.new()
			layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			layer.material_override = material
			add_child(layer, false, Node.INTERNAL_MODE_BACK)
			_layers.append(layer)
			_materials.append(material)
		_layers[index].mesh = geometry
		_materials[index].set_shader_parameter("tint", _color)
		_materials[index].set_shader_parameter("leader_fraction", _leader_fraction)
		_materials[index].set_shader_parameter("strength", pow(_repeat_strength, index))
	for index in range(_active_count, _layers.size()):
		_layers[index].hide()
		_layers[index].mesh = null
	_elapsed = 0.0
	_draw()
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _pulse_duration + _interval * float(_active_count - 1):
		_stop()
		finished.emit()
		return
	_draw()


func _stop() -> void:
	_play_on_ready = false
	set_process(false)
	for layer in _layers:
		layer.hide()


func _draw() -> void:
	for index in _active_count:
		var phase := (_elapsed - _interval * float(index)) / _pulse_duration
		_layers[index].visible = phase >= 0.0 and phase < 1.0
		if _layers[index].visible:
			_materials[index].set_shader_parameter("phase", phase)


func _build_arc(source: Vector3, target: Vector3) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var distance := source.distance_to(target)
	var axis := source.direction_to(target) if distance > 0.0001 else Vector3.RIGHT
	var reference := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
	var side := axis.cross(reference).normalized()
	var up := side.cross(axis).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7327
	if distance > 0.0001:
		var reach := minf(_jaggedness, distance * 0.25)
		var path := _channel(source, target, side, up, reach, rng)
		_ribbon(surface, path, side, _width, 0.0, Color(0.0, 0.0, 0.0, 1.0))
		if _branch_count > 0 and reach > 0.0001:
			_branches(surface, path, axis, side, up, distance, reach, rng)
		_contact(surface, target, axis, side, up, true, rng)
	_contact(surface, source, -axis, side, up, false, rng)
	return surface.commit()


func _channel(source: Vector3, target: Vector3, side: Vector3, up: Vector3,
		reach: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var knots := PackedVector3Array([source])
	var segment_count := clampi(ceili(source.distance_to(target) * 2.6), 7, 22)
	for index in range(1, segment_count):
		var t := float(index) / float(segment_count)
		var envelope := sin(PI * t)
		var weave := 0.52 * sin(TAU * t * 1.35) + rng.randf_range(-0.55, 0.55)
		var lift := 0.48 * sin(TAU * t * 0.82 + 0.4) + rng.randf_range(-0.48, 0.48)
		knots.append(source.lerp(target, t) + (side * weave + up * lift) * reach * envelope)
	knots.append(target)
	var path := PackedVector3Array()
	var last := knots.size() - 1
	for index in last:
		var current := knots[index]
		var next := knots[index + 1]
		for step in 3:
			var t := float(step) / 3.0
			var curve := current.cubic_interpolate(next, knots[maxi(index - 1, 0)],
				knots[mini(index + 2, last)], t)
			path.append(current.lerp(next, t).lerp(curve, _smoothing))
	path.append(target)
	return path


func _branches(surface: SurfaceTool, path: PackedVector3Array, axis: Vector3, side: Vector3,
		up: Vector3, distance: float, reach: float, rng: RandomNumberGenerator) -> void:
	var stroke := Color(1.0 / 3.0, 0.0, 0.0, 0.82)
	for index in _branch_count:
		var anchor := roundi(lerpf(0.19, 0.75, (float(index) + 0.5) / _branch_count) * (path.size() - 1))
		var origin := path[anchor]
		var angle := float(index) * 2.4 + rng.randf_range(-0.35, 0.35)
		var outward := side * cos(angle) + up * sin(angle)
		var drift := axis * distance * rng.randf_range(0.06, 0.15)
		var fork := outward * minf(reach * rng.randf_range(1.3, 2.45), distance * 0.34)
		var path_points := PackedVector3Array([
			origin,
			origin + drift * 0.33 + fork * 0.25,
			origin + drift * 0.70 + fork * 0.61 + up * reach * rng.randf_range(-0.32, 0.32),
			origin + drift + fork,
		])
		_ribbon(surface, path_points, axis.cross(outward), minf(_width * 0.47, distance * 0.08), 0.91, stroke)


func _contact(surface: SurfaceTool, at: Vector3, outward: Vector3, side: Vector3, up: Vector3,
		receiver: bool, rng: RandomNumberGenerator) -> void:
	var mark := 1.0 if receiver else 0.0
	var flare := Color(2.0 / 3.0, mark, 0.0, 1.0)
	var radius := _contact_size * (1.15 if receiver else 0.9)
	_quad(surface, at, side * radius, up * radius, flare)
	_quad(surface, at, outward * radius, up * radius, flare)
	_quad(surface, at, outward * radius, side * radius, flare)
	var count := 7 if receiver else 5
	for index in count:
		var angle := TAU * (float(index) / count + rng.randf_range(-0.035, 0.035))
		var radial := side * cos(angle) + up * sin(angle)
		var drift := radius * (radial * rng.randf_range(0.60, 1.25) + outward * rng.randf_range(-0.20, 0.37))
		var path := PackedVector3Array([
			at + drift * 0.15,
			at + drift * 0.48 + up * radius * rng.randf_range(-0.23, 0.23),
			at + drift,
		])
		var stroke := Color(1.0, mark, rng.randf_range(0.0, 1.0), 0.82)
		_ribbon(surface, path, radial.cross(outward), minf(_width * 0.28, radius * 0.08), 0.84, stroke)


func _ribbon(surface: SurfaceTool, points: PackedVector3Array, guide: Vector3,
		half_width: float, taper: float, stroke: Color) -> void:
	var last := points.size() - 1
	var previous_offset := Vector3.ZERO
	for plane in 2:
		for index in points.size():
			var t := float(index) / float(last)
			var tangent := points[maxi(index - 1, 0)].direction_to(points[mini(index + 1, last)])
			var across := guide - tangent * guide.dot(tangent)
			if across.length_squared() < 0.0001:
				var fallback := Vector3.UP if absf(tangent.y) < 0.95 else Vector3.RIGHT
				across = tangent.cross(fallback)
			across = across.normalized()
			if plane == 1:
				across = tangent.cross(across)
			var offset := across * half_width * (1.0 - taper * t)
			if index > 0:
				var previous := points[index - 1]
				var current := points[index]
				var u := float(index - 1) / float(last)
				_face(surface, previous - previous_offset, previous + previous_offset,
					current + offset, current - offset, u, t, stroke)
			previous_offset = offset


func _quad(surface: SurfaceTool, at: Vector3, across: Vector3, up: Vector3, color: Color) -> void:
	_face(surface, at - across - up, at - across + up, at + across + up, at + across - up, 0.0, 1.0, color)


func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		u0: float, u1: float, color: Color) -> void:
	_vertex(surface, a, Vector2(u0, 0.0), color)
	_vertex(surface, b, Vector2(u0, 1.0), color)
	_vertex(surface, c, Vector2(u1, 1.0), color)
	_vertex(surface, a, Vector2(u0, 0.0), color)
	_vertex(surface, c, Vector2(u1, 1.0), color)
	_vertex(surface, d, Vector2(u1, 0.0), color)


func _vertex(surface: SurfaceTool, position: Vector3, uv: Vector2, stroke: Color) -> void:
	surface.set_color(stroke)
	surface.set_uv(uv)
	surface.add_vertex(position)


func _number(values: Dictionary, key: String, fallback: float, lower: float, upper: float) -> float:
	var value: Variant = values.get(key)
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), lower, upper)
	return fallback


func _components(value: Variant, size: int) -> bool:
	if not value is Array or value.size() != size:
		return false
	for component: Variant in value:
		if not (component is float or component is int) or not is_finite(float(component)):
			return false
	return true


func _point(value: Variant, fallback: Vector3) -> Vector3:
	var point := fallback
	if value is Vector3 and value.is_finite():
		point = value
	elif _components(value, 3):
		# Clamp as floats before constructing a Vector3 on builds with single-precision vectors.
		point = Vector3(clampf(value[0], -1000.0, 1000.0), clampf(value[1], -1000.0, 1000.0),
			clampf(value[2], -1000.0, 1000.0))
	return point.clamp(Vector3.ONE * -1000.0, Vector3.ONE * 1000.0) if point.is_finite() else Vector3.ZERO


func _tint(value: Variant) -> Color:
	if value is Color:
		value = [value.r, value.g, value.b, value.a]
	if _components(value, 4):
		return Color(clampf(value[0], 0.0, 1.0), clampf(value[1], 0.0, 1.0),
			clampf(value[2], 0.0, 1.0), clampf(value[3], 0.0, 1.0))
	return DEFAULT_COLOR
