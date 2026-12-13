extends Node
## Живёт внутри экрана прибора. Все победы проходят через обычные правила игры.
const Story := preload("res://chapters/marina/standalone/contact_bridge.gd")
# Дважды замораживаем обе колонии, пока растим культуру снизу вверх.
const MOVES := [
	Vector2i(3,1), Vector2i(4,6), Vector2i(4,5), Vector2i(4,4),
	Vector2i(4,3), Vector2i(4,2), Vector2i(3,1), Vector2i(3,2),
	Vector2i(2,2), Vector2i(2,1), Vector2i(5,2), Vector2i(5,1)
]

var p
var beat := 0
var time := 0.0
var cursor: Node2D
var pulse := 0.0


static func supports(screen: Node) -> bool:
	return screen.get_script().resource_path.begins_with("res://chapters/marina/standalone/")


func _ready() -> void:
	name = "PuzzleDemo"
	p = get_parent()
	process_priority = -1
	p.set_process_input(false)
	match p.puzzle_id:
		&"biology":
			if p.game.result != p.Dish.WIN:
				p._restart()
		&"microbiology":
			if p.mode not in [p.FINISHED, p.CLOSING]:
				p._prepare()
				p.mode = p.READY
				p.demo_speed = 5.5
				p._action()
		&"signal":
			p.local_press = false
		&"final":
			cursor = Node2D.new()
			p.display.add_child(cursor)
			cursor.draw.connect(_draw_cursor)
			p.dragging = false
			# В отдельном запуске нет обработчика завершения главы.
			if p.completed.get_connections().is_empty():
				p.return_finished.connect(p.complete, CONNECT_ONE_SHOT)


func _input(event: InputEvent) -> void:
	if p.puzzle_id == &"final" and p.state in [p.SURGE, p.MOTIF, p.RETURN, p.DONE]:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		p.exit()
	elif event is InputEventMouse:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if p._closed:
		return
	time += delta
	match p.puzzle_id:
		&"signal": _tune(delta)
		&"biology": _grow()
		&"electricity": _switch()
		&"microbiology": _sort_samples()
		&"final": _contact(delta)


func _tune(delta: float) -> void:
	if p.won or beat >= 3:
		return
	var channel = p.channels[beat]
	if p.selected != beat:
		p._select(beat)
	if time > 0.2 and channel.plane != 1:
		channel.cycle_depth()
		p._detent()
	var turn := wrapf(channel.angle, -45.0, 45.0)
	var tilt: float = channel.slider.value - channel.mounting
	var k := minf(1.0, delta / maxf(delta, 1.1 - time))
	channel.shift(-turn * k, -tilt * k)
	p._update_rings()
	if time >= 1.15:
		time = 0.0
		beat += 1


func _grow() -> void:
	if p.game.result != p.Dish.PLAY or beat >= MOVES.size():
		return
	p.hover = MOVES[beat]
	if p.freezing != (beat in [0,6]):
		p._toggle()
	if time >= 0.48:
		var click := InputEventMouseButton.new()
		click.position = p._center(p.hover)
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		p._mouse(click)
		beat += 1
		time = 0.0


func _switch() -> void:
	if p.state != p.PLAY:
		p.hover = -1
		time = 0.0
		return
	for i in 9:
		if p.solution & (1 << i):
			p.hover = i
			if time >= 0.57:
				p._press(i)
				time = 0.0
			return


func _sort_samples() -> void:
	if p.mode == p.PAUSED and DisplayServer.window_is_focused():
		p._action()
	if p.mode != p.RUNNING:
		return
	var g = p.game
	for station in 2:
		var joint: float = g.INLET if station == 0 else g.OUTLET
		for i in g.kinds.size():
			var until: float = joint - g.age(i)
			if until > 1.3:
				break
			if until <= 0.0 or g.done.has(i):
				continue
			var lane: int = g.lanes[i] if station == 0 and g.kinds[i] != g.HAZARD else g.kinds[i]
			var turns := posmod(lane - g.gates[station], 4)
			if turns:
				p._rotate_key(station * 2 + int((turns == 3) == (station == 0)))
			break


func _contact(delta: float) -> void:
	if p.paused:
		return
	cursor.visible = p.state == p.INPUT
	if not cursor.visible:
		if p.state in [p.OPENING, p.SPEAKING] and p.elapsed > 1.1:
			p._skip_line()
		return
	var choice: bool = p.item.kind == Story.CHOICE
	var goal: Vector2 = Vector2(155 + 628*p.answer, 460) if choice else p.target()
	var click: bool = not p.dragging and p.elapsed >= 0.4
	if choice:
		goal = Vector2(640, 345).lerp(goal, smoothstep(0.0, 0.62, p.elapsed))
		click = p.elapsed >= 0.93
	elif p.item.kind == Story.TIMING:
		click = p.elapsed >= p.timing() - 0.05
	elif p.dragging and p.item.kind == Story.TRACE:
		goal = p.pointer.move_toward(p.route()[p.step+1], delta*720.0)
	var event: InputEventMouse = InputEventMouseMotion.new()
	if click:
		event = InputEventMouseButton.new()
		event.button_index = p.answer+1 if choice else p.required_button()
		event.pressed = true
		pulse = 1.0
	event.position = p.origin + goal*p.scale_ui
	cursor.position = event.position
	cursor.scale = Vector2.ONE*p.scale_ui
	pulse = move_toward(pulse, 0.0, delta*3.0)
	cursor.queue_redraw()
	p._mouse(event)


func _draw_cursor() -> void:
	var ink := Color("ffe6a3")
	cursor.draw_circle(Vector2.ZERO, 6, Color("221809"))
	cursor.draw_circle(Vector2.ZERO, 4, ink)
	cursor.draw_arc(Vector2.ZERO, 12 + pulse*14, 0, TAU, 40, ink, 2, true)
