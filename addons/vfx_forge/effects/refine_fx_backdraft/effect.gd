@tool
extends "res://addons/vfx_forge/effects/refine_fx_common/playback.gd"

const Pressure := preload("pressure.gdshader")
const FIRE := Color(1.0, 0.34, 0.08)
const SMOKE := Color(0.36, 0.27, 0.24)
const BILLOW_COUNT := 10
const TONGUE_COUNT := 6

var _radius := 2.65
var _height := 3.25
var _drift := 0.31
var _tint := FIRE
var _smoke_tint := SMOKE
var _seed := 576
var _ember_count := 22
var _flash: MeshInstance3D
var _pressure: ShaderMaterial
var _tongues: Array[MeshInstance3D] = []
var _billows: Array[MeshInstance3D] = []
var _embers: Array[Ember] = []


class Ember:
	var node: MeshInstance3D
	var ray: Vector3
	var lag: float
	var life: float
	var size: float


func _configure(values: Dictionary) -> void:
	duration = Values.number(values, "duration", 1.64, 0.35, 7.0)
	_radius = Values.number(values, "radius", 2.65, 0.45, 14.0)
	_height = Values.number(values, "height", 3.25, 0.6, 16.0)
	_drift = Values.number(values, "lean", 0.31, -0.65, 0.65)
	_tint = Values.rgba(values, "fire_color", FIRE)
	_smoke_tint = Values.rgba(values, "smoke_color", SMOKE)
	_ember_count = int(Values.number(values, "ember_count", 22, 0, 48))
	_seed = int(Values.number(values, "seed", 576, 0, 65535))


func _build() -> void:
	_tongues.clear()
	_billows.clear()
	_embers.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * _radius * 2.04
	_pressure = shader_material(Pressure, {"tint": _tint})
	make_mesh(plane, _pressure).position.y = 0.023
	_flash = card(0, _tint)
	_flash.sorting_offset = 0.2
	for index in range(BILLOW_COUNT):
		var tint := _smoke_tint.lerp(_tint, 0.10 if index < 4 else 0.0)
		_billows.append(card(1, tint, rng.randf_range(0.0, 24.0)))
	for index in range(TONGUE_COUNT):
		var tint := _tint.lerp(Color(1.0, 0.63, 0.18, _tint.a), 0.29 + 0.20 * sin(index * 1.93))
		var tongue := card(2, tint, rng.randf_range(0.0, 18.0))
		tongue.sorting_offset = 0.08
		_tongues.append(tongue)

	var mesh := PrismMesh.new()
	mesh.left_to_right = 0.32
	var ember_material := StandardMaterial3D.new()
	ember_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_material.albedo_color = _tint.lerp(Color(1.0, 0.79, 0.41, _tint.a), 0.52)
	for index in range(_ember_count):
		var angle := index * 2.39996 + rng.randf_range(-0.20, 0.20)
		var reach := _radius * rng.randf_range(0.33, 0.94)
		var ember := Ember.new()
		ember.node = make_mesh(mesh, ember_material)
		ember.ray = Vector3(cos(angle) * reach, _height * rng.randf_range(0.15, 0.72), sin(angle) * reach)
		ember.lag = rng.randf_range(0.021, 0.17)
		ember.life = rng.randf_range(0.36, 0.63)
		ember.size = _radius * rng.randf_range(0.009, 0.026)
		_embers.append(ember)


func _sample(phase: float) -> void:
	var flash := fade(phase, Vector2(0.0, 0.018), Vector2(0.04, 0.135))
	sample_card(_flash, Vector3.UP * _height * 0.12, Vector2(_radius * 0.61, _height * 0.25),
		phase, flash * 1.30)
	_pressure.set_shader_parameter("age", eased(phase * 2.7))
	_pressure.set_shader_parameter("power", fade(phase, Vector2(0.01, 0.055), Vector2(0.17, 0.42)))

	for index in range(_billows.size()):
		var age := clampf((phase - 0.10 - float(index) * 0.032) / 0.59, 0.0, 1.0)
		var roll := index * 2.39996 + age * 1.13
		var bulge := _radius * (0.13 + 0.35 * age) * (0.61 + 0.39 * sin(index * 2.4))
		var neck := 0.22 + float(index) * 0.028 + age * (0.66 - float(index) * 0.019)
		var at := Vector3(cos(roll) * bulge + _drift * _height * age * age, _height * neck, sin(roll) * bulge)
		var radii := Vector2(_radius * 0.45, _height * 0.27) * (0.64 + age * 0.75)
		var opacity := fade(age, Vector2(0.0, 0.22), Vector2(0.51, 1.0)) * (0.85 - float(index) * 0.032)
		sample_card(_billows[index], at, radii, age, opacity)

	for index in range(_tongues.size()):
		var age := clampf((phase - 0.016 - 0.013 * index) / (0.47 - index * 0.023), 0.0, 1.0)
		var angle := index * 2.39996
		var reach := _radius * (0.08 + 0.37 * age) * (0.32 + 0.14 * index)
		var tall := (1.0 - index * 0.10) * (0.29 + 0.57 * eased(age))
		var at := Vector3(cos(angle) * reach + _height * _drift * age * 0.39,
			_height * (0.40 * tall + age * 0.23), sin(angle) * reach)
		var radii := Vector2(_radius * (0.45 - index * 0.035), _height * 0.61 * tall)
		var opacity := fade(age, Vector2(0.0, 0.10), Vector2(0.37, 1.0))
		sample_card(_tongues[index], at, radii, age, opacity)

	for ember: Ember in _embers:
		var age := clampf((phase - ember.lag) / ember.life, 0.0, 1.0)
		ember.node.visible = phase > ember.lag and age < 1.0 and _tint.a > 0.0
		if ember.node.visible:
			var radial := 1.0 - pow(1.0 - age, 2.0)
			var travel := Vector3(ember.ray.x * radial, ember.ray.y * (0.17 + age * (3.5 - 3.2 * age)), ember.ray.z * radial)
			var tangent := Vector3(2.0 * ember.ray.x * (1.0 - age), ember.ray.y * (3.5 - 6.4 * age),
				2.0 * ember.ray.z * (1.0 - age)).normalized()
			var up := Vector3.UP if absf(tangent.y) < 0.95 else Vector3.RIGHT
			var size := ember.size * (1.0 - smoothstep(0.43, 1.0, age))
			ember.node.position = travel
			ember.node.basis = Basis.looking_at(tangent, up).scaled_local(Vector3(size, size, size * lerpf(7.0, 1.5, age)))
