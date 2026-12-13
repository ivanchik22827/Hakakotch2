extends "res://chapters/marina/puzzles/puzzle.gd"

signal stage_completed(number: int)
signal signing_off    ## звучит «Конец связи»: рамку пора убрать, финальные помехи идут на весь экран
signal return_finished

const Story := preload("contact_bridge.gd")
const Audio := preload("earth_audio.gd")
const Qte := preload("res://core/qte_sounds.gd")
const PEAK := Vector3(.94,.64,1.)
const PRESSURE := [0.,0.,0.,0.,.035,.09,.18,.31,.52,1.]
const SIGNOFF := "Конец связи!.."
const HOLD_TIME := 5.4
const SEGMENTS := 6
const FRAME_LEAVES := .7   ## за это время рамка успевает уйти, раньше финальные помехи не начинаем
enum { OPENING, INPUT, RETRY, SPEAKING, SIGNED_OFF, SURGE, MOTIF, RETURN, DONE, BUILDUP }

@export_file("*.tscn") var next_scene := ""
var sound_enabled := true
@onready var hud = $Hud
@onready var post = $Post
@onready var display = $Guidance/Display
@onready var audio = $Audio
@onready var film: VideoStreamPlayer = $Film
@onready var cut = $Return
var state := OPENING
var index := 0
var item: Dictionary
var seconds := 0.
var elapsed := 0.
var skipped := false
var misses := 0
var answer := 0
var step := 0
var pointer := Vector2(-100,-100)
var dragging := false
var held := 0.
var outside := 0.
var paused := false
var scale_ui := 1.
var origin := Vector2.ZERO
var miss_age := 1.
var sign_chars := 0
var window := 0.


func _ready() -> void:
	display.session = self
	hud.set_combat_visible(false)
	hud.fade_to(0.,0.)
	resized.connect(_fit)
	get_window().focus_exited.connect(_pause.bind(true))
	get_window().focus_entered.connect(_pause.bind(false))
	_fit()
	audio.mix_stage(0)
	_begin(0)


func _fit() -> void:
	scale_ui = maxf(.01,minf(size.x/1280.,size.y/720.))
	origin = (size-Vector2(1280,720)*scale_ui)*.5
	$Earth.material.set_shader_parameter("aspect",size.x/maxf(1.,size.y))
	var k := minf(scale_ui,1.25)
	hud._dlg.offset_top = -122.*k
	hud._dlg.offset_bottom = -18.*k
	hud._dlg_line.add_theme_font_size_override("normal_font_size",maxi(12,roundi(21*k)))
	hud._dlg_line.offset_left = 140*k
	hud._dlg_line.offset_right = -138*k
	hud._next.offset_left = -127*k
	hud._next.add_theme_font_size_override("font_size",maxi(10,roundi(14*k)))
	hud._dlg_div.offset_left = 124*k
	hud._dlg_div.offset_right = 124*k+1
	hud._dlg_speaker.offset_right = 116*k
	hud._dlg_line.offset_top = 5*k
	hud._dlg_line.offset_bottom = -5*k


func _pause(value: bool) -> void:
	paused = value
	if value and dragging:
		dragging = false
		elapsed = 0.
		window = limit()
	for voice in audio.voices:
		voice.stream_paused = value
	film.paused = value
	for player in [cut.glitch_player,cut.hum_player,cut.data_player]:
		player.stream_paused = value


func _change(next: int) -> void:
	state = next
	elapsed = 0.
	outside = 0.
	dragging = false
	skipped = false
	hud._next.text = Game.next_label("ДАЛЕЕ") if _speaking() else ""
	display.queue_redraw()


## На экране реплика, задания нет: E её листает.
func _speaking() -> bool:
	return state in [OPENING,SPEAKING,SIGNED_OFF] or state==RETRY and item.kind==Story.CHOICE


## Первое нажатие допечатывает реплику, второе открывает следующую.
func _skip_line() -> void:
	if state==SIGNED_OFF or hud._dlg_line.visible_characters<0:
		skipped = true
	else:
		hud.advance_line()


func _reading() -> float:
	if item.kind==Story.HOLD:
		return Game.read_time(item.lead+item.end,5.6)
	return Game.read_time(item.lead)


func _begin(n: int) -> void:
	index = n
	item = Story.LINES[n]
	step = 0
	misses = 0
	held = 0.
	answer = randi_range(0,1)
	_change(OPENING)
	if item.kind==Story.HOLD:
		hud._show_dialogue("Марина",item.lead+" "+item.end)
		post.transition_to(PEAK*.68,4.1)
	else:
		hud._show_dialogue("Марина",item.lead)
		post.transition_to(PEAK*PRESSURE[n],1.8)
	if n==3 or n==7:
		var stage := 1 if n==3 else 2
		stage_completed.emit(stage)
		audio.mix_stage(stage)


func count_steps() -> int:
	match item.kind:
		Story.TIMING: return Story.BEATS[index-3].size()
		Story.TRACE: return route().size()-1
		Story.HOLD: return SEGMENTS
	return 1


func route() -> Array:
	return Story.PATHS[index-5]


func required_button() -> int:
	if item.kind==Story.TIMING:
		return 1+(step+index-3)%2
	return MOUSE_BUTTON_RIGHT if index==6 else MOUSE_BUTTON_LEFT


func timing() -> float:
	return (1.35 if index==3 else 1.15)-.075*step+.09*mini(misses,3)


func tolerance() -> float:
	return (.185 if index==3 else .15)+.035*mini(misses,4)


func limit() -> float:
	match item.kind:
		Story.CHOICE: return 8.-index
		Story.TIMING: return timing()+tolerance()
		Story.TRACE: return 1.4+(count_steps()-step)*(.78 if index==5 else .60)+.35*mini(misses,4)
		Story.HOLD: return 1.8+HOLD_TIME-held+.3*mini(misses,4)
	return 1.


func radius() -> float:
	var help := 4.*mini(misses,4)
	match item.kind:
		Story.TIMING: return 43.-step*3.+help
		Story.TRACE: return (32. if index==5 else 26.)+help
	return 54.-held*4.+help


func target() -> Vector2:
	if item.kind==Story.TIMING:
		var base: Vector2 = Story.BEATS[index-3][step]
		return base+Vector2(54.*sin(elapsed*2.4+step),34.*cos(elapsed*2.1+index))
	if item.kind==Story.TRACE:
		return route()[step]
	return hold_point(held)


func hold_point(t: float) -> Vector2:
	return Vector2(640,231)+Vector2(204*sin(t*1.53),93*sin(t*2.62))


func _arm() -> void:
	var first := state!=INPUT   # следующая точка того же задания сигнала не требует
	_change(INPUT)
	window = limit()
	if first and item.kind!=Story.CHOICE:
		Qte.play(self,&"tick")


func _repel() -> void:
	if PRESSURE[index]>0. and item.kind!=Story.HOLD:
		var level: float = PRESSURE[index]
		post.repel(PEAK*level*(1.-.44*step/count_steps()),PEAK*level*.56)
	display.hit()
	if item.kind==Story.CHOICE:
		audio.play(Audio.CHIME)
	else:
		Qte.play(self,&"ok" if step==count_steps() else &"step")


func _sign_off() -> void:
	_change(SIGNED_OFF)
	signing_off.emit()
	post.repel(PEAK*.12,PEAK*.12)
	audio.silence()
	hud._show_dialogue("Марина",SIGNOFF)
	hud._dlg_tw.kill()
	hud._type_player.stop()
	hud._dlg_line.visible_characters = 0


func _advance() -> void:
	step += 1
	_repel()
	if step==count_steps():
		if item.kind==Story.HOLD:
			_sign_off()
			return
		_change(SPEAKING)
		var text: String = item.lead.trim_suffix("…")+" "+item.end.trim_prefix("…")
		hud._show_dialogue("Марина",text)
		hud._dlg_line.visible_characters = item.lead.trim_suffix("…").length()
		hud._dlg_tw.kill()
		hud._dlg_tw = hud.create_tween()
		hud._dlg_tw.tween_property(hud._dlg_line,"visible_characters",text.length(),item.end.length()/32.)
		hud._dlg_tw.tween_callback(func(): hud._dlg_line.visible_characters = -1; hud._type_player.stop())
	elif item.kind==Story.TIMING:
		_arm()


func _miss() -> void:
	misses += 1
	miss_age = 0.
	display.miss()
	step = maxi(0,step-1)
	held = step*HOLD_TIME/SEGMENTS
	_change(RETRY)
	if item.kind==Story.CHOICE:
		var replies := ["Простите, я сбилась. Ещё раз…", "Секунду, сверюсь с записями…", "Нет, подождите. Я начну сначала…"]
		hud._show_dialogue("Марина",replies[index])
		audio.play(Audio.BREATH)
	else:
		if PRESSURE[index]>0.:
			post.transition_to(PEAK*PRESSURE[index],.24)
		Qte.play(self,&"miss")


func _trace(to: Vector2, previous: Vector2) -> void:
	var nodes := route()
	var samples := maxi(1,ceili(previous.distance_to(to)/10.))
	for j in range(1,samples+1):
		var p := previous.lerp(to,float(j)/samples)
		var end: Vector2 = nodes[step+1]
		if p.distance_to(end)<=24.:
			_advance()
			if not dragging:
				return
		elif p.distance_to(Geometry2D.get_closest_point_to_segment(p,nodes[step],end))>radius():
			_miss()
			return


func _input(event: InputEvent) -> void:
	if _speaking() and not paused and Game.is_next(event):
		get_viewport().set_input_as_handled()
		_skip_line()
	elif event.is_action_pressed("ui_cancel") and state not in [SURGE,MOTIF,RETURN,DONE]:
		get_viewport().set_input_as_handled()
		if get_tree().current_scene==self or exited.get_connections().size()>0:
			exit()
		else:
			queue_free()
	elif event is InputEventMouse:
		_mouse(event)


func push_screen_mouse(event: InputEventMouse, uv: Vector2) -> void:
	var local := event.duplicate() as InputEventMouse
	local.position = uv*size
	_mouse(local)


func _inside_target() -> bool:
	var d := (pointer-target()).abs()
	var r := radius()
	return d.x<=maxf(49.,r) and d.y<=r


func _mouse(event: InputEventMouse) -> void:
	if paused:
		return
	var old := pointer
	pointer = (event.position-origin)/scale_ui
	if state!=INPUT:
		return
	if event is InputEventMouseMotion:
		if dragging and item.kind==Story.TRACE:
			_trace(pointer,old)
		return
	if not event is InputEventMouseButton or event.button_index not in [1,2]:
		return
	if not event.pressed:
		if dragging and event.button_index==required_button():
			if item.kind==Story.TRACE:
				_trace(pointer,old)
			if dragging:
				_miss()
		return
	if item.kind==Story.CHOICE:
		if event.button_index-1==answer:
			_advance()
		else:
			_miss()
	elif event.button_index!=required_button():
		_miss()
	elif item.kind==Story.TIMING:
		if absf(elapsed-timing())<=tolerance() and _inside_target():
			_advance()
		else:
			_miss()
	elif _inside_target():
		dragging = true


func _process(delta: float) -> void:
	if paused or _closed or state==DONE:
		return
	miss_age += delta
	$Earth.position = Vector2(sin(miss_age*81.),cos(miss_age*67.))*maxf(0.,1.-miss_age/.22)*6.*scale_ui
	seconds += delta
	elapsed += delta
	$Earth.material.set_shader_parameter("seconds",seconds)
	display.queue_redraw()
	match state:
		OPENING:
			if skipped or elapsed>=_reading():
				if item.kind==Story.HOLD:
					hud.clear_subtitle()
					_change(BUILDUP)
					post.transition_to(PEAK,.68)
				elif item.kind==Story.LISTEN:
					_begin(index+1)
				else:
					_arm()
		BUILDUP:
			if elapsed>=.85:
				_arm()
		INPUT:
			_play(delta)
		RETRY:
			if item.kind==Story.CHOICE:
				if skipped or elapsed>=Game.read_time(hud._dlg_line.text):
					_change(OPENING)
					hud._show_dialogue("Марина",item.lead)
			elif elapsed>=.65:
				_arm()
		SPEAKING:
			if skipped or elapsed>=Game.read_time(item.end):
				_begin(index+1)
		SIGNED_OFF:
			var chars := mini(SIGNOFF.length(),int(elapsed*4.4))
			if chars!=sign_chars:
				sign_chars = chars
				hud._dlg_line.visible_characters = chars
				audio.play(Audio.KEY)
			if skipped and elapsed>FRAME_LEAVES or elapsed>SIGNOFF.length()/4.4+.95:
				_change(SURGE)
				hud.clear_subtitle()
				audio.play(Audio.STATIC)
				post.transition_to(Vector3(.96,.8,1.),.48)
		SURGE:
			if elapsed>.62:
				_change(MOTIF)
				stage_completed.emit(3)
				post.final_impact()
		MOTIF:
			if elapsed>2.65:
				_return_cut()
		RETURN:
			_play_cut()


func _play(delta: float) -> void:
	if elapsed>window:
		_miss()
		return
	if item.kind==Story.HOLD and dragging:
		if _inside_target():
			outside = 0.
			held = minf(HOLD_TIME,held+delta)
			if held>=HOLD_TIME or held>=HOLD_TIME*(step+1)/SEGMENTS:
				_advance()
		else:
			outside += delta
			if outside>.22+.035*mini(misses,3):
				_miss()


func _return_cut() -> void:
	_change(RETURN)
	film.play()
	var effect: ShaderMaterial = cut.get_node("Effect").material
	for slot in ["frame_a","frame_b"]:
		effect.set_shader_parameter(slot,film.get_video_texture())
	effect.set_shader_parameter("elapsed",cut.DURATION)
	cut.show()
	cut.glitch_player.volume_db = -15.
	cut.hum_player.volume_db = -18.
	cut.data_player.volume_db = -22.
	for player in [cut.glitch_player,cut.hum_player,cut.data_player]:
		player.play()


func _play_cut() -> void:
	var t: float = maxf(0.,cut.DURATION-elapsed)
	cut.get_node("Effect").material.set_shader_parameter("elapsed",t)
	if elapsed>.7 and post.visible:
		post.hide()
		post._rupt_layer.hide()
		$Earth.hide()
		hud.fade_to(1.,0.)
	var fade := smoothstep(0.,3.,t)
	cut.glitch_player.volume_db = lerpf(-60.,-12.,fade)
	cut.hum_player.pitch_scale = .8+.6*fade
	cut.hum_player.volume_db = lerpf(-60.,-18.,fade)
	cut.data_player.volume_db = lerpf(-60.,-22.,fade)
	if t<=0.:
		_change(DONE)
		film.stop()
		cut.hide()
		for player in [cut.glitch_player,cut.hum_player,cut.data_player]:
			player.stop()
		return_finished.emit()
		if not next_scene.is_empty():
			get_tree().change_scene_to_file(next_scene)
		elif completed.get_connections().size()>0:
			complete()
