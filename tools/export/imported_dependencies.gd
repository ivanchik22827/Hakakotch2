extends SceneTree
## Run by refresh.py after Godot import. The headless export cache may omit
## external textures referenced only by a binary imported scene.

var seen := {}
var textures := {}
var failed := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for path in FileAccess.get_file_as_string(args[0]).split("\n", false):
		_visit(path.strip_edges())
	var result := FileAccess.open(args[1], FileAccess.WRITE)
	for path in textures:
		result.store_line(path)
	result.close()
	quit(1 if failed else 0)


func _visit(path: String) -> void:
	if seen.has(path):
		return
	seen[path] = true
	if not ResourceLoader.exists(path):
		push_error("Missing resource, check import: " + path)
		failed = true
		return
	var imported := FileAccess.file_exists(path + ".import")
	for dep in ResourceLoader.get_dependencies(path):
		var parts := dep.split("::")
		var target := parts[-1]
		if parts[0].begins_with("uid://"):
			var uid := ResourceUID.text_to_id(parts[0])
			if ResourceUID.has_id(uid):
				target = ResourceUID.get_id_path(uid)
		if imported:
			textures[target] = true
		_visit(target)
