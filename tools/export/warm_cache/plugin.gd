@tool
extends EditorPlugin

# Staging only. Never package user settings, logs, driver-specific pipelines or saves.
class WarmCache extends EditorExportPlugin:
	func _get_name() -> String:
		return "WarmD3D12"

	func _export_begin(features: PackedStringArray, debug: bool, _path: String, _flags: int) -> void:
		var source := OS.get_environment("STORK_SHADER_CACHE")
		if debug or not "windows" in features or source.is_empty():
			return
		var count := 0
		for family in DirAccess.get_directories_at(source):
			var folder := source.path_join(family)
			for variant in DirAccess.get_directories_at(folder):
				var directory := folder.path_join(variant)
				for file in DirAccess.get_files_at(directory):
					if not file.ends_with(".d3d12.cache"):
						continue
					var data := FileAccess.get_file_as_bytes(directory.path_join(file))
					if data.is_empty():
						continue
					add_file("res://.godot/shader_cache/%s/%s/%s" % [family, variant, file], data, false)
					count += 1
		print("Warmed D3D12 variants: ", count)


var exporter := WarmCache.new()


func _enter_tree() -> void:
	add_export_plugin(exporter)


func _exit_tree() -> void:
	remove_export_plugin(exporter)
