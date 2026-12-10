extends Node3D
## Точка взаимодействия главы. Отделена от визуала персонажа или предмета:
## может «следовать» за узлом (follow), но сама ничего не рисует.
## Текст подсказки и состояние задаёт режиссёр главы по id.

enum State { HIDDEN, AVAILABLE, LOCKED, DONE }

@export var id := ""
@export var radius := 1.5
## Узел, за которым точка следует (например, персонаж). Пусто — стоит на месте.
@export var follow: NodePath
## Высота подсказки над точкой/головой.
@export var prompt_height := 0.0

var _follow_node: Node3D


func _ready() -> void:
	if not follow.is_empty():
		_follow_node = get_node_or_null(follow) as Node3D


func _process(_d: float) -> void:
	if _follow_node and is_instance_valid(_follow_node):
		global_position = _follow_node.global_position


func anchor() -> Vector3:
	var h := prompt_height
	if h <= 0.0:
		h = 1.0
		if _follow_node and _follow_node.get("height") != null:
			h = float(_follow_node.get("height")) + 0.35
	return global_position + Vector3(0, h, 0)


func distance_to_point(p: Vector3) -> float:
	var a := global_position
	return Vector2(a.x - p.x, a.z - p.z).length()
