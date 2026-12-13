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
const D_BG := Color(0.018, 0.025, 0.022, 0.95)        # тёмная олива
const D_BORDER := Color(0.86, 0.82, 0.69, 0.54)       # хаки
const D_LINE := Color(0.90, 0.88, 0.80)               # текст
const D_TRANSL := Color(0.84, 0.81, 0.73)             # перевод немецкой реплики
const D_VERA := Color(0.68, 0.84, 1.0)               # охра — Вера
const D_ENEMY := Color(0.97, 0.45, 0.39)              # выцветший красный — немцы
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
@export var dialogue_theme: Theme
var _dlg_div: ColorRect
var _dlg_speaker: Label
var _dlg_line: RichTextLabel
var _dlg_tw: Tween
var _type_player: AudioStreamPlayer
var _font_body: FontVariation
var _font_tag: FontVariation
var _notice: Label
var _title: Label
var _title_sub: Label
var _vignette: ColorRect
var _marker: Label
var _qte: QteRing
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _combat: Control
var _controls: Label

var _sub_id := 0
var _advance := false
var _next: Label
var _notice_tw: Tween
var _vig := 0.0
var _blood: Control
var _splats: Array = []   # кровь на экране: {p, r, drops, life, max}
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
	if get_parent().sound_enabled:
		_type_player = AudioStreamPlayer.new()
		_type_player.stream = SND_TYPE
		_type_player.volume_db = -9.0
		add_child(_type_player)

	_dlg = Panel.new()
	_dlg.name = "Dialogue"
	_dlg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg.anchor_left = 0.055
	_dlg.anchor_right = 0.945
	_dlg.anchor_top = 1.0
	_dlg.anchor_bottom = 1.0
	_dlg.offset_top = -120.0
	_dlg.offset_bottom = -22.0
	var sk := StyleBoxFlat.new()
	sk.bg_color = D_BG
	sk.set_border_width_all(1)
	sk.border_color = D_BORDER
	sk.set_corner_radius_all(2)
	sk.shadow_color = Color(0, 0, 0, 0.35)
	sk.shadow_size = 12
	if dialogue_theme:
		var plate := dialogue_theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
		sk.bg_color = plate.bg_color
		sk.border_color = plate.border_color
		sk.shadow_color = plate.shadow_color
	_dlg.add_theme_stylebox_override("panel", sk)
	_dlg.visible = false
	_root.add_child(_dlg)
	# Тонкая планка-«погон» слева сверху — военная деталь.
	var strip := ColorRect.new()
	strip.color = Color(sk.border_color, 0.55)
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
	_dlg_div.color = Color(sk.border_color, 0.5)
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
	_dlg_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dlg_line.scroll_active = false
	_dlg_line.anchor_right = 1.0
	_dlg_line.anchor_bottom = 1.0
	_dlg_line.offset_left = 140
	_dlg_line.offset_right = -138
	_dlg_line.offset_top = 10
	_dlg_line.offset_bottom = -8
	_dlg_line.add_theme_font_override("normal_font", _font_body)
	_dlg_line.add_theme_font_size_override("normal_font_size", 21)
	var line_color := dialogue_theme.get_color("font_color", "Label") if dialogue_theme else D_LINE
	_dlg_line.add_theme_color_override("default_color", line_color)
	_dlg_line.add_theme_constant_override("line_separation", 2)
	_dlg.add_child(_dlg_line)
	_next = Label.new()
	_next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_next.offset_left = -127
	_next.offset_right = -12
	_next.offset_top = -20
	_next.offset_bottom = 20
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next.add_theme_font_override("font", _font_tag)
	_next.add_theme_font_size_override("font_size", 14)
	_next.add_theme_color_override("font_color", Color(line_color, 0.7))
	_dlg.add_child(_next)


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


## Первое нажатие допечатывает реплику, второе открывает следующую.
func advance_line() -> void:
	if not _dlg.visible:
		return
	if _dlg_line.visible_characters >= 0:
		_dlg_tw.kill()
		_dlg_line.visible_characters = -1
		if _type_player:
			_type_player.stop()
	else:
		_advance = true


## Реплика. «Говорящий|de» + «Немецкий|Перевод» — немецкая реплика с переводом.
func say(speaker: String, text: String, dur: float) -> void:
	_sub_id += 1
	var my := _sub_id
	_advance = false
	_next.text = Game.next_label("ДАЛЕЕ")
	_sub.text = format_line(speaker, text)
	_show_dialogue(speaker, text)
	while my == _sub_id and not _advance and dur > 0.0:
		await Game.frame()
		dur -= get_process_delta_time()
	if my == _sub_id:
		_sub.text = ""
		_hide_dialogue()


func _show_dialogue(speaker: String, text: String) -> void:
	var de := speaker.ends_with("|de")
	var sp := speaker.trim_suffix("|de")
	var col := dialogue_theme.get_color("font_color", "Tag") if dialogue_theme else speaker_color(sp)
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
	_dlg_tw = create_tween()
	_dlg_tw.tween_property(_dlg_line, "visible_characters", plain_len, dur)
	_dlg_tw.tween_callback(func() -> void:
		_dlg_line.visible_characters = -1
		if _type_player:
			_type_player.stop())


func _hide_dialogue() -> void:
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

# Local copy of the Euphrosyne widget. Only timed presses need an extra window.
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
	var timing := Vector2.ZERO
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

			if timing.y > timing.x:
				var end := card.end.x - 8.0
				var width := box_w - 16.0
				draw_rect(Rect2(end - width * timing.y, card.position.y + 4.0, width * (timing.y-timing.x), 8.0), Color(0.36,0.78,0.55,0.85))
				var cursor := end - width * progress
				draw_line(Vector2(cursor,c.y-60),Vector2(cursor,c.y-46),linen,3.0)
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


func qte_show(key: String, prompt: String, step := 0, steps := 0, sequence: Array = []) -> void:
	_qte.active = true
	_qte.hint = prompt
	_qte.timing = Vector2.ZERO
	_qte.progress = 0.0
	_qte.charge = float(step) / maxi(steps,1)
	_qte.steps = []
	if sequence.is_empty():
		_qte.steps.append({"label": key})
		_qte.key_idx = 0
		if steps > 1:
			_qte.hint += "   %d / %d" % [step+1, steps]
	else:
		for code in sequence:
			_qte.steps.append({"label": OS.get_keycode_string(code)})
		_qte.key_idx = step

func qte_show_shake(prompt: String, need: int, step := 0, steps := 0) -> void:
	qte_show("", prompt, step, steps)
	_qte.steps.clear()
	for i in need:
		_qte.steps.append({"label": "↔"})

func qte_shake(t: float, n: int, x: float, dir: int) -> void:
	_qte.progress = 1.0 - t
	if n != _qte.key_idx:
		_qte.hit_tremor = 1.0
	_qte.key_idx = n
	for i in range(n, _qte.steps.size()):
		var direction := dir if (i-n)%2 == 0 else -dir
		_qte.steps[i].label = "←" if direction < 0 else "→" if direction > 0 else "↔"
		_qte.steps[i].held = i == n and absf(x) > 0.3

func qte_progress(p: float, a: float, b: float) -> void:
	_qte.progress = p
	if b < 1.0:
		_qte.timing = Vector2(a,b)

func qte_result(res: String) -> void:
	if res == "ok":
		_qte.hit_tremor = 1.0
	else:
		_qte.miss_flash = 1.0

func qte_hide() -> void:
	_qte.active = false
	if _qte.hit_tremor > 0:
		_qte.flash = 1.0

func is_qte_visible() -> bool:
	return _qte.active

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
