extends CharacterBody3D

signal died(kind: StringName)
signal fired(hit: Dictionary)

enum AiState { IDLE, TO_COVER, HIDDEN, PEEK, REPOSITION }

const Bullet = preload("res://characters/vera/bullet.gd")
const MUZZLE_TEXTURE = preload("res://characters/vera/muzzle_flash.png")

@export var walk_speed := 1.166
@export var run_speed := 2.915
@export var sprint_speed := 4.373
@export var crouch_speed := 1.238
@export var acceleration := 14.0
@export var facing_speed := 12.0

@export_group("Combat")
@export var auto_engage := true
@export var target_group: StringName = &"player"
@export var target_path: NodePath
@export var detection_range := 35.0
@export var attack_range := 26.0
@export var preferred_distance := 10.0
@export var target_height := 1.0
@export var aim_time := 0.35
@export var fire_interval := 0.12
@export var burst_size := 3
@export var burst_pause := 0.9
@export var damage := 12
@export var spread_degrees := 1.2
@export var bullet_speed := 120.0
@export var chase_target := true

@export_group("Cover AI")
@export var cover_search_radius := 6.0
@export var cover_min_distance := 2.5
@export var hide_time := 1.2
@export var peek_time := 2.2
@export var reposition_distance := 5.0

@onready var facing: Node3D = $Facing
@onready var tree: AnimationTree = $AnimationTree
@onready var hand_socket: BoneAttachment3D = $Facing/Model/HandSocket
@onready var grip: Node3D = $Facing/Model/HandSocket/Grip
@onready var muzzle: Marker3D = $Facing/Model/HandSocket/Grip/Muzzle
@onready var skeleton: Skeleton3D = $Facing/Model/Skeleton3D

var move_direction := Vector3.ZERO
var sprinting := false
var crouching := false
var aiming := false
var dead := false
var target: Node3D

var _crouch_weight := 0.0
var _aim_weight := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _flash_light: OmniLight3D
var _flash_sprite: Sprite3D
var _aim_pitch: SkeletonModifier3D
var _aim_pitch_value := 0.0
var _shot_cooldown := 0.0
var _burst_left := 0
var _aim_elapsed := 0.0
var _recoil := 0.0
var _flash_timer := 0.0
var _search_timer := 0.0
var _ai_state := AiState.IDLE
var _ai_goal := Vector3.ZERO
var _ai_has_goal := false
var _ai_timer := 0.0
var _pitch_target := 0.0
var _death_clip: StringName
var _death_kind: StringName
var _turn_clip: StringName
var _turn_yaw := 0.0

const DEATH_PARAMS := {
	&"death from front": "death_front",
	&"death from the front": "death_front",
	&"death from back": "death_back",
	&"death from the back": "death_back",
	&"death from right": "death_right",
	&"death from front headshot": "death_front_headshot",
	&"death from back headshot": "death_back_headshot",
	&"death crouching headshot front": "death_crouch_headshot",
}


func _ready() -> void:
	tree.animation_finished.connect(_on_animation_finished)
	tree.active = true
	tree.set("parameters/locomotion/blend_position", Vector2.ZERO)
	tree.set("parameters/crouch/blend_position", Vector2.ZERO)
	tree.set("parameters/ground/blend_amount", 0.0)
	tree.set("parameters/base/blend_amount", 0.0)
	_setup_combat()
	_acquire_target()


func set_target(node: Node3D) -> void:
	target = node


func set_move_direction(direction: Vector3) -> void:
	move_direction = direction.limit_length(1.0)


func set_sprinting(value: bool) -> void:
	sprinting = value


func set_crouching(value: bool) -> void:
	crouching = value


func set_aiming(value: bool) -> void:
	aiming = value


func turn_left() -> void:
	_do_turn("turn_left", "turn 90 left", PI * 0.5)


func turn_right() -> void:
	_do_turn("turn_right", "turn 90 right", -PI * 0.5)


func crouch_turn_left() -> void:
	_do_turn("crouch_turn_left", "crouching turn 90 left", PI * 0.5)


func crouch_turn_right() -> void:
	_do_turn("crouch_turn_right", "crouching turn 90 right", -PI * 0.5)


func _do_turn(param: String, clip: StringName, yaw_delta: float) -> void:
	if dead or not _turn_clip.is_empty():
		return
	_turn_clip = clip
	_turn_yaw = yaw_delta
	tree.set("parameters/%s/request" % param, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _on_animation_finished(clip: StringName) -> void:
	if dead and clip == _death_clip:
		tree.active = false
		died.emit(_death_kind)
	elif not dead and clip == _turn_clip:
		_turn_clip = &""
		facing.rotation.y += _turn_yaw


func die(kind: StringName = &"death from front") -> void:
	if dead:
		return
	dead = true
	_turn_clip = &""
	_flash_light.visible = false
	_flash_sprite.visible = false
	_flash_timer = 0.0
	_aim_pitch_value = 0.0
	if _aim_pitch:
		_aim_pitch.set("pitch", 0.0)
	sprinting = false
	crouching = false
	aiming = false
	move_direction = Vector3.ZERO
	_ai_state = AiState.IDLE
	_ai_has_goal = false
	_pitch_target = 0.0
	var param: String = DEATH_PARAMS.get(kind, "death_front")
	var graph := tree.tree_root as AnimationNodeBlendTree
	var clip := graph.get_node(param + "_clip") as AnimationNodeAnimation
	_death_kind = kind
	_death_clip = clip.animation
	tree.set("parameters/%s/request" % param, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func reset_character() -> void:
	dead = false
	_death_clip = &""
	_turn_clip = &""
	move_direction = Vector3.ZERO
	sprinting = false
	aiming = false
	crouching = false
	_crouch_weight = 0.0
	_aim_weight = 0.0
	velocity = Vector3.ZERO
	target = null
	_shot_cooldown = 0.0
	_burst_left = 0
	_aim_elapsed = 0.0
	_recoil = 0.0
	_aim_pitch_value = 0.0
	_ai_state = AiState.IDLE
	_ai_has_goal = false
	_ai_timer = 0.0
	_pitch_target = 0.0
	if _aim_pitch:
		_aim_pitch.set("pitch", 0.0)
	if grip:
		grip.rotation.x = 0.0
	if _flash_light:
		_flash_light.visible = false
	if _flash_sprite:
		_flash_sprite.visible = false
	tree.active = true
	for param in ["turn_left", "turn_right", "crouch_turn_left", "crouch_turn_right"] + DEATH_PARAMS.values():
		tree.set("parameters/%s/request" % param, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	tree.set("parameters/locomotion/blend_position", Vector2.ZERO)
	tree.set("parameters/crouch/blend_position", Vector2.ZERO)
	tree.set("parameters/ground/blend_amount", 0.0)
	tree.set("parameters/base/blend_amount", 0.0)
	tree.set("parameters/aimed/blend_amount", 0.0)
	tree.advance(0.0)
	if auto_engage:
		_acquire_target()


func _setup_combat() -> void:
	_setup_muzzle()
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.7, 0.3)
	_flash_light.light_energy = 4.0
	_flash_light.omni_range = 2.8
	_flash_light.visible = false
	muzzle.add_child(_flash_light)
	_flash_sprite = Sprite3D.new()
	_flash_sprite.texture = MUZZLE_TEXTURE
	_flash_sprite.pixel_size = 0.00016
	_flash_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_flash_sprite.no_depth_test = true
	_flash_sprite.modulate = Color(1.0, 1.0, 1.0, 0.9)
	_flash_sprite.visible = false
	muzzle.add_child(_flash_sprite)
	var pitch_script := load("res://characters/nacik/aim_pitch.gd")
	if pitch_script:
		_aim_pitch = SkeletonModifier3D.new()
		_aim_pitch.set_script(pitch_script)
		skeleton.add_child(_aim_pitch)


func _setup_muzzle() -> void:
	if muzzle.position.length_squared() > 0.000001:
		return
	var automat := grip.get_node_or_null("automat")
	if automat == null or not automat is Node3D:
		return
	var meshes := automat.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var mi := meshes[0] as MeshInstance3D
	if mi.mesh == null:
		return
	var aabb := mi.mesh.get_aabb()
	var local := Vector3(
		aabb.position.x + 0.002,
		aabb.position.y + aabb.size.y * 0.88,
		aabb.position.z + aabb.size.z * 0.5)
	muzzle.position = (automat as Node3D).transform * local


func _acquire_target() -> void:
	target = null
	if target_path != NodePath():
		var by_path := get_node_or_null(target_path)
		if by_path is Node3D:
			target = by_path
			return
	var best: Node3D = null
	var best_dist := detection_range
	for n in get_tree().get_nodes_in_group(target_group):
		if n is Node3D and n != self and not n.is_queued_for_deletion():
			var node := n as Node3D
			var d := global_position.distance_to(node.global_position)
			if d < best_dist:
				best = node
				best_dist = d
	target = best
	if target == null:
		var scene := get_tree().current_scene
		if scene:
			for n in scene.find_children("*", "Node3D", true, false):
				if n == self or n.is_ancestor_of(self) or self.is_ancestor_of(n):
					continue
				if String(n.name).to_lower().contains("player"):
					var node := n as Node3D
					if global_position.distance_to(node.global_position) <= detection_range:
						target = node
						break


func _has_line_of_sight() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var from := global_position + Vector3(0, 1.2, 0)
	var to := target.global_position + Vector3(0, target_height, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to, collision_mask, [get_rid()])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	return _is_target_collider(hit.get("collider"))


func _update_combat(delta: float) -> void:
	_shot_cooldown = maxf(0.0, _shot_cooldown - delta)
	_flash_timer = maxf(0.0, _flash_timer - delta)
	if _flash_timer <= 0.0:
		if _flash_light:
			_flash_light.visible = false
		if _flash_sprite:
			_flash_sprite.visible = false
	_recoil = move_toward(_recoil, 0.0, delta * 1.2)
	if grip:
		grip.rotation.x = -_recoil

	_pitch_target = 0.0
	if not auto_engage:
		_ai_state = AiState.IDLE
		_ai_has_goal = false
		_aim_elapsed = 0.0
		_apply_aim_pitch(delta)
		return

	if target == null or not is_instance_valid(target):
		_search_timer -= delta
		if _search_timer <= 0.0:
			_search_timer = 0.5
			_acquire_target()
	if target == null or not is_instance_valid(target):
		_ai_state = AiState.IDLE
		_ai_has_goal = false
		aiming = false
		crouching = false
		sprinting = false
		move_direction = Vector3.ZERO
		_aim_elapsed = 0.0
		_apply_aim_pitch(delta)
		return

	var aim_point := target.global_position + Vector3(0, target_height, 0)
	var to_target := aim_point - (global_position + Vector3(0, 1.0, 0))
	var distance := to_target.length()
	if distance > detection_range:
		_ai_state = AiState.IDLE
		_ai_has_goal = false
		aiming = false
		crouching = false
		sprinting = false
		move_direction = Vector3.ZERO
		_aim_elapsed = 0.0
		_apply_aim_pitch(delta)
		return

	var visible := _has_line_of_sight()
	match _ai_state:
		AiState.IDLE:
			_begin_attack()
		AiState.TO_COVER:
			_ai_timer -= delta
			if _goal_reached():
				_enter_hidden()
			else:
				_move_towards_goal()
				if _ai_timer <= 0.0:
					_begin_peek()
		AiState.HIDDEN:
			var yaw := atan2(-to_target.x, -to_target.z)
			facing.rotation.y = lerp_angle(facing.rotation.y, yaw, 1.0 - exp(-facing_speed * delta))
			_ai_timer -= delta
			crouching = true
			aiming = false
			sprinting = false
			move_direction = Vector3.ZERO
			if _ai_timer <= 0.0:
				_begin_peek()
		AiState.PEEK:
			_ai_timer -= delta
			_peek_and_fire(delta, to_target, distance, visible)
			if _ai_timer <= 0.0:
				_begin_reposition()
		AiState.REPOSITION:
			_ai_timer -= delta
			if _goal_reached():
				_begin_attack()
			else:
				_move_towards_goal()
				if _ai_timer <= 0.0:
					_begin_peek()

	_apply_aim_pitch(delta)


func _apply_aim_pitch(delta: float) -> void:
	_aim_pitch_value = lerpf(_aim_pitch_value, _pitch_target, 1.0 - exp(-8.0 * delta))
	if _aim_pitch:
		_aim_pitch.set("pitch", _aim_pitch_value)


func _begin_attack() -> void:
	if not chase_target:
		_begin_peek()
		return
	var cover := _find_cover_point()
	if cover == Vector3.ZERO:
		_begin_peek()
		return
	_ai_goal = cover
	_ai_has_goal = true
	_ai_state = AiState.TO_COVER
	_ai_timer = 6.0
	crouching = false
	aiming = false
	sprinting = true
	move_direction = Vector3.ZERO
	_aim_elapsed = 0.0
	_burst_left = 0


func _begin_peek() -> void:
	_ai_state = AiState.PEEK
	_ai_timer = peek_time
	_ai_has_goal = false
	crouching = false
	aiming = true
	sprinting = false
	move_direction = Vector3.ZERO
	_aim_elapsed = 0.0
	_burst_left = 0


func _enter_hidden() -> void:
	_ai_state = AiState.HIDDEN
	_ai_timer = hide_time
	_ai_has_goal = false
	crouching = true
	aiming = false
	sprinting = false
	move_direction = Vector3.ZERO
	_aim_elapsed = 0.0
	_burst_left = 0


func _begin_reposition() -> void:
	if not chase_target:
		_begin_peek()
		return
	var point := _pick_reposition_point()
	if point == Vector3.ZERO:
		_begin_peek()
		return
	_ai_goal = point
	_ai_has_goal = true
	_ai_state = AiState.REPOSITION
	_ai_timer = 5.0
	crouching = false
	aiming = false
	sprinting = true
	move_direction = Vector3.ZERO
	_aim_elapsed = 0.0
	_burst_left = 0


func _goal_reached() -> bool:
	if not _ai_has_goal:
		return true
	var to_goal := _ai_goal - global_position
	to_goal.y = 0.0
	return to_goal.length() < 0.16


func _move_towards_goal() -> void:
	if not _ai_has_goal:
		return
	var to_goal := _ai_goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.05:
		move_direction = Vector3.ZERO
		return
	move_direction = to_goal.normalized()
	sprinting = to_goal.length() > 1.0
	aiming = false
	crouching = false


func _peek_and_fire(delta: float, to_target: Vector3, distance: float, visible: bool) -> void:
	crouching = false
	sprinting = false
	move_direction = Vector3.ZERO
	var yaw := atan2(-to_target.x, -to_target.z)
	facing.rotation.y = lerp_angle(facing.rotation.y, yaw, 1.0 - exp(-facing_speed * delta))
	var flat_dist := Vector2(to_target.x, to_target.z).length()
	var pitch_up := atan2(to_target.y, maxf(flat_dist, 0.05))
	_pitch_target = clampf(-pitch_up, -0.8, 0.8)
	if not visible:
		_aim_elapsed = 0.0
		aiming = false
		_ai_timer -= delta * 0.75
		return
	aiming = true
	_aim_elapsed += delta
	if _aim_elapsed >= aim_time and distance <= attack_range and _shot_cooldown <= 0.0:
		if _burst_left <= 0:
			_burst_left = burst_size
		_fire_at_target()
		_burst_left -= 1
		_shot_cooldown = fire_interval if _burst_left > 0 else burst_pause


func _is_target_collider(collider: Object) -> bool:
	if collider == null:
		return false
	if collider == target:
		return true
	if collider is Node and target is Node:
		return target.is_ancestor_of(collider) or collider.is_ancestor_of(target)
	return false


func _find_cover_point() -> Vector3:
	var best := Vector3.ZERO
	var best_score := -1.0
	var target_point := target.global_position + Vector3(0, target_height, 0)
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		for dist in [2.5, 4.0, 5.5]:
			if dist > cover_search_radius:
				continue
			var candidate := global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
			if test_move(global_transform, candidate - global_position):
				continue
			var score := _cover_score(candidate, target_point)
			if score > best_score:
				best_score = score
				best = candidate
	return best


func _cover_score(candidate: Vector3, target_point: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var ground_query := PhysicsRayQueryParameters3D.create(candidate + Vector3(0, 3.0, 0), candidate + Vector3(0, -4.0, 0), collision_mask, [get_rid()])
	var ground_hit := space.intersect_ray(ground_query)
	if ground_hit.is_empty():
		return -1.0
	if absf(ground_hit.position.y - global_position.y) > 0.45:
		return -1.0
	candidate.y = ground_hit.position.y + 0.05
	var distance := candidate.distance_to(target_point)
	if distance < cover_min_distance or distance > attack_range:
		return -1.0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.5
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = shape
	shape_query.transform = Transform3D(Basis(), candidate + Vector3(0, 0.9, 0))
	shape_query.collision_mask = collision_mask
	shape_query.exclude = [get_rid()]
	for hit in space.intersect_shape(shape_query, 6):
		var collider = hit.get("collider")
		if collider != null and not _is_target_collider(collider):
			return -1.0
	var cover_query := PhysicsRayQueryParameters3D.create(candidate + Vector3(0, 0.9, 0), target_point, collision_mask, [get_rid()])
	var cover_hit := space.intersect_ray(cover_query)
	if cover_hit.is_empty() or _is_target_collider(cover_hit.get("collider")):
		return -1.0
	var peek_query := PhysicsRayQueryParameters3D.create(candidate + Vector3(0, 1.55, 0), target_point, collision_mask, [get_rid()])
	var peek_hit := space.intersect_ray(peek_query)
	var peek_clear := peek_hit.is_empty() or _is_target_collider(peek_hit.get("collider"))
	if not peek_clear:
		return -1.0
	var cover_distance := candidate.distance_to(cover_hit.position)
	var score := 1.0 - cover_distance * 0.4
	score += maxf(0.0, 1.0 - candidate.distance_to(global_position) / cover_search_radius)
	score += maxf(0.0, 0.5 - absf(distance - preferred_distance) * 0.02)
	return score


func _pick_reposition_point() -> Vector3:
	var space := get_world_3d().direct_space_state
	var target_point := target.global_position + Vector3(0, target_height, 0)
	var best := Vector3.ZERO
	var best_error := INF
	for i in range(10):
		var angle := randf() * TAU
		var dist := randf_range(reposition_distance * 0.7, reposition_distance * 1.3)
		var candidate := global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		var ground_query := PhysicsRayQueryParameters3D.create(candidate + Vector3(0, 3.0, 0), candidate + Vector3(0, -4.0, 0), collision_mask, [get_rid()])
		var ground_hit := space.intersect_ray(ground_query)
		if ground_hit.is_empty():
			continue
		candidate.y = ground_hit.position.y + 0.05
		if candidate.distance_to(target_point) < cover_min_distance or candidate.distance_to(target_point) > attack_range:
			continue
		var shape := CapsuleShape3D.new()
		shape.radius = 0.3
		shape.height = 1.5
		var shape_query := PhysicsShapeQueryParameters3D.new()
		shape_query.shape = shape
		shape_query.transform = Transform3D(Basis(), candidate + Vector3(0, 0.9, 0))
		shape_query.collision_mask = collision_mask
		shape_query.exclude = [get_rid()]
		var blocked := false
		for hit in space.intersect_shape(shape_query, 4):
			var collider = hit.get("collider")
			if collider != null and not _is_target_collider(collider):
				blocked = true
				break
		if blocked or test_move(global_transform, candidate - global_position):
			continue
		var error := absf(candidate.distance_to(target_point) - preferred_distance)
		if error < best_error:
			best_error = error
			best = candidate
	return best


func _fire_at_target() -> void:
	if target == null or not is_instance_valid(target) or muzzle == null:
		return
	var aim_point := target.global_position + Vector3(0, target_height, 0)
	var origin := muzzle.global_position
	var direction := (aim_point - origin).normalized()
	var spread := deg_to_rad(spread_degrees)
	var basis := Basis.looking_at(direction, Vector3.UP)
	var angle := randf() * TAU
	var radius := sqrt(randf()) * tan(spread)
	direction = (basis * Vector3(cos(angle) * radius, sin(angle) * radius, -1.0)).normalized()
	var bullet := Bullet.new()
	bullet.velocity = direction * bullet_speed
	bullet.impact.connect(_on_impact)
	bullet.shooter = get_rid()
	bullet.collision_mask = collision_mask
	var scene := get_tree().current_scene
	if scene == null:
		scene = get_parent()
	scene.add_child(bullet)
	bullet.global_position = origin
	_flash_light.visible = true
	_flash_sprite.visible = true
	_flash_sprite.rotation.z = randf_range(0.0, TAU)
	_flash_timer = 0.05
	_recoil = 0.09


func _on_impact(hit: Dictionary) -> void:
	var collider = hit.get("collider")
	if is_instance_valid(collider) and collider.has_method("take_damage"):
		collider.take_damage(damage)
	fired.emit(hit)


func _physics_process(delta: float) -> void:
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		velocity.y -= _gravity * delta
		move_and_slide()
		return

	_update_combat(delta)

	var speed := walk_speed
	if crouching:
		speed = crouch_speed
	elif sprinting:
		speed = sprint_speed
	if aiming or not _turn_clip.is_empty():
		speed = 0.0

	var desired := move_direction * speed
	velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)
	velocity.y -= _gravity * delta
	move_and_slide()

	if move_direction.length_squared() > 0.0001 and not aiming and _turn_clip.is_empty():
		var target_yaw := atan2(-move_direction.x, -move_direction.z)
		facing.rotation.y = lerp_angle(facing.rotation.y, target_yaw, 1.0 - exp(-facing_speed * delta))

	var target_crouch := 1.0 if crouching else 0.0
	var target_aim := 1.0 if aiming else 0.0
	_crouch_weight = move_toward(_crouch_weight, target_crouch, delta * 6.0)
	_aim_weight = move_toward(_aim_weight, target_aim, delta * 6.0)
	tree.set("parameters/ground/blend_amount", _crouch_weight)
	tree.set("parameters/aimed/blend_amount", _crouch_weight)
	tree.set("parameters/base/blend_amount", _aim_weight)

	var motion := get_real_velocity()
	var planar := Vector3(motion.x, 0.0, motion.z)
	var local := facing.global_basis.inverse() * planar
	if crouching:
		var crouch_blend := Vector2(local.x, -local.z) / crouch_speed
		tree.set("parameters/crouch/blend_position", crouch_blend.limit_length(1.0))
		tree.set("parameters/locomotion/blend_position", Vector2.ZERO)
	else:
		var blend := Vector2(local.x, -local.z) / run_speed
		tree.set("parameters/locomotion/blend_position", blend.limit_length(1.5))
		tree.set("parameters/crouch/blend_position", Vector2.ZERO)
