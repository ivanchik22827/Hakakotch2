@tool
extends VBoxContainer

const MATERIAL_EXTENSIONS := ["tres", "res"]
var editor_interface: EditorInterface
var editor_selection: EditorSelection
var undo_redo: EditorUndoRedoManager
var search_edit: LineEdit
var type_filter: OptionButton
var tag_filter: LineEdit
var entries: ItemList
var preview_viewport: SubViewport
var canvas_preview: ColorRect
var spatial_preview: MeshInstance3D
var message_label: Label
var current_material: ShaderMaterial
var files: Array[String] = []

func setup(interface: EditorInterface, undo_manager: EditorUndoRedoManager) -> void:
	editor_interface = interface
	undo_redo = undo_manager
	_build_ui()
	editor_selection = editor_interface.get_selection()
	editor_selection.selection_changed.connect(_update_selection_status)
	_rescan()

func _build_ui() -> void:
	custom_minimum_size = Vector2(340, 0)
	var title := Label.new()
	title.text = "SHADER MANAGER"
	title.add_theme_font_size_override("font_size", 18)
	add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Local shaders and ShaderMaterial resources"
	add_child(subtitle)
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Search by name or path…"
	search_edit.text_changed.connect(_filter_entries)
	add_child(search_edit)
	type_filter = OptionButton.new()
	for label in ["Any shader type", "canvas_item", "spatial", "particles", "sky", "fog", "Unknown"]:
		type_filter.add_item(label)
	type_filter.select(0)
	type_filter.item_selected.connect(_on_filter_changed)
	add_child(type_filter)
	tag_filter = LineEdit.new()
	tag_filter.placeholder_text = "Tags (comma separated, all required)"
	tag_filter.text_changed.connect(_on_search_changed)
	add_child(tag_filter)
	var import_row := HBoxContainer.new()
	var import_files := Button.new()
	import_files.text = "Import files…"
	import_files.pressed.connect(_choose_import_files)
	import_row.add_child(import_files)
	var import_pack := Button.new()
	import_pack.text = "Import ZIP pack…"
	import_pack.pressed.connect(_choose_import_pack)
	import_row.add_child(import_pack)
	add_child(import_row)
	var scan := Button.new()
	scan.text = "Rescan project"
	scan.pressed.connect(_rescan)
	add_child(scan)
	entries = ItemList.new()
	entries.custom_minimum_size = Vector2(0, 135)
	entries.size_flags_vertical = Control.SIZE_EXPAND_FILL
	entries.item_selected.connect(_load_entry)
	add_child(entries)
	var preview_label := Label.new()
	preview_label.text = "PREVIEW"
	add_child(preview_label)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, 165)
	preview_viewport = SubViewport.new()
	preview_viewport.size = Vector2i(360, 220)
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var viewport_container := SubViewportContainer.new()
	viewport_container.stretch = true
	viewport_container.add_child(preview_viewport)
	frame.add_child(viewport_container)
	add_child(frame)
	canvas_preview = ColorRect.new()
	canvas_preview.color = Color(0.15, 0.36, 0.64)
	canvas_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_viewport.add_child(canvas_preview)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 3.2)
	camera.current = true
	preview_viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-32, -28, 0)
	preview_viewport.add_child(light)
	spatial_preview = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.95
	sphere.height = 1.9
	spatial_preview.mesh = sphere
	preview_viewport.add_child(spatial_preview)
	message_label = Label.new()
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.custom_minimum_size = Vector2(0, 48)
	message_label.text = "Select a local shader or ShaderMaterial."
	add_child(message_label)
	var actions := HBoxContainer.new()
	var edit := Button.new()
	edit.text = "Edit parameters"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.pressed.connect(_edit_parameters)
	actions.add_child(edit)
	var save := Button.new()
	save.text = "Save material…"
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.pressed.connect(_save_material)
	actions.add_child(save)
	add_child(actions)
	var apply := Button.new()
	apply.text = "Apply to selected node"
	apply.pressed.connect(_apply_to_selection)
	add_child(apply)

func _rescan() -> void:
	files.clear()
	_scan_dir("res://")
	files.sort()
	_filter_entries(search_edit.text if is_instance_valid(search_edit) else "")
	_message("Found %d local shader and material resource(s)." % files.size())

func _scan_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var item := dir.get_next()
	while not item.is_empty():
		if item.begins_with("."):
			item = dir.get_next()
			continue
		var child := path.path_join(item)
		if dir.current_is_dir():
			_scan_dir(child)
		else:
			var ext := item.get_extension().to_lower()
			if ext == "gdshader" or (ext in MATERIAL_EXTENSIONS and ResourceLoader.load(child) is ShaderMaterial):
				files.append(child)
		item = dir.get_next()
	dir.list_dir_end()

func _filter_entries(query: String = "") -> void:
	if not is_instance_valid(entries):
		return
	entries.clear()
	var needle := query.strip_edges().to_lower()
	var wanted_type := type_filter.get_item_text(type_filter.selected) if is_instance_valid(type_filter) else "Any shader type"
	var wanted_tags := _parse_tags(tag_filter.text) if is_instance_valid(tag_filter) else []
	for path in files:
		if not needle.is_empty() and not path.to_lower().contains(needle):
			continue
		var details := _get_details(path)
		if wanted_type != "Any shader type" and details["type"] != wanted_type:
			continue
		var has_tags := true
		for tag in wanted_tags:
			if not tag in details["tags"]:
				has_tags = false
				break
		if has_tags:
			var found_tags: Array = details["tags"]
			var suffix := "  [%s]" % ", ".join(found_tags) if not found_tags.is_empty() else ""
			entries.add_item(path.get_file() + suffix + "\n" + path)
			entries.set_item_metadata(entries.item_count - 1, path)

func _on_filter_changed(_index: int) -> void:
	_filter_entries(search_edit.text)

func _on_search_changed(_value: String) -> void:
	_filter_entries(search_edit.text)

func _parse_tags(value: String) -> Array:
	var result: Array = []
	for part in value.to_lower().split(","):
		var tag := part.strip_edges()
		if not tag.is_empty() and not tag in result:
			result.append(tag)
	return result

func _get_details(path: String) -> Dictionary:
	var shader: Shader
	var resource := ResourceLoader.load(path) if path.get_extension().to_lower() in MATERIAL_EXTENSIONS else null
	if resource is ShaderMaterial:
		shader = resource.shader
	elif resource is Shader:
		shader = resource
	elif path.get_extension().to_lower() == "gdshader":
		shader = ResourceLoader.load(path) as Shader
	if shader == null:
		return {"type": "Unknown", "tags": []}
	var tag_match := RegEx.new()
	tag_match.compile("(?m)^\\s*//\\s*tags\\s*:\\s*(.+)$")
	var found := tag_match.search(shader.code)
	var tags: Array = []
	if found != null:
		tags = _parse_tags(found.get_string(1))
	var kind := _shader_type(shader)
	return {"type": kind if not kind.is_empty() else "Unknown", "tags": tags}

func _load_entry(index: int) -> void:
	var path := str(entries.get_item_metadata(index))
	var resource := ResourceLoader.load(path)
	if resource is ShaderMaterial:
		current_material = resource.duplicate(true) as ShaderMaterial
		current_material.resource_name = path.get_file().get_basename()
	elif resource is Shader:
		current_material = ShaderMaterial.new()
		current_material.shader = resource
		current_material.resource_name = path.get_file().get_basename()
	else:
		current_material = null
		_message("Unsupported resource: %s" % path)
		return
	_update_preview()
	_message("Loaded %s. Open Edit parameters for the standard Inspector." % path.get_file())

func _shader_type(shader: Shader) -> String:
	var regex := RegEx.new()
	regex.compile("(?m)^\\s*shader_type\\s+(\\w+)")
	var result := regex.search(shader.code)
	return result.get_string(1) if result != null else ""

func _update_preview() -> void:
	if current_material == null or current_material.shader == null:
		return
	var kind := _shader_type(current_material.shader)
	canvas_preview.material = null
	spatial_preview.material_override = null
	canvas_preview.visible = kind == "canvas_item"
	spatial_preview.visible = kind == "spatial"
	if kind == "canvas_item":
		canvas_preview.material = current_material
	elif kind == "spatial":
		spatial_preview.material_override = current_material
	else:
		_message("Preview supports canvas_item and spatial; this shader can still be inspected and saved.")

func _edit_parameters() -> void:
	if current_material == null:
		_message("Load a shader or ShaderMaterial first.")
		return
	editor_interface.edit_resource(current_material)
	_message("Material opened in Godot's standard Inspector.")

func _save_material() -> void:
	if current_material == null:
		_message("Load a shader or ShaderMaterial first.")
		return
	var dialog := EditorFileDialog.new()
	dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	dialog.access = EditorFileDialog.ACCESS_RESOURCES
	dialog.add_filter("*.tres", "Godot text resource")
	dialog.add_filter("*.res", "Godot binary resource")
	dialog.current_file = (current_material.resource_name if not current_material.resource_name.is_empty() else "ShaderMaterial") + ".tres"
	add_child(dialog)
	dialog.file_selected.connect(_save_to_path.bind(dialog))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.65)

func _save_to_path(path: String, dialog: EditorFileDialog) -> void:
	var save_path := path
	if not save_path.get_extension() in MATERIAL_EXTENSIONS:
		save_path += ".tres"
	current_material.resource_path = ""
	var error := ResourceSaver.save(current_material, save_path)
	dialog.queue_free()
	if error == OK:
		_rescan()
		_message("Saved ShaderMaterial to %s" % save_path)
	else:
		_message("Could not save material (error %d)." % error)

func _apply_to_selection() -> void:
	if current_material == null or current_material.shader == null:
		_message("Load a shader or ShaderMaterial first.")
		return
	var selected := editor_selection.get_selected_nodes()
	if selected.size() != 1:
		_message("Select exactly one compatible node in the Scene tree.")
		return
	var node := selected[0] as Node
	var kind := _shader_type(current_material.shader)
	if kind == "canvas_item" and _is_compatible(kind, node):
		undo_redo.create_action("Apply Shader Manager material")
		undo_redo.add_do_property(node, "material", current_material)
		undo_redo.add_undo_property(node, "material", (node as CanvasItem).material)
		undo_redo.commit_action()
		_message("Applied canvas_item material to %s." % node.name)
	elif kind == "spatial" and _is_compatible(kind, node):
		undo_redo.create_action("Apply Shader Manager material")
		undo_redo.add_do_property(node, "material_override", current_material)
		undo_redo.add_undo_property(node, "material_override", (node as GeometryInstance3D).material_override)
		undo_redo.commit_action()
		_message("Applied spatial material to %s." % node.name)
	else:
		_message("Unsupported: %s shader cannot be applied to %s (%s). Choose CanvasItem for canvas_item or GeometryInstance3D for spatial." % [kind if not kind.is_empty() else "unknown", node.name, node.get_class()])

func _update_selection_status() -> void:
	var selected := editor_selection.get_selected_nodes()
	if selected.size() == 1 and current_material != null:
		var node := selected[0] as Node
		var kind := "CanvasItem" if node is CanvasItem else ("GeometryInstance3D" if node is GeometryInstance3D else "unsupported type")
		_message("Selected %s (%s)." % [node.name, kind])

func _message(text: String) -> void:
	if is_instance_valid(message_label):
		message_label.text = text

func _choose_import_files() -> void:
	var dialog := EditorFileDialog.new()
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILES
	dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.gdshader", "Godot shader")
	dialog.add_filter("*.tres,*.res", "Godot resources")
	add_child(dialog)
	dialog.files_selected.connect(_import_local_files.bind(dialog))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)

func _import_local_files(paths: PackedStringArray, dialog: EditorFileDialog) -> void:
	var source_files: Array[String] = []
	for path in paths:
		if FileAccess.file_exists(path):
			source_files.append(path)
	if source_files.is_empty():
		dialog.queue_free()
		_message("Import failed: no readable local files were selected.")
		return
	var collected: Dictionary = {}
	for path in source_files:
		_collect_dependencies(path, collected, 0)
	var root := _common_parent(collected.keys())
	var destination := "res://shader_library/imported/" + _safe_name(root.get_file() if not root.get_file().is_empty() else "local_files")
	var copied := 0
	for source in collected.keys():
		var relative: String = source.trim_prefix(root).trim_prefix("/").trim_prefix("\\")
		if relative.is_empty() or relative.begins_with(".."):
			continue
		var target := destination.path_join(relative.replace("\\", "/"))
		var error := _copy_file(source, target)
		if error != OK:
			dialog.queue_free()
			_message("Import stopped at %s (file error %d). Earlier files remain in the project." % [source.get_file(), error])
			_rescan()
			return
		copied += 1
	dialog.queue_free()
	_rescan()
	_message("Imported %d file(s), including discovered dependencies, to %s." % [copied, destination])

func _collect_dependencies(path: String, collected: Dictionary, depth: int) -> void:
	var absolute := path.simplify_path()
	if collected.has(absolute) or depth > 32:
		return
	if not FileAccess.file_exists(absolute):
		return
	collected[absolute] = true
	var text := FileAccess.get_file_as_string(absolute)
	var matcher := RegEx.new()
	matcher.compile("(?:#include\\s+|path\\s*=\\s*)[\\\"]([^\\\"]+)[\\\"]")
	for found in matcher.search_all(text):
		var reference := found.get_string(1)
		var dependency := _resolve_source_dependency(reference, absolute)
		if not dependency.is_empty():
			_collect_dependencies(dependency, collected, depth + 1)

func _resolve_source_dependency(reference: String, source: String) -> String:
	if reference.begins_with("res://"):
		var cursor := source.get_base_dir()
		while not cursor.is_empty():
			var candidate := cursor.path_join(reference.trim_prefix("res://"))
			if FileAccess.file_exists(candidate):
				return candidate.simplify_path()
			var parent := cursor.get_base_dir()
			if parent == cursor:
				break
			cursor = parent
		return ""
	if reference.is_absolute_path():
		return reference if FileAccess.file_exists(reference) else ""
	var local := source.get_base_dir().path_join(reference).simplify_path()
	return local if FileAccess.file_exists(local) else ""

func _is_compatible(shader_type: String, node: Node) -> bool:
	return (shader_type == "canvas_item" and node is CanvasItem) or (shader_type == "spatial" and node is GeometryInstance3D)

func _common_parent(paths: Array) -> String:
	if paths.is_empty():
		return ""
	var root := str(paths[0]).get_base_dir().replace("\\", "/").trim_suffix("/")
	for value in paths:
		var path := str(value).replace("\\", "/")
		while path != root and not path.begins_with(root + "/"):
			var parent := root.get_base_dir()
			if parent == root:
				break
			root = parent.replace("\\", "/").trim_suffix("/")
	return root

func _choose_import_pack() -> void:
	var dialog := EditorFileDialog.new()
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.zip", "ZIP shader pack")
	add_child(dialog)
	dialog.file_selected.connect(_import_zip.bind(dialog))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)

func _import_zip(path: String, dialog: EditorFileDialog) -> void:
	var reader := ZIPReader.new()
	var open_error := reader.open(path)
	if open_error != OK:
		dialog.queue_free()
		_message("Could not open ZIP pack (error %d)." % open_error)
		return
	var root := "res://shader_library/imported/" + _safe_name(path.get_file().get_basename())
	var copied := 0
	var skipped := 0
	for item in reader.get_files():
		var relative := str(item).replace("\\", "/")
		if relative.is_empty() or relative.begins_with("/") or relative.contains(":") or ".." in relative.split("/"):
			skipped += 1
			continue
		if relative.ends_with("/"):
			continue
		var data := reader.read_file(relative)
		var target := root.path_join(relative)
		var error := _write_bytes(target, data)
		if error != OK:
			reader.close()
			dialog.queue_free()
			_message("ZIP import stopped at %s (file error %d); earlier files remain." % [relative, error])
			_rescan()
			return
		copied += 1
	reader.close()
	dialog.queue_free()
	_rescan()
	_message("Imported ZIP pack: %d file(s), %d unsafe/invalid path(s) skipped." % [copied, skipped])

func _copy_file(source: String, destination: String) -> Error:
	var input := FileAccess.open(source, FileAccess.READ)
	if input == null:
		return FileAccess.get_open_error()
	return _write_bytes(destination, input.get_buffer(input.get_length()))

func _write_bytes(destination: String, data: PackedByteArray) -> Error:
	var folder := destination.get_base_dir()
	var absolute_folder := ProjectSettings.globalize_path(folder)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(absolute_folder)
	if mkdir_error != OK and mkdir_error != ERR_ALREADY_EXISTS:
		return mkdir_error
	var output := FileAccess.open(destination, FileAccess.WRITE)
	if output == null:
		return FileAccess.get_open_error()
	output.store_buffer(data)
	return output.get_error()

func _safe_name(value: String) -> String:
	var cleaned := value.validate_filename()
	return cleaned if not cleaned.is_empty() else "imported_pack"

