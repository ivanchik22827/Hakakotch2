extends "res://characters/interrogation/game/interrogation.gd"

const Dialogue = preload("res://characters/interrogation/dialogue.gd")
@export var watch_lead := 9.85
@export var performance_strength := 1.0
@onready var actor = $General/AnimationTree.get("parameters/playback")
@onready var guard = $Officer/AnimationTree.get("parameters/playback")
@onready var cigarette = $General/Model/Skeleton3D/Cigarette
var clock := 0.0
var cues: Array[float] = []
var rows := Dialogue.lines(false)
var missed_rows := Dialogue.lines(true)
var walking_sideways := false
var watch_at := INF          ## когда офицер начинает движение к часам
var watch_started := false
var line_serial := 0         ## жесты пролистанных реплик не доигрываются
var queued_point: Variant = null
var ending := false

func _ready() -> void:
	super._ready()
	$General/Model/Skeleton3D.add_child(lower_pose)
	# Dialogue controls stops, including retries. Keep the chapter camera and steps.
	var graph := $General/AnimationTree.tree_root.duplicate() as AnimationNodeStateMachine
	var smoke_in := AnimationNodeStateMachineTransition.new()
	smoke_in.xfade_time = 0.92
	graph.add_transition(&"idle", &"smoking", smoke_in)
	$General/AnimationTree.tree_root = graph
	actor = $General/AnimationTree.get("parameters/playback")
	for i in graph.get_transition_count():
		if graph.get_transition_to(i) == &"left":
			smoke_in.xfade_curve = graph.get_transition(i).xfade_curve
			ramp = maxf(0.05, graph.get_transition(i).xfade_time)
			break
	cues.resize(rows.size())
	cues.fill(100000.0)
	$General/AnimationTree.active = true
	$Officer/AnimationTree.active = true
	actor.start(&"idle")
	cigarette.sample_pose(0.0)
	guard.start(&"listen")

func begin_performance() -> void:
	actor.travel(&"smoking")
	$General/AnimationTree.advance(0.0)

@export var stride_speed := 0.96
@export var draw_time := 1.55
@export var rupture_time := 3.12
@export_range(0, 30, 0.5) var lower_pose_degrees := 9.0
@export_range(-15, 15, 0.5) var wrist_lift_degrees := 5.0

class LowerArmPose extends SkeletonModifier3D:
	var angle := 0.0
	var lift := 0.0
	var grip := 0.0

	# This rig binds all four fingers to the Index chain.
	const GRIP := {
		&"mixamorig_LeftHandIndex1": Vector3(28, 2, 12),
		&"mixamorig_LeftHandIndex2": Vector3(74, 0, -8),
		&"mixamorig_LeftHandIndex3": Vector3(50, 0, 1),
		&"mixamorig_LeftHandThumb1": Vector3(38, 20, 18),
		&"mixamorig_LeftHandThumb2": Vector3(9, -3, -18),
		&"mixamorig_LeftHandThumb3": Vector3(12, -8, -32),
	}

	func _process_modification() -> void:
		if is_zero_approx(angle) and is_zero_approx(grip):
			return
		var sk := get_skeleton()
		var arm := sk.find_bone("mixamorig_LeftArm")
		var pose := sk.get_bone_global_pose(arm)
		var axis := (sk.global_basis.inverse() * Vector3.RIGHT).normalized()
		pose.basis = Basis(axis, angle) * pose.basis
		sk.set_bone_global_pose(arm, pose)
		var hand := sk.find_bone("mixamorig_LeftHand")
		var wrist := sk.get_bone_global_pose(hand)
		wrist.basis = Basis(axis, -lift) * wrist.basis
		sk.set_bone_global_pose(hand, wrist)
		for bone in GRIP:
			var index := sk.find_bone(bone)
			var target := Quaternion.from_euler(GRIP[bone] * (PI / 180.0))
			var current := sk.get_bone_pose_rotation(index)
			sk.set_bone_pose_rotation(index, current.slerp(target, grip))

var lower_pose := LowerArmPose.new()

var ramp := 0.62
var walk_start: Vector3
var walk_end: Vector3
var elapsed := 0.0
var duration_walk := 0.0
var braking := false
var stride_state: StringName
var stride_requested := false

func wait_for_draw() -> void:
	if level.debug_start == 4:
		ending = true
		cues[37] = clock
		actor.start(&"killing")
		$General/AnimationTree.advance(0.0)
		$General/AnimationTree.advance(maxf(0.0, rupture_time - 0.65))
	var start := clock
	while clock - start < 12.0:
		if actor.get_current_node() == &"killing" and actor.get_current_play_position() >= rupture_time:
			# Hold the last clear pose while its silhouette turns into glyphs.
			$General/AnimationTree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			return
		await Game.frame()

func _process(delta: float) -> void:
	super._process(delta)
	if not _look_enabled and not ending:
		return
	if ending and actor.get_current_node() == &"killing":
		var t: float = actor.get_current_play_position()
		lower_pose.grip = smoothstep(draw_time - 0.26, draw_time + 0.12, t)
		$LeftHand/Prop.visible = t >= draw_time
		var weight := smoothstep(2.35, 2.95, t)
		lower_pose.angle = deg_to_rad(lower_pose_degrees) * weight
		lower_pose.lift = deg_to_rad(wrist_lift_degrees) * weight
	if level.debug_start == 0 and clock < cigarette.release_time and clock + delta >= cigarette.release_time:
		cigarette.release_from_hand()
	clock += delta
	if level.debug_start == 0:
		cigarette.sample_pose(clock)
	$General/Model/Skeleton3D/Performance.perform(clock, cues, performance_strength)
	$Officer/Model/Skeleton3D/Performance.acknowledge(clock, cues, performance_strength)
	if walking_sideways:
		_stride_step(delta)
	_watch_step(delta)
	var offset := cam.global_position - general.global_position
	var yaw := atan2(offset.x, offset.z)
	general.rotation.y = lerp_angle(general.rotation.y, yaw, 1.0-exp(-delta*7.0))
	_focus_yaw = lerpf(_focus_yaw, yaw * 0.49, 1.0-exp(-delta*4.5))

## Офицер смотрит на часы к своей реплике (10). Если её открыли раньше, движение ускоряется.
func _watch_step(delta: float) -> void:
	if not watch_started:
		if clock >= minf(watch_at, cues[10]):
			watch_started = true
			guard.start(&"watch")
	elif clock > cues[10] and guard.get_current_node() == &"watch" and guard.get_current_play_position() < watch_lead:
		$Officer/AnimationTree.advance(delta * 2.0)


func _move_to(point: Vector3) -> void:
	if walking_sideways:
		queued_point = point
		return
	walk_start = general.global_position
	walk_end = point
	var distance := absf(point.x - walk_start.x)
	if distance < 0.08:
		return
	duration_walk = maxf(distance / stride_speed, ramp) + ramp
	elapsed = 0.0
	braking = false
	walking_sideways = true
	stride_state = &"left" if point.x > walk_start.x else &"right"
	stride_requested = false

# Integrate the same smoothstep envelope as the demo's crossfade.
func _stride(t: float) -> float:
	var u := t / ramp
	return u*u*u*(1.0-0.5*u)*ramp/(duration_walk-ramp)

func _stride_step(delta: float) -> void:
	# The first cue can arrive during the automatic smoking -> idle fade.
	if not stride_requested:
		if actor.get_current_node() != &"idle" or actor.get_fading_from_node() != &"":
			return
		actor.travel(stride_state)
		stride_requested = true
		return
	if elapsed == 0.0 and actor.get_current_node() != stride_state:
		return
	elapsed = minf(elapsed + delta, duration_walk)
	var weight := (elapsed - ramp * 0.5) / (duration_walk - ramp)
	if elapsed < ramp:
		weight = _stride(elapsed)
	elif elapsed >= duration_walk - ramp:
		weight = 1.0 - _stride(duration_walk-elapsed)
		if not braking:
			braking = true
			actor.travel(&"idle")
	var point := walk_start.lerp(walk_end, weight)
	point.z -= 0.21 * weight * (1.0-weight) * pow(walk_end.x-walk_start.x,2)
	general.global_position = point
	walking_sideways = elapsed < duration_walk
	if not walking_sideways and queued_point != null:
		var point_next: Vector3 = queued_point
		queued_point = null
		_move_to(point_next)

func cue(text: String, duration: float) -> void:
	if text.is_empty():
		return
	if text.begins_with(Lines.RETORT[0]):
		cues[31] = minf(clock, cues[31])
		return
	line_serial += 1
	var serial := line_serial
	for i in rows.size():
		var row: Array = rows[i]
		if (row[2] == "" or not text.begins_with(row[2])) and text != missed_rows[i][2]:
			continue
		cues[i] = clock
		match i:
			3: _move_to($GenPath/P3.global_position)
			6: _move_to($GenPath/P0.global_position)
			8:
				_move_to($GenPath/P2.global_position)
				var next: Array = Lines.L_INTERRO_INTRO[6]
				watch_at = clock + maxf(0.0, duration + Game.read_time(next[1], next[2]) + 0.7 - watch_lead)
			12: _move_to($GenPath/P1.global_position)
			14, 28: _move_to($Front.global_position)
			16, 19, 26: _move_to($GenPath/P2.global_position)
			22, 27: _move_to($GenPath/P0.global_position)
			23: _move_to($Front.global_position)
			36:
				await level.hud.line_over
				ending = true
				cues[37] = clock
				actor.travel(&"turn")
		if i == 29:
			cues[30] = clock + duration * 0.5
		if row.size() == 5:
			await level.wait(minf(row[4], duration*0.45))
			while walking_sideways:
				await Game.frame()
			if line_serial == serial:
				actor.travel(row[3])
		return
