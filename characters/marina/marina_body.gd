extends Node3D

const SWIM := preload("res://characters/marina/Swimming.fbx")
const EDGE := preload("res://characters/marina/Swimming To Edge.fbx")
const CENTER := Vector3(0, 0.84, 0)
const CONTACT := 5.08

@export var suit: Material
@export var reach_enabled := true
@export_range(0.5, 3.0) var reach_duration := 1.85
@export_range(0.0, 70.0) var lift_degrees := 49.0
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


func approach(point: Node3D) -> void:
	_holding = true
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
		rig.set_bone_pose_rotation(bone, q)

