extends SubViewport
## Три волны с четырьмя лепестками. Шаг 30° даёт розетку из 12 лепестков.

const OUTER := 1.31
const INNER := 0.47
var rings: Array[MeshInstance3D] = []


func _ready() -> void:
	var shape := _ribbon()
	for i in 3:
		var ring := MeshInstance3D.new()
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		ink.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.vertex_color_use_as_albedo = true
		ring.mesh = shape
		ring.material_override = ink
		add_child(ring)
		rings.append(ring)


func _point(step: int, offset: float) -> Vector3:
	var t := step * TAU / 720
	var radius := lerpf(INNER, OUTER, 0.5 + 0.5 * cos(4 * t)) + offset
	return Vector3(sin(t), cos(t), 0) * radius


func _ribbon() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Центральная нить, тонкая внутренняя линия и мягкий ореол.
	for band in [Vector3(0, 0.019, 0.96), Vector3(-0.058, 0.009, 0.7), Vector3(0, 0.050, 0.14)]:
		mesh.set_color(Color(1, 1, 1, band.z))
		for d in 720:
			var a := _point(d, band.x - band.y)
			var b := _point(d, band.x + band.y)
			var c := _point(d + 1, band.x + band.y)
			var e := _point(d + 1, band.x - band.y)
			for vertex in [a, b, c, a, c, e]:
				mesh.add_vertex(vertex)
	return mesh.commit()


func update_ring(i: int, error: Vector3, color: Color) -> void:
	rings[i].rotation_degrees = Vector3(error.y, 0, -error.x - i * 30)
	rings[i].position.z = error.z
	rings[i].material_override.albedo_color = color


func radius() -> float:
	return size.y * OUTER / (8.0 * tan(deg_to_rad($Camera3D.fov * 0.5)))
