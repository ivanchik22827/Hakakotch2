@tool
extends "res://addons/vfx_forge/effects/refine_fx_common/playback.gd"

const SOURCE := Vector3(-2.5, 2.65, -0.24)
const TARGET := Vector3(1.85, 0.18, 0.18)
const ION := Color(0.39, 0.74, 1.0)
const CONTACT := 0.24

@export var start := SOURCE
@export var end := TARGET

var _tint := ION
var _width := 0.078
var _bend := 0.49
var _branch_count := 5
var _seed := 4623
var _stroke: MeshInstance3D
var _echo: MeshInstance3D
var _leader: MeshInstance3D
var _hit: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _spark_paths := PackedVector3Array()


func _configure(values: Dictionary) -> void:
	duration = Values.number(values, "duration", 0.65, 0.20, 3.0)
	start = Values.vector(values, "start", SOURCE)
	end = Values.vector(values, "end", TARGET)
	_tint = Values.rgba(values, "color", ION)
	_width = Values.number(values, "width", 0.078, 0.01, 0.6)
	_bend = Values.number(values, "jaggedness", 0.49, 0.0, 5.0)
	_branch_count = int(Values.number(values, "branch_count", 5, 0, 9))
	_seed = int(Values.number(values, "seed", 4623, 0, 65535))


func play() -> void:
	if is_instance_valid(visuals) and (start != _built_start or end != _built_end):
		remove_child(visuals)
		visuals.queue_free()
		visuals = null
	super.play()


var _built_start := SOURCE
var _built_end := TARGET


func _build() -> void:
	_built_start = start
	_built_end = end
	_sparks.clear()
	_spark_paths.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var distance := start.distance_to(end)
	var axis := start.direction_to(end) if distance > 0.001 else Vector3.RIGHT
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.89 else Vector3.BACK).normalized()
	var crown := side.cross(axis).normalized()
	_stroke = make_mesh(_bolt(side, crown, rng, false), shader_material(StrandShader, {"tint": _tint}))
	_echo = make_mesh(_bolt(side, crown, rng, true), shader_material(StrandShader,
		{"tint": _tint.lerp(Color(0.56, 0.41, 1.0, _tint.a), 0.42)}))
	_leader = card(0, _tint)
	_hit = card(0, _tint)
	var mesh := PrismMesh.new()
	mesh.left_to_right = 0.30
	var metal := StandardMaterial3D.new()
	metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	metal.albedo_color = _tint.lerp(Color.WHITE, 0.60)
	var count := 12
	for index in range(count):
		var angle := index * TAU / count + rng.randf_range(-0.24, 0.24)
		var reach := clampf(distance * 0.18, 0.30, 4.3) * rng.randf_range(0.24, 1.0)
		_spark_paths.append(Vector3(cos(angle), rng.randf_range(0.28, 0.97), sin(angle)) * reach)
		_sparks.append(make_mesh(mesh, metal))


func _bolt(side: Vector3, crown: Vector3, rng: RandomNumberGenerator, second: bool) -> ArrayMesh:
	var distance := start.distance_to(end)
	if distance <= 0.001:
		return null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := PackedVector3Array([start])
	const SEGMENTS := 14
	var swing := minf(distance * 0.25, _bend)
	for index in range(1, SEGMENTS):
		var u := float(index) / SEGMENTS
		var arch := sin(PI * u)
		var lateral := sin(u * TAU * 1.9 + (0.6 if second else 0.0)) * 0.52 + rng.randf_range(-0.48, 0.48)
		var vertical := cos(u * TAU * 1.55) * 0.69 + rng.randf_range(-0.46, 0.46)
		path.append(start.lerp(end, u) + (side * lateral + crown * vertical) * swing * arch)
	path.append(end)
	var thickness := minf(_width, distance * 0.14) * (0.74 if second else 1.0)
	for index in range(SEGMENTS):
		var u := Vector2(float(index), float(index + 1)) / SEGMENTS
		var widths := Vector2(0.68 + 0.32 * sin(u.x * PI), 0.68 + 0.32 * sin(u.y * PI)) * thickness
		strip_segment(surface, path[index], path[index + 1], side, u, widths, Color(1.0, 1.0, 0.0))
		strip_segment(surface, path[index], path[index + 1], crown, u, widths, Color(0.82, 1.0, 0.0))
	if swing > 0.002:
		for index in range(_branch_count if not second else mini(_branch_count, 3)):
			var anchor := 3 + (index * 3) % 10
			var u := float(anchor) / SEGMENTS
			var direction := 1.0 if (index % 2 == 0) != second else -1.0
			var reach := swing * rng.randf_range(0.43, 1.48) * direction
			var base: Vector3 = path[anchor]
			var elbow := base.lerp(end, 0.16) + crown * reach * 0.66 + side * reach * 0.22
			var tip := elbow.lerp(end, 0.10) + crown * reach * 0.26 - side * reach * 0.57
			var branch_width := thickness * rng.randf_range(0.37, 0.59)
			for lateral: Vector3 in [side, crown]:
				strip_segment(surface, base, elbow, lateral, Vector2(u, u + 0.065),
					Vector2(1.0, 0.47) * branch_width, Color(0.76, 0.16, 0.0))
				strip_segment(surface, elbow, tip, lateral, Vector2(u + 0.065, u + 0.12),
					Vector2(0.47, 0.02) * branch_width, Color(0.58, 0.08, 0.0))
	return surface.commit()


func _sample(phase: float) -> void:
	var lead := clampf(phase / CONTACT, 0.0, 1.0)
	var charge := fade(phase, Vector2(CONTACT - 0.014, CONTACT + 0.021), Vector2(0.32, 0.46))
	var initial := fade(phase, Vector2(0.0, 0.06), Vector2(0.41, 0.56))
	var ghost := fade(phase, Vector2(0.51, 0.55), Vector2(0.59, 0.73))
	_draw_stroke(_stroke, lead * 1.03, initial * (0.43 + charge * 0.57), 1.0 - charge, charge)
	_draw_stroke(_echo, 1.03, ghost * 0.80, 0.40, ghost * 0.69)
	var distance := start.distance_to(end)
	var amplitude := clampf(distance * 0.19, 0.33, 6.0)
	var gathering := fade(phase, Vector2(0.0, 0.065), Vector2(0.11, 0.20))
	sample_card(_leader, start, Vector2(1.0, 0.64) * amplitude * 0.58, phase, gathering * 0.75)
	var contact := maxf(charge, ghost * 0.32)
	sample_card(_hit, end, Vector2(1.0, 0.70) * amplitude, phase, contact * 1.22)

	for index in range(_sparks.size()):
		var travel := _spark_paths[index]
		var lifetime := 0.48 + 0.12 * sin(index * 4.1)
		var age := clampf((phase - CONTACT) / lifetime, 0.0, 1.0)
		var spark := _sparks[index]
		spark.visible = phase > CONTACT and age < 1.0 and _tint.a > 0.0
		if spark.visible:
			var drift := travel * age
			drift.y += travel.length() * 0.85 * age * (1.0 - age)
			var tangent := (travel + Vector3.UP * travel.length() * 0.85 * (1.0 - 2.0 * age)).normalized()
			var up := Vector3.UP if absf(tangent.y) < 0.95 else Vector3.RIGHT
			var taper := 1.0 - smoothstep(0.22, 1.0, age)
			spark.position = end + drift
			spark.basis = Basis.looking_at(tangent, up).scaled_local(Vector3(0.10, 0.10, 0.92) * amplitude * taper)


func _draw_stroke(layer: MeshInstance3D, reveal: float, intensity: float, forks: float, charge: float) -> void:
	layer.visible = layer.mesh != null and intensity > 0.003
	var material := layer.material_override as ShaderMaterial
	material.set_shader_parameter("reveal", reveal)
	material.set_shader_parameter("strength", intensity)
	material.set_shader_parameter("filaments", forks)
	material.set_shader_parameter("charge", charge)
