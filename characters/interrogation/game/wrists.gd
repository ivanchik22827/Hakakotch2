extends SkeletonModifier3D

func _process_modification() -> void:
	var sk := get_skeleton()
	sk.set_bone_pose_scale(sk.find_bone("mixamorig_Head"), Vector3.ONE * 0.001)
	var anchor := get_node("../../../Room/HandsAnchor") as Node3D
	for side in ["Left", "Right"]:
		var prefix: String = "mixamorig_" + side
		var wrist := sk.find_bone(prefix + "Hand")
		var target := sk.to_local(anchor.to_global(Vector3(-0.074 if side == "Left" else 0.074, 0, 0)))
		var joints := [sk.find_bone(prefix + "ForeArm"), sk.find_bone(prefix + "Arm")]
		for iteration in 6:
			for joint in joints:
				var pose := sk.get_bone_global_pose(joint)
				var arm := sk.get_bone_global_pose(wrist).origin - pose.origin
				var correction := Quaternion(arm.normalized(), (target - pose.origin).normalized())
				pose.basis = Basis(correction) * pose.basis
				sk.set_bone_global_pose(joint, pose)
