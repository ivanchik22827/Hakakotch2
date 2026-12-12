extends RefCounted
## Точные коллизии по мешам моделей: вместо коробки по габаритам (пули
## вязли в воздухе у крыш, балконов, ствола танка) — треугольники самой модели.
##
## apply(world): у всех тел с метой «model» коробка «Col» заменяется на
## ConcavePolygonShape3D. Завалы и заграждения, которые держит сплошная
## коробка, оставляют её только для игрока (слой PBLOCK), а пули и взгляды
## ловят по мешам куч.

const Detect := preload("res://chapters/vera/scripts/detect.gd")


static func apply(world: Node3D) -> void:
	var cache := {}
	# Сплошные коробки завалов/заграждений: у них «Visual» из моделей без тел.
	var blockers: Array = []
	for b in world.find_children("*", "StaticBody3D", true, false):
		if b.has_meta("model"):
			continue
		var vis := b.get_node_or_null("Visual")
		if vis == null or vis is MeshInstance3D:
			continue
		var parts: Array = []
		for c in vis.get_children():
			if c.has_meta("model") and not c is CollisionObject3D:
				parts.append(c)
		if parts.is_empty():
			continue
		(b as StaticBody3D).collision_layer = Detect.L_PBLOCK
		blockers.append_array(parts)
	for part in blockers:
		var sb := StaticBody3D.new()
		sb.name = "Hit"
		sb.collision_layer = Detect.L_WORLD
		sb.collision_mask = 0
		(part as Node3D).add_child(sb)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		cs.shape = _shape(part, sb, cache)
		sb.add_child(cs)
	for b in world.find_children("*", "CollisionObject3D", true, false):
		if not b.has_meta("model"):
			continue
		var col := b.get_node_or_null("Col") as CollisionShape3D
		if col == null or not col.shape is BoxShape3D:
			continue
		var shape := _shape(b, b, cache)
		if shape == null:
			continue
		# Габариты коробки нужны выбору укрытия для пары (vera.gd).
		b.set_meta("col_size", (col.shape as BoxShape3D).size)
		col.shape = shape
		col.transform = Transform3D.IDENTITY


## Фонарные столбы: у моделей тел нет, поэтому в каждый ставится тонкий
## цилиндр — по самому столбу, без кронштейна. Возвращает, сколько поставлено.
static func add_lamp_posts(world: Node3D) -> int:
	var n := 0
	for lamp in world.find_children("*", "Node3D", true, false):
		if String(lamp.get_meta("model", "")) != "Фонарь_столб" or lamp is CollisionObject3D \
				or lamp.has_node("PostBody"):
			continue
		var inv := (lamp as Node3D).global_transform.affine_inverse()
		var pts := PackedVector3Array()
		for m in lamp.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh is ArrayMesh:
				pts.append_array((inv * (m as MeshInstance3D).global_transform) * (m as MeshInstance3D).mesh.get_faces())
		if pts.is_empty():
			continue
		var box := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			box = box.expand(p)
		# Где стоит столб: середина точек на высоте от колена до груди.
		var mid := Vector3.ZERO
		var cnt := 0
		for p in pts:
			var h := (p.y - box.position.y) / maxf(box.size.y, 0.01)
			if h > 0.05 and h < 0.5:
				mid += p
				cnt += 1
		mid = mid / cnt if cnt > 0 else box.get_center()
		var body := StaticBody3D.new()
		body.name = "PostBody"
		body.collision_layer = Detect.L_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.16
		cyl.height = box.size.y
		cs.shape = cyl
		body.add_child(cs)
		body.position = Vector3(mid.x, box.get_center().y, mid.z)
		lamp.add_child(body)
		n += 1
	return n


## Треугольники всех мешей под src в координатах space. Одинаковые по размеру
## модели делят одну форму.
static func _shape(src: Node3D, space: Node3D, cache: Dictionary) -> ConcavePolygonShape3D:
	var inv := space.global_transform.affine_inverse()
	var items: Array = []
	var key := ""
	for m in src.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var t := inv * mi.global_transform
		items.append([mi.mesh, t])
		key += "%d:%s;" % [mi.mesh.get_instance_id(), str(t)]
	if items.is_empty():
		return null
	if cache.has(key):
		return cache[key]
	var faces := PackedVector3Array()
	for it in items:
		faces.append_array((it[1] as Transform3D) * (it[0] as Mesh).get_faces())
	var s := ConcavePolygonShape3D.new()
	# Зеркальные модели (scale.x < 0) выворачивают треугольники наизнанку.
	s.backface_collision = true
	s.set_faces(faces)
	cache[key] = s
	return s
