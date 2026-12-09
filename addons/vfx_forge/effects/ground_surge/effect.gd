extends Node3D
## Adapted from the approved Ground Impact Sol. The local XZ plane is the surface.

signal finished

const SOL_DURATION := 2.65
const SOL_RELIEF := 0.49
const SOL_GOLD := Color(1.0, 0.65, 0.25)
const SOL_SHALE := Color(0.255, 0.206, 0.152)
const SOL_SILT := Color(0.73, 0.50, 0.25)
const WAVE := preload("ground_wave.gdshader")
const SHALE := preload("shale.gdshader")
const SILT := preload("silt.gdshader")

class Pillar:
	var node: MeshInstance3D
	var direction: Vector3
	var distance: float
	var dimensions: Vector3
	var lean: float
	var starts: float
	var rise_time: float
	var settles: float
	var yaw: float

class Grain:
	var node: MeshInstance3D
	var origin: Vector3
	var velocity: Vector3
	var starts: float
	var lifetime: float
	var gravity: float
	var size: float
	var spark: bool
	var spin: Vector3

class Puff:
	var node: MeshInstance3D
	var origin: Vector3
	var drift: Vector3
	var starts: float
	var lifetime: float
	var size: float
	var lift: float
	var aspect: float
	var opacity: float
	var roll: float

var _radius := 3.0
var _height := 1.47
var _duration := SOL_DURATION
var _gold := SOL_GOLD
var _shale := SOL_SHALE
var _silt := SOL_SILT
var _wave_intensity := 1.0
var _dust_density := 1.0
var _elapsed := 0.0
var _time := 0.0
var _play_on_ready: bool = false
var _rng := RandomNumberGenerator.new()
var _wave: MeshInstance3D
var _light: OmniLight3D
var _wave_material: ShaderMaterial
var _stone_material: ShaderMaterial
var _silt_material: ShaderMaterial
var _ember_material: StandardMaterial3D
var _pillars: Array[Pillar] = []
var _grains: Array[Grain] = []
var _puffs: Array[Puff] = []

func _ready() -> void:
	if _play_on_ready:
		_start()
	else:
		_stop()


func setup(recipe: Dictionary) -> void:
	_stop()
	var params: Variant = recipe.get("params")
	var values: Dictionary = params if params is Dictionary else {}
	_radius = _number(values, "radius", 3.0, 0.25, 30.0)
	_height = _number(values, "height", 1.47, 0.05, 15.0)
	_duration = _number(values, "duration", SOL_DURATION, 0.3, 8.0)
	_gold = _color(values.get("wave_color"), SOL_GOLD)
	_shale = _color(values.get("stone_color"), SOL_SHALE)
	_silt = _color(values.get("dust_color"), SOL_SILT)
	_wave_intensity = _number(values, "wave_intensity", 1.0, 0.0, 2.5)
	_dust_density = _number(values, "dust_density", 1.0, 0.0, 2.0)


func play() -> void:
	if is_queued_for_deletion():
		return
	if not is_node_ready():
		_play_on_ready = true
		return
	_start()


func _start() -> void:
	_play_on_ready = false
	if _wave == null:
		_build()
	_apply_style()
	_elapsed = 0.0
	_time = 0.0
	visible = true
	_update_visuals()
	set_process(true)


func _stop() -> void:
	_play_on_ready = false
	set_process(false)
	visible = false


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		_stop()
		finished.emit()
		return
	# All layers follow the same authored timeline when the duration changes.
	_time = _elapsed / _duration * SOL_DURATION
	_update_visuals()


func _apply_style() -> void:
	var gold := _palette_gain(_gold, SOL_GOLD)
	_wave_material.set_shader_parameter("palette_gain", gold)
	_wave_material.set_shader_parameter("intensity", _wave_intensity)
	_wave.visible = _wave_intensity > 0.0
	_stone_material.set_shader_parameter("palette_gain", _palette_gain(_shale, SOL_SHALE))
	_stone_material.set_shader_parameter("heat_gain", gold * _wave_intensity)
	_silt_material.set_shader_parameter("palette_gain", _palette_gain(_silt, SOL_SILT))
	_light.light_color = _tinted(Color(1.0, 0.66, 0.31), gold).clamp()
	_ember_material.albedo_color = _tinted(Color(1.0, 0.76, 0.34), gold).clamp()
	_ember_material.emission = _tinted(Color(1.0, 0.63, 0.21), gold).clamp()
	_ember_material.emission_energy_multiplier = 1.6 * _wave_intensity


func _palette_gain(color: Color, reference: Color) -> Vector3:
	return Vector3(color.r / reference.r, color.g / reference.g, color.b / reference.b)


func _tinted(color: Color, gain: Vector3) -> Color:
	return Color(color.r * gain.x, color.g * gain.y, color.b * gain.z)


func _number(values: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var value: Variant = values.get(key)
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), low, high)
	return fallback


func _color(value: Variant, fallback: Color) -> Color:
	if value is Color and Vector3(value.r, value.g, value.b).is_finite():
		return value.clamp()
	if value is Array and value.size() == 4:
		for component: Variant in value:
			if not (component is float or component is int) or not is_finite(float(component)):
				return fallback
		return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3])).clamp()
	return fallback


func _build() -> void:
	_rng.seed = 49531
	_wave_material = _material(WAVE)
	_wave_material.render_priority = -4
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	_wave = _mesh_node(plane, _wave_material)
	_wave.name = "GoldenWave"

	_light = OmniLight3D.new()
	_light.name = "AmberBounce"
	_light.omni_attenuation = 1.45
	_light.light_specular = 0.20
	add_child(_light, false, Node.INTERNAL_MODE_BACK)

	_stone_material = _material(SHALE)
	_silt_material = _material(SILT)
	var silt_quad := QuadMesh.new()
	_ember_material = StandardMaterial3D.new()
	_ember_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ember_material.emission_enabled = true
	var ember_mesh := SphereMesh.new()
	ember_mesh.radial_segments = 6
	ember_mesh.rings = 3
	var stone_shapes: Array[ArrayMesh] = [_make_stone(4), _make_stone(5), _make_stone(5)]

	# Four broken wedges leave an open center, as in the original silhouette.
	for group in 4:
		var angle := 0.35 + group * TAU / 4.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var base_delay: float = [0.16, 0.225, 0.195, 0.265][group]
		for member in 4:
			var pillar := Pillar.new()
			var edge_angle: float = angle + [-0.18, 0.12, -0.32, 0.25][member] + _rng.randf_range(-0.065, 0.065)
			var height: float = [0.49, 0.355, 0.245, 0.165][member] * _rng.randf_range(0.83, 1.20)
			var width: float = [0.153, 0.12, 0.10, 0.082][member] * _rng.randf_range(0.83, 1.16)
			pillar.node = _mesh_node(stone_shapes[(group + member) % stone_shapes.size()], _stone_material, true)
			pillar.direction = Vector3(cos(edge_angle), 0.0, sin(edge_angle))
			pillar.distance = [0.46, 0.63, 0.33, 0.74][member] + _rng.randf_range(-0.05, 0.05)
			pillar.dimensions = Vector3(width, height, width * _rng.randf_range(0.61, 1.05))
			pillar.starts = base_delay + member * 0.046 + _rng.randf_range(-0.014, 0.019)
			pillar.rise_time = _rng.randf_range(0.235, 0.34)
			pillar.settles = _rng.randf_range(1.34, 1.55) + 0.032 * member
			pillar.lean = _rng.randf_range(0.09, 0.26)
			pillar.yaw = _rng.randf_range(-PI, PI)
			_pillars.append(pillar)
			for chip in 2:
				var chip_node := _mesh_node(stone_shapes[(group + chip) % stone_shapes.size()], _stone_material)
				_add_grain(chip_node, pillar.direction, pillar.distance, pillar.starts + 0.06 * chip, false)
		_add_puff(silt_quad, direction, 0.43, base_delay + 0.055, 1.46, 0.26, 0.39, 0.95, 0.77)
		_add_puff(silt_quad, direction, 0.56, base_delay + 0.16, 1.19, 0.21, 0.12, 2.0, 0.63)
		_add_puff(silt_quad, direction, 0.59, 1.53 + 0.064 * group, 0.96, 0.21, 0.065, 2.4, 0.58)
	for i in 14:
		var angle := TAU * i / 14.0 + _rng.randf_range(-0.13, 0.13)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		_add_puff(silt_quad, direction, _rng.randf_range(0.64, 0.86),
			_rng.randf_range(0.13, 0.36), _rng.randf_range(1.20, 1.86),
			_rng.randf_range(0.16, 0.25), _rng.randf_range(0.025, 0.125), 1.8, _rng.randf_range(0.45, 0.62))
	for i in 36:
		var angle := TAU * i / 36.0 + _rng.randf_range(-0.12, 0.12)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		_add_grain(_mesh_node(ember_mesh, _ember_material), direction, _rng.randf_range(0.18, 0.86),
			_rng.randf_range(0.07, 0.55), true)

func _add_grain(node: MeshInstance3D, direction: Vector3, distance: float, starts: float, spark: bool) -> void:
	var grain := Grain.new()
	grain.node = node
	grain.spark = spark
	grain.starts = starts
	grain.origin = direction * distance + Vector3.UP * 0.018
	var tangent := Vector3.UP.cross(direction)
	grain.velocity = direction * _rng.randf_range(0.18, 0.55) + tangent * _rng.randf_range(-0.26, 0.26)
	grain.velocity.y = _rng.randf_range(0.45, 1.10) if spark else _rng.randf_range(0.84, 1.62)
	grain.gravity = _rng.randf_range(1.02, 1.66) if spark else _rng.randf_range(3.15, 4.30)
	var landing := (grain.velocity.y + sqrt(grain.velocity.y * grain.velocity.y
		+ 2.0 * grain.gravity * grain.origin.y)) / grain.gravity
	grain.lifetime = minf(landing, _rng.randf_range(0.48, 1.45)) if spark else landing
	grain.size = _rng.randf_range(0.009, 0.024) if spark else _rng.randf_range(0.028, 0.076)
	grain.spin = Vector3(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
	_grains.append(grain)

func _add_puff(mesh: Mesh, direction: Vector3, distance: float,
		starts: float, lifetime: float, size: float, lift: float, aspect: float, opacity: float) -> void:
	var puff := Puff.new()
	puff.node = _mesh_node(mesh, _silt_material)
	puff.node.set_instance_shader_parameter("seed", _rng.randf())
	puff.origin = direction * distance + Vector3.UP * 0.035
	puff.drift = direction * _rng.randf_range(0.085, 0.20) + Vector3.UP.cross(direction) * _rng.randf_range(-0.11, 0.11)
	puff.starts = starts
	puff.lifetime = lifetime
	puff.size = size
	puff.lift = lift
	puff.aspect = aspect
	puff.opacity = opacity
	puff.roll = _rng.randf_range(-0.33, 0.33)
	_puffs.append(puff)

func _update_visuals() -> void:
	var extent := _radius
	var relief := _height / (extent * SOL_RELIEF)
	var heat := smoothstep(0.0, 0.075, _time) * (1.0 - smoothstep(0.36, 1.75, _time))
	var transform_basis := global_transform.basis
	var normal := transform_basis.z.cross(transform_basis.x).normalized()
	var plane := Vector4(normal.x, normal.y, normal.z, -normal.dot(global_position))
	var world_extent := extent * absf(transform_basis.y.dot(normal))
	_stone_material.set_shader_parameter("surface_plane", plane)
	_silt_material.set_shader_parameter("surface_plane", plane)
	_silt_material.set_shader_parameter("floor_feather", world_extent * 0.037)
	_stone_material.set_shader_parameter("heat", heat)
	_stone_material.set_shader_parameter("radius", world_extent)
	_wave.position.y = maxf(0.012, extent * 0.011)
	_wave.scale = Vector3.ONE * extent
	_wave_material.set_shader_parameter("age", _time)
	_light.position.y = 0.38 * extent
	_light.omni_range = extent * 1.35
	_light.light_energy = heat * 2.25 * _wave_intensity

	for pillar in _pillars:
		_update_pillar(pillar, extent, relief)
	for grain in _grains:
		_update_grain(grain, extent)

	var camera := get_viewport().get_camera_3d()
	var billboard := Basis.IDENTITY
	if camera:
		billboard = transform_basis.orthonormalized().inverse() * camera.global_basis.orthonormalized()
	for puff in _puffs:
		_update_puff(puff, extent, heat, billboard)

func _update_pillar(pillar: Pillar, extent: float, relief: float) -> void:
	var rise := clampf((_time - pillar.starts) / pillar.rise_time, 0.0, 1.0)
	var sink := smoothstep(pillar.settles, pillar.settles + 0.66, _time)
	pillar.node.visible = rise > 0.0 and sink < 1.0
	if not pillar.node.visible:
		return
	var heave := 1.0 - pow(1.0 - rise, 2.65)
	var rebound := sin((rise - 0.65) * PI / 0.35) * 0.055 * smoothstep(0.65, 0.82, rise)
	var shift := pillar.distance + 0.052 * heave + 0.046 * sink
	var dimensions := pillar.dimensions * Vector3(1.0, relief, 1.0)
	var y := dimensions.y * (heave + rebound - 1.0 - 1.15 * sink) - 0.026
	var lean_axis := Vector3.UP.cross(pillar.direction)
	var tilt := pillar.lean * (0.45 + heave * 0.55 + sink * 2.3)
	var pose := Basis(lean_axis, tilt) * Basis(Vector3.UP, pillar.yaw)
	pillar.node.transform = Transform3D(pose.scaled_local(dimensions * extent),
		(pillar.direction * shift + Vector3.UP * y) * extent)

func _update_grain(grain: Grain, extent: float) -> void:
	var t := _time - grain.starts
	var progress := t / grain.lifetime
	grain.node.visible = progress > 0.0 and progress < 1.0 and (not grain.spark or _wave_intensity > 0.0)
	if not grain.node.visible:
		return
	var point := grain.origin + grain.velocity * t
	point.y -= 0.5 * grain.gravity * t * t
	var size := grain.size * extent * smoothstep(0.0, 0.07, progress)
	var pose := Basis.from_euler(grain.spin * t)
	var dimensions := Vector3(0.8, 1.4, 0.75) * size
	if grain.spark:
		var speed := grain.velocity - Vector3.UP * grain.gravity * t
		pose = Basis(Quaternion(Vector3.UP, speed.normalized()))
		dimensions *= 1.0 - smoothstep(0.45, 1.0, progress)
		dimensions.y *= 1.0 + speed.length()
	grain.node.transform = Transform3D(pose.scaled_local(dimensions), point * extent)

func _update_puff(puff: Puff, extent: float, heat: float, billboard: Basis) -> void:
	var progress := (_time - puff.starts) / puff.lifetime
	puff.node.visible = _dust_density > 0.0 and progress > 0.0 and progress < 1.0
	if not puff.node.visible:
		return
	var swell := 1.0 - pow(1.0 - progress, 2.0)
	var point := puff.origin + puff.drift * swell
	point.y += puff.lift * sin(PI * progress * 0.81) + puff.size * 0.22 * swell
	var size := puff.size * extent * (0.68 + 1.22 * swell)
	var pose := billboard * Basis(Vector3.BACK, puff.roll * swell)
	puff.node.transform = Transform3D(pose.scaled_local(Vector3(size * puff.aspect, size, 1.0)), point * extent)
	var opacity := puff.opacity * smoothstep(0.0, 0.20, progress) * (1.0 - smoothstep(0.30, 1.0, progress))
	puff.node.set_instance_shader_parameter("opacity", minf(1.0, opacity * _dust_density))
	puff.node.set_instance_shader_parameter("phase", progress)
	puff.node.set_instance_shader_parameter("light_level", 0.36 + 0.64 * heat)

func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func _mesh_node(mesh: Mesh, material: Material, casts_shadow: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	if not casts_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node, false, Node.INTERNAL_MODE_BACK)
	return node

func _make_stone(sides: int) -> ArrayMesh:
	var foot := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var tip := Vector3(_rng.randf_range(-0.19, 0.19), 1.0, _rng.randf_range(-0.21, 0.21))
	for i in sides:
		var angle := TAU * i / sides + _rng.randf_range(-0.12, 0.12)
		var edge := Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.43, 0.56)
		foot.append(edge)
		shoulder.append(edge * _rng.randf_range(0.49, 0.82)
			+ Vector3(tip.x * 0.28, _rng.randf_range(0.27, 0.59), tip.z * 0.28))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		var next := (i + 1) % sides
		var shade := _rng.randf_range(0.78, 1.16)
		var rock := SOL_SHALE * shade
		_face(surface, foot[i], foot[next], shoulder[i], rock)
		_face(surface, foot[next], shoulder[next], shoulder[i], rock)
		_face(surface, shoulder[i], shoulder[next], tip, rock.lightened(_rng.randf_range(0.015, 0.085)))
		_face(surface, foot[next], foot[i], Vector3.ZERO, rock)
	return surface.commit()

func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point in [a, b, c]:
		surface.set_color(color)
		surface.set_normal(normal)
		surface.add_vertex(point)
