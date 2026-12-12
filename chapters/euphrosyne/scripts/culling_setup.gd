extends Node
## Отсечение невидимого: дома, храм и мельница заслоняют то, что за ними (occlusion culling),
## у камней не рисуются обратные стороны. Работает при запуске, расстановку в сцене не меняет:
## если дом передвинуть в редакторе, заслонка переедет вместе с ним.

const STONES := "res://Models/UsingTSCN/Stones_many.tscn"

## Заслонка должна целиком помещаться внутри видимых стен, иначе пропадут видимые предметы.
@export var wall_inset := 0.45
@export var village: Node3D


func _ready() -> void:
	for group: String in ["Street", "Square"]:
		for house in village.get_node(group).get_children():
			var shape_node := house.get_node_or_null("Collider/Shape") as CollisionShape3D
			if shape_node:
				_add_occluder(shape_node, (shape_node.shape as BoxShape3D).size - Vector3.ONE * wall_inset * 2.0)
	var mill := village.get_node("Square/Chapel/Col/Shape") as CollisionShape3D
	_add_occluder(mill, (mill.shape as BoxShape3D).size * Vector3(0.6, 0.9, 0.6))
	_cull_stone_backs()


func _add_occluder(parent: Node3D, size: Vector3) -> void:
	var box := BoxOccluder3D.new()
	box.size = size
	var occluder := OccluderInstance3D.new()
	occluder.occluder = box
	parent.add_child(occluder)


func _cull_stone_backs() -> void:
	var one_sided := {}
	for cluster in get_parent().find_children("*", "Node3D", true, false):
		if cluster.scene_file_path != STONES:
			continue
		for stone: MeshInstance3D in cluster.find_children("*", "MeshInstance3D", true, false):
			var source := stone.mesh.surface_get_material(0) as BaseMaterial3D
			if not one_sided.has(source):
				var material := source.duplicate() as BaseMaterial3D
				material.cull_mode = BaseMaterial3D.CULL_BACK
				one_sided[source] = material
			stone.set_surface_override_material(0, one_sided[source])
