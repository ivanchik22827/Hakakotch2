extends Node3D
## Вера в главе: готовая модель characters/vera со своим AnimationTree.
## Ходьбой, камерой и стрельбой управляет scripts/player.gd, а этот узел
## только переводит состояние игрока в параметры дерева. Собственный
## контроллер модели (движение, ввод, камера, HUD) выключен.
##
##   стоит            exp_mode, Idle
##   шаг / бег        exp_mode, Crouched Walking → Running
##   присед           aim_mode, стойка stand_to_kneel → kneel → kneel_to_stand
##   идёт пригнувшись exp_mode, Crouched Walking (в прицеле — руки с пистолетом)
##   прицел           aim_mode, pistol idle / walk / backward / strafe
##   выстрел          OneShot «Pistol recoil»
##   перезарядка      OneShot extra/reload, ранение — extra/hit, смерть — extra/death

const WALK := 2.0      ## родная скорость клипов, м/с
const RUN := 4.2
const AIM := 1.45
## Шаг и бег — разные клипы разной длины, их смесь путает ноги. Поэтому клип
## всегда один: быстрее GAIT_UP — бег, медленнее GAIT_DOWN — шаг.
const GAIT_UP := 3.6
const GAIT_DOWN := 3.1

@onready var body: CharacterBody3D = $Body
@onready var tree: AnimationTree = $Body/AnimationTree
@onready var spine: SkeletonModifier3D = $Body/Facing/Model/Skeleton3D/AimPitch
@onready var muzzle: Node3D = $Body/Facing/Model/HandSocket/Grip/Muzzle
@onready var owner_body := get_parent() as CharacterBody3D

var _pose := "stand"
var _aiming := false
var _crouching := false
var _pitch := 0.0
var _look := 0.0
var _mode := ""
var _aim_w := 0.0
var _hold := 0.0
var _blend := -1.0
var _running := false
var _aim_blend := Vector2.ZERO
var _prev := Vector3.ZERO
var _breath := 0.0
var _mouse := Input.MOUSE_MODE_VISIBLE


func _enter_tree() -> void:
	_mouse = Input.mouse_mode


func _ready() -> void:
	# Контроллер модели в своём _ready() захватывает мышь — в главе это решает уровень.
	Input.mouse_mode = _mouse
	body.set_physics_process(false)
	body.set_process_unhandled_input(false)
	body.collision_layer = 0
	body.collision_mask = 0
	($Body/Collision as CollisionShape3D).disabled = true
	$Body/CameraPivot.queue_free()
	$Body/HUD.queue_free()
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	(body.get("gun") as Node3D).visible = true


func get_pose() -> String:
	return _pose


func pose(p: String) -> void:
	if p == _pose:
		return
	if p == "dead":
		body.die()
	elif _pose == "dead":
		_revive()
	_pose = p


func _revive() -> void:
	body.dead = false
	_mode = ""
	_blend = -1.0
	tree.set("parameters/isAlive/transition_request", "alive")
	tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


## Каждый физический кадр из player.gd. look — куда смотрит камера
## относительно тела (для поворота головы), рад.
func update_state(aiming: bool, crouching: bool, pitch: float, look: float) -> void:
	_aiming = aiming
	_crouching = crouching
	_pitch = pitch
	_look = look


func fire() -> void:
	tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	body.base_flash_energy = 0.0
	body.flash_time = body.FLASH_DURATION * 0.72
	body.flash_scale = randf_range(0.48, 0.69)
	body.call("_update_flash")


func reload(duration: float) -> void:
	body.reload(duration)


func hit() -> void:
	body.play_hit()


## Пистолет уже поднят — пули и вспышка идут из ствола.
func muzzle_ready() -> bool:
	return _aim_w > 0.6


func muzzle_position() -> Vector3:
	return muzzle.global_position


func _physics_process(delta: float) -> void:
	if body.flash_time > 0.0:
		body.flash_time = maxf(0.0, body.flash_time - delta)
		body.call("_update_flash")
	var v := owner_body.get_real_velocity() if owner_body else Vector3.ZERO
	v.y = 0.0
	var speed := v.length()
	var local := global_basis.orthonormalized().inverse() * v
	if _pose == "dead":
		_settle(delta, Vector3.ZERO)
		return
	# Что играет: присед на месте и прицел стоя — aim_mode, остальное — exp_mode.
	var moving := speed > 0.25
	var want := "explore"
	if _crouching:
		want = "kneel"
	elif _aiming:
		want = "aim"
	_switch(want, moving)
	# Исследование: −1 стоит, 0 шаг, 1 бег. Темп клипа — по настоящей скорости.
	if speed > GAIT_UP:
		_running = true
	elif speed < GAIT_DOWN:
		_running = false
	var run := _running and want != "sneak"
	var b := -1.0
	if moving:
		b = 1.0 if run else 0.0
	_blend = lerpf(_blend, b, 1.0 - exp(-11.0 * delta))
	tree.set("parameters/exp_mode_locomotion/blend_amount", _blend)
	tree.set("parameters/explore_speed/scale", clampf(speed / 0.85 / (RUN if run else WALK), 0.7, 1.65) * 0.8 / (1.0 if run else 1.4) if moving else 1.0)
	# Пистолет в вытянутых руках поверх ходьбы пригнувшись.
	_hold = move_toward(_hold, 1.0 if _aiming and want == "sneak" else 0.0, delta * 6.0)
	tree.set("parameters/aim_walk/blend_amount", _hold)
	_aim_blend = _aim_blend.lerp((Vector2(local.x, -local.z) / AIM).limit_length(1.0), 1.0 - exp(-20.0 * delta))
	tree.set("parameters/aim_mode_locomotion/blend_position", _aim_blend)
	tree.set("parameters/aim_speed/scale", clampf(speed / 0.85 / AIM, 1.0, 1.8) * 0.8 / 1.4 if moving else 1.0)
	_aim_w = move_toward(_aim_w, 1.0 if _aiming else 0.0, delta * 6.0)
	spine.pitch = _pitch * _aim_w
	_settle(delta, v)


func _switch(want: String, moving: bool) -> void:
	if want == _mode:
		return
	var was := _mode
	var stance := String(tree.get("parameters/aim_stance/current_state"))
	match want:
		"kneel":
			_request("locomotion_mode", "aim_mode")
			_request("aim_stance", "kneel" if was == "sneak" else "stand_to_kneel")
		"aim":
			_request("locomotion_mode", "aim_mode")
			_request("aim_stance", "kneel_to_stand" if was == "kneel" and not moving else "stand")
		"sneak":
			_request("locomotion_mode", "exp_mode")
		"explore":
			# С колена сначала встаёт, потом опускает пистолет; на ходу — сразу.
			if was == "kneel" and not moving and stance != "stand":
				_mode = "rising"
				_request("aim_stance", "kneel_to_stand")
				return
			if was == "rising" and not moving and stance == "kneel_to_stand":
				return
			_request("aim_stance", "stand")
			_request("locomotion_mode", "exp_mode")
	_mode = want


func _request(node: String, state: String) -> void:
	tree.set("parameters/%s/transition_request" % node, state)


## Наклон корпуса от разгона и торможения, взгляд в сторону камеры, дыхание.
func _settle(delta: float, v: Vector3) -> void:
	var acc := global_basis.orthonormalized().inverse() * (v - _prev) / delta
	_prev = v
	var dead := _pose == "dead"
	var lean := Vector2(acc.x, -acc.z).limit_length(15.0) / 15.0
	lean.y += 0.38 * maxf(0.0, _blend)
	lean *= deg_to_rad(6.0) * (1.0 - 0.85 * _aim_w)
	spine.lean = spine.lean.lerp(Vector2.ZERO if dead else lean, 1.0 - exp(-10.0 * delta))
	var turn := 0.0 if dead or absf(_look) > 2.2 else clampf(_look * 0.55, -0.6, 0.6) * (1.0 - _aim_w)
	spine.head_turn = lerpf(spine.head_turn, turn, 1.0 - exp(-8.0 * delta))
	if dead:
		spine.pitch = lerpf(spine.pitch, 0.0, 1.0 - exp(-8.0 * delta))
	_breath = fmod(_breath + delta * TAU / 3.6, TAU)
	spine.breath = 0.0 if dead else sin(_breath) * (1.0 - smoothstep(0.0, WALK, v.length())) * 0.003
