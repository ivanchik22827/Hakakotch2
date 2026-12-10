extends Node3D
## Граница симуляции «НИТЬ»: сплошная стена из мелких знаков (кириллица,
## включая ў и і). Знаки рисуются сеткой без пропусков в SubViewport;
## текстура бесшовно повторяется по всем стенам-квадам (дети этого узла).

const POOL := "АБВГДЕЁЖЗІЙКЛМНОПРСТУЎФХЦЧШЫЬЭЮЯабвгдежзіклмнопрстуўфхцчшыэюя0123456789"
const TEX := Vector2i(512, 512)
const CELL := 16   # 32 × 32 знака, сетка ровно заполняет текстуру

@export var refresh_interval := 0.12

var _vp: SubViewport
var _grid: GlyphGrid
var _timer := 0.0


class GlyphGrid:
	extends Control
	var cols := 32
	var rows := 32
	var cell := 16
	var chars: PackedStringArray = []
	var bright: PackedFloat32Array = []
	var rng := RandomNumberGenerator.new()
	var font: Font

	func setup(c: int, r: int, cs: int) -> void:
		cols = c
		rows = r
		cell = cs
		rng.seed = 1125
		font = ThemeDB.fallback_font
		for i in cols * rows:
			chars.append(POOL[rng.randi() % POOL.length()])
			bright.append(rng.randf_range(0.45, 1.0))

	func mutate(n: int) -> void:
		for k in n:
			var i := rng.randi() % chars.size()
			chars[i] = POOL[rng.randi() % POOL.length()]
			bright[i] = rng.randf_range(0.45, 1.0)
		queue_redraw()

	func _draw() -> void:
		var fs := int(cell * 0.82)
		for r in rows:
			for c in cols:
				var i := r * cols + c
				var p := Vector2(c * cell + cell * 0.18, r * cell + cell * 0.84)
				draw_string(font, p, chars[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, bright[i]))


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.name = "_GlyphViewport"
	_vp.size = TEX
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_grid = GlyphGrid.new()
	_grid.size = Vector2(TEX)
	_grid.setup(TEX.x / CELL, TEX.y / CELL, CELL)
	_vp.add_child(_grid)
	var tex := _vp.get_texture()
	for m in _materials():
		m.set_shader_parameter("glyphs", tex)


func _materials() -> Array:
	var out := []
	for c in get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).get_active_material(0)
			if m is ShaderMaterial:
				out.append(m)
	return out


func _process(delta: float) -> void:
	_timer += delta
	if _timer < refresh_interval:
		return
	_timer = 0.0
	_grid.mutate(6)  # стена «дышит»: несколько знаков меняются


## Усилить проявление стены (для финала).
func set_strength(a: float) -> void:
	for m in _materials():
		(m as ShaderMaterial).set_shader_parameter("alpha_mul", a)
