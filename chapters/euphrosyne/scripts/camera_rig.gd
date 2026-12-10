extends Camera3D
## Камера главы: поставленные ракурсы (узлы Camera3D в Shots) и короткие
## плавные перелёты между ними. Ракурс может слегка «вести» Евфросинию
## (метаданные track у узла ракурса, 0..1).

@export var shots_path: NodePath
var follow: Node3D
var shots: Dictionary = {}
var _shot: Camera3D
var _blend_rate := 3.0
var _shake := 0.0


func _ready() -> void:
	var root := get_node_or_null(shots_path)
	if root:
		for c in root.get_children():
			if c is Camera3D:
				shots[String(c.name)] = c
				(c as Camera3D).current = false


func has_shot(n: String) -> bool:
	return shots.has(n)


func current_shot() -> String:
	return String(_shot.name) if _shot else ""


## cut=true — монтажная склейка, иначе плавный перелёт (rate — скорость).
func use_shot(n: String, cut := false, rate := 3.0) -> void:
	if not shots.has(n):
		push_warning("Нет ракурса " + n)
		return
	var s: Camera3D = shots[n]
	if s == _shot and not cut:
		return
	_shot = s
	_blend_rate = rate
	if cut:
		global_transform = _target_xform()
		fov = s.fov


func _target_xform() -> Transform3D:
	var xf := _shot.global_transform
	var track := float(_shot.get_meta("track", 0.0))
	if follow and track > 0.0 and is_instance_valid(follow):
		var fwd := -xf.basis.z
		var to_p := (follow.global_position + Vector3(0, 1.0, 0)) - xf.origin
		var dir := fwd.slerp(to_p.normalized(), track).normalized()
		xf = xf.looking_at(xf.origin + dir, Vector3.UP)
	return xf


func _process(delta: float) -> void:
	if _shot == null:
		return
	var t := clampf(_blend_rate * delta, 0.0, 1.0)
	var target := _target_xform()
	var cur := global_transform
	var q := Quaternion(cur.basis.orthonormalized()).slerp(Quaternion(target.basis.orthonormalized()), t)
	var o := cur.origin.lerp(target.origin, t)
	global_transform = Transform3D(Basis(q), o)
	fov = lerpf(fov, _shot.fov, t)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		h_offset = randf_range(-1, 1) * _shake * 0.04
		v_offset = randf_range(-1, 1) * _shake * 0.04
	else:
		h_offset = 0.0
		v_offset = 0.0


func shake(amount := 0.5) -> void:
	_shake = maxf(_shake, amount)
