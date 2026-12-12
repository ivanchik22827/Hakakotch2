extends Node3D
## Немецкий солдат в главе: готовая модель characters/nacik со своим
## AnimationTree. Решает, куда бежать и когда стрелять, по-прежнему
## enemy.gd или patrol.gd; этот узел переводит скорость и позу в параметры
## дерева. Ходьба самой модели и её поиск цели выключены, а повороты на 90°,
## смерть, вспышка и отдача берутся из nacik_character.gd.
##
## with_lamp — патрульный: на поясе висит фонарь Artemiy/Projector и светит
## ровно вперёд, куда повёрнут корпус. Руки заняты автоматом.

const LAMP := preload("res://Artemiy/Projector/model/projector2.glb")

## Скорости, с которыми клипы на самом деле шагают, м/с (замерены по опорной
## ступне). Экспортированные у модели walk_speed/run_speed меньше в 1,4 раза —
## с ними ступни уезжают назад.
const WALK := 1.62
const RUN := 4.1
const SPRINT := 5.9
const CROUCH := 1.78
## Где эти клипы стоят в поле locomotion. Между шагом и бегом останавливаться
## нельзя: клипы разной длины, их смесь путает ноги. Поэтому режим один.
const GAITS := [[0.4, WALK], [1.0, RUN], [1.5, SPRINT]]
## Скорость перехода в следующий режим, м/с (и запас, чтобы не дёргался).
const GAIT_UP := [2.9, 5.0]
const GAIT_GAP := 0.3
## Фонарь на ремне: сдвиг от кости таза (солдат смотрит в −Z).
const LAMP_BELT := Vector3(-0.1, 0.06, -0.2)
const LAMP_HEIGHT := 0.2
## Слой моделей патрульных: их собственный фонарь не отбрасывает от них тень.
const PATROL_LAYER := 1 << 9

@export var with_lamp := false

@onready var body: CharacterBody3D = $Body
@onready var tree: AnimationTree = $Body/AnimationTree
@onready var skeleton: Skeleton3D = $Body/Facing/Model/Skeleton3D
@onready var owner_body := get_parent() as CharacterBody3D

var lamp: Node3D

var _pose := "stand"
var _crouch_w := 0.0
var _aim_w := 0.0
var _blend := Vector2.ZERO
var _gait := 0
var _pitch := 0.0
var _glass := Vector3.ZERO
var _hips := -1
var _turn_from := 0.0
var _was_turning := false


func _ready() -> void:
	body.auto_engage = false
	body.set_physics_process(false)
	body.collision_layer = 0
	body.collision_mask = 0
	($Body/Collision as CollisionShape3D).disabled = true
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_add_diagonals()
	# Сдвиг по фазе, чтобы солдаты не шагали в ногу.
	tree.advance(randf() * 2.0)
	var at := BoneAttachment3D.new()
	at.name = "HeadSocket"
	at.bone_name = "mixamorig_Head"
	skeleton.add_child(at)
	var m := Marker3D.new()
	m.name = "HeadHitbox"
	m.position = Vector3(0, 0.07, 0.01)
	at.add_child(m)
	if with_lamp:
		_add_lamp()


## В поле движения у модели только четыре стороны, а клипы наискось есть в
## библиотеке — добавляем их (дерево общее, поэтому один раз на всех).
func _add_diagonals() -> void:
	var loco := tree.tree_root.get_node("locomotion") as AnimationNodeBlendSpace2D
	if loco.get_blend_point_count() > 13:
		return
	var crouch := tree.tree_root.get_node("crouch") as AnimationNodeBlendSpace2D
	var sides := {"forward left": Vector2(-1, 1), "forward right": Vector2(1, 1),
		"backward left": Vector2(-1, -1), "backward right": Vector2(1, -1)}
	for side: String in sides:
		var d: Vector2 = (sides[side] as Vector2).normalized()
		for g in [["walk ", 0.4], ["run ", 1.0], ["sprint ", 1.5]]:
			_add_clip(loco, g[0] + side, d * float(g[1]))
		_add_clip(crouch, "walk crouching " + side, d)


func _add_clip(space: AnimationNodeBlendSpace2D, clip: String, at: Vector2) -> void:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	space.add_blend_point(node, at, -1, clip)


func get_pose() -> String:
	return _pose


func pose(p: String) -> void:
	if _pose == "dead":
		return
	if p == "dead":
		die()
		return
	_pose = p


## Смерть: клип по тому, откуда прилетело (from — мировая точка) и куда.
func die(from: Variant = null, head := false) -> void:
	if _pose == "dead":
		return
	var kind := &"death from the front"
	if _crouch_w > 0.5:
		kind = &"death crouching headshot front"
	else:
		var d := Vector3(0, 0, -1)
		if from != null:
			d = global_basis.orthonormalized().inverse() * ((from as Vector3) - global_position)
			d.y = 0.0
			d = d.normalized()
		if head:
			kind = &"death from back headshot" if d.z > 0.0 else &"death from front headshot"
		elif d.x > 0.75:
			kind = &"death from right"
		elif d.z > 0.0:
			kind = &"death from the back"
	_pose = "dead"
	body.facing.rotation.y = 0.0
	body.die(kind)


# ---------------- стрельба ----------------

func muzzle_position() -> Vector3:
	return (body.muzzle as Node3D).global_position


## Автомат у плеча и солдат уже стоит в полный рост (или для позы с колена —
## уже сел). Пока модель встаёт из-за мешков, стрелять рано.
func aimed() -> bool:
	if _aim_w < 0.95 or turning():
		return false
	return _crouch_w > 0.95 if _pose == "crouch_aim" else _crouch_w < 0.05


func fire() -> void:
	body._flash_light.visible = false
	body._flash_sprite.scale = Vector3.ONE * randf_range(0.45, 0.68)
	body._flash_sprite.visible = true
	body._flash_sprite.rotation.z = randf_range(0.0, TAU)
	body._flash_timer = 0.033
	body._recoil = 0.09


## Наклон ствола к цели, рад (вверх — плюс).
func set_pitch(p: float) -> void:
	_pitch = clampf(p, -0.8, 0.8)


# ---------------- повороты на месте ----------------

func turning() -> bool:
	return not body._turn_clip.is_empty()


## Цель сбоку или за спиной — поворот клипом. diff — на сколько довернуть, рад.
func try_turn(diff: float) -> bool:
	if _pose == "dead" or turning():
		return turning()
	if absf(diff) < deg_to_rad(62.0) or _blend.length() > 0.25:
		return false
	var crouched := _crouch_w > 0.5
	if diff > 0.0:
		body.crouch_turn_left() if crouched else body.turn_left()
	else:
		body.crouch_turn_right() if crouched else body.turn_right()
	return true


# ---------------- фонарь ----------------

func _add_lamp() -> void:
	lamp = Node3D.new()
	lamp.name = "Projector"
	add_child(lamp)
	var model := LAMP.instantiate() as Node3D
	var ab := AABB()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		ab = (mi as MeshInstance3D).mesh.get_aabb()
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Стекло модели смотрит в +Z и стоит в верхней трети корпуса; ноль узла —
	# середина корпуса, стекло — в −Z.
	var k := LAMP_HEIGHT / ab.size.y
	var turned := Basis(Vector3.UP, PI).scaled(Vector3.ONE * k)
	var mid := Vector3(ab.get_center().x, ab.size.y * 0.42, 0.0)
	model.transform = Transform3D(turned, -(turned * mid))
	lamp.add_child(model)
	_glass = Vector3(0.0, LAMP_HEIGHT * 0.24, -LAMP_HEIGHT * 0.22)
	_hips = skeleton.find_bone("mixamorig_Hips")
	_follow_belt()
	# Колени и автомат не должны перечёркивать пятно света.
	for g in body.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers = PATROL_LAYER


## Направление луча: вперёд по корпусу. В клипе поворота корень стоит,
## крутится таз, поэтому прибавляется его угол.
func lamp_forward() -> Vector3:
	var yaw := 0.0
	if turning():
		yaw = angle_difference(_turn_from, _hips_yaw())
	return (-global_basis.z).rotated(Vector3.UP, yaw).normalized()


func _hips_yaw() -> float:
	var z := skeleton.get_bone_global_pose(_hips).basis.z
	return atan2(z.x, z.z)


func _follow_belt() -> void:
	var dir := lamp_forward()
	var hips := skeleton.global_transform * skeleton.get_bone_global_pose(_hips).origin
	var b := Basis.looking_at(dir, Vector3.UP)
	lamp.global_transform = Transform3D(b, hips + b * LAMP_BELT)


func glass_position() -> Vector3:
	return lamp.global_transform * _glass


## Убит: фонарь выпал и лежит на боку у светового пятна pivot.
func drop_lamp(pivot: Node3D) -> void:
	var to := pivot.global_transform * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, -0.06, 0.12))
	var from := lamp.global_transform
	lamp.reparent(owner_body)
	var tw := lamp.create_tween()
	tw.tween_method(func(t: float) -> void:
		var x := from.interpolate_with(to, t)
		x.origin.y = lerpf(from.origin.y, to.origin.y, t * t)
		lamp.global_transform = x, 0.0, 1.0, 0.45)


# ---------------- каждый кадр ----------------

func _physics_process(delta: float) -> void:
	body._flash_timer = maxf(0.0, body._flash_timer - delta)
	if body._flash_timer <= 0.0:
		body._flash_light.visible = false
		body._flash_sprite.visible = false
	body._recoil = move_toward(body._recoil, 0.0, delta * 1.2)
	(body.grip as Node3D).rotation.x = -body._recoil
	if _pose == "dead":
		if tree.active:
			tree.advance(delta)
		return
	var crouched := _pose in ["crouch", "crouch_aim"]
	var aiming := _pose in ["aim", "crouch_aim"]
	_crouch_w = move_toward(_crouch_w, 1.0 if crouched else 0.0, delta * 6.0)
	_aim_w = move_toward(_aim_w, 1.0 if aiming else 0.0, delta * 6.0)
	tree.set("parameters/ground/blend_amount", _crouch_w)
	tree.set("parameters/aimed/blend_amount", _crouch_w)
	tree.set("parameters/base/blend_amount", _aim_w)
	var v := owner_body.velocity if owner_body else Vector3.ZERO
	v.y = 0.0
	var local := global_basis.orthonormalized().inverse() * v
	var planar := Vector2(local.x, -local.z)
	var speed := planar.length()
	while _gait < 2 and speed > float(GAIT_UP[_gait]):
		_gait += 1
	while _gait > 0 and speed < float(GAIT_UP[_gait - 1]) - GAIT_GAP:
		_gait -= 1
	var want := Vector2.ZERO
	var rate := 1.0
	if speed > 0.15:
		var ring: float = 1.0 if crouched else float(GAITS[_gait][0])
		var native: float = CROUCH if crouched else float(GAITS[_gait][1])
		# Клипы стоят через 45°: точка — на ребре восьмиугольника между соседними.
		var off := fposmod(planar.angle(), PI / 4.0) - PI / 8.0
		var dir := planar.normalized() * cos(PI / 8.0) / cos(off)
		# Темп клипа — по настоящей скорости, чтобы ступни не скользили.
		rate = clampf(speed / (native * dir.length()), 0.6, 1.7)
		want = dir * ring
	_blend = _blend.lerp(want, 1.0 - exp(-12.0 * delta))
	tree.set("parameters/crouch/blend_position", _blend if crouched else Vector2.ZERO)
	tree.set("parameters/locomotion/blend_position", Vector2.ZERO if crouched else _blend)
	if turning():
		rate = 1.35
		if not _was_turning and _hips >= 0:
			_turn_from = _hips_yaw()
	_was_turning = turning()
	tree.advance(delta * rate)
	# Клип поворота доиграл: модель переносит угол в Facing, а мы — в корень солдата.
	var f: Node3D = body.facing
	if absf(f.rotation.y) > 0.001 and owner_body:
		owner_body.rotation.y += f.rotation.y
		f.rotation.y = 0.0
	body._aim_pitch_value = lerpf(body._aim_pitch_value, _pitch if aiming else 0.0, 1.0 - exp(-8.0 * delta))
	if body._aim_pitch:
		# В aim_pitch.gd плюс наклоняет ствол вверх.
		body._aim_pitch.set("pitch", body._aim_pitch_value)
	if lamp:
		_follow_belt()
