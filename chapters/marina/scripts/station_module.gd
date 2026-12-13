@tool
extends Node3D
## Корень модуля станции. Структура одинакова у всех модулей:
##
##   Geometry     — оболочка (только визуал);
##   Equipment    — оборудование и мебель; предметы из props/ несут коллизию в себе;
##   Lighting     — Normal / Emergency: свет и светильники двух режимов;
##   Collision    — Shell и Equipment (слой 1, камера упирается),
##                  LowProps (слой 2, останавливает только игрока);
##   Interaction  — точки I_* (interactable.gd);
##   Markers      — постановочные камеры, точки интереса, переходы;
##   Triggers     — Zone: игрок вошёл в модуль.
##
## Всё, что гаснет при аварии (экраны, подсветка установок), лежит в группе
## marina_main_power. Галочка emergency работает и в редакторе.

signal player_entered(module: Node3D)

const MAIN_POWER := &"marina_main_power"

@export var display_name := ""
@export var emergency := false:
	set(value):
		emergency = value
		if is_node_ready():
			_apply_power()


func _ready() -> void:
	_apply_power()
	if not Engine.is_editor_hint():
		_add_hull_occluder()
		$Triggers/Zone.body_entered.connect(func(_body: Node3D) -> void: player_entered.emit(self))


func _apply_power() -> void:
	$Lighting/Normal.visible = not emergency
	$Lighting/Emergency.visible = emergency
	for node in find_children("*", "Node3D", true, false):
		if node.is_in_group(MAIN_POWER):
			node.visible = not emergency


## Одна заслонка на отсек. Берём только лицевые треугольники сплошной
## основы из station_kit._skin. Проёмы и стёкла не имеют такой основы.
func _add_hull_occluder() -> void:
	var vertices := PackedVector3Array()
	for panel in $Geometry.get_children():
		var base := panel.get_node_or_null("Base") as MeshInstance3D
		if not base or not base.mesh or not base.is_visible_in_tree():
			continue
		if not base.material_override or base.material_override.resource_path.get_file() != "panel_skin.tres":
			continue
		var xf: Transform3D = panel.transform * base.transform
		var front := base.mesh.get_aabb().end.z - 0.001
		var faces := base.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			if minf(faces[i].z, minf(faces[i + 1].z, faces[i + 2].z)) < front:
				continue
			for j in 3:
				vertices.append(xf * faces[i + j])
	if vertices.is_empty():
		return
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(vertices, PackedInt32Array(range(vertices.size())))
	var instance := OccluderInstance3D.new()
	instance.name = "HullOccluder"
	instance.occluder = shape
	$Geometry.add_child(instance)
