extends SceneTree
## Bakes every VFX Pack Manager wrapper in the project into res://vfx_baked/.
## Use before committing/exporting so the game repo/build only contains used effects.
##
## Run headless:
##   godot --headless --path <project> --script res://addons/vfx_pack_manager/tools/bake_used_effects.gd
## Then let Godot import the new files:
##   godot --headless --import --path <project>
##
## Scenes must be saved. Run this after saving scenes that contain wrappers.

const Copier = preload("res://addons/vfx_pack_manager/effect_copier.gd")
const SOURCE_PREFIX := "res://addons/vfx_pack_manager/packs/"
const SKIP_DIRS := {"packs": true, "vfx_baked": true, ".godot": true}

var changed_scenes := 0
var rewritten := 0
var failures := 0
var cache := {}


func _init() -> void:
	_scan("res://")
	print("Baked %d wrapper(s) in %d scene(s), failures: %d" % [rewritten, changed_scenes, failures])
	quit(0 if failures == 0 else 1)


func _scan(directory_path: String) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return
	directory.list_dir_begin()
	while true:
		var entry := directory.get_next()
		if entry.is_empty():
			break
		if entry.begins_with("."):
			continue
		var path := directory_path.path_join(entry)
		if directory.current_is_dir():
			if SKIP_DIRS.has(entry):
				continue
			_scan(path)
		elif entry.ends_with(".tscn"):
			_process_scene(path)
	directory.list_dir_end()


func _process_scene(scene_path: String) -> void:
	var file := FileAccess.open(scene_path, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	if not text.contains("vfx_instance.gd"):
		return

	var regex := RegEx.new()
	regex.compile("scene_path\\s*=\\s*\"([^\"]+)\"")
	var matches := regex.search_all(text)
	if matches.is_empty():
		return

	var original := text
	for match in matches:
		var source_path := match.get_string(1)
		if not source_path.begins_with(SOURCE_PREFIX):
			continue
		var result: Dictionary = cache.get(source_path, {})
		if result.is_empty():
			result = Copier.bake(source_path)
			cache[source_path] = result
		if not bool(result.get("ok", false)):
			printerr("BAKE FAIL in %s: %s" % [scene_path, str(result.get("error", "unknown"))])
			failures += 1
			continue
		var baked_path := str(result.get("scene_path", ""))
		if baked_path.is_empty() or baked_path == source_path:
			continue
		text = text.replace(source_path, baked_path)
		rewritten += 1

	if text != original:
		var output := FileAccess.open(scene_path, FileAccess.WRITE)
		if output == null:
			printerr("WRITE FAIL: ", scene_path)
			failures += 1
			return
		output.store_string(text)
		output.close()
		changed_scenes += 1
