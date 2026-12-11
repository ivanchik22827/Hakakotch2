extends SceneTree
## Проверка: все скрипты и шейдеры главы загружаются без ошибок разбора.
## Godot --headless --path . --script res://chapters/vera/tools/check_scripts.gd

func _init() -> void:
	var bad := 0
	for p in _list("res://chapters/vera"):
		if p.ends_with(".gd") or p.ends_with(".gdshader"):
			var r := load(p)
			if r == null:
				bad += 1
				print("FAIL ", p)
			elif r is GDScript and not (r as GDScript).can_instantiate():
				bad += 1
				print("FAIL (не компилируется) ", p)
			else:
				print("ok   ", p)
	print("CHECK: ошибок ", bad)
	quit(1 if bad > 0 else 0)


func _list(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_list(dir + "/" + d))
	return out
