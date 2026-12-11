extends Node3D

signal impact(hit: Dictionary)

var velocity: Vector3
var shooter: RID
var collision_mask := 1
var remaining := 2.0

func _ready() -> void:
	var mesh := MeshInstance3D.new()
	var bullet := SphereMesh.new()
	bullet.radius = 0.012
	bullet.height = 0.024
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.66, 0.25)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.37, 0.08)
	material.emission_energy_multiplier = 2.0
	bullet.material = material
	mesh.mesh = bullet
	add_child(mesh)

func _physics_process(delta: float) -> void:
	var next_position := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, collision_mask, [shooter])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		impact.emit(hit)
		queue_free()
		return
	global_position = next_position
	velocity.y -= 9.8 * delta
	remaining -= delta
	if remaining <= 0.0:
		queue_free()
