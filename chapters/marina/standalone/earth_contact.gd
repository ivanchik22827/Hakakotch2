extends "res://chapters/marina/puzzles/puzzle.gd"

signal stage_completed(number: int)

const Story := preload("res://chapters/marina/standalone/contact_bridge.gd")
const Audio := preload("res://chapters/marina/standalone/earth_audio.gd")
const HOLD_TIME := 5.4
const FAREWELL := 2.6  ## «Конец связи!» остаётся на экране, потом сеанс засчитан
const LOSS := [0.0,0.02,0.04,0.08,0.14,0.23,0.34,0.45,0.55,0.63]
enum { OPENING, INPUT, RETRY, SPEAKING, BREAK, RESTORED, SIGNED_OFF, CLOSED }

@onready var display = $Display
@onready var speech: Label = $Display/Speech
@onready var audio = $Audio
@onready var orbit: ShaderMaterial = $Earth.material
@onready var glitch: ShaderMaterial = $Interference.material

var state := OPENING
var index := 0
var item: Dictionary
var seconds := 0.0
var elapsed := 0.0
var interference := 0.0
var misses := 0
var answer := 0
var beat := 0
var restored := false
var pointer := Vector2(-1,-1)
var dragging := false
var next_node := 0
var held := 0.0
var outside := 0.0
var paused := false
var message := ""
var scale_ui := 1.0
var field_origin := Vector2.ZERO
var dialog_origin := Vector2.ZERO


func _ready() -> void:
	display.session = self
	resized.connect(_fit)
	get_window().focus_exited.connect(_focus_lost)
	get_window().focus_entered.connect(_resume)
	_fit()
	audio.mix_stage(0)
	_begin(0)


func _fit() -> void:
	scale_ui = minf(size.x/1280.0,size.y/720.0)
	var top := size.y*2/3
	field_origin = Vector2((size.x-1280*scale_ui)/2,(top-480*scale_ui)/2)
	dialog_origin = Vector2(field_origin.x,top+(size.y-top-240*scale_ui)/2)
	speech.position = dialog_origin+Vector2(48,45)*scale_ui
	speech.size = Vector2(1184,82)
	speech.scale = Vector2.ONE*scale_ui
	orbit.set_shader_parameter("aspect",size.x/maxf(1,top))


func _focus_lost() -> void:
	paused = true
	dragging = false
	next_node = 0
	for track in audio.tracks:
		track.stream_paused = true


func _resume() -> void:
	paused = false
	for track in audio.tracks:
		track.stream_paused = false


func _change(next: int) -> void:
	state = next
	beat = 0
	elapsed = 0
	dragging = false
	outside = 0
	next_node = 0
	display.queue_redraw()


func _say(text: String, prefix := 0) -> void:
	speech.text = text
	speech.visible_characters = prefix
	var interactive := state in [OPENING,INPUT,RESTORED]
	speech.position.y = dialog_origin.y + (44 if interactive else 55)*scale_ui
	speech.size.y = 82 if interactive else 154


func _begin(n: int) -> void:
	index = n
	item = Story.LINES[index]
	misses = 0
	held = 0
	answer = randi_range(0,1)
	_change(OPENING)
	_say(item.lead)
	if index==3:
		stage_completed.emit(1)
		audio.mix_stage(1)
	if index==7:
		stage_completed.emit(2)
		audio.mix_stage(2)


func _success() -> void:
	_change(SPEAKING)
	audio.cue(Audio.CHIME)
	var lead: String = item.lead
	var ending: String = item.end
	if ending.begins_with("…"):
		lead = lead.trim_suffix("…")
		ending = ending.trim_prefix("…")
	_say(lead+" "+ending,lead.length())


func _miss(reason: String) -> void:
	misses += 1
	message = reason
	_change(RETRY)
	audio.cue(Audio.STATIC)


func _exit_game() -> void:
	_change(CLOSED)
	audio.silence()
	exit()


func target() -> Vector2:
	if state==RESTORED:
		return Vector2(640,254)
	if item.kind==Story.TIMING:
		return Story.BEATS[index-3][beat]
	return Vector2(640,245)+Vector2(176*sin(held*1.38),82*sin(held*2.45))


func required_button() -> int:
	if item.kind==Story.TIMING:
		return MOUSE_BUTTON_LEFT if (beat+index-3)%2==0 else MOUSE_BUTTON_RIGHT
	return MOUSE_BUTTON_RIGHT if item.kind==Story.TRACE and index==6 else MOUSE_BUTTON_LEFT


func button_name() -> String:
	return "ЛКМ" if required_button()==MOUSE_BUTTON_LEFT else "ПКМ"


func timing() -> float:
	return 1.5 if index==3 else 1.25


func tolerance() -> float:
	return (0.21 if index==3 else 0.16)+0.04*mini(misses,3)


func limit() -> float:
	if restored:
		return 5.0
	match item.kind:
		Story.CHOICE: return 7.0-index
		Story.TIMING: return timing()+tolerance()
		Story.TRACE: return 5.0 if index==5 else 4.5
		Story.HOLD: return 7.5
	return 0.0


func remaining() -> float:
	var reading := 2.0 if item.kind==Story.CHOICE else 0.0
	return maxf(0,limit()-maxf(0,elapsed-reading))


func radius() -> float:
	var extra := mini(misses,3)*4.0
	if item.kind==Story.HOLD:
		return 48.0-14*held/HOLD_TIME+extra
	if item.kind==Story.TRACE:
		return 33.0+extra
	return 42.0+extra


func route() -> Array:
	return Story.PATHS[index-5]


func _trace(point: Vector2) -> void:
	var nodes := route()
	var a: Vector2 = nodes[next_node-1]
	var b: Vector2 = nodes[next_node]
	if point.distance_to(b)<=30.0:
		next_node += 1
		audio.cue(Audio.KEY)
		if next_node==nodes.size():
			_success()
	elif Geometry2D.get_closest_point_to_segment(point,a,b).distance_to(point)>radius():
		_miss("Ведите по линии от первой точки, не отпуская кнопку.")


func _drag(old: Vector2, point: Vector2) -> void:
	# Проверяем и промежуточные точки, чтобы быстрый жест не пропускал узлы.
	var steps := maxi(1,ceili(old.distance_to(point)/12))
	for j in range(1,steps+1):
		_trace(old.lerp(point,float(j)/steps))
		if not dragging:
			return


func _input(event: InputEvent) -> void:
	if state==CLOSED:
		return
	if event.is_action_pressed("ui_cancel"):
		_exit_game()
		return
	if paused or not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	var old := pointer
	pointer = (event.position-field_origin)/scale_ui
	var exit_hover: bool = display.exit_rect().has_point(event.position)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if exit_hover else CURSOR_ARROW
	if event is InputEventMouseMotion:
		if dragging and item.kind==Story.TRACE:
			_drag(old,pointer)
		return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return
	var left: bool = event.button_index==MOUSE_BUTTON_LEFT
	if not event.pressed:
		if dragging and event.button_index==required_button():
			if item.kind==Story.TRACE:
				_drag(old,pointer)
				if dragging: _miss("Начните с первой точки и не отпускайте кнопку.")
			elif item.kind==Story.HOLD:
				_miss("Удерживайте ЛКМ и следуйте за кругом.")
		return
	if left and exit_hover:
		_exit_game()
		return
	if state==RESTORED and left and pointer.distance_to(target())<=54:
		_change(SIGNED_OFF)
		_say("Конец связи!")
		audio.cue(Audio.KEY)
		stage_completed.emit(3)
		return
	if state!=INPUT:
		return
	if item.kind==Story.CHOICE:
		if (0 if left else 1)==answer:
			_success()
		else:
			_miss(item.hint)
	elif event.button_index!=required_button():
		_miss("Для этого действия нужна "+button_name()+".")
	elif not dragging:
		match item.kind:
			Story.TIMING:
				if absf(elapsed-timing())<=tolerance() and pointer.distance_to(target())<=radius():
					if beat+1==Story.BEATS[index-3].size():
						_success()
					else:
						beat += 1
						elapsed = 0
						audio.cue(Audio.KEY)
				else:
					_miss("Нажмите внутри круга в момент совпадения колец.")
			Story.TRACE:
				if pointer.distance_to(route()[0])<=30.0:
					next_node = 1
					dragging = true
					audio.cue(Audio.KEY)
			Story.HOLD:
				if pointer.distance_to(target())<=radius():
					dragging = true
					audio.cue(Audio.KEY)


func _process(delta: float) -> void:
	if paused or state==CLOSED:
		return
	seconds += delta
	elapsed += delta
	match state:
		OPENING:
			speech.visible_characters = floori(elapsed*38)
			if elapsed>=speech.text.length()/38.0+0.65:
				speech.visible_characters = -1
				if item.kind==Story.LISTEN:
					_change(SPEAKING)
					_say(item.lead,-1)
				else:
					_change(INPUT)
		INPUT, RESTORED:
			if remaining()<=0:
				_miss("Время вышло. Повторите попытку.")
			elif item.kind==Story.HOLD and dragging:
				if pointer.distance_to(target())<=radius():
					outside = 0
					held = minf(HOLD_TIME,held+delta)
					if held>=HOLD_TIME:
						_success()
				else:
					outside += delta
					if outside>=0.24:
						_miss("Вернитесь в круг и удерживайте сигнал.")
		RETRY:
			if elapsed-delta<0.45 and elapsed>=0.45:
				audio.cue(Audio.BREATH)
			if elapsed>=(2.7 if item.kind==Story.CHOICE else 1.45):
				held = 0
				_change(RESTORED if restored else INPUT)
		SPEAKING:
			var duration := 3.8
			if item.kind!=Story.LISTEN:
				speech.visible_characters = item.lead.length()+floori(elapsed*26)
				duration = 2.45 + item.end.length()/26.0
			if elapsed>=duration:
				if index==Story.LINES.size()-1:
					_change(BREAK)
					audio.cue(Audio.STATIC)
				else:
					_begin(index+1)
		BREAK:
			if elapsed>=0.7:
				restored = true
				_change(RESTORED)
				audio.silence()
				audio.cue(Audio.CHIME)
				_say("Земля, я вас слышу.",-1)
		SIGNED_OFF:
			speech.visible_characters = floori(elapsed*18)
			if elapsed-delta<0.9 and elapsed>=0.9:
				audio.silence()
			if elapsed>=FAREWELL:
				complete()
	var noise: float = LOSS[index]
	if item.kind==Story.HOLD:
		noise += 0.24*held/HOLD_TIME
	if restored:
		interference = 0
	else:
		interference = move_toward(interference,noise,delta*0.17)
	orbit.set_shader_parameter("seconds",seconds)
	glitch.set_shader_parameter("seconds",seconds)
	glitch.set_shader_parameter("intensity",interference)
	display.queue_redraw()
