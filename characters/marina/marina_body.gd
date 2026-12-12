extends Node3D

const SWIM := preload("res://characters/marina/Swimming.fbx")
const EDGE := preload("res://characters/marina/Swimming To Edge.fbx")
const CENTER := Vector3(0, 0.84, 0)
const CONTACT := 5.08

@export var suit: Material
@export var reach_enabled := true
@export_range(0.5, 3.0) var reach_duration := 1.85
@export_range(0.0, 70.0) var lift_degrees := 49.0

@export_group("Захват")
@export_range(-30.0, 45.0) var hold_look_up := 15.0   ## на сколько градусов взгляд у пульта поднят выше клипа
@export var palm := Vector2(0.085, 0.018)             ## от запястья до ручки: вдоль пальцев и вглубь ладони, м
@export var curl := Vector3(72, 78, 45)               ## сгиб фаланг на ручке, градусы

@export_group("Темп")
@export var idle_rate := 0.53
@export var swim_rate := 1.25

var _clips: Array[Animation] = []
var _tracks: Array[PackedInt32Array] = []
var _idle_time := 0.0
var _swim_time := 0.0
var _reach := 0.0
var _holding := false
var _edge_time := CONTACT
var _target := Transform3D.IDENTITY
var _hands: Array[Node3D] = []    ## куда ложатся кисти: левая, правая
var _arms: Array[Dictionary] = []
var _look: Node3D                 ## куда смотрит лицо; без маркера работает hold_look_up
var _neck: int
var _head: int
@onready var rig := $Model.find_children("*", "Skeleton3D")[0] as Skeleton3D


func _ready() -> void:
	for mesh in $Model.find_children("*", "MeshInstance3D"):
		mesh.material_override = suit
	_register($Model)
	for scene in [SWIM, EDGE]:
		var source: Node = scene.instantiate()
		_register(source)
		source.free()
	_neck = rig.find_bone("mixamorig_Neck")
	_head = rig.find_bone("mixamorig_Head")
	_arms = [_arm("Left", 1.0), _arm("Right", -1.0)]
	rig.reset_bone_poses()
	$Model.position = CENTER - $Model.basis * rig.get_bone_rest(0).origin
	animate(0, 0, Basis.IDENTITY, Vector3.ZERO)


# Sample only rotations. The controller owns translation, including during docking.
func _register(source: Node) -> void:
	var player := source.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
	player.active = false
	var clip := player.get_animation(player.get_animation_list()[0])
	_clips.append(clip)
	var indices := PackedInt32Array()
	for bone in rig.get_bone_count():
		var path := NodePath("Skeleton3D:" + rig.get_bone_name(bone))
		indices.append(clip.find_track(path, Animation.TYPE_ROTATION_3D))
	_tracks.append(indices)


func _sample(index: int, bone: int, time: float) -> Quaternion:
	var track := _tracks[index][bone]
	if track < 0:
		return rig.get_bone_rest(bone).basis.get_rotation_quaternion()
	return _clips[index].rotation_track_interpolate(track, time)


## point — поза корпуса. Если внутри есть HandL и HandR, кисти берутся за них:
## начало маркера на ручке, −Z смотрит вдоль пальцев, −Y — куда давит ладонь.
## Необязательный Look — точка, на которую она смотрит (например, верхний монитор).
func approach(point: Node3D) -> void:
	_holding = true
	_look = point.get_node_or_null("Look")
	_hands.clear()
	if point.has_node("HandL") and point.has_node("HandR"):
		_hands = [point.get_node("HandL"), point.get_node("HandR")]
	# Wrist midpoint at CONTACT relative to the fixed hips, in model space.
	var wrist := Vector3(-0.035, 0.135, 0.31)
	var desk := Vector3(0, 1.03, -0.63)
	_target = point.global_transform * Transform3D(Basis.IDENTITY, desk - $Model.basis * wrist)


func release() -> void:
	_holding = false


func animate(delta: float, swim: float, roll: Basis, drift: Vector3) -> void:
	_idle_time = fposmod(_idle_time + delta * idle_rate, _clips[0].length)
	_swim_time = fposmod(_swim_time + delta * swim_rate, _clips[1].length)
	_reach = move_toward(_reach, float(_holding), delta / (reach_duration if _holding else 1.25))
	var reach := smoothstep(0.0, 1.0, _reach)
	var pose := Transform3D(roll, CENTER + drift)
	if reach > 0:
		# The target stays in world space, so it does not swing when the player turns on release.
		pose = pose.interpolate_with(get_parent().global_transform.affine_inverse() * _target, reach)
	if _holding:
		_edge_time = lerpf(3.25, CONTACT, _reach)
	transform = Transform3D(pose.basis, pose.origin - pose.basis * CENTER)
	for bone in rig.get_bone_count():
		var q := _sample(0, bone, _idle_time).slerp(_sample(1, bone, _swim_time), swim)
		if bone == _neck or bone == _head:
			var share := 0.58 if bone == _neck else 0.42
			q *= Quaternion(Vector3.RIGHT, -deg_to_rad(lift_degrees) * swim * share)
		if reach > 0:
			q = q.slerp(_sample(2, bone, _edge_time), reach)
			if bone == _neck or bone == _head:
				q *= Quaternion(Vector3.RIGHT, -deg_to_rad(hold_look_up) * reach * 0.5)
		rig.set_bone_pose_rotation(bone, q)
	if reach > 0 and _look != null:
		_watch(_look.global_position, reach)
	if reach > 0 and not _hands.is_empty():
		# Руки тянутся к ручке ещё на подлёте, пальцы смыкаются в самом конце.
		for i in 2:
			_grab(_arms[i], _hands[i].global_transform, smoothstep(0.35, 0.9, _reach), smoothstep(0.8, 1.0, _reach))


## Доворачивает шею и голову по вертикали, пока лицо не посмотрит на точку.
func _watch(point: Vector3, weight: float) -> void:
	var head := rig.get_bone_global_pose(_head)
	var eyes := head.origin + head.basis.orthonormalized() * Vector3(0, 0.05, 0.05)
	var way := rig.global_transform.affine_inverse() * point - eyes
	var face := head.basis.z
	var turn := atan2(face.y, Vector2(face.x, face.z).length()) - atan2(way.y, Vector2(way.x, way.z).length())
	for bone in [_neck, _head]:
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.orthonormalized()
		var axis := (parent.transposed() * Vector3.RIGHT).normalized()
		rig.set_bone_pose_rotation(bone, Quaternion(axis, turn * weight * 0.5) * rig.get_bone_pose_rotation(bone))


# ------------------------------------------------------------- кисти на ручке
## Кости руки и их оси в позе покоя. side: левая +1, правая −1 (ось X скелета).
func _arm(prefix: String, side: float) -> Dictionary:
	var bones := PackedInt32Array()
	for part in ["Arm", "ForeArm", "Hand", "HandIndex1", "HandIndex2", "HandIndex3", "HandThumb2"]:
		bones.append(rig.find_bone("mixamorig_" + prefix + part))
	var at: Array[Vector3] = []
	for bone in bones:
		at.append(rig.get_bone_global_rest(bone).origin)
	var upper := at[1] - at[0]
	var lower := at[2] - at[1]
	var fingers := (at[4] - at[2]).normalized()
	var palm_dir := (fingers.cross(at[6] - at[2]) * side).normalized()
	return {
		"bones": bones, "side": side, "upper": upper.length(), "lower": lower.length(),
		"upper_axes": _axes(upper, upper.cross(lower)), "lower_axes": _axes(lower, upper.cross(lower)),
		"hand_axes": _axes(fingers, palm_dir), "curl_axis": fingers.cross(palm_dir),
	}


static func _axes(along: Vector3, across: Vector3) -> Basis:
	var y := along.normalized()
	var x := across.slide(y).normalized()
	return Basis(x, y, x.cross(y))


## Двухзвенная IK: запястье приходит к ручке, локоть смотрит вниз и в сторону.
func _grab(arm: Dictionary, grip: Transform3D, weight: float, fist: float) -> void:
	if weight <= 0.0:
		return
	var bones: PackedInt32Array = arm.bones
	var spot := rig.global_transform.affine_inverse() * grip
	var size := rig.global_basis.get_scale().x
	var fingers := -spot.basis.z.normalized()
	var press := -spot.basis.y.normalized()
	var wrist := spot.origin - (fingers * palm.x + press * palm.y) / size
	var shoulder := rig.get_bone_global_pose(bones[0]).origin
	var a: float = arm.upper
	var b: float = arm.lower
	var line := wrist - shoulder
	var way := line.normalized()
	var far := clampf(line.length(), absf(a - b) * 1.05, (a + b) * 0.985)
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var pole := Vector3(arm.side * 0.65, -0.75, -0.3).slide(way).normalized()
	var elbow := shoulder + way * along + pole * sqrt(maxf(0.0, a * a - along * along))
	var upper := elbow - shoulder
	var lower := shoulder + way * far - elbow
	var hinge := upper.cross(lower)

	var arm_turn: Basis = _axes(upper, hinge) * arm.upper_axes.transposed()
	var lower_turn: Basis = _axes(lower, hinge) * arm.lower_axes.transposed()
	var hand_turn: Basis = _axes(fingers, press) * arm.hand_axes.transposed()
	# Половину разворота ладони берёт на себя предплечье, иначе рукав перекрутится у запястья.
	var relative := (hand_turn * lower_turn.transposed()).get_rotation_quaternion()
	var axis := lower.normalized()
	var twist := 2.0 * atan2(Vector3(relative.x, relative.y, relative.z).dot(axis), relative.w)
	lower_turn = Basis(axis, wrapf(twist, -PI, PI) * 0.55) * lower_turn

	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bones[0])).basis.orthonormalized()
	var turns: Array[Basis] = [arm_turn, lower_turn, hand_turn]
	for i in 3:
		var world := turns[i] * rig.get_bone_global_rest(bones[i]).basis.orthonormalized()
		_mix(bones[i], (parent.transposed() * world).get_rotation_quaternion(), weight)
		parent = world
	for i in 3:
		var rest := rig.get_bone_global_rest(bones[3 + i]).basis.orthonormalized()
		var bend := Quaternion((rest.transposed() * (arm.curl_axis as Vector3)).normalized(), deg_to_rad(curl[i]) * fist)
		_mix(bones[3 + i], rig.get_bone_rest(bones[3 + i]).basis.get_rotation_quaternion() * bend, weight)


func _mix(bone: int, rotation_to: Quaternion, weight: float) -> void:
	rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(rotation_to, weight))
