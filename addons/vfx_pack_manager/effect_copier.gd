extends RefCounted
## Copies one effect scene and every dependency it references from the addon
## packs into a project-owned folder, rewriting all `res://` paths.
##
## Used by the Add to Scene button ("Copy into project") and by the headless
## bake_used_effects.gd tool. Keeping baked effects in the project means the
## game repo/build only contains used VFX, not all 20 packs.

const SOURCE_PREFIX := "res://addons/vfx_pack_manager/packs/"
const DEFAULT_TARGET := "res://vfx_baked/"

const TEXT_EXTS := {
	"tscn": true, "tres": true, "gd": true, "gdshader": true, "gdshaderinc": true,
	"shader": true, "material": true, "json": true, "cfg": true, "txt": true,
	"md": true, "obj": true, "mtl": true,
}
const RESOURCE_DEPS_EXTS := {"res": true, "scn": true}


static func bake(scene_path: String, target_root: String = DEFAULT_TARGET) -> Dictionary:
	if not target_root.ends_with("/"):
		target_root += "/"
	if not scene_path.begins_with(SOURCE_PREFIX):
		return {"ok": false, "error": "Effect is not inside the addon packs: %s" % scene_path}
	if not FileAccess.file_exists(scene_path):
		return {"ok": false, "error": "Missing effect scene: %s" % scene_path}

	var pending: Array[String] = [scene_path]
	var seen := {}
	var files: Array[String] = []
	var missing: Array[String] = []

	while not pending.is_empty():
		var path: String = pending.pop_back()
		if seen.has(path):
			continue
		if not path.begins_with(SOURCE_PREFIX):
			continue
		if not FileAccess.file_exists(path):
			missing.append(path)
			continue
		seen[path] = true
		files.append(path)
		for dependency in _dependencies(path):
			if dependency.begins_with(SOURCE_PREFIX) and not seen.has(dependency):
				pending.append(dependency)

	if not missing.is_empty():
		return {
			"ok": false,
			"error": "Missing dependencies:\n" + "\n".join(missing),
			"missing": missing,
		}

	var target_scene := target_root + scene_path.trim_prefix(SOURCE_PREFIX)
	var class_map := _build_class_map(files)
	var copied := 0
	for path in files:
		var relative := path.trim_prefix(SOURCE_PREFIX)
		var destination := target_root + relative
		var directory := destination.get_base_dir()
		var dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
		if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
			return {"ok": false, "error": "Cannot create %s (%s)" % [directory, error_string(dir_error)]}

		if _is_text(path):
			var source := FileAccess.open(path, FileAccess.READ)
			if source == null:
				return {"ok": false, "error": "Cannot read %s" % path}
			var text := source.get_as_text()
			source.close()
			text = text.replace(SOURCE_PREFIX, target_root)
			if path.get_extension().to_lower() in ["tscn", "tres"]:
				text = _strip_resource_uid(text)
			text = _rename_baked_classes(text, class_map)
			var output := FileAccess.open(destination, FileAccess.WRITE)
			if output == null:
				return {"ok": false, "error": "Cannot write %s" % destination}
			output.store_string(text)
			output.close()
		else:
			var copy_error := DirAccess.copy_absolute(
				ProjectSettings.globalize_path(path),
				ProjectSettings.globalize_path(destination)
			)
			if copy_error != OK:
				return {"ok": false, "error": "Cannot copy %s (%s)" % [path, error_string(copy_error)]}

		# Do not keep UID sidecars for baked copies: the original pack is still in
		# the project for local browsing, and duplicate UIDs would be ambiguous.
		var baked_uid := destination + ".uid"
		if FileAccess.file_exists(baked_uid):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(baked_uid))

		# Keep the original import settings (s3tc, mipmaps, normal maps, etc.).
		# Godot creates .import sidecars for textures/audio on first import.
		var source_import := path + ".import"
		if FileAccess.file_exists(source_import):
			var import_file := FileAccess.open(source_import, FileAccess.READ)
			if import_file != null:
				var import_text := import_file.get_as_text()
				import_file.close()
				import_text = import_text.replace(SOURCE_PREFIX, target_root)
				import_text = _strip_import_uid(import_text)
				var import_output := FileAccess.open(destination + ".import", FileAccess.WRITE)
				if import_output != null:
					import_output.store_string(import_text)
					import_output.close()

		copied += 1

	return {
		"ok": true,
		"scene_path": target_scene,
		"target_root": target_root,
		"files": copied,
	}


static func _dependencies(path: String) -> Array[String]:
	var result: Array[String] = []
	var extension := path.get_extension().to_lower()

	if RESOURCE_DEPS_EXTS.has(extension) or extension in ["tscn", "tres", "material", "res"]:
		for dependency in ResourceLoader.get_dependencies(path):
			var clean := dependency.get_slice("::", 0)
			if not clean.is_empty():
				result.append(clean)
		return result

	if extension == "gd":
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return result
		var text := _strip_comments(file.get_as_text(), "#")
		file.close()
		var regex := RegEx.new()
		regex.compile("(?:preload|load)\\s*\\(\\s*\"([^\"]+)\"")
		for match in regex.search_all(text):
			result.append(match.get_string(1))
		return result

	if extension in ["gdshader", "gdshaderinc"]:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return result
		var text := file.get_as_text()
		file.close()
		var include_regex := RegEx.new()
		include_regex.compile("(?m)^\\s*#include\\s+\"([^\"]+)\"")
		for match in include_regex.search_all(text):
			var include_path := match.get_string(1).strip_edges()
			if include_path.is_empty():
				continue
			if include_path.begins_with("res://"):
				result.append(include_path)
			else:
				result.append(path.get_base_dir().path_join(include_path).simplify_path())
		return result

	# Unknown text files are not scanned: comments in docs would produce false deps.
	return result


static func _strip_comments(text: String, comment_prefix: String) -> String:
	var output := PackedStringArray()
	for line in text.split("\n"):
		var index := line.find(comment_prefix)
		if index >= 0:
			line = line.substr(0, index)
		output.append(line)
	return "\n".join(output)


static func _is_text(path: String) -> bool:
	return TEXT_EXTS.has(path.get_extension().to_lower())


static func _build_class_map(files: Array[String]) -> Dictionary:
	var result := {}
	var regex := RegEx.new()
	regex.compile("(?m)^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	for path in files:
		if path.get_extension().to_lower() != "gd":
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var result_match := regex.search(file.get_as_text())
		file.close()
		if result_match == null:
			continue
		var old_name := result_match.get_string(1)
		var suffix: int = abs(path.hash()) % 100000
		result[old_name] = "%sBaked%d" % [old_name, suffix]
	return result


static func _rename_baked_classes(text: String, class_map: Dictionary) -> String:
	for old_name in class_map:
		var regex := RegEx.new()
		regex.compile("\\b%s\\b" % str(old_name))
		text = regex.sub(text, str(class_map[old_name]), true)
	return text


static func _strip_resource_uid(text: String) -> String:
	var lines := text.split("\n")
	for index in mini(lines.size(), 4):
		var line := lines[index]
		if not (line.begins_with("[gd_scene") or line.begins_with("[gd_resource")):
			continue
		var marker := line.find(" uid=\"uid://")
		if marker < 0:
			continue
		var quote_end := line.find("\"", marker + 6)
		if quote_end >= 0:
			lines[index] = line.substr(0, marker) + line.substr(quote_end + 1)
		break
	return "\n".join(lines)


static func _strip_import_uid(text: String) -> String:
	var lines := text.split("\n")
	for index in lines.size():
		if lines[index].begins_with("uid=\"uid://"):
			lines[index] = ""
	return "\n".join(lines)
