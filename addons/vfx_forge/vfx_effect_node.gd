@icon("res://addons/vfx_forge/effects/explosion/icon.svg")
extends Node3D
class_name VFXForgeEffectNode

## A scene-persistent effect instance. Assign recipe_path in the Inspector and call play().
signal finished
const CATALOG := preload("res://addons/vfx_forge/catalog.gd")

@export_file("*.json") var recipe_path := ""
@export var play_on_ready := true
@export var start := Vector3.ZERO
@export var end := Vector3(0, 2, 0)
## Values in this dictionary replace matching keys in the recipe's params.
## The recipe file is never modified; the dictionary is saved with this node.
@export var parameter_overrides: Dictionary = {}

var effect_instance: Node3D


func _ready() -> void:
	if play_on_ready:
		play()


func play() -> void:
	if recipe_path.is_empty():
		push_warning("VFX Forge node has no recipe_path.")
		return
	var recipe := _load_recipe()
	if recipe.is_empty():
		return
	var type_id := str(recipe.get("type", ""))
	var effect_script_path := "res://addons/vfx_forge/composition/player.gd" if type_id == "composition" else "res://addons/vfx_forge/effects/%s/effect.gd" % type_id
	if not ResourceLoader.exists(effect_script_path):
		push_error("VFX Forge effect script not found: %s" % effect_script_path)
		return
	var effect_script = load(effect_script_path)
	if effect_script == null:
		return
	if is_instance_valid(effect_instance):
		effect_instance.queue_free()
	effect_instance = Node3D.new()
	effect_instance.name = "Effect"
	effect_instance.set_script(effect_script)
	add_child(effect_instance)
	var type_spec := CATALOG.find_spec(type_id)
	var parameter_keys: Array[String] = []
	for definition in type_spec.get("parameters", []):
		parameter_keys.append(str(definition.get("key", "")))
	if parameter_keys.has("start") and parameter_keys.has("end"):
		recipe.params["start"] = [start.x, start.y, start.z]
		recipe.params["end"] = [end.x, end.y, end.z]
	if effect_instance.has_method("setup"):
		effect_instance.call("setup", recipe)
	else:
		push_error("Effect script must implement setup(recipe: Dictionary).")
		return
	if effect_instance.has_signal("finished"):
		effect_instance.connect("finished", _on_effect_finished, CONNECT_ONE_SHOT)
	if effect_instance.has_method("play"):
		effect_instance.call("play")
	else:
		push_error("Effect script must implement play().")


## Change the recipe on this node and restart its effect without replacing the node.
## Existing signals, connections, node name, transform and overrides are retained.
func swap_recipe(new_recipe_path: String, restart: bool = true) -> void:
	recipe_path = new_recipe_path
	if restart:
		play()


## Set or replace one parameter override and restart the current effect.
func set_parameter_override(parameter: String, value: Variant, restart: bool = true) -> void:
	parameter_overrides[parameter] = value
	if restart and not recipe_path.is_empty():
		play()


## Remove one override, revealing the value from the recipe again.
func clear_parameter_override(parameter: String, restart: bool = true) -> void:
	parameter_overrides.erase(parameter)
	if restart and not recipe_path.is_empty():
		play()


func clear_parameter_overrides(restart: bool = true) -> void:
	parameter_overrides.clear()
	if restart and not recipe_path.is_empty():
		play()


func _load_recipe() -> Dictionary:
	var file := FileAccess.open(recipe_path, FileAccess.READ)
	if file == null:
		push_error("Could not open VFX Forge recipe: %s" % recipe_path)
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary):
		push_error("Invalid VFX Forge recipe: %s" % recipe_path)
		return {}
	# Keep JSON as the canonical base and edit only a per-instance deep copy.
	var recipe: Dictionary = json.data.duplicate(true)
	var params: Dictionary = recipe.get("params", {}).duplicate(true)
	for key: Variant in parameter_overrides:
		params[str(key)] = parameter_overrides[key]
	recipe["params"] = params
	if str(recipe.get("type", "")) == "composition":
		var error := CATALOG.validate_composition(recipe)
		if not error.is_empty():
			push_error("Invalid VFX Forge composition: %s" % error)
			return {}
	else:
		var error := CATALOG.validate_effect_recipe(recipe)
		if not error.is_empty():
			push_error("Invalid VFX Forge recipe: %s" % error)
			return {}
	return recipe


func _on_effect_finished() -> void:
	finished.emit()
