extends SceneTree
## Печёт клипы, которых не было в моделях персонажей. Сами сцены не трогает.
##   characters/vera/vera_extra.res     — reload, hit (аддитивный), death
##   characters/civilians/civil_extra.res — run
## Godot --headless --path . --script res://chapters/vera/tools/bake_character_clips.gd
##
## reload: руки ставит двухкостная IK по ключам ниже (левая — к подсумку на
## поясе, к рукояти, на затвор). death — перенос «death from the front» со
## скелета солдата. run — клип партизана (скелет у гражданских тот же).

const SKEL := "Skeleton3D:"
const B := "mixamorig_"
const RELOAD_LEN := 1.5
const FPS := 30.0
## Падение быстрее оригинала: Вера должна лечь до затемнения экрана (1.8 с).
const DEATH_RATE := 1.7

var sk: Skeleton3D


func _initialize() -> void:
	var vera: Node = (load("res://characters/vera/vera_character.tscn") as PackedScene).instantiate()
	sk = vera.find_children("*", "Skeleton3D", true, false)[0]
	var clips: AnimationLibrary = load("res://characters/vera/vera_animations.res")
	var lib := AnimationLibrary.new()
	lib.add_animation(&"reload", _reload(clips.get_animation(&"pistol idle")))
	lib.add_animation(&"hit", _hit())
	var nacik: Node = (load("res://characters/nacik/nacik_character.tscn") as PackedScene).instantiate()
	var nsk: Skeleton3D = nacik.find_children("*", "Skeleton3D", true, false)[0]
	var nclips: AnimationLibrary = load("res://characters/nacik/nacik_animations.res")
	lib.add_animation(&"death", _retarget(nclips.get_animation(&"death from the front"), nsk, sk,
		clips.get_animation(&"pistol idle")))
	print("vera_extra: ", ResourceSaver.save(lib, "res://characters/vera/vera_extra.res", ResourceSaver.FLAG_COMPRESS))
	vera.free()
	nacik.free()

	var pl: AnimationLibrary = load("res://characters/partizan/partizan_animations.res")
	var run := pl.get_animation(&"run").duplicate(true) as Animation
	for i in run.get_track_count():
		run.track_set_path(i, NodePath("Facing/Model/" + String(run.track_get_path(i))))
	run.loop_mode = Animation.LOOP_LINEAR
	var cl := AnimationLibrary.new()
	cl.add_animation(&"run", run)
	print("civil_extra: ", ResourceSaver.save(cl, "res://characters/civilians/civil_extra.res", ResourceSaver.FLAG_COMPRESS))
	quit()


# ---------------- поза как массив локальных поворотов ----------------

func _pose_at(an: Animation, s: Skeleton3D, t: float) -> Array:
	var rot: Array = []
	var pos: Array = []
	for i in s.get_bone_count():
		rot.append(s.get_bone_rest(i).basis.get_rotation_quaternion())
		pos.append(s.get_bone_rest(i).origin)
	for k in an.get_track_count():
		var b := s.find_bone(String(an.track_get_path(k)).get_slice(":", 1))
		if b < 0:
			continue
		match an.track_get_type(k):
			Animation.TYPE_ROTATION_3D:
				rot[b] = an.rotation_track_interpolate(k, t)
			Animation.TYPE_POSITION_3D:
				pos[b] = an.position_track_interpolate(k, t)
	return [rot, pos]


func _globals(s: Skeleton3D, pose: Array) -> Array:
	var g: Array = []
	for i in s.get_bone_count():
		var l := Transform3D(Basis(pose[0][i] as Quaternion), pose[1][i])
		var p := s.get_bone_parent(i)
		g.append(l if p < 0 else (g[p] as Transform3D) * l)
	return g


func _key_rot(an: Animation, bone: String, t: float, q: Quaternion) -> void:
	var path := NodePath(SKEL + bone)
	var k := an.find_track(path, Animation.TYPE_ROTATION_3D)
	if k < 0:
		k = an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(k, path)
	# Соседние ключи — по короткой дуге.
	var n := an.track_get_key_count(k)
	if n > 0 and (an.track_get_key_value(k, n - 1) as Quaternion).dot(q) < 0.0:
		q = -q
	an.rotation_track_insert_key(k, t, q)


# ---------------- перезарядка ----------------

## Двухкостная IK: поворачивает arm и fore так, чтобы кисть встала в goal,
## локоть остаётся в сторону pole. Кисти задаётся мировой поворот hand_q.
func _ik(pose: Array, side: String, goal: Vector3, pole: Vector3, hand_q: Quaternion) -> void:
	var a := sk.find_bone(B + side + "Arm")
	var f := sk.find_bone(B + side + "ForeArm")
	var h := sk.find_bone(B + side + "Hand")
	var g := _globals(sk, pose)
	var s: Vector3 = g[a].origin
	var l1 := s.distance_to(g[f].origin)
	var l2 := (g[f].origin as Vector3).distance_to(g[h].origin)
	var d := goal - s
	var dist := clampf(d.length(), absf(l1 - l2) + 0.005, (l1 + l2) * 0.995)
	var dir := d.normalized()
	var side_v := (pole - s)
	side_v = (side_v - dir * side_v.dot(dir)).normalized()
	var ca := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist)
	var elbow := s + dir * (l1 * ca) + side_v * (l1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
	_aim_bone(pose, a, f, elbow)
	_aim_bone(pose, f, h, s + dir * dist)
	g = _globals(sk, pose)
	pose[0][h] = ((g[f] as Transform3D).basis.get_rotation_quaternion().inverse() * hand_q).normalized()


func _aim_bone(pose: Array, bone: int, child: int, target: Vector3) -> void:
	var g := _globals(sk, pose)
	var o: Vector3 = g[bone].origin
	var from := ((g[child].origin as Vector3) - o).normalized()
	var to := (target - o).normalized()
	var q: Quaternion = Quaternion(from, to) * (g[bone] as Transform3D).basis.get_rotation_quaternion()
	var p := sk.get_bone_parent(bone)
	pose[0][bone] = ((g[p] as Transform3D).basis.get_rotation_quaternion().inverse() * q).normalized()


## Плавное значение по ключам [[t, значение], …].
func _at(keys: Array, t: float) -> Variant:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var k := smoothstep(0.0, 1.0, inverse_lerp(keys[i - 1][0], keys[i][0], t))
			var a: Variant = keys[i - 1][1]
			var b: Variant = keys[i][1]
			return (a as Quaternion).slerp(b, k) if a is Quaternion else lerp(a, b, k)
	return keys[-1][1]


func _reload(idle: Animation) -> Animation:
	var an := Animation.new()
	an.length = RELOAD_LEN
	var base := _pose_at(idle, sk, 0.0)
	var g0 := _globals(sk, base)
	var rh := sk.find_bone(B + "RightHand")
	var lh := sk.find_bone(B + "LeftHand")
	var r0: Vector3 = g0[rh].origin
	var l0: Vector3 = g0[lh].origin
	var rq0: Quaternion = (g0[rh] as Transform3D).basis.get_rotation_quaternion()
	var lq0: Quaternion = (g0[lh] as Transform3D).basis.get_rotation_quaternion()
	# Скелет смотрит в +Z, левая рука — в +X. Пистолет подносится к груди и
	# заваливается рукоятью влево, чтобы левая рука вставила магазин снизу.
	var near := r0 + Vector3(0.015, -0.075, -0.16)
	var tilt := Quaternion(Vector3.BACK, deg_to_rad(38.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-14.0))
	var right_pos := [[0.0, r0], [0.22, near], [0.80, near], [0.86, near + Vector3(0, 0.022, 0)],
		[0.94, near], [1.10, near + Vector3(0, 0.0, 0.012)], [1.18, near], [RELOAD_LEN - 0.06, r0]]
	var right_rot := [[0.0, rq0], [0.22, tilt * rq0], [0.92, tilt * rq0],
		[1.06, Quaternion(Vector3.BACK, deg_to_rad(12.0)) * rq0], [1.20, Quaternion(Vector3.BACK, deg_to_rad(12.0)) * rq0],
		[RELOAD_LEN - 0.06, rq0]]
	# Под рукоятью, на затворе и у подсумка на левом боку.
	var butt := near + Vector3(0.055, -0.075, 0.0)
	var slide := near + Vector3(0.03, 0.065, 0.045)
	var pouch := Vector3(0.155, 0.60, 0.085)
	var to_hip := Quaternion(Vector3.RIGHT, deg_to_rad(85.0)) * lq0
	var palm_up := Quaternion(Vector3.BACK, deg_to_rad(25.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-25.0)) * lq0
	var over := Quaternion(Vector3.BACK, deg_to_rad(-65.0)) * lq0
	var left_pos := [[0.0, l0], [0.16, butt + Vector3(0.03, -0.02, 0.0)], [0.42, pouch], [0.52, pouch],
		[0.76, butt + Vector3(0.02, -0.05, 0.0)], [0.86, butt], [0.92, butt],
		[1.06, slide], [1.16, slide + Vector3(0.0, 0.0, -0.06)], [RELOAD_LEN - 0.06, l0]]
	var left_rot := [[0.0, lq0], [0.16, palm_up], [0.42, to_hip], [0.52, to_hip], [0.76, palm_up], [0.92, palm_up],
		[1.06, over], [1.16, over], [RELOAD_LEN - 0.06, lq0]]
	var look := [[0.0, 0.0], [0.25, 1.0], [0.95, 1.0], [RELOAD_LEN - 0.1, 0.0]]
	var pole_r: Vector3 = g0[sk.find_bone(B + "RightForeArm")].origin + Vector3(-0.06, -0.08, -0.04)
	var pole_l: Vector3 = g0[sk.find_bone(B + "LeftForeArm")].origin + Vector3(0.08, -0.06, -0.06)
	var bones: Array = []
	for side in ["Left", "Right"]:
		for nm in ["Shoulder", "Arm", "ForeArm", "Hand"]:
			bones.append(B + side + nm)
	bones.append_array([B + "Neck", B + "Head"])
	var fingers: Array = []
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		if nm.contains("HandThumb") or nm.contains("HandIndex") or nm.contains("HandMiddle") \
				or nm.contains("HandRing") or nm.contains("HandPinky"):
			fingers.append(nm)
	var frames := int(RELOAD_LEN * FPS)
	for i in frames + 1:
		var t := i / FPS
		var p: Array = [(base[0] as Array).duplicate(), base[1]]
		_ik(p, "Right", _at(right_pos, t), pole_r, _at(right_rot, t))
		_ik(p, "Left", _at(left_pos, t), pole_l, _at(left_rot, t))
		var k: float = _at(look, t)
		var hd := sk.find_bone(B + "Head")
		p[0][hd] = (p[0][hd] as Quaternion) * Quaternion(Vector3.RIGHT, deg_to_rad(16.0) * k)
		for nm in bones:
			_key_rot(an, nm, t, p[0][sk.find_bone(nm)])
	for nm in fingers:
		_key_rot(an, nm, 0.0, base[0][sk.find_bone(nm)])
	return an


# ---------------- ранение: короткий рывок корпуса (смешивается сложением) ----------------

func _hit() -> Animation:
	var an := Animation.new()
	an.length = 0.42
	var jerk := {
		"Spine": Vector3(9, -6, 4), "Spine1": Vector3(8, -7, 4), "Spine2": Vector3(6, -6, 3),
		"Neck": Vector3(-5, 5, -3), "Head": Vector3(10, 8, -5),
		"LeftArm": Vector3(-8, 0, 10), "RightArm": Vector3(-6, 0, -6),
	}
	var env := [[0.0, 0.0], [0.07, 1.0], [0.16, 0.75], [0.42, 0.0]]
	for nm in jerk:
		var rest := sk.get_bone_rest(sk.find_bone(B + nm)).basis.get_rotation_quaternion()
		var e: Vector3 = jerk[nm]
		for i in int(0.42 * FPS) + 1:
			var t := minf(i / FPS, 0.42)
			var k: float = _at(env, t)
			_key_rot(an, B + nm, t, rest * Quaternion.from_euler(e * k * (PI / 180.0)))
	return an


# ---------------- перенос клипа с другого скелета mixamo ----------------

func _retarget(src: Animation, from: Skeleton3D, to: Skeleton3D, fingers: Animation) -> Animation:
	var an := Animation.new()
	an.length = src.length / DEATH_RATE
	var rest_f := _rest_globals(from)
	var rest_t := _rest_globals(to)
	var hips_f := from.find_bone(B + "Hips")
	var hips_t := to.find_bone(B + "Hips")
	var scale := to.get_bone_rest(hips_t).origin.y / from.get_bone_rest(hips_f).origin.y
	var hold := _pose_at(fingers, to, 0.0)
	var pk := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(pk, NodePath(SKEL + B + "Hips"))
	for i in int(src.length * FPS) + 1:
		var sp := _pose_at(src, from, minf(i / FPS, src.length))
		var t := minf(i / FPS, src.length) / DEATH_RATE
		var sg := _globals(from, sp)
		var tg: Array = []
		for b in to.get_bone_count():
			var nm := to.get_bone_name(b)
			var par := to.get_bone_parent(b)
			var pq: Quaternion = tg[par] if par >= 0 else Quaternion.IDENTITY
			var fb := from.find_bone(nm)
			var finger := nm.contains("HandThumb") or nm.contains("HandIndex") or nm.contains("HandMiddle") \
				or nm.contains("HandRing") or nm.contains("HandPinky")
			if fb < 0 or finger:
				tg.append((pq * (hold[0][b] as Quaternion)).normalized())
			else:
				tg.append(((sg[fb] as Transform3D).basis.get_rotation_quaternion()
					* (rest_f[fb] as Quaternion).inverse() * (rest_t[b] as Quaternion)).normalized())
			_key_rot(an, nm, t, (pq.inverse() * (tg[b] as Quaternion)).normalized())
		an.position_track_insert_key(pk, t, (sp[1][hips_f] as Vector3) * scale)
	return an


func _rest_globals(s: Skeleton3D) -> Array:
	var r: Array = []
	for i in s.get_bone_count():
		r.append(s.get_bone_global_rest(i).basis.get_rotation_quaternion())
	return r
