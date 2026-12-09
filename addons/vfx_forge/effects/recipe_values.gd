extends RefCounted


static func params(recipe: Dictionary) -> Dictionary:
	var values: Variant = recipe.get("params")
	return values if values is Dictionary else {}


static func number(values: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var value: Variant = values.get(key, fallback)
	if (value is int or value is float) and is_finite(float(value)):
		return clampf(float(value), low, high)
	return fallback


static func rgba(values: Dictionary, key: String, fallback: Color) -> Color:
	var value: Variant = values.get(key)
	if value is Color:
		return value.clamp()
	if _is_numeric_array(value, 4):
		return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3])).clamp()
	return fallback


static func vector(values: Dictionary, key: String, fallback: Vector3) -> Vector3:
	var value: Variant = values.get(key)
	if value is Vector3 and value.is_finite():
		return value.clamp(Vector3.ONE * -1000.0, Vector3.ONE * 1000.0)
	if _is_numeric_array(value, 3):
		var point := Vector3(float(value[0]), float(value[1]), float(value[2]))
		return point.clamp(Vector3.ONE * -1000.0, Vector3.ONE * 1000.0) if point.is_finite() else fallback
	return fallback


## Samples the documented {interpolation:"linear", points:[{x,y}]} JSON curve.
static func sample_curve(curve: Variant, x: float, fallback: float = 0.0) -> float:
	if not curve is Dictionary or not curve.get("points") is Array or curve.points.is_empty():
		return fallback
	var points: Array = curve.points
	if points.size() == 1:
		return float(points[0].get("y", fallback))
	for index in range(1, points.size()):
		var left: Dictionary = points[index - 1]
		var right: Dictionary = points[index]
		if x <= float(right.get("x", 0.0)):
			var span := float(right.get("x", 0.0)) - float(left.get("x", 0.0))
			return lerpf(float(left.get("y", fallback)), float(right.get("y", fallback)), 0.0 if is_zero_approx(span) else clampf((x - float(left.x)) / span, 0.0, 1.0))
	return float(points[-1].get("y", fallback))


## Samples {interpolation:"linear", points:[{position,color:[r,g,b,a]}]}.
static func sample_gradient(gradient: Variant, position: float, fallback: Color = Color.WHITE) -> Color:
	if not gradient is Dictionary or not gradient.get("points") is Array or gradient.points.is_empty():
		return fallback
	var points: Array = gradient.points
	if points.size() == 1:
		return _color_from_json(points[0].get("color", []), fallback)
	for index in range(1, points.size()):
		var left: Dictionary = points[index - 1]
		var right: Dictionary = points[index]
		if position <= float(right.get("position", 0.0)):
			var span := float(right.position) - float(left.position)
			var t := 0.0 if is_zero_approx(span) else clampf((position - float(left.position)) / span, 0.0, 1.0)
			return _color_from_json(left.get("color", []), fallback).lerp(_color_from_json(right.get("color", []), fallback), t)
	return _color_from_json(points[-1].get("color", []), fallback)


static func _color_from_json(value: Variant, fallback: Color) -> Color:
	return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3])) if _is_numeric_array(value, 4) else fallback


static func _is_numeric_array(value: Variant, size: int) -> bool:
	if not value is Array or value.size() != size:
		return false
	for component: Variant in value:
		if not (component is int or component is float) or not is_finite(float(component)):
			return false
	return true
