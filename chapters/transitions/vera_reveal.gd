extends CanvasLayer

# Same animated veil on both sides of the chapter change.
const ATLAS := preload("res://chapters/intro/belarusian_glyphs.png")
var fx := ShaderMaterial.new()


func _init() -> void:
	name = "VeraReveal"
	layer = 120
	var screen := ColorRect.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.shader = preload("res://chapters/euphrosyne/shaders/glitch.gdshader")
	fx.set_shader_parameter("glyph_atlas", ATLAS)
	fx.set_shader_parameter("intensity", 1.0)
	fx.set_shader_parameter("break_lvl", 1.0)
	fx.set_shader_parameter("rupture", 0.81)
	fx.set_shader_parameter("detach_world", 1.0)
	screen.material = fx
	add_child(screen)


func reveal() -> void:
	await get_tree().process_frame
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: fx.set_shader_parameter("reveal_world", v), 0.0, 1.0, 2.85)
	await tw.finished
	queue_free()
