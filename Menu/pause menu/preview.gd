extends ColorRect
## F6 only. A moving test image, independent of every gameplay scene.

var time := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	material.shader = preload("res://Menu/pause menu/dusk.gdshader")
	material.set_shader_parameter("bird", preload("res://Menu/stork.png"))
	var hint := Label.new()
	hint.text = "[ ESC ]   ПАУЗА"
	hint.add_theme_font_override("font", preload("res://chapters/intro/fonts/JetBrainsMono-Medium.ttf"))
	hint.add_theme_color_override("font_color", Color("f5eace"))
	hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position.y -= 32.

func _process(delta: float) -> void:
	time += delta
	material.set_shader_parameter("clock", time)
