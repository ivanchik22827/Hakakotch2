extends SkeletonModifier3D

# Angles in skeleton space. Recompute from the playhead so seeks and pauses
# reproduce the same posture without accumulating rotations.
var chest := Vector3.ZERO
var neck := Vector3.ZERO

func _hold(t: float, begin: float, end: float, fade: float) -> float:
	return smoothstep(begin, begin+fade, t) * (1.0-smoothstep(end-fade, end, t))

func _no(t: float, length: float) -> float:
	var u := clampf(t / length, 0.0, 1.0)
	return sin(u * TAU * 1.55) * sin(PI*u)

func perform(t: float, cues: Array[float], strength: float) -> void:
	var weight := strength * _hold(t, 16.8, cues[37], 1.2)
	var shift := sin(t*0.96) + 0.46*sin(t*1.81+0.3)
	var breath := sin(t*1.58+0.5)
	# Look across to the officer, then turn back to Vera.
	var glance := _hold(t, cues[6]-0.35, cues[8]+0.1, 0.88)
	glance += _hold(t, cues[10]+0.35, cues[11]+1.4, 0.95)
	glance += _hold(t, cues[19]-0.28, cues[21]+1.1, 0.8)
	var denial := 0.12*_no(t-cues[4]-5.35, 1.96) # «неправда»
	denial += 0.16*_no(t-cues[11]-0.08, 1.72) # «Подождут»
	denial += 0.21*_no(t-cues[21]+0.05, 1.82) # «Пока нет»
	denial += 0.13*_no(t-cues[30]-2.45, 1.94)
	var lean := _hold(t, cues[15]+0.8, cues[16], 1.3)
	lean += _hold(t, cues[24]+3.4, cues[25]+1.8, 1.6)
	var listening := _hold(t, cues[31], cues[36], 1.7)
	var nod := _hold(t, cues[36]+0.3, cues[36]+1.95, 0.7)
	chest = Vector3(0.011*breath+0.078*lean, 0.16*glance+0.016*shift, 0.023*shift) * weight
	neck = Vector3(0.049+0.12*nod-0.035*lean+0.013*breath,
		0.47*glance+denial+0.023*sin(t*1.14), -0.036*shift+0.096*listening) * weight

func acknowledge(t: float, cues: Array[float], strength: float) -> void:
	var glance := _hold(t, cues[6]+0.45, cues[8]+0.6, 0.9)
	glance += _hold(t, cues[19]+0.25, cues[22]+0.4, 0.94)
	var nod := _hold(t, cues[7]+0.15, cues[7]+1.36, 0.54)
	neck = Vector3(0.16*nod, -0.32*glance, 0.014*glance) * strength

func _process_modification() -> void:
	var sk := get_skeleton()
	_rotate(sk, &"mixamorig_Spine2", chest)
	_rotate(sk, &"mixamorig_Neck", neck)

func _rotate(sk: Skeleton3D, bone: StringName, angles: Vector3) -> void:
	if angles.is_zero_approx():
		return
	var index := sk.find_bone(bone)
	var pose := sk.get_bone_global_pose(index)
	pose.basis = Basis.from_euler(angles) * pose.basis
	sk.set_bone_global_pose(index, pose)
