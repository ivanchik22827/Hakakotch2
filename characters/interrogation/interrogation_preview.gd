extends Node3D

const Dialogue = preload("res://characters/interrogation/dialogue.gd")
@export_range(0.0, 15.6, 0.05) var watch_frame := 11.5
@export_range(0.0, 4.4, 0.05) var watch_line_offset := 1.65
@export var failed_replies := false
@export_range(0.0, 1.5, 0.05) var performance_strength := 1.0
@onready var boss: Node3D = $Krause
@onready var main: AnimationTree = $Krause/AnimationTree
@onready var extra: AnimationTree = $Officer/AnimationTree
@onready var actor: AnimationNodeStateMachinePlayback = main.get("parameters/playback")
@onready var officer: AnimationNodeStateMachinePlayback = extra.get("parameters/playback")
@onready var origin := boss.position
@onready var eye: Camera3D = $Eyes
@onready var eye_origin := eye.position
@onready var cigarette := $Krause/Model/Skeleton3D/Cigarette
@onready var performance := $Krause/Model/Skeleton3D/Performance
@onready var response := $Officer/Model/Skeleton3D/Performance

var script_lines: Array
var starts: Array[float] = []
var duration := 0.0
var clock := 0.0
var line := -1
var watch_at := 0.0
var watch_played := false
var gesture_played := false
var walking := false
var braking := false
var ramp := 0.62
var from_x := 0.0
var walk_time := 0.0
var paused := false
var free_look := Vector2.ZERO
var look_target := Vector2.ZERO

func _ready() -> void:
	for tree in [main, extra]:
		tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		tree.active = true
	_build()
	var graph := main.tree_root as AnimationNodeStateMachine
	for i in graph.get_transition_count():
		if graph.get_transition_to(i) == &"left":
			ramp = maxf(0.05, graph.get_transition(i).xfade_time)
			break
	seek(0.0)

func _build() -> void:
	script_lines = Dialogue.lines(failed_replies)
	starts.clear()
	duration = 0.0
	for row in script_lines:
		starts.append(duration)
		if row[2] == Dialogue.WATCH_LINE:
			watch_at = duration + watch_line_offset - watch_frame
		duration += row[0]

func _process(delta: float) -> void:
	free_look = free_look.lerp(look_target, 1.0-exp(-11.0*delta))
	if not paused and clock < duration:
		_step(minf(delta, duration - clock))
	_view()

func _step(dt: float) -> void:
	# Sample the exact hand pose even when a seek crosses the release frame.
	if clock < cigarette.release_time and clock + dt > cigarette.release_time:
		var before: float = cigarette.release_time - clock
		_step(before)
		dt -= before
	clock += dt
	while line+1 < starts.size() and clock >= starts[line+1]:
		line += 1
		gesture_played = false
		var cue: Array = script_lines[line]
		if cue.size() == 4:
			from_x = boss.position.x - origin.x
			walk_time = maxf(absf(cue[3] - from_x) / 0.96, ramp) + ramp
			walking = true
			braking = false
			actor.travel(&"left" if cue[3] > from_x else &"right")
	var row: Array = script_lines[line]
	var t := clock - starts[line]
	if walking:
		# Integrate the same smoothstep curve used to blend the stride.
		var weight := (t - ramp * 0.5) / (walk_time - ramp)
		if t < ramp:
			weight = _stride(t)
		elif t >= walk_time - ramp:
			weight = 1.0 - _stride(maxf(0.0, walk_time - t))
			if not braking:
				braking = true
				actor.travel(&"idle")
		var x := lerpf(from_x, row[3], weight)
		boss.position = origin + Vector3(x, 0.0, x*x*0.31)
		boss.rotation.y = atan2(-x, eye_origin.z - boss.position.z)
		if t >= walk_time:
			walking = false
	if row.size() == 5 and not gesture_played and t >= row[4]:
		gesture_played = true
		actor.travel(row[3])
	if not watch_played and clock >= watch_at:
		watch_played = true
		officer.travel(&"watch")
	main.advance(dt)
	extra.advance(dt)
	if clock == cigarette.release_time:
		cigarette.release_from_hand()

func _stride(seconds: float) -> float:
	var u := seconds / ramp
	return u*u*u * (1.0 - 0.5*u) * ramp / (walk_time - ramp)

func _view() -> void:
	cigarette.sample_pose(clock)
	performance.perform(clock, starts, performance_strength)
	response.acknowledge(clock, starts, performance_strength)
	var row: Array = script_lines[line]
	var parts := String(row[2]).split("|")
	$HUD/Dialogue/Speaker.text = row[1] if row[2] != "" else ""
	$HUD/Dialogue/Original.text = parts[0] if parts.size() > 1 else ""
	$HUD/Dialogue/Text.text = parts[-1]
	$HUD/Dialogue.modulate.a = minf(1.0, (clock - starts[line])*9.0)
	var focus := smoothstep(watch_at+watch_frame-2.0, watch_at+watch_frame-0.45, clock) * (1.0-smoothstep(watch_at+watch_frame+1.4, watch_at+watch_frame+3.0, clock))
	var wake := 1.0 - smoothstep(0.0, 4.2, clock)
	eye.fov = 46.0 - 4.0 * focus - 5.0 * smoothstep(starts[26],starts[34],clock)
	eye.position = eye_origin + Vector3(0, 0.005*sin(clock*1.8), 0)
	var turn := atan2(boss.position.x, eye.position.z - boss.position.z)
	eye.rotation = Vector3(-0.27*wake + 0.002*sin(clock*1.65) + free_look.y, -lerpf(turn*0.54, 0.39, focus) + free_look.x, 0.018*wake)
	$HUD/Lids.material.set_shader_parameter("opening", smoothstep(0.0, 2.8, clock) * (1.0 - 0.83*exp(-pow((clock-1.35)/0.19,2.0))))
	$HUD/Guide.text = "%s   %02d:%02d     %s     ← →  реплика     пробел  пауза     W  часы     F  финал     B  ответы     R  заново     H  скрыть" % ["Ⅱ" if paused else "▶", int(clock)/60, int(clock)%60, "провал" if failed_replies else "молчание"]

func seek(seconds: float) -> void:
	var target := clampf(seconds, 0.0, duration)
	if target < clock or line < 0:
		clock = 0.0
		line = -1
		boss.position = origin
		boss.rotation.y = 0
		walking = false
		watch_played = false
		actor.start(&"smoking")
		officer.start(&"listen")
		_step(0.0)
	while clock < target:
		_step(minf(0.05, target-clock))
	_view()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		look_target = (look_target-event.relative*0.003).clamp(Vector2(-0.85,-0.6),Vector2(0.85,0.55))
	if event is InputEventMouseButton and not event.pressed:
		look_target = Vector2.ZERO
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: paused = not paused
			KEY_LEFT:
				var i := maxi(0,line-1)
				if script_lines[i][0] == 0.0: i -= 1
				seek(starts[i]+0.15)
			KEY_RIGHT: seek(starts[mini(line+1,starts.size()-1)]+0.15)
			KEY_W: seek(watch_at+watch_frame-2.5)
			KEY_F: seek(starts[-4]+0.15)
			KEY_R: seek(0.0)
			KEY_H: $HUD/Guide.visible = not $HUD/Guide.visible
			KEY_B:
				failed_replies = not failed_replies
				_build()
				seek(starts[15])
