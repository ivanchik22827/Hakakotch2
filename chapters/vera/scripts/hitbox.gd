extends RefCounted
## Хитбоксы врагов, не зависящие от модели.
## У тела две формы: «Col» — капсула туловища (она же для движения) и
## «HeadCol» — сфера головы. Попадание в голову определяется по форме,
## в которую попал луч (hit["shape"]), а не по высоте точки.
##
## Как поменять модель врага: в vera.tscn у уровня задайте soldier_visual /
## patrol_visual (PackedScene) — или положите в тело узел «Visual» со своей
## моделью. Голову хитбокс найдёт сам, по порядку:
##   1. узел «HeadHitbox» (Marker3D) в модели — центр головы, точнее всего;
##   2. узел «Head»;
##   3. кость Skeleton3D, в имени которой есть «head»;
##   4. иначе — фиксированная высота (head_y).
## Радиус сферы — метаданные «head_radius» у модели (по умолчанию HEAD_R).

const HEAD_R := 0.19
const BODY_STAND := 1.42    ## высота капсулы туловища стоя (голова — выше)
const BODY_CROUCH := 0.9


static func add_head(body: CollisionObject3D, head_y: float) -> CollisionShape3D:
	var hc := CollisionShape3D.new()
	hc.name = "HeadCol"
	var sp := SphereShape3D.new()
	sp.radius = HEAD_R
	hc.shape = sp
	hc.position = Vector3(0, head_y, 0)
	body.add_child(hc)
	return hc


## Найти точку головы в модели (см. порядок выше). null — не нашли.
static func find_head(visual: Node) -> Variant:
	if visual == null:
		return null
	var n := visual.find_child("HeadHitbox", true, false)
	if n == null:
		n = visual.find_child("Head", true, false)
	if n is Node3D:
		return n
	for s in visual.find_children("*", "Skeleton3D", true, false):
		var sk := s as Skeleton3D
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).to_lower().contains("head"):
				return [sk, i]
	return null


## Подвинуть сферу головы за моделью (вызывать каждый физический кадр).
static func follow(hc: CollisionShape3D, head: Variant, fallback_y: float) -> void:
	if hc == null:
		return
	var body := hc.get_parent() as Node3D
	if head is Node3D and is_instance_valid(head):
		hc.global_position = (head as Node3D).global_position
	elif head is Array:
		var sk: Skeleton3D = head[0]
		if is_instance_valid(sk):
			hc.global_position = sk.global_transform * sk.get_bone_global_pose(head[1]).origin
	else:
		hc.global_position = body.global_position + body.global_basis.y * fallback_y


static func radius_for(visual: Node) -> float:
	if visual and visual.has_meta("head_radius"):
		return float(visual.get_meta("head_radius"))
	return HEAD_R


## Попал ли луч в голову: hit — результат intersect_ray.
static func is_head_hit(body: CollisionObject3D, hit: Dictionary) -> bool:
	if not hit.has("shape"):
		return false
	var owner_id := body.shape_find_owner(int(hit["shape"]))
	if owner_id < 0:
		return false
	var o := body.shape_owner_get_owner(owner_id)
	return o is Node and (o as Node).name == "HeadCol"
