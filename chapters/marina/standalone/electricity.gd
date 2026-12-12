extends Control

const DISPLAY_THEME := preload("res://chapters/marina/puzzles/puzzle_theme.tres")
const Audio := preload("res://chapters/marina/standalone/electricity_audio.gd")
const SIZE := Vector2(692,1278)
const SYSTEMS := ["Рубка","Связь","Свет","Биолаборатория","Узел","Микробиология","Тепло","Вентиляция","Вода"]
const OFF := [[1,2,3,5,8],[2,4,5,7,8]]
const SOLUTIONS := [[1,3,5],[2,4,6,9]]
const ALL := 0x1ff
const LIMIT := 14
const BACK := preload("backplate.png")
const PLATE := preload("switchboard.png")
const BOARD := Rect2(34,207,624,832)
const FACE := preload("electrical_face.gdshader")
const RESET := Rect2(524,28,136,140)
var font: FontVariation = DISPLAY_THEME.default_font.duplicate()
var heading: FontVariation = DISPLAY_THEME.get_font("font","TitleLabel").duplicate()
var panel_material := ShaderMaterial.new()
const WIN_DURATION := 4.0
enum { PLAY, TRIPPED, NEXT, WON }

@onready var audio = $Audio
var stage := 0
var state := PLAY
var powered := ALL
var remaining := LIMIT
var failures := 0
var solution := 0
var hover := -1
var elapsed := 0.0
var phase := 0.0
var needles := Vector3.ZERO
var needle_speed := Vector3.ZERO
var breakers := PackedFloat32Array()
var reset_motion := 0.0
var levers := PackedFloat32Array()

var history: Array[int] = []



func _ready() -> void:
	font.variation_embolden = .75
	heading.variation_embolden = .95
	panel_material.shader = FACE
	panel_material.set_shader_parameter("board",PLATE)
	panel_material.set_shader_parameter("plate_rect",Vector4(BOARD.position.x,BOARD.position.y,BOARD.size.x,BOARD.size.y))
	material = panel_material
	$Markings.draw.connect(_markings)
	resized.connect($Markings.queue_redraw)
	levers.resize(9)
	breakers.resize(LIMIT)
	_start(0)


func _factor() -> float:
	return minf(size.x/SIZE.x, size.y/SIZE.y)


func _start(index: int, retry := false) -> void:
	history.clear()
	stage = index
	if not retry:
		failures = 0
	state = PLAY
	phase = 0
	remaining = LIMIT
	powered = ALL
	solution = 0
	for n in OFF[stage]:
		powered ^= 1 << (n-1)
	for n in SOLUTIONS[stage]:
		solution |= 1 << (n-1)
	audio.reset()
	for i in 9:
		levers[i] = float(_on(i))


func _on(i: int) -> bool:
	return (powered & (1 << i)) != 0


func _count() -> int:
	var count := 0
	for i in 9:
		count += int(_on(i))
	return count


# Одна маска и для проводов при наведении, и для самого переключения.
func affected(i: int) -> int:
	if i < 0 or i > 8:
		return 0
	var mask := 1 << i
	if i%3 > 0: mask |= 1 << (i-1)
	if i%3 < 2: mask |= 1 << (i+1)
	if i >= 3: mask |= 1 << (i-3)
	if i < 6: mask |= 1 << (i+3)
	return mask


func _press(i: int) -> void:
	if state != PLAY or i < 0 or i > 8:
		return
	powered ^= affected(i)
	# Повторное нажатие отменяет первое. Подсказки учитывают уже сделанные ходы.
	solution ^= 1 << i
	history.append(i+1)
	remaining -= 1
	audio.play(Audio.SWITCH)
	if powered == ALL:
		phase = 0
		state = NEXT if stage == 0 else WON
		if state == WON:
			audio.play(Audio.VENT)
	elif remaining == 0:
		phase = 0
		failures += 1
		state = TRIPPED
		audio.play(Audio.TRIP)


func _process(delta: float) -> void:
	elapsed += delta
	phase += delta
	if state == TRIPPED and phase >= 1.65:
		_start(stage,true)
	elif state == NEXT and phase >= 1.35:
		_start(1)
	for i in 9:
		levers[i] = move_toward(levers[i],float(_on(i)),delta*9)
	if state == WON and phase >= WIN_DURATION:
		_exit_game()
		return
	for col in 3:
		var n := int(_on(col))+int(_on(col+3))+int(_on(col+6))
		# Damped movement with a small overshoot and mechanical end stops.
		var offset := needles[col]-n/3.
		var sine := sin(9.*delta)
		var cosine := cos(9.*delta)
		var decay := exp(-8.*delta)
		var speed := needle_speed[col]
		needles[col] = clampf(n/3.+decay*(offset*cosine+(speed+8.*offset)*sine/9.),0.,1.)
		needle_speed[col] = decay*(speed*cosine-(8.*speed+145.*offset)*sine/9.)
	for i in LIMIT:
		breakers[i] = move_toward(breakers[i],float(i < LIMIT-remaining),delta*7.)
	if reset_motion>0.:
		reset_motion = move_toward(reset_motion,0.,delta*2.5)
		$Markings.queue_redraw()
	queue_redraw()


func _hit(p: Vector2) -> int:
	if RESET.has_point(p):
		return 9
	if state == PLAY:
		var pixel := (p-BOARD.position)/BOARD.size*PLATE.get_size()
		for i in 9:
			var center := Vector2(225+318*(i%3),301+426*(i/3))
			if Rect2(center-Vector2(118,145),Vector2(236,290)).has_point(pixel):
				return i
	return -1


func push_screen_mouse(event: InputEventMouse, uv: Vector2) -> void:
	var local := event.duplicate() as InputEventMouse
	local.position = uv*size
	_pointer(local)


func _pointer(event: InputEventMouse) -> void:
	var p := (event.position-size/2)/_factor()+SIZE/2
	hover = _hit(p)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover>=0 else CURSOR_ARROW
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hover == 9:
			reset_motion = 1.
			_start(0)
			audio.play(Audio.TRIP)
		else:
			_press(hover)


func _exit_game() -> void:
	if get_tree().current_scene == self:
		get_tree().quit()
	else:
		queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_exit_game()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := int(event.keycode)
		if key>=KEY_1 and key<=KEY_9:
			hover = -1
			_press(key-KEY_1)
		elif key>=KEY_KP_1 and key<=KEY_KP_9:
			hover = -1
			_press(key-KEY_KP_1)
	elif event is InputEventMouse:
		_pointer(event)


func _hints() -> int:
	if state != PLAY:
		return 0
	var pending := solution
	var mask := 0
	for j in mini(failures,2):
		var bit := pending & -pending
		mask |= bit
		pending ^= bit
	return mask



func _draw() -> void:
	var k := _factor()
	panel_material.set_shader_parameter("lever",levers)
	panel_material.set_shader_parameter("breaker",breakers)
	panel_material.set_shader_parameter("meters",needles)
	panel_material.set_shader_parameter("reset",sin(reset_motion*PI))
	panel_material.set_shader_parameter("focus",hover)
	panel_material.set_shader_parameter("highlights",_hints() | affected(hover))
	panel_material.set_shader_parameter("pulse",.65+.25*sin(elapsed*6.))
	draw_texture_rect(BACK,Rect2((size-SIZE*k)*.5,SIZE*k),false)

func _markings() -> void:
	var k := _factor()
	var marks: Control = $Markings
	marks.draw_set_transform((size-SIZE*k)*.5,0,Vector2.ONE*k)
	var ink := Color("372d22")
	var white := Color("e9d8bb")

	for col in 3:
		var center := Vector2(100+164*col,91)
		for n in 4:
			var pos := center+Vector2(0,25)+Vector2.UP.rotated(-.92+.61333*n)*42
			marks.draw_string(font,pos-Vector2(8,0),str(n),HORIZONTAL_ALIGNMENT_CENTER,16,12,ink)
		marks.draw_string(font,center+Vector2(-10,6),"A",HORIZONTAL_ALIGNMENT_CENTER,20,15,ink)
		marks.draw_string(heading,center+Vector2(-30,93),"I".repeat(col+1),HORIZONTAL_ALIGNMENT_CENTER,60,15,white)
	marks.draw_set_transform((size-SIZE*k)*.5+RESET.get_center()*k,sin(reset_motion*PI)*1.18,Vector2.ONE*k)
	marks.draw_string(heading,Vector2(-44,6),"СБРОС",HORIZONTAL_ALIGNMENT_CENTER,88,19,white)
