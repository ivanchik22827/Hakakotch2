extends Node3D
## Граница симуляции «НИТЬ»: стена с белорусскими ASCII-глифами и искажением
## фона в стиле переходов интро (использует belarusian_glyphs.png).

const GLYPH_ATLAS := preload("res://chapters/intro/belarusian_glyphs.png")

@export var refresh_interval := 0.12


func _ready() -> void:
	for m in _materials():
		(m as ShaderMaterial).set_shader_parameter("glyph_atlas", GLYPH_ATLAS)


func _materials() -> Array:
	var out := []
	for c in get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).get_active_material(0)
			if m is ShaderMaterial:
				out.append(m)
	return out


## Усилить проявление стены (для финала).
func set_strength(a: float) -> void:
	for m in _materials():
		(m as ShaderMaterial).set_shader_parameter("alpha_mul", a)
