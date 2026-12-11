extends RefCounted
## ASCII-барьеры вместо невидимых стен — такие же, как граница «НИТЬ» у
## Евфросинии (копия её шейдера: shaders/ascii_barrier.gdshader).
## dress(body) кладёт на боковые грани BoxShape3D тела полотна с глифами.
## Полотна — дети тела, поэтому включаются/выключаются вместе с ним.

const BarrierShader := preload("res://chapters/vera/shaders/ascii_barrier.gdshader")
const GLYPH_ATLAS := preload("res://chapters/intro/belarusian_glyphs.png")
const TILE_M := 7.0        ## размер плитки глифов в метрах (как у Евфросинии: 60 м → 8.57)
const MAX_H := 14.0        ## высота полотна
const TINT := Vector3(0.55, 0.95, 1.0)


## Одеть все тела-барьеры. Возвращает число созданных полотен.
static func dress_all(bodies: Array) -> int:
	var n := 0
	for b in bodies:
		if b is StaticBody3D:
			n += dress(b)
	return n


static func dress(body: StaticBody3D) -> int:
	var n := 0
	for c in body.get_children():
		if not (c is CollisionShape3D) or not ((c as CollisionShape3D).shape is BoxShape3D):
			continue
		var cs := c as CollisionShape3D
		var size := (cs.shape as BoxShape3D).size
		var h := minf(size.y, MAX_H)
		var holder := Node3D.new()
		holder.name = "AsciiBarrier_" + cs.name
		holder.transform = cs.transform
		body.add_child(holder)
		# Низ полотна — у низа коробки.
		var y := -size.y * 0.5 + h * 0.5
		# Грани ±X (ширина по Z) и ±Z (ширина по X). Очень тонкие грани пропускаем.
		if size.z > 0.6:
			n += _face(holder, Vector3(size.x * 0.5, y, 0), PI * 0.5, size.z, h)
			n += _face(holder, Vector3(-size.x * 0.5, y, 0), -PI * 0.5, size.z, h)
		if size.x > 0.6:
			n += _face(holder, Vector3(0, y, size.z * 0.5), 0.0, size.x, h)
			n += _face(holder, Vector3(0, y, -size.z * 0.5), PI, size.x, h)
	return n


static func _face(parent: Node3D, pos: Vector3, yaw: float, w: float, h: float) -> int:
	var mi := MeshInstance3D.new()
	mi.name = "Face%d" % parent.get_child_count()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	mi.mesh = q
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = BarrierShader
	m.set_shader_parameter("glyph_atlas", GLYPH_ATLAS)
	m.set_shader_parameter("tint", TINT)
	m.set_shader_parameter("alpha_mul", 0.62)
	m.set_shader_parameter("tiling", Vector2(w / TILE_M, h / TILE_M))
	m.set_shader_parameter("scroll_speed", 0.02)
	mi.material_override = m
	parent.add_child(mi)
	return 1
