extends CanvasLayer
## HUD главы Веры. Всё строится кодом. Слои: HUD — 50, затемнение — 80.
## Здоровье, стамина, патроны, цель, подсказка «E», шкала подозрения,
## субтитры, уведомления, метка цели в мире, QTE, вспышка урона.

const C_TEXT := Color(0.93, 0.9, 0.82)
const C_DIM := Color(0.7, 0.68, 0.6)
const C_ACCENT := Color(0.86, 0.3, 0.22)
const C_GOLD := Color(0.95, 0.78, 0.38)

# ---- Диалоги: панель как у Евфросинии (геометрия, шрифт Jura, печать текста
# со звуком), но в военной гамме — хаки, олива, выцветшая шинель. ----
const FONT_JURA := preload("res://chapters/intro/fonts/Jura-Variable.ttf")
const SND_TYPE := preload("res://chapters/intro/sounds/769733__newlocknew__uidata_on-screen-display-7_em.wav")
const REVEAL_CPS := 52.0
const Voice := preload("res://chapters/vera/scripts/voice.gd")
const VOICE_DB := -7.0
const THOUGHT_DB := -15.0        ## мысли Веры (реплика в скобках) — почти про себя
const D_BG := Color(0.052, 0.056, 0.044, 0.93)        # тёмная олива
const D_BORDER := Color(0.56, 0.55, 0.38, 0.32)       # хаки
const D_LINE := Color(0.90, 0.88, 0.80)               # текст
const D_TRANSL := Color(0.70, 0.69, 0.60)             # перевод немецкой реплики
const D_VERA := Color(0.88, 0.66, 0.38)               # охра — Вера
const D_ENEMY := Color(0.80, 0.36, 0.30)              # выцветший красный — немцы
const D_ALLY := Color(0.58, 0.70, 0.44)               # полевой зелёный — свои
const D_OTHER := Color(0.78, 0.74, 0.58)              # хаки — остальные
const ENEMY_SPEAKERS := ["Штурмбаннфюрер", "Офицер", "Солдат", "Патрульный"]
const ALLY_SPEAKERS := ["Партизан", "Связной"]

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
var _dlg: Panel
var _dlg_div: ColorRect
var _dlg_speaker: Label
var _dlg_line: RichTextLabel
var _dlg_tw: Tween
var _type_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _bark: RichTextLabel
var _bark_tw: Tween
var _font_body: FontVariation
var _font_tag: FontVariation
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
var _blood: Control
var _splats: Array = []   # кровь на экране: {p, r, drops, life, max}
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
	_blood = Control.new()
	_blood.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blood.draw.connect(_draw_blood)
	_root.add_child(_blood)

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
	# Правый верхний угол: низ экрана отдан под панель реплик.
	var hp_back := _bar_back_tr(-288, 44, Vector2(260, 14))
	_combat.add_child(hp_back)
	_hp_fill = _bar_fill(hp_back, Color(0.75, 0.2, 0.17))
	var hl := _label("ЗДОРОВЬЕ", 12, C_DIM)
	hl.position = Vector2(0, -18)
	hp_back.add_child(hl)
	_st_back = _bar_back_tr(-288, 64, Vector2(260, 8))
	_combat.add_child(_st_back)
	_st_fill = _bar_fill(_st_back, Color(0.85, 0.8, 0.55))
	var sl := _label("СТАМИНА", 11, C_DIM)
	sl.position = Vector2(-62, -6)
	_st_back.add_child(sl)

	_ammo = _label("8 / ∞", 30, C_TEXT)
	_ammo.anchor_left = 1.0
	_ammo.anchor_right = 1.0
	_ammo.offset_left = -200
	_ammo.offset_right = -28
	_ammo.offset_top = 76
	_ammo.offset_bottom = 116
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combat.add_child(_ammo)
	_reload = _label("ПЕРЕЗАРЯДКА", 14, C_GOLD)
	_reload.anchor_left = 1.0
	_reload.anchor_right = 1.0
	_reload.offset_left = -200
	_reload.offset_right = -28
	_reload.offset_top = 116
	_reload.offset_bottom = 136
	_reload.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reload.visible = false
	_combat.add_child(_reload)

	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	_cross.visible = false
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
	_sub.visible = false   # старые субтитры: текст держим для проверок, показывает панель
	_root.add_child(_sub)
	_build_dialogue()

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


## Полоса, привязанная к правому верхнему углу (x — от правого края).
func _bar_back_tr(x: float, y: float, size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0.55)
	r.anchor_left = 1.0
	r.anchor_right = 1.0
	r.offset_left = x
	r.offset_right = x + size.x
	r.offset_top = y
	r.offset_bottom = y + size.y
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


## Прицел виден, только пока Вера целится (ПКМ); проявляется вместе с камерой.
func set_aim(a: float) -> void:
	if absf(a - aim_amount) > 0.01:
		aim_amount = a
		_cross.visible = a > 0.05
		_cross.queue_redraw()


func _draw_cross() -> void:
	var gap := lerpf(9.0, 4.0, aim_amount)
	var ln := 7.0
	var c := Color(1, 1, 1, 0.95 * aim_amount)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		_cross.draw_line(d * gap, d * (gap + ln), Color(0, 0, 0, 0.6 * aim_amount), 4.0)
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


## Мини-эффект ранения: несколько кровавых брызг у края экрана, тают ~1 с.
func blood_hit(strength := 0.6) -> void:
	var sz := _blood.size if _blood.size.x > 10 else Vector2(1280, 720)
	var n := 1 + int(round(strength * 2.0))
	for i in n:
		var side := randi() % 4
		var p := Vector2.ZERO
		match side:
			0: p = Vector2(randf_range(0.0, 0.18) * sz.x, randf_range(0.1, 0.9) * sz.y)
			1: p = Vector2(randf_range(0.82, 1.0) * sz.x, randf_range(0.1, 0.9) * sz.y)
			2: p = Vector2(randf_range(0.1, 0.9) * sz.x, randf_range(0.0, 0.15) * sz.y)
			_: p = Vector2(randf_range(0.1, 0.9) * sz.x, randf_range(0.85, 1.0) * sz.y)
		var r := randf_range(26.0, 54.0) * (0.7 + strength * 0.5) * sz.y / 720.0
		var drops: Array = []
		for k in randi_range(6, 11):
			var a := randf() * TAU
			var d := r * randf_range(0.7, 2.3)
			drops.append([Vector2(cos(a), sin(a)) * d, r * randf_range(0.08, 0.26)])
		var life := randf_range(0.9, 1.4)
		_splats.append({"p": p, "r": r, "drops": drops, "life": life, "max": life})
	if _splats.size() > 12:
		_splats = _splats.slice(_splats.size() - 12)
	_blood.queue_redraw()


func blood_count() -> int:
	return _splats.size()


func _draw_blood() -> void:
	for sp in _splats:
		var k: float = clampf(sp["life"] / sp["max"], 0.0, 1.0)
		var a := k * k * 0.85
		var c := Color(0.42, 0.02, 0.03, a)
		var cd := Color(0.25, 0.0, 0.01, a)
		var p: Vector2 = sp["p"]
		var r: float = sp["r"]
		_blood.draw_circle(p, r, cd)
		_blood.draw_circle(p + Vector2(r * 0.15, -r * 0.1), r * 0.78, c)
		for d in sp["drops"]:
			var dp: Vector2 = p + (d[0] as Vector2)
			_blood.draw_circle(dp, d[1], c)
			# Подтёк вниз.
			_blood.draw_line(dp, dp + Vector2(0, (d[1] as float) * 3.0 * (1.0 - k + 0.3)), c, (d[1] as float) * 0.8)


func _build_dialogue() -> void:
	_font_body = FontVariation.new()
	_font_body.base_font = FONT_JURA
	_font_body.variation_opentype = {&"wght": 500}
	_font_tag = FontVariation.new()
	_font_tag.base_font = FONT_JURA
	_font_tag.variation_opentype = {&"wght": 600}
	_font_tag.spacing_glyph = 1
	_type_player = AudioStreamPlayer.new()
	_type_player.stream = SND_TYPE
	_type_player.volume_db = -20.0        # печать — под голосом, не поверх него
	add_child(_type_player)
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "Voice"
	add_child(_voice_player)
	# Выкрики немцев: строка над панелью реплик, диалог не перебивает.
	_bark = RichTextLabel.new()
	_bark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark.bbcode_enabled = true
	_bark.scroll_active = false
	_bark.anchor_right = 1.0
	_bark.anchor_top = 1.0
	_bark.anchor_bottom = 1.0
	_bark.offset_top = -138.0
	_bark.offset_bottom = -102.0
	_bark.add_theme_font_override("normal_font", _font_body)
	_bark.add_theme_font_size_override("normal_font_size", 19)
	_bark.add_theme_color_override("default_color", D_LINE)
	_bark.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_bark.add_theme_constant_override("outline_size", 6)
	_bark.modulate.a = 0.0
	_root.add_child(_bark)

	_dlg = Panel.new()
	_dlg.name = "Dialogue"
	_dlg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg.anchor_left = 0.055
	_dlg.anchor_right = 0.945
	_dlg.anchor_top = 1.0
	_dlg.anchor_bottom = 1.0
	_dlg.offset_top = -96.0
	_dlg.offset_bottom = -22.0
	var sk := StyleBoxFlat.new()
	sk.bg_color = D_BG
	sk.set_border_width_all(1)
	sk.border_color = D_BORDER
	sk.set_corner_radius_all(2)
	sk.shadow_color = Color(0, 0, 0, 0.35)
	sk.shadow_size = 12
	_dlg.add_theme_stylebox_override("panel", sk)
	_dlg.visible = false
	_root.add_child(_dlg)
	# Тонкая планка-«погон» слева сверху — военная деталь.
	var strip := ColorRect.new()
	strip.color = Color(D_BORDER, 0.55)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.position = Vector2(0, 0)
	strip.size = Vector2(124, 2)
	_dlg.add_child(strip)
	_dlg_div = ColorRect.new()
	_dlg_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_div.anchor_bottom = 1.0
	_dlg_div.offset_left = 124
	_dlg_div.offset_right = 125
	_dlg_div.offset_top = 12
	_dlg_div.offset_bottom = -12
	_dlg_div.color = Color(D_BORDER, 0.5)
	_dlg.add_child(_dlg_div)
	_dlg_speaker = Label.new()
	_dlg_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_speaker.anchor_bottom = 1.0
	_dlg_speaker.offset_left = 8
	_dlg_speaker.offset_right = 116
	_dlg_speaker.offset_top = 8
	_dlg_speaker.offset_bottom = -8
	_dlg_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dlg_speaker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dlg_speaker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_speaker.add_theme_font_override("font", _font_tag)
	_dlg_speaker.add_theme_font_size_override("font_size", 16)
	_dlg.add_child(_dlg_speaker)
	_dlg_line = RichTextLabel.new()
	_dlg_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_line.bbcode_enabled = true
	_dlg_line.scroll_active = false
	_dlg_line.anchor_right = 1.0
	_dlg_line.anchor_bottom = 1.0
	_dlg_line.offset_left = 140
	_dlg_line.offset_right = -24
	_dlg_line.offset_top = 10
	_dlg_line.offset_bottom = -8
	_dlg_line.add_theme_font_override("normal_font", _font_body)
	_dlg_line.add_theme_font_size_override("normal_font_size", 19)
	_dlg_line.add_theme_color_override("default_color", D_LINE)
	_dlg_line.add_theme_constant_override("line_separation", 2)
	_dlg.add_child(_dlg_line)


static func speaker_color(sp: String) -> Color:
	if sp.begins_with("Вера"):
		return D_VERA
	for e in ENEMY_SPEAKERS:
		if sp.begins_with(e):
			return D_ENEMY
	for a in ALLY_SPEAKERS:
		if sp.begins_with(a):
			return D_ALLY
	return D_OTHER


## Имя в узкой колонке: длинное звание сокращаем до фамилии.
static func short_name(sp: String) -> String:
	var parts := sp.split(" ", false)
	if sp.length() > 12 and parts.size() > 1:
		return parts[parts.size() - 1]
	return sp


## Реплика. «Говорящий|de» + «Немецкий|Перевод» — немецкая реплика с переводом.
func say(speaker: String, text: String, dur: float) -> void:
	_sub_id += 1
	var my := _sub_id
	_sub.text = format_line(speaker, text)
	_show_dialogue(speaker, text, dur)
	var tw := create_tween()
	tw.tween_interval(dur)
	await tw.finished
	if my == _sub_id:
		_sub.text = ""
		_hide_dialogue()


func _show_dialogue(speaker: String, text: String, hold := 4.0) -> void:
	var de := speaker.ends_with("|de")
	var sp := speaker.trim_suffix("|de")
	var col := speaker_color(sp)
	var inner := sp == "Вера" and text.begins_with("(")
	var name_txt := short_name(sp).to_upper()
	if de:
		name_txt += "\nНЕМ."
	_dlg_speaker.text = name_txt
	_dlg_speaker.add_theme_font_size_override("font_size", 16 if name_txt.length() <= 9 else 13)
	_dlg_speaker.add_theme_color_override("font_color", col)
	_dlg_div.color = Color(col, 0.45)
	var body := text
	if de:
		var parts := text.split("|")
		body = "«%s»\n[color=#%s]— %s[/color]" % [parts[0], D_TRANSL.to_html(false), parts[1] if parts.size() > 1 else ""]
	elif inner:
		body = "[i][color=#%s]%s[/color][/i]" % [D_TRANSL.to_html(false), text]
	var was_same := _dlg.visible and _dlg_line.text == body
	_dlg_line.text = body
	_dlg.visible = true
	if was_same:
		return
	# Печать текста, как у Евфросинии.
	if _dlg_tw:
		_dlg_tw.kill()
	var plain_len := _dlg_line.get_parsed_text().length()
	var keep := 0
	# Если это продолжение прошлой реплики (ответ Веры по кускам) — печатаем только новое.
	if _dlg_line.has_meta("prev") and text.begins_with(String(_dlg_line.get_meta("prev"))):
		keep = String(_dlg_line.get_meta("prev")).length()
	_dlg_line.set_meta("prev", text)
	_dlg_line.visible_characters = keep
	var dur := clampf(float(plain_len - keep) / REVEAL_CPS, 0.2, 2.4)
	if _type_player:
		_type_player.pitch_scale = randf_range(0.96, 1.04)
		_type_player.play()
	_mumble(sp, (text.split("|")[0] if de else text).substr(keep), hold, inner)
	_dlg_tw = create_tween()
	_dlg_tw.tween_property(_dlg_line, "visible_characters", plain_len, dur)
	_dlg_tw.tween_callback(func() -> void:
		_dlg_line.visible_characters = -1
		if _type_player:
			_type_player.stop())


## Говорящий бормочет реплику своим голосом (scripts/voice.gd).
func _mumble(speaker: String, text: String, hold: float, thought: bool) -> void:
	var snd := Voice.utterance(Voice.for_speaker(speaker), text, maxf(0.4, hold - 0.4))
	if snd == null:
		return
	_voice_player.stream = snd
	_voice_player.volume_db = THOUGHT_DB if thought else VOICE_DB
	_voice_player.pitch_scale = randf_range(0.98, 1.02)
	_voice_player.play()


## Выкрик врага: «немецкий» — перевод. Новый сменяет старый.
func bark(de: String, ru: String, dur := 2.6) -> void:
	_bark.text = "[center][color=#%s]Солдат:[/color] «%s» [color=#%s]— %s[/color][/center]" % [
		D_ENEMY.to_html(false), de, D_TRANSL.to_html(false), ru]
	if _bark_tw:
		_bark_tw.kill()
	_bark_tw = create_tween()
	_bark_tw.tween_property(_bark, "modulate:a", 1.0, 0.12)
	_bark_tw.tween_interval(dur)
	_bark_tw.tween_property(_bark, "modulate:a", 0.0, 0.5)


func _hide_dialogue() -> void:
	if _voice_player:
		_voice_player.stop()
	if _dlg_tw:
		_dlg_tw.kill()
		_dlg_tw = null
	if _type_player:
		_type_player.stop()
	_dlg.visible = false
	_dlg_line.text = ""
	_dlg_line.remove_meta("prev")


func dialogue_visible() -> bool:
	return _dlg.visible


static func format_line(speaker: String, text: String) -> String:
	var sp := speaker
	var body := text
	if speaker.ends_with("|de"):
		sp = speaker.trim_suffix("|de") + " (нем.)"
		var parts := text.split("|")
		body = "«%s»\n[color=#d8cfb8]— %s[/color]" % [parts[0], parts[1] if parts.size() > 1 else ""]
	var col := "#e0a060" if sp.begins_with("Вера") else "#d9c58f"
	if sp.begins_with("Штурмбаннфюрер") or sp.begins_with("Офицер"):
		col = "#c96a5a"
	return "[center][color=%s]%s:[/color] %s[/center]" % [col, sp, body]


func clear_subtitle() -> void:
	_sub_id += 1
	_sub.text = ""
	_hide_dialogue()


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

func qte_show(key: String, prompt: String, step := 0, steps := 0) -> void:
	_qte.visible = true
	_qte_key.text = key
	_qte_key.position = Vector2(-90, -14)
	_qte_label.text = _qte_step_text(prompt, step, steps)
	_qte_state = {"mode": "ring", "p": 0.0, "a": 0.6, "b": 0.85, "res": ""}
	_qte.queue_redraw()


## QTE «мотать головой»: мышь влево-вправо, need — сколько рывков нужно.
func qte_show_shake(prompt: String, need: int, step := 0, steps := 0) -> void:
	_qte.visible = true
	_qte_key.text = "◀  МЫШЬ  ▶"
	_qte_key.position = Vector2(-90, -66)
	_qte_label.text = _qte_step_text(prompt, step, steps)
	_qte_state = {"mode": "shake", "t": 0.0, "n": 0, "need": need, "x": 0.0, "dir": 0, "res": ""}
	_qte.queue_redraw()


## t — доля оставшегося времени (1 → 0), n — сделано рывков, x — положение головы -1..1,
## dir — какую сторону ждём (-1 влево, 1 вправо, 0 любую).
func qte_shake(t: float, n: int, x: float, dir: int) -> void:
	_qte_state["t"] = t
	_qte_state["n"] = n
	_qte_state["x"] = x
	_qte_state["dir"] = dir
	_qte.queue_redraw()


func _qte_step_text(prompt: String, step: int, steps: int) -> String:
	if steps > 1:
		return "%s  ·  %d/%d" % [prompt, step + 1, steps]
	return prompt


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
	if _qte_state.get("mode", "ring") == "shake":
		_draw_qte_shake()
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


func _draw_qte_shake() -> void:
	var t: float = _qte_state["t"]
	var n: int = _qte_state["n"]
	var need: int = _qte_state["need"]
	var x: float = _qte_state["x"]
	var dir: int = _qte_state["dir"]
	var res: String = _qte_state["res"]
	var w := 170.0
	var c := C_TEXT
	if res == "ok":
		c = Color(0.55, 0.9, 0.6)
	elif res == "miss":
		c = C_ACCENT
	# Шкала поворота головы и зоны, до которых надо доворачивать.
	_qte.draw_rect(Rect2(-w, -6, w * 2, 12), Color(0, 0, 0, 0.6))
	var zl := Color(C_GOLD, 0.95 if dir <= 0 else 0.25)
	var zr := Color(C_GOLD, 0.95 if dir >= 0 else 0.25)
	_qte.draw_rect(Rect2(-w, -6, w * 0.22, 12), zl)
	_qte.draw_rect(Rect2(w * 0.78, -6, w * 0.22, 12), zr)
	_qte.draw_line(Vector2(0, -12), Vector2(0, 12), Color(C_DIM, 0.6), 2.0)
	_qte.draw_circle(Vector2(clampf(x, -1.0, 1.0) * w, 0), 9.0, c)
	# Стрелки: какую сторону ждём.
	var al := Color(C_GOLD if dir <= 0 else C_DIM, 1.0 if dir <= 0 else 0.35)
	var ar := Color(C_GOLD if dir >= 0 else C_DIM, 1.0 if dir >= 0 else 0.35)
	_qte.draw_colored_polygon(PackedVector2Array([Vector2(-w - 28, 0), Vector2(-w - 12, -11), Vector2(-w - 12, 11)]), al)
	_qte.draw_colored_polygon(PackedVector2Array([Vector2(w + 28, 0), Vector2(w + 12, -11), Vector2(w + 12, 11)]), ar)
	# Счётчик рывков.
	var gap := 18.0
	var x0 := -gap * float(need - 1) * 0.5
	for k in need:
		var on := k < n
		_qte.draw_circle(Vector2(x0 + gap * k, 30), 5.5, c if on else Color(0, 0, 0, 0.6))
		if not on:
			_qte.draw_arc(Vector2(x0 + gap * k, 30), 5.5, 0, TAU, 16, Color(C_DIM, 0.7), 1.5)
	# Время.
	_qte.draw_rect(Rect2(-w, 46, w * 2, 4), Color(0, 0, 0, 0.6))
	_qte.draw_rect(Rect2(-w, 46, w * 2 * clampf(t, 0.0, 1.0), 4), C_ACCENT if t < 0.3 else C_GOLD)
	_qte_key.add_theme_color_override("font_color", c)


func _process(delta: float) -> void:
	_vig = maxf(0.0, _vig - delta * 0.8)
	_vignette.color.a = _vig
	if not _splats.is_empty():
		for sp in _splats:
			sp["life"] -= delta
		_splats = _splats.filter(func(sp) -> bool: return sp["life"] > 0.0)
		_blood.queue_redraw()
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
