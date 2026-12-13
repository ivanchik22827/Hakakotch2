extends Node3D

@export var breath_seconds := 2.1

func _ready() -> void:
	var model: Node3D = $Model
	var rest := model.scale
	var idle := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle.tween_property(model, "scale", rest * Vector3(1.006, 1.018, 1.028), breath_seconds)
	idle.tween_property(model, "scale", rest, breath_seconds)
