extends VBoxContainer

signal adjusted

const DEPTHS := [-0.5, 0.0, 0.5]
const X_TOLERANCE := 3.5
const Y_TOLERANCE := 6.0

var dial := Control.new()
var slider := HSlider.new()
var depth := Button.new()
var ink: Color
var angle := 0.0
var plane := 0
var mounting := 0.0
var phase := 0.0
var dragging := false
var previous := 0.0


func setup(title: String, color: Color, offset: float, rotation_offset: float) -> void:
	ink = color
	mounting = offset
	phase = rotation_offset
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 3)
	var label := Label.new()
	label.text = title
	label.add_theme_color_override("font_color", ink)
	add_child(label)

	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(row)
	dial.custom_minimum_size = Vector2(90, 84)
	dial.mouse_default_cursor_shape = CURSOR_DRAG
	dial.focus_mode = FOCUS_ALL
	dial.tooltip_text = "X   /   Поворот"
	dial.draw.connect(_draw_dial)
	dial.gui_input.connect(_dial_input)
	row.add_child(dial)

	slider.min_value = -60
	slider.max_value = 60
	slider.step = 1
	var track := StyleBoxFlat.new()
	track.bg_color = ink.darkened(0.33)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	slider.add_theme_stylebox_override("grabber_area", track)
	slider.add_theme_stylebox_override("grabber_area_highlight", track)
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.tooltip_text = "Y   /   Наклон"
	slider.value_changed.connect(func(_value): adjusted.emit())
	row.add_child(slider)
	var axis := Label.new()
	axis.text = "Y"
	axis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	axis.mouse_filter = MOUSE_FILTER_IGNORE
	slider.add_child(axis)
	axis.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	axis.position.y = -26

	depth.custom_minimum_size = Vector2(76, 48)
	depth.size_flags_vertical = SIZE_SHRINK_CENTER
	depth.tooltip_text = "Z   /   Глубина"
	depth.pressed.connect(cycle_depth)
	row.add_child(depth)


func reset_channel(start: float, tilt: float, z: int) -> void:
	angle = start
	slider.set_value_no_signal(tilt)
	plane = z
	depth.text = "Z   " + ["I", "II", "III"][plane]
	dial.queue_redraw()


func cycle_depth() -> void:
	plane = (plane + 1) % 3
	depth.text = "Z   " + ["I", "II", "III"][plane]
	adjusted.emit()


func shift(turn: float, tilt: float) -> void:
	angle = wrapf(angle + turn, -180, 180)
	slider.set_value_no_signal(slider.value + tilt)
	dial.queue_redraw()


func deviation() -> Vector3:
	# Форма повторяется через четверть оборота.
	var turn := wrapf(angle, -45, 45)
	var tilt := slider.value - mounting
	return Vector3(0 if absf(turn) <= X_TOLERANCE else turn,
			0 if absf(tilt) <= Y_TOLERANCE else tilt, DEPTHS[plane])


func _dial_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = true
			previous = (event.position - dial.size * 0.5).angle()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_turn(2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_turn(-2)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
	elif event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var arm: Vector2 = event.position - dial.size * 0.5
		if arm.length() > 8:
			_turn(rad_to_deg(angle_difference(previous, arm.angle())))
			previous = arm.angle()
	elif event is InputEventKey and event.pressed:
		if event.keycode in [KEY_LEFT, KEY_RIGHT]:
			_turn(2 if event.keycode == KEY_RIGHT else -2)
			dial.accept_event()


func _turn(amount: float) -> void:
	shift(amount, 0)
	adjusted.emit()


func _draw_dial() -> void:
	var c := dial.size * 0.5
	var r := minf(38, c.y - 6)
	dial.draw_circle(c, r - 5, Color("172e40"), true, -1, true)
	dial.draw_circle(c, r - 5, ink.darkened(0.5), false, 1.5, true)
	for j in 24:
		var dir := Vector2.UP.rotated(j * TAU / 24)
		dial.draw_line(c + dir * (r - 1), c + dir * (r + (4 if j % 3 == 0 else 1)), ink, 1.3, true)
	var needle := Vector2.UP.rotated(deg_to_rad(angle + phase))
	dial.draw_line(c + needle * 17, c + needle * (r - 5), ink, 4, true)
	dial.draw_string(get_theme_default_font(), c + Vector2(-14, 6), "X", HORIZONTAL_ALIGNMENT_CENTER, 28, 18, ink)
