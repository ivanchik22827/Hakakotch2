extends Node3D
## Временная фигура человека из примитивов (узел «Visual»).
## Ноль — у ступней, перёд — к -Z (как у CharacterBody3D по умолчанию).
## Позы задаются поворотом «плеч»: pose("stand" | "aim" | "crouch" |
## "salute" | "hands_up" | "dead" | "lamp" | "sit" | "throw").
## Замена на модель: удалить этот узел и положить сцену модели с именем
## Visual; скрипты персонажей проверяют has_method("pose").

@export var coat := Color(0.25, 0.27, 0.24)
@export var trousers := Color(0.18, 0.18, 0.19)
@export var skin := Color(0.78, 0.62, 0.52)
@export var hat := "none"          ## none | helmet | cap | peaked | scarf | kepi
@export var hat_color := Color(0.25, 0.3, 0.24)
@export var prop := "none"         ## none | rifle | pistol | lamp | papers

## Готовая модель ручного фонаря (фото 7). Пусто — коробка-заглушка.
## Модель: метры, стекло смотрит в −Z, пивот — ручка (там, где кисть).
const LAMP_MODEL := ""
@export var height := 1.75

var arm_l: Node3D
var arm_r: Node3D
var body: Node3D
var hand_r: Node3D
var head: Node3D
var _pose := "stand"


func _ready() -> void:
	if get_child_count() == 0:
		_build()
	else:
		arm_l = get_node_or_null("Body/ArmL")
		arm_r = get_node_or_null("Body/ArmR")
		body = get_node_or_null("Body")
		head = get_node_or_null("Body/Head")
		hand_r = get_node_or_null("Body/ArmR/Hand")
	pose(_pose)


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
				lm.name = "Lamp"
				hand_r.add_child(lm)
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
