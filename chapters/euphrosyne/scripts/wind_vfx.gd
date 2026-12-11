@tool
extends Node3D

func _ready() -> void:
	var particles := get_node("Wind Particles") as GPUParticles3D
	var material := particles.process_material.duplicate() as ShaderMaterial
	material.set_shader_parameter("shape_scale", Vector3(22.0, 4.0, 22.0))
	material.set_shader_parameter("shape_position", Vector3(0.0, 2.5, 0.0))
	material.set_shader_parameter("start_color_a", Vector4(0.89, 0.91, 0.90, 0.13))
	material.set_shader_parameter("start_color_b", Vector4(0.96, 0.96, 0.91, 0.26))
	particles.process_material = material
	particles.amount = 550
	particles.preprocess = 5.0
	particles.visibility_aabb = AABB(Vector3(-35, -5, -35), Vector3(70, 18, 70))

