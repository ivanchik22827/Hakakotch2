extends Node3D
## Временная фигура человека из примитивов (узел «Visual»).
## Ноль — у ступней, перёд — к -Z (как у CharacterBody3D по умолчанию).
## Позы задаются поворотом «плеч»: pose("stand" | "aim" | "crouch" |
## "salute" | "hands_up" | "dead" | "lamp" | "sit" | "throw").
## Замена на модель: удалить этот узел и положить сцену модели с именем
## Visual; скрипты персонажей проверяют has_method("pose").
## Ходьба/бег: set_move(kind, speed) — процедурные шаги и мах руками
## (у готовой модели вместо этого играют её анимации, см. locomotion.gd).

@export var coat := Color(0.25, 0.27, 0.24)
@export var trousers := Color(0.18, 0.18, 0.19)
@export var skin := Color(0.78, 0.62, 0.52)
@export var hat := "none"          ## none | helmet | cap | peaked | scarf | kepi
@export var hat_color := Color(0.25, 0.3, 0.24)
@export var prop := "none"         ## none | rifle | pistol | lamp | papers

## Готовая модель ручного фонаря (Artemiy/Projector). Пусто — коробка-заглушка.
## Модель подгоняется кодом: высота LAMP_HEIGHT м, стекло — в −Z (поворот
## LAMP_YAW), ручка (верх модели) — в кисти, корпус висит вниз.
const LAMP_MODEL := "res://Artemiy/Projector/model/projector2.glb"
const LAMP_YAW := 180.0
const LAMP_HEIGHT := 0.26
@export var height := 1.75

var arm_l: Node3D
var arm_r: Node3D
var body: Node3D
var hand_r: Node3D
var head: Node3D
var _pose := "stand"
# Процедурная походка.
var _leg_l: Node3D
var _leg_r: Node3D
var _leg_base := {}
var _move_kind := "idle"
var _move_speed := 0.0
var _phase := 0.0
var _amp := 0.0
var _run_amt := 0.0
var _arm_base_l := Vector3.ZERO
var _arm_base_r := Vector3.ZERO
var _body_base_pos := Vector3.ZERO
var _body_base_rot := Vector3.ZERO


func _ready() -> void:
	if get_child_count() == 0:
		_build()
	else:
		arm_l = get_node_or_null("Body/ArmL")
		arm_r = get_node_or_null("Body/ArmR")
		body = get_node_or_null("Body")
		head = get_node_or_null("Body/Head")
		hand_r = get_node_or_null("Body/ArmR/Hand")
	if body:
		for n in ["LegL", "LegR"]:
			var leg := body.get_node_or_null(n) as Node3D
			if leg == null:
				continue
			var hh := 0.42
			if leg is MeshInstance3D and (leg as MeshInstance3D).mesh is BoxMesh:
				hh = ((leg as MeshInstance3D).mesh as BoxMesh).size.y * 0.5
			_leg_base[n] = [leg.position, leg.position + Vector3(0, hh, 0)]
		_leg_l = body.get_node_or_null("LegL")
		_leg_r = body.get_node_or_null("LegR")
	pose(_pose)
	set_process(false)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _box(parent: Node3D, n: String, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat(c)
	parent.add_child(mi)
	return mi


func _build() -> void:
	var k := height / 1.75
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	_box(body, "LegL", Vector3(0.17, 0.85, 0.2) * k, Vector3(-0.11, 0.43, 0) * k, trousers)
	_box(body, "LegR", Vector3(0.17, 0.85, 0.2) * k, Vector3(0.11, 0.43, 0) * k, trousers)
	_box(body, "Torso", Vector3(0.46, 0.66, 0.27) * k, Vector3(0, 1.17, 0) * k, coat)
	# Полы шинели/пальто.
	_box(body, "Skirt", Vector3(0.48, 0.35, 0.3) * k, Vector3(0, 0.8, 0) * k, coat.darkened(0.1))
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.6, 0) * k
	body.add_child(head)
	var hm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13 * k
	sm.height = 0.28 * k
	hm.mesh = sm
	hm.material_override = _mat(skin)
	head.add_child(hm)
	match hat:
		"helmet":
			var h := MeshInstance3D.new()
			var hs := SphereMesh.new()
			hs.radius = 0.17 * k
			hs.height = 0.2 * k
			hs.is_hemisphere = true
			h.mesh = hs
			h.position = Vector3(0, 0.02, 0) * k
			h.material_override = _mat(hat_color)
			head.add_child(h)
			_box(head, "Rim", Vector3(0.36, 0.03, 0.38) * k, Vector3(0, 0.01, 0.02) * k, hat_color)
		"cap", "kepi":
			_box(head, "Cap", Vector3(0.27, 0.1, 0.29) * k, Vector3(0, 0.12, 0) * k, hat_color)
			_box(head, "Visor", Vector3(0.22, 0.02, 0.1) * k, Vector3(0, 0.08, -0.17) * k, hat_color.darkened(0.4))
		"peaked":
			_box(head, "Crown", Vector3(0.34, 0.08, 0.36) * k, Vector3(0, 0.2, 0.0) * k, hat_color)
			_box(head, "Band", Vector3(0.27, 0.08, 0.29) * k, Vector3(0, 0.12, 0) * k, hat_color.darkened(0.5))
			_box(head, "Visor", Vector3(0.24, 0.02, 0.12) * k, Vector3(0, 0.09, -0.18) * k, Color(0.05, 0.05, 0.05))
		"scarf":
			_box(head, "Scarf", Vector3(0.3, 0.2, 0.3) * k, Vector3(0, 0.07, 0.02) * k, hat_color)
	arm_l = _arm("ArmL", -0.3 * k, k)
	arm_r = _arm("ArmR", 0.3 * k, k)
	hand_r = Node3D.new()
	hand_r.name = "Hand"
	hand_r.position = Vector3(0, -0.62, 0) * k
	arm_r.add_child(hand_r)
	match prop:
		"rifle":
			_box(hand_r, "Rifle", Vector3(0.06, 0.08, 1.05) * k, Vector3(0, 0, -0.3) * k, Color(0.2, 0.14, 0.09))
		"pistol":
			_box(hand_r, "Pistol", Vector3(0.04, 0.1, 0.18) * k, Vector3(0, 0, -0.05) * k, Color(0.08, 0.08, 0.08))
		"lamp":
			# Коробчатый фонарь (модель «Фонарь_ручной»). Тени не отбрасывает,
			# чтобы не перекрывать собственный луч.
			if LAMP_MODEL != "" and ResourceLoader.exists(LAMP_MODEL):
				var lm: Node3D = (load(LAMP_MODEL) as PackedScene).instantiate()
				var ab := AABB()
				var have := false
				for mi in lm.find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.mesh != null:
						ab = m.mesh.get_aabb() if not have else ab.merge(m.mesh.get_aabb())
						have = true
				# Обёртка гасит наклон руки в позе «lamp» (70°): фонарь висит вертикально.
				var holder := Node3D.new()
				holder.name = "Lamp"
				holder.rotation.x = -deg_to_rad(70.0)
				var sc := LAMP_HEIGHT * k / maxf(ab.size.y, 0.001)
				var rb := Basis(Vector3.UP, deg_to_rad(LAMP_YAW))
				var top := ab.position + Vector3(ab.size.x * 0.5, ab.size.y, ab.size.z * 0.5)
				lm.transform = Transform3D(rb.scaled(Vector3.ONE * sc), -(rb * top) * sc)
				holder.add_child(lm)
				hand_r.add_child(holder)
				for g in lm.find_children("*", "GeometryInstance3D", true, false):
					(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				return
			var lb := _box(hand_r, "Lamp", Vector3(0.1, 0.16, 0.06) * k, Vector3(0, -0.02, -0.06) * k, Color(0.27, 0.29, 0.24))
			lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var gl := _box(hand_r, "LampGlass", Vector3(0.07, 0.07, 0.01) * k, Vector3(0, 0.0, -0.095) * k, Color(1.0, 0.9, 0.7))
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var gm := gl.material_override as StandardMaterial3D
			gm.emission_enabled = true
			gm.emission = Color(1.0, 0.85, 0.55)
			gm.emission_energy_multiplier = 3.0
		"papers":
			_box(hand_r, "Papers", Vector3(0.2, 0.02, 0.26) * k, Vector3(0, 0, -0.06) * k, Color(0.85, 0.82, 0.7))


func _arm(n: String, x: float, k: float) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = Vector3(x, 1.45 * k, 0)
	body.add_child(p)
	var c := coat.darkened(0.05)
	_box(p, "Sleeve", Vector3(0.13, 0.58, 0.14) * k, Vector3(0, -0.29, 0) * k, c)
	_box(p, "Hand", Vector3(0.09, 0.1, 0.09) * k, Vector3(0, -0.62, 0) * k, skin)
	return p


func get_pose() -> String:
	return _pose


func pose(p: String) -> void:
	_pose = p
	if body == null:
		return
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	arm_l.rotation = Vector3.ZERO
	arm_r.rotation = Vector3.ZERO
	match p:
		"aim":
			arm_r.rotation = Vector3(deg_to_rad(88), 0, 0)
			arm_l.rotation = Vector3(deg_to_rad(80), deg_to_rad(-25), 0)
		"lamp":
			arm_r.rotation = Vector3(deg_to_rad(70), 0, 0)
		"crouch":
			body.position = Vector3(0, -0.55, 0)
			body.rotation = Vector3(deg_to_rad(-12), 0, 0)
			arm_r.rotation = Vector3(deg_to_rad(40), 0, 0)
			arm_l.rotation = Vector3(deg_to_rad(40), 0, 0)
		"salute":
			arm_r.rotation = Vector3(deg_to_rad(150), 0, deg_to_rad(-30))
		"hands_up":
			arm_r.rotation = Vector3(0, 0, deg_to_rad(165))
			arm_l.rotation = Vector3(0, 0, deg_to_rad(-165))
		"sit":
			body.position = Vector3(0, -0.4, 0)
		"dead":
			body.rotation = Vector3(deg_to_rad(-88), 0, 0)
			body.position = Vector3(0, 0.15, 0)
		"throw":
			arm_r.rotation = Vector3(deg_to_rad(-150), 0, deg_to_rad(-10))
			arm_l.rotation = Vector3(deg_to_rad(60), 0, 0)
		"point":
			arm_r.rotation = Vector3(deg_to_rad(80), 0, 0)
		"hold_papers":
			arm_r.rotation = Vector3(deg_to_rad(55), 0, 0)
			arm_l.rotation = Vector3(deg_to_rad(50), 0, 0)
		"crouch_throw":
			body.position = Vector3(0, -0.5, 0)
			body.rotation = Vector3(deg_to_rad(-6), 0, 0)
			arm_r.rotation = Vector3(deg_to_rad(-150), 0, deg_to_rad(-10))
			arm_l.rotation = Vector3(deg_to_rad(60), 0, 0)
	_arm_base_l = arm_l.rotation
	_arm_base_r = arm_r.rotation
	_body_base_pos = body.position
	_body_base_rot = body.rotation
	if p == "dead":
		_move_kind = "idle"
		_move_speed = 0.0
		_amp = 0.0
		_apply_gait()


## Походка: kind = idle | walk | run | crouch_idle | crouch_walk, speed — м/с.
func set_move(kind: String, speed := 0.0) -> void:
	if _pose == "dead":
		return
	_move_kind = kind
	_move_speed = speed
	if not is_processing() and (speed > 0.1 or _amp > 0.001):
		set_process(true)


func _process(delta: float) -> void:
	var moving := _move_speed > 0.1 and _move_kind in ["walk", "run", "crouch_walk"]
	var run := _move_kind == "run" and moving
	var target := 0.0
	if moving:
		target = 0.85 if run else (0.32 if _move_kind == "crouch_walk" else 0.5)
	_amp = lerpf(_amp, target, 1.0 - exp(-delta * 10.0))
	_run_amt = lerpf(_run_amt, 1.0 if run else 0.0, 1.0 - exp(-delta * 8.0))
	var stride := 1.9 if run else (0.75 if _move_kind == "crouch_walk" else 1.15)
	if moving:
		_phase = fmod(_phase + delta * PI * _move_speed / stride, TAU)
	_apply_gait()
	if not moving and _amp < 0.002:
		_amp = 0.0
		_apply_gait()
		set_process(false)


func _apply_gait() -> void:
	if body == null:
		return
	var sw := sin(_phase) * _amp
	for n in _leg_base:
		var leg := _leg_l if n == "LegL" else _leg_r
		var a := sw if n == "LegL" else -sw
		var base: Vector3 = _leg_base[n][0]
		var hip: Vector3 = _leg_base[n][1]
		leg.rotation = Vector3(a, 0, 0)
		leg.position = hip + (base - hip).rotated(Vector3.RIGHT, a)
	if _pose == "dead":
		return
	# Руки машут только в свободных позах; с оружием наготове — едва.
	var free := _pose in ["stand", "crouch"]
	var k := 0.9 if free else 0.12
	arm_l.rotation = _arm_base_l + Vector3(-sw * k, 0, 0)
	arm_r.rotation = _arm_base_r + Vector3(sw * k * (0.5 if prop == "rifle" else 1.0), 0, 0)
	body.position = _body_base_pos + Vector3(0, absf(cos(_phase)) * 0.05 * _amp, 0)
	body.rotation = _body_base_rot + Vector3(-0.2 * _run_amt, 0, 0)
