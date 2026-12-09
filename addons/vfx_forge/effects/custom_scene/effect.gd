extends Node3D

signal finished

const VALUES := preload("../recipe_values.gd")

var _scene_root: Node3D
var _run_id := 0
var _configured_recipe: Dictionary = {}
var _duration := 1.0
var _finished := false


## Configures a PackedScene effect. The recipe must supply params.scene_path as
## a project-local res:// path; params.duration is the maximum run time.
func setup(recipe: Dictionary) -> void:
	_stop_current_run()
	_configured_recipe = recipe.duplicate(true)
	var params: Dictionary = VALUES.params(recipe)
	_duration = VALUES.number(params, "duration", 1.0, 0.01, 60.0)


## Instantiates a fresh scene each time, making setup/play safe to repeat.
func play() -> void:
	_stop_current_run()
	_finished = false
	_run_id += 1
	var run_id := _run_id
	var scene_path := _validated_scene_path(VALUES.params(_configured_recipe).get("scene_path", ""))
	if scene_path.is_empty():
		push_error("VFX Forge custom_scene requires params.scene_path under res:// in the current project.")
		_finish_run(run_id)
		return
	var packed := ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		push_error("VFX Forge custom_scene resource is not a PackedScene: %s" % scene_path)
		_finish_run(run_id)
		return
	var instance := packed.instantiate()
	if not instance is Node3D:
		push_error("VFX Forge custom_scene root must inherit Node3D: %s" % scene_path)
		instance.queue_free()
		_finish_run(run_id)
		return
	_scene_root = instance
	_scene_root.name = "CustomScene"
	add_child(_scene_root)
	if _supports_zero_arg_finished():
		_scene_root.connect("finished", _on_scene_finished.bind(run_id), CONNECT_ONE_SHOT)
	elif _scene_root.has_signal("finished"):
		push_warning("VFX Forge custom_scene ignores a finished signal with arguments; duration will end the run.")
	var scene_script := _scene_root.get_script() as Script
	var can_run := not Engine.is_editor_hint() or scene_script == null or scene_script.is_tool()
	if can_run and _scene_root.has_method("setup"):
		_scene_root.call("setup", _configured_recipe.duplicate(true))
	if can_run and _scene_root.has_method("play"):
		_scene_root.call("play")
	else:
		_scene_root.show()
	get_tree().create_timer(_duration).timeout.connect(_on_lifetime_timeout.bind(run_id), CONNECT_ONE_SHOT)


func _validated_scene_path(value: Variant) -> String:
	if not value is String or not str(value).begins_with("res://"):
		return ""
	var normalized := str(value).replace("\\", "/").simplify_path()
	if normalized.contains("::") or normalized.get_extension().to_lower() != "tscn" and normalized.get_extension().to_lower() != "scn":
		return ""
	var project_root := ProjectSettings.globalize_path("res://").replace("\\", "/").simplify_path().trim_suffix("/")
	var absolute := ProjectSettings.globalize_path(normalized).replace("\\", "/").simplify_path()
	var candidate := absolute
	var root := project_root
	if OS.has_feature("windows"):
		candidate = candidate.to_lower()
		root = root.to_lower()
	if candidate == root or not candidate.begins_with(root + "/"):
		return ""
	return normalized if ResourceLoader.exists(normalized, "PackedScene") else ""


func _supports_zero_arg_finished() -> bool:
	for definition: Dictionary in _scene_root.get_signal_list():
		if str(definition.get("name", "")) == "finished":
			return definition.get("args", []).is_empty()
	return false


func _on_scene_finished(run_id: int) -> void:
	_finish_run(run_id)


func _on_lifetime_timeout(run_id: int) -> void:
	_finish_run(run_id)


func _finish_run(run_id: int) -> void:
	if run_id != _run_id or _finished:
		return
	_finished = true
	if is_instance_valid(_scene_root):
		_scene_root.queue_free()
	_scene_root = null
	finished.emit()


func _stop_current_run() -> void:
	_run_id += 1
	if is_instance_valid(_scene_root):
		_scene_root.queue_free()
	_scene_root = null
	_finished = true
