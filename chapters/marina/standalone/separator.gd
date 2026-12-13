extends "res://chapters/marina/puzzles/puzzle.gd"

const Round := preload("res://chapters/marina/standalone/separator_round.gd")
const Sound := preload("res://chapters/marina/standalone/separator_audio.gd")
const SIZE := Vector2(1200, 670)
const CENTERS := [Vector2(374,302), Vector2(704,302)]
const REACH := 105.0
const TRUNK := 6
const TRANSIT := 0.42
const ATTEMPTS := 3
const CLEAR_PAUSE := 2.2  ## сколько виден итог, пока игра не засчитает его сама
const JOINT := [Round.INLET, Round.OUTLET]
const ACTION := Rect2(878,584,286,60)
const EXIT := Rect2(1037,25,127,46)
const KEYS := [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]
const LABELS := ["A", "D", "←", "→"]
enum { READY, RUNNING, PAUSED, FAILED, FINISHED, CLOSING }

@onready var audio = $Audio
var game: Round
var demo_speed := 1.0
var mode := READY
var failures := 0
var error_flash := 0.
var wave_flash := 0.
var lost_seconds := 0
var angles := [0.0, 0.0]
var targets := [0.0, 0.0]
var flashes := [0.0, 0.0, 0.0, 0.0]
var bursts: Array[Dictionary] = []
var hovered := -1

var fixed_paths: Array[PackedVector2Array] = []
@onready var screen: Control = %Telemetry
var margin := Vector2.ZERO
var layout_scale := 1.0
var action_pressure := 0.0
var pointer_inside := false
var previous_point := Vector2.ZERO
var clock := 0.0


func _ready() -> void:
	get_window().focus_exited.connect(_focus_lost)
	resized.connect(_fit)
	_fit()
	_prepare()


func _fit() -> void:
	if not screen or size.x < 1 or size.y < 1:
		return
	layout_scale = minf(size.x/SIZE.x, size.y/SIZE.y)
	margin = (size/layout_scale - SIZE)*.5
	screen.position = margin*layout_scale
	screen.scale = Vector2.ONE*layout_scale
	var bg: ShaderMaterial = %Optics.material
	bg.set_shader_parameter("page",size/layout_scale)
	fixed_paths.clear()
	for station in 2:
		var dir := -1 if station == 0 else 1
		for lane in 3:
			var y := _y(lane)
			var bend := Vector2(CENTERS[station].x + dir*(131.+lane_spread()), y)
			var end := Vector2(44-margin.x if station == 0 else 943+margin.x, y)
			var c: Vector2 = CENTERS[station]
			var axis := (bend-c).normalized()
			var mouth := c + axis*REACH
			var path := PackedVector2Array([mouth,end]) if lane == 1 else _bend(mouth,bend,end,36.0)
			fixed_paths.append(path)

	fixed_paths.append(PackedVector2Array([CENTERS[0]+Vector2(42,0),CENTERS[1]-Vector2(42,0)]))


func lane_spread() -> float:
	return minf(54.,margin.y*.42)


func footer_offset() -> float:
	return minf(margin.y,152.)


func exit_rect() -> Rect2:
	return Rect2(EXIT.position + Vector2(margin.x,-footer_offset()),EXIT.size)


func action_rect() -> Rect2:
	return Rect2(ACTION.position + Vector2(margin.x,footer_offset()),ACTION.size)


func _prepare() -> void:
	game = Round.new()
	game.impact.connect(_impact)
	game.tick.connect(func(): audio.play(Sound.TICK))
	angles.fill(0.0)
	targets.fill(0.0)
	flashes.fill(0.0)
	bursts.clear()
	error_flash = 0.
	wave_flash = 0.


func _action() -> void:
	match mode:
		CLOSING:
			return
		RUNNING:
			_focus_lost()
			return
		FAILED:
			_prepare()
		FINISHED:
			complete()
			return
	audio.play(Sound.BUTTON)
	mode = RUNNING
	audio.flow(true)


func _focus_lost() -> void:
	if mode == RUNNING:
		mode = PAUSED
		audio.flow(false)


func _exit_game() -> void:
	_focus_lost()
	exit()


func _key_rect(i: int) -> Rect2:
	var x: float = CENTERS[i/2].x
	return Rect2(x + (-121 if i%2 == 0 else 57), 495+footer_offset()*.71, 64, 51)


func _hit(p: Vector2) -> int:
	if exit_rect().has_point(p):
		return 5
	if action_rect().has_point(p):
		return 4
	for i in 4:
		if _key_rect(i).has_point(p):
			return i
	for station in 2:
		if p.distance_to(CENTERS[station]) < 98:
			return station*2 + int(p.x >= CENTERS[station].x)
	return -1


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_exit_game()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			action_pressure = 1.
			_action()
		else:
			var key: int = event.physical_keycode if event.physical_keycode else event.keycode
			_rotate_key(KEYS.find(key))
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		var p: Vector2 = event.position/layout_scale-margin
		hovered = _hit(p)
		$AnalogScreen.mouse_default_cursor_shape = CURSOR_POINTING_HAND if hovered >= 0 else CURSOR_ARROW
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			match hovered:
				5: _exit_game()
				4:
					action_pressure = 1.
					_action()
				_: _rotate_key(hovered)


func _rotate_key(i: int) -> void:
	if i < 0 or mode not in [READY,RUNNING]:
		return
	var station := i / 2
	var dir := -1 if i%2 == 0 else 1
	game.turn(station,dir)
	targets[station] = (game.gates[station]-1) * PI/4
	flashes[i] = 0.16
	audio.play(Sound.VALVE)


func _impact(i: int, station: int, success: bool) -> void:
	var pos: Vector2
	if station == 2:
		pos = Vector2(944+margin.x,_y(game.exits[i]))
	elif station == 1:
		pos = CENTERS[1] - Vector2(48,0)
	else:
		pos = fixed_paths[game.lanes[i]][0]
	if not success:
		lost_seconds = game.cost(i)
		error_flash = 1.25
	var broken := success and game.kinds[i] == Round.HAZARD
	bursts.append({"pos":pos,"age":0.0,"kind":game.kinds[i],
			"shards":broken,"error":not success})
	if broken:
		audio.play(Sound.BREAK)
	else:
		audio.play(Sound.HIT if success else Sound.ERROR)


func _attached(station: int) -> int:
	for lane in 3:
		if is_equal_approx(angles[station],(lane-1)*PI/4):
			return station*3+lane
	return -1


func _process(delta: float) -> void:
	if mode == RUNNING:
		var old_wave := game.wave
		game.step(delta if demo_speed == 1.0 else minf(delta * demo_speed, 0.35))
		if game.wave != old_wave:
			wave_flash = 1.15
			audio.play(Sound.WAVE)
		if game.state == Round.TIMEOUT:
			failures += 1
			audio.play(Sound.LOST)
			mode = CLOSING if failures >= ATTEMPTS else FAILED
			if mode == CLOSING:
				get_tree().create_timer(1.2, false).timeout.connect(_exit_game)
		elif game.state == Round.CLEAR:
			mode = FINISHED
			audio.play(Sound.WON)
			get_tree().create_timer(CLEAR_PAUSE, false).timeout.connect(complete)
		audio.flow(mode == RUNNING)
	if mode != PAUSED:
		for i in 2:
			var desired: float = targets[i]
			var occupied := false
			# Пока образец внутри колена, поворот относится к следующему образцу.
			for n in game.kinds.size():
				if not game.done.has(n) and game.age(n) >= JOINT[i] and game.age(n) < JOINT[i]+TRANSIT:
					var lane: int = game.lanes[n] if i==0 else game.exits.get(n,game.gates[i])
					occupied = true
					desired = (lane-1)*PI/4
					break
			if desired == PI/2 and angles[i]<0:
				desired = -PI/2
			if is_equal_approx(absf(angles[i]),PI/2) and angles[i]*desired<0:
				angles[i] = -angles[i]
			angles[i] = desired if occupied else move_toward(angles[i],desired,delta*10.0)
		for i in 4:
			flashes[i] = maxf(0,flashes[i]-delta)
		for fx in bursts:
			fx.age += delta
		while not bursts.is_empty() and bursts.front().age > 0.55:
			bursts.pop_front()
		clock += delta
		error_flash = maxf(0.,error_flash-delta)
		wave_flash = maxf(0.,wave_flash-delta)
	action_pressure = move_toward(action_pressure,0.,delta*6.)
	screen.queue_redraw()


func _y(lane: int) -> float:
	return 302. + (lane-1)*(131.+lane_spread())


func _bend(a: Vector2, pivot: Vector2, b: Vector2, radius: float) -> PackedVector2Array:
	var start := pivot + (a-pivot).normalized()*radius
	var end := pivot + (b-pivot).normalized()*radius
	var path := PackedVector2Array([a])
	for j in 17:
		path.append(start.bezier_interpolate(start.lerp(pivot,0.65),end.lerp(pivot,0.65),end,j/16.0))
	path.append(b)
	return path


func _connector(station: int, angle: float) -> PackedVector2Array:
	var c: Vector2 = CENTERS[station]
	var dir := -1.0 if station==0 else 1.0
	var arm := Vector2(dir*cos(angle),sin(angle))
	return _bend(c+arm*REACH,c,c-Vector2(dir*42,0),39.0)


func _on_path(path: PackedVector2Array, t: float) -> Vector2:
	var length := 0.0
	for j in range(1,path.size()):
		length += path[j-1].distance_to(path[j])
	var distance := length*clampf(t,0,1)
	for j in range(1,path.size()):
		var segment := path[j-1].distance_to(path[j])
		if distance <= segment:
			return path[j-1].move_toward(path[j],distance)
		distance -= segment
	return path[-1]


func _position(i: int) -> Vector2:
	var age := game.age(i)
	if age < Round.INLET:
		var path := fixed_paths[game.lanes[i]]
		return _on_path(path,(1-age/Round.INLET)*0.78)
	if age < Round.INLET+TRANSIT:
		return _on_path(_connector(0,(game.lanes[i]-1)*PI/4),(age-Round.INLET)/TRANSIT)
	if age < Round.OUTLET:
		return _on_path(fixed_paths[TRUNK],(age-Round.INLET-TRANSIT)/(Round.OUTLET-Round.INLET-TRANSIT))
	var lane: int = game.exits.get(i,1)
	if age < Round.OUTLET+TRANSIT:
		return _on_path(_connector(1,(lane-1)*PI/4),1-(age-Round.OUTLET)/TRANSIT)
	return _on_path(fixed_paths[3+lane],(age-Round.OUTLET-TRANSIT)/(Round.FINISH-Round.OUTLET-TRANSIT))


## Supply a top-left UV from the display surface; forward releases even outside.
func push_screen_mouse(event: InputEventMouse, uv: Vector2) -> void:
	var viewport := get_viewport() as SubViewport
	if viewport == null:
		return
	var local := event.duplicate() as InputEventMouse
	var point := uv*viewport.get_visible_rect().size
	var inside := Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv)
	if pointer_inside != inside:
		pointer_inside = inside
		if inside:
			viewport.notify_mouse_entered()
		else:
			viewport.notify_mouse_exited()
	if local is InputEventMouseMotion:
		local.relative = point-previous_point
	previous_point = point
	local.position = point
	local.global_position = point
	viewport.push_input(local,true)
