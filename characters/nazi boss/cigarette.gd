@tool
extends Node3D

## In the editor, preview the grip at 0 and the lips at 1.
@export_range(0.0, 1.0, 0.01) var preview_at_lips := 0.0
@export var preview_lit := false
@export var raise_interval := Vector2(3.38, 3.88)
@export var lower_interval := Vector2(8.32, 8.66)
@export_range(11.5, 11.95, 0.01) var release_time := 11.7
@export var landing_point := Vector2(-0.36, 0.33)
@onready var grip: Marker3D = $"../Fingers/CigaretteGrip"
@onready var lips: Marker3D = $"../Head/CigaretteLips"
var mouth_weight := 0.0
var _time := 0.0
var _last_sample := -1.0
var _trail := PackedVector3Array()
const TRAIL_STEP := 0.05
var _release_pose: Transform3D
var _rest_center: Vector3
var _air_time: float
var _drop_scale: float

func _ready() -> void:
	_trail.resize(32)
	set_process(Engine.is_editor_hint())
	if not Engine.is_editor_hint():
		hide()
		get_parent().skeleton_updated.connect(_place)

func _process(delta: float) -> void:
	if is_instance_valid(grip) and is_instance_valid(lips):
		mouth_weight = preview_at_lips
		_time += delta
		_place()

func sample_pose(t: float) -> void:
	visible = t >= 2.9
	mouth_weight = smoothstep(raise_interval.x, raise_interval.y, t) * (1.0-smoothstep(lower_interval.x, lower_interval.y, t))
	_time = t
	_place()

func _place() -> void:
	# Both markers locate the filter end. Local +Y points to the ember.
	var hand_pose: Transform3D = grip.get_parent().transform * grip.transform
	var mouth_pose: Transform3D = lips.get_parent().transform * lips.transform
	if not Engine.is_editor_hint() and _time >= release_time:
		global_transform = _drop_pose(_time - release_time)
	else:
		transform = hand_pose.interpolate_with(mouth_pose, mouth_weight)
	if visible and has_node("Tip/Ignition"):
		_update_burn()

func release_from_hand() -> void:
	var rig := get_parent() as Skeleton3D
	var fingers := grip.get_parent() as BoneAttachment3D
	_release_pose = rig.global_transform * rig.get_bone_global_pose(fingers.bone_idx) * grip.transform
	_drop_scale = _release_pose.basis.y.length()
	_rest_center = rig.global_position + rig.global_basis.orthonormalized() * Vector3(landing_point.x, 0.0035 * _drop_scale, landing_point.y)
	var height := (_release_pose * Vector3(0,0.031,0)).y - _rest_center.y
	_air_time = (sqrt(0.36 + 19.62 * maxf(height, 0.01)) - 0.6) / 9.81

func _drop_pose(elapsed: float) -> Transform3D:
	# Playback time drives the short fall, bounce and slide, including on rewind.
	var u := clampf(elapsed / _air_time, 0.0, 1.0)
	var after := maxf(0.0, elapsed - _air_time)
	var settle := 1.0 - pow(1.0 - minf(after / 0.22, 1.0), 2.0)
	var center := _release_pose * Vector3(0,0.031,0)
	var basis := _release_pose.basis.orthonormalized()
	var axis := Vector3.UP.cross(basis.y).normalized()
	var tilt := asin(clampf(basis.y.y,-1.0,1.0))
	basis = Basis(Vector3.UP, 0.42*u + 0.27*settle) * Basis(axis, (TAU + tilt)*u) * basis
	var altitude := center.y - 0.6*elapsed - 4.905*elapsed*elapsed
	center = center.lerp(_rest_center, 0.84*u + 0.16*settle)
	center.y = maxf(_rest_center.y, altitude)
	center.y += maxf(0.0, after * (0.52 - 4.905*after))
	center.y = maxf(center.y, _rest_center.y + absf(basis.y.y)*0.031*_drop_scale)
	basis = basis.scaled(Vector3.ONE*_drop_scale)
	return Transform3D(basis, center - basis.y*0.031)

func _update_burn() -> void:
	var t := _time
	if Engine.is_editor_hint():
		t = 7.0 if preview_lit else 0.0
	var flame := smoothstep(5.87,6.04,t) * (1.0-smoothstep(6.33,6.62,t))
	var lit := smoothstep(6.01,6.32,t)
	var draw := smoothstep(6.30,7.1,t) * (1.0-smoothstep(8.13,8.93,t))
	var heat := lit * (0.38 + 0.6*draw + 0.034*sin(_time*13.0)) * (1.0-smoothstep(12.41,12.67,t))
	$Paper.set_instance_shader_parameter("burn", smoothstep(6.03,6.68,t)*0.55 + smoothstep(6.68,12.9,t)*0.45)
	$Paper.set_instance_shader_parameter("heat", heat)
	$Tip/Ignition.set_instance_shader_parameter("flame", flame)
	$Tip/Ignition.set_instance_shader_parameter("ember", heat)
	$Tip/Ignition.set_instance_shader_parameter("phase", _time)
	$Tip/Glow.light_energy = flame*0.17 + heat*0.024
	$Tip/Smoke.visible = lit > 0.0 and t < 14.1
	if not $Tip/Smoke.visible:
		_last_sample = -1.0
		return
	var tip: Vector3 = $Tip.global_position
	if _last_sample < 0.0 or _time < _last_sample or _time-_last_sample > 0.15:
		_trail.fill(tip)
		_last_sample = _time
	while _time-_last_sample >= TRAIL_STEP:
		for i in range(_trail.size()-1, 0, -1):
			_trail[i] = _trail[i-1]
		_last_sample += TRAIL_STEP
	_trail[0] = tip
	var smoke: ShaderMaterial = $Tip/Smoke.material_override
	smoke.set_shader_parameter("trail", _trail)
	smoke.set_shader_parameter("fraction", (_time-_last_sample)/TRAIL_STEP)
	smoke.set_shader_parameter("phase", _time)
	smoke.set_shader_parameter("age", t-6.01)
	smoke.set_shader_parameter("extinguished", maxf(0.0,t-12.55))
