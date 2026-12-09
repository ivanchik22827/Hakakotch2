extends RefCounted

## Deterministic, spec-aware randomizer for composition layers.
## Shape randomizes the nested effect recipe, Position randomizes the layer
## wrapper (offset, rotation, start_time), Overall does both.

const CATALOG := preload("res://addons/vfx_forge/catalog.gd")

enum Mode { SHAPE, POSITION, OVERALL }


static func randomize_layers(
		composition: Dictionary,
		indices: Array,
		mode: int,
		strength: float,
		spread: float,
		time_spread: float,
		seed_value: int,
		distribute: bool
) -> void:
	var layers_value: Variant = composition.get("layers", [])
	if not (layers_value is Array) or layers_value.is_empty() or indices.is_empty():
		return
	var layers: Array = layers_value
	strength = clampf(strength, 0.0, 1.0)
	spread = maxf(spread, 0.0)
	time_spread = maxf(time_spread, 0.0)
	var center := _average_offset(layers, indices)
	var base_start := _minimum_start_time(layers, indices)
	var count := indices.size()
	var scatter_targets: Array[Vector3] = []
	if distribute and strength > 0.0 and spread > 0.0:
		scatter_targets = _scatter_targets(layers, indices, center, spread * strength, seed_value)
	for order in count:
		var index := int(indices[order])
		if index < 0 or index >= layers.size() or not (layers[index] is Dictionary):
			continue
		var layer: Dictionary = layers[index].duplicate(true)
		var rng := RandomNumberGenerator.new()
		rng.seed = _seed_for(seed_value, index)
		if mode == Mode.SHAPE or mode == Mode.OVERALL:
			_randomize_shape(layer, rng, strength)
		if mode == Mode.POSITION or mode == Mode.OVERALL:
			var scatter_target := scatter_targets[order] if order < scatter_targets.size() else Vector3.ZERO
			_randomize_position(layer, rng, strength, spread, time_spread, order, count, distribute, base_start, scatter_target)
		layers[index] = layer
	composition["layers"] = layers


static func _seed_for(seed_value: int, index: int) -> int:
	return absi(seed_value + (index + 1) * 7919)


static func _average_offset(layers: Array, indices: Array) -> Vector3:
	var total := Vector3.ZERO
	var count := 0
	for raw_index in indices:
		var index := int(raw_index)
		if index < 0 or index >= layers.size() or not (layers[index] is Dictionary):
			continue
		var layer: Dictionary = layers[index]
		total += _as_vector3(layer.get("offset", [0.0, 0.0, 0.0]))
		count += 1
	return total / float(count) if count > 0 else Vector3.ZERO


static func _minimum_start_time(layers: Array, indices: Array) -> float:
	var result := INF
	for raw_index in indices:
		var index := int(raw_index)
		if index < 0 or index >= layers.size() or not (layers[index] is Dictionary):
			continue
		var layer: Dictionary = layers[index]
		result = minf(result, float(layer.get("start_time", 0.0)))
	return 0.0 if result == INF else result


static func _scatter_targets(
		layers: Array,
		indices: Array,
		center: Vector3,
		radius: float,
		seed_value: int
) -> Array[Vector3]:
	var count := indices.size()
	var targets: Array[Vector3] = []
	targets.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(seed_value + 104729)
	var pair_count := int(floor(float(count) / 2.0))
	var has_center := count % 2 == 1
	var angles: Array[float] = []
	var radii: Array[float] = []
	for pair in pair_count:
		angles.append(float(pair) * TAU / float(pair_count) + rng.randf_range(-0.12, 0.12))
		radii.append(radius * (float(pair) + 1.0) / float(pair_count) * rng.randf_range(0.9, 1.0))
	for order in count:
		if has_center and order == 0:
			targets[order] = center
			continue
		var local := order - (1 if has_center else 0)
		var pair := int(floor(float(local) / 2.0))
		var side := -1.0 if local % 2 == 0 else 1.0
		if pair < 0 or pair >= pair_count:
			targets[order] = center
			continue
		var offset := Vector3(cos(angles[pair]) * radii[pair], 0.0, sin(angles[pair]) * radii[pair]) * side
		targets[order] = center + offset
	return targets


static func _randomize_shape(layer: Dictionary, rng: RandomNumberGenerator, strength: float) -> void:
	if strength <= 0.0:
		return
	var recipe_value: Variant = layer.get("recipe", {})
	if not (recipe_value is Dictionary) or recipe_value.is_empty():
		return
	var recipe: Dictionary = recipe_value
	var type_id := str(recipe.get("type", ""))
	if type_id.is_empty() or type_id == "composition":
		return
	var spec := CATALOG.find_spec(type_id)
	if spec.is_empty():
		return
	var definitions: Array = spec.get("parameters", [])
	var params_value: Variant = recipe.get("params", {})
	var params: Dictionary = params_value.duplicate(true) if params_value is Dictionary else {}
	var has_start := false
	var has_end := false
	for definition in definitions:
		if not (definition is Dictionary):
			continue
		var key := str(definition.get("key", ""))
		if key == "start":
			has_start = true
		elif key == "end":
			has_end = true
	if has_start and has_end:
		_randomize_arc_pair(params, rng, strength)
	for definition in definitions:
		if not (definition is Dictionary):
			continue
		var key := str(definition.get("key", ""))
		if key.is_empty():
			continue
		if has_start and has_end and (key == "start" or key == "end"):
			continue
		var kind := str(definition.get("type", "float"))
		var current: Variant = params.get(key, definition.get("default"))
		var minimum := float(definition.get("min", 0.0))
		var maximum := float(definition.get("max", 1.0))
		var step := float(definition.get("step", 0.0))
		match kind:
			"float":
				params[key] = _jitter_float(float(current), minimum, maximum, step, rng, strength)
			"int":
				params[key] = _randomize_int(key, int(current), int(minimum), int(maximum), rng, strength)
			"color":
				params[key] = _randomize_color(current, rng, strength)
			"vector3":
				params[key] = _randomize_vector3(key, current, rng, strength)
			"curve":
				params[key] = _randomize_curve(current, minimum, maximum, rng, strength)
			"gradient":
				params[key] = _randomize_gradient(current, rng, strength)
			_:
				pass
	recipe["params"] = params
	layer["recipe"] = recipe


static func _jitter_float(
		value: float,
		minimum: float,
		maximum: float,
		step: float,
		rng: RandomNumberGenerator,
		strength: float
) -> float:
	if strength <= 0.0 or maximum <= minimum:
		return value
	var span := maximum - minimum
	var amplitude := maxf(absf(value) * 0.35, span * 0.08)
	var result := value + rng.randf_range(-amplitude, amplitude) * strength
	return _clamp_round(result, minimum, maximum, step)


static func _randomize_int(
		key: String,
		value: int,
		minimum: int,
		maximum: int,
		rng: RandomNumberGenerator,
		strength: float
) -> int:
	if strength <= 0.0 or maximum <= minimum:
		return value
	var lower_key := key.to_lower()
	if lower_key.contains("seed"):
		var random_value := rng.randi_range(minimum, maximum)
		return clampi(int(round(lerpf(float(value), float(random_value), strength))), minimum, maximum)
	if lower_key.contains("mode") or lower_key.contains("style"):
		if rng.randf() < strength * 0.35:
			return rng.randi_range(minimum, maximum)
		return value
	var span := float(maximum - minimum)
	var reach := maxi(1, roundi(span * 0.15))
	var delta := int(round(float(rng.randi_range(-reach, reach)) * strength))
	return clampi(value + delta, minimum, maximum)


static func _randomize_color(value: Variant, rng: RandomNumberGenerator, strength: float) -> Array:
	var color := _as_color(value)
	if strength <= 0.0:
		return [color.r, color.g, color.b, color.a]
	var hue := fposmod(color.h + rng.randf_range(-0.06, 0.06) * strength, 1.0)
	var saturation := clampf(color.s + rng.randf_range(-0.12, 0.12) * strength, 0.0, 1.0)
	var brightness := clampf(color.v + rng.randf_range(-0.12, 0.12) * strength, 0.0, 1.0)
	var result := Color.from_hsv(hue, saturation, brightness, color.a)
	return [result.r, result.g, result.b, result.a]


static func _randomize_vector3(key: String, value: Variant, rng: RandomNumberGenerator, strength: float) -> Array:
	var vector := _as_vector3(value)
	var amplitude := maxf(0.05, vector.length() * 0.18)
	var result := vector + Vector3(
		rng.randf_range(-1.0, 1.0),
		rng.randf_range(-1.0, 1.0),
		rng.randf_range(-1.0, 1.0)
	) * amplitude * strength
	var lower_key := key.to_lower()
	if (lower_key.contains("normal") or lower_key.contains("direction")) and result.length() > 0.0001:
		result = result.normalized()
	return [result.x, result.y, result.z]


static func _randomize_arc_pair(params: Dictionary, rng: RandomNumberGenerator, strength: float) -> void:
	if not params.has("start") or not params.has("end"):
		return
	var start := _as_vector3(params.get("start"))
	var end := _as_vector3(params.get("end"))
	var axis := end - start
	if axis.length() <= 0.0001:
		return
	var center := (start + end) * 0.5
	var yaw := deg_to_rad(rng.randf_range(-1.0, 1.0) * 55.0 * strength)
	var pitch := deg_to_rad(rng.randf_range(-1.0, 1.0) * 25.0 * strength)
	var roll := deg_to_rad(rng.randf_range(-1.0, 1.0) * 18.0 * strength)
	var rotated := axis.rotated(Vector3.UP, yaw)
	rotated = rotated.rotated(Vector3.RIGHT, pitch)
	rotated = rotated.rotated(Vector3.BACK, roll)
	rotated *= 1.0 + rng.randf_range(-0.35, 0.35) * strength
	var new_start := center - rotated * 0.5
	var new_end := center + rotated * 0.5
	params["start"] = [new_start.x, new_start.y, new_start.z]
	params["end"] = [new_end.x, new_end.y, new_end.z]


static func _randomize_curve(
		value: Variant,
		minimum: float,
		maximum: float,
		rng: RandomNumberGenerator,
		strength: float
) -> Variant:
	if not (value is Dictionary):
		return value
	var curve: Dictionary = value.duplicate(true)
	for point in curve.get("points", []):
		if point is Dictionary and point.has("y"):
			point["y"] = clampf(float(point.y) + rng.randf_range(-1.0, 1.0) * 0.08 * strength, minimum, maximum)
	return curve


static func _randomize_gradient(value: Variant, rng: RandomNumberGenerator, strength: float) -> Variant:
	if not (value is Dictionary):
		return value
	var gradient: Dictionary = value.duplicate(true)
	for point in gradient.get("points", []):
		if point is Dictionary and point.get("color") is Array:
			point["color"] = _randomize_color(point.color, rng, strength * 0.5)
	return gradient


static func _randomize_position(
		layer: Dictionary,
		rng: RandomNumberGenerator,
		strength: float,
		spread: float,
		time_spread: float,
		order: int,
		count: int,
		distribute: bool,
		base_start: float,
		scatter_target: Vector3
) -> void:
	if strength <= 0.0:
		return
	var effective_spread := spread * strength
	if effective_spread > 0.0:
		var offset := _as_vector3(layer.get("offset", [0.0, 0.0, 0.0]))
		if distribute:
			offset.x = scatter_target.x
			offset.z = scatter_target.z
		else:
			var angle := rng.randf_range(0.0, TAU)
			var radius := effective_spread * sqrt(rng.randf())
			offset.x += cos(angle) * radius
			offset.z += sin(angle) * radius
		layer["offset"] = [offset.x, offset.y, offset.z]
	var rotation := _as_vector3(layer.get("rotation", [0.0, 0.0, 0.0]))
	rotation.x = clampf(rotation.x + rng.randf_range(-1.0, 1.0) * 25.0 * strength, -180.0, 180.0)
	rotation.y = fposmod(rotation.y + rng.randf_range(-180.0, 180.0) * strength, 360.0)
	rotation.z = clampf(rotation.z + rng.randf_range(-1.0, 1.0) * 18.0 * strength, -180.0, 180.0)
	layer["rotation"] = [rotation.x, rotation.y, rotation.z]
	var effective_time := time_spread * strength
	if effective_time > 0.0:
		var start_time := float(layer.get("start_time", 0.0))
		if distribute and count > 1:
			var fraction := float(order) / float(count - 1)
			start_time = base_start + effective_time * fraction + rng.randf_range(-0.06, 0.06) * effective_time
		else:
			start_time += rng.randf_range(-0.5, 0.5) * effective_time
		layer["start_time"] = maxf(0.0, start_time)


static func _clamp_round(value: float, minimum: float, maximum: float, step: float) -> float:
	var result := clampf(value, minimum, maximum)
	if step > 0.0:
		result = clampf(snappedf(result, step), minimum, maximum)
	return result


static func _as_vector3(value: Variant) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	if value is Vector3:
		return value
	return Vector3.ZERO


static func _as_color(value: Variant) -> Color:
	if value is Array and value.size() >= 3:
		return Color(
			float(value[0]),
			float(value[1]),
			float(value[2]),
			float(value[3]) if value.size() > 3 else 1.0
		)
	return value if value is Color else Color.WHITE
