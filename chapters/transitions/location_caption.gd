extends RefCounted


static func display(host: Control, location: String, year: String, body_font: Font, tag_font: Font, palette: Theme = null) -> void:
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.065, 0.052, 0.044, 0.92)
	skin.border_color = Color(0.76, 0.63, 0.38, 0.28)
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(2)
	skin.shadow_color = Color(0, 0, 0, 0.35)
	skin.shadow_size = 12
	var title_color := Color("#f4e8ce")
	var date_color := Color(0.92, 0.88, 0.80)
	if palette:
		var plate := palette.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
		skin.bg_color = plate.bg_color
		skin.border_color = plate.border_color
		skin.shadow_color = plate.shadow_color
		title_color = palette.get_color("font_color", "Tag")
		date_color = palette.get_color("font_color", "Label")
	skin.content_margin_left = 32
	skin.content_margin_right = 32
	skin.content_margin_top = 16
	skin.content_margin_bottom = 16
	var caption := CenterContainer.new()
	caption.name = "LocationAnnouncement"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 12)
	var plaque := PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_theme_stylebox_override("panel", skin)
	caption.add_child(plaque)
	plaque.add_child(stack)
	var title := Label.new()
	title.text = location
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", body_font)
	title.add_theme_font_size_override("font_size", clampi(int(host.size.x / 19.0), 24, 96))
	title.add_theme_color_override("font_color", title_color)
	title.add_theme_constant_override("outline_size", 0)
	stack.add_child(title)
	var rule := ColorRect.new()
	rule.color = skin.border_color
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(rule)
	var date := Label.new()
	date.text = year
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date.add_theme_font_override("font", tag_font)
	date.add_theme_font_size_override("font_size", clampi(int(host.size.x / 49.0), 16, 34))
	date.add_theme_color_override("font_color", date_color)
	stack.add_child(date)
	caption.modulate.a = 0.0
	var tween := caption.create_tween()
	tween.tween_property(caption, "modulate:a", 1.0, 0.55)
	tween.tween_interval(2.8)
	tween.tween_property(caption, "modulate:a", 0.0, 0.7)
	tween.tween_callback(caption.queue_free)
