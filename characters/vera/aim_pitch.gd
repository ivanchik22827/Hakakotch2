extends SkeletonModifier3D

var pitch := 0.0
var lean := Vector2.ZERO
var head_turn := 0.0
var breath := 0.0

func _process_modification() -> void:
	var skeleton := get_skeleton()
	var spine := skeleton.find_bone("mixamorig_Spine")
	var pose := skeleton.get_bone_global_pose(spine)
	# Model faces +Z in skeleton space.
	pose.basis = Basis(Vector3.BACK, lean.x) * Basis(Vector3.RIGHT, lean.y - pitch) * pose.basis
	pose.origin.y += breath
	skeleton.set_bone_global_pose(spine, pose)
	if not is_zero_approx(head_turn):
		var neck := skeleton.find_bone("mixamorig_Neck")
		var neck_pose := skeleton.get_bone_global_pose(neck)
		neck_pose.basis = Basis(Vector3.UP, head_turn) * neck_pose.basis
		skeleton.set_bone_global_pose(neck, neck_pose)
