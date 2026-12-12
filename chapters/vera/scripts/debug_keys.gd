extends Node
## ОТЛАДКА — УДАЛИТЬ ПЕРЕД ФИНАЛЬНОЙ СБОРКОЙ (см. README.md главы).
## Цифры переносят к нужной пачке врагов, 0 — перебить текущую.
## Подключается одной строкой в vera.gd (помечена «ОТЛАДКА»).
## В релизном экспорте (не debug) клавиши и так не работают.

## Клавиша -> [раздел из ORDER, подпись на экране].
const JUMPS := {
	KEY_1: ["e1", "первый бой"],
	KEY_2: ["blockpost", "оборона блокпоста"],
	KEY_3: ["after_train", "бой за железной дорогой"],
	KEY_4: ["escort", "сопровождение пары"],
	KEY_5: ["e3", "бой перед связным"],
	KEY_6: ["patrol1", "ночь: первый патруль"],
	KEY_7: ["lane", "ночь: переулок и вторая бомба"],
	KEY_8: ["crossing", "ночь: переход"],
	KEY_9: ["final", "бой у машины"],
}

var level: Node


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var code: int = (event as InputEventKey).physical_keycode
	if code == KEY_0:
		get_viewport().set_input_as_handled()
		_kill_pack()
	elif JUMPS.has(code):
		get_viewport().set_input_as_handled()
		_jump.call_deferred(JUMPS[code])


## Убить всех живых врагов без новых волн; оборону — сразу досрочно.
func _kill_pack() -> void:
	level.debug_kill_all()
	if level._def.get("active", false):
		level._def["t"] = level.defense_duration
	level.hud.notice("ОТЛАДКА: враги убраны", 1.0, Color(0.6, 0.8, 0.6))


## Заново загрузить главу с нужного раздела.
func _jump(to: Array) -> void:
	var tree := get_tree()
	var parent := level.get_parent()
	var fresh: Node = (load(level.scene_file_path) as PackedScene).instantiate()
	fresh.set("start_section", to[0])
	fresh.set("skip_title", true)
	for prop in ["defense_duration", "soldier_visual", "patrol_visual", "grenade_interval"]:
		fresh.set(prop, level.get(prop))
	var was_current := tree.current_scene == level
	parent.remove_child(level)
	level.queue_free()
	parent.add_child(fresh)
	if was_current:
		tree.current_scene = fresh
	fresh.get("hud").notice("ОТЛАДКА: " + str(to[1]), 2.0, Color(0.6, 0.8, 0.6))
