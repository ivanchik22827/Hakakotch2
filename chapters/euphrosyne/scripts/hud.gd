extends Control
## HUD главы: подписи с именем говорящего, подсказка у доступного действия,
## титры, затемнение, индикатор окна речи (QTE) и финальный кадр.
## Всё строится в коде и живёт только внутри главы.

const Lines := preload("res://chapters/euphrosyne/lines_ru.gd")

var _sub_panel: PanelContainer
var _sub_name: Label
var _sub_text: Label
var _prompt: Control
var _prompt_key: Label
var _prompt_keybox: PanelContainer
var _prompt_text: Label
var _card: VBoxContainer
var _card_title: Label
var _card_sub: Label
var _card_note: Label
var _fade: ColorRect
var _nit: Label
var _obj: Label
var _qte: Control
var _final: Control
var _thought_font: FontVariation
var _t := 0.0
var nit_sync := 97.0


class QteRing:
	extends Control
	var progress := 0.0  # 0..1 — сколько окна прошло
	var active := false
	var flash := 0.0
	var label := "E"
	var hint := ""

	func _process(delta: float) -> void:
		flash = maxf(0.0, flash - delta * 2.0)
		queue_redraw()

	func _draw() -> void:
		if not active and flash <= 0.0:
			return
		var c := size * 0.5
		var gold := Color(0.98, 0.84, 0.45, 1.0)
		if active:
			var r := lerpf(64.0, 30.0, progress)
			draw_arc(c, r, 0, TAU, 64, Color(gold, 0.9 - progress * 0.4), 4.0, true)
			draw_arc(c, 30.0, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0, true)
			draw_circle(c, 24.0, Color(0.08, 0.07, 0.06, 0.85))
			var f := ThemeDB.fallback_font
			var ts := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
			draw_string(f, c + Vector2(-ts.x * 0.5, ts.y * 0.32), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, gold)
			var hs := f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
			draw_string(f, c + Vector2(-hs.x * 0.5, 96), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.85))
		if flash > 0.0:
			draw_arc(c, 30.0 + (1.0 - flash) * 60.0, 0, TAU, 64, Color(gold, flash), 3.0, true)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thought_font = FontVariation.new()
	_thought_font.base_font = ThemeDB.fallback_font
	_thought_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	_build()


func _ls(sz: int, col := Color.WHITE, outline := 6) -> LabelSettings:
	var s := LabelSettings.new()
	s.font_size = sz
	s.font_color = col
	s.outline_size = outline
	s.outline_color = Color(0, 0, 0, 0.85)
	s.shadow_size = 4
	s.shadow_color = Color(0, 0, 0, 0.45)
	return s


func _build() -> void:
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

	_nit = Label.new()
	_nit.label_settings = _ls(14, Color(0.55, 0.95, 1.0, 0.75), 3)
	_nit.position = Vector2(18, 14)
	add_child(_nit)

	# Текущая цель (что сейчас делать).
	_obj = Label.new()
	_obj.label_settings = _ls(19, Color(0.97, 0.93, 0.82, 0.92), 5)
	_obj.position = Vector2(18, 40)
	add_child(_obj)

	# Подписи.
	_sub_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.07, 0.62)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	_sub_panel.add_theme_stylebox_override("panel", sb)
	_sub_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sub_panel.anchor_left = 0.14
	_sub_panel.anchor_right = 0.86
	_sub_panel.anchor_top = 1.0
	_sub_panel.anchor_bottom = 1.0
	_sub_panel.offset_left = 0
	_sub_panel.offset_right = 0
	_sub_panel.offset_top = -150
	_sub_panel.offset_bottom = -36
	_sub_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub_panel)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	_sub_panel.add_child(vb)
	_sub_name = Label.new()
	_sub_name.label_settings = _ls(20, Color.WHITE, 4)
	vb.add_child(_sub_name)
	_sub_text = Label.new()
	_sub_text.label_settings = _ls(28, Color(0.97, 0.96, 0.93), 5)
	_sub_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_text.custom_minimum_size = Vector2(200, 0)
	vb.add_child(_sub_text)
	_sub_panel.visible = false

	# Подсказка действия.
	_prompt = HBoxContainer.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_prompt as HBoxContainer).add_theme_constant_override("separation", 8)
	add_child(_prompt)
	_prompt_keybox = PanelContainer.new()
	var kb := StyleBoxFlat.new()
	kb.bg_color = Color(0.98, 0.84, 0.45, 0.95)
	kb.set_corner_radius_all(6)
	kb.content_margin_left = 9
	kb.content_margin_right = 9
	kb.content_margin_top = 1
	kb.content_margin_bottom = 2
	_prompt_keybox.add_theme_stylebox_override("panel", kb)
	_prompt.add_child(_prompt_keybox)
	_prompt_key = Label.new()
	_prompt_key.text = "E"
	var kls := LabelSettings.new()
	kls.font_size = 22
	kls.font_color = Color(0.1, 0.08, 0.05)
	_prompt_key.label_settings = kls
	_prompt_keybox.add_child(_prompt_key)
	_prompt_text = Label.new()
	_prompt_text.label_settings = _ls(22, Color.WHITE, 5)
	_prompt.add_child(_prompt_text)
	_prompt.visible = false

	# Титры.
	_card = VBoxContainer.new()
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.anchor_left = 0.1
	_card.anchor_right = 0.9
	_card.anchor_top = 0.32
	_card.anchor_bottom = 0.6
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card_title = Label.new()
	_card_title.label_settings = _ls(46, Color(0.98, 0.93, 0.8), 6)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_title)
	_card_sub = Label.new()
	_card_sub.label_settings = _ls(26, Color(0.9, 0.88, 0.82), 5)
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_sub)
	_card_note = Label.new()
	_card_note.label_settings = _ls(16, Color(0.8, 0.8, 0.8, 0.85), 3)
	_card_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(_card_note)
	_card.modulate.a = 0.0

	# Окно речи.
	_qte = QteRing.new()
	_qte.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_qte.anchor_left = 0.5
	_qte.anchor_right = 0.5
	_qte.anchor_top = 1.0
	_qte.anchor_bottom = 1.0
	_qte.offset_left = -80
	_qte.offset_right = 80
	_qte.offset_top = -340
	_qte.offset_bottom = -180
	_qte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_qte)

	# Финальный кадр.
	_final = ColorRect.new()
	(_final as ColorRect).color = Color(0.01, 0.015, 0.02, 1)
	_final.set_anchors_preset(Control.PRESET_FULL_RECT)
	_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final.visible = false
	add_child(_final)


func _process(delta: float) -> void:
	_t += delta
	var flick := 0.6 + 0.4 * sin(_t * 1.7)
	_nit.text = "%s %.1f%%" % [Lines.CARDS["nit_status"], nit_sync]
	_nit.modulate.a = flick


# ----------------------------------------------------------------- lines
func show_line(speaker_id: String, text: String) -> void:
	var sp: Dictionary = Lines.SPEAKERS.get(speaker_id, Lines.SPEAKERS[""])
	_sub_name.text = sp["name"]
	_sub_name.visible = sp["name"] != ""
	_sub_name.label_settings.font_color = sp["color"]
	_sub_text.text = text
	_sub_text.visible_characters = -1
	if speaker_id == "":
		_sub_text.label_settings.font = _thought_font
		_sub_text.label_settings.font_color = Color(0.82, 0.86, 0.95)
	else:
		_sub_text.label_settings.font = null
		_sub_text.label_settings.font_color = Color(0.97, 0.96, 0.93)
	_sub_panel.visible = true


func set_line_text(text: String, visible_chars := -1, color := Color(0.97, 0.96, 0.93)) -> void:
	_sub_text.text = text
	_sub_text.visible_characters = visible_chars
	_sub_text.label_settings.font_color = color


func hide_line() -> void:
	_sub_panel.visible = false


func line_visible() -> bool:
	return _sub_panel.visible


# ---------------------------------------------------------------- prompt
func set_prompt(text: String, state: int, screen_pos: Vector2) -> void:
	# state: 1 доступно, 2 недоступно, 3 завершено
	_prompt_text.text = text
	var kb := _prompt_keybox.get_theme_stylebox("panel") as StyleBoxFlat
	match state:
		1:
			kb.bg_color = Color(0.98, 0.84, 0.45, 0.95)
			_prompt_text.label_settings.font_color = Color.WHITE
			_prompt_key.text = "E"
		2:
			kb.bg_color = Color(0.55, 0.55, 0.58, 0.7)
			_prompt_text.label_settings.font_color = Color(0.72, 0.72, 0.75)
			_prompt_key.text = "E"
		3:
			kb.bg_color = Color(0.55, 0.78, 0.6, 0.85)
			_prompt_text.label_settings.font_color = Color(0.8, 0.92, 0.82)
			_prompt_key.text = "E"
	_prompt.visible = true
	_prompt.reset_size()
	var sz := _prompt.get_combined_minimum_size()
	var vp := get_viewport_rect().size
	_prompt.position = Vector2(
		clampf(screen_pos.x - sz.x * 0.5, 8, vp.x - sz.x - 8),
		clampf(screen_pos.y - sz.y, 40, vp.y - 220))


func clear_prompt() -> void:
	_prompt.visible = false


func prompt_visible() -> bool:
	return _prompt.visible


func prompt_text() -> String:
	return _prompt_text.text if _prompt.visible else ""


# -------------------------------------------------------------- objective
func set_objective(text: String) -> void:
	_obj.text = text


func objective_text() -> String:
	return _obj.text


# ------------------------------------------------------------------ cards
func show_card(title: String, sub: String, note := "", dur := 0.8) -> void:
	_card_title.text = title
	_card_sub.text = sub
	_card_note.text = note
	_card_note.visible = note != ""
	create_tween().tween_property(_card, "modulate:a", 1.0, dur)


func hide_card(dur := 0.8) -> void:
	create_tween().tween_property(_card, "modulate:a", 0.0, dur)


func fade_to(a: float, dur := 0.8) -> void:
	create_tween().tween_property(_fade, "color:a", a, dur)


# -------------------------------------------------------------------- QTE
func qte_show(progress: float, hint: String) -> void:
	var q := _qte as QteRing
	q.active = true
	q.progress = progress
	q.hint = hint


func qte_hide(success := false) -> void:
	var q := _qte as QteRing
	q.active = false
	if success:
		q.flash = 1.0


func qte_active() -> bool:
	return (_qte as QteRing).active


# ------------------------------------------------------------------ final
func show_final(title: String, sub: String) -> void:
	hide_line()
	clear_prompt()
	_final.visible = true
	for c in _final.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_final.add_child(vb)
	var glyphs := Label.new()
	glyphs.label_settings = _ls(14, Color(0.55, 0.95, 1.0, 0.35), 0)
	glyphs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var g := ""
	var pool := "АБВГДЕЖЗІЙКЛМНОПРСТУЎФХЦЧШЫЬЭЮЯ01"
	for i in 72:
		g += pool[(i * 7 + 3) % pool.length()]
	glyphs.text = g
	vb.add_child(glyphs)
	var t := Label.new()
	t.text = title
	t.label_settings = _ls(36, Color(0.55, 0.95, 1.0), 4)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var s := Label.new()
	s.text = sub
	s.label_settings = _ls(20, Color(0.8, 0.85, 0.9, 0.8), 2)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	var g2 := glyphs.duplicate() as Label
	vb.add_child(g2)
	_nit.visible = false
	_obj.visible = false
	_card.modulate.a = 0.0
