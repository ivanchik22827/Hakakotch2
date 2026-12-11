extends Control
## HUD главы «Евфросиния Полоцкая»: 1:1 структура, геометрия и типографика intro,
## адаптированные под тёплую средневековую белорусско-монастырскую палитру.

signal action_pressed
signal title_finished

const Lines := preload("res://chapters/euphrosyne/lines_ru.gd")
const FONT_JURA := preload("res://chapters/intro/fonts/Jura-Variable.ttf")
const SND_TYPE := preload("res://chapters/intro/sounds/769733__newlocknew__uidata_on-screen-display-7_em.wav")
const SND_CLICK := preload("res://chapters/intro/sounds/677861__el_boss__ui-button-click.wav")

const REVEAL_CPS := 52.0
const COLOR_LINE := Color(0.92, 0.88, 0.80, 1.0)
const COLOR_LINEN := Color(0.86, 0.81, 0.70, 1.0)
const COLOR_GOLD := Color(0.88, 0.75, 0.45, 1.0)
const COLOR_BRONZE := Color(0.76, 0.63, 0.38, 1.0)
const COLOR_CINNABAR := Color(0.84, 0.40, 0.34, 1.0)

var _panel: Panel
var _divider: ColorRect
var _speaker_label: Label
var _line_label: Label
var _action_btn: Button
var _vitals: Control
var _pulse_dot: ColorRect
var _vitals_sync: Label
var _vitals_rate: Label
var _fade: ColorRect
var _title_card: Control
var _final: ColorRect

var _prompt: Control
var _prompt_key: Label
var _prompt_keybox: PanelContainer
var _prompt_text: Label
var _obj: Label
var _qte: Control

var _font_body: FontVariation
var _font_tag: FontVariation
var _font_wide: FontVariation

var _type_player: AudioStreamPlayer
var _click_player: AudioStreamPlayer

var _line_tween: Tween
var _title_tween: Tween
var _title_playing := false
var _place_text := "ПОЛОЦК · XII ВЕК · ОБИТЕЛЬ"
var _t := 0.0
var nit_sync := 97.0
var nit_alert := ""


class QteRing:
	extends Control
	const GLYPHS := ["А", "Ў", "І", "Ж", "З", "К", "Л", "М", "Н", "П", "Р", "С", "Т", "Ш", "Я", "×"]
	var progress := 0.0    # 0..1 — сколько времени прошло
	var charge := 0.0      # 0..1 — доля пройденной цепочки
	var steps: Array = []  # Array[Dictionary]: {"label", "mode", "sub", "held"}
	var key_idx := 0
	var active := false
	var flash := 0.0
	var hit_tremor := 0.0
	var miss_flash := 0.0
	var hint := ""
	var ring_font: Font
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		flash = maxf(0.0, flash - delta * 1.5)
		hit_tremor = maxf(0.0, hit_tremor - delta * 5.2)
		miss_flash = maxf(0.0, miss_flash - delta * 4.0)
		queue_redraw()

	func _tile_width(st: Dictionary) -> float:
		var mode := String(st.get("mode", "tap"))
		if mode == "hold_pull":
			return 184.0
		if mode == "double":
			return 70.0
		var lbl := String(st.get("label", "E"))
		return 64.0 if lbl.length() > 2 else 48.0

	func _draw() -> void:
		if not active and flash <= 0.0:
			return
		var shake := Vector2(sin(_time * 67.0), cos(_time * 59.0)) * ((hit_tremor * 6.0 + miss_flash * 9.0) if active else 0.0)
		var c := size * 0.5 + shake
		var f := ring_font if ring_font else ThemeDB.fallback_font
		var linen := Color(0.86, 0.82, 0.69)
		var madder := Color(0.76, 0.14, 0.16)
		var pine := Color(0.25, 0.41, 0.32)
		var cornflower := Color(0.26, 0.50, 0.94)
		var bg := Color(0.018, 0.025, 0.022, 0.94)

		var glyph_base_x := 118.0
		if active:
			var count := maxi(steps.size(), 1)
			var gap := 12.0
			var total_w := 0.0
			var widths: Array = []
			for k in count:
				var st: Dictionary = steps[k] if k < steps.size() and steps[k] is Dictionary else {"label": "E", "mode": "tap"}
				var w := _tile_width(st)
				widths.append(w)
				total_w += w
			total_w += gap * float(maxi(count - 1, 0))

			var box_w := maxf(230.0, total_w + 52.0)
			glyph_base_x = box_w * 0.5 + 14.0
			var card := Rect2(c + Vector2(-box_w * 0.5, -62.0), Vector2(box_w, 120.0))
			draw_rect(card, bg)
			var border_col := madder if miss_flash > 0.1 else linen.lerp(madder, 0.25 + 0.55 * hit_tremor)
			draw_rect(card, Color(border_col, 0.86), false, 2.0)

			# Полоса оставшегося времени сверху.
			var time_left := clampf(1.0 - progress, 0.0, 1.0)
			var bar_col := linen.lerp(madder, smoothstep(0.25, 0.88, progress))
			draw_rect(Rect2(card.position + Vector2(8.0, 6.0), Vector2((box_w - 16.0) * time_left, 4.0)), bar_col)

			var cur_x := c.x - total_w * 0.5
			var ky := c.y - 6.0
			for k in count:
				var st: Dictionary = steps[k] if k < steps.size() and steps[k] is Dictionary else {"label": "E", "mode": "tap"}
				var tw: float = float(widths[k])
				var kx := cur_x + tw * 0.5
				cur_x += tw + gap
				var lbl := String(st.get("label", "E"))
				var mode := String(st.get("mode", "tap"))
				var sub: float = float(st.get("sub", 0.0))
				var held: bool = bool(st.get("held", false))

				if k < key_idx:
					var done_rect := Rect2(Vector2(kx - tw * 0.45, ky - 21.0), Vector2(tw * 0.90, 42.0))
					draw_rect(done_rect, Color(pine, 0.42))
					draw_rect(done_rect, Color(pine, 0.90), false, 1.5)
					draw_string(f, Vector2(kx - tw * 0.5, ky + 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, int(tw), 15 if lbl.length() <= 4 else 11, Color(linen, 0.62))
				elif k == key_idx:
					var pop := 1.0 + hit_tremor * 0.18
					var hw := tw * 0.5 * pop
					var hh := 27.0 * pop
					var act_rect := Rect2(Vector2(kx - hw, ky - hh), Vector2(hw * 2.0, hh * 2.0))
					var pulse_bg := (cornflower if held else madder)
					draw_rect(act_rect, Color(pulse_bg, 0.24 + 0.18 * sin(_time * 10.0)))
					draw_rect(act_rect, madder if miss_flash > 0.15 else linen.lerp(madder, 0.28 + 0.45 * sin(_time * 8.0) * 0.5), false, 2.4)

					if mode == "hold_pull":
						var top_txt := "ТЯНИ МЫШЬ ↓" if held else "ЗАЖМИ SPACE"
						var sub_txt := "РЫВОК ВНИЗ ↓" if held else "ЗАТЕМ МЫШЬ ↓"
						var drop := (4.0 * sin(_time * 14.0)) if held else (2.0 * sin(_time * 5.0))
						draw_string(f, Vector2(kx - hw, ky - 2.0 + drop), top_txt, HORIZONTAL_ALIGNMENT_CENTER, int(hw * 2.0), 17, linen if held else Color(linen, 0.92))
						draw_string(f, Vector2(kx - hw, ky + 15.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, int(hw * 2.0), 11, cornflower if held else Color(madder, 0.95))
						var bar_w := hw * 1.65
						draw_rect(Rect2(Vector2(kx - bar_w * 0.5, ky + hh - 7.0), Vector2(bar_w, 4.0)), Color(0.10, 0.12, 0.11, 0.9))
						draw_rect(Rect2(Vector2(kx - bar_w * 0.5, ky + hh - 7.0), Vector2(bar_w * clampf(sub, 0.0, 1.0), 4.0)), linen if held else madder)
					elif mode == "double":
						draw_string(f, Vector2(kx - hw, ky + 4.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, int(hw * 2.0), 21, linen)
						for p_i in 2:
							var px := kx + (-12.0 if p_i == 0 else 4.0)
							var done_pip := (p_i == 0 and sub >= 0.45)
							draw_rect(Rect2(Vector2(px, ky + hh - 8.0), Vector2(8.0, 4.0)), linen if done_pip else Color(linen, 0.28))
					else:
						draw_string(f, Vector2(kx - hw, ky + 9.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, int(hw * 2.0), 25 if lbl.length() <= 2 else 16, linen)
				else:
					var nxt_rect := Rect2(Vector2(kx - tw * 0.44, ky - 20.0), Vector2(tw * 0.88, 40.0))
					draw_rect(nxt_rect, Color(0.05, 0.07, 0.06, 0.78))
					draw_rect(nxt_rect, Color(linen, 0.32), false, 1.2)
					draw_string(f, Vector2(kx - tw * 0.48, ky + 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, int(tw * 0.96), 15 if lbl.length() <= 4 else 10, Color(linen, 0.60))

			draw_string(f, Vector2(c.x - 190.0, card.position.y + card.size.y - 11.0), hint.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 380, 13, Color(linen, 0.92))

		var tick := int(floor(_time * (8.0 + charge * 12.0)))
		for i in 10:
			var distance_x := glyph_base_x + i * 8.0 + hit_tremor * 8.0
			var y := 0.0
			var ink := linen
			var glyph: String = String(GLYPHS[(i * 3 + tick) % GLYPHS.size()])
			if active and float(i + 1) / 10.0 > 1.0 - progress:
				ink = madder.lerp(linen, float((i + tick) % 3 == 0) * 0.55)
				y = sin(i * 2.7 + _time * 9.0) * (progress * 8.0 + hit_tremor * 7.0)
			elif not active:
				var burst := 1.0 - flash
				distance_x = 40.0 + i * 9.0 + burst * 95.0
				y = sin(i * 2.7) * burst * 52.0
				ink = madder.lerp(linen, float(i % 2))
				ink.a = flash
			for side in [-1.0, 1.0]:
				draw_string(f, c + Vector2(distance_x * float(side), y), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_fonts()
	_setup_audio()
	_bind_scene_nodes()
	_build_overlays()


func _exit_tree() -> void:
	for p in [_type_player, _click_player]:
		if p:
			p.stop()
			p.stream = null


func _init_fonts() -> void:
	_font_body = FontVariation.new()
	_font_body.base_font = FONT_JURA
	_font_body.variation_opentype = {&"wght": 500}

	_font_tag = FontVariation.new()
	_font_tag.base_font = FONT_JURA
	_font_tag.variation_opentype = {&"wght": 600}
	_font_tag.spacing_glyph = 1

	_font_wide = FontVariation.new()
	_font_wide.base_font = FONT_JURA
	_font_wide.variation_opentype = {&"wght": 600}
	_font_wide.spacing_glyph = 4


func _setup_audio() -> void:
	_type_player = AudioStreamPlayer.new()
	_type_player.stream = SND_TYPE
	_type_player.volume_db = -6.0
	add_child(_type_player)

	_click_player = AudioStreamPlayer.new()
	_click_player.stream = SND_CLICK
	_click_player.volume_db = -4.0
	add_child(_click_player)


func _bind_scene_nodes() -> void:
	var hud_layer := get_parent()
	_panel = hud_layer.get_node("Panel") as Panel
	_divider = _panel.get_node("Divider") as ColorRect
	_speaker_label = _panel.get_node("Speaker") as Label
	_line_label = _panel.get_node("Line") as Label
	_action_btn = _panel.get_node("Action") as Button
	_vitals = hud_layer.get_node("Vitals") as Control
	_pulse_dot = _vitals.get_node("PulseDot") as ColorRect
	_vitals_sync = _vitals.get_node("Sync") as Label
	_vitals_rate = _vitals.get_node("Rate") as Label
	_fade = hud_layer.get_node("Fade") as ColorRect
	_title_card = hud_layer.get_node("TitleCard") as Control
	_final = hud_layer.get_node("Final") as ColorRect

	_panel.visible = false
	_title_card.visible = false
	_final.visible = false
	_action_btn.pressed.connect(_on_action_btn_pressed)
	_title_card.gui_input.connect(_on_title_gui_input)


func _ls(sz: int, col := COLOR_LINE, use_tag := false) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = _font_tag if use_tag else _font_body
	s.font_size = sz
	s.font_color = col
	s.outline_size = 0
	s.shadow_size = 2
	s.shadow_color = Color(0, 0, 0, 0.65)
	s.shadow_offset = Vector2(0, 1)
	return s


func _dialogue_skin(horizontal: float, vertical: float) -> StyleBoxFlat:
	var skin := _panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	skin.content_margin_left = horizontal
	skin.content_margin_right = horizontal
	skin.content_margin_top = vertical
	skin.content_margin_bottom = vertical
	return skin


func _build_overlays() -> void:
	# Текущая цель — аккуратная плоская типографика без толстых обводок, в стиле intro.
	_obj = Label.new()
	_obj.label_settings = _ls(14, Color(0.92, 0.88, 0.80, 0.88), false)
	_obj.label_settings.line_spacing = 3.0
	_obj.add_theme_stylebox_override("normal", _dialogue_skin(12, 7))
	_obj.position = Vector2(36, 22)
	add_child(_obj)

	# Подсказка действия над предметом/персонажем.
	_prompt = HBoxContainer.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_prompt as HBoxContainer).add_theme_constant_override("separation", 8)
	add_child(_prompt)

	_prompt_keybox = PanelContainer.new()
	var kb := StyleBoxFlat.new()
	kb.bg_color = Color(0.065, 0.052, 0.044, 0.92)
	kb.border_width_left = 1
	kb.border_width_top = 1
	kb.border_width_right = 1
	kb.border_width_bottom = 1
	kb.border_color = Color(COLOR_GOLD, 0.7)
	kb.set_corner_radius_all(2)
	kb.content_margin_left = 8
	kb.content_margin_right = 8
	kb.content_margin_top = 2
	kb.content_margin_bottom = 2
	_prompt_keybox.add_theme_stylebox_override("panel", kb)
	_prompt.add_child(_prompt_keybox)

	_prompt_key = Label.new()
	_prompt_key.text = "E"
	_prompt_key.label_settings = _ls(14, COLOR_GOLD, true)
	_prompt_keybox.add_child(_prompt_key)

	_prompt_text = Label.new()
	_prompt_text.label_settings = _ls(15, COLOR_LINE, false)
	_prompt.add_child(_prompt_text)
	_prompt.visible = false

	# Окно речи (QTE) — на отдельном верхнем слое поверх глитч-шейдера и диалоговых панелей.
	var qte_layer := CanvasLayer.new()
	qte_layer.name = "QteLayer"
	qte_layer.layer = 80
	add_child(qte_layer)

	var qte_ring := QteRing.new()
	qte_ring.ring_font = _font_tag
	qte_ring.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	qte_ring.anchor_left = 0.5
	qte_ring.anchor_right = 0.5
	qte_ring.anchor_top = 1.0
	qte_ring.anchor_bottom = 1.0
	qte_ring.offset_left = -300
	qte_ring.offset_right = 300
	qte_ring.offset_top = -325
	qte_ring.offset_bottom = -145
	qte_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qte = qte_ring
	qte_layer.add_child(_qte)


func _process(delta: float) -> void:
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	_vitals_sync.text = nit_alert if nit_alert != "" else ("%s · %03d%%" % [Lines.CARDS["nit_status"], int(round(nit_sync))])
	_vitals_rate.text = _place_text
	var alert := nit_sync < 95.0 or nit_alert != ""
	_pulse_dot.color = Color(COLOR_CINNABAR, 0.28 + 0.72 * pulse) if alert else Color(COLOR_GOLD, 0.25 + 0.75 * pulse)
	_vitals_sync.add_theme_color_override("font_color", Color(0.92, 0.62, 0.52, 0.92) if alert else Color(0.91, 0.85, 0.72, 0.84))


func set_place_label(text: String) -> void:
	_place_text = text


# ------------------------------------------------------------------ audio
func play_click() -> void:
	if _click_player:
		_click_player.play()


func start_typing_sound(pitch := -1.0) -> void:
	if not _type_player:
		return
	_type_player.stop()
	_type_player.pitch_scale = pitch if pitch > 0.0 else randf_range(0.96, 1.04)
	_type_player.play()


func stop_typing_sound() -> void:
	if _type_player and _type_player.playing:
		_type_player.stop()


# ------------------------------------------------------------------ lines
func get_reveal_duration(text: String) -> float:
	return clampf(maxi(text.length(), 1) / REVEAL_CPS, 0.35, 2.4)


func show_line(speaker_id: String, text: String, action_text := "Дальше") -> void:
	var sp: Dictionary = Lines.SPEAKERS.get(speaker_id, Lines.SPEAKERS[""])
	var sp_name := String(sp.get("name", ""))
	var is_protagonist_inner := speaker_id == "" or speaker_id.to_lower() == "она" or sp_name == ""

	_line_label.add_theme_font_override("font", _font_body)
	_line_label.add_theme_color_override("font_color", COLOR_LINE)

	if is_protagonist_inner:
		_speaker_label.text = ""
		_divider.color = Color(COLOR_LINEN.r, COLOR_LINEN.g, COLOR_LINEN.b, 0.14)
	else:
		var accent: Color = sp.get("color", COLOR_LINEN)
		_speaker_label.text = sp_name.to_upper()
		var fsize := 18 if sp_name.length() <= 8 else (15 if sp_name.length() <= 11 else 13)
		_speaker_label.add_theme_font_size_override("font_size", fsize)
		_speaker_label.add_theme_color_override("font_color", accent)
		_divider.color = Color(accent.r, accent.g, accent.b, 0.42)

	_action_btn.text = action_text
	_action_btn.visible = action_text != ""
	_panel.visible = true
	_reveal_line(text)


func _reveal_line(text: String) -> void:
	if _line_tween:
		_line_tween.kill()
	_line_label.visible_characters = -1
	_line_label.text = text
	_line_label.visible_ratio = 0.0
	start_typing_sound()
	var dur := get_reveal_duration(text)
	_line_tween = create_tween()
	_line_tween.set_trans(Tween.TRANS_LINEAR)
	_line_tween.tween_property(_line_label, "visible_ratio", 1.0, dur)
	_line_tween.finished.connect(stop_typing_sound)


func set_line_text(text: String, visible_chars := -1, color := COLOR_LINE) -> void:
	if _line_tween:
		_line_tween.kill()
		_line_tween = null
	_line_label.visible_ratio = 1.0
	_line_label.text = text
	_line_label.visible_characters = visible_chars
	_line_label.add_theme_color_override("font_color", color)
	if visible_chars < 0 or visible_chars >= text.length():
		stop_typing_sound()


func is_revealing() -> bool:
	return _panel.visible and _line_label.visible_ratio < 0.999


func complete_reveal() -> void:
	if _line_tween:
		_line_tween.kill()
		_line_tween = null
	_line_label.visible_ratio = 1.0
	stop_typing_sound()


func hide_line() -> void:
	if _line_tween:
		_line_tween.kill()
		_line_tween = null
	stop_typing_sound()
	if _action_btn.has_focus():
		_action_btn.release_focus()
	_panel.visible = false


func line_visible() -> bool:
	return _panel.visible


func _on_action_btn_pressed() -> void:
	action_pressed.emit()


# ----------------------------------------------------------------- prompt
func set_prompt(text: String, state: int, screen_pos: Vector2) -> void:
	# state: 1 доступно, 2 недоступно, 3 завершено
	_prompt_text.text = text
	var kb := _prompt_keybox.get_theme_stylebox("panel") as StyleBoxFlat
	match state:
		1:
			kb.bg_color = Color(0.065, 0.052, 0.044, 0.92)
			kb.border_color = Color(COLOR_GOLD, 0.72)
			_prompt_text.label_settings.font_color = COLOR_LINE
			_prompt_key.label_settings.font_color = COLOR_GOLD
			_prompt_key.text = "E"
		2:
			kb.bg_color = Color(0.065, 0.052, 0.044, 0.78)
			kb.border_color = Color(COLOR_BRONZE, 0.25)
			_prompt_text.label_settings.font_color = Color(0.74, 0.69, 0.61, 0.78)
			_prompt_key.label_settings.font_color = Color(0.74, 0.69, 0.61, 0.75)
			_prompt_key.text = "E"
		3:
			kb.bg_color = Color(0.065, 0.052, 0.044, 0.92)
			kb.border_color = Color(0.55, 0.72, 0.48, 0.6)
			_prompt_text.label_settings.font_color = Color(0.84, 0.90, 0.80)
			_prompt_key.label_settings.font_color = Color(0.66, 0.82, 0.58)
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
	_obj.self_modulate.a = 0.0 if text.is_empty() else 1.0
	_obj.reset_size()


func objective_text() -> String:
	return _obj.text


# ------------------------------------------------------------------ cards
func show_location_caption() -> void:
	var caption := CenterContainer.new()
	caption.name = "LocationAnnouncement"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 12)
	var plaque := PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_theme_stylebox_override("panel", _dialogue_skin(32, 16))
	caption.add_child(plaque)
	plaque.add_child(stack)
	var title := Label.new()
	title.text = Lines.CARDS["open_title"]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font_body)
	title.add_theme_font_size_override("font_size", clampi(int(size.x / 19.0), 24, 96))
	title.add_theme_color_override("font_color", Color("#f4e8ce"))
	title.add_theme_constant_override("outline_size", 0)
	stack.add_child(title)
	var rule := ColorRect.new()
	rule.color = _divider.color
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(rule)
	var date := Label.new()
	date.text = "XII ВЕК"
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date.add_theme_font_override("font", _font_tag)
	date.add_theme_font_size_override("font_size", clampi(int(size.x / 49.0), 16, 34))
	date.add_theme_color_override("font_color", COLOR_LINE)
	stack.add_child(date)
	caption.modulate.a = 0.0
	var tween := caption.create_tween()
	tween.tween_property(caption, "modulate:a", 1.0, 0.55)
	tween.tween_interval(2.8)
	tween.tween_property(caption, "modulate:a", 0.0, 0.7)
	tween.tween_callback(caption.queue_free)


func play_title_card() -> void:
	if _title_tween:
		_title_tween.kill()
	_title_playing = true
	_vitals.visible = false
	_obj.visible = false
	_title_card.visible = true
	_title_card.modulate.a = 0.0

	var title: Label = _title_card.get_node("Title")
	var rule: ColorRect = _title_card.get_node("Rule")
	var date: Label = _title_card.get_node("Date")
	var place: Label = _title_card.get_node("Place")
	var footer: Label = _title_card.get_node("Footer")

	title.text = Lines.CARDS["open_title"]
	date.text = Lines.CARDS["open_sub"]
	place.text = Lines.CARDS["open_place"]
	footer.text = "НИТЬ ПАМЯТИ · ПОЛОЦК"
	place.visible = true
	footer.visible = true

	title.modulate.a = 0.0
	date.modulate.a = 0.0
	place.modulate.a = 0.0
	footer.modulate.a = 0.0
	rule.pivot_offset = Vector2(170.0, 1.0)
	rule.scale = Vector2(0.0, 1.0)

	_title_tween = create_tween()
	_title_tween.tween_property(_title_card, "modulate:a", 1.0, 0.35)
	_title_tween.tween_property(title, "modulate:a", 1.0, 0.5).set_delay(0.1)
	_title_tween.parallel().tween_property(rule, "scale:x", 1.0, 0.55).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_tween.parallel().tween_property(date, "modulate:a", 1.0, 0.4).set_delay(0.35)
	_title_tween.parallel().tween_property(place, "modulate:a", 1.0, 0.4).set_delay(0.45)
	_title_tween.parallel().tween_property(footer, "modulate:a", 1.0, 0.4).set_delay(0.45)
	_title_tween.tween_interval(1.1)
	_title_tween.tween_property(_title_card, "modulate:a", 0.0, 0.4)
	_title_tween.finished.connect(_finish_title_card)
	await title_finished


func is_title_playing() -> bool:
	return _title_playing


func skip_title_card() -> void:
	if not _title_playing:
		return
	play_click()
	_finish_title_card()


func _on_title_gui_input(event: InputEvent) -> void:
	if not _title_playing:
		return
	if event is InputEventMouseButton and event.pressed:
		skip_title_card()


func _finish_title_card() -> void:
	if not _title_playing:
		return
	_title_playing = false
	if _title_tween:
		_title_tween.kill()
		_title_tween = null
	_title_card.visible = false
	_vitals.visible = true
	_obj.visible = true
	title_finished.emit()


func show_card(title_text: String, sub_text: String, note_text := "", dur := 0.8) -> void:
	if _title_tween:
		_title_tween.kill()
		_title_tween = null
	_title_playing = false
	var title: Label = _title_card.get_node("Title")
	var rule: ColorRect = _title_card.get_node("Rule")
	var date: Label = _title_card.get_node("Date")
	var place: Label = _title_card.get_node("Place")
	var footer: Label = _title_card.get_node("Footer")

	title.text = title_text
	date.text = sub_text
	place.text = Lines.CARDS["open_place"]
	footer.text = note_text
	place.visible = true
	footer.visible = note_text != ""

	title.modulate.a = 1.0
	date.modulate.a = 1.0
	place.modulate.a = 1.0
	footer.modulate.a = 1.0
	rule.pivot_offset = Vector2(170.0, 1.0)
	rule.scale = Vector2.ONE

	_title_card.visible = true
	_title_card.modulate.a = 0.0
	_title_tween = create_tween()
	_title_tween.tween_property(_title_card, "modulate:a", 1.0, dur)


func hide_card(dur := 0.8) -> void:
	if _title_tween:
		_title_tween.kill()
		_title_tween = null
	_title_tween = create_tween()
	_title_tween.tween_property(_title_card, "modulate:a", 0.0, dur)
	_title_tween.finished.connect(func() -> void:
		_title_card.visible = false
	)


func fade_to(a: float, dur := 0.8) -> void:
	var ui_alpha := 1.0 - clampf(a, 0.0, 1.0)
	if dur <= 0.0:
		_fade.color.a = a
		if not _title_playing:
			_vitals.modulate.a = ui_alpha
			_obj.modulate.a = ui_alpha
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_fade, "color:a", a, dur)
	if not _title_playing:
		tw.tween_property(_vitals, "modulate:a", ui_alpha, dur)
		tw.tween_property(_obj, "modulate:a", ui_alpha, dur)


# -------------------------------------------------------------------- QTE
func qte_show(progress: float, hint: String, charge := 0.0, steps: Array = [], key_idx := 0) -> void:
	var q := _qte as QteRing
	q.active = true
	q.progress = progress
	q.charge = charge
	q.steps = steps
	q.key_idx = key_idx
	q.hint = hint


func qte_hit() -> void:
	var q := _qte as QteRing
	q.hit_tremor = 1.0


func qte_miss() -> void:
	var q := _qte as QteRing
	q.miss_flash = 1.0


func qte_hide(success := false) -> void:
	var q := _qte as QteRing
	q.active = false
	if success:
		q.flash = 1.0


func qte_active() -> bool:
	return (_qte as QteRing).active


# ------------------------------------------------------------------ final
func show_final(title_text: String, sub_text: String) -> void:
	hide_line()
	clear_prompt()
	_vitals.visible = false
	_obj.visible = false
	_title_card.visible = false
	_final.visible = true
	for c in _final.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	_final.add_child(vb)

	var glyphs := Label.new()
	glyphs.label_settings = _ls(11, Color(COLOR_BRONZE, 0.36), true)
	glyphs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var g := ""
	var pool := "АБВГДЕЖЗІЙКЛМНОПРСТУЎФХЦЧШЫЬЭЮЯ01"
	for i in 72:
		g += pool[(i * 7 + 3) % pool.length()]
	glyphs.text = g
	vb.add_child(glyphs)

	var t := Label.new()
	t.text = title_text
	t.label_settings = _ls(38, COLOR_GOLD, false)
	t.label_settings.font = _font_wide
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)

	var s := Label.new()
	s.text = sub_text
	s.label_settings = _ls(16, Color(COLOR_LINEN, 0.84), false)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)

	var g2 := glyphs.duplicate() as Label
	vb.add_child(g2)
