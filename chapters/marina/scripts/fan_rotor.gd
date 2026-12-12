extends Node3D
## Крыльчатка вентиляции: крутится, пока у модуля есть основное питание,
## при аварии плавно останавливается.

@export var speed := 6.0      ## рад/с
@export var inertia := 2.5    ## рад/с²

var _turn := 0.0


func _ready() -> void:
	_turn = speed


func _process(delta: float) -> void:
	_turn = move_toward(_turn, 0.0 if owner.emergency else speed, inertia * delta)
	rotate_object_local(Vector3.BACK, _turn * delta)
