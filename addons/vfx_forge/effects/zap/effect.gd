extends Node3D

signal finished

const RecipeValues = preload("../recipe_values.gd")
const FilamentMesh = preload("../filament_mesh.gd")
const FILAMENT_SHADER = preload("../filament.gdshader")

var _start := Vector3(0.0, 0.85, 0.0)
var _end := Vector3(4.2, 1.25, 0.0)
var _pulse_count := 1
var _interval := 0.16
var _second_strength := 0.48
var _pulse_duration := 0.17
var _width := 0.09
var _jaggedness := 0.26
var _tint := Color(0.32, 0.76, 1.0, 1.0)

var _playing := false
var _elapsed := 0.0
var _distance := 0.0
var _axis := Vector3.RIGHT
var _across := Vector3.FORWARD
var _up := Vector3.UP
var _sides: Array[Vector3] = []
var _instance: MeshInstance3D
var _filaments := FilamentMesh.new()
var _material := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _seed := 0


func _ready() -> void:
	set_process(_playing)


func setup(recipe: Dictionary) -> void:
	_stop()
	var values := RecipeValues.params(recipe)
	_start = RecipeValues.vector(values, "start", Vector3(0.0, 0.85, 0.0))
	_end = RecipeValues.vector(values, "end", Vector3(4.2, 1.25, 0.0))
	_pulse_count = roundi(RecipeValues.number(values, "pulse_count", 1, 1, 6))
	_interval = RecipeValues.number(values, "interval", 0.16, 0.03, 2.0)
	_second_strength = RecipeValues.number(values, "second_strength", 0.48, 0.0, 1.0)
	_pulse_duration = RecipeValues.number(values, "pulse_duration", 0.17, 0.06, 1.2)
	_width = RecipeValues.number(values, "width", 0.09, 0.005, 0.5)
	_jaggedness = RecipeValues.number(values, "jaggedness", 0.26, 0.0, 3.0)
	_tint = RecipeValues.rgba(values, "color", Color(0.32, 0.76, 1.0, 1.0))


func play() -> void:
	if _instance == null:
		_build_visuals()
	_rng.randomize()
	_seed = int(_rng.randi())
	_distance = _start.distance_to(_end)
	_axis = _start.direction_to(_end) if _distance > 0.0001 else Vector3.RIGHT
	var reference := Vector3.UP if absf(_axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	_across = _axis.cross(reference).normalized()
	_up = _across.cross(_axis).normalized()
	_sides = [_across, _up]
	_material.set_shader_parameter("tint", _tint)
	_elapsed = 0.0
	_playing = true
	_draw()
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _interval * float(_pulse_count - 1) + _pulse_duration:
		_stop()
		finished.emit()
		return
	_draw()


func _stop() -> void:
	_playing = false
	set_process(false)
	_filaments.clear_surfaces()


func _build_visuals() -> void:
	_material.shader = FILAMENT_SHADER
	_instance = MeshInstance3D.new()
	_instance.mesh = _filaments
	_instance.material_override = _material
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_instance, false, Node.INTERNAL_MODE_BACK)


func _draw() -> void:
	_filaments.clear_surfaces()
	for index: int in _pulse_count:
		var age := _elapsed - _interval * float(index)
		var strength := 1.0 if index == 0 else pow(_second_strength, float(index))
		if age < 0.0 or age >= _pulse_duration or strength <= 0.001:
			continue
		var life := age / _pulse_duration
		var flicker := 0.90 + 0.10 * cos(age * 151.0 + float(index))
		var opacity := strength * (1.0 - smoothstep(0.20, 1.0, life)) * flicker
		if opacity <= 0.004:
			continue
		if _distance > 0.0001:
			_draw_arc(index, age, life, strength, opacity)
		_draw_electrodes(index, life, strength, opacity)
	_filaments.flush()


func _draw_arc(index: int, age: float, life: float, strength: float, opacity: float) -> void:
	# Re-seed the current arc topology at 32 Hz. The endpoint sparks keep their own trajectories.
	_rng.seed = _seed + index * 3079 + floori(age * 32.0) * 83
	var segment_count := clampi(ceili(_distance * 5.0), 9, 34)
	var points := PackedVector3Array()
	var jitter := minf(_jaggedness, _distance * 0.24) * (0.78 + 0.22 * strength)
	for vertex: int in range(segment_count + 1):
		var t := float(vertex) / float(segment_count)
		var position_on_axis := _start.lerp(_end, t)
		if vertex > 0 and vertex < segment_count:
			var envelope := pow(sin(PI * t), 0.55)
			var weave := 0.38 * sin(t * TAU * 1.36 + float(index) * 1.7)
			position_on_axis += (_across * (weave + _rng.randf_range(-0.92, 0.92))
				+ _up * _rng.randf_range(-0.80, 0.80)) * jitter * envelope
		points.append(position_on_axis)

	var arrival := lerpf(0.48, 1.0, smoothstep(0.0, 0.105, life))
	var conductor := _leading_path(points, arrival)
	var thickness := _width * lerpf(0.38, 1.0, sqrt(strength)) * lerpf(1.12, 0.32, life)
	_filaments.path(conductor, thickness, opacity, 1.0, _axis, _sides)
	if jitter <= 0.001:
		return
	for branch_index: int in 3:
		var anchor := roundi(float(segment_count) * (0.27 + float(branch_index) * 0.20))
		if float(anchor) / float(segment_count) >= arrival:
			continue
		var root := points[anchor]
		var radial := (_across * signf(_rng.randf_range(-1.0, 1.0)) + _up * _rng.randf_range(-0.85, 0.85)).normalized()
		var reach := jitter * _rng.randf_range(0.9, 2.0)
		var advance := _distance * _rng.randf_range(0.06, 0.13)
		var fork := PackedVector3Array([
			root,
			root + _axis * advance * 0.37 + radial * reach * 0.48,
			root + _axis * advance * 0.70 + radial * reach * 0.36,
			root + _axis * advance + radial * reach,
		])
		_filaments.path(fork, thickness * 0.59, opacity * 0.56, 0.24, _axis, _sides, 0.88)


func _leading_path(points: PackedVector3Array, fraction: float) -> PackedVector3Array:
	var position_on_path := fraction * float(points.size() - 1)
	var last := floori(position_on_path)
	var visible_points := points.slice(0, last + 1)
	var remainder := position_on_path - float(last)
	if remainder > 0.0001 and last + 1 < points.size():
		visible_points.append(points[last].lerp(points[last + 1], remainder))
	return visible_points


func _draw_electrodes(index: int, life: float, strength: float, opacity: float) -> void:
	_rng.seed = _seed + index * 4187 + 227
	var flash_size := maxf(_width * 3.0, minf(_jaggedness * 0.75, 0.42))
	var spread := flash_size * lerpf(0.52, 1.0, sqrt(strength))
	for endpoint: int in 2:
		var local_life := life - 0.105 * float(endpoint)
		var electrode := _start if endpoint == 0 else _end
		if local_life < 0.0 or (endpoint == 1 and _distance <= 0.0001):
			continue
		for spark_index: int in (5 if endpoint == 0 else 8):
			var turn := TAU * (float(spark_index) / 8.0 + _rng.randf_range(-0.03, 0.03))
			var radial := _across * cos(turn) + _up * sin(turn)
			var outward := -1.0 if endpoint == 0 else 1.0
			var direction := (radial + _axis * outward * _rng.randf_range(0.18, 1.04)).normalized()
			var reach := spread * _rng.randf_range(0.54, 1.34)
			var head := electrode + direction * reach * lerpf(0.50, 1.85, local_life)
			var tail := electrode + direction * reach * maxf(0.0, local_life * 2.0 - 0.25)
			var side := direction.cross(_axis).normalized()
			var sides: Array[Vector3] = [side, direction.cross(side)]
			var alpha := opacity * (1.0 - smoothstep(0.12, 0.61, local_life))
			_filaments.path(PackedVector3Array([tail, head]), _width * 0.63, alpha, 0.65, direction, sides, 0.91)