@tool
extends Node3D

signal finished

var params: Dictionary
var stage: Node3D
var materials: Array[ShaderMaterial] = []
var elapsed := 0.0
var duration := 4.0
var default_duration := 4.0
var unit := 1.0


func setup(recipe: Dictionary) -> void:
	set_process(false)
	if is_instance_valid(stage):
		remove_child(stage)
		stage.free()
	materials.clear()
	params = recipe.get("params", {})
	duration = clampf(float(params.get("duration", default_duration)), 0.3, 16.0)
	unit = clampf(float(params.get("radius", 2.0)), 0.2, 12.0) * 0.72
	stage = Node3D.new()
	add_child(stage)
	stage.scale = Vector3.ONE * unit
	_build()
	_sample(0.40)


func play() -> void:
	if not is_instance_valid(stage):
		setup({})
	elapsed = 0.0
	stage.show()
	_sample(0.0)
	set_process(true)


func stop() -> void:
	set_process(false)
	if is_instance_valid(stage):
		stage.hide()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		stop()
		finished.emit()
	else:
		_sample(elapsed / duration)


func _sample(phase: float) -> void:
	for material in materials:
		material.set_shader_parameter("phase", phase)
	_pose(phase)


func _build() -> void:
	pass


func _pose(_phase: float) -> void:
	pass


func surface(shader: Shader, fallback: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	var tint: Variant = params.get("color", [])
	var color := fallback
	if tint is Array and tint.size() == 4:
		color = Color(tint[0], tint[1], tint[2], tint[3])
	material.set_shader_parameter("tint", color)
	materials.append(material)
	return material


func attach(mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(node)
	return node


func sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 96
	mesh.rings = 48
	return mesh


# Parametric patches share their indexed grid. The callback defines the actual surface.
func patch(columns: int, rows: int, point: Callable) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in range(rows + 1):
		for x in range(columns + 1):
			var uv := Vector2(float(x) / columns, float(y) / rows)
			vertices.append(point.call(uv))
			uvs.append(uv)
			if x < columns and y < rows:
				var index := y * (columns + 1) + x
				indices.append_array([index, index + columns + 1, index + 1, index + 1, index + columns + 1, index + columns + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
