extends RefCounted

const EFFECTS_DIR := "res://addons/vfx_forge/effects"
const RECIPES_DIR := "res://addons/vfx_forge/recipes"


static func discover_specs() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var directory := DirAccess.open(EFFECTS_DIR)
	if directory == null:
		return found
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		if directory.current_is_dir() and not entry.begins_with("."):
			var spec := read_spec("%s/%s/spec.json" % [EFFECTS_DIR, entry])
			if not spec.is_empty():
				found.append(spec)
		entry = directory.get_next()
	directory.list_dir_end()
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("label", a.get("id", ""))).nocasecmp_to(str(b.get("label", b.get("id", "")))) < 0)
	return found


static func read_spec(path: String) -> Dictionary:
	var parsed := _read_json(path)
	if not parsed.get("ok", false):
		return {}
	var spec: Dictionary = parsed.value
	if not spec.has("id") or not spec.has("label") or not spec.has("script") or not (spec.get("parameters") is Array):
		return {}
	var folder := path.get_base_dir().get_file()
	if str(spec.id) != folder:
		return {}
	var expected := "%s/%s/effect.gd" % [EFFECTS_DIR, folder]
	if str(spec.script) != expected:
		return {}
	for item in spec.parameters:
		if not (item is Dictionary):
			return {}
		for required_key in ["key", "label", "type", "default", "min", "max", "step"]:
			if not item.has(required_key):
				return {}
		if str(item.type) not in ["float", "int", "color", "vector3", "scene_path", "curve", "gradient"]:
			return {}
		if item.type == "curve" and not _valid_curve(item.default):
			return {}
		if item.type == "gradient" and not _valid_gradient(item.default):
			return {}
	return spec


static func find_spec(effect_id: String) -> Dictionary:
	for spec in discover_specs():
		if str(spec.get("id", "")) == effect_id:
			return spec
	return {}


static func make_default_recipe(spec: Dictionary) -> Dictionary:
	var params := {}
	for definition in spec.get("parameters", []):
		params[str(definition.key)] = definition.default.duplicate(true) if definition.default is Array else definition.default
	return {"version": 1, "type": str(spec.get("id", "")), "params": params}


static func discover_recipes() -> PackedStringArray:
	var paths := PackedStringArray()
	_collect_recipes(RECIPES_DIR, paths)
	paths.sort()
	return paths


static func _collect_recipes(path: String, results: PackedStringArray) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		if entry.begins_with("."):
			entry = directory.get_next()
			continue
		var child := "%s/%s" % [path, entry]
		if directory.current_is_dir():
			_collect_recipes(child, results)
		elif entry.get_extension().to_lower() == "json":
			results.append(child)
		entry = directory.get_next()
	directory.list_dir_end()


static func read_recipe(path: String) -> Dictionary:
	var parsed := _read_json(path)
	if not parsed.get("ok", false):
		return parsed
	var recipe: Dictionary = parsed.value
	if int(recipe.get("version", 0)) != 1:
		return {"ok": false, "error": "Recipe must match version 1 and a discovered effect type."}
	if str(recipe.get("type", "")) == "composition":
		var error := validate_composition(recipe)
		if not error.is_empty():
			return {"ok": false, "error": error}
		return {"ok": true, "recipe": recipe}
	if not (recipe.get("params") is Dictionary) or find_spec(str(recipe.get("type", ""))).is_empty():
		return {"ok": false, "error": "Recipe must match version 1 and a discovered effect type."}
	var recipe_error := validate_effect_recipe(recipe)
	if not recipe_error.is_empty():
		return {"ok": false, "error": recipe_error}
	return {"ok": true, "recipe": recipe}


static func validate_effect_recipe(recipe: Dictionary) -> String:
	if int(recipe.get("version", 0)) != 1 or not (recipe.get("params") is Dictionary):
		return "Recipe must match version 1 and contain a params object."
	var spec := find_spec(str(recipe.get("type", "")))
	if spec.is_empty():
		return "Recipe type is not present in the effect catalog."
	for key in recipe.params:
		var value: Variant = recipe.params[key]
		if value is Dictionary and value.has("interpolation") and value.has("points"):
			if value.points is Array and not value.points.is_empty() and value.points[0] is Dictionary:
				if value.points[0].has("x") and not _valid_curve(value):
					return "Parameter '%s' must use a linear curve object with 2–32 ordered points." % key
				if value.points[0].has("position") and value.points[0].has("color") and not _valid_gradient(value):
					return "Parameter '%s' must use a linear gradient object with 2–32 ordered RGBA stops." % key
	for definition in spec.get("parameters", []):
		var value: Variant = recipe.params.get(str(definition.key), definition.default)
		if definition.type == "curve" and not _valid_curve(value):
			return "Parameter '%s' must use a linear curve object with 2–32 ordered points." % definition.key
		if definition.type == "gradient" and not _valid_gradient(value):
			return "Parameter '%s' must use a linear gradient object with 2–32 ordered RGBA stops." % definition.key
		if str(definition.get("type", "")) == "scene_path":
			if not is_valid_scene_path(str(recipe.params.get(str(definition.key), ""))):
				return "Recipe scene_path must reference a PackedScene inside the current project."
	return ""


static func _valid_curve(value: Variant) -> bool:
	if not value is Dictionary or str(value.get("interpolation", "linear")) != "linear":
		return false
	var points: Variant = value.get("points")
	if not points is Array or points.size() < 2 or points.size() > 32:
		return false
	var last := -INF
	for point in points:
		if not point is Dictionary or not _finite_number(point.get("x")) or not _finite_number(point.get("y")):
			return false
		if float(point.x) < 0.0 or float(point.x) > 1.0 or float(point.x) < last:
			return false
		last = float(point.x)
	return true


static func _valid_gradient(value: Variant) -> bool:
	if not value is Dictionary or str(value.get("interpolation", "linear")) != "linear":
		return false
	var points: Variant = value.get("points")
	if not points is Array or points.size() < 2 or points.size() > 32:
		return false
	var last := -INF
	for point in points:
		if not point is Dictionary or not _finite_number(point.get("position")) or not (point.get("color") is Array) or point.color.size() != 4:
			return false
		if float(point.position) < 0.0 or float(point.position) > 1.0 or float(point.position) < last:
			return false
		last = float(point.position)
		for channel in point.color:
			if not _finite_number(channel) or float(channel) < 0.0 or float(channel) > 1.0:
				return false
	return true


static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func is_valid_scene_path(value: String) -> bool:
	var path := value.strip_edges().replace("\\", "/").simplify_path()
	if not path.begins_with("res://") or path.get_extension().to_lower() not in ["tscn", "scn"]:
		return false
	var project_root := ProjectSettings.globalize_path("res://").replace("\\", "/").simplify_path().trim_suffix("/")
	var absolute := ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path()
	var comparison_root := project_root
	var comparison_path := absolute
	if OS.has_feature("windows"):
		comparison_root = comparison_root.to_lower()
		comparison_path = comparison_path.to_lower()
	if not comparison_path.begins_with(comparison_root + "/"):
		return false
	if not ResourceLoader.exists(path, "PackedScene"):
		return false
	return ResourceLoader.load(path) is PackedScene


static func validate_composition(recipe: Dictionary, depth: int = 0) -> String:
	if depth >= 8:
		return "Composition nesting cannot exceed 8 levels."
	var layers = recipe.get("layers")
	if not (layers is Array) or layers.is_empty() or layers.size() > 64:
		return "A composition must contain 1–64 layers."
	for index in layers.size():
		var layer = layers[index]
		if not (layer is Dictionary) or not (layer.get("recipe") is Dictionary):
			return "Layer %d must contain a recipe object." % (index + 1)
		var start_time := float(layer.get("start_time", 0.0))
		var repeat_count := int(layer.get("repeat_count", 1))
		var repeat_interval := float(layer.get("repeat_interval", 0.0))
		var offset = layer.get("offset", [0, 0, 0])
		if start_time < 0.0 or repeat_count < 1 or repeat_count > 32 or repeat_interval < 0.0:
			return "Layer %d has invalid timing or repeat values." % (index + 1)
		if not (offset is Array) or offset.size() != 3:
			return "Layer %d offset must be a three-number array." % (index + 1)
		if str(layer.get("anchor", "origin")) not in ["origin", "start", "end"]:
			return "Layer %d anchor must be origin, start, or end." % (index + 1)
		var nested: Dictionary = layer.recipe
		if int(nested.get("version", 0)) != 1:
			return "Layer %d recipe must use version 1." % (index + 1)
		if str(nested.get("type", "")) == "composition":
			var nested_error := validate_composition(nested, depth + 1)
			if not nested_error.is_empty():
				return "Layer %d: %s" % [index + 1, nested_error]
		else:
			var nested_error := validate_effect_recipe(nested)
			if not nested_error.is_empty():
				return "Layer %d: %s" % [index + 1, nested_error]
	return ""


static func write_recipe(path: String, recipe: Dictionary) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(recipe, "\t") + "\n")
	return file.get_error()


static func validate_save_path(path: String) -> String:
	var normalized := path.replace("\\", "/").simplify_path()
	if normalized.get_extension().to_lower() != "json":
		return ""
	var effects_absolute := ProjectSettings.globalize_path(EFFECTS_DIR).replace("\\", "/").simplify_path().trim_suffix("/")
	var candidate_absolute := normalized
	if not candidate_absolute.begins_with("/") and not candidate_absolute.contains(":/"):
		candidate_absolute = (ProjectSettings.globalize_path("res://") + "/" + candidate_absolute).replace("\\", "/").simplify_path()
	var candidate_lower := candidate_absolute.to_lower()
	var effects_lower := effects_absolute.to_lower()
	if candidate_lower.begins_with(effects_lower + "/") or candidate_lower == effects_lower:
		return ""
	return candidate_absolute


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "File not found: %s" % path}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Could not read: %s" % path}
	var json := JSON.new()
	var error := json.parse(file.get_as_text())
	if error != OK or not (json.data is Dictionary):
		return {"ok": false, "error": "Invalid JSON in %s: %s" % [path, json.get_error_message()]}
	return {"ok": true, "value": json.data}
