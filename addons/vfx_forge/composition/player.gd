@tool
extends Node3D

signal finished

## Plays version 1 composition recipes. Each layer is a regular recipe wrapped
## with its own start_time, offset, anchor, repeat_count, and repeat_interval.
var _layers: Array[Dictionary] = []
var _elapsed := 0.0
var _active := 0
var _playing := false
## Editor previews inject tool versions of each effect script here.
var editor_scripts: Dictionary = {}


func setup(recipe: Dictionary) -> void:
	stop()
	_layers.clear()
	for layer_value in recipe.get("layers", []):
		if layer_value is Dictionary and layer_value.get("recipe") is Dictionary:
			var layer: Dictionary = layer_value.duplicate(true)
			layer["_started"] = false
			layer["_completed"] = false
			layer["_played"] = 0
			_layers.append(layer)


func play() -> void:
	_elapsed = 0.0
	_active = 0
	_playing = true
	set_process(true)
	_process_layers()
	if _layers.is_empty():
		_finish()


func stop() -> void:
	_playing = false
	set_process(false)
	for child in get_children():
		child.queue_free()
	_active = 0


func _process(delta: float) -> void:
	_elapsed += delta
	_process_layers()


func _process_layers() -> void:
	for index in _layers.size():
		var layer: Dictionary = _layers[index]
		if layer._completed or layer._started:
			continue
		if _elapsed < maxf(maxf(0.0, float(layer.get("start_time", 0.0))), float(layer.get("_next_start", 0.0))):
			continue
		layer._started = true
		_layers[index] = layer
		_play_layer(index)
	if _playing and _active == 0 and _all_started():
		_finish()


func _play_layer(index: int) -> void:
	var layer: Dictionary = _layers[index]
	var child := Node3D.new()
	child.name = "Layer_%d_Run_%d" % [index + 1, int(layer._played) + 1]
	var nested: Dictionary = layer.recipe
	var kind := str(nested.get("type", ""))
	var script_path := "res://addons/vfx_forge/composition/player.gd" if kind == "composition" else "res://addons/vfx_forge/effects/%s/effect.gd" % kind
	if not ResourceLoader.exists(script_path):
		push_error("VFX Forge composition layer %d has unknown type '%s'." % [index + 1, kind])
		_complete_layer(index)
		return
	var layer_script: Script = editor_scripts.get(kind, load(script_path))
	child.set_script(layer_script)
	if kind == "composition" and child.get("editor_scripts") != null:
		child.set("editor_scripts", editor_scripts)
	child.position = _layer_position(layer, nested)
	child.rotation_degrees = _vector(layer.get("rotation", [0, 0, 0]))
	add_child(child)
	_active += 1
	child.connect("finished", _on_layer_finished.bind(index, child), CONNECT_ONE_SHOT)
	child.call("setup", nested.duplicate(true))
	child.call("play")


func _layer_position(layer: Dictionary, nested: Dictionary) -> Vector3:
	var offset_value = layer.get("offset", [0, 0, 0])
	var offset := Vector3.ZERO
	if offset_value is Array and offset_value.size() >= 3:
		offset = Vector3(float(offset_value[0]), float(offset_value[1]), float(offset_value[2]))
	var anchor := str(layer.get("anchor", "origin"))
	var params: Dictionary = nested.get("params", {})
	if anchor == "start":
		return offset - _vector(params.get("start", [0, 0, 0]))
	if anchor == "end":
		return offset - _vector(params.get("end", [0, 0, 0]))
	return offset


func _vector(value: Variant) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return value if value is Vector3 else Vector3.ZERO


func _on_layer_finished(index: int, child: Node3D) -> void:
	if is_instance_valid(child):
		child.queue_free()
	_active = maxi(0, _active - 1)
	var layer: Dictionary = _layers[index]
	layer._played = int(layer._played) + 1
	var repeat_count := clampi(int(layer.get("repeat_count", 1)), 1, 32)
	if int(layer._played) < repeat_count and _playing:
		layer._started = false
		layer["_next_start"] = _elapsed + maxf(0.0, float(layer.get("repeat_interval", 0.0)))
	else:
		layer._completed = true
	_layers[index] = layer
	if _playing and _active == 0 and _all_started():
		_finish()


func _all_started() -> bool:
	for layer in _layers:
		if not layer._completed:
			return false
	return true


func _complete_layer(index: int) -> void:
	var layer: Dictionary = _layers[index]
	layer._completed = true
	_layers[index] = layer


func _finish() -> void:
	if not _playing:
		return
	_playing = false
	set_process(false)
	finished.emit()
