extends "res://chapters/marina/puzzles/puzzle.gd"

const Dish := preload("res://chapters/marina/puzzles/biology/dish.gd")
const Sounds := preload("res://chapters/marina/puzzles/biology/sounds.gd")
const MINT := Color("87f9b9")
const ICE := Color("95e6ff")
const LIGHT := Color("dceee9")
const NONE := Vector2i(-20, -20)

@onready var board: Panel = %WorkArea
@onready var legend: Control = %Legend
@onready var audio = $Sounds
var game: Dish
var failures := 0
var hover := NONE
var freezing := false
var clock := 0.0
var hinted := false
var shake := NONE
var shake_until := 0.0


func _ready() -> void:
	board.draw.connect(_draw_board)
	board.gui_input.connect(_mouse)
	board.mouse_exited.connect(func(): hover = NONE)
	legend.draw.connect(_draw_legend)
	%Freeze.pressed.connect(_toggle)
	%Undo.pressed.connect(_undo)
	%Next.pressed.connect(_advance)
	%Retry.pressed.connect(_restart)
	%Retry.pressed.connect(audio.play.bind(Sounds.BUTTON))
	_restart()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func _restart() -> void:
	game = Dish.new(failures)
	freezing = false
	clock = 0
	hinted = false
	shake = NONE
	shake_until = 0
	_refresh()


func _process(delta: float) -> void:
	if game.result != Dish.PLAY:
		return
	clock += delta
	if (clock - delta < 5 and clock >= 5) or (clock - delta < shake_until and clock >= shake_until):
		_status()
	board.queue_redraw()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		exit()
	elif game.result == Dish.PLAY and event is InputEventKey and event.pressed:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if key not in [KEY_F, KEY_Z, KEY_SPACE]:
			return
		get_viewport().set_input_as_handled()
		if event.echo:
			return
		match key:
			KEY_F: _toggle()
			KEY_Z: _undo()
			KEY_SPACE: _advance()


func _step() -> float:
	return minf(board.size.x, board.size.y) / 10.35


func _center(p: Vector2i) -> Vector2:
	return board.size * 0.5 + Vector2(p - Dish.CENTER) * _step()


func _mouse(event: InputEvent) -> void:
	if game.result != Dish.PLAY:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		hover = Dish.CENTER + Vector2i(((event.position - board.size * 0.5) / _step()).round())
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var before := game.turn
		var amount := game.mold.size()
		if game.play(hover, freezing):
			audio.play(Sounds.GLASS if freezing else Sounds.POP)
			if game.turn != before and game.mold.size() > amount:
				audio.play(Sounds.RUSTLE)
			freezing = false
			_refresh()


func _toggle() -> void:
	audio.play(Sounds.BUTTON)
	freezing = not freezing and game.doses > 0
	_refresh()


func _undo() -> void:
	audio.play(Sounds.BUTTON)
	game.undo()
	freezing = false
	_refresh()


func _advance() -> void:
	audio.play(Sounds.BUTTON)
	var amount := game.mold.size()
	game.advance()
	if game.mold.size() > amount:
		audio.play(Sounds.RUSTLE)
	freezing = false
	_refresh()


func _refresh() -> void:
	var playing := game.result == Dish.PLAY
	%Turn.text = "ХОД    %02d" % game.turn
	%Retry.visible = game.result == Dish.LOSS
	for button in [%Freeze, %Undo, %Next]:
		button.visible = playing
	%Freeze.disabled = game.doses == 0
	%Freeze.set_pressed_no_signal(freezing)
	%Undo.disabled = game.undo_state.is_empty()
	if game.result == Dish.WIN:
		audio.play(Sounds.WON)
		get_tree().create_timer(1.2, false).timeout.connect(complete)
	elif game.result == Dish.LOSS:
		failures += 1
		audio.play(Sounds.LOST)
	elif not hinted:
		for p in game.mold:
			if game.neighbors(p) == game.threshold - 1:
				shake = p
				shake_until = clock + 2.5
				hinted = true
				break
	_status()
	board.queue_redraw()
	legend.queue_redraw()


func _status() -> void:
	if game.result == Dish.WIN:
		%Status.text = "Культура устояла. Образец сохранён."
	elif game.result == Dish.LOSS:
		%Status.text = "Плесень заняла чашку. У нас есть копия образца — попробуем иначе."
	elif freezing:
		%Status.text = "Заморозка на три хода"
	elif clock < shake_until and game.mold.has(shake):
		%Status.text = "Ещё один сосед — и она отступит."
	elif clock < 5:
		%Status.text = "Кружки — сюда плесень прорастёт. Опередите её."
	else:
		%Status.text = "Окружите или вытесните плесень"


func _draw_board() -> void:
	var step := _step()
	var center := board.size * 0.5
	var radius := step * 4.93
	board.draw_circle(center, radius+6, Color("153337"), true, -1, true)
	board.draw_circle(center, radius, Color("699c97"), true, -1, true)
	board.draw_circle(center, radius, Color("b0dfd4"), false, 2, true)
	board.draw_circle(center, radius-6, Color("406f70"), false, 3, true)
	board.draw_arc(center, radius-3, 3.65, 4.92, 80, LIGHT, 3, true)
	board.draw_arc(center, radius-3, 0.3, 1.2, 60, LIGHT, 2, true)
	var playing := game.result == Dish.PLAY
	var preview := playing and freezing and not game.targets(hover).is_empty()
	var valid := playing and not freezing and game.can_place(hover)
	for p in game.cells:
		var point := _center(p)
		var tile := Rect2(point - Vector2.ONE * step * 0.5, Vector2.ONE * step).grow(-1)
		var fill := Color("99c8b9") if (p.x + p.y) % 2 else Color("a3d0c0")
		if game.culture.has(p):
			fill = Color("549c78")
		elif game.mold.has(p):
			fill = Color("73969a")
		if preview and game.near(p, hover):
			fill = ICE
		elif valid and hover == p:
			fill = MINT
		board.draw_rect(tile, fill)
	for p in game.mold:
		for side in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE, Vector2i(-1, 1)]:
			if game.mold.has(p + side):
				board.draw_line(_center(p), _center(p + side), Color("362e43"), step * 0.31, true)
	for p in game.cells:
		var at := _center(p)
		var variant := (p.x + 2*p.y) % 3
		if game.culture.has(p) or (valid and p == hover):
			_rods(board, at, step, variant)
		elif game.mold.has(p):
			if p == shake and clock < shake_until and playing:
				at.x += 1.7 * sin(36 * clock)
			_spot(board, at, step, variant)
			if game.mold[p] > 0 or (preview and game.near(p, hover)):
				_ice(board, at, step)
		elif p in game.spores and game.active_spore(p):
			_spore(board, at, step)
	if game.result == Dish.WIN:
		for p in game.mold:
			for side in Dish.SIDES:
				if not game.mold.has(p + side):
					var edge := _center(p) + Vector2(side) * step * 0.5
					var half := Vector2(side).orthogonal() * step * 0.5
					board.draw_line(edge-half, edge+half, Color(MINT, 0.4), 10, true)
					board.draw_line(edge-half, edge+half, LIGHT, 3, true)


func _rods(canvas: Control, at: Vector2, s: float, variant: int) -> void:
	for i in 3:
		var a := i * TAU / 3 + variant * 0.73
		var center := at + Vector2.RIGHT.rotated(a) * s * 0.235
		var v := Vector2.RIGHT.rotated(a + 1.2 + 0.18 * sin(clock*2 + i)) * s * 0.115
		for layer in 2:
			var width := s * (0.20 if layer == 0 else 0.13)
			var color := Color("134934") if layer == 0 else MINT
			canvas.draw_line(center-v, center+v, color, width, true)
			for tip in [center-v, center+v]:
				canvas.draw_circle(tip, width/2, color, true, -1, true)


func _spot(canvas: Control, at: Vector2, s: float, variant: int) -> void:
	for i in 23:
		var v := Vector2.RIGHT.rotated(i * TAU / 23 + variant)
		var tip := at + v * s * (0.41 + 0.07 * sin(i*8 + variant))
		canvas.draw_line(at, tip, Color("362e43"), s * 0.04, true)
		canvas.draw_circle(tip, s * 0.032, Color("362e43"), true, -1, true)
	canvas.draw_circle(at, s * 0.34, Color("362e43"), true, -1, true)
	for j in 5:
		var offset := Vector2.RIGHT.rotated(j * 2.4 + variant) * s * j * 0.05
		canvas.draw_circle(at + offset, s * 0.055, Color("79607d"), true, -1, true)


func _ice(canvas: Control, at: Vector2, s: float) -> void:
	for k in range(-1, 2):
		for dir in [Vector2.RIGHT, Vector2.DOWN]:
			var mid: Vector2 = at + dir * s * 0.21 * k
			var v: Vector2 = dir.orthogonal() * s * 0.34
			canvas.draw_line(mid-v, mid+v, ICE, 2, true)


func _spore(canvas: Control, at: Vector2, s: float) -> void:
	for i in 10:
		var a := i * TAU / 10
		canvas.draw_arc(at, s * 0.32, a, a+0.38, 6, Color("37263e"), s * 0.058, true)
	canvas.draw_circle(at, s * 0.065, Color("37263e"), true, -1, true)


func _text(at: Vector2, value: String, ink := LIGHT) -> void:
	legend.draw_string(get_theme_default_font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)


func _draw_legend() -> void:
	var w := legend.size.x
	var gap := minf(52, (legend.size.y - 100) / 4)
	_text(Vector2(4, 23), "Капли")
	_text(Vector2(w*0.52, 23), "Ампулы")
	for j in 2:
		var at := Vector2(88 + 25*j, 18)
		var ink := MINT if j < game.drops else Color("344f53")
		legend.draw_circle(at, 7, ink, true, -1, true)
		legend.draw_colored_polygon(PackedVector2Array([at+Vector2(-7,-2), at+Vector2(0,-14), at+Vector2(7,-2)]), ink)
		var vial := Vector2(w - 43 + 24*j, 16)
		ink = ICE if j < game.doses else Color("344f53")
		legend.draw_rect(Rect2(vial-Vector2(6,6), Vector2(12,16)), ink, false, 2)
		legend.draw_line(vial-Vector2(0,7), vial-Vector2(0,13), ink, 6)
	var fraction := float(game.mold.size()) / game.cells.size()
	_text(Vector2(4, 61), "Плесень    %d%%" % roundi(fraction * 100))
	_text(Vector2(w-116, 61), "Предел 40%", Color("ffc696"))
	legend.draw_rect(Rect2(4, 75, w-8, 7), Color("2c4149"))
	legend.draw_rect(Rect2(4, 75, (w-8)*fraction, 7), Color("d0a6d9"))
	var mark := 4 + (w-8)*0.4
	legend.draw_line(Vector2(mark,70), Vector2(mark,87), Color("ffc696"), 3)
	for j in 4:
		var at := Vector2(23, 99 + gap*(j+0.5))
		legend.draw_circle(at, 16, Color("8cbcae"))
		match j:
			0: _rods(legend, at, 32, 1)
			1: _spore(legend, at, 34)
			2: _spot(legend, at, 32, 1)
			3:
				_spot(legend, at, 32, 0)
				_ice(legend, at, 32)
		_text(at + Vector2(27,6), ["Культура · рост по стороне", "Спора", "Плесень", "Замороженная плесень"][j])
