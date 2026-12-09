extends SceneTree
## Run with a rendering driver and --script res://addons/vfx_forge/effects/explosion/verify_controls.gd.

const Catalog := preload("../../catalog.gd")
const Effect := preload("effect.gd")
const RECIPE_PATH := "res://addons/vfx_forge/recipes/explosion_cinderburst.json"


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("This check needs a rendering driver.")
		return
	var result := Catalog.read_recipe(RECIPE_PATH)
	if not result.ok:
		_fail(str(result))
		return

	root.size = Vector2i(320, 240)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(3, 2, 5)
	camera.look_at(Vector3(0, 0.75, 0))
	camera.current = true

	var effect := Effect.new()
	root.add_child(effect)
	var recipe: Dictionary = result.recipe
	var no_flash := recipe.duplicate(true)
	no_flash.params.flash_intensity.points = [{"x": 0.0, "y": 0.0}, {"x": 1.0, "y": 0.0}]
	var blue_flame := recipe.duplicate(true)
	blue_flame.params.flame_gradient.points = [
		{"position": 0.0, "color": [0.05, 0.28, 1.0, 1.0]},
		{"position": 1.0, "color": [0.05, 0.28, 1.0, 1.0]},
	]

	var flash := await _render(effect, recipe, 0.012)
	var dark := await _render(effect, no_flash, 0.012)
	var fire := await _render(effect, recipe, 0.17)
	var blue := await _render(effect, blue_flame, 0.17)
	var brighter := 0
	var bluer := 0
	for y in range(0, flash.get_height(), 2):
		for x in range(0, flash.get_width(), 2):
			var flash_delta := flash.get_pixel(x, y) - dark.get_pixel(x, y)
			if flash_delta.r + flash_delta.g + flash_delta.b > 0.3:
				brighter += 1
			var hue_delta := blue.get_pixel(x, y) - fire.get_pixel(x, y)
			if hue_delta.b - hue_delta.r > 0.15:
				bluer += 1
	print("Explosion controls changed sampled pixels: flash=", brighter, ", flame=", bluer)
	if brighter < 30 or bluer < 30:
		_fail("Expected the curve and gradient to independently change rendered pixels.")
		return

	var legacy := recipe.duplicate(true)
	legacy.params.erase("flash_intensity")
	legacy.params.erase("flame_gradient")
	var legacy_flash := await _render(effect, legacy, 0.012)
	if legacy_flash.get_data() == dark.get_data():
		_fail("An older recipe must retain its default flash.")
		return
	print("EXPLOSION_CONTROLS_OK")
	quit()


func _render(effect: Node3D, recipe: Dictionary, phase: float) -> Image:
	effect.call("setup", recipe)
	effect.call("play")
	effect.set_process(false)
	effect.call("_sample", phase)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)

