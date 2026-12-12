extends Control
## Метки целей — как в главе Веры: ромб и метры под ним, у края кадра метка прижимается
## к границе, вблизи гаснет. Куда вести, решает marina.gd.

const COLOR := Color(0.42, 0.85, 1.0)
const FOLLOW := 7.0          ## как быстро метка переезжает к следующей точке пути, 1/с
const EDGE := 40.0
const TOP := 130.0           ## не под плашкой цели
const BOTTOM := 190.0        ## и не под репликами

var camera: Camera3D
var _marks := {}             ## id → {at, to, label}


## targets: id → точка в мире
func set_targets(targets: Dictionary) -> void:
	for id: StringName in _marks.keys():
		if not targets.has(id):
			_marks[id].label.queue_free()
			_marks.erase(id)
	for id: StringName in targets:
		if not _marks.has(id):
			_marks[id] = {at = targets[id], label = _label()}
		_marks[id].to = targets[id]


func _label() -> Label:
	var label := Label.new()
	label.size = Vector2(120, 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _process(delta: float) -> void:
	if camera == null:
		return
	for mark: Dictionary in _marks.values():
		mark.at = mark.at.lerp(mark.to, 1.0 - exp(-FOLLOW * delta))
		var at := camera.unproject_position(mark.at)
		if camera.is_position_behind(mark.at):
			at = Vector2(size.x - at.x, size.y)
		at = at.clamp(Vector2(EDGE, TOP), size - Vector2(EDGE, BOTTOM))
		var distance := camera.global_position.distance_to(mark.at)
		mark.label.text = "◆\n%d м" % int(distance)
		mark.label.position = at - Vector2(60, 12)
		mark.label.modulate.a = clampf((distance - 2.5) / 2.5, 0.0, 0.9)
