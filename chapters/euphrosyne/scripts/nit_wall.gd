extends Node3D
## Граница симуляции «НИТЬ»: рисует мелкие знаки (кириллица, включая ў и і)
## в SubViewport и отдаёт текстуру шейдеру стен-квадов (дети этого узла).

const POOL := "АБВГДЕЁЖЗІЙКЛМНОПРСТУЎФХЦЧШЫЬЭЮЯабвгдежзіклмнопрстуўфхцчшыэюя0123456789·:/"
const COLS := 64
const ROWS := 26

@export var glyph_size := 18
@export var refresh_interval := 0.18

var _vp: SubViewport
var _label: Label
var _rows: PackedStringArray = []
var _timer := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1125
	_vp = SubViewport.new()
	_vp.name = "_GlyphViewport"
	_vp.size = Vector2i(1024, 512)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_label = Label.new()
	var ls := LabelSettings.new()
	ls.font_size = glyph_size
	ls.font_color = Color.WHITE
	ls.line_spacing = 1
	_label.label_settings = ls
	_label.position = Vector2(4, 0)
	_vp.add_child(_label)
	for r in ROWS:
		_rows.append(_rand_row())
	_label.text = "\n".join(_rows)
	var tex := _vp.get_texture()
	for c in get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).get_active_material(0)
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("glyphs", tex)


func _rand_row() -> String:
	var s := ""
	for i in COLS:
		s += POOL[_rng.randi() % POOL.length()] if _rng.randf() > 0.12 else " "
	return s


func _process(delta: float) -> void:
	_timer += delta
	if _timer < refresh_interval:
		return
	_timer = 0.0
	# Меняем несколько знаков — стена «дышит».
	for k in 3:
		var r := _rng.randi() % ROWS
		var row := _rows[r]
		var i := _rng.randi() % COLS
		row[i] = POOL[_rng.randi() % POOL.length()]
		_rows[r] = row
	_label.text = "\n".join(_rows)


## Усилить проявление стены (для финала).
func set_strength(a: float) -> void:
	for c in get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).get_active_material(0)
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("alpha_mul", a)
