extends Node3D

@onready var target: MeshInstance3D = $Target/Disc
var feedback: Tween

func _ready() -> void:
	$Vera.fired.connect(_on_shot)

func _on_shot(hit: Dictionary) -> void:
	if hit.get("collider") == $Wall:
		_add_hit_mark(hit)
	if hit.get("collider") != $Target:
		return
	var material := target.material_override as StandardMaterial3D
	if feedback:
		feedback.kill()
	material.emission_energy_multiplier = 3
	feedback = create_tween()
	feedback.tween_property(material, "emission_energy_multiplier", 0.12, 0.28)


func _add_hit_mark(hit: Dictionary) -> void:
	var mark := MeshInstance3D.new()
	mark.name = "BulletMark"
	var mesh := SphereMesh.new()
	mesh.radius = 0.025
	mesh.height = 0.05
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.06, 0.025, 0.015)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	mark.mesh = mesh
	$Wall.add_child(mark)
	mark.global_position = hit["position"] + hit["normal"] * 0.006
