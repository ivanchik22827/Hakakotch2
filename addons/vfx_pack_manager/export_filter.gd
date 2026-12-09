@tool
extends EditorExportPlugin
## Automatically keeps the local 350 MB pack library out of exported games.
## Baked effects in res://vfx_baked/ are exported normally.

func _get_name() -> String:
	return "VFX Pack Manager: exclude local pack library"


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if path.begins_with("res://addons/vfx_pack_manager/packs/"):
		skip()
