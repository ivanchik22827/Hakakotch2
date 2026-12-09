extends Node3D
## Runtime wrapper added by VFX Pack Manager.
## It instantiates the bundled effect scene and applies the values tuned in the dock.

@export_file("*.tscn") var scene_path := ""
@export var autoplay := true
@export var overrides: Dictionary = {}

var effect: Node = null


func _ready() -> void:
	if scene_path.is_empty():
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("VFX Pack Manager: could not load %s" % scene_path)
		return
	effect = packed.instantiate()
	_set_property_if_exists(effect, "autoplay", false)
	_apply_overrides(effect)
	add_child(effect)
	if autoplay:
		play()


func play() -> void:
	if effect == null:
		return
	if effect.has_method("play"):
		effect.call("play")
	else:
		_kick(effect)


func stop() -> void:
	if effect == null:
		return
	if effect.has_method("stop"):
		effect.call("stop")
	for node in effect.find_children("*", "", true, false):
		if node is GPUParticles3D or node is CPUParticles3D:
			node.emitting = false
		elif node is AnimationPlayer:
			node.stop()


func _kick(node: Node) -> void:
	for child in node.find_children("*", "", true, false):
		if child is GPUParticles3D or child is CPUParticles3D:
			child.emitting = true
			child.restart()
		elif child is AnimationPlayer:
			if not child.get_animation_list().is_empty():
				child.play()


func _set_property_if_exists(node: Node, property: String, value: Variant) -> void:
	if node == null:
		return
	for definition in node.get_property_list():
		if str(definition.get("name", "")) == property:
			node.set(property, value)
			return


func _apply_overrides(root: Node) -> void:
	if not (overrides is Dictionary):
		return
	var props: Dictionary = overrides.get("props", {})
	for path in props:
		var node := _find(root, str(path))
		if node == null:
			continue
		var values: Dictionary = props[path]
		for key in values:
			node.set(key, values[key])
	var shader_overrides: Dictionary = overrides.get("shader", {})
	for path in shader_overrides:
		var node := _find(root, str(path))
		if node == null:
			continue
		var materials: Dictionary = shader_overrides[path]
		for material_key in materials:
			var material := _material(node, str(material_key))
			if material is ShaderMaterial:
				var values: Dictionary = materials[material_key]
				for param in values:
					material.set_shader_parameter(param, values[param])


func _find(root: Node, path: String) -> Node:
	if path.is_empty() or path == ".":
		return root
	return root.get_node_or_null(NodePath(path))


func _material(node: Node, key: String) -> Material:
	if key == "override":
		return node.material_override if node is GeometryInstance3D else null
	if key.begins_with("surface_") and node is MeshInstance3D:
		var index := int(key.trim_prefix("surface_"))
		return node.get_surface_override_material(index)
	return null
