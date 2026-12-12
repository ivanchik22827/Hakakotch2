extends CharacterBody3D
## Немецкий солдат в бою. Идёт к укрытию из списка covers, из-за укрытия
## то приседает, то встаёт и стреляет; со временем наступает к следующему
## укрытию (список упорядочен от дальнего к ближнему). Нет укрытий —
## подходит на дистанцию огня. Попадание — проверка лучом.
## Хитбоксы (scripts/hitbox.gd): выстрел Веры в голову убивает сразу,
## в тело — нужно body_shots попаданий. Модель меняется через
## soldier_visual у уровня или узел «Visual» (см. hitbox.gd).

signal died(enemy: Node)

const Detect := preload("res://chapters/vera/scripts/detect.gd")
const Figure := preload("res://chapters/vera/scripts/figure.gd")
const Hitbox := preload("res://chapters/vera/scripts/hitbox.gd")
const Loco := preload("res://chapters/vera/scripts/locomotion.gd")

enum { IDLE, MOVE, COVER, DEAD }

@export var max_health := 70.0
@export var speed := 5.6             ## бег между укрытиями (анимация run)
@export var walk_speed := 2.2        ## шаг (анимация walk) — короткие подходы
@export var shots_per_burst := Vector2i(3, 5)
@export var shot_gap := Vector2(0.26, 0.42)   ## пауза между выстрелами очереди
@export var hide_time := Vector2(0.4, 0.8)    ## сколько сидит за укрытием между очередями
@export var damage := 12.0
@export var engage_range := 48.0
@export var body_shots := 3          ## сколько попаданий в тело до смерти
@export var head_y := 1.6            ## высота головы, если в модели её не нашли

var level: Node
var player: Node3D
var covers: Array = []
var cover_i := 0
var health := 70.0
var state := IDLE
var group_id := ""

var _target := Vector3.ZERO
var _cycle_t := 0.0
var _crouched := false
var _shots_left := 0
var _shot_t := 0.0
var _advance_t := 8.0
var _reloc_t := 5.0          ## до следующей перебежки в другое укрытие
var _detour_t := 0.0         ## обход препятствия вбок
var _detour_side := 1.0
var _detours := 0
var _no_los_t := 0.0
var _stuck_t := 0.0
var _first_shot := true
var _move_speed := 5.6
var _col: CollisionShape3D
var _head_col: CollisionShape3D
var _head_ref: Variant = null
var visual: Node3D


func _ready() -> void:
	collision_layer = Detect.L_ENEMY
	collision_mask = Detect.L_WORLD | Detect.L_PLAYER
	health = max_health
	_col = get_node_or_null("Col")
	if _col == null:
		_col = CollisionShape3D.new()
		_col.name = "Col"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = Hitbox.BODY_STAND
		_col.shape = cap
		_col.position = Vector3(0, Hitbox.BODY_STAND * 0.5, 0)
		add_child(_col)
	visual = get_node_or_null("Visual")
	if visual == null:
		var vs: PackedScene = level.soldier_visual if level and level.get("soldier_visual") else null
		if vs:
			visual = vs.instantiate()
		else:
			var f := Figure.new()
			f.coat = Color(0.33, 0.36, 0.3)
			f.trousers = Color(0.27, 0.29, 0.25)
			f.hat = "helmet"
			f.hat_color = Color(0.3, 0.33, 0.29)
			f.prop = "rifle"
			visual = f
		visual.name = "Visual"
		add_child(visual)
	# Капсула — только туловище, голова — отдельная сфера.
	var bc := _col.shape as CapsuleShape3D
	if bc:
		bc.height = Hitbox.BODY_STAND
		_col.position.y = Hitbox.BODY_STAND * 0.5
	_head_col = Hitbox.add_head(self, head_y)
	(_head_col.shape as SphereShape3D).radius = Hitbox.radius_for(visual)
	_head_ref = Hitbox.find_head(visual)


func activate() -> void:
	if state != IDLE:
		return
	_advance_t = randf_range(5.0, 8.0)
	_go_next_cover(true)


func _go_next_cover(first: bool) -> void:
	if not first:
		cover_i += 1
	if cover_i < covers.size():
		_target = covers[cover_i]
		_run_to(_target)
	else:
		state = COVER
		_cycle_t = 0.0


func _run_to(p: Vector3, run_speed := -1.0) -> void:
	_target = p
	_move_speed = speed if run_speed < 0.0 else run_speed
	state = MOVE
	_stuck_t = 0.0
	_detour_t = 0.0
	_detours = 0
	_set_crouch(false)


## Куда враг сейчас бежит или где сидит — чтобы двое не заняли одно укрытие.
func claimed_spot() -> Vector3:
	return _target if state == MOVE else global_position


## Перебежка в другое свободное укрытие поблизости.
func _relocate() -> bool:
	_reloc_t = randf_range(3.5, 7.0)
	if level == null or not level.has_method("cover_spot_for"):
		return false
	var spot: Variant = level.cover_spot_for(self)
	if spot == null:
		return false
	_run_to(spot)
	return true


func _set_crouch(c: bool) -> void:
	_crouched = c
	var cap := _col.shape as CapsuleShape3D
	if cap:
		cap.height = Hitbox.BODY_CROUCH if c else Hitbox.BODY_STAND
		_col.position.y = cap.height * 0.5
	if visual and visual.has_method("pose"):
		visual.pose("crouch" if c else ("aim" if state == COVER else "stand"))


func _physics_process(delta: float) -> void:
	if state == DEAD:
		return
	Hitbox.follow(_head_col, _head_ref, head_y - (0.55 if _crouched else 0.0))
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	match state:
		IDLE:
			velocity.x = 0
			velocity.z = 0
		MOVE:
			var d := _target - global_position
			d.y = 0
			if d.length() < 0.45:
				state = COVER
				_cycle_t = randf_range(0.3, 1.0)
				_set_crouch(true)
				velocity.x = 0
				velocity.z = 0
			else:
				var dir := d.normalized()
				if _detour_t > 0.0:
					# Упёрся в преграду — несколько шагов наискось.
					_detour_t -= delta
					dir = dir.rotated(Vector3.UP, _detour_side * 1.4)
				var v := dir * _move_speed
				velocity.x = v.x
				velocity.z = v.z
				_face(global_position + dir, delta)
				if get_real_velocity().length() < _move_speed * 0.35:
					_stuck_t += delta
					if _stuck_t > 0.35:
						_stuck_t = 0.0
						_detours += 1
						_detour_side = -_detour_side if _detours > 1 else (1.0 if randf() < 0.5 else -1.0)
						_detour_t = 0.45 + 0.15 * _detours
						if _detours > 4:
							state = COVER
							_cycle_t = 0.3
				else:
					_stuck_t = 0.0
		COVER:
			velocity.x = 0
			velocity.z = 0
			_cover_logic(delta)
	move_and_slide()
	_animate()


func _animate() -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var kind := "idle"
	if state == MOVE and hv > 0.2:
		kind = "run" if _move_speed > 3.5 else "walk"
	elif _crouched:
		kind = "crouch_idle"
	Loco.drive(visual, kind, hv)


func _cover_logic(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_face(player.global_position, delta)
	var dist := global_position.distance_to(player.global_position)
	_cycle_t -= delta
	_advance_t -= delta
	_reloc_t -= delta
	if _crouched:
		if _cycle_t <= 0.0:
			# Иногда вместо выстрела из-за того же укрытия — перебежка.
			if _reloc_t <= 0.0 and _relocate():
				return
			_set_crouch(false)
			_shots_left = randi_range(shots_per_burst.x, shots_per_burst.y)
			_shot_t = randf_range(0.15, 0.3)
			_cycle_t = randf_range(2.2, 3.2)
		return
	# Стоит и стреляет.
	var los := _has_los()
	if los and dist < engage_range:
		_no_los_t = 0.0
		_shot_t -= delta
		if _shot_t <= 0.0 and _shots_left > 0:
			_shoot(dist)
			_shots_left -= 1
			_shot_t = randf_range(shot_gap.x, shot_gap.y)
	else:
		_no_los_t += delta
	if _cycle_t <= 0.0:
		_set_crouch(true)
		_cycle_t = randf_range(hide_time.x, hide_time.y)
	if _advance_t <= 0.0 or _no_los_t > 3.0:
		_advance_t = randf_range(6.0, 9.0)
		_no_los_t = 0.0
		if cover_i + 1 < covers.size():
			_go_next_cover(false)
		elif _relocate():
			return
		elif dist > 12.0:
			# Укрытия кончились — подойти ближе к игроку.
			var to_p := player.global_position - global_position
			to_p.y = 0
			_run_to(global_position + to_p.normalized() * minf(8.0, dist - 9.0),
				walk_speed if dist < 18.0 else speed)


func _face(p: Vector3, delta: float) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-delta * 8.0))


func _head() -> Vector3:
	return global_position + Vector3(0, 1.5 if not _crouched else 1.0, 0)


func _has_los() -> bool:
	var q := PhysicsRayQueryParameters3D.create(_head(), _player_point(),
		Detect.L_WORLD | Detect.L_PLAYER)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit["collider"] == player


func _player_point() -> Vector3:
	if player.has_method("aim_point"):
		return player.aim_point()
	return player.global_position + Vector3(0, 1.3, 0)


func _shoot(dist: float) -> void:
	# Стреляют метко: вблизи почти каждая вторая-третья пуля в цель.
	# Стреляют чаще, поэтому каждая пуля чуть менее точна.
	var chance := clampf(0.62 - dist * 0.010, 0.24, 0.58)
	if player.get("sprinting"):
		chance *= 0.65
	if player.get("crouching"):
		chance *= 0.75
	if _first_shot:
		chance *= 0.7
		_first_shot = false
	var aim := _player_point()
	var hit := randf() < chance
	if not hit:
		aim += Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 1.0), randf_range(-1.2, 1.2))
	var from := _head() + (-global_basis.z) * 0.6
	if level:
		level.spawn_tracer(from, aim, Color(1.0, 0.75, 0.4))
		level.play_3d("rifle", global_position, -4.0)
		level.muzzle_flash(from)
	if hit and player.has_method("take_damage"):
		player.take_damage(damage, self)


## Выстрел Веры: в голову — сразу насмерть, в тело — 1/body_shots здоровья.
func take_shot(head: bool, from: Node = null) -> void:
	if state == DEAD:
		return
	if level and level.has_method("spawn_blood"):
		level.spawn_blood(_head_col.global_position if head else global_position + Vector3(0, 1.1, 0), head)
	take_damage(max_health * 10.0 if head else max_health / float(maxi(body_shots, 1)) + 0.01, from)


func is_head_hit(hit: Dictionary) -> bool:
	return Hitbox.is_head_hit(self, hit)


func take_damage(amount: float, _from: Node = null) -> void:
	if state == DEAD:
		return
	health -= amount
	if health <= 0.0:
		_die()
		return
	if state == IDLE:
		activate()
	elif state == COVER and not _crouched:
		_set_crouch(true)
		_cycle_t = randf_range(0.8, 1.4)


func _die() -> void:
	state = DEAD
	collision_layer = 0
	collision_mask = Detect.L_WORLD
	_col.disabled = true
	_head_col.disabled = true
	if visual and visual.has_method("pose"):
		visual.pose("dead")
	Loco.drive(visual, "dead")
	if level:
		level.play_3d("hurt", global_position, -8.0)
	died.emit(self)


func is_dead() -> bool:
	return state == DEAD
