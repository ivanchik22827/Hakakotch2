extends SkeletonModifier3D

var pitch := 0.0

func _process_modification() -> void:
	var skeleton := get_skeleton()
	var spine := skeleton.find_bone("mixamorig_Spine")
	var pose := skeleton.get_bone_global_pose(spine)
	pose.basis = Basis(Vector3.RIGHT, -pitch) * pose.basis
	skeleton.set_bone_global_pose(spine, pose)
