@tool
extends Node3D

signal finished

@onready var orb: MeshInstance3D = $Orb
var _elapsed := 0.0
var _playing := false


func setup(_recipe: Dictionary) -> void:
	_elapsed = 0.0
	_playing = false


func play() -> void:
	_elapsed = 0.0
	_playing = true
	visible = true
	set_process(true)
	_update_material()


func _process(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	_update_material()
	if _elapsed >= 0.72:
		_playing = false
		set_process(false)
		finished.emit()


func _update_material() -> void:
	var material := orb.material_override as ShaderMaterial
	if material == null:
		return
	var progress := clampf(_elapsed / 0.72, 0.0, 1.0)
	material.set_shader_parameter("progress", progress)
	orb.scale = Vector3.ONE * lerpf(0.35, 1.8, progress)
