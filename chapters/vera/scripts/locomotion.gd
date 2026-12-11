extends RefCounted
## Анимация передвижения для любой модели персонажа.
## drive(visual, kind, speed) зовут враги, патрули и союзники каждый кадр
## физики. kind: idle | walk | run | crouch_idle | crouch_walk | dead.
##
## * Временная фигура (figure.gd) анимируется процедурно (set_move).
## * Готовая модель: в ней ищется AnimationPlayer и проигрывается анимация
##   с подходящим именем. Имя можно задать явно метаданными корня модели
##   («anim_run» = "Armature|Sprint» и т.п.), иначе берётся первая анимация,
##   в имени которой есть одно из слов NAMES[kind] (регистр не важен).
##   Нет «присядной» анимации — берётся обычная (walk/idle).

const NAMES := {
	"idle": ["idle", "stand", "breath"],
	"walk": ["walk"],
	"run": ["run", "sprint", "jog"],
	"crouch_idle": ["crouch_idle", "crouchidle", "crouch idle", "crouch"],
	"crouch_walk": ["crouch_walk", "crouchwalk", "crouch walk", "sneak"],
	"dead": ["death", "die", "dead"],
}
const FALLBACK := {"crouch_walk": "walk", "crouch_idle": "idle", "run": "walk"}
## Скорость, при которой анимация бега/шага идёт с родной скоростью.
const BASE_SPEED := {"walk": 1.6, "run": 5.0, "crouch_walk": 1.8}


static func drive(visual: Node, kind: String, speed := 0.0) -> void:
	if visual == null or not is_instance_valid(visual):
		return
	if visual.has_method("set_move"):
		visual.set_move(kind, speed)
		return
	var ap := _player(visual)
	if ap == null:
		return
	var anim := _pick(visual, ap, kind)
	if anim == "":
		return
	if ap.current_animation != anim:
		ap.play(anim, 0.2)
	var base: float = BASE_SPEED.get(kind, 0.0)
	ap.speed_scale = clampf(speed / base, 0.6, 1.6) if base > 0.0 and speed > 0.0 else 1.0


static func _player(visual: Node) -> AnimationPlayer:
	if visual.has_meta("_loco_ap"):
		var c: Variant = visual.get_meta("_loco_ap")
		return c as AnimationPlayer if c != null and is_instance_valid(c) else null
	var found := visual.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = found[0] if not found.is_empty() else null
	visual.set_meta("_loco_ap", ap)
	return ap


static func _pick(visual: Node, ap: AnimationPlayer, kind: String) -> String:
	var key := "_loco_" + kind
	if visual.has_meta(key):
		return String(visual.get_meta(key))
	var res := ""
	if visual.has_meta("anim_" + kind) and ap.has_animation(String(visual.get_meta("anim_" + kind))):
		res = String(visual.get_meta("anim_" + kind))
	else:
		var list := ap.get_animation_list()
		for word in NAMES.get(kind, [kind]):
			for a in list:
				if String(a).to_lower().contains(word):
					res = String(a)
					break
			if res != "":
				break
	if res == "" and FALLBACK.has(kind):
		res = _pick(visual, ap, FALLBACK[kind])
	visual.set_meta(key, res)
	return res
