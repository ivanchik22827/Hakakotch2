@tool
extends Node3D
## Персонаж-заглушка главы Евфросинии.
##
## Визуал (узел Visual) отделён от коллизии (Blocker) и от точки
## взаимодействия (отдельный узел Interactable в сцене главы).
## Если художник кладёт в Visual свою модель, процедурная «кукла» не строится,
## а позы/жесты пытаются играть анимации с теми же именами в AnimationPlayer
## внутри модели (см. ASSETS.md). Перед персонажа — локальная ось -Z.

const TALKING := preload("res://Artemiy/Man_2/animations/Talking (1).fbx")
const SEATED := preload("res://Artemiy/girl/animations/Sitting Idle.fbx")
const THIEF_SQUARE_IDLE := preload("res://Artemiy/Thief/animations/Sitting Idle (1).fbx")
const THIEF_SITTING := preload("res://Artemiy/Thief/animations/Sitting.fbx")
const ARGUING := preload("res://Artemiy/Man_1/animations/Standing Arguing.fbx")

@export var character_scene: PackedScene
@export var character_material: Material
@export var display_id := ""
## euphrosyne | nun | adult_f | adult_m | child_f | child_m | elder
@export var kind := "adult_f"
@export var height := 1.65
@export var robe_color := Color(0.45, 0.38, 0.3)
@export var accent_color := Color(0.85, 0.8, 0.7)
## still | sway | chew | fidget | watch | hunch | breathe
@export var idle_style := "breathe"
@export var start_pose := "stand"
## false — у персонажа нет своей коллизии (Евфросиния под управлением игрока).
@export var has_blocker := true
@export var start_present := true

var puppet: Node3D
var idle_node: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var hand_slot: Node3D
var hand_mesh_r: MeshInstance3D
var _anim: AnimationPlayer
var _walking := false
var _t := 0.0
var _pose := "stand"
var _hand_mat: StandardMaterial3D
const EU_CLIPS := {
	"walk": preload("res://Artemiy/Efrosinya/animations/Standard Walk.fbx"),
	"kneel_down": preload("res://Artemiy/Efrosinya/animations/Kneeling Down.fbx"),
	"kneel_idle": preload("res://Artemiy/Efrosinya/animations/Kneeling.fbx"),
	"talk_a": preload("res://Artemiy/Efrosinya/animations/Talking.fbx"),
	"talk_b": preload("res://Artemiy/Efrosinya/animations/Talking (1).fbx"),
}
var _talk_variant := false
var _built := false


func _ready() -> void:
	_t = randf() * 10.0
	_build_if_needed()
	if not Engine.is_editor_hint():
		_setup_blocker()
		set_pose(start_pose, 0.0)
		set_present(start_present)


func _setup_blocker() -> void:
	var blk := get_node_or_null("Blocker") as StaticBody3D
	if blk == null:
		return
	if not has_blocker:
		blk.queue_free()
		return
	var cs := blk.get_node_or_null("Shape") as CollisionShape3D
	if cs and cs.shape is CapsuleShape3D:
		var cap := (cs.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		cap.radius = 0.24 if kind.begins_with("child") else 0.32
		cap.height = maxf(height, cap.radius * 2.0 + 0.1)
		cs.shape = cap
		cs.position = Vector3(0, cap.height * 0.5, 0)
	# Слой 2: люди. Камера их не «упирает» (её луч видит только слой 1).
	blk.collision_layer = 2


## Показать/убрать персонажа вместе с его коллизией.
func set_present(on: bool) -> void:
	visible = on
	var blk := get_node_or_null("Blocker") as StaticBody3D
	if blk and not blk.is_queued_for_deletion():
		blk.collision_layer = 2 if on else 0


func _build_if_needed() -> void:
	if _built:
		return
	_built = true
	var visual := get_node_or_null("Visual") as Node3D
	if visual == null:
		visual = Node3D.new()
		visual.name = "Visual"
		add_child(visual)
	if character_scene:
		_build_character(visual)
		return
	# Художественная модель внутри Visual отключает куклу.
	for c in visual.get_children():
		if c.owner != null and not c.name.begins_with("_"):
			_anim = c.find_child("AnimationPlayer", true, false) as AnimationPlayer
			puppet = visual
			idle_node = c as Node3D
			head = c.find_child("Head", true, false) as Node3D
			hand_slot = c.find_child("HandSlot", true, false) as Node3D
			if hand_slot == null:
				hand_slot = Node3D.new()
				hand_slot.name = "_HandSlot"
				hand_slot.position = Vector3(0.25, height * 0.5, -0.2)
				visual.add_child(hand_slot)
			return
	_build_puppet(visual)


func _build_character(visual: Node3D) -> void:
	# Imported animation FBXs contain the skinned mesh and its Mixamo skeleton.
	var model := character_scene.instantiate() as Node3D
	visual.add_child(model)
	var mesh_node := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	mesh_node.material_override = character_material
	model.scale *= height / mesh_node.mesh.get_aabb().size.y
	model.rotation.y = PI
	puppet = visual
	idle_node = visual
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var bones := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if bones:
		var hand := BoneAttachment3D.new()
		bones.add_child(hand)
		hand.bone_name = "mixamorig_RightHand"
		hand_slot = Node3D.new()
		hand.add_child(hand_slot)
		hand_slot.scale = Vector3.ONE / model.scale.x
	else:
		hand_slot = Node3D.new()
		hand_slot.position = Vector3(0.25, height * 0.5, -0.2)
		visual.add_child(hand_slot)
	if not _anim:
		return
	var library := AnimationLibrary.new()
	var personal := _anim.get_animation("mixamo_com").duplicate() as Animation
	personal.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("personal", personal)
	var standing := personal
	if kind.begins_with("child") or kind in ["adult_f", "nun", "elder"]:
		standing = _import_pose(TALKING, bones)
	library.add_animation("stand", standing)
	var sitting := personal
	if display_id == "ivas":
		sitting = _import_pose(THIEF_SITTING, bones)
		library.add_animation("square_idle", _import_pose(THIEF_SQUARE_IDLE, bones))
	elif not kind.begins_with("child"):
		sitting = _import_pose(SEATED, bones)
	library.add_animation("sit", sitting)
	if display_id == "ulita":
		library.add_animation("write_seated", _seated_writing(sitting))
	if display_id == "zhdan":
		var argue := _import_pose(ARGUING, bones)
		argue.loop_mode = Animation.LOOP_NONE
		library.add_animation("argue", argue)
	if kind == "euphrosyne" or display_id in ["ioann", "marylya", "ksenya"]:
		for name_ in EU_CLIPS:
			if kind != "euphrosyne" and name_ != "walk":
				continue
			var clip := _import_pose(EU_CLIPS[name_], bones)
			if name_ == "kneel_down":
				clip.loop_mode = Animation.LOOP_NONE
			if name_ == "walk":
				for i in clip.get_track_count():
					if clip.track_get_type(i) == Animation.TYPE_POSITION_3D and String(clip.track_get_path(i)).ends_with("Hips"):
						var origin: Vector3 = clip.track_get_key_value(i, 0)
						for key in clip.track_get_key_count(i):
							var point: Vector3 = clip.track_get_key_value(i, key)
							clip.track_set_key_value(i, key, Vector3(origin.x, point.y, origin.z))
			library.add_animation(name_, clip)
	_anim.add_animation_library("village", library)
	if kind == "euphrosyne":
		_anim.set_blend_time("village/kneel_down", "village/kneel_idle", 0.45)
		_anim.set_blend_time("village/kneel_idle", "village/kneel_down", 0.35)
	_play_character_pose(start_pose)
	_anim.seek(fmod(absf(float(display_id.hash())) * 0.013, _anim.current_animation_length), true)


func _seated_writing(seated: Animation) -> Animation:
	var writing := seated.duplicate() as Animation
	writing.length = 1.7
	writing.loop_mode = Animation.LOOP_NONE
	for i in writing.get_track_count():
		if writing.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := String(writing.track_get_path(i).get_subname(0))
		if not (bone.ends_with("RightForeArm") or bone.ends_with("RightHand")):
			continue
		var axis := Vector3.RIGHT if bone.ends_with("RightForeArm") else Vector3.UP
		for key in range(writing.track_get_key_count(i) - 1, -1, -1):
			writing.track_remove_key(i, key)
		for frame in 22:
			var t := frame * writing.length / 21.0
			var base := seated.rotation_track_interpolate(i, t)
			var stroke := sin(t * 13.0) * sin(PI * frame / 21.0) * 0.17
			writing.rotation_track_insert_key(i, t, base * Quaternion(axis, stroke))
	return writing


func _import_pose(source: PackedScene, target: Skeleton3D) -> Animation:
	var donor := source.instantiate()
	var player := donor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip := player.get_animation("mixamo_com").duplicate() as Animation
	var source_rig := donor.find_child("Skeleton3D", true, false) as Skeleton3D
	for i in range(clip.get_track_count() - 1, -1, -1):
		var path := clip.track_get_path(i)
		if path.get_subname_count() == 0:
			clip.remove_track(i)
			continue
		var bone := target.find_bone(path.get_subname(0))
		if bone < 0:
			clip.remove_track(i)
			continue
		if clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
			var src := source_rig.get_bone_rest(source_rig.find_bone(path.get_subname(0))).origin
			var dst := target.get_bone_rest(bone).origin
			var ratio := dst.length() / maxf(src.length(), 0.001)
			for key in clip.track_get_key_count(i):
				var position_key: Vector3 = clip.track_get_key_value(i, key)
				clip.track_set_key_value(i, key, dst + (position_key - src) * ratio)
	donor.free()
	clip.loop_mode = Animation.LOOP_LINEAR
	return clip


func _character_pose_clip(pose: String) -> String:
	if kind == "euphrosyne" and pose in ["walk", "kneel_idle", "talk_a", "talk_b"]:
		return "village/" + pose
	if display_id == "ivas" and pose == "kneel":
		return "village/square_idle"
	return "village/sit" if pose in ["sit", "kneel", "cower"] else "village/stand"


func _play_character_pose(pose: String) -> void:
	var clip := _character_pose_clip(pose)
	if _anim.current_animation != clip:
		_anim.play(clip, 0.18, 1.35 if clip == "village/walk" else 1.0)


func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


func _build_puppet(visual: Node3D) -> void:
	var child := kind.begins_with("child")
	var head_r := height * (0.1 if child else 0.075)
	var body_h := height - head_r * 2.0 - 0.02
	var top_r := height * (0.1 if child else 0.085)
	var bot_r := top_r * (1.35 if kind in ["euphrosyne", "nun", "adult_f", "child_f", "elder"] else 1.1)
	if kind == "adult_m" or kind == "child_m":
		top_r *= 1.12
	var skin := Color(0.93, 0.8, 0.68)

	puppet = Node3D.new()
	puppet.name = "_Puppet"
	visual.add_child(puppet)
	idle_node = Node3D.new()
	idle_node.name = "_Idle"
	puppet.add_child(idle_node)

	var body := CylinderMesh.new()
	body.top_radius = top_r
	body.bottom_radius = bot_r
	body.height = body_h
	body.radial_segments = 20
	body.rings = 2
	_mesh(idle_node, body, _mat(robe_color), Vector3(0, body_h * 0.5, 0), "_Body")
	# Пояс/отделка — помогает читать силуэт и перед.
	var belt := CylinderMesh.new()
	belt.top_radius = top_r * 1.08
	belt.bottom_radius = top_r * 1.12
	belt.height = 0.05
	belt.radial_segments = 20
	_mesh(idle_node, belt, _mat(accent_color), Vector3(0, body_h * 0.62, 0), "_Belt")

	head = Node3D.new()
	head.name = "_Head"
	head.position = Vector3(0, body_h, 0)
	idle_node.add_child(head)
	var hs := SphereMesh.new()
	hs.radius = head_r
	hs.height = head_r * 2.0
	hs.radial_segments = 20
	hs.rings = 10
	_mesh(head, hs, _mat(skin), Vector3(0, head_r, 0), "_HeadMesh")
	# «Лицо»: светлая пластина спереди — показывает, куда смотрит человек.
	var face := SphereMesh.new()
	face.radius = head_r * 0.62
	face.height = head_r * 0.5
	var fm := _mat(skin.lightened(0.25))
	var fmi := _mesh(head, face, fm, Vector3(0, head_r * 0.95, -head_r * 0.72), "_Face")
	fmi.rotation_degrees.x = 90
	# Головной убор.
	match kind:
		"euphrosyne", "nun":
			var veil := SphereMesh.new()
			veil.radius = head_r * 1.22
			veil.height = head_r * 2.6
			var vm := _mesh(head, veil, _mat(accent_color if kind == "nun" else Color(0.12, 0.12, 0.16)), Vector3(0, head_r * 1.05, head_r * 0.22), "_Veil")
			vm.scale = Vector3(1, 1, 0.95)
			var cap := SphereMesh.new()
			cap.radius = head_r * 1.05
			cap.height = head_r * 1.2
			_mesh(head, cap, _mat(Color(0.9, 0.88, 0.82) if kind == "euphrosyne" else robe_color.lightened(0.3)), Vector3(0, head_r * 1.45, 0.0), "_Cap")
			if kind == "euphrosyne":
				# Светлая наплечная полоса — отличает её от сестёр на дальнем плане.
				var stole := BoxMesh.new()
				stole.size = Vector3(0.07, body_h * 0.75, 0.04)
				_mesh(idle_node, stole, _mat(Color(0.95, 0.82, 0.45), 0.5), Vector3(0, body_h * 0.6, -top_r * 1.02), "_Stole")
		"adult_f", "child_f", "elder":
			var scarf := SphereMesh.new()
			scarf.radius = head_r * 1.12
			scarf.height = head_r * 1.5
			_mesh(head, scarf, _mat(accent_color), Vector3(0, head_r * 1.35, head_r * 0.12), "_Scarf")
		"adult_m":
			var hat := CylinderMesh.new()
			hat.top_radius = head_r * 0.85
			hat.bottom_radius = head_r * 1.05
			hat.height = head_r * 0.7
			_mesh(head, hat, _mat(accent_color), Vector3(0, head_r * 1.85, 0), "_Hat")
		"child_m":
			var hair := SphereMesh.new()
			hair.radius = head_r * 1.05
			hair.height = head_r * 1.3
			_mesh(head, hair, _mat(Color(0.55, 0.42, 0.25)), Vector3(0, head_r * 1.45, head_r * 0.15), "_Hair")

	var arm_len := body_h * 0.42
	var arm_r_ := head_r * 0.36
	for side in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "_ArmL" if side < 0 else "_ArmR"
		pivot.position = Vector3(side * (top_r + arm_r_ * 0.9), body_h * 0.93, 0)
		idle_node.add_child(pivot)
		var cap := CapsuleMesh.new()
		cap.radius = arm_r_
		cap.height = arm_len
		_mesh(pivot, cap, _mat(robe_color.darkened(0.08)), Vector3(0, -arm_len * 0.5, 0), "_Sleeve")
		var hand := SphereMesh.new()
		hand.radius = arm_r_ * 0.95
		hand.height = arm_r_ * 1.9
		var hmat := _mat(skin)
		var hmi := _mesh(pivot, hand, hmat, Vector3(0, -arm_len - arm_r_ * 0.3, 0), "_Hand")
		pivot.rotation_degrees.z = side * 6.0
		if side < 0:
			arm_l = pivot
		else:
			arm_r = pivot
			hand_mesh_r = hmi
			_hand_mat = hmat
			hand_slot = Node3D.new()
			hand_slot.name = "_HandSlot"
			hand_slot.position = Vector3(0, -arm_len - arm_r_ * 0.6, -0.04)
			pivot.add_child(hand_slot)


# ---------------------------------------------------------------- idle
func _process(delta: float) -> void:
	if not Engine.is_editor_hint() and kind == "euphrosyne" and _anim and _pose == "stand":
		if _walking:
			_play_character_pose("walk")
		elif _anim.current_animation == "village/walk":
			_play_character_pose("stand")
	if Engine.is_editor_hint() or idle_node == null or idle_node == get_node_or_null("Visual"):
		return
	_t += delta
	var p := Vector3.ZERO
	var r := Vector3.ZERO
	if _walking:
		p.y = abs(sin(_t * 9.0)) * 0.035
		r.z = sin(_t * 9.0) * 0.03
	else:
		match idle_style:
			"sway":
				r.z = sin(_t * 0.9) * 0.045
				r.x = 0.06
			"chew":
				p.y = sin(_t * 5.0) * 0.006
				r.x = -0.04 + sin(_t * 0.4) * 0.02
			"fidget":
				r.y = sin(_t * 1.7) * 0.06 + sin(_t * 3.1) * 0.02
				p.y = abs(sin(_t * 2.2)) * 0.01
			"watch":
				r.y = sin(_t * 0.35) * 0.08
			"hunch":
				r.x = 0.22 + sin(_t * 2.4) * 0.015
			"still":
				r.x = sin(_t * 0.8) * 0.005
			_:
				p.y = sin(_t * 1.3) * 0.006
	idle_node.position = p
	idle_node.rotation = r


# ------------------------------------------------------------- staging API
func _anim_play(n: String) -> bool:
	if _anim and _anim.has_animation(n):
		_anim.play(n)
		return true
	return false


var _turn: Tween


## Повернуться кратчайшим путём; новый поворот отменяет прошлый.
func face_toward(point: Vector3, dur := 0.35) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() < 0.01:
		return
	var target_yaw := atan2(-d.x, -d.z)
	if _turn:
		_turn.kill()
	if dur <= 0.0:
		rotation.y = target_yaw
		return
	var from := rotation.y
	_turn = create_tween()
	_turn.tween_method(func(k: float) -> void: rotation.y = lerp_angle(from, target_yaw, k), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)


## Повернуть голову к точке (или вернуть прямо при point == null).
func look_at_point(point: Variant, dur := 0.4) -> void:
	if head == null:
		return
	var target := Vector3.ZERO
	if point is Vector3:
		var local := global_transform.affine_inverse() * (point as Vector3)
		var hpos := head.position + Vector3(0, 0.1, 0)
		var d := local - hpos
		var yaw := clampf(atan2(-d.x, -d.z), deg_to_rad(-75), deg_to_rad(75))
		var flat := Vector2(d.x, d.z).length()
		var pitch := clampf(atan2(d.y, flat), deg_to_rad(-35), deg_to_rad(30))
		target = Vector3(pitch, yaw, 0)
	if dur <= 0.0:
		head.rotation = target
	else:
		create_tween().tween_property(head, "rotation", target, dur).set_trans(Tween.TRANS_SINE)


func set_speaking(on: bool) -> void:
	if not _anim or _pose != "stand":
		return
	if on:
		_talk_variant = not _talk_variant
		_play_character_pose("talk_a" if _talk_variant else "talk_b")
	elif _anim.current_animation in ["village/talk_a", "village/talk_b"]:
		_play_character_pose("stand")


func set_pose(pose: String, dur := 0.45) -> void:
	var previous := _pose
	_pose = pose
	if character_scene and _anim:
		if kind == "euphrosyne" and pose == "kneel_idle" and previous != pose:
			_anim.play("village/kneel_down", 0.18)
			_anim.queue("village/kneel_idle")
			return
		if kind == "euphrosyne" and previous == "kneel_idle" and pose == "stand":
			_anim.play_backwards("village/kneel_down", 0.18)
			_anim.queue("village/stand")
			return
		if display_id == "ivas" and previous in ["kneel", "cower"] and pose == "stand":
			_play_character_gesture("personal")
		else:
			_play_character_pose(pose)
		return
	if _anim_play(pose) or puppet == null or puppet == get_node_or_null("Visual"):
		return
	var s := height / 1.65
	var pos := Vector3.ZERO
	var rot := Vector3.ZERO
	match pose:
		"sit":
			pos = Vector3(0, -0.42 * s, 0)
			rot = Vector3(-0.08, 0, 0)
		"kneel":
			pos = Vector3(0, -0.45 * s, 0)
			rot = Vector3(0.12, 0, 0)
		"crouch":
			pos = Vector3(0, -0.38 * s, 0)
			rot = Vector3(0.25, 0, 0)
		"bend":
			pos = Vector3(0, -0.05, 0)
			rot = Vector3(0.38, 0, 0)
		"lean":
			rot = Vector3(0, 0, 0.12)
		"cower":
			pos = Vector3(0, -0.5 * s, 0)
			rot = Vector3(0.4, 0, 0)
		_:
			pass
	if dur <= 0.0:
		puppet.position = pos
		puppet.rotation = rot
		return
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(puppet, "position", pos, dur)
	tw.tween_property(puppet, "rotation", rot, dur)


## Положение руки: down | forward | up | chest | point | offer
func arm_pose(which: String, pose: String, dur := 0.35) -> void:
	var arm := arm_r if which == "r" else arm_l
	if arm == null:
		return
	var side := 1.0 if which == "r" else -1.0
	var rot := Vector3(0, 0, side * deg_to_rad(6))
	match pose:
		"forward", "offer":
			rot = Vector3(deg_to_rad(75), 0, side * deg_to_rad(4))
		"up":
			rot = Vector3(deg_to_rad(165), 0, side * deg_to_rad(8))
		"chest":
			rot = Vector3(deg_to_rad(65), 0, -side * deg_to_rad(38))
		"point":
			rot = Vector3(deg_to_rad(95), 0, side * deg_to_rad(10))
		"table":
			rot = Vector3(deg_to_rad(45), 0, -side * deg_to_rad(8))
		"hold":
			rot = Vector3(deg_to_rad(35), 0, -side * deg_to_rad(10))
	if dur <= 0.0:
		arm.rotation = rot
	else:
		create_tween().tween_property(arm, "rotation", rot, dur).set_trans(Tween.TRANS_SINE)


## Короткий жест. Возвращает длительность.
func _play_character_gesture(clip: String) -> float:
	var key := "village/" + clip
	var anim := _anim.get_animation(key)
	if anim.loop_mode != Animation.LOOP_NONE:
		var one_shot := key + "_once"
		if not _anim.has_animation(one_shot):
			var copy := anim.duplicate() as Animation
			copy.loop_mode = Animation.LOOP_NONE
			_anim.get_animation_library("village").add_animation(clip + "_once", copy)
		key = one_shot
	_anim.play(key, 0.15)
	_anim.queue(_character_pose_clip(_pose))
	return anim.length


func gesture(name_: String) -> float:
	if display_id == "ulita" and name_ == "write" and _pose == "sit" and _anim:
		return _play_character_gesture("write_seated")
	if character_scene and _anim and name_ in ["raise_hand", "beckon", "hand_chest"] and _pose not in ["sit", "kneel", "cower"]:
		_play_character_gesture("argue" if display_id == "zhdan" else "personal")
		return 1.3
	if _anim_play(name_):
		return _anim.current_animation_length if _anim else 0.8
	if head == null:
		return 0.5
	match name_:
		"nod":
			var tw := create_tween()
			var r0 := head.rotation
			tw.tween_property(head, "rotation:x", r0.x - 0.35, 0.2)
			tw.tween_property(head, "rotation:x", r0.x, 0.25)
			tw.tween_property(head, "rotation:x", r0.x - 0.25, 0.18)
			tw.tween_property(head, "rotation:x", r0.x, 0.22)
			return 0.85
		"shake":
			var tw := create_tween()
			var y0 := head.rotation.y
			for i in 3:
				tw.tween_property(head, "rotation:y", y0 + 0.3, 0.12)
				tw.tween_property(head, "rotation:y", y0 - 0.3, 0.12)
			tw.tween_property(head, "rotation:y", y0, 0.12)
			return 0.85
		"bow":
			var tw := create_tween()
			var r := puppet.rotation if puppet else Vector3.ZERO
			if puppet:
				tw.tween_property(puppet, "rotation:x", r.x + 0.35, 0.35)
				tw.tween_property(puppet, "rotation:x", r.x, 0.45)
			return 0.8
		"raise_hand":
			arm_pose("r", "up", 0.3)
			var tw := create_tween()
			tw.tween_interval(0.9)
			tw.tween_callback(arm_pose.bind("r", "down", 0.4))
			return 1.3
		"hand_chest":
			arm_pose("r", "chest", 0.35)
			var tw := create_tween()
			tw.tween_interval(1.0)
			tw.tween_callback(arm_pose.bind("r", "down", 0.4))
			return 1.4
		"flinch":
			var tw := create_tween()
			var p0 := position
			var back := global_transform.basis.z.normalized() * 0.12
			tw.tween_property(self, "position", p0 + Vector3(back.x, 0, back.z), 0.12)
			tw.tween_property(self, "position", p0, 0.5)
			arm_pose("l", "chest", 0.15)
			return 0.65
		"write":
			var tw := create_tween()
			arm_pose("r", "table", 0.25)
			for i in 4:
				tw.tween_property(arm_r, "rotation:z", deg_to_rad(-20), 0.18)
				tw.tween_property(arm_r, "rotation:z", deg_to_rad(4), 0.18)
			return 1.6
		"beckon":
			arm_pose("r", "forward", 0.25)
			var tw := create_tween()
			tw.tween_interval(0.3)
			tw.tween_property(arm_r, "rotation:x", deg_to_rad(120), 0.2)
			tw.tween_property(arm_r, "rotation:x", deg_to_rad(75), 0.2)
			tw.tween_property(arm_r, "rotation:x", deg_to_rad(120), 0.2)
			tw.tween_callback(arm_pose.bind("r", "down", 0.4))
			return 1.4
	return 0.3


func walk_to(target: Vector3, speed := 1.3) -> void:
	var destination := Vector3(target.x, global_position.y, target.z)
	var distance := global_position.distance_to(destination)
	if distance < 0.02:
		return
	face_toward(destination, 0.2)
	_walking = true
	if _anim and _anim.has_animation("village/walk"):
		_anim.play("village/walk", 0.18)
	await create_tween().tween_property(self, "global_position", destination, distance / speed).finished
	_walking = false
	set_pose(_pose, 0.0)


func walk_path(points: Array, speed := 1.3) -> void:
	for point: Vector3 in points:
		await walk_to(point, speed)


func hold_prop(prop: Node3D, local_offset := Vector3.ZERO, local_rot := Vector3.ZERO) -> void:
	if hand_slot == null or prop == null:
		return
	if prop.get_parent():
		prop.get_parent().remove_child(prop)
	hand_slot.add_child(prop)
	prop.position = local_offset
	prop.rotation = local_rot


func set_hand_color(c: Color) -> void:
	if _hand_mat:
		_hand_mat.albedo_color = c


func head_top() -> Vector3:
	return global_position + Vector3(0, height + 0.25, 0)
