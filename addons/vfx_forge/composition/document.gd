extends RefCounted

## Small mutation API shared by the dock and headless composition workflows.
static func add_layer(composition: Dictionary, layer: Dictionary) -> int:
	var layers: Array = composition.get("layers", [])
	layers.append(layer.duplicate(true))
	composition["layers"] = layers
	return layers.size() - 1


static func set_layer_timing(composition: Dictionary, index: int, timing: Dictionary) -> bool:
	var layers: Array = composition.get("layers", [])
	if index < 0 or index >= layers.size() or not (layers[index] is Dictionary):
		return false
	var layer: Dictionary = layers[index]
	for key in ["start_time", "offset", "rotation", "anchor", "repeat_count", "repeat_interval"]:
		if timing.has(key):
			layer[key] = timing[key].duplicate(true) if timing[key] is Array or timing[key] is Dictionary else timing[key]
	layers[index] = layer
	composition["layers"] = layers
	return true


static func set_layer_recipe(composition: Dictionary, index: int, recipe: Dictionary) -> bool:
	var layers: Array = composition.get("layers", [])
	if index < 0 or index >= layers.size() or not (layers[index] is Dictionary):
		return false
	var layer: Dictionary = layers[index]
	layer["recipe"] = recipe.duplicate(true)
	layers[index] = layer
	composition["layers"] = layers
	return true


static func remove_layer(composition: Dictionary, index: int) -> int:
	var layers: Array = composition.get("layers", [])
	if index < 0 or index >= layers.size():
		return -1
	layers.remove_at(index)
	composition["layers"] = layers
	return mini(index, layers.size() - 1)


static func move_layer(composition: Dictionary, index: int, direction: int) -> int:
	var layers: Array = composition.get("layers", [])
	var target := index + direction
	if index < 0 or index >= layers.size() or target < 0 or target >= layers.size():
		return index
	var moving = layers[index]
	layers.remove_at(index)
	layers.insert(target, moving)
	composition["layers"] = layers
	return target
