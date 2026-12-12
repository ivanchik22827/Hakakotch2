extends "res://chapters/marina/puzzles/signal/signal_puzzle.gd"
## SubViewport display. The original puzzle owns tolerances, tuning, sound
## and completion. No changes to the chapter's puzzle host are needed.

const Strip := preload("receiver_strip.gd")
const DISPLAY_THEME := preload("res://chapters/marina/puzzles/puzzle_theme.tres")
var face: FontVariation = DISPLAY_THEME.default_font.duplicate()
var heading: FontVariation = DISPLAY_THEME.get_font("font","TitleLabel").duplicate()
const PRINT := Color("dceef6")
const SCALE_INK := Color("90c4d2")
const DESIGN := Vector2(1600,900)
const C := Vector2(344,338)
const R := 264.0
@onready var deck: Control = $AnalogScreen/Display/Deck
@onready var finish: ShaderMaterial = $AnalogScreen/Display/Sky.material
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
	for i in 3:
		var strip := Strip.new()
		%Controls.add_child(strip)
		strip.position = Vector2(0,104+236*i)
		strip.face = face
		strip.heading = heading
		strip.setup(NAMES[i], COLORS[i], MOUNTS[i], 30.0*i)
		strip.reset_channel(randf_range(12,40) * [-1,1].pick_random(),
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
	var stacked := size.aspect() < 1.17
	var design := Vector2(832,1770) if stacked else DESIGN
	var factor := minf(size.x/design.x, size.y/design.y)
	deck.scale = Vector2.ONE*factor
	deck.size = size/factor
	deck.position = Vector2.ZERO
	bank.position = Vector2((deck.size.x-680)*.5,deck.size.y-900) if stacked else Vector2(
			deck.size.x-740-(deck.size.x-1600)*.19, (deck.size.y-900)*.5)
	var center := Vector2(deck.size.x*.5,435) if stacked else Vector2(
			bank.position.x*.5,deck.size.y*.5)
	field.position = center - C*field.scale
	finish.set_shader_parameter("aspect",size.aspect())
	finish.set_shader_parameter("origin",center/deck.size.y)
	finish.set_shader_parameter("radius",R*field.scale.x/deck.size.y)
	finish.set_shader_parameter("bank_origin",bank.position/deck.size.y)
	finish.set_shader_parameter("unit",1./deck.size.y)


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
	super(event)


func _update_rings() -> void:
	super()
	for i in 3:
		var error := channels[i].deviation()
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
	finish.set_shader_parameter("reception", reception)
	finish.set_shader_parameter("clock", clock)
	if won:
		scope.queue_redraw()


func _headings() -> void:
	for i in 3:
		var x: float = [82,348,604][i]
		bank.draw_string(heading,Vector2(x-91,67),["ПОВОРОТ","НАКЛОН","ГЛУБИНА"][i],
				HORIZONTAL_ALIGNMENT_CENTER,182,23,PRINT)


func _draw_leave() -> void:
	var color := Color.WHITE if leave.is_hovered() or leave.has_focus() else Color("9bb9cd")
	leave.draw_string(face,Vector2(0,34),"Выход  Esc",HORIZONTAL_ALIGNMENT_RIGHT,150,22,color)


func _draw_target() -> void:
	var line := Color(SCALE_INK,.34)
	for j in range(-10,11):
		var h := sqrt(1.0 - pow(j/10.,2))*R
		for dir in [Vector2.RIGHT, Vector2.UP]:
			var p: Vector2 = C + dir*(R*j*.1)
			var extent: Vector2 = dir.orthogonal()*h
			field.draw_line(p-extent,p+extent,Color(SCALE_INK,.085),1,true)
	for ratio in [.18,.36,.52,.68,.84,1.,1.035,1.115]:
		field.draw_arc(C,R*ratio,0,TAU,320,line,1.1,true)
	for j in 180:
		var arm := Vector2.UP.rotated(j*TAU/180)
		var major := j%15==0
		var length := 17 if major else (10 if j%5==0 else 5)
		field.draw_line(C+arm*275,C+arm*(275+length),Color(SCALE_INK,.74),1.5,true)
		if major:
			var index := floori(j/15.)
			var color: Color = COLORS[index%3]
			field.draw_circle(C+arm*R,6,color,false,2,true)
			field.draw_line(C+arm*298,C+arm*301,color,4,true)
			field.draw_string(face,C+arm*321+Vector2(-20,5),str(index*30),
					HORIZONTAL_ALIGNMENT_CENTER,40,18,SCALE_INK)


func _draw_scope() -> void:
	var strength := 100 if not aligned.has(false) else mini(99,roundi(signal_quality*100.))
	scope.draw_string(heading,Vector2(4,864),"Сигнал  %d%%" % strength,
			HORIZONTAL_ALIGNMENT_LEFT,-1,23,PRINT)
	for j in 24:
		var x := 192+j*11
		scope.draw_line(Vector2(x,865),Vector2(x,865-6-j*.68),
				COLORS[0] if j < signal_quality*24 else Color("284756"),6,true)
	for j in 3:
		var y := 130+j*236
		var ink: Color = COLORS[j]
		scope.draw_line(Vector2(222,y),Vector2(666,y),Color(ink,.3),1.2,true)
		var err := channels[j].deviation()
		var wave := PackedVector2Array()
		for x in 445:
			var t := x * .066 - clock*3
			var noise := cos(3.2*t)*sin(9.1*t) + .4*sin(22*t)
			var w := sin(t+err.x*.04) + .32*sin(t*2+err.y*.06)
			w += noise*(.32*absf(err.z)+.38*(1.-signal_quality))
			wave.append(Vector2(222+x,y+14*w*smoothstep(0,40,min(x,444-x))))
		for width in [9,4,2]:
			scope.draw_polyline(wave,Color(ink,1. if width==2 else .09),width,true)












