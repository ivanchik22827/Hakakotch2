extends CharacterBody3D

signal fired(hit: Dictionary)

const Bullet = preload("res://characters/vera/bullet.gd")
const MOVE_ACCELERATION := 15.0
const FLASH_DURATION := 0.055

@export var walk_speed := 2.0
@export var run_speed := 4.2
@export var aim_speed := 1.45
@export_range(0.0, 12.0, 0.5) var movement_lean_degrees := 6.0
@export var bullet_speed := 180.0
@export var moving_spread_pixels := 17.0
@export var look_sensitivity := 0.0024
@export var kneel_camera_drop := 0.4
@export var kneel_camera_smoothing := 5.0

@onready var facing: Node3D = $Facing
@onready var pivot: Node3D = $CameraPivot
@onready var boom: SpringArm3D = $CameraPivot/Shoulder/Boom
@onready var camera: Camera3D = $CameraPivot/Shoulder/Boom/Camera3D
@onready var tree: AnimationTree = $AnimationTree
@onready var gun: Node3D = $Facing/Model/HandSocket/Grip
@onready var muzzle: Marker3D = $Facing/Model/HandSocket/Grip/Muzzle
@onready var muzzle_flash: Sprite3D = $Facing/Model/HandSocket/Grip/Muzzle/MuzzleFlash
@onready var flash: OmniLight3D = $Facing/Model/HandSocket/Grip/Muzzle/Flash
@onready var reticle: Control = $HUD/Reticle
@onready var spine = $Facing/Model/Skeleton3D/AimPitch

var aim_held := false
var dead := false
var aiming := false
var aim_weight := 0.0
var shot_queued := false
var shot_lock := 0.0
var exploration_blend := -1.0
var aim_blend := Vector2.ZERO
var previous_motion := Vector3.ZERO
var breath_phase := 0.0
var cooldown := 0.0
var flash_time := 0.0
var flash_scale := 1.0
var flash_random := RandomNumberGenerator.new()
@onready var base_flash_size := muzzle_flash.pixel_size
@onready var base_flash_energy := flash.light_energy
var standing_camera_height := 0.0
var spread_radius := 0.0

func _ready() -> void:
	flash.visible = false
	muzzle_flash.visible = false
	standing_camera_height = pivot.position.y
	tree.active = true
	tree.set("parameters/isAlive/transition_request", "alive")
	tree.set("parameters/locomotion_mode/transition_request", "exp_mode")
	tree.set("parameters/aim_stance/transition_request", "stand")
	boom.add_excluded_object(get_rid())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		aim_held = false
		shot_queued = false
	elif event is InputEventMouseButton:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if event.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			aim_held = event.pressed and not dead
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and aim_held and not dead:
			shot_queued = true
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.y -= event.relative.x * look_sensitivity
		boom.rotation.x = clampf(boom.rotation.x - event.relative.y * look_sensitivity, -0.9, 0.85)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		aim_held = false
		shot_queued = false

func _physics_process(delta: float) -> void:
	shot_lock = maxf(0.0, shot_lock - delta)
	var stance := String(tree.get("parameters/aim_stance/current_state"))
	var movement_input := Vector2.ZERO
	if not dead and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		movement_input = Vector2(
			int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		).limit_length()
	if stance == "kneel_to_stand" and (movement_input != Vector2.ZERO or shot_queued or not aim_held):
		tree.set("parameters/aim_stance/transition_request", "stand")
		stance = "stand"
	var planted := stance in ["stand_to_kneel", "kneel", "kneel_to_stand"]
	var crouch_held := aim_held and not dead and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_physical_key_pressed(KEY_SPACE)
	if crouch_held and stance == "stand":
		tree.set("parameters/aim_stance/transition_request", "stand_to_kneel")
	elif not crouch_held and shot_lock <= 0.00001 and stance == "kneel":
		tree.set("parameters/aim_stance/transition_request", "kneel_to_stand")
	var wants_aim := not dead and (aim_held or shot_lock > 0.00001 or (aiming and planted))
	if wants_aim != aiming:
		aiming = wants_aim
		if not aiming and tree.get("parameters/OneShot/active"):
			tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
		tree.set("parameters/locomotion_mode/transition_request", "aim_mode" if aiming else "exp_mode")
	var axes := Vector2.ZERO if planted else movement_input
	var direction := pivot.basis * Vector3(axes.x, 0, axes.y)
	var speed := aim_speed if aiming else (run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed)
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(direction.x, direction.z) * speed, MOVE_ACCELERATION * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	move_and_slide()
	var turn := 0.0
	if aiming or direction.length_squared() > 0.01:
		var turn_direction := direction * speed + Vector3(velocity.x, 0, velocity.z) * 0.7
		var heading := pivot.rotation.y if aiming else atan2(-turn_direction.x, -turn_direction.z)
		turn = angle_difference(facing.rotation.y, heading)
		facing.rotation.y += turn * (1.0 - exp(-16 * delta))
	var motion := get_real_velocity()
	motion.y = 0.0
	var planar_speed := Vector2(motion.x, motion.z).length()
	var blend := planar_speed / walk_speed - 1.0 if planar_speed <= walk_speed else inverse_lerp(walk_speed, run_speed, planar_speed)
	exploration_blend = lerpf(exploration_blend, clampf(blend, -1, 1), 1.0 - exp(-13.0 * delta))
	tree.set("parameters/exp_mode_locomotion/blend_amount", exploration_blend)
	aim_weight = move_toward(aim_weight, float(aiming), delta * 5)
	var local_motion := pivot.basis.inverse() * motion
	var aim_target := Vector2(local_motion.x, -local_motion.z).limit_length(aim_speed) / aim_speed
	aim_blend = aim_blend.lerp(aim_target, 1.0 - exp(-20.0 * delta))
	tree.set("parameters/aim_mode_locomotion/blend_position", aim_blend)
	_update_body_motion(motion, turn, delta)
	var target_camera_height := standing_camera_height - (kneel_camera_drop if stance in ["stand_to_kneel", "kneel"] else 0.0)
	pivot.position.y = lerpf(pivot.position.y, target_camera_height, 1.0 - exp(-kneel_camera_smoothing * delta))
	spine.pitch = boom.rotation.x * aim_weight
	gun.visible = aiming and aim_weight > 0.35
	reticle.visible = aiming
	var viewport_height := get_viewport().get_visible_rect().size.y
	var spread_target := moving_spread_pixels * viewport_height / 648.0 * clampf(planar_speed / aim_speed, 0.0, 1.0)
	spread_radius = lerpf(spread_radius, spread_target, 1.0 - exp(-10.0 * delta))
	reticle.spread_radius = spread_radius
	reticle.queue_redraw()
	$CameraPivot/Shoulder.position.x = lerpf(0.0, 0.65, aim_weight)
	$CameraPivot/Shoulder.position.y = 0.17 * aim_weight
	boom.spring_length = lerpf(2.3, 1.3, aim_weight)
	camera.fov = lerpf(67.0, 49.0, aim_weight)
	cooldown = maxf(0, cooldown - delta)
	if flash_time > 0.0:
		flash_time = maxf(0.0, flash_time - delta)
		_update_flash()
	
	if shot_queued and aim_held and aiming and stance in ["stand", "kneel"] and cooldown == 0 and aim_weight > 0.9:
		_fire()
	shot_queued = shot_queued and aiming and aim_weight <= 0.9

func _update_body_motion(motion: Vector3, turn: float, delta: float) -> void:
	# Use the actual change in velocity so braking and cornering shift her weight.
	var acceleration := facing.basis.inverse() * (motion - previous_motion) / delta
	previous_motion = motion
	var lean := Vector2(acceleration.x, -acceleration.z).limit_length(MOVE_ACCELERATION) / MOVE_ACCELERATION
	lean.y += 0.38 * maxf(0.0, exploration_blend)
	lean *= deg_to_rad(movement_lean_degrees) * (1.0 - 0.85 * aim_weight)
	spine.lean = spine.lean.lerp(Vector2.ZERO if dead else lean, 1.0 - exp(-10.0 * delta))
	var look_ahead := clampf(turn * 0.55, -0.45, 0.45) * (1.0 - aim_weight)
	spine.head_turn = lerpf(spine.head_turn, 0.0 if dead else look_ahead, 1.0 - exp(-18.0 * delta))
	breath_phase = fmod(breath_phase + delta * TAU / 3.6, TAU)
	var rest_weight := 1.0 - smoothstep(0.0, walk_speed, motion.length())
	spine.breath = 0.0 if dead else sin(breath_phase) * rest_weight * 0.003


func _fire() -> void:
	shot_lock = 0.15
	tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var viewport_size := get_viewport().get_visible_rect().size
	var angle := randf_range(0.0, TAU)
	var radius := sqrt(randf()) * spread_radius
	var screen_point := viewport_size * 0.5 + Vector2.from_angle(angle) * radius
	var origin := camera.project_ray_origin(screen_point)
	var direction := camera.project_ray_normal(screen_point)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 100.0, collision_mask, [get_rid()])
	query.collide_with_areas = true
	var sight := get_world_3d().direct_space_state.intersect_ray(query)
	var target: Vector3 = sight.get("position", origin + direction * 100.0)
	var bullet := Bullet.new()
	bullet.velocity = (target - muzzle.global_position).normalized() * bullet_speed
	bullet.shooter = get_rid()
	bullet.collision_mask = collision_mask
	bullet.impact.connect(_on_bullet_impact)
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = muzzle.global_position
	cooldown = 0.20
	flash_time = FLASH_DURATION
	flash_scale = flash_random.randf_range(0.91, 1.09)
	_update_flash()


func _update_flash() -> void:
	var t := 1.0 - flash_time / FLASH_DURATION
	flash.visible = flash_time > 0.0
	muzzle_flash.visible = flash.visible
	flash.light_energy = base_flash_energy * (1.0 - t) * (1.0 - t)
	muzzle_flash.modulate = Color(1.25, 1.12, 1.0, 1.0 - smoothstep(0.22, 1.0, t))
	muzzle_flash.pixel_size = base_flash_size * flash_scale * (1.0 - 0.45 * t)


func _on_bullet_impact(hit: Dictionary) -> void:
	fired.emit(hit)


func play_hit() -> void:
	if dead:
		return
	tree.set("parameters/OneShot 2/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Руки перезаряжают пистолет поверх любой стойки; клип растягивается на duration.
func reload(duration := 1.5) -> void:
	if dead:
		return
	var graph := tree.tree_root as AnimationNodeBlendTree
	var clip := graph.get_node("Animation 10") as AnimationNodeAnimation
	clip.use_custom_timeline = true
	clip.stretch_time_scale = true
	clip.timeline_length = duration
	tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func die() -> void:
	dead = true
	aim_held = false
	shot_queued = false
	velocity.x = 0
	velocity.z = 0
	tree.set("parameters/isAlive/transition_request", "dead")
