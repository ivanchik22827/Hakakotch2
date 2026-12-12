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
		$Triggers/Zone.body_entered.connect(func(_body: Node3D) -> void: player_entered.emit(self))


func _apply_power() -> void:
	$Lighting/Normal.visible = not emergency
	$Lighting/Emergency.visible = emergency
	for node in find_children("*", "Node3D", true, false):
		if node.is_in_group(MAIN_POWER):
			node.visible = not emergency
