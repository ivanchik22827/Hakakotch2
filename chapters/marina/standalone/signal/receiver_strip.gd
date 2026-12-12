extends "res://chapters/marina/puzzles/signal/channel.gd"
## The native controls handle focus, dragging, shortcuts and pointer capture.
## The animated optics and readouts are separate, non-interactive layers.

signal detent

var face: FontVariation
var heading: FontVariation
const OPTICS := preload("optics.gdshader")
const CENTER := Vector2(82,125)
const BUTTON := Vector2(604,125)
const TRACK := Vector2(348,125)
const MUTED := Color("e4b565")
var glass := ShaderMaterial.new()
var legend := Control.new()
var fine_drag := false
var hover := Vector3.ZERO
var caption: String
var displayed := Vector2.ZERO
var speed := Vector2.ZERO
var pressure := 0.0
var contacts := Vector3.ZERO
var initialized := false
var last_stop := 0


func setup(title: String, color: Color, offset: float, rotation_offset: float) -> void:
	ink = color
	caption = title.replace("    ", "   ")
	mounting = offset
	phase = rotation_offset
	size = Vector2(680,210)
	var surface := Control.new()
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(surface)
	surface.size_flags_vertical = SIZE_EXPAND_FILL
	var lens := ColorRect.new()
	glass.shader = OPTICS
	glass.set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))
	lens.material = glass
	for layer: Control in [lens, legend]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.size = size
		surface.add_child(layer)
	legend.draw.connect(_legend)
	dial.focus_mode = FOCUS_ALL
	dial.mouse_default_cursor_shape = CURSOR_DRAG
	dial.gui_input.connect(_dial_input)
	slider.min_value = -60
	slider.max_value = 60
	slider.step = 1
	slider.value_changed.connect(func(_value): adjusted.emit())
	# Match the transparent grabber to the full physical travel of the fader.
	var grip := PlaceholderTexture2D.new()
	grip.size = Vector2(38, 48)
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(state, grip)
	slider.mouse_default_cursor_shape = CURSOR_HSIZE
	depth.pressed.connect(cycle_depth)
	depth.button_down.connect(func(): pressure = 1.0)
	depth.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for item: Control in [dial, slider, depth]:
		surface.add_child(item)
		item.self_modulate.a = 0.0
	dial.size = Vector2(120,120)
	dial.position = CENTER - dial.size * 0.5
	slider.size = Vector2(314,80)
	slider.position = TRACK - slider.size * 0.5
	depth.size = Vector2(120,94)
	depth.position = BUTTON - depth.size * 0.5


func _dial_input(event: InputEvent) -> void:
	# In the centre the polar angle is unstable. Allow a fine linear drag there.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		fine_drag = event.pressed and event.position.distance_to(dial.size*.5) < 17.
	if event is InputEventMouseMotion and dragging and fine_drag:
		_turn((event.relative.x-event.relative.y)*.45)
		return
	super(event)


func _process(delta: float) -> void:
	var goal := Vector2(angle, slider.value)
	if not initialized:
		displayed = goal
		last_stop = roundi(angle / 10)
		initialized = true
	var step := roundi(angle / 10)
	if step != last_stop:
		last_stop = step
		detent.emit()
	# Exact damped spring step with a wrapped angular displacement.
	var gap := displayed - goal
	gap.x = wrapf(gap.x, -180, 180)
	var rate := 52.0
	var impulse := speed + gap * rate
	var decay := exp(-rate * delta)
	displayed = goal + (gap + impulse * delta) * decay
	speed = (speed - impulse * rate * delta) * decay
	pressure = move_toward(pressure, float(depth.button_pressed), delta * 7.5)
	var error := deviation()
	contacts = contacts.lerp(Vector3(float(error.x == 0), float(error.y == 0),
			float(error.z == 0)), 1.0 - exp(-14.0*delta))
	var over := get_viewport().gui_get_hovered_control()
	var state := Vector3(float(over == dial or dragging or dial.has_focus()),
			float(over == slider or slider.has_focus()),float(over == depth or depth.has_focus()))
	hover = hover.lerp(state, 1.-exp(-18.*delta))
	glass.set_shader_parameter("hover", hover)
	glass.set_shader_parameter("contact", contacts)
	glass.set_shader_parameter("angle", deg_to_rad(displayed.x + phase))
	glass.set_shader_parameter("shift", displayed.y * 138./60.)
	glass.set_shader_parameter("press", pressure)
	legend.queue_redraw()
	queue_redraw()



func _draw() -> void:
	# Open scales, with a pointer and a separate marker for each target axis.
	for i in 3:
		var x: float = [82,348,604][i]
		draw_string(heading,Vector2(x-82,32),["ПОВОРОТ","НАКЛОН","ГЛУБИНА"][i],HORIZONTAL_ALIGNMENT_CENTER,164,23,ink)
	for j in 48:
		var arm := Vector2.UP.rotated(j*TAU/48.)
		var major := j%6==0
		draw_line(CENTER+arm*60,CENTER+arm*(69 if major else 64),
				ink if major else Color(ink,.52),2.6 if major else 1.4,true)
	var theta := deg_to_rad(displayed.x + phase)
	draw_arc(CENTER,72,theta-PI*.5-.34,theta-PI*.5+.34,32,ink,3.,true)
	for j in range(-12,13):
		var pos := TRACK + Vector2(j*11.5,-11)
		draw_line(pos,pos-Vector2(0,14 if j%3==0 else 6),Color(MUTED,.85),1.6,true)
	var end := Vector2(138,0)
	var pos := TRACK + end*displayed.y/60.
	draw_line(TRACK-end,TRACK+end,Color(ink,.23),6,true)
	draw_line(TRACK,pos,ink,4,true)
	draw_line(TRACK-end,TRACK+end,Color(ink,.65),1.5,true)
	for j in 3:
		var p := Vector2(569+27*j,73)
		draw_line(p,p+Vector2(16,0), ink if plane==j else Color(MUTED,.45),5,true)


func _legend() -> void:
	var values := ["%d°" % roundi(wrapf(displayed.x + phase, -180.,180.)), "%d°" % roundi(displayed.y),["I","II","III"][plane]]
	for j in 3:
		var p: Vector2 = [CENTER,TRACK+Vector2(0,50),BUTTON+Vector2(0,pressure*5)][j]
		var color := ink.lerp(Color.WHITE, contacts[j]*.65)
		legend.draw_string(face,p+Vector2(-50,7),values[j],HORIZONTAL_ALIGNMENT_CENTER,100,24,color)
	legend.draw_string(face,Vector2(191,182),"−60",HORIZONTAL_ALIGNMENT_LEFT,-1,19,MUTED)
	legend.draw_string(face,Vector2(466,182),"+60",HORIZONTAL_ALIGNMENT_LEFT,-1,19,MUTED)







