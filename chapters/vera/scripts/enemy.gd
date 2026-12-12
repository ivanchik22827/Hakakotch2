extends CharacterBody3D
## Немецкий солдат в бою. Идёт к укрытию из списка covers, за укрытием
## то приседает, то встаёт и стреляет. Пока сидит — не стреляет никогда:
## сначала встаёт в полный рост, разворачивается грудью к Вере, вскидывает
## автомат и только потом даёт очередь (_can_fire). Со временем наступает к следующему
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

## Стреляет, только если Вера почти прямо по стволу.
const FIRE_CONE := deg_to_rad(9.0)
## Высота ствола, когда солдат стоит и целится.
const GUN_Y := 1.22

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
var exits: Array = []        ## точки выхода из переулка: пробегает их до первого укрытия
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
var _leaving := false        ## бежит из переулка
var _way: Array = []         ## обходные точки перед _target (укрытия — уголки, напрямик не пройти)
var _move_speed := 5.6
var _facing_player := false  ## перемещение боком или спиной, не отворачиваясь от Веры
var _hit_from: Variant = null ## откуда прилетело последнее попадание (для клипа смерти)
var _hit_head := false
var _dodge_t := 0.0
var _col: CollisionShape3D
var _head_col: CollisionShape3D
var _head_ref: Variant = null
var visual: Node3D
var _voice: AudioStreamPlayer3D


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
	if exits.is_empty():
		_go_next_cover(true)
	else:
		_run_to(exits.pop_front())
		_leaving = true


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
	_facing_player = false
	_target = p
	_move_speed = speed if run_speed < 0.0 else run_speed
	state = MOVE
	_stuck_t = 0.0
	_detour_t = 0.0
	_detours = 0
	_way = _plan_way(global_position, p)
	_set_crouch(false)


## Обход препятствий: [] — прямая свободна (или обхода нет), иначе одна-две
## точки вокруг помехи. Проверяется шаром чуть уже солдата.
func _plan_way(from: Vector3, to: Vector3) -> Array:
	if not is_inside_tree() or from.distance_to(to) < 1.0:
		return []
	var reach := _free_path(from, to)
	if reach < 0.0:
		return []
	var nodes: Array = []
	for c in [[from, 2.6], [from + (to - from).normalized() * reach, 3.0], [to, 2.6]]:
		for i in 8:
			nodes.append((c[0] as Vector3) + Vector3.FORWARD.rotated(Vector3.UP, i * PI / 4.0) * float(c[1]))
	var first: Array = []
	var last: Array = []
	for n: Vector3 in nodes:
		if _free_path(from, n) < 0.0:
			first.append(n)
		if _free_path(n, to) < 0.0:
			last.append(n)
	var best: Array = []
	var best_len := INF
	for a: Vector3 in first:
		if a in last and from.distance_to(a) + a.distance_to(to) < best_len:
			best_len = from.distance_to(a) + a.distance_to(to)
			best = [a]
	if not best.is_empty():
		return best
	for a: Vector3 in first:
		for b: Vector3 in last:
			var l := from.distance_to(a) + a.distance_to(b) + b.distance_to(to)
			if l < best_len and _free_path(a, b) < 0.0:
				best_len = l
				best = [a, b]
	return best


## −1 — путь свободен, иначе сколько метров до помехи.
func _free_path(a: Vector3, b: Vector3) -> float:
	var ball := SphereShape3D.new()
	ball.radius = 0.34
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = Detect.L_WORLD
	q.transform.origin = a + Vector3(0, 0.62, 0)
	q.motion = b - a
	var r := get_world_3d().direct_space_state.cast_motion(q)
	if r.is_empty() or r[0] >= 0.999:
		return -1.0
	var reach: float = a.distance_to(b) * r[0]
	# Точка у самого укрытия: последние сантиметры не мешают.
	return -1.0 if a.distance_to(b) - reach < 0.25 else reach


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


## Короткое перемещение лицом к Вере: шаг вбок, отскок, отход спиной.
## crouched — гуськом, не поднимаясь из-за укрытия. false — там не пройти.
func _side_step(offset: Vector3, spd: float, crouched: bool) -> bool:
	offset.y = 0.0
	var from := global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + offset + offset.normalized() * 0.45, Detect.L_WORLD)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	_run_to(global_position + offset, spd)
	_facing_player = true
	if crouched:
		_set_crouch(true)
	return true


## Вбок относительно направления на Веру (side: −1 или 1), м.
func _side_of_player(side: float, dist: float) -> Vector3:
	var d := player.global_position - global_position
	d.y = 0.0
	return d.normalized().cross(Vector3.UP) * side * dist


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
			var d := (_target if _way.is_empty() else _way[0] as Vector3) - global_position
			d.y = 0
			if not _way.is_empty() and d.length() < 0.6:
				_way.pop_front()
				d = (_target if _way.is_empty() else _way[0] as Vector3) - global_position
				d.y = 0
			if _way.is_empty() and _leaving and d.length() < 0.8:
				# Ещё в переулке: к следующей точке выхода, потом к укрытию.
				if exits.is_empty():
					_leaving = false
					_go_next_cover(true)
				else:
					_run_to(exits.pop_front())
			elif _way.is_empty() and d.length() < 0.45:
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
				_face(player.global_position if _facing_player and player else global_position + dir, delta)
				if get_real_velocity().length() < _move_speed * 0.35:
					_stuck_t += delta
					if _stuck_t > 0.35:
						_stuck_t = 0.0
						_detours += 1
						_detour_side = -_detour_side if _detours > 1 else (1.0 if randf() < 0.5 else -1.0)
						_detour_t = 0.45 + 0.15 * _detours
						_way = _plan_way(global_position, _target)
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
	_dodge_t = maxf(0.0, _dodge_t - get_physics_process_delta_time())
	if visual and visual.has_method("set_pitch") and player and is_instance_valid(player):
		var to := _player_point() - _head()
		visual.set_pitch(atan2(to.y, maxf(0.5, Vector2(to.x, to.z).length())))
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
			# Вера вплотную — отходит спиной, не опуская автомат.
			if dist < 6.0 and _dodge_t <= 0.0:
				_dodge_t = 4.0
				var away := global_position - player.global_position
				away.y = 0.0
				if _side_step(away.normalized() * randf_range(2.0, 3.0), 2.9, false):
					return
			# Чуть сместиться за укрытием гуськом, чтобы высунуться в другом месте.
			if _dodge_t <= 0.0 and randf() < 0.25:
				_dodge_t = 5.0
				if _side_step(_side_of_player(1.0 if randf() < 0.5 else -1.0, randf_range(0.7, 1.2)), 1.5, true):
					return
			# Стреляет только стоя.
			_set_crouch(false)
			_shots_left = randi_range(shots_per_burst.x, shots_per_burst.y)
			_shot_t = randf_range(0.15, 0.3)
			_cycle_t = randf_range(2.2, 3.2)
		return
	# Стоит и стреляет.
	var los := _has_los()
	if los and dist < engage_range:
		_no_los_t = 0.0
		if _can_fire():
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
		var yaw := atan2(-d.x, -d.z)
		# Стоя на месте, к цели за плечом разворачивается клипом поворота.
		if state == COVER and visual and visual.has_method("try_turn") \
				and visual.try_turn(angle_difference(rotation.y, yaw)):
			return
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-delta * 8.0))


func _turning() -> bool:
	return visual != null and visual.has_method("turning") and visual.turning()


## Можно нажимать на спуск: встал в полный рост, не в клипе поворота, автомат
## у плеча и смотрит на Веру. Боком, с колена и на ходу не стреляет.
func _can_fire() -> bool:
	if state != COVER or _crouched or _turning() or not _gun_up():
		return false
	var d := player.global_position - global_position
	return absf(angle_difference(rotation.y, atan2(-d.x, -d.z))) < FIRE_CONE


## Автомат уже вскинут (у фигуры-заглушки — всегда).
func _gun_up() -> bool:
	return visual == null or not visual.has_method("aimed") or visual.aimed()


func _head() -> Vector3:
	return global_position + Vector3(0, 1.5 if not _crouched else 1.0, 0)


func _has_los() -> bool:
	# Видит глазами — и ствол, когда встанет, не упрётся в собственное укрытие.
	return _ray_to_player(_head()) and (_crouched or _ray_to_player(global_position + Vector3(0, GUN_Y, 0)))


func _ray_to_player(from: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, _player_point(), Detect.L_WORLD | Detect.L_PLAYER)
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
	if visual and visual.has_method("fire"):
		visual.fire()
		from = visual.muzzle_position()
	if level:
		level.play_3d("rifle", global_position, -4.0)
		level.muzzle_flash(from, true)
		if not hit:
			var end := aim + (aim - from).normalized() * 6.0
			var query := PhysicsRayQueryParameters3D.create(from, end, Detect.L_WORLD)
			var surface := get_world_3d().direct_space_state.intersect_ray(query)
			if not surface.is_empty():
				level.spawn_impact(surface.position, surface.normal)
				aim = surface.position
			else:
				aim = end
		level.enemy_streak(from, aim)
	if hit and player.has_method("take_damage"):
		player.take_damage(damage, self)


## Выстрел Веры: в голову — сразу насмерть, в тело — 1/body_shots здоровья.
func take_shot(head: bool, from: Node = null) -> void:
	if state == DEAD:
		return
	if level and level.has_method("spawn_blood"):
		level.spawn_blood(_head_col.global_position if head else global_position + Vector3(0, 1.1, 0), head)
	_hit_head = head
	take_damage(max_health * 10.0 if head else max_health / float(maxi(body_shots, 1)) + 0.01, from)


func is_head_hit(hit: Dictionary) -> bool:
	return Hitbox.is_head_hit(self, hit)


func take_damage(amount: float, from: Node = null, at: Variant = null) -> void:
	if state == DEAD:
		return
	_hit_from = at if at != null else ((from as Node3D).global_position if from is Node3D else null)
	health -= amount
	if health <= 0.0:
		_die()
		return
	if state == IDLE:
		activate()
	_hit_head = false
	if state == COVER and not _crouched:
		# Ранен на открытом месте: иногда отскакивает вбок, иначе садится.
		if _dodge_t <= 0.0 and randf() < 0.5:
			_dodge_t = 3.0
			var side := 1.0 if randf() < 0.5 else -1.0
			if _side_step(_side_of_player(side, randf_range(1.6, 2.6)), 4.3, false):
				return
		_set_crouch(true)
		_cycle_t = randf_range(0.8, 1.4)


## Выкрик на бегу: голос идёт от самого солдата, смерть его обрывает.
func shout(text: String) -> void:
	if state == DEAD or level == null:
		return
	if is_instance_valid(_voice):
		_voice.queue_free()
	_voice = level.voice_3d(self, "soldier_a" if get_instance_id() % 4 < 2 else "soldier_b", text)


func _die() -> void:
	state = DEAD
	if is_instance_valid(_voice):
		_voice.queue_free()
	collision_layer = 0
	collision_mask = Detect.L_WORLD
	_col.disabled = true
	_head_col.disabled = true
	if visual and visual.has_method("die"):
		visual.die(_hit_from, _hit_head)
	elif visual and visual.has_method("pose"):
		visual.pose("dead")
	Loco.drive(visual, "dead")
	if level:
		level.play_3d("hurt", global_position, -8.0)
	died.emit(self)


func is_dead() -> bool:
	return state == DEAD
