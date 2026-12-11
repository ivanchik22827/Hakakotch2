extends RefCounted
## Общие правила обнаружения для фонарей патрульных и прожектора.
## Игрок обнаруживается только если он внутри конуса И луч от фонаря
## до него не перекрыт стенами/укрытиями (слой 1).

const L_WORLD := 1
const L_PLAYER := 2
const L_ENEMY := 4
const L_ALLY := 8
const L_PBLOCK := 32


## Точки тела игрока для проверки видимости: в приседе — ниже.
static func body_heights(player: Node3D) -> Array:
	if player and player.get("crouching"):
		return [0.65, 0.95]
	return [1.2, 1.6]


## Множитель скорости заполнения подозрения: присед — медленнее, бег — быстрее.
static func stealth_mult(player: Node3D) -> float:
	if player == null:
		return 1.0
	if player.get("crouching"):
		return 0.55
	if player.get("sprinting"):
		return 1.25
	return 1.0


## Видит ли источник света точку игрока. Проверяются грудь и голова.
static func sees(world: World3D, origin: Vector3, forward: Vector3, half_angle_deg: float,
		max_range: float, player: Node3D) -> bool:
	if player == null or world == null:
		return false
	var cos_lim := cos(deg_to_rad(half_angle_deg))
	var space := world.direct_space_state
	for h in body_heights(player):
		var p: Vector3 = player.global_position + Vector3(0, h, 0)
		var d := p - origin
		var dist := d.length()
		if dist > max_range or dist < 0.01:
			continue
		if d.normalized().dot(forward.normalized()) < cos_lim:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, p, L_WORLD)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
	return false


## Скорость заполнения шкалы подозрения: ближе — быстрее.
static func fill_rate(dist: float, max_range: float) -> float:
	return lerpf(2.6, 0.9, clampf(dist / max_range, 0.0, 1.0))
