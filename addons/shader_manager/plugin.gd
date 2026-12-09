@tool
extends EditorPlugin

const DockScript = preload("res://addons/shader_manager/shader_manager_dock.gd")
var dock: Control

func _enter_tree() -> void:
	dock = DockScript.new()
	dock.name = "Shader Manager"
	dock.setup(get_editor_interface(), get_undo_redo())
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)

func _exit_tree() -> void:
	if is_instance_valid(dock):
		remove_control_from_docks(dock)
		dock.queue_free()

