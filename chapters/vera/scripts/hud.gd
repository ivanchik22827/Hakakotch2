extends CanvasLayer
## HUD главы Веры. Всё строится кодом. Слои: HUD — 50, затемнение — 80.
## Здоровье, стамина, патроны, цель, подсказка «E», шкала подозрения,
## субтитры, уведомления, метка цели в мире, QTE, вспышка урона.

const C_TEXT := Color(0.93, 0.9, 0.82)
const C_DIM := Color(0.7, 0.68, 0.6)
const C_ACCENT := Color(0.86, 0.3, 0.22)
const C_GOLD := Color(0.95, 0.78, 0.38)

var _root: Control
var _obj_label: Label
var _obj_panel: Control
var _hp_fill: ColorRect
var _st_fill: ColorRect
var _st_back: ColorRect
var _ammo: Label
var _reload: Label
var _cross: Control
var _hint: Label
var _sus_box: Control
var _sus_fill: ColorRect
var _sus_label: Label
var _sub: RichTextLabel
var _notice: Label
var _title: Label
var _title_sub: Label
var _vignette: ColorRect
var _marker: Label
var _qte: Control
var _qte_label: Label
var _qte_key: Label
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _combat: Control
var _controls: Label

var _sub_id := 0
var _notice_tw: Tween
var _vig := 0.0
var _qte_state := {}   # progress 0..1, window [a, b], result ""
var marker_world: Variant = null
var camera: Camera3D


func _ready() -> void:
	layer = 50
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.color = Color(0.5, 0.0, 0.0, 0.0)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette)

	# --- Цель ---
	_obj_panel = VBoxContainer.new()
	_obj_panel.position = Vector2(28, 22)
	_obj_panel.size = Vector2(620, 80)
	_root.add_child(_obj_panel)
	var oh := _label("ЦЕЛЬ", 14, C_ACCENT)
	_obj_panel.add_child(oh)
	_obj_label = _label("", 20, C_TEXT)
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.custom_minimum_size = Vector2(620, 0)
	_obj_panel.add_child(_obj_label)
	_obj_panel.visible = false

	# --- Бой: здоровье, стамина, патроны ---
	_combat = Control.new()
	_combat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_combat)
	var hp_back := _bar_back(Vector2(28, -70), Vector2(260, 14))
	_combat.add_child(hp_back)
	_hp_fill = _bar_fill(hp_back, Color(0.75, 0.2, 0.17))
	var hl := _label("ЗДОРОВЬЕ", 12, C_DIM)
	hl.position = Vector2(0, -18)
	hp_back.add_child(hl)
	_st_back = _bar_back(Vector2(28, -38), Vector2(260, 8))
	_combat.add_child(_st_back)
	_st_fill = _bar_fill(_st_back, Color(0.85, 0.8, 0.55))
	var sl := _label("СТАМИНА", 11, C_DIM)
	sl.position = Vector2(270, -6)
	_st_back.add_child(sl)

	_ammo = _label("8 / ∞", 30, C_TEXT)
	_ammo.anchor_left = 1.0
	_ammo.anchor_right = 1.0
	_ammo.anchor_top = 1.0
	_ammo.anchor_bottom = 1.0
	_ammo.offset_left = -200
	_ammo.offset_right = -30
	_ammo.offset_top = -80
	_ammo.offset_bottom = -36
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combat.add_child(_ammo)
	_reload = _label("ПЕРЕЗАРЯДКА", 14, C_GOLD)
	_reload.anchor_left = 1.0
	_reload.anchor_right = 1.0
	_reload.anchor_top = 1.0
	_reload.anchor_bottom = 1.0
	_reload.offset_left = -200
	_reload.offset_right = -30
	_reload.offset_top = -100
	_reload.offset_bottom = -80
	_reload.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reload.visible = false
	_combat.add_child(_reload)

	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	_combat.add_child(_cross)

	# --- Подсказка взаимодействия ---
	_hint = _label("", 22, C_GOLD)
	_center_bottom(_hint, -190)
	_hint.visible = false
	_root.add_child(_hint)

	# --- Подозрение ---
	_sus_box = Control.new()
	_sus_box.anchor_left = 0.5
	_sus_box.anchor_right = 0.5
	_sus_box.offset_left = -150
	_sus_box.offset_right = 150
	_sus_box.offset_top = 70
	_sus_box.offset_bottom = 100
	_sus_box.visible = false
	_root.add_child(_sus_box)
	_sus_label = _label("ПОДОЗРЕНИЕ", 13, C_GOLD)
	_sus_label.size = Vector2(300, 18)
	_sus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sus_box.add_child(_sus_label)
	var sb := _bar_back(Vector2(0, 20), Vector2(300, 10))
	sb.anchor_top = 0
	sb.anchor_bottom = 0
	_sus_box.add_child(sb)
	_sus_fill = _bar_fill(sb, C_GOLD)

	# --- Субтитры ---
	_sub = RichTextLabel.new()
	_sub.bbcode_enabled = true
	_sub.fit_content = true
	_sub.scroll_active = false
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.anchor_left = 0.5
	_sub.anchor_right = 0.5
	_sub.anchor_top = 1.0
	_sub.anchor_bottom = 1.0
	_sub.offset_left = -460
	_sub.offset_right = 460
	_sub.offset_top = -150
	_sub.offset_bottom = -60
	_sub.add_theme_font_size_override("normal_font_size", 22)
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_sub.add_theme_constant_override("outline_size", 6)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_sub)

	# --- Уведомление ---
	_notice = _label("", 26, C_TEXT)
	_notice.anchor_left = 0.5
	_notice.anchor_right = 0.5
	_notice.offset_left = -500
	_notice.offset_right = 500
	_notice.offset_top = 120
	_notice.offset_bottom = 200
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.modulate.a = 0.0
	_root.add_child(_notice)

	# --- Метка цели ---
	_marker = _label("◆", 18, C_GOLD)
	_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_marker.size = Vector2(120, 40)
	_marker.visible = false
	_root.add_child(_marker)

	# --- QTE ---
	_qte = Control.new()
	_qte.set_anchors_preset(Control.PRESET_CENTER)
	_qte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qte.draw.connect(_draw_qte)
	_qte.visible = false
	_root.add_child(_qte)
	_qte_key = _label("", 22, C_TEXT)
	_qte_key.position = Vector2(-90, -14)
	_qte_key.size = Vector2(180, 30)
	_qte_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qte.add_child(_qte_key)
	_qte_label = _label("", 20, C_TEXT)
	_qte_label.position = Vector2(-200, 70)
	_qte_label.size = Vector2(400, 30)
	_qte_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qte.add_child(_qte_label)

	# --- Подсказка управления ---
	_controls = _label("", 14, C_DIM)
	# Подсказка по управлению — сверху по центру, чтобы не наезжать на полосы здоровья/стамины.
	_center_bottom(_controls, 0)
	_controls.anchor_top = 0.0
	_controls.anchor_bottom = 0.0
	_controls.offset_top = 18
	_controls.offset_bottom = 48
	_controls.modulate.a = 0.0
	_root.add_child(_controls)

	# --- Титр ---
	_title = _label("", 40, C_TEXT)
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.offset_top = -60
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	_root.add_child(_title)
	_title_sub = _label("", 18, C_DIM)
	_title_sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_sub.offset_top = 80
	_title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_sub.modulate.a = 0.0
	_root.add_child(_title_sub)

	# --- Затемнение поверх всего (и поверх постобработки) ---
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 80
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade)


func _label(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _center_bottom(l: Label, y: float) -> void:
	l.anchor_left = 0.5
	l.anchor_right = 0.5
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.offset_left = -500
	l.offset_right = 500
	l.offset_top = y - 30
	l.offset_bottom = y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _bar_back(pos: Vector2, size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0.55)
	r.anchor_top = 1.0
	r.anchor_bottom = 1.0
	r.position = pos
	r.offset_top = pos.y
	r.offset_bottom = pos.y + size.y
	r.offset_left = pos.x
	r.offset_right = pos.x + size.x
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _bar_fill(back: ColorRect, c: Color) -> ColorRect:
	var f := ColorRect.new()
	f.color = c
	f.anchor_bottom = 1.0
	f.anchor_right = 1.0
	f.offset_left = 2
	f.offset_top = 2
	f.offset_right = -2
	f.offset_bottom = -2
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(f)
	return f


func _set_fill(f: ColorRect, v: float) -> void:
	f.anchor_right = clampf(v, 0.0, 1.0)
	f.offset_right = -2 if v > 0.01 else 0
	f.visible = v > 0.005


# ================= API =================

func set_objective(text: String) -> void:
	_obj_label.text = text
	_obj_panel.visible = text != ""


func get_objective() -> String:
	return _obj_label.text


func set_health(v: float) -> void:
	_set_fill(_hp_fill, v)


func set_stamina(v: float, exhausted: bool) -> void:
	_set_fill(_st_fill, v)
	_st_fill.color = Color(0.7, 0.35, 0.25) if exhausted else Color(0.85, 0.8, 0.55)


func set_ammo(mag: int, reloading: bool) -> void:
	_ammo.text = "%d / ∞" % mag
	_reload.visible = reloading
	_ammo.add_theme_color_override("font_color", C_ACCENT if mag == 0 else C_TEXT)


func set_combat_visible(v: bool) -> void:
	_combat.visible = v


var aim_amount := 0.0


func set_aim(a: float) -> void:
	if absf(a - aim_amount) > 0.01:
		aim_amount = a
		_cross.queue_redraw()


func _draw_cross() -> void:
	var gap := lerpf(9.0, 4.0, aim_amount)
	var ln := 7.0
	var c := Color(1, 1, 1, lerpf(0.55, 0.95, aim_amount))
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		_cross.draw_line(d * gap, d * (gap + ln), Color(0, 0, 0, 0.6), 4.0)
		_cross.draw_line(d * gap, d * (gap + ln), c, 2.0)
	_cross.draw_circle(Vector2.ZERO, 1.5, c)


func show_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = text != ""


func hide_hint() -> void:
	_hint.visible = false


func get_hint() -> String:
	return _hint.text if _hint.visible else ""


func set_suspicion(v: float, alarm := false) -> void:
	_sus_box.visible = v > 0.01 or alarm
	_set_fill(_sus_fill, v)
	var c := C_ACCENT if (alarm or v > 0.7) else C_GOLD
	_sus_fill.color = c
	_sus_label.text = "ТРЕВОГА" if alarm else ("ПОДОЗРЕНИЕ" if v < 0.7 else "ВАС ВОТ-ВОТ ЗАМЕТЯТ")
	_sus_label.add_theme_color_override("font_color", c)


func flash_damage(amount: float) -> void:
	_vig = clampf(_vig + amount, 0.0, 0.6)


## Субтитр. «Говорящий|de» + «Немецкий|Перевод» — немецкая реплика с переводом.
func say(speaker: String, text: String, dur: float) -> void:
	_sub_id += 1
	var my := _sub_id
	_sub.text = format_line(speaker, text)
	var tw := create_tween()
	tw.tween_interval(dur)
	await tw.finished
	if my == _sub_id:
		_sub.text = ""


static func format_line(speaker: String, text: String) -> String:
	var sp := speaker
	var body := text
	if speaker.ends_with("|de"):
		sp = speaker.trim_suffix("|de") + " (нем.)"
		var parts := text.split("|")
		body = "«%s»\n[color=#d8cfb8]— %s[/color]" % [parts[0], parts[1] if parts.size() > 1 else ""]
	var col := "#e0a060" if sp.begins_with("Вера") else "#d9c58f"
	if sp.begins_with("Генерал") or sp.begins_with("Офицер"):
		col = "#c96a5a"
	return "[center][color=%s]%s:[/color] %s[/center]" % [col, sp, body]


func clear_subtitle() -> void:
	_sub_id += 1
	_sub.text = ""


func get_subtitle() -> String:
	return _sub.get_parsed_text()


func notice(text: String, dur := 2.5, color := C_TEXT) -> void:
	_notice.text = text
	_notice.add_theme_color_override("font_color", color)
	if _notice_tw:
		_notice_tw.kill()
	_notice_tw = create_tween()
	_notice_tw.tween_property(_notice, "modulate:a", 1.0, 0.2)
	_notice_tw.tween_interval(dur)
	_notice_tw.tween_property(_notice, "modulate:a", 0.0, 0.6)


func show_controls(text: String, dur := 8.0) -> void:
	_controls.text = text
	var tw := create_tween()
	tw.tween_property(_controls, "modulate:a", 1.0, 0.5)
	tw.tween_interval(dur)
	tw.tween_property(_controls, "modulate:a", 0.0, 1.0)


func title(text: String, sub: String, dur: float) -> void:
	_title.text = text
	_title_sub.text = sub
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_title, "modulate:a", 1.0, 0.8)
	tw.tween_property(_title_sub, "modulate:a", 1.0, 0.8).set_delay(0.4)
	tw.chain().tween_interval(dur)
	tw.chain().tween_property(_title, "modulate:a", 0.0, 0.8)
	tw.parallel().tween_property(_title_sub, "modulate:a", 0.0, 0.8)
	await tw.finished


## Затемнение: alpha 1 — чёрный экран. dur 0 — мгновенно.
func fade_to(alpha: float, dur: float) -> void:
	if dur <= 0.0:
		_fade.color.a = alpha
		return
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, dur)
	await tw.finished


func fade_alpha() -> float:
	return _fade.color.a


func set_marker(world_pos: Variant) -> void:
	marker_world = world_pos


func set_hud_visible(v: bool) -> void:
	_root.visible = v


# ---------- QTE ----------

func qte_show(key: String, prompt: String) -> void:
	_qte.visible = true
	_qte_key.text = key
	_qte_label.text = prompt
	_qte_state = {"p": 0.0, "a": 0.6, "b": 0.85, "res": ""}
	_qte.queue_redraw()


func qte_progress(p: float, a: float, b: float) -> void:
	_qte_state["p"] = p
	_qte_state["a"] = a
	_qte_state["b"] = b
	_qte.queue_redraw()


func qte_result(res: String) -> void:
	_qte_state["res"] = res
	_qte.queue_redraw()


func qte_hide() -> void:
	_qte.visible = false


func is_qte_visible() -> bool:
	return _qte.visible


func _draw_qte() -> void:
	if _qte_state.is_empty():
		return
	var p: float = _qte_state["p"]
	var a: float = _qte_state["a"]
	var b: float = _qte_state["b"]
	var res: String = _qte_state["res"]
	var r := 52.0
	_qte.draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(0, 0, 0, 0.6), 10.0)
	# Окно нажатия.
	_qte.draw_arc(Vector2.ZERO, r, -PI / 2 + TAU * a, -PI / 2 + TAU * b, 32, Color(C_GOLD, 0.85), 10.0)
	var in_win := p >= a and p <= b
	var c := C_TEXT
	if res == "ok":
		c = Color(0.55, 0.9, 0.6)
	elif res == "miss":
		c = C_ACCENT
	elif in_win:
		c = C_GOLD
	_qte.draw_arc(Vector2.ZERO, r - 12.0, -PI / 2, -PI / 2 + TAU * p, 48, c, 4.0)
	var ang := -PI / 2 + TAU * p
	_qte.draw_circle(Vector2(cos(ang), sin(ang)) * r, 7.0, c)
	_qte_key.add_theme_color_override("font_color", c)


func _process(delta: float) -> void:
	_vig = maxf(0.0, _vig - delta * 0.8)
	_vignette.color.a = _vig
	if marker_world != null and camera != null and is_instance_valid(camera) and camera.is_inside_tree():
		var wp: Vector3 = marker_world
		var vp := camera.get_viewport()
		var rect := vp.get_visible_rect().size
		var behind := camera.is_position_behind(wp)
		var sp := camera.unproject_position(wp)
		if behind:
			sp = rect - sp
			sp.y = rect.y - 60
		sp.x = clampf(sp.x, 40, rect.x - 40)
		sp.y = clampf(sp.y, 60, rect.y - 60)
		var dist := camera.global_position.distance_to(wp)
		_marker.text = "◆\n%d м" % int(dist)
		_marker.position = sp - Vector2(60, 12)
		_marker.visible = true
		_marker.modulate.a = clampf((dist - 3.0) / 6.0, 0.0, 0.85)
	else:
		_marker.visible = false
