extends ImmediateMesh
## Draws intersecting ribbons along local 3D paths.


var _drawing := false


func flush() -> void:
	if _drawing:
		surface_end()
		_drawing = false


func path(points: PackedVector3Array, width: float, opacity: float, heat: float,
		axial: Vector3, sides: Array[Vector3], taper: float = 0.0) -> void:
	if points.size() < 2 or width <= 0.0 or opacity <= 0.001:
		return

	if not _drawing:
		surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_drawing = true

	var last := points.size() - 1
	for side: Vector3 in sides:
		var previous_offset := Vector3.ZERO
		for index: int in points.size():
			var progress := float(index) / float(last)
			var before := points[maxi(index - 1, 0)]
			var after := points[mini(index + 1, last)]
			var tangent := before.direction_to(after)
			var offset := side - tangent * tangent.dot(side)
			if offset.length_squared() < 0.045:
				offset = side
			var thickness := width * lerpf(1.0, 1.0 - progress, taper)
			offset *= thickness / maxf(offset.length(), 0.001)

			if index > 0:
				var previous := points[index - 1]
				var current := points[index]
				var previous_u := float(index - 1) / float(last)
				var color := Color(heat, 0.0, 0.0, opacity)
				_vertex(previous - previous_offset, previous_u, 0.0, color)
				_vertex(previous + previous_offset, previous_u, 1.0, color)
				_vertex(current + offset, progress, 1.0, color)
				_vertex(previous - previous_offset, previous_u, 0.0, color)
				_vertex(current + offset, progress, 1.0, color)
				_vertex(current - offset, progress, 0.0, color)
			previous_offset = offset

	if last == 1:
		# Give a straight segment a faint end cap even when seen directly along its axis.
		var cap := axial.cross(sides[0]).normalized() * width * 0.35
		var wing := sides[0] * width * 0.35
		var tip := points[1]
		var color := Color(heat, 0.0, 0.0, opacity * (1.0 - taper) * 0.55)
		_vertex(tip - wing, 0.0, 0.0, color)
		_vertex(tip + cap, 0.0, 0.5, color)
		_vertex(tip + wing, 0.0, 1.0, color)
		_vertex(tip - wing, 0.0, 0.0, color)
		_vertex(tip + wing, 0.0, 1.0, color)
		_vertex(tip - cap, 0.0, 0.5, color)


func _vertex(point: Vector3, u: float, v: float, color: Color) -> void:
	surface_set_uv(Vector2(u, v))
	surface_set_color(color)
	surface_add_vertex(point)