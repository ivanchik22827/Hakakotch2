extends Node3D
## Ground-origin burst on the local XZ plane. One clock controls every layer.

signal finished

const Values := preload("../recipe_values.gd")
const VolumeShader := preload("volume.gdshader")
const WaveShader := preload("wave.gdshader")
const VOLUME_HEIGHT := 2.07
const LOBE_COUNT := 8

class Fragment:
	var node: MeshInstance3D
	var velocity: Vector3
	var spin: Vector3
	var size: float
	var delay: float
	var lifetime: float
	var spark: bool

var _duration := 2.2
var _size := 1.0
var _core_size := 1.0
var _wave_radius := 1.0
var _rock_size := 1.0
var _style := 0.58
var _fire_color := Color(1.0, 0.28, 0.035)
var _smoke_color := Color(0.26, 0.24, 0.28)
var _flash_curve: Variant
var _flame_gradient: Variant
var _elapsed := 0.0
var _pending_play := false
var _visuals: Node3D
var _volume: ShaderMaterial
var _wave: ShaderMaterial
var _wave_mesh: MeshInstance3D
var _core_mesh: MeshInstance3D
var _light: OmniLight3D
var _spark_material: StandardMaterial3D
var _fragments: Array[Fragment] = []
var _lobes := PackedVector4Array()


func _ready() -> void:
	if _pending_play:
		play()
	else:
		set_process(false)


func setup(recipe: Dictionary) -> void:
	_pending_play = false
	_stop()
	var values := Values.params(recipe)
	_duration = Values.number(values, "duration", 2.2, 0.5, 10.0)
	_size = Values.number(values, "scale", 1.0, 0.1, 10.0)
	_core_size = Values.number(values, "core_size", _size, 0.1, 10.0)
	_wave_radius = Values.number(values, "shockwave_radius", _size, 0.1, 10.0)
	_rock_size = Values.number(values, "rock_size", _size, 0.1, 10.0)
	_style = Values.number(values, "stylization", 0.58, 0.0, 1.0)
	_fire_color = Values.rgba(values, "fire_color", Color(1.0, 0.28, 0.035))
	_smoke_color = Values.rgba(values, "smoke_color", Color(0.26, 0.24, 0.28))
	_flash_curve = values.get("flash_intensity")
	_flame_gradient = values.get("flame_gradient")


func play() -> void:
	if not is_node_ready():
		_pending_play = true
		return
	_pending_play = false
	if _visuals == null:
		_build()
	_visuals.scale = Vector3.ONE * _size
	_core_mesh.scale = Vector3.ONE * (_core_size / _size)
	_wave_mesh.scale = Vector3.ONE * (_wave_radius / _size)
	_volume.set_shader_parameter("smoke_color", _smoke_color)
	_volume.set_shader_parameter("stylization", _style)
	_wave.set_shader_parameter("fire_color", _fire_color)
	_wave.set_shader_parameter("stylization", _style)
	_light.light_color = _fire_color.lerp(Color.WHITE, 0.45)
	_light.omni_range = 4.0 * _core_size
	_spark_material.albedo_color = _fire_color.lerp(Color.WHITE, 0.55)
	_spark_material.emission = _fire_color
	_elapsed = 0.0
	_sample(0.0)
	_visuals.show()
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		_stop()
		finished.emit()
		return
	_sample(_elapsed / _duration)


func _stop() -> void:
	set_process(false)
	if _visuals != null:
		_visuals.hide()


func _sample(phase: float) -> void:
	var opening := 1.0 - exp(-10.0 * phase)
	var rise := smoothstep(0.0, 0.72, phase)
	var rolling := smoothstep(0.10, 0.75, phase)
	for index in LOBE_COUNT:
		var n := float(index)
		var angle := n * 2.39996 + 0.44 * rolling
		var reach := (0.38 + 0.27 * fmod(n * 1.71, 4.0)) * opening
		var height := 0.31 + (0.11 + 0.17 * fmod(n * 1.38, 4.0)) * opening + (0.48 + 0.59 * fmod(n * 0.73, 2.0)) * rise
		var radius := (0.18 + 0.61 * opening + 0.18 * rolling) * (0.78 + 0.11 * fmod(n * 1.37, 4.0))
		_lobes[index] = Vector4(cos(angle) * reach, height, sin(angle) * reach, radius)
	var flash := clampf(Values.sample_curve(_flash_curve, phase, exp(-59.0 * phase)), 0.0, 1.0)
	var flame_color := Values.sample_gradient(_flame_gradient, phase, _fire_color)
	_volume.set_shader_parameter("flash_intensity", flash)
	_volume.set_shader_parameter("fire_color", flame_color)
	_volume.set_shader_parameter("phase", phase)
	_volume.set_shader_parameter("lobes", _lobes)

	_wave_mesh.visible = phase < 0.43
	_wave.set_shader_parameter("phase", phase)
	_light.light_energy = 4.0 * pow(flash, 0.6) * _fire_color.a
	_light.visible = _light.light_energy > 0.01
	for fragment in _fragments:
		_sample_fragment(fragment, phase)


func _sample_fragment(fragment: Fragment, phase: float) -> void:
	# Simulate in normalized time so changing duration retimes all trajectories.
	var age := (phase - fragment.delay) * 2.2
	fragment.node.visible = age >= 0.0 and age < fragment.lifetime
	if not fragment.node.visible:
		return
	var velocity := fragment.velocity
	var gravity := 9.0
	var landing := (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * gravity * 0.22)) / gravity
	var airborne := minf(age, landing)
	var after_impact := maxf(0.0, age - landing)
	var travel := airborne + 0.15 * (1.0 - exp(-after_impact * 6.0))
	var height := 0.22 + velocity.y * airborne - 0.5 * gravity * airborne * airborne
	height += maxf(0.0, 0.25 * velocity.y * after_impact - 0.5 * gravity * after_impact * after_impact)
	fragment.node.position = Vector3(velocity.x * travel, maxf(fragment.size * 0.45, height), velocity.z * travel)
	var size := fragment.size * (_rock_size / _size if not fragment.spark else 1.0) * (1.0 - smoothstep(fragment.lifetime * 0.74, fragment.lifetime, age))
	if fragment.spark:
		var tangent := Vector3(velocity.x, velocity.y - gravity * age, velocity.z).normalized()
		fragment.node.basis = Basis.looking_at(tangent).scaled_local(Vector3(size, size, size * (8.0 + _style * 7.0)))
	else:
		fragment.node.rotation = fragment.spin * (airborne + after_impact * 0.24)
		fragment.node.scale = Vector3(size * 1.65, size * 0.72, size)


func _build() -> void:
	_visuals = Node3D.new()
	_visuals.name = "Burst"
	add_child(_visuals)
	_lobes.resize(LOBE_COUNT)
	_volume = ShaderMaterial.new()
	_volume.shader = VolumeShader
	var box := BoxMesh.new()
	box.size = Vector3(5.6, VOLUME_HEIGHT * 2.0, 5.6)
	_core_mesh = _mesh("RollingFireAndSmoke", box, _volume)
	_core_mesh.position.y = VOLUME_HEIGHT

	_wave = ShaderMaterial.new()
	_wave.shader = WaveShader
	var plane := PlaneMesh.new()
	plane.size = Vector2(11.0, 11.0)
	_wave_mesh = _mesh("PressureFront", plane, _wave)
	_wave_mesh.position.y = 0.035

	_light = OmniLight3D.new()
	_light.position.y = 0.48
	_visuals.add_child(_light)
	_build_fragments()


func _build_fragments() -> void:
	var rock_material := StandardMaterial3D.new()
	rock_material.albedo_color = Color(0.24, 0.18, 0.15)
	rock_material.roughness = 0.96
	var rock := PrismMesh.new()
	rock.left_to_right = 0.29
	_spark_material = StandardMaterial3D.new()
	_spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_material.emission_enabled = true
	var ember := BoxMesh.new()
	var random := RandomNumberGenerator.new()
	random.seed = 17831
	for index in 54:
		var fragment := Fragment.new()
		fragment.spark = index >= 17
		var angle := random.randf_range(0.0, TAU)
		var speed := random.randf_range(2.1, 6.0) if fragment.spark else random.randf_range(1.0, 3.7)
		fragment.velocity = Vector3(cos(angle) * speed, random.randf_range(1.2, 4.5), sin(angle) * speed)
		fragment.spin = Vector3(random.randf_range(4.0, 11.0), random.randf_range(-10.0, 9.0), random.randf_range(-8.0, 5.0))
		fragment.size = random.randf_range(0.017, 0.042) if fragment.spark else random.randf_range(0.08, 0.23)
		fragment.delay = random.randf_range(0.013, 0.085)
		fragment.lifetime = random.randf_range(0.23, 0.65) if fragment.spark else random.randf_range(1.0, 1.86)
		fragment.node = _mesh("Ember" if fragment.spark else "Shale",
			ember if fragment.spark else rock, _spark_material if fragment.spark else rock_material)
		_fragments.append(fragment)


func _mesh(node_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visuals.add_child(instance, true)
	return instance
