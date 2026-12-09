@tool
extends EditorPlugin

const CATALOG := preload("res://addons/vfx_forge/catalog.gd")
const COMPOSITION_DOCUMENT := preload("res://addons/vfx_forge/composition/document.gd")
const RANDOMIZER := preload("res://addons/vfx_forge/composition/randomizer.gd")
const RUNTIME_SCRIPT := preload("res://addons/vfx_forge/vfx_effect_node.gd")
const COMPOSITION_PLAYER := "res://addons/vfx_forge/composition/player.gd"

var dock: VBoxContainer
var effects_list: ItemList
var recipes_list: ItemList
var preview_host: SubViewportContainer
var preview_viewport: SubViewport
var preview_root: Node3D
var preview_camera: Camera3D
var params_box: VBoxContainer
var status_label: Label
var save_dialog: FileDialog
var open_dialog: FileDialog
var effect_specs: Array[Dictionary] = []
var effect_filter_text := ""
var selected_spec: Dictionary = {}
var selected_recipe: Dictionary = {}
var selected_recipe_path := ""
var parameter_controls: Dictionary = {}
var preview_effect: Node3D
var layer_start: SpinBox
var layer_repeat_count: SpinBox
var layer_repeat_interval: SpinBox
var layer_offset: Array[SpinBox] = []
var layer_rotation: Array[SpinBox] = []
var layer_anchor: OptionButton
var composition_draft: Dictionary = {}
var composition_layers: ItemList
var selected_layer_index := -1
var _updating_layer_controls := false
var _editor_composition_script: GDScript
var scene_path_dialog: FileDialog
var _scene_path_key := ""
var _invalid_scene_path_edit := false
var randomizer_dialog: Window
var randomizer_target: OptionButton
var randomizer_mode: OptionButton
var randomizer_strength: HSlider
var randomizer_strength_label: Label
var randomizer_spread: SpinBox
var randomizer_time_spread: SpinBox
var randomizer_seed: SpinBox
var randomizer_summary: Label
var randomizer_hint: Label
var randomizer_undo_button: Button
var randomizer_target_all := false
var randomizer_mode_value := RANDOMIZER.Mode.OVERALL
var randomizer_strength_value := 0.65
var randomizer_spread_value := 6.0
var randomizer_time_spread_value := 3.0
var randomizer_seed_value := 1
var _randomize_backup: Dictionary = {}
var _randomize_backup_layer := -1


func _enter_tree() -> void:
	_build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)
	refresh_catalog()


func _exit_tree() -> void:
	if is_instance_valid(dock):
		remove_control_from_docks(dock)
		dock.queue_free()


func _build_dock() -> void:
	dock = VBoxContainer.new()
	dock.name = "VFX Forge"
	dock.custom_minimum_size = Vector2(580, 620)
	var toolbar := HBoxContainer.new()
	dock.add_child(toolbar)
	_add_button(toolbar, "Refresh", refresh_catalog)
	_add_button(toolbar, "Open JSON…", _open_recipe_dialog)
	_add_button(toolbar, "Save variant…", _save_recipe_dialog)
	_add_button(toolbar, "Add to Scene", _add_to_scene)
	_add_button(toolbar, "Add Layer", _add_current_as_layer)
	_add_button(toolbar, "Randomize", _open_randomizer_dialog)
	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dock.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 260
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	var lists_split := VSplitContainer.new()
	lists_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(lists_split)
	var effects_panel := VBoxContainer.new()
	effects_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lists_split.add_child(effects_panel)
	var effects_title := Label.new()
	effects_title.text = "Effects"
	effects_panel.add_child(effects_title)
	var effects_filter := LineEdit.new()
	effects_filter.placeholder_text = "Filter effects…"
	effects_filter.tooltip_text = "Filter by effect name or ID."
	effects_filter.clear_button_enabled = true
	effects_filter.text_changed.connect(_on_effect_filter_changed)
	effects_panel.add_child(effects_filter)
	effects_list = ItemList.new()
	effects_list.custom_minimum_size.y = 220
	effects_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effects_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effects_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	effects_list.allow_search = true
	effects_list.item_selected.connect(_on_effect_selected)
	effects_panel.add_child(effects_list)
	var recipes_panel := VBoxContainer.new()
	recipes_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lists_split.add_child(recipes_panel)
	var recipes_title := Label.new()
	recipes_title.text = "Recipes"
	recipes_panel.add_child(recipes_title)
	recipes_list = ItemList.new()
	recipes_list.custom_minimum_size.y = 160
	recipes_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipes_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	recipes_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	recipes_list.allow_search = true
	recipes_list.item_selected.connect(_on_recipe_selected)
	recipes_panel.add_child(recipes_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	preview_host = SubViewportContainer.new()
	preview_host.stretch = true
	preview_host.custom_minimum_size = Vector2(300, 210)
	preview_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(preview_host)
	preview_viewport = SubViewport.new()
	preview_viewport.size = Vector2i(640, 420)
	preview_viewport.transparent_bg = false
	preview_viewport.own_world_3d = true
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_host.add_child(preview_viewport)
	preview_root = Node3D.new()
	preview_root.name = "PreviewRoot"
	preview_viewport.add_child(preview_root)
	_add_preview_environment()
	var preview_controls := HBoxContainer.new()
	right.add_child(preview_controls)
	_add_button(preview_controls, "Play Preview", _play_preview)
	var layer_header := HBoxContainer.new()
	right.add_child(layer_header)
	var layer_title := Label.new()
	layer_title.text = "Composition layers"
	layer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer_header.add_child(layer_title)
	_add_button(layer_header, "Up", _move_selected_layer_up)
	_add_button(layer_header, "Down", _move_selected_layer_down)
	_add_button(layer_header, "Remove", _remove_selected_layer)
	var layer_help := Label.new()
	layer_help.text = "Same start time launches layers in parallel; stagger start times for a sequence. Repeats and repeat gap apply to each layer."
	layer_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer_help.tooltip_text = "Rotation XYZ is in degrees and applies around the selected layer origin."
	right.add_child(layer_help)
	composition_layers = ItemList.new()
	composition_layers.custom_minimum_size.y = 76
	composition_layers.item_selected.connect(_on_composition_layer_clicked)
	right.add_child(composition_layers)
	var layer_controls := GridContainer.new()
	layer_controls.columns = 4
	right.add_child(layer_controls)
	layer_controls.add_child(_small_label("Start (s)"))
	layer_start = _layer_spin(0.0, 3600.0, 0.05)
	layer_start.value_changed.connect(_on_layer_timing_changed)
	layer_controls.add_child(layer_start)
	layer_controls.add_child(_small_label("Repeats"))
	layer_repeat_count = _layer_spin(1.0, 32.0, 1.0, true)
	layer_repeat_count.value_changed.connect(_on_layer_timing_changed)
	layer_controls.add_child(layer_repeat_count)
	layer_controls.add_child(_small_label("Repeat gap"))
	layer_repeat_interval = _layer_spin(0.0, 3600.0, 0.05)
	layer_repeat_interval.value_changed.connect(_on_layer_timing_changed)
	layer_controls.add_child(layer_repeat_interval)
	layer_controls.add_child(_small_label("Offset XYZ"))
	for axis in 3:
		var offset_spin := _layer_spin(-1000.0, 1000.0, 0.05)
		offset_spin.custom_minimum_size.x = 58
		layer_offset.append(offset_spin)
		offset_spin.value_changed.connect(_on_layer_timing_changed)
		layer_controls.add_child(offset_spin)
	layer_controls.add_child(_small_label("Rotation ° XYZ"))
	for axis in 3:
		var rotation_spin := _layer_spin(-3600.0, 3600.0, 1.0)
		rotation_spin.custom_minimum_size.x = 58
		layer_rotation.append(rotation_spin)
		rotation_spin.value_changed.connect(_on_layer_timing_changed)
		layer_controls.add_child(rotation_spin)
	layer_controls.add_child(_small_label("Anchor"))
	layer_anchor = OptionButton.new()
	for anchor_name in ["origin", "start", "end"]:
		layer_anchor.add_item(anchor_name)
	layer_anchor.item_selected.connect(_on_layer_timing_changed)
	layer_controls.add_child(layer_anchor)
	var params_scroll := ScrollContainer.new()
	params_scroll.custom_minimum_size.y = 170
	params_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(params_scroll)
	params_box = VBoxContainer.new()
	params_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_scroll.add_child(params_box)
	status_label = Label.new()
	status_label.text = "Choose an effect or recipe."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dock.add_child(status_label)
	save_dialog = FileDialog.new()
	save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	save_dialog.add_filter("*.json", "JSON recipe")
	save_dialog.file_selected.connect(_save_recipe_to_path)
	dock.add_child(save_dialog)
	open_dialog = FileDialog.new()
	open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	open_dialog.access = FileDialog.ACCESS_FILESYSTEM
	open_dialog.add_filter("*.json", "JSON recipe")
	open_dialog.file_selected.connect(_load_recipe_from_path)
	dock.add_child(open_dialog)
	scene_path_dialog = FileDialog.new()
	scene_path_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	scene_path_dialog.access = FileDialog.ACCESS_RESOURCES
	scene_path_dialog.add_filter("*.tscn,*.scn", "Godot PackedScene")
	scene_path_dialog.file_selected.connect(_on_scene_path_selected)
	dock.add_child(scene_path_dialog)
	_build_randomizer_dialog()


func _build_randomizer_dialog() -> void:
	randomizer_dialog = Window.new()
	randomizer_dialog.title = "VFX Forge — Layer Randomizer"
	randomizer_dialog.unresizable = false
	randomizer_dialog.min_size = Vector2i(480, 440)
	randomizer_dialog.size = Vector2i(500, 480)
	randomizer_dialog.close_requested.connect(_close_randomizer_dialog)
	dock.add_child(randomizer_dialog)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	randomizer_dialog.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var heading := Label.new()
	heading.text = "Layer Randomizer"
	heading.add_theme_font_size_override("font_size", 18)
	column.add_child(heading)
	randomizer_summary = Label.new()
	randomizer_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(randomizer_summary)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	grid.add_child(_small_label("Target"))
	randomizer_target = OptionButton.new()
	randomizer_target.add_item("Selected layer")
	randomizer_target.add_item("All layers")
	randomizer_target.item_selected.connect(_on_randomizer_target_changed)
	grid.add_child(randomizer_target)
	grid.add_child(_small_label("Mode"))
	randomizer_mode = OptionButton.new()
	randomizer_mode.add_item("Shape (effect parameters)")
	randomizer_mode.add_item("Position (offset, rotation, start)")
	randomizer_mode.add_item("Overall (shape + position)")
	randomizer_mode.item_selected.connect(_on_randomizer_mode_changed)
	grid.add_child(randomizer_mode)
	grid.add_child(_small_label("Strength"))
	var strength_row := HBoxContainer.new()
	strength_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(strength_row)
	randomizer_strength = HSlider.new()
	randomizer_strength.min_value = 0.0
	randomizer_strength.max_value = 100.0
	randomizer_strength.step = 5.0
	randomizer_strength.value = 65.0
	randomizer_strength.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	randomizer_strength.value_changed.connect(_on_randomizer_strength_changed)
	strength_row.add_child(randomizer_strength)
	randomizer_strength_label = Label.new()
	randomizer_strength_label.custom_minimum_size.x = 42
	randomizer_strength_label.text = "65%"
	strength_row.add_child(randomizer_strength_label)
	grid.add_child(_small_label("Position spread"))
	randomizer_spread = SpinBox.new()
	randomizer_spread.min_value = 0.0
	randomizer_spread.max_value = 50.0
	randomizer_spread.step = 0.5
	randomizer_spread.value = 6.0
	randomizer_spread.suffix = " m"
	randomizer_spread.tooltip_text = "Maximum horizontal radius. All layers are placed in symmetric pairs, so the composition centre stays fixed."
	randomizer_spread.value_changed.connect(_on_randomizer_spread_changed)
	grid.add_child(randomizer_spread)
	grid.add_child(_small_label("Start time spread"))
	randomizer_time_spread = SpinBox.new()
	randomizer_time_spread.min_value = 0.0
	randomizer_time_spread.max_value = 60.0
	randomizer_time_spread.step = 0.1
	randomizer_time_spread.value = 3.0
	randomizer_time_spread.suffix = " s"
	randomizer_time_spread.tooltip_text = "Layers are staggered from the earliest start time up to this spread."
	randomizer_time_spread.value_changed.connect(_on_randomizer_time_spread_changed)
	grid.add_child(randomizer_time_spread)
	grid.add_child(_small_label("Seed"))
	var seed_row := HBoxContainer.new()
	seed_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(seed_row)
	randomizer_seed = SpinBox.new()
	randomizer_seed.min_value = 1.0
	randomizer_seed.max_value = 2147483647.0
	randomizer_seed.step = 1.0
	randomizer_seed.rounded = true
	randomizer_seed.value = 1.0
	randomizer_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	randomizer_seed.value_changed.connect(_on_randomizer_seed_changed)
	seed_row.add_child(randomizer_seed)
	var new_seed_button := Button.new()
	new_seed_button.text = "New seed"
	new_seed_button.pressed.connect(_new_randomizer_seed)
	seed_row.add_child(new_seed_button)
	randomizer_hint = Label.new()
	randomizer_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	randomizer_hint.custom_minimum_size.y = 42
	column.add_child(randomizer_hint)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	var randomize_button := Button.new()
	randomize_button.text = "Randomize"
	randomize_button.pressed.connect(_apply_randomizer.bind(false))
	buttons.add_child(randomize_button)
	var reroll_button := Button.new()
	reroll_button.text = "Re-roll"
	reroll_button.pressed.connect(_apply_randomizer.bind(true))
	buttons.add_child(reroll_button)
	randomizer_undo_button = Button.new()
	randomizer_undo_button.text = "Undo"
	randomizer_undo_button.disabled = true
	randomizer_undo_button.pressed.connect(_undo_randomize)
	buttons.add_child(randomizer_undo_button)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(_close_randomizer_dialog)
	buttons.add_child(close_button)
	randomizer_dialog.hide()


func _open_randomizer_dialog() -> void:
	if composition_draft.is_empty():
		status_label.text = "Add composition layers before using the randomizer."
		return
	_sync_randomizer_controls()
	randomizer_dialog.popup_centered(Vector2i(520, 500))


func _close_randomizer_dialog() -> void:
	if is_instance_valid(randomizer_dialog):
		randomizer_dialog.hide()


func _sync_randomizer_controls() -> void:
	randomizer_target.clear()
	randomizer_target.add_item("Selected layer")
	randomizer_target.add_item("All layers (%d)" % composition_draft.layers.size())
	randomizer_target.select(1 if randomizer_target_all else 0)
	randomizer_mode.select(clampi(randomizer_mode_value, 0, 2))
	randomizer_strength.value = randomizer_strength_value * 100.0
	randomizer_strength_label.text = "%d%%" % int(round(randomizer_strength.value))
	randomizer_spread.value = randomizer_spread_value
	randomizer_time_spread.value = randomizer_time_spread_value
	randomizer_seed.value = float(randomizer_seed_value)
	randomizer_undo_button.disabled = _randomize_backup.is_empty()
	_update_randomizer_mode_controls()
	_refresh_randomizer_summary()


func _on_randomizer_target_changed(index: int) -> void:
	randomizer_target_all = index == 1
	_refresh_randomizer_summary()


func _on_randomizer_mode_changed(index: int) -> void:
	randomizer_mode_value = clampi(index, 0, 2)
	_update_randomizer_mode_controls()


func _on_randomizer_strength_changed(value: float) -> void:
	randomizer_strength_value = clampf(value / 100.0, 0.0, 1.0)
	randomizer_strength_label.text = "%d%%" % int(round(value))


func _on_randomizer_spread_changed(value: float) -> void:
	randomizer_spread_value = maxf(value, 0.0)


func _on_randomizer_time_spread_changed(value: float) -> void:
	randomizer_time_spread_value = maxf(value, 0.0)


func _on_randomizer_seed_changed(value: float) -> void:
	randomizer_seed_value = int(value)


func _new_randomizer_seed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	randomizer_seed_value = rng.randi_range(1, 2147483646)
	if is_instance_valid(randomizer_seed):
		randomizer_seed.value = float(randomizer_seed_value)


func _update_randomizer_mode_controls() -> void:
	if not is_instance_valid(randomizer_hint):
		return
	var shape_only := randomizer_mode_value == RANDOMIZER.Mode.SHAPE
	randomizer_spread.editable = not shape_only
	randomizer_time_spread.editable = not shape_only
	if shape_only:
		randomizer_hint.text = "Shape jitters the effect recipe only: color, size, counts and arc direction. Layer offset, rotation and start time stay unchanged."
	elif randomizer_mode_value == RANDOMIZER.Mode.POSITION:
		randomizer_hint.text = "Position scatters offset, rotation and start time. All layers are placed in symmetric pairs, so the horizontal centre stays fixed."
	else:
		randomizer_hint.text = "Overall randomizes both the effect recipe and the layer position/timing. All layers keep the composition centre fixed while spreading out to the requested radius."


func _refresh_randomizer_summary() -> void:
	if not is_instance_valid(randomizer_summary):
		return
	if randomizer_target_all:
		randomizer_summary.text = "Target: all %d layer(s)." % composition_draft.get("layers", []).size()
		return
	if selected_layer_index >= 0 and selected_layer_index < composition_draft.get("layers", []).size():
		var layer: Dictionary = composition_draft.layers[selected_layer_index]
		var nested: Dictionary = layer.get("recipe", {})
		randomizer_summary.text = "Target: layer %d — %s · start %.2fs" % [
			selected_layer_index + 1,
			str(nested.get("type", "?")),
			float(layer.get("start_time", 0.0)),
		]
	else:
		randomizer_summary.text = "No composition layer selected. Select a layer or switch Target to All layers."


func _apply_randomizer(new_seed: bool) -> void:
	if composition_draft.is_empty():
		status_label.text = "No composition to randomize."
		return
	if new_seed:
		_new_randomizer_seed()
	randomizer_mode_value = randomizer_mode.selected
	randomizer_target_all = randomizer_target.selected == 1
	randomizer_strength_value = clampf(randomizer_strength.value / 100.0, 0.0, 1.0)
	randomizer_spread_value = maxf(randomizer_spread.value, 0.0)
	randomizer_time_spread_value = maxf(randomizer_time_spread.value, 0.0)
	randomizer_seed_value = int(randomizer_seed.value)
	var indices: Array[int] = []
	if randomizer_target_all:
		for index in composition_draft.layers.size():
			indices.append(index)
	elif selected_layer_index >= 0 and selected_layer_index < composition_draft.layers.size():
		indices.append(selected_layer_index)
	if indices.is_empty():
		status_label.text = "Select a composition layer first, or switch Target to All layers."
		return
	_randomize_backup = composition_draft.duplicate(true)
	_randomize_backup_layer = selected_layer_index
	RANDOMIZER.randomize_layers(
		composition_draft,
		indices,
		randomizer_mode_value,
		randomizer_strength_value,
		randomizer_spread_value,
		randomizer_time_spread_value,
		randomizer_seed_value,
		randomizer_target_all
	)
	selected_recipe_path = ""
	if selected_layer_index < 0:
		selected_layer_index = indices[0]
	_refresh_composition_layers()
	if selected_layer_index >= 0 and selected_layer_index < composition_draft.layers.size():
		_on_composition_layer_selected(selected_layer_index)
	_update_preview()
	randomizer_undo_button.disabled = false
	_refresh_randomizer_summary()
	status_label.text = "Randomized %d layer(s) · %s · seed %d." % [
		indices.size(),
		_randomizer_mode_name(randomizer_mode_value),
		randomizer_seed_value,
	]


func _undo_randomize() -> void:
	if _randomize_backup.is_empty():
		return
	composition_draft = _randomize_backup.duplicate(true)
	_randomize_backup.clear()
	selected_layer_index = clampi(_randomize_backup_layer, -1, composition_draft.layers.size() - 1)
	_randomize_backup_layer = -1
	selected_recipe_path = ""
	_refresh_composition_layers()
	if selected_layer_index >= 0 and selected_layer_index < composition_draft.layers.size():
		_on_composition_layer_selected(selected_layer_index)
	else:
		selected_spec = {}
		selected_recipe = composition_draft
		_build_parameter_editor()
	_update_preview()
	randomizer_undo_button.disabled = true
	_refresh_randomizer_summary()
	status_label.text = "Restored the composition before the last randomization."


func _clear_randomize_backup() -> void:
	if _randomize_backup.is_empty():
		return
	_randomize_backup.clear()
	_randomize_backup_layer = -1
	if is_instance_valid(randomizer_undo_button):
		randomizer_undo_button.disabled = true


func _randomizer_mode_name(mode: int) -> String:
	match mode:
		RANDOMIZER.Mode.SHAPE:
			return "shape"
		RANDOMIZER.Mode.POSITION:
			return "position"
		_:
			return "overall"


func _add_preview_environment() -> void:
	preview_camera = Camera3D.new()
	preview_camera.keep_aspect = Camera3D.KEEP_WIDTH
	preview_camera.fov = 55.0
	preview_root.add_child(preview_camera)
	preview_camera.current = true
	_frame_preview()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	preview_root.add_child(light)
	var fill := OmniLight3D.new()
	fill.position = Vector3(2, 2, 2)
	fill.light_energy = 0.7
	preview_root.add_child(fill)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.07, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.72)
	env.ambient_light_energy = 0.8
	environment.environment = env
	preview_root.add_child(environment)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor.mesh = plane
	floor.position.y = -0.1
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.14, 0.18)
	material.roughness = 0.92
	floor.material_override = material
	preview_root.add_child(floor)


func refresh_catalog() -> void:
	if not is_instance_valid(effects_list):
		return
	effect_specs = CATALOG.discover_specs()
	_refresh_effect_list()
	_refresh_recipes()
	status_label.text = "Found %d effect type(s)." % effect_specs.size()


func _on_effect_filter_changed(text: String) -> void:
	effect_filter_text = text.strip_edges().to_lower()
	_refresh_effect_list()


func _refresh_effect_list() -> void:
	if not is_instance_valid(effects_list):
		return
	effects_list.clear()
	for index in effect_specs.size():
		var spec: Dictionary = effect_specs[index]
		var label := str(spec.get("label", spec.get("id", "Effect")))
		var effect_id := str(spec.get("id", ""))
		if not effect_filter_text.is_empty() and not (label + " " + effect_id).to_lower().contains(effect_filter_text):
			continue
		effects_list.add_item(label)
		var item_index := effects_list.item_count - 1
		effects_list.set_item_metadata(item_index, index)
		effects_list.set_item_tooltip(item_index, "%s\nID: %s" % [label, effect_id])
		if not selected_spec.is_empty() and str(selected_spec.get("id", "")) == effect_id:
			effects_list.select(item_index)


func _refresh_recipes() -> void:
	recipes_list.clear()
	for path in CATALOG.discover_recipes():
		recipes_list.add_item(path.get_file())
		var item_index := recipes_list.item_count - 1
		recipes_list.set_item_metadata(item_index, path)
		recipes_list.set_item_tooltip(item_index, path.trim_prefix("res://"))


func _on_effect_selected(index: int) -> void:
	if index < 0 or index >= effects_list.item_count:
		return
	var spec_index := index
	var metadata: Variant = effects_list.get_item_metadata(index)
	if metadata != null:
		spec_index = int(metadata)
	if spec_index < 0 or spec_index >= effect_specs.size():
		return
	selected_spec = effect_specs[spec_index]
	selected_layer_index = -1
	if is_instance_valid(composition_layers):
		composition_layers.deselect_all()
	if composition_draft.is_empty():
		selected_recipe_path = ""
	selected_recipe = CATALOG.make_default_recipe(selected_spec)
	_build_parameter_editor()
	_update_preview()
	status_label.text = "Editing defaults for %s." % selected_spec.get("label", selected_spec.get("id", "effect"))
	_refresh_randomizer_summary()


func _on_recipe_selected(index: int) -> void:
	var path := str(recipes_list.get_item_metadata(index))
	_load_recipe_from_path(path)


func _load_recipe_from_path(path: String) -> void:
	_clear_randomize_backup()
	var result: Dictionary = CATALOG.read_recipe(path)
	if not result.get("ok", false):
		status_label.text = str(result.get("error", "Could not open recipe."))
		return
	selected_recipe = result.recipe
	selected_recipe_path = path
	if str(result.recipe.type) == "composition":
		composition_draft = result.recipe.duplicate(true)
		selected_layer_index = -1
		_refresh_composition_layers()
		if not composition_draft.layers.is_empty():
			_on_composition_layer_selected(0)
		else:
			selected_spec = {}
			_build_parameter_editor()
		_update_preview()
		_refresh_randomizer_summary()
		status_label.text = "Opened composition with %d layer(s). Select a row to edit it, or select an effect and Add Layer." % result.recipe.layers.size()
		return
	composition_draft.clear()
	_close_randomizer_dialog()
	selected_layer_index = -1
	_refresh_composition_layers()
	_refresh_randomizer_summary()
	var spec := CATALOG.find_spec(str(result.recipe.type))
	if spec.is_empty():
		status_label.text = "No effect description found for type '%s'." % result.recipe.type
		return
	selected_spec = spec
	_build_parameter_editor()
	_update_preview()
	status_label.text = "Opened %s." % path.get_file()


func _build_parameter_editor() -> void:
	_invalid_scene_path_edit = false
	for child in params_box.get_children():
		params_box.remove_child(child)
		child.queue_free()
	parameter_controls.clear()
	if selected_spec.is_empty():
		var summary := Label.new()
		if selected_layer_index >= 0 and selected_recipe.get("type") == "composition":
			summary.text = "Nested composition layer. Edit its scheduling above; nested contents are edited by opening their JSON separately."
		else:
			summary.text = "Select a composition layer to edit, or select an effect and Add Layer."
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		params_box.add_child(summary)
		return
	for definition in selected_spec.get("parameters", []):
		var row := HBoxContainer.new()
		params_box.add_child(row)
		var label := Label.new()
		label.text = str(definition.get("label", definition.get("key", "Parameter")))
		label.custom_minimum_size.x = 100
		row.add_child(label)
		var key := str(definition.get("key", ""))
		var kind := str(definition.get("type", "float"))
		var value = selected_recipe.params.get(key, definition.get("default"))
		if kind == "curve" or kind == "gradient":
			var editor := VBoxContainer.new()
			editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(editor)
			_build_point_editor(editor, key, kind, value)
			parameter_controls[key] = editor
		elif kind == "scene_path":
			var path_row := HBoxContainer.new()
			path_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var line := LineEdit.new()
			line.text = str(value)
			line.placeholder_text = "res://path/to/scene.tscn"
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.text_changed.connect(_on_scene_path_text_changed.bind(key))
			path_row.add_child(line)
			var pick_button := Button.new()
			pick_button.text = "Choose…"
			pick_button.pressed.connect(_pick_scene_path.bind(key))
			path_row.add_child(pick_button)
			row.add_child(path_row)
			parameter_controls[key] = line
		elif kind == "color":
			var picker := ColorPickerButton.new()
			picker.color = _as_color(value)
			picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			picker.color_changed.connect(_on_color_changed.bind(key))
			row.add_child(picker)
			parameter_controls[key] = picker
		elif kind == "vector3":
			var vector := _as_vector3(value)
			var components: Array[SpinBox] = []
			for axis in 3:
				var spin := _make_spin(definition, float(vector[axis]), false)
				spin.custom_minimum_size.x = 66
				spin.value_changed.connect(_on_vector_component_changed.bind(key, axis))
				row.add_child(spin)
				components.append(spin)
			parameter_controls[key] = components
		else:
			var spin := _make_spin(definition, float(value), kind == "int")
			spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			spin.value_changed.connect(_on_number_changed.bind(key, kind == "int"))
			row.add_child(spin)
			parameter_controls[key] = spin


func _build_point_editor(editor: VBoxContainer, key: String, kind: String, value: Variant) -> void:
	var points: Array = value.get("points", []) if value is Dictionary else []
	for index in points.size():
		var point: Dictionary = points[index]
		var point_row := HBoxContainer.new()
		editor.add_child(point_row)
		var position_key := "position" if kind == "gradient" else "x"
		var position_spin := _point_spin(float(point.get(position_key, 0.0)), 0.0, 1.0, 0.01)
		point_row.add_child(position_spin)
		position_spin.value_changed.connect(_on_point_position_changed.bind(key, index, position_key))
		if kind == "curve":
			var ordinate := _point_spin(float(point.get("y", 0.0)), -1.0, 1.0, 0.01)
			point_row.add_child(ordinate)
			ordinate.value_changed.connect(_on_curve_value_changed.bind(key, index))
		else:
			var color := ColorPickerButton.new()
			color.color = _as_color(point.get("color", [1, 1, 1, 1]))
			point_row.add_child(color)
			color.color_changed.connect(_on_gradient_color_changed.bind(key, index))
		var remove := Button.new()
		remove.text = "−"
		remove.disabled = points.size() <= 2
		remove.pressed.connect(_remove_point.bind(key, kind, index))
		point_row.add_child(remove)
	var add := Button.new()
	add.text = "Add point"
	add.disabled = points.size() >= 32
	add.pressed.connect(_add_point.bind(key, kind))
	editor.add_child(add)


func _point_spin(value: float, low: float, high: float, step: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = clampf(value, low, high)
	spin.custom_minimum_size.x = 78
	return spin


func _update_point_parameter(key: String, value: Dictionary) -> void:
	var position_key := "position" if value.points.size() > 0 and value.points[0].has("position") else "x"
	value.points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get(position_key, 0.0)) < float(b.get(position_key, 0.0)))
	selected_recipe.params[key] = value
	_mark_recipe_dirty()
	_commit_selected_layer_recipe()
	_build_parameter_editor()
	_update_preview()


func _on_point_position_changed(value: float, key: String, index: int, position_key: String) -> void:
	var curve: Dictionary = selected_recipe.params[key].duplicate(true)
	curve.points[index][position_key] = value
	_update_point_parameter(key, curve)


func _on_curve_value_changed(value: float, key: String, index: int) -> void:
	var curve: Dictionary = selected_recipe.params[key].duplicate(true)
	curve.points[index].y = value
	_update_point_parameter(key, curve)


func _on_gradient_color_changed(color: Color, key: String, index: int) -> void:
	var gradient: Dictionary = selected_recipe.params[key].duplicate(true)
	gradient.points[index].color = [color.r, color.g, color.b, color.a]
	_update_point_parameter(key, gradient)


func _add_point(key: String, kind: String) -> void:
	var value: Dictionary = selected_recipe.params[key].duplicate(true)
	var points: Array = value.points
	var last: Dictionary = points[-1]
	if kind == "curve":
		points.append({"x": minf(1.0, float(last.x) + 0.1), "y": float(last.y)})
	else:
		points.append({"position": minf(1.0, float(last.position) + 0.1), "color": last.color.duplicate()})
	_update_point_parameter(key, value)


func _remove_point(key: String, _kind: String, index: int) -> void:
	var value: Dictionary = selected_recipe.params[key].duplicate(true)
	value.points.remove_at(index)
	_update_point_parameter(key, value)


func _make_spin(definition: Dictionary, value: float, integer: bool) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = float(definition.get("min", -1000000.0))
	spin.max_value = float(definition.get("max", 1000000.0))
	spin.step = float(definition.get("step", 1.0 if integer else 0.01))
	spin.rounded = integer
	spin.value = clampf(value, spin.min_value, spin.max_value)
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spin


func _on_number_changed(value: float, key: String, integer: bool) -> void:
	selected_recipe.params[key] = int(value) if integer else value
	_mark_recipe_dirty()
	_commit_selected_layer_recipe()
	_update_preview()


func _on_vector_component_changed(value: float, key: String, axis: int) -> void:
	var current: Array = selected_recipe.params.get(key, [0.0, 0.0, 0.0])
	while current.size() < 3:
		current.append(0.0)
	current[axis] = value
	selected_recipe.params[key] = current
	_mark_recipe_dirty()
	_commit_selected_layer_recipe()
	_update_preview()


func _on_color_changed(color: Color, key: String) -> void:
	selected_recipe.params[key] = [color.r, color.g, color.b, color.a]
	_mark_recipe_dirty()
	_commit_selected_layer_recipe()
	_update_preview()


func _on_scene_path_text_changed(value: String, key: String) -> void:
	if not CATALOG.is_valid_scene_path(value):
		_invalid_scene_path_edit = true
		status_label.text = "Scene path must be an existing PackedScene inside this project (.tscn or .scn)."
		return
	_invalid_scene_path_edit = false
	selected_recipe.params[key] = value.replace("\\", "/").simplify_path()
	_mark_recipe_dirty()
	_commit_selected_layer_recipe()
	_update_preview()


func _pick_scene_path(key: String) -> void:
	_scene_path_key = key
	scene_path_dialog.current_dir = "res://"
	scene_path_dialog.popup_centered_ratio(0.7)


func _on_scene_path_selected(path: String) -> void:
	if not CATALOG.is_valid_scene_path(path):
		status_label.text = "Choose an existing PackedScene inside the current project (.tscn or .scn)."
		return
	var normalized := path.replace("\\", "/").simplify_path()
	_invalid_scene_path_edit = false
	selected_recipe.params[_scene_path_key] = normalized
	_mark_recipe_dirty()
	_commit_selected_layer_recipe()
	_build_parameter_editor()
	_update_preview()
	status_label.text = "Selected %s." % normalized


func _on_composition_layer_clicked(index: int) -> void:
	_on_composition_layer_selected(index)
	if selected_layer_index == index:
		_update_preview()


func _on_composition_layer_selected(index: int) -> void:
	if composition_draft.is_empty() or index < 0 or index >= composition_draft.layers.size():
		return
	selected_layer_index = index
	var layer: Dictionary = composition_draft.layers[index]
	var nested: Dictionary = layer.recipe.duplicate(true)
	selected_recipe = nested
	selected_spec = CATALOG.find_spec(str(nested.get("type", ""))) if str(nested.get("type", "")) != "composition" else {}
	_set_layer_controls(layer)
	_build_parameter_editor()
	status_label.text = "Editing layer %d (%s)." % [index + 1, str(nested.get("type", "composition"))]
	_refresh_randomizer_summary()


func _refresh_composition_layers() -> void:
	if not is_instance_valid(composition_layers):
		return
	composition_layers.clear()
	if composition_draft.is_empty():
		return
	for index in composition_draft.layers.size():
		var layer: Dictionary = composition_draft.layers[index]
		var nested: Dictionary = layer.get("recipe", {})
		composition_layers.add_item("%02d  %s  @ %.2fs" % [index + 1, str(nested.get("type", "?")), float(layer.get("start_time", 0.0))])
		composition_layers.set_item_metadata(index, index)
	if selected_layer_index >= 0 and selected_layer_index < composition_layers.item_count:
		composition_layers.select(selected_layer_index)


func _set_layer_controls(layer: Dictionary) -> void:
	_updating_layer_controls = true
	layer_start.value = float(layer.get("start_time", 0.0))
	layer_repeat_count.value = float(layer.get("repeat_count", 1))
	layer_repeat_interval.value = float(layer.get("repeat_interval", 0.0))
	var offset = layer.get("offset", [0, 0, 0])
	for axis in 3:
		layer_offset[axis].value = float(offset[axis]) if offset is Array and offset.size() > axis else 0.0
	var rotation = layer.get("rotation", [0, 0, 0])
	for axis in 3:
		layer_rotation[axis].value = float(rotation[axis]) if rotation is Array and rotation.size() > axis else 0.0
	var anchor := str(layer.get("anchor", "origin"))
	layer_anchor.select(maxi(0, ["origin", "start", "end"].find(anchor)))
	_updating_layer_controls = false


func _on_layer_timing_changed(_value: Variant = null) -> void:
	if _updating_layer_controls or composition_draft.is_empty() or selected_layer_index < 0:
		return
	if selected_layer_index >= composition_draft.layers.size():
		return
	_clear_randomize_backup()
	var timing := {
		"start_time": layer_start.value,
		"repeat_count": int(layer_repeat_count.value),
		"repeat_interval": layer_repeat_interval.value,
		"offset": [layer_offset[0].value, layer_offset[1].value, layer_offset[2].value],
		"rotation": [layer_rotation[0].value, layer_rotation[1].value, layer_rotation[2].value],
		"anchor": layer_anchor.get_item_text(layer_anchor.selected),
	}
	COMPOSITION_DOCUMENT.set_layer_timing(composition_draft, selected_layer_index, timing)
	selected_recipe_path = ""
	_refresh_composition_layers()
	_update_preview()


func _commit_selected_layer_recipe() -> void:
	if composition_draft.is_empty() or selected_layer_index < 0 or selected_layer_index >= composition_draft.layers.size():
		return
	COMPOSITION_DOCUMENT.set_layer_recipe(composition_draft, selected_layer_index, selected_recipe)
	selected_recipe_path = ""
	_refresh_composition_layers()


func _mark_recipe_dirty() -> void:
	selected_recipe_path = ""
	_clear_randomize_backup()


func _preview_target_is_composition() -> bool:
	return not composition_draft.is_empty() and selected_layer_index >= 0


func _update_preview() -> void:
	if is_instance_valid(preview_effect):
		if preview_effect.has_method("stop"):
			preview_effect.call("stop")
		preview_root.remove_child(preview_effect)
		preview_effect.queue_free()
	var recipe: Dictionary = composition_draft if _preview_target_is_composition() else selected_recipe
	if str(recipe.get("type", "")) == "composition":
		_editor_composition_script = _make_editor_preview_script(COMPOSITION_PLAYER)
		if _editor_composition_script == null:
			status_label.text = "Could not build the composition preview script."
			return
		preview_effect = Node3D.new()
		preview_effect.name = "CompositionPreview"
		preview_effect.set_script(_editor_composition_script)
		preview_root.add_child(preview_effect)
		preview_effect.set("editor_scripts", _build_composition_editor_scripts(recipe))
		preview_effect.call("setup", recipe.duplicate(true))
		_frame_composition_preview(recipe)
		return
	if selected_spec.is_empty():
		return
	var script_path := str(selected_spec.get("script", ""))
	var script_resource := _make_editor_preview_script(script_path)
	if script_resource == null:
		status_label.text = "Could not build an editor preview for: %s" % script_path
		return
	preview_effect = Node3D.new()
	preview_effect.set_script(script_resource)
	preview_effect.name = "EffectPreview"
	preview_root.add_child(preview_effect)
	if preview_effect.has_method("setup"):
		preview_effect.call("setup", selected_recipe.duplicate(true))
		_frame_preview()
	else:
		status_label.text = "Effect script must implement setup(recipe: Dictionary)."



func _preview_scale(params: Dictionary, preview_meta: Dictionary) -> float:
	var scale_param := str(preview_meta.get("scale_param", ""))
	if scale_param.is_empty():
		return 1.0
	return maxf(float(params.get(scale_param, 1.0)), 0.05)


func _frame_preview() -> void:
	var params: Dictionary = selected_recipe.get("params", {})
	var preview_meta_value: Variant = selected_spec.get("preview", {})
	var preview_meta: Dictionary = preview_meta_value if preview_meta_value is Dictionary else {}
	var preview_scale := _preview_scale(params, preview_meta)
	var target := Vector3.ZERO
	var radius := float(preview_meta.get("radius", params.get("radius", 3.6))) * preview_scale
	if params.has("start") and params.has("end"):
		var start := _as_vector3(params.get("start"))
		var end := _as_vector3(params.get("end"))
		target = (start + end) * 0.5
		var arc_margin := clampf(float(params.get("jaggedness", 0.26)) * 2.0, 0.45, 6.0)
		radius = start.distance_to(end) * 0.5 + arc_margin
	else:
		var height := float(preview_meta.get("height", params.get("height", 1.25))) * preview_scale
		if preview_meta.has("center_y"):
			target.y = float(preview_meta.center_y) * preview_scale
		else:
			target.y = height * 0.35
		radius = maxf(radius, height)

	var size := Vector2(preview_viewport.size)
	var aspect := size.x / maxf(size.y, 1.0)
	var horizontal_half_fov := deg_to_rad(preview_camera.fov * 0.5)
	var vertical_half_fov := atan(tan(horizontal_half_fov) / maxf(aspect, 0.01))
	var distance := maxf(3.0, radius * 1.12 / sin(minf(horizontal_half_fov, vertical_half_fov)))
	var eye := target + Vector3(0.0, 0.64, 1.0).normalized() * distance
	preview_camera.look_at_from_position(eye, target)


func _build_composition_editor_scripts(recipe: Dictionary) -> Dictionary:
	var scripts: Dictionary = {"composition": _editor_composition_script}
	for layer_value in recipe.get("layers", []):
		if not (layer_value is Dictionary) or not (layer_value.get("recipe") is Dictionary):
			continue
		var nested: Dictionary = layer_value.recipe
		var kind := str(nested.get("type", ""))
		if kind == "composition":
			scripts.merge(_build_composition_editor_scripts(nested), true)
		elif not scripts.has(kind):
			var spec := CATALOG.find_spec(kind)
			if not spec.is_empty():
				var effect_script: GDScript = _make_editor_preview_script(str(spec.script))
				if effect_script != null:
					scripts[kind] = effect_script
	return scripts


func _frame_composition_preview(recipe: Dictionary) -> void:
	var extent := 3.0
	var target := Vector3.ZERO
	for layer_value in recipe.get("layers", []):
		if not (layer_value is Dictionary):
			continue
		var offset := _as_vector3(layer_value.get("offset", [0, 0, 0]))
		var nested: Dictionary = layer_value.get("recipe", {})
		var params: Dictionary = nested.get("params", {})
		var layer_center := offset
		var reach := float(params.get("radius", 0.0))
		if params.has("start") and params.has("end"):
			reach = maxf(reach, _as_vector3(params.start).distance_to(_as_vector3(params.end)) * 0.5)
		var spec := CATALOG.find_spec(str(nested.get("type", "")))
		var preview_meta_value: Variant = spec.get("preview", {}) if not spec.is_empty() else {}
		var preview_meta: Dictionary = preview_meta_value if preview_meta_value is Dictionary else {}
		if not preview_meta.is_empty():
			var preview_scale := _preview_scale(params, preview_meta)
			reach = maxf(reach, maxf(float(preview_meta.get("radius", 0.0)), float(preview_meta.get("height", 0.0))) * preview_scale)
			layer_center.y += float(preview_meta.get("center_y", 0.0)) * preview_scale
			extent = maxf(extent, maxf(offset.length(), layer_center.length()) + reach)
		else:
			extent = maxf(extent, offset.length() + reach)
		target += layer_center
	if not recipe.get("layers", []).is_empty():
		target /= float(recipe.layers.size())
	var size := Vector2(preview_viewport.size)
	var aspect := size.x / maxf(size.y, 1.0)
	var horizontal_half_fov := deg_to_rad(preview_camera.fov * 0.5)
	var vertical_half_fov := atan(tan(horizontal_half_fov) / maxf(aspect, 0.01))
	var distance := maxf(5.0, extent * 1.18 / sin(minf(horizontal_half_fov, vertical_half_fov)))
	var eye := target + Vector3(0.0, 0.64, 1.0).normalized() * distance
	preview_camera.look_at_from_position(eye, target)

func _play_preview() -> void:
	_update_preview()
	if is_instance_valid(preview_effect) and preview_effect.has_method("play"):
		preview_effect.call("play")


func _save_recipe_dialog() -> void:
	var is_composition := not composition_draft.is_empty()
	if selected_spec.is_empty() and not is_composition:
		status_label.text = "Choose an effect before saving a recipe."
		return
	save_dialog.current_dir = ProjectSettings.globalize_path("res://addons/vfx_forge/recipes")
	save_dialog.current_file = "%s_variant.json" % ("composition" if is_composition else str(selected_spec.get("id", "effect")))
	save_dialog.popup_centered_ratio(0.65)


func _save_recipe_to_path(path: String) -> void:
	if _invalid_scene_path_edit:
		status_label.text = "Fix the PackedScene path before saving."
		return
	var safe_path := CATALOG.validate_save_path(path)
	if safe_path.is_empty():
		status_label.text = "Choose a JSON file path outside the add-on's protected effects directory."
		return
	var recipe: Dictionary
	if not composition_draft.is_empty():
		recipe = composition_draft.duplicate(true)
		var composition_error := CATALOG.validate_composition(recipe)
		if not composition_error.is_empty():
			status_label.text = composition_error
			return
	else:
		recipe = {"version": 1, "type": str(selected_spec.get("id", "")), "params": selected_recipe.params.duplicate(true)}
		var recipe_error := CATALOG.validate_effect_recipe(recipe)
		if not recipe_error.is_empty():
			status_label.text = recipe_error
			return
	var error := CATALOG.write_recipe(safe_path, recipe)
	if error != OK:
		status_label.text = "Could not save recipe (error %d)." % error
		return
	if composition_draft.is_empty():
		selected_recipe = recipe
	else:
		composition_draft = recipe.duplicate(true)
	selected_recipe_path = safe_path
	_refresh_recipes()
	status_label.text = "Saved %s." % safe_path.get_file()


func _open_recipe_dialog() -> void:
	open_dialog.current_dir = ProjectSettings.globalize_path("res://addons/vfx_forge/recipes")
	open_dialog.popup_centered_ratio(0.65)


func _add_to_scene() -> void:
	if selected_spec.is_empty() and str(selected_recipe.get("type", "")) != "composition":
		status_label.text = "Choose an effect before adding it to the scene."
		return
	if selected_recipe_path.is_empty():
		status_label.text = "Save this variant as JSON first so the scene node has a portable recipe path."
		return
	var runtime_path := _runtime_recipe_path(selected_recipe_path)
	if runtime_path.is_empty():
		status_label.text = "This recipe is outside the current project. Copy or save it inside the project, then reopen it before adding it to the scene."
		return
	var root := get_editor_interface().get_edited_scene_root()
	if root == null or not (root is Node3D):
		status_label.text = "Open a 3D scene before adding an effect."
		return
	var instance := Node3D.new()
	var recipe_type := str(selected_recipe.get("type", selected_spec.get("id", "VFX")))
	instance.name = "%sEffect" % recipe_type.capitalize()
	instance.set_script(RUNTIME_SCRIPT)
	instance.set("recipe_path", runtime_path)
	instance.set("play_on_ready", true)
	var params: Dictionary = selected_recipe.get("params", {})
	instance.set("start", _as_vector3(params.get("start", [0, 0, 0])))
	instance.set("end", _as_vector3(params.get("end", [0, 2, 0])))
	get_editor_interface().get_selection().clear()
	get_undo_redo().create_action("Add VFX Forge Effect")
	get_undo_redo().add_do_method(root, "add_child", instance, true)
	get_undo_redo().add_do_method(instance, "set_owner", root)
	get_undo_redo().add_undo_method(root, "remove_child", instance)
	get_undo_redo().commit_action()
	get_editor_interface().get_selection().add_node(instance)
	status_label.text = "Added a saveable VFX Forge node. Save the edited scene to keep it."


func _add_current_as_layer() -> void:
	if selected_spec.is_empty():
		status_label.text = "Select an effect type or single-effect recipe first."
		return
	_clear_randomize_backup()
	var nested: Dictionary = {"version": 1, "type": str(selected_spec.get("id", "")), "params": selected_recipe.get("params", {}).duplicate(true)}
	var layer := {
		"start_time": layer_start.value,
		"offset": [layer_offset[0].value, layer_offset[1].value, layer_offset[2].value],
		"rotation": [layer_rotation[0].value, layer_rotation[1].value, layer_rotation[2].value],
		"anchor": layer_anchor.get_item_text(layer_anchor.selected),
		"repeat_count": int(layer_repeat_count.value),
		"repeat_interval": layer_repeat_interval.value,
		"recipe": nested,
	}
	if composition_draft.is_empty():
		composition_draft = {"version": 1, "type": "composition", "layers": []}
	COMPOSITION_DOCUMENT.add_layer(composition_draft, layer)
	selected_recipe_path = ""
	selected_layer_index = composition_draft.layers.size() - 1
	_refresh_composition_layers()
	_on_composition_layer_selected(selected_layer_index)
	_update_preview()
	status_label.text = "Added layer %d. Save variant to write the composition JSON." % composition_draft.layers.size()


func _remove_selected_layer() -> void:
	if composition_draft.is_empty() or selected_layer_index < 0:
		return
	_clear_randomize_backup()
	selected_layer_index = COMPOSITION_DOCUMENT.remove_layer(composition_draft, selected_layer_index)
	selected_recipe_path = ""
	_refresh_composition_layers()
	if selected_layer_index >= 0:
		_on_composition_layer_selected(selected_layer_index)
	else:
		selected_recipe = composition_draft
		selected_spec = {}
		_build_parameter_editor()
	_update_preview()
	_refresh_randomizer_summary()
	status_label.text = "Removed a layer."


func _move_selected_layer_up() -> void:
	_move_selected_layer(-1)


func _move_selected_layer_down() -> void:
	_move_selected_layer(1)


func _move_selected_layer(direction: int) -> void:
	if composition_draft.is_empty() or selected_layer_index < 0:
		return
	var target := selected_layer_index + direction
	if target < 0 or target >= composition_draft.layers.size():
		return
	_clear_randomize_backup()
	selected_layer_index = COMPOSITION_DOCUMENT.move_layer(composition_draft, selected_layer_index, direction)
	selected_recipe_path = ""
	_refresh_composition_layers()
	_on_composition_layer_selected(target)
	_update_preview()


func _small_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	return label


func _layer_spin(minimum: float, maximum: float, step: float, integer: bool = false) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.rounded = integer
	spin.value = 1.0 if integer else 0.0
	return spin


func _runtime_recipe_path(path: String) -> String:
	var absolute := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
	absolute = absolute.replace("\\", "/").simplify_path()
	var project_dir := ProjectSettings.globalize_path("res://").replace("\\", "/").simplify_path().trim_suffix("/")
	var comparison_path := absolute
	var comparison_root := project_dir
	if OS.has_feature("windows"):
		comparison_path = comparison_path.to_lower()
		comparison_root = comparison_root.to_lower()
	if comparison_path.begins_with(comparison_root + "/"):
		return "res://" + absolute.substr(project_dir.length() + 1)
	return ""


func _add_button(parent: Node, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)


func _as_color(value: Variant) -> Color:
	if value is Array and value.size() >= 3:
		return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3]) if value.size() > 3 else 1.0)
	return value if value is Color else Color.WHITE


func _as_vector3(value: Variant) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	if value is Vector3:
		return value
	return Vector3.ZERO


func _make_editor_preview_script(script_path: String) -> GDScript:
	if not FileAccess.file_exists(script_path):
		return null
	var source_code := FileAccess.get_file_as_string(script_path)
	if source_code.is_empty():
		return null
	var expression := RegEx.new()
	if expression.compile("preload\\(\\\"([^\\\"]+)\\\"\\)") != OK:
		return null
	var matches := expression.search_all(source_code)
	for index in range(matches.size() - 1, -1, -1):
		var match_result: RegExMatch = matches[index]
		var reference := match_result.get_string(1)
		if not reference.begins_with("res://"):
			var absolute_reference := script_path.get_base_dir().path_join(reference).simplify_path()
			var replacement := "preload(\"%s\")" % absolute_reference
			source_code = source_code.substr(0, match_result.get_start()) + replacement + source_code.substr(match_result.get_end())
	var tool_script := GDScript.new()
	var tool_prefix := ""
	if not source_code.strip_edges().begins_with("@tool"):
		# Script annotations such as @icon must stay before @tool.
		if source_code.strip_edges().begins_with("@icon("):
			var annotation_end := source_code.find("\n")
			if annotation_end >= 0:
				source_code = source_code.substr(0, annotation_end + 1) + "@tool\n" + source_code.substr(annotation_end + 1)
			else:
				tool_prefix = "@tool\n"
		else:
			tool_prefix = "@tool\n"
	tool_script.source_code = tool_prefix + source_code
	if tool_script.reload() != OK:
		push_error("VFX Forge could not compile an editor preview script: %s" % script_path)
		return null
	return tool_script
