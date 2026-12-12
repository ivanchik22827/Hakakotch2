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
	s.set_faces(faces)
	cache[key] = s
	return s
