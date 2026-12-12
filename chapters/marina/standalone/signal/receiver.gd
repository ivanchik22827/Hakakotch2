extends "res://chapters/marina/puzzles/signal/signal_puzzle.gd"
## SubViewport display. The original puzzle owns tolerances, tuning, sound
## and completion. No changes to the chapter's puzzle host are needed.

const Strip := preload("receiver_strip.gd")
const DISPLAY_THEME := preload("res://chapters/marina/puzzles/puzzle_theme.tres")
var face: FontVariation = DISPLAY_THEME.default_font.duplicate()
var heading: FontVariation = DISPLAY_THEME.get_font("font","TitleLabel").duplicate()
const PRINT := Color("ffe57e")
const SCALE_INK := Color("edaa44")
const DESIGN := Vector2(1600,900)
const C := Vector2(344,338)
const R := 264.0
@onready var deck: Control = $AnalogScreen/Display/Deck
var selected := 0
var tabs: Array[Button] = []
@onready var leave: Button = $AnalogScreen/Display/Deck/Bank/Leave
@onready var bank: Control = $AnalogScreen/Display/Deck/Bank
var pointer_inside := false
var local_press := false
var previous_point := Vector2.ZERO
var reception := Vector3.ZERO
var desired_reception := Vector3.ZERO
var clock := 0.0
var click_delay := 0.0


func _ready() -> void:
	face.variation_embolden = .75
	heading.variation_embolden = .95
	heading.spacing_glyph = 1
	resized.connect(_fit)
	_fit()
	var initial_turn := randf_range(18,34) * float([-1,1].pick_random())
	for i in 3:
		var strip := Strip.new()
		%Controls.add_child(strip)
		strip.position = Vector2(870,688)
		strip.visible = i == selected
		var tab := Button.new()
		tabs.append(tab)
		%Controls.add_child(tab)
		tab.position = Vector2(38+263*i,755)
		tab.size = Vector2(251,78)
		tab.flat = true
		tab.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tab.draw.connect(_draw_tab.bind(i))
		tab.pressed.connect(_select.bind(i))
		for state in ["hover","pressed","focus","normal"]:
			tab.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		strip.face = face
		strip.heading = heading
		strip.setup(NAMES[i], PRINT, MOUNTS[i], 30.0*i)
		strip.reset_channel(initial_turn + randf_range(-6,6),
				MOUNTS[i] - signi(MOUNTS[i])*randi_range(27,47), 2*(randi()%2))
		strip.adjusted.connect(_update_rings)
		strip.depth.pressed.connect(radio.tick)
		strip.detent.connect(_detent)
		channels.append(strip)
	field.gui_input.connect(_mouse)
	field.draw.connect(_draw_target)
	scope.draw.connect(_draw_scope)
	bank.draw.connect(_headings)
	leave.pressed.connect(exit)
	leave.draw.connect(_draw_leave)
	_update_rings()


func _fit() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var factor := minf(size.x/DESIGN.x, size.y/DESIGN.y)
	deck.scale = Vector2.ONE*factor
	deck.position = (size-DESIGN*factor)*.5
	field.position = Vector2(321,370)-C*field.scale


## Pass a mouse event and the hit UV on the display quad, with (0,0) at top left.
## For a drag keep forwarding motion and release, even beyond the display edge.
func push_screen_mouse(event: InputEventMouse, uv: Vector2) -> void:
	var viewport := get_viewport() as SubViewport
	if viewport == null:
		return
	var local := event.duplicate() as InputEventMouse
	var point := uv * viewport.get_visible_rect().size
	var inside := Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv)
	if pointer_inside != inside:
		pointer_inside = inside
		if inside:
			viewport.notify_mouse_entered()
		else:
			viewport.notify_mouse_exited()
	if local is InputEventMouseMotion:
		local.relative = point - previous_point
	previous_point = point
	local.position = point
	local.global_position = point
	viewport.push_input(local, true)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		local_press = event.pressed
	if event is InputEventKey and event.pressed and not event.echo and not local_press:
		if event.keycode in [KEY_1,KEY_2,KEY_3]:
			_select(event.keycode-KEY_1)
			get_viewport().set_input_as_handled()
	super(event)


func _update_rings() -> void:
	super()
	for i in 3:
		tabs[i].queue_redraw()
		var error := channels[i].deviation()
		rings.update_ring(i,error,PRINT if i == selected else SCALE_INK.darkened(.25))
		desired_reception[i] = 1.0 - (absf(error.x)/45.0 + absf(error.y)/84.0 + absf(error.z)*2.0)/3.0


func _detent() -> void:
	if click_delay <= 0.0:
		radio.tick()
		radio.click.volume_db = -25
		click_delay = .065


func _process(delta: float) -> void:
	if not local_press:
		super(delta)
	else:
		scope.queue_redraw()
	clock += delta
	click_delay -= delta
	rings.advance(delta, clock, settled)
	reception = reception.lerp(desired_reception, 1. - exp(-5. * delta))
	if won:
		scope.queue_redraw()


func _select(i: int) -> void:
	if won or _closed:
		return
	channels[selected].hide()
	selected = i
	channels[selected].show()
	radio.tick()
	_update_rings()


func _draw_tab(i: int) -> void:
	var tab := tabs[i]
	var rect := Rect2(Vector2.ZERO,tab.size)
	var active := i == selected
	var ink := Color("1b1920") if active else PRINT
	if active or tab.is_hovered() or tab.has_focus():
		tab.draw_rect(rect,PRINT if active else Color(PRINT,.15))
	tab.draw_rect(rect,PRINT,false,3)
	tab.draw_string(heading,Vector2(0,49),NAMES[i].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,251,26,ink)
	if aligned[i]:
		tab.draw_line(Vector2(0,88),Vector2(251,88),PRINT,5)


func _headings() -> void:
	bank.draw_rect(Rect2(30,15,1540,50),PRINT)
	bank.draw_string(heading,Vector2(51,51),"///   РАДИОПРИЁМНИК",HORIZONTAL_ALIGNMENT_LEFT,-1,32,Color("191820"))
	bank.draw_line(Vector2(30,681),Vector2(1570,681),PRINT,2)
	bank.draw_line(Vector2(847,704),Vector2(847,875),Color(PRINT,.55),2)
	bank.draw_string(face,Vector2(38,730),"КАНАЛ    [ 1   2   3 ]",HORIZONTAL_ALIGNMENT_LEFT,-1,23,PRINT)
	bank.draw_string(face,Vector2(38,879),"Добейтесь чистой волны на каждом канале.",HORIZONTAL_ALIGNMENT_LEFT,-1,21,PRINT)


func _draw_leave() -> void:
	leave.draw_rect(Rect2(2,2,216,46),Color("191820"))
	leave.draw_string(heading,Vector2(0,34),"ВЫХОД   ESC",HORIZONTAL_ALIGNMENT_CENTER,220,25,Color.WHITE if leave.is_hovered() else PRINT)


func _draw_target() -> void:
	field.draw_arc(C,305,0,TAU,320,SCALE_INK,1.6,true)
	for j in 120:
		var arm := Vector2.UP.rotated(j*TAU/120)
		var length := 25 if j%10==0 else (14 if j%5==0 else 7)
		field.draw_line(C+arm*(305-length),C+arm*305,SCALE_INK,2,true)
		if j%30==0:
			field.draw_dashed_line(C+arm*15,C+arm*280,Color(SCALE_INK,.45),1.5,7)
	field.draw_circle(C,12,PRINT,false,1.8,true)


func _draw_scope() -> void:
	var origin := Vector2(642,88)
	var area := Vector2(928,565)
	scope.draw_rect(Rect2(origin,area),SCALE_INK,false,1.5)
	for axis in 2:
		var along := Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var across := Vector2.DOWN if axis == 0 else Vector2.RIGHT
		var count := 60 if axis == 0 else 40
		for i in range(1,count):
			var p := origin + along*area*float(i)/count
			if i%5 == 0:
				scope.draw_dashed_line(p,p+across*area,Color(SCALE_INK,.34),1.4,5)
			var mid := p+across*area*.5
			var tick := across*(9 if i%5==0 else 4)
			scope.draw_line(mid-tick,mid+tick,SCALE_INK,1.6)
		var start := origin+across*area*.5
		scope.draw_line(start,start+along*area,SCALE_INK,1.5)
	var error := channels[selected].deviation()
	var noise := clampf((1.-reception[selected])*1.65,0.,1.)
	if not aligned[selected]:
		noise = maxf(noise,.19)
	var phase := clock*.7 + selected*2.1
	for layer in range(3,-1,-1):
		var wave := PackedVector2Array()
		var t := clock-layer*.046
		for x in 929:
			var u := float(x)/928.
			var a := u*TAU*(4.+error.y*.012)+phase+error.x*.03
			a += noise*(.34*sin(11.*u+t*7.)+.14*sin(t*18.)+layer*.13)
			var fuzz := sin(x*1.46+t*75.)*cos(x*.47-t*29.)+.38*sin(x*2.8+t*41.)
			var y := sin(a)*(.79+.10*noise*sin(a*.47+t*4.))
			y += noise*(.12*fuzz+.065*sin(a*4.+t*13.))
			y += error.z*.13*sin(a*2.+t*5.)
			wave.append(origin+Vector2(x,282.5-clampf(y,-1.,1.)*265))
		if layer == 0:
			scope.draw_polyline(wave,Color(SCALE_INK,.075),17,true)
			scope.draw_polyline(wave,Color(SCALE_INK,.32),7,true)
			scope.draw_polyline(wave,PRINT,3,true)
		else:
			scope.draw_polyline(wave,Color(SCALE_INK,.25/layer),2,true)
