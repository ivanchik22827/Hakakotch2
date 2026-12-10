extends Camera3D
## Камера от третьего лица. Всегда висит за Евфросинией на «пружине»:
## луч от плеч к камере (слой 1 — стены, дома) не даёт уйти за стену.
## Мышь (когда захвачена) крутит камеру; без мыши камера мягко заходит
## за спину при ходьбе. В разговоре камера поворачивается так, чтобы
## из-за плеча Евфросинии был виден собеседник (focus_on).

@export var distance := 3.8
@export var min_distance := 0.7
@export var pivot_height := 1.5
@export var mouse_sensitivity := 0.0028
@export var follow_rate := 1.4          ## как быстро камера заходит за спину
@export var auto_follow_delay := 1.6    ## сколько секунд без мыши до автодоводки

var follow: Node3D
var input_enabled := true
var yaw := 0.0
var pitch := deg_to_rad(-16.0)

var _focus: Variant = null
var _focus_side := 0.0
var _focus_rate := 2.2
var _cur_dist := 3.8
var _shoulder := 0.0
var _no_mouse_t := 10.0
var _shake := 0.0


func _ready() -> void:
	_cur_dist = distance


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		yaw -= m.relative.x * mouse_sensitivity
		pitch = clampf(pitch - m.relative.y * mouse_sensitivity, deg_to_rad(-55), deg_to_rad(12))
		_no_mouse_t = 0.0


## Камера смотрит из-за плеча Евфросинии в сторону точки.
## side: смещение «плеча» (м), положительное — вправо.
func focus_on(point: Vector3, side := 0.45, rate := 2.2) -> void:
	_focus = point
	_focus_side = side
	_focus_rate = rate


func clear_focus() -> void:
	_focus = null


func has_focus() -> bool:
	return _focus != null


## Камера сразу занимает место за спиной (после телепорта, на старте).
func snap(behind := true) -> void:
	if follow == null:
		return
	if behind:
		yaw = follow.global_rotation.y
	_cur_dist = distance
	_apply(1.0, 1.0)


func shake(amount := 0.5) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if follow == null or not is_instance_valid(follow):
		return
	_no_mouse_t += delta
	var k := 1.0 - exp(-delta * 6.0)
	if _focus != null:
		var d: Vector3 = (_focus as Vector3) - follow.global_position
		d.y = 0.0
		if d.length() > 0.2:
			var want := atan2(-d.x, -d.z)
			yaw = lerp_angle(yaw, want, 1.0 - exp(-delta * _focus_rate))
			pitch = lerpf(pitch, deg_to_rad(-11.0), 1.0 - exp(-delta * _focus_rate))
		_shoulder = lerpf(_shoulder, _focus_side, k)
	else:
		_shoulder = lerpf(_shoulder, 0.0, k)
		# Автодоводка за спину, только когда Евфросиния идёт не «на камеру».
		var moving: bool = follow.has_method("is_moving") and follow.is_moving()
		if moving and _no_mouse_t > auto_follow_delay:
			var diff := wrapf(follow.global_rotation.y - yaw, -PI, PI)
			if absf(diff) < deg_to_rad(110):
				yaw += diff * (1.0 - exp(-delta * follow_rate))
	_apply(delta, 0.0)


func _apply(delta: float, force: float) -> void:
	var pivot := follow.global_position + Vector3(0, pivot_height, 0)
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var side := b.x * _shoulder
	var want := pivot + side + b.z * distance
	# Пружина: не пускать камеру сквозь стены (слой 1).
	var target_d := distance
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space:
		var q := PhysicsRayQueryParameters3D.create(pivot, want, 1)
		if follow is CollisionObject3D:
			q.exclude = [(follow as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			target_d = maxf(min_distance, pivot.distance_to(hit["position"]) - 0.3)
	if force > 0.0 or target_d < _cur_dist:
		_cur_dist = target_d
	else:
		_cur_dist = lerpf(_cur_dist, target_d, 1.0 - exp(-delta * 3.0))
	var pos := pivot + side * (_cur_dist / distance) + b.z * _cur_dist
	global_transform = Transform3D(b, pos)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		h_offset = randf_range(-1, 1) * _shake * 0.05
		v_offset = randf_range(-1, 1) * _shake * 0.05
	else:
		h_offset = 0.0
		v_offset = 0.0
