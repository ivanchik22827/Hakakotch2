@tool
extends "res://addons/vfx_forge/effects/refine_fx_common/playback.gd"

const Front := preload("front.gdshader")
const AMBER := Color(1.0, 0.54, 0.19)
const DUST := Color(0.57, 0.38, 0.26)
const IMPACT := 0.29

var _radius := 3.15
var _height := 1.3
var _tint := AMBER
var _dust_tint := DUST
var _seed := 319
var _chip_count := 19
var _front: ShaderMaterial
var _fault: ShaderMaterial
var _core: MeshInstance3D
var _dust: Array[MeshInstance3D] = []
var _chips: Array[Chip] = []


class Chip:
	var node: MeshInstance3D
	var ray: Vector3
	var spin: Vector3
	var size: Vector3
	var lag: float


func _configure(values: Dictionary) -> void:
	duration = Values.number(values, "duration", 1.24, 0.25, 5.0)
	_radius = Values.number(values, "radius", 3.15, 0.6, 16.0)
	_height = Values.number(values, "height", 1.3, 0.20, 8.0)
	_tint = Values.rgba(values, "color", AMBER)
	_dust_tint = Values.rgba(values, "dust_color", DUST)
	_chip_count = int(Values.number(values, "chip_count", 19, 0, 40))
	_seed = int(Values.number(values, "seed", 319, 0, 65535))


func _build() -> void:
	_dust.clear()
	_chips.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * _radius * 2.2
	_front = shader_material(Front, {"tint": _tint})
	make_mesh(plane, _front).position.y = 0.019
	_fault = shader_material(StrandShader, {"tint": _tint})
	make_mesh(_fault_geometry(rng), _fault)
	_core = card(0, _tint)

	for index in range(12):
		_dust.append(card(1, _dust_tint, rng.randf_range(0.0, 18.0)))

	var stone := PrismMesh.new()
	stone.left_to_right = 0.29
	var dark := StandardMaterial3D.new()
	dark.albedo_color = _dust_tint.darkened(0.47)
	dark.roughness = 0.94
	var pale := dark.duplicate() as StandardMaterial3D
	pale.albedo_color = _dust_tint.darkened(0.06)
	for index in range(_chip_count):
		var angle := index * 2.39996 + rng.randf_range(-0.30, 0.30)
		var chip := Chip.new()
		chip.node = make_mesh(stone, pale if index % 5 < 2 else dark)
		chip.ray = Vector3(cos(angle), rng.randf_range(0.18, 0.93), sin(angle))
		chip.spin = Vector3(rng.randf_range(-9.0, 9.0), rng.randf_range(-7.0, 7.0), rng.randf_range(-11.0, 11.0))
		chip.lag = rng.randf_range(0.0, 0.13)
		var size := _radius * rng.randf_range(0.023, 0.064)
		chip.size = Vector3(1.16, 0.55, 0.74) * size
		_chips.append(chip)


func _fault_geometry(rng: RandomNumberGenerator) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(8):
		var angle := float(index) * TAU / 8.0 + rng.randf_range(-0.23, 0.23)
		var axis := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-axis.z, 0.0, axis.x)
		var reach := _radius * rng.randf_range(0.48, 0.94)
		var origin := Vector3.UP * 0.026
		var previous := origin
		var thickness := _radius * rng.randf_range(0.009, 0.018)
		var direction := -1.0 if index % 2 == 0 else 1.0
		for step in range(1, 8):
			var u := float(step) / 7.0
			var last := float(step - 1) / 7.0
			var point := origin + axis * reach * u
			point += side * reach * rng.randf_range(-0.14, 0.14) * sin(PI * u * 0.84)
			var times := Vector2(last, u) * reach / _radius
			var widths := Vector2(1.02 - last, 1.02 - u) * thickness
			strip_segment(surface, previous, point, side, times, widths, Color(0.95, 1.0, 0.0))
			if step == 3 or step == 5:
				var elbow := point + (axis + side * direction * 0.90) * reach * 0.14
				var tip := elbow + (axis + side * direction * 0.28) * reach * 0.14
				strip_segment(surface, point, elbow, side, Vector2(times.y, times.y + 0.14),
					Vector2(0.56, 0.26) * widths.x, Color(0.69, 1.0, 0.0))
				strip_segment(surface, elbow, tip, side, Vector2(times.y + 0.14, times.y + 0.24),
					Vector2(0.26, 0.015) * widths.x, Color(0.58, 1.0, 0.0))
				direction *= -1.0
			previous = point
	return surface.commit()


func _sample(phase: float) -> void:
	var impact := (phase - IMPACT) / (1.0 - IMPACT)
	var t := maxf(0.0, impact)
	var warning := fade(phase, Vector2(0.0, 0.08), Vector2(IMPACT, IMPACT + 0.055))
	var shock := fade(t, Vector2(0.0, 0.035), Vector2(0.20, 0.58))
	_front.set_shader_parameter("warning", warning * (0.66 + 0.34 * pow(phase / IMPACT, 2.0)))
	_front.set_shader_parameter("radius_phase", 0.08 + 0.84 * eased(t * 1.45))
	_front.set_shader_parameter("shock", shock)
	_front.set_shader_parameter("scar_strength", fade(t, Vector2(0.06, 0.28), Vector2(0.74, 1.0)) * 0.60)
	_fault.set_shader_parameter("reveal", clampf(t * 5.4, 0.0, 1.16))
	_fault.set_shader_parameter("strength", fade(t, Vector2(0.0, 0.035), Vector2(0.19, 0.81)))
	_fault.set_shader_parameter("charge", 0.65 * (1.0 - smoothstep(0.08, 0.45, t)))
	var strike := fade(t, Vector2(0.0, 0.023), Vector2(0.045, 0.22))
	sample_card(_core, Vector3.UP * _height * 0.17, Vector2(0.40, 0.23) * _radius, t, strike)

	for index in range(_dust.size()):
		var angle := float(index) * TAU / _dust.size() + 0.14 * cos(index * 3.4)
		var age := clampf((t - 0.07 - 0.12 * fposmod(index * 0.381, 1.0)) / 0.80, 0.0, 1.0)
		var reach := _radius * (0.16 + (0.60 + 0.104 * sin(index * 2.1)) * eased(age))
		var puff := Vector3(cos(angle) * reach, _height * (0.11 + age * (0.62 - 0.51 * age)), sin(angle) * reach)
		var opacity := fade(age, Vector2(0.0, 0.14), Vector2(0.48, 1.0)) * (0.48 + 0.24 * cos(index * 2.4))
		sample_card(_dust[index], puff, Vector2(_radius * 0.25, _height * 0.27) * (0.32 + 0.96 * age), age, opacity)

	for chip: Chip in _chips:
		var age := clampf((t - chip.lag) / 0.72, 0.0, 1.0)
		chip.node.visible = t > chip.lag and age < 1.0
		if chip.node.visible:
			var reach := _radius * (0.10 + (0.42 + chip.ray.y * 0.42) * eased(age))
			var lift := _height * (0.15 + chip.ray.y) * 4.0 * age * (1.0 - age)
			chip.node.position = Vector3(chip.ray.x * reach, lift + chip.size.y * 0.65, chip.ray.z * reach)
			chip.node.rotation = chip.spin * minf(age, 0.8)
			chip.node.scale = chip.size * (1.0 - smoothstep(0.84, 1.0, age))
