@tool
extends Node3D

signal finished

const Values := preload("../recipe_values.gd")
const CardShader := preload("card.gdshader")
const StrandShader := preload("strand.gdshader")

var duration := 1.0
var visuals: Node3D
var elapsed := 0.0
var _pending := false


func _ready() -> void:
	set_process(false)
	if _pending:
		play()


func setup(recipe: Dictionary) -> void:
	stop()
	_configure(Values.params(recipe))
	if is_instance_valid(visuals):
		remove_child(visuals)
		visuals.queue_free()
		visuals = null


func play() -> void:
	if not is_node_ready():
		_pending = true
		return
	_pending = false
	if not is_instance_valid(visuals):
		visuals = Node3D.new()
		add_child(visuals, false, Node.INTERNAL_MODE_BACK)
		_build()
	elapsed = 0.0
	visuals.show()
	_sample(0.0)
	set_process(true)


func stop() -> void:
	_pending = false
	set_process(false)
	if is_instance_valid(visuals):
		visuals.hide()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		stop()
		finished.emit()
		return
	_sample(elapsed / duration)


func _configure(_values: Dictionary) -> void:
	pass


func _build() -> void:
	pass


func _sample(_phase: float) -> void:
	pass


func make_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visuals.add_child(node)
	return node


func shader_material(shader: Shader, params: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for key: String in params:
		material.set_shader_parameter(key, params[key])
	return material


func card(kind: int, tint: Color, seed: float = 0.0) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	return make_mesh(quad, shader_material(CardShader, {"kind": kind, "tint": tint, "seed": seed}))


func sample_card(node: MeshInstance3D, at: Vector3, radii: Vector2, age: float, opacity: float) -> void:
	node.visible = opacity > 0.003
	if not node.visible:
		return
	node.position = at
	node.scale = Vector3(radii.x, radii.y, 1.0)
	var material := node.material_override as ShaderMaterial
	material.set_shader_parameter("age", age)
	material.set_shader_parameter("opacity", opacity)


func strip_vertex(surface: SurfaceTool, point: Vector3, along: float, across: float, data: Color) -> void:
	surface.set_uv(Vector2(along, across))
	surface.set_color(data)
	surface.add_vertex(point)


func strip_segment(surface: SurfaceTool, a: Vector3, b: Vector3, side: Vector3,
		u: Vector2, width: Vector2, data: Color) -> void:
	var p := a - side * width.x
	var q := a + side * width.x
	var r := b - side * width.y
	var s := b + side * width.y
	strip_vertex(surface, p, u.x, 0.0, data)
	strip_vertex(surface, q, u.x, 1.0, data)
	strip_vertex(surface, r, u.y, 0.0, data)
	strip_vertex(surface, q, u.x, 1.0, data)
	strip_vertex(surface, s, u.y, 1.0, data)
	strip_vertex(surface, r, u.y, 0.0, data)


func eased(value: float) -> float:
	return 1.0 - pow(1.0 - clampf(value, 0.0, 1.0), 3.0)


func fade(value: float, attack: Vector2, release: Vector2) -> float:
	return smoothstep(attack.x, attack.y, value) * (1.0 - smoothstep(release.x, release.y, value))
