extends CharacterBody3D
## Вера: бег, спринт со стаминой, присед (C — переключить, Ctrl — держать),
## стрельба лучом из центра экрана, перезарядка, здоровье.
## Ввод — физические клавиши (InputMap не трогаем).
## Узлы: Player → Col (CollisionShape3D), Visual (фигура/модель), Muzzle.

signal died
signal fired(pos: Vector3)

const Detect := preload("res://chapters/vera/scripts/detect.gd")

@export var walk_speed := 2.6          ## шаг (клип ходьбы)
@export var sprint_speed := 5.2        ## бег с Shift (клип бега)
@export var aim_speed := 1.8
@export var crouch_speed := 1.8
@export var stand_height := 1.7
@export var crouch_height := 1.1
@export var sprint_seconds := 6.0        ## полный запас стамины в секундах бега
@export var regen_seconds := 2.6         ## полное восстановление
@export var regen_delay := 0.9           ## пауза перед восстановлением
@export var max_health := 100.0
@export var mag_size := 8
@export var damage := 40.0
@export var reload_time := 1.3
@export var damage_taken_mult := 1.6     ## во сколько раз пули врагов больнее базового урона
@export var hit_slow := 0.45             ## замедление при ранении (доля скорости)
@export var hit_slow_time := 0.7         ## сколько длится замедление, сек

var level: Node
var cam_rig: Node3D
var control := true
var invulnerable := false
var health := 100.0
var stamina := 1.0
var exhausted := false
var sprinting := false
var mag := 8
var reloading := false
var dead := false
var crouching := false

var _stam_pause := 0.0
var _fire_cd := 0.0
var _regen_t := 0.0
var _aim_hold := 0.0
var _move_dir := Vector3.ZERO
var _crouch_toggle := false
var _slow_t := 0.0
var _cap: CapsuleShape3D
var _col: CollisionShape3D
@onready var visual: Node3D = $Visual
@onready var muzzle: Node3D = $Muzzle


func _ready() -> void:
	collision_layer = Detect.L_PLAYER
	collision_mask = Detect.L_WORLD | Detect.L_ENEMY | Detect.L_ALLY | Detect.L_PBLOCK
	floor_snap_length = 0.4
	health = max_health
	mag = mag_size
	_col = get_node_or_null("Col")
	if _col and _col.shape is CapsuleShape3D:
		_cap = (_col.shape as CapsuleShape3D).duplicate()
		_col.shape = _cap


func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


func is_aiming() -> bool:
	return control and not dead and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func is_moving() -> bool:
	return Vector2(velocity.x, velocity.z).length() > 0.5


func _unhandled_input(event: InputEvent) -> void:
	if not control or dead:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			try_fire()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R:
			start_reload()
		elif event.physical_keycode == KEY_C:
			_crouch_toggle = not _crouch_toggle


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	var input := Vector2.ZERO
	if control and not dead:
		if _key(KEY_W) or _key(KEY_UP):
			input.y -= 1
		if _key(KEY_S) or _key(KEY_DOWN):
			input.y += 1
		if _key(KEY_A) or _key(KEY_LEFT):
			input.x -= 1
		if _key(KEY_D) or _key(KEY_RIGHT):
			input.x += 1
	input = input.limit_length(1.0)
	var aiming := is_aiming()
	var fwd := Vector3.FORWARD
	var right := Vector3.RIGHT
	if cam_rig:
		fwd = cam_rig.forward_flat()
		right = cam_rig.right_flat()
		cam_rig.aiming = aiming
	var dir := (fwd * -input.y + right * input.x)
	_move_dir = dir

	var want_sprint := control and not dead and (_key(KEY_SHIFT)) and input.length() > 0.1 and not aiming
	# Присед: C переключает, Ctrl держит. Бег поднимает на ноги.
	if want_sprint:
		_crouch_toggle = false
	var want_crouch := control and not dead and (_crouch_toggle or _key(KEY_CTRL))
	if want_crouch != crouching:
		if want_crouch or _can_stand():
			_set_crouch(want_crouch)
	if crouching:
		want_sprint = false
	sprinting = want_sprint and not exhausted and stamina > 0.0
	if sprinting:
		stamina -= delta / sprint_seconds
		_stam_pause = regen_delay
		if stamina <= 0.0:
			stamina = 0.0
			exhausted = true
	else:
		_stam_pause -= delta
		if _stam_pause <= 0.0:
			stamina = minf(1.0, stamina + delta / regen_seconds)
			if exhausted and stamina >= 0.35:
				exhausted = false

	var speed := walk_speed
	if crouching:
		speed = minf(crouch_speed, aim_speed if aiming else crouch_speed)
	elif aiming:
		speed = aim_speed
	elif sprinting:
		speed = sprint_speed
	# Ранение: Веру на миг «сбивает» — скорость падает и плавно возвращается.
	if _slow_t > 0.0:
		_slow_t = maxf(0.0, _slow_t - delta)
		speed *= 1.0 - hit_slow * (_slow_t / hit_slow_time)
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv = hv.move_toward(dir * speed, delta * (40.0 if dir.length() > 0.1 else 30.0))
	velocity.x = hv.x
	velocity.z = hv.z
	move_and_slide()

	# Поворот: в прицеле — по камере, иначе — по движению.
	_aim_hold = maxf(0.0, _aim_hold - delta)
	if (aiming or _aim_hold > 0.0) and cam_rig:
		rotation.y = lerp_angle(rotation.y, cam_rig.yaw, 1.0 - exp(-delta * 18.0))
	elif dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-delta * 12.0))
	if visual and visual.has_method("update_state"):
		visual.update_state(aiming or _aim_hold > 0.0, crouching, cam_rig.pitch if cam_rig else 0.0,
			angle_difference(rotation.y, cam_rig.yaw) if cam_rig and control else 0.0)
	if visual and visual.has_method("pose") and not dead:
		var p := "crouch" if crouching else ("aim" if (aiming or _aim_hold > 0.0) else "stand")
		if visual.get_pose() != p:
			visual.pose(p)

	_fire_cd = maxf(0.0, _fire_cd - delta)
	if not dead and health < max_health:
		_regen_t -= delta
		if _regen_t <= 0.0:
			health = minf(max_health, health + 6.0 * delta)
	if level and level.hud:
		level.hud.set_stamina(stamina, exhausted)
		level.hud.set_health(health / max_health)
		level.hud.set_ammo(mag, reloading)
		if cam_rig:
			level.hud.set_aim(cam_rig.aim)


func try_fire() -> void:
	if dead or not control or reloading or _fire_cd > 0.0:
		return
	if mag <= 0:
		if level:
			level.play_2d("empty", -6.0)
		start_reload()
		return
	mag -= 1
	_fire_cd = 0.24
	_aim_hold = 0.8
	if cam_rig:
		rotation.y = cam_rig.yaw
	var ray: Array = cam_rig.aim_ray() if cam_rig else [global_position + Vector3(0, 1.5, 0), -global_basis.z]
	var origin: Vector3 = ray[0]
	var dir: Vector3 = ray[1]
	var chest := global_position + Vector3(0, 0.9 if crouching else 1.4, 0)
	var from := origin + dir * maxf(0.0, (chest - origin).dot(dir))
	var to := from + dir * 150.0
	var q := PhysicsRayQueryParameters3D.create(from, to, Detect.L_WORLD | Detect.L_ENEMY)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	if not hit.is_empty():
		end = hit["position"]
		var c: Object = hit["collider"]
		if c and c.has_method("take_shot"):
			# Хитбоксы: голова — отдельная форма (scripts/hitbox.gd).
			var head: bool = c.is_head_hit(hit)
			c.take_shot(head, self)
			if level:
				level.hit_marker(head)
		elif c and c.has_method("take_damage"):
			var head: bool = (c as Node3D).global_position.y + 1.42 < end.y
			c.take_damage(damage * (2.6 if head else 1.0), self)
			if level:
				level.hit_marker(head)
		elif level:
			level.spawn_impact(end, hit["normal"])
	# Ствол модели, если пистолет уже поднят; выстрел навскидку — из точки Muzzle.
	var tip := muzzle.global_position
	if visual and visual.has_method("fire"):
		if visual.muzzle_ready():
			tip = visual.muzzle_position()
		visual.fire()
	if level:
		level.spawn_tracer(tip, end)
		level.play_3d("pistol", global_position, 0.0)
		level.muzzle_flash(tip)
	if cam_rig:
		cam_rig.pitch += deg_to_rad(0.9)
		cam_rig.shake(0.15)
	fired.emit(global_position)
	if mag == 0:
		start_reload()


func start_reload() -> void:
	if reloading or mag == mag_size or dead:
		return
	reloading = true
	if visual and visual.has_method("reload"):
		visual.reload(reload_time)
	if level:
		level.play_2d("reload", -4.0)
	var tw := create_tween()
	tw.tween_interval(reload_time)
	tw.tween_callback(func() -> void:
		mag = mag_size
		reloading = false)


func take_damage(amount: float, _from: Node = null) -> void:
	# Пока идёт возврат к точке, урона нет: иначе вторую смерть не засчитать и глава встанет.
	if dead or invulnerable or (level and level.get("_respawning")):
		return
	amount *= damage_taken_mult
	health -= amount
	_regen_t = 6.0
	_slow_t = hit_slow_time
	if level:
		level.hud.flash_damage(0.25 + amount * 0.01)
		if level.hud.has_method("blood_hit"):
			level.hud.blood_hit(clampf(amount / 30.0, 0.35, 1.0))
		level.play_2d("hurt", -3.0)
		if level.has_method("spawn_blood"):
			level.spawn_blood(global_position + Vector3(0, 1.1 if not crouching else 0.7, 0), false)
		if cam_rig:
			cam_rig.shake(0.35)
	if health > 0.0 and visual and visual.has_method("hit"):
		visual.hit()
	if health <= 0.0:
		health = 0.0
		dead = true
		velocity = Vector3.ZERO
		if visual and visual.has_method("pose"):
			visual.pose("dead")
		died.emit()


func respawn(xf: Transform3D) -> void:
	global_transform = xf
	velocity = Vector3.ZERO
	health = max_health
	stamina = 1.0
	exhausted = false
	mag = mag_size
	reloading = false
	dead = false
	_aim_hold = 0.0
	_slow_t = 0.0
	_crouch_toggle = false
	_set_crouch(false)
	if visual and visual.has_method("pose"):
		visual.pose("stand")
	if cam_rig:
		cam_rig.snap_behind()


## Точка, в которую целятся враги и которую проверяют фонари.
func aim_point() -> Vector3:
	return global_position + Vector3(0, 0.75 if crouching else 1.3, 0)


func _set_crouch(c: bool) -> void:
	crouching = c
	if _cap:
		_cap.height = crouch_height if c else stand_height
		_col.position.y = _cap.height * 0.5


## Можно ли встать: над головой нет препятствия.
func _can_stand() -> bool:
	var from := global_position + Vector3(0, crouch_height - 0.1, 0)
	var to := global_position + Vector3(0, stand_height + 0.1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, Detect.L_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
