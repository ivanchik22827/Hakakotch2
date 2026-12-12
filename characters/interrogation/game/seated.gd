extends Node3D

@export var costume: Material
const Sitting = preload("res://characters/vera/sitting dopros.fbx")

func _ready() -> void:
	$Skeleton3D/Mesh_0.material_override = costume
	$Skeleton3D.add_child(preload("res://characters/interrogation/game/wrists.gd").new())
	var source := Sitting.instantiate()
	var clip: Animation = source.get_node("AnimationPlayer").get_animation("mixamo_com").duplicate()
	source.free()
	clip.loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation("sit", clip)
	$AnimationPlayer.add_animation_library("chair", library)
	$AnimationPlayer.play("chair/sit")
	$AnimationPlayer.advance(0.0)
