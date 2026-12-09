@tool
extends EditorPlugin
## VFX Pack Manager: a self-contained dock that browses the bundled packs,
## previews them in an embedded SubViewport and adds tuned instances to scenes.

const ADDON_DIR := "res://addons/vfx_pack_manager"
const INDEX_PATH := ADDON_DIR + "/index.json"
const VFX_INSTANCE_SCRIPT := preload("res://addons/vfx_pack_manager/vfx_instance.gd")
const EFFECT_COPIER := preload("res://addons/vfx_pack_manager/effect_copier.gd")
const EXPORT_FILTER_SCRIPT := preload("res://addons/vfx_pack_manager/export_filter.gd")

const GROUP_DEFS := [
	{"id": "all", "label": "All effects"},
	{"id": "character", "label": "1 · Characters"},
	{"id": "level", "label": "2 · Level / World"},
	{"id": "nature", "label": "3 · Nature"},
	{"id": "global", "label": "4 · Global / Impact"},
]

var dock: VBoxContainer
var group_option: OptionButton
var pack_option: OptionButton
var search_edit: LineEdit
var effect_list: ItemList
var preview_host: SubViewportContainer
var preview_viewport: SubViewport
var preview_scene_root: Node3D
var preview_camera: Camera3D
var params_scroll: ScrollContainer
var params_box: VBoxContainer
var status_label: Label
var copy_to_project_check: CheckBox
var export_filter: EditorExportPlugin

var _effects: Array = []
var _filtered: Array = []
var _packs: PackedStringArray = []
var _selected: Dictionary = {}
var _preview_instance: Node = null
var _overrides: Dictionary = {"props": {}, "shader": {}}


func _enter_tree() -> void:
	_build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)
	export_filter = EXPORT_FILTER_SCRIPT.new()
	add_export_plugin(export_filter)
	_load_index()
	_populate_packs()
	_refresh_list()


func _exit_tree() -> void:
	if is_instance_valid(export_filter):
		remove_export_plugin(export_filter)
		export_filter = null
	if is_instance_valid(dock):
		remove_control_from_docks(dock)
		dock.queue_free()


func _build_dock() -> void:
	dock = VBoxContainer.new()
	dock.name = "VFX Packs"
	dock.custom_minimum_size = Vector2(640, 760)

	var title := Label.new()
	title.text = "VFX Pack Manager"
	title.add_theme_font_size_override("font_size", 16)
	dock.add_child(title)

	var filters := HBoxContainer.new()
	dock.add_child(filters)
	group_option = OptionButton.new()
	group_option.custom_minimum_size.x = 160
	for group_def in GROUP_DEFS:
		group_option.add_item(str(group_def.label))
	group_option.item_selected.connect(_on_group_changed)
	filters.add_child(group_option)
	pack_option = OptionButton.new()
	pack_option.custom_minimum_size.x = 190
	pack_option.item_selected.connect(_on_pack_changed)
	filters.add_child(pack_option)
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Search effects…"
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.text_changed.connect(_on_search_changed)
	filters.add_child(search_edit)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dock.add_child(split)

	effect_list = ItemList.new()
	effect_list.custom_minimum_size.x = 250
	effect_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effect_list.item_selected.connect(_on_effect_selected)
	split.add_child(effect_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)

	preview_host = SubViewportContainer.new()
	preview_host.custom_minimum_size = Vector2(360, 310)
	preview_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_host.stretch = true
	right.add_child(preview_host)

	preview_viewport = SubViewport.new()
	preview_viewport.size = Vector2i(720, 460)
	preview_viewport.own_world_3d = true
	preview_viewport.transparent_bg = false
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_host.add_child(preview_viewport)
	_build_preview_world()

	var buttons := HBoxContainer.new()
	right.add_child(buttons)
	_add_button(buttons, "Play", _play_preview)
	_add_button(buttons, "Restart", _restart_preview)
	_add_button(buttons, "Stop", _stop_preview)
	_add_button(buttons, "Frame", _frame_preview)
	var add_button := Button.new()
	add_button.text = "Add to Scene"
	add_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_button.pressed.connect(_add_to_scene)
	buttons.add_child(add_button)

	var copy_row := HBoxContainer.new()
	right.add_child(copy_row)
	copy_to_project_check = CheckBox.new()
	copy_to_project_check.text = "Copy effect into project"
	copy_to_project_check.button_pressed = true
	copy_to_project_check.tooltip_text = "Copies only this effect and its dependencies to res://vfx_baked/. Keeps the game repo and build small."
	copy_row.add_child(copy_to_project_check)

	params_scroll = ScrollContainer.new()
	params_scroll.custom_minimum_size.y = 230
	params_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(params_scroll)
	params_box = VBoxContainer.new()
	params_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_scroll.add_child(params_box)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.text = "Loading packs…"
	dock.add_child(status_label)


func _build_preview_world() -> void:
	preview_scene_root = Node3D.new()
	preview_scene_root.name = "PreviewRoot"
	preview_viewport.add_child(preview_scene_root)

	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.04, 0.055, 0.09)
	sky_material.sky_horizon_color = Color(0.16, 0.19, 0.25)
	sky_material.sky_curve = 0.15
	sky_material.ground_bottom_color = Color(0.03, 0.035, 0.05)
	sky_material.ground_horizon_color = Color(0.10, 0.12, 0.16)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.5
	world_environment.environment = environment
	preview_scene_root.add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, -0.55, 0.0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	preview_scene_root.add_child(sun)

	var fill := OmniLight3D.new()
	fill.position = Vector3(2.5, 2.5, 2.5)
	fill.light_energy = 0.6
	fill.omni_range = 12.0
	preview_scene_root.add_child(fill)

	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.01
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.09, 0.10, 0.13)
	floor_material.roughness = 0.95
	floor_mesh.material_override = floor_material
	preview_scene_root.add_child(floor_mesh)

	preview_camera = Camera3D.new()
	preview_camera.fov = 55.0
	preview_camera.current = true
	preview_scene_root.add_child(preview_camera)
	_frame_preview()


func _load_index() -> void:
	_effects.clear()
	var file := FileAccess.open(INDEX_PATH, FileAccess.READ)
	if file == null:
		status_label.text = "Missing %s" % INDEX_PATH
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary) or not (parsed.get("effects") is Array):
		status_label.text = "Invalid index.json"
		return
	for entry in parsed.effects:
		if entry is Dictionary and not str(entry.get("scene", "")).is_empty():
			_effects.append(entry)


func _populate_packs() -> void:
	pack_option.clear()
	pack_option.add_item("All packs")
	_packs.clear()
	var seen := {}
	for effect in _effects:
		var pack := str(effect.get("pack", ""))
		if pack.is_empty() or seen.has(pack):
			continue
		seen[pack] = true
		_packs.append(pack)
	_packs.sort()
	for pack in _packs:
		pack_option.add_item(pack)


func _refresh_list() -> void:
	if not is_instance_valid(effect_list):
		return
	var group_id := "all"
	if group_option.selected >= 0 and group_option.selected < GROUP_DEFS.size():
		group_id = str(GROUP_DEFS[group_option.selected].id)
	var pack := ""
	if pack_option.selected > 0:
		pack = pack_option.get_item_text(pack_option.selected)
	var query := search_edit.text.strip_edges().to_lower()
	effect_list.clear()
	_filtered.clear()
	for effect in _effects:
		if group_id != "all" and str(effect.get("group", "")) != group_id:
			continue
		if not pack.is_empty() and str(effect.get("pack", "")) != pack:
			continue
		if not query.is_empty():
			var haystack := "%s %s %s" % [str(effect.get("name", "")), str(effect.get("pack", "")), str(effect.get("tags", []))]
			if not haystack.to_lower().contains(query):
				continue
		_filtered.append(effect)
		var index := effect_list.item_count
		effect_list.add_item(str(effect.get("name", "")))
		effect_list.set_item_tooltip(index, "%s — %s" % [str(effect.get("pack", "")), str(effect.get("group", ""))])
	status_label.text = "%d effect(s)" % _filtered.size()


func _on_group_changed(_index: int) -> void:
	_refresh_list()


func _on_pack_changed(_index: int) -> void:
	_refresh_list()


func _on_search_changed(_text: String) -> void:
	_refresh_list()


func _on_effect_selected(index: int) -> void:
	if index < 0 or index >= _filtered.size():
		return
	_selected = _filtered[index]
	_overrides = {"props": {}, "shader": {}}
	_instantiate_preview(_selected)


func _instantiate_preview(effect: Dictionary) -> void:
	_clear_preview()
	var scene_path := str(effect.get("scene", ""))
	var packed := load(scene_path) as PackedScene
	if packed == null:
		status_label.text = "Could not load: %s" % scene_path
		return
	_preview_instance = packed.instantiate()
	_set_property_if_exists(_preview_instance, "autoplay", false)
	_apply_overrides(_preview_instance, _overrides)
	if _preview_instance is Node3D:
		preview_scene_root.add_child(_preview_instance)
		_preview_instance.position = Vector3.ZERO
	else:
		preview_viewport.add_child(_preview_instance)
	_build_params(_preview_instance)
	_frame_preview()
	_kick_playback(_preview_instance)
	var group := str(effect.get("group", ""))
	status_label.text = "%s — %s [%s]" % [str(effect.get("pack", "")), str(effect.get("name", "")), group]


func _clear_preview() -> void:
	if is_instance_valid(_preview_instance):
		var parent := _preview_instance.get_parent()
		if parent != null:
			parent.remove_child(_preview_instance)
		_preview_instance.queue_free()
	_preview_instance = null
	for child in params_box.get_children():
		child.queue_free()


func _play_preview() -> void:
	if is_instance_valid(_preview_instance):
		_kick_playback(_preview_instance)


func _restart_preview() -> void:
	if _selected.is_empty():
		return
	_instantiate_preview(_selected)


func _stop_preview() -> void:
	if not is_instance_valid(_preview_instance):
		return
	if _preview_instance.has_method("stop"):
		_preview_instance.call("stop")
	for node in _preview_instance.find_children("*", "", true, false):
		if node is GPUParticles3D or node is CPUParticles3D:
			node.emitting = false
		elif node is AnimationPlayer:
			node.stop()


func _frame_preview() -> void:
	var center := Vector3(0.0, 1.0, 0.0)
	var radius := 2.0
	if is_instance_valid(_preview_instance):
		var result: Array = [AABB(), false]
		_collect_aabb(_preview_instance, result)
		if result[1]:
			var box: AABB = result[0]
			if box.size.length() > 0.01:
				center = box.get_center()
				radius = maxf(0.8, box.size.length() * 0.5)
	var distance := clampf(radius * 2.2, 3.0, 12.0)
	var eye := center + Vector3(0.55, 0.38, 1.0).normalized() * distance
	preview_camera.look_at_from_position(eye, center)


func _collect_aabb(node: Node, result: Array) -> void:
	var aabb := AABB()
	var has_aabb := false
	if node is MeshInstance3D:
		aabb = node.get_aabb()
		has_aabb = true
	elif node is GPUParticles3D or node is CPUParticles3D:
		var value = node.get("visibility_aabb")
		if value is AABB:
			aabb = value
			has_aabb = true
	if has_aabb and aabb.size.length() > 0.01:
		var world_box: AABB = node.global_transform * aabb
		if result[1]:
			result[0] = result[0].merge(world_box)
		else:
			result[0] = world_box
			result[1] = true
	for child in node.get_children():
		_collect_aabb(child, result)


func _kick_playback(node: Node) -> void:
	if node == null:
		return
	if node.has_method("play"):
		node.call("play")
		return
	_kick_descendants(node)


func _kick_descendants(node: Node) -> void:
	if node is GPUParticles3D or node is CPUParticles3D:
		node.emitting = true
		node.restart()
	elif node is AnimationPlayer:
		if not node.get_animation_list().is_empty():
			node.play()
	for child in node.get_children():
		_kick_descendants(child)


func _set_property_if_exists(node: Node, property: String, value: Variant) -> void:
	if node == null:
		return
	for definition in node.get_property_list():
		if str(definition.get("name", "")) == property:
			node.set(property, value)
			return


func _apply_overrides(root: Node, data: Dictionary) -> void:
	if root == null or not (data is Dictionary):
		return
	var props: Dictionary = data.get("props", {})
	for path in props:
		var node := _find_node(root, str(path))
		if node == null:
			continue
		var values: Dictionary = props[path]
		for key in values:
			node.set(key, values[key])
	var shader_overrides: Dictionary = data.get("shader", {})
	for path in shader_overrides:
		var node := _find_node(root, str(path))
		if node == null:
			continue
		var materials: Dictionary = shader_overrides[path]
		for material_key in materials:
			var material := _material_for(node, str(material_key))
			if material is ShaderMaterial:
				var values: Dictionary = materials[material_key]
				for param in values:
					material.set_shader_parameter(param, values[param])


func _find_node(root: Node, path: String) -> Node:
	if path.is_empty() or path == ".":
		return root
	return root.get_node_or_null(NodePath(path))


func _build_params(root: Node) -> void:
	for child in params_box.get_children():
		child.queue_free()
	if root == null:
		return
	_build_script_params(root)
	_build_shader_params(root)
	if params_box.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "No editable parameters in this effect."
		params_box.add_child(empty)


func _build_script_params(root: Node) -> void:
	var nodes: Array[Node] = [root]
	for child in root.find_children("*", "", true, false):
		nodes.append(child)
	for node in nodes:
		var script := node.get_script() as Script
		if script == null or not (script is GDScript):
			continue
		var added_section := false
		for definition in script.get_script_property_list():
			var usage := int(definition.get("usage", 0))
			if (usage & PROPERTY_USAGE_EDITOR) == 0 or (usage & PROPERTY_USAGE_INTERNAL) != 0:
				continue
			var property_name := str(definition.get("name", ""))
			if property_name.is_empty():
				continue
			var type := int(definition.get("type", TYPE_NIL))
			var hint := int(definition.get("hint", 0))
			var hint_string := str(definition.get("hint_string", ""))
			var value = node.get(property_name)
			var setter := func(new_value: Variant) -> void:
				node.set(property_name, new_value)
				_store_prop_override(node, property_name, new_value)
			var control := _make_control(type, value, hint, hint_string, setter)
			if control == null:
				continue
			if not added_section:
				params_box.add_child(_section_label("Script · %s" % _node_label(root, node)))
				added_section = true
			params_box.add_child(_parameter_row(property_name, control))
	if params_box.get_child_count() > 0:
		params_box.add_child(HSeparator.new())


func _build_shader_params(root: Node) -> void:
	var materials: Array = []
	_collect_materials(root, materials)
	var seen := {}
	for entry in materials:
		var node: Node = entry[0]
		var material_key: String = entry[1]
		var material: Material = entry[2]
		if not (material is ShaderMaterial):
			continue
		var material_id := material.get_instance_id()
		if seen.has(material_id):
			continue
		seen[material_id] = true
		var shader_material := material as ShaderMaterial
		var shader := shader_material.shader
		if shader == null:
			continue
		var added_section := false
		for uniform in shader.get_shader_uniform_list():
			var uniform_name := str(uniform.get("name", ""))
			var type := int(uniform.get("type", TYPE_NIL))
			var hint := int(uniform.get("hint", 0))
			var hint_string := str(uniform.get("hint_string", ""))
			if not _is_editable_type(type, hint, hint_string):
				continue
			var value = shader_material.get_shader_parameter(uniform_name)
			if value == null:
				continue
			var setter := func(new_value: Variant) -> void:
				shader_material.set_shader_parameter(uniform_name, new_value)
				_store_shader_override(node, material_key, uniform_name, new_value)
			var control := _make_control(type, value, hint, hint_string, setter)
			if control == null:
				continue
			if not added_section:
				params_box.add_child(_section_label("Shader · %s" % _node_label(root, node)))
				added_section = true
			params_box.add_child(_parameter_row(uniform_name, control))


func _collect_materials(node: Node, result: Array) -> void:
	if node is MeshInstance3D:
		if node.material_override != null:
			result.append([node, "override", node.material_override])
		for index in node.get_surface_override_material_count():
			var material: Material = node.get_surface_override_material(index)
			if material != null:
				result.append([node, "surface_%d" % index, material])
	elif node is GPUParticles3D:
		if node.material_override != null:
			result.append([node, "override", node.material_override])
	for child in node.get_children():
		_collect_materials(child, result)


func _is_editable_type(type: int, hint: int, hint_string: String) -> bool:
	match type:
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR3:
			return true
		TYPE_VECTOR4:
			return _is_color_hint(hint, hint_string)
	return false


func _is_color_hint(hint: int, hint_string: String) -> bool:
	return hint == PROPERTY_HINT_COLOR_NO_ALPHA or hint_string.contains("source_color")


func _make_control(type: int, value: Variant, hint: int, hint_string: String, setter: Callable) -> Control:
	match type:
		TYPE_BOOL:
			var check := CheckBox.new()
			check.button_pressed = bool(value)
			check.toggled.connect(func(toggled_on: bool) -> void: setter.call(toggled_on))
			return check
		TYPE_INT:
			var spin := SpinBox.new()
			spin.rounded = true
			spin.step = 1.0
			_apply_spin_range(spin, hint, hint_string, true)
			spin.value = clampf(float(value), spin.min_value, spin.max_value)
			spin.value_changed.connect(func(new_value: float) -> void: setter.call(int(new_value)))
			return spin
		TYPE_FLOAT:
			var spin := SpinBox.new()
			_apply_spin_range(spin, hint, hint_string, false)
			spin.value = clampf(float(value), spin.min_value, spin.max_value)
			spin.value_changed.connect(func(new_value: float) -> void: setter.call(new_value))
			return spin
		TYPE_COLOR:
			var picker := ColorPickerButton.new()
			picker.color = _as_color(value)
			picker.color_changed.connect(func(new_color: Color) -> void: setter.call(new_color))
			return picker
		TYPE_VECTOR4:
			if _is_color_hint(hint, hint_string):
				var picker := ColorPickerButton.new()
				picker.color = _as_color(value)
				picker.color_changed.connect(func(new_color: Color) -> void: setter.call(Vector4(new_color.r, new_color.g, new_color.b, new_color.a)))
				return picker
			return null
		TYPE_VECTOR3:
			return _vector3_control(value, setter)
		TYPE_VECTOR2:
			return _vector2_control(value, setter)
		TYPE_STRING, TYPE_STRING_NAME:
			if hint == PROPERTY_HINT_ENUM:
				var option := OptionButton.new()
				var items := hint_string.split(",", false)
				for item in items:
					option.add_item(item)
				option.selected = clampi(int(value), 0, maxi(0, items.size() - 1))
				option.item_selected.connect(func(index: int) -> void: setter.call(index))
				return option
			var line := LineEdit.new()
			line.text = str(value)
			line.text_changed.connect(func(new_text: String) -> void: setter.call(new_text))
			return line
	return null


func _vector3_control(value: Variant, setter: Callable) -> Control:
	var vector := _as_vector3(value)
	var row := HBoxContainer.new()
	var spins: Array[SpinBox] = []
	for axis in 3:
		var spin := SpinBox.new()
		spin.min_value = -100000.0
		spin.max_value = 100000.0
		spin.step = 0.01
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spin.value = vector[axis]
		row.add_child(spin)
		spins.append(spin)
	for spin in spins:
		spin.value_changed.connect(func(_new_value: float) -> void:
			setter.call(Vector3(spins[0].value, spins[1].value, spins[2].value))
		)
	return row


func _vector2_control(value: Variant, setter: Callable) -> Control:
	var vector := Vector2.ZERO
	if value is Vector2:
		vector = value
	var row := HBoxContainer.new()
	var spins: Array[SpinBox] = []
	for axis in 2:
		var spin := SpinBox.new()
		spin.min_value = -100000.0
		spin.max_value = 100000.0
		spin.step = 0.01
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spin.value = vector[axis]
		row.add_child(spin)
		spins.append(spin)
	for spin in spins:
		spin.value_changed.connect(func(_new_value: float) -> void:
			setter.call(Vector2(spins[0].value, spins[1].value))
		)
	return row


func _apply_spin_range(spin: SpinBox, hint: int, hint_string: String, integer: bool) -> void:
	if hint == PROPERTY_HINT_RANGE and not hint_string.is_empty():
		var parts := hint_string.split(",")
		if parts.size() >= 2:
			spin.min_value = float(parts[0])
			spin.max_value = float(parts[1])
		if parts.size() >= 3 and not integer:
			spin.step = maxf(0.0001, float(parts[2]))
		return
	spin.min_value = -1000000.0
	spin.max_value = 1000000.0
	spin.step = 1.0 if integer else 0.01


func _store_prop_override(node: Node, property: String, value: Variant) -> void:
	var path := _node_path(node)
	var props: Dictionary = _overrides.get("props", {})
	if not props.has(path):
		props[path] = {}
	props[path][property] = value
	_overrides["props"] = props


func _store_shader_override(node: Node, material_key: String, param: String, value: Variant) -> void:
	var path := _node_path(node)
	var shaders: Dictionary = _overrides.get("shader", {})
	if not shaders.has(path):
		shaders[path] = {}
	if not shaders[path].has(material_key):
		shaders[path][material_key] = {}
	shaders[path][material_key][param] = value
	_overrides["shader"] = shaders


func _node_path(node: Node) -> String:
	if not is_instance_valid(_preview_instance):
		return "."
	return str(_preview_instance.get_path_to(node))


func _node_label(root: Node, node: Node) -> String:
	if node == root:
		return str(root.name)
	return str(root.get_path_to(node))


func _material_for(node: Node, key: String) -> Material:
	if key == "override":
		return node.material_override if node is GeometryInstance3D else null
	if key.begins_with("surface_") and node is MeshInstance3D:
		return node.get_surface_override_material(int(key.trim_prefix("surface_")))
	return null


func _as_color(value: Variant) -> Color:
	if value is Color:
		return value
	if value is Vector4:
		return Color(value.x, value.y, value.z, value.w)
	if value is Array and value.size() >= 3:
		return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3]) if value.size() > 3 else 1.0)
	return Color.WHITE


func _as_vector3(value: Variant) -> Vector3:
	if value is Vector3:
		return value
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return Vector3.ZERO


func _section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.58, 0.68, 0.9))
	return label


func _parameter_row(property_name: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = property_name.replace("_", " ").capitalize()
	label.tooltip_text = property_name
	label.clip_text = true
	label.custom_minimum_size.x = 150
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _add_button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _add_to_scene() -> void:
	if _selected.is_empty():
		status_label.text = "Select an effect first."
		return
	var root := get_editor_interface().get_edited_scene_root()
	if root == null:
		status_label.text = "Open a scene first."
		return
	var parent: Node = root
	var selection := get_editor_interface().get_selection().get_selected_nodes()
	if selection.size() == 1 and selection[0] is Node3D and root.is_ancestor_of(selection[0]):
		parent = selection[0]
	var scene_path := str(_selected.get("scene", ""))
	var copy_note := ""
	if copy_to_project_check.button_pressed:
		var copy_result: Dictionary = EFFECT_COPIER.bake(scene_path)
		if not bool(copy_result.get("ok", false)):
			status_label.text = "Copy failed: %s" % str(copy_result.get("error", "unknown error"))
			return
		scene_path = str(copy_result.get("scene_path", scene_path))
		copy_note = " (copied %d files to %s)" % [int(copy_result.get("files", 0)), str(copy_result.get("target_root", "res://vfx_baked/"))]
	var instance := Node3D.new()
	instance.name = _unique_child_name(parent, str(_selected.get("name", "VFX")))
	instance.set_script(VFX_INSTANCE_SCRIPT)
	instance.set("scene_path", scene_path)
	instance.set("autoplay", true)
	instance.set("overrides", _overrides.duplicate(true))
	if parent is Node3D:
		instance.position = Vector3.ZERO
	get_undo_redo().create_action("Add VFX Pack Effect")
	get_undo_redo().add_do_method(parent, "add_child", instance, true)
	get_undo_redo().add_do_method(instance, "set_owner", root)
	get_undo_redo().add_undo_method(parent, "remove_child", instance)
	get_undo_redo().commit_action()
	get_editor_interface().get_selection().clear()
	get_editor_interface().get_selection().add_node(instance)
	status_label.text = "Added %s under %s.%s" % [str(instance.name), str(parent.name), copy_note]


func _unique_child_name(parent: Node, base: String) -> String:
	var clean := base.strip_edges()
	if clean.is_empty():
		clean = "VFX"
	var candidate := clean
	var index := 2
	while parent.has_node(NodePath(candidate)):
		candidate = "%s %d" % [clean, index]
		index += 1
	return candidate
