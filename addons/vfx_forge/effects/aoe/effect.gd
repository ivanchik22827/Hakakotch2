extends Node3D

signal finished

const RecipeValues = preload("../recipe_values.gd")
const FilamentMesh = preload("../filament_mesh.gd")
const FILAMENT_SHADER = preload("../filament.gdshader")
const FLOOR_SHADER = preload("floor.gdshader")
const CURTAIN_SHADER = preload("curtain.gdshader")

var _radius := 3.6
var _duration := 0.84
var _charge_fraction := 0.28
var _height := 1.25
var _spark_count := 28
var _tint := Color(1.0, 0.31, 0.075, 0.95)

var _playing := false
var _elapsed := 0.0
var _floor: MeshInstance3D
var _curtain: MeshInstance3D
var _filaments := FilamentMesh.new()
var _floor_material := ShaderMaterial.new()
var _curtain_material := ShaderMaterial.new()
var _spark_material := ShaderMaterial.new()
var _rays := PackedVector3Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_process(_playing)


func setup(recipe: Dictionary) -> void:
	_stop()
	var values := RecipeValues.params(recipe)
	_radius = RecipeValues.number(values, "radius", 3.6, 0.25, 50.0)
	_duration = RecipeValues.number(values, "duration", 0.84, 0.2, 8.0)
	_charge_fraction = RecipeValues.number(values, "charge_fraction", 0.28, 0.12, 0.70)
	_height = RecipeValues.number(values, "height", 1.25, 0.05, 20.0)
	_spark_count = roundi(RecipeValues.number(values, "spark_count", 28, 0, 64))
	_tint = RecipeValues.rgba(values, "color", Color(1.0, 0.31, 0.075, 0.95))


func play() -> void:
	if _floor == null:
		_build_visuals()
	_elapsed = 0.0
	_playing = true
	_floor.show()
	_floor.scale = Vector3(_radius * 2.16, 1.0, _radius * 2.16)
	_floor_material.set_shader_parameter("tint", _tint)
	_floor_material.set_shader_parameter("charge_fraction", _charge_fraction)
	_curtain_material.set_shader_parameter("tint", _tint)
	_spark_material.set_shader_parameter("tint", _tint)
	_build_rays()
	_draw(0.0)
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		_stop()
		finished.emit()
		return
	_draw(_elapsed / _duration)


func _stop() -> void:
	_playing = false
	set_process(false)
	_filaments.clear_surfaces()
	if _floor != null:
		_floor.hide()
		_curtain.hide()


func _build_visuals() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE
	_floor_material.shader = FLOOR_SHADER
	_floor = _add_mesh(floor_mesh, _floor_material)
	_floor.position.y = 0.021

	var curtain_mesh := CylinderMesh.new()
	curtain_mesh.top_radius = 1.0
	curtain_mesh.bottom_radius = 1.0
	curtain_mesh.height = 1.0
	curtain_mesh.radial_segments = 72
	curtain_mesh.rings = 1
	curtain_mesh.cap_top = false
	curtain_mesh.cap_bottom = false
	_curtain_material.shader = CURTAIN_SHADER
	_curtain = _add_mesh(curtain_mesh, _curtain_material)

	_spark_material.shader = FILAMENT_SHADER
	_add_mesh(_filaments, _spark_material)


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance, false, Node.INTERNAL_MODE_BACK)
	return instance


func _build_rays() -> void:
	_rng.randomize()
	_rays.resize(_spark_count)
	for index: int in _spark_count:
		var turn := (float(index) + _rng.randf_range(0.04, 0.96)) / float(_spark_count)
		var angle := turn * TAU
		var reach := _rng.randf_range(0.42, 1.0)
		_rays[index] = Vector3(cos(angle) * reach, _rng.randf_range(0.24, 1.08), sin(angle) * reach)


func _draw(phase: float) -> void:
	_floor_material.set_shader_parameter("phase", phase)
	var impact := clampf((phase - _charge_fraction) / (1.0 - _charge_fraction), 0.0, 1.0)
	_curtain.visible = impact > 0.0 and impact < 0.7
	_filaments.clear_surfaces()
	if _curtain.visible:
		var reach := _radius * lerpf(0.10, 0.98, 1.0 - pow(1.0 - impact, 4.0))
		var rise := _height * (0.12 + 0.88 * sin(minf(impact * 2.0, 1.0) * PI * 0.5))
		_curtain.scale = Vector3(reach, rise, reach)
		_curtain.position.y = 0.022 + rise * 0.5
		_curtain_material.set_shader_parameter("progress", impact)

	if impact <= 0.0 or impact >= 0.87 or _rays.is_empty():
		return
	for index: int in _rays.size():
		var ray := _rays[index]
		var age := impact / lerpf(0.88, 1.0, ray.y)
		var head := _spark_point(ray, age)
		var tail := _spark_point(ray, maxf(0.0, age - 0.10))
		var axial := tail.direction_to(head)
		var side := Vector3(-ray.z, 0.0, ray.x).normalized()
		var sides: Array[Vector3] = [side, axial.cross(side)]
		var opacity := (1.0 - smoothstep(0.27, 0.96, age)) * smoothstep(0.0, 0.05, impact)
		var width := clampf(_radius * 0.014, 0.009, 0.11) * (1.0 - impact * 0.42)
		_filaments.path(PackedVector3Array([head, tail]), width, opacity, 0.75, axial, sides, 0.83)
	_filaments.flush()


func _spark_point(ray: Vector3, age: float) -> Vector3:
	var radial := _radius * (0.10 + 0.92 * (1.0 - pow(maxf(1.0 - age, 0.0), 2.8)))
	var lift := _height * ray.y * maxf(0.0, age * (3.35 - 3.65 * age))
	return Vector3(ray.x * radial, 0.035 + lift, ray.z * radial)