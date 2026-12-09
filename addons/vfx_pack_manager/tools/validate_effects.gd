extends SceneTree
## Headless validation for the bundled VFX packs.
## Run from a project with the addon installed:
##   godot --headless --path <project> --script res://addons/vfx_pack_manager/tools/validate_effects.gd
## Expected: "Validated 318 / 318 effects, failures: 0"

func _init() -> void:
	var file := FileAccess.open("res://addons/vfx_pack_manager/index.json", FileAccess.READ)
	if file == null:
		printerr("VFX Pack Manager: no index.json")
		quit(1)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	var effects: Array = parsed.get("effects", []) if parsed is Dictionary else []
	var failures := 0
	var loaded := 0
	for entry in effects:
		var path := str(entry.get("scene", ""))
		var packed = load(path)
		if packed == null or not (packed is PackedScene):
			printerr("LOAD FAIL: ", path)
			failures += 1
			continue
		var instance = packed.instantiate()
		if instance == null:
			printerr("INSTANTIATE FAIL: ", path)
			failures += 1
			continue
		instance.free()
		loaded += 1
	print("Validated %d / %d effects, failures: %d" % [loaded, effects.size(), failures])
	quit(0 if failures == 0 else 1)
