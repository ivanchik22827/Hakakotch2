@tool
extends Node3D

const LEAVES := preload("res://chapters/euphrosyne/shaders/tree_wind.gdshader")
const BARK := preload("res://chapters/euphrosyne/shaders/tree_wind_bark.gdshader")

func _ready() -> void:
	var cache := {}
	for tree in get_parent().find_children("*", "Node3D", true, false):
		if not tree.scene_file_path.begins_with("res://Models/UsingTSCN/") or "tree" not in tree.scene_file_path.to_lower():
			continue
		for part in tree.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := part as MeshInstance3D
			var box := mesh_node.get_aabb()
			for i in mesh_node.mesh.get_surface_count():
				var original := mesh_node.mesh.surface_get_material(i) as BaseMaterial3D
				if not original or not original.albedo_texture:
					continue
				var key := Vector2i(mesh_node.mesh.get_instance_id(), i)
				if not cache.has(key):
					var mat := ShaderMaterial.new()
					var foliage := "leav" in original.albedo_texture.resource_path.to_lower()
					mat.shader = LEAVES if foliage else BARK
					mat.set_shader_parameter("foliage", foliage)
					if foliage:
						mat.set_shader_parameter("crown_light", 0.85)
					mat.set_shader_parameter("diffuse", original.albedo_texture)
					mat.set_shader_parameter("bark_normal", original.normal_texture)
					mat.set_shader_parameter("cutoff", original.alpha_scissor_threshold)
					mat.set_shader_parameter("bottom", box.position.y)
					mat.set_shader_parameter("crown_height", maxf(box.size.y, 0.01))
					cache[key] = mat
				mesh_node.set_surface_override_material(i, cache[key])
