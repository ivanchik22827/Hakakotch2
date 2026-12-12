extends Control

const MONO := preload("res://chapters/intro/fonts/JetBrainsMono-Medium.ttf")
const LINEN := Color("f6ead0")
const DIM := Color("b4b09d")
const RED := Color("fa4835")

var selected := 0
var pulse := 0.0
var selection_y := 327.0
var target_y := 327.0
var page := Vector2(1152,648)

func _ready() -> void:
	get_parent().resized.connect(_layout)
	_layout()

func _layout() -> void:
	var area: Vector2 = get_parent().size
	if area.x <= 0. or area.y <= 0.:
		return
	var zoom := minf(area.x / size.x, area.y / size.y)
	scale = Vector2.ONE * zoom
	page = area / zoom
	position = Vector2(0, (area.y - size.y * zoom) * .5)
	get_parent().material.set_shader_parameter("page", page)
	queue_redraw()

func reset() -> void:
	select(0)
	selection_y = target_y
	pulse = 1.

func select(index: int) -> void:
	selected = index
	var button := $Actions.get_child(index) as Button
	target_y = $Actions.position.y + button.position.y + button.size.y * .5
	pulse = .39

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if pulse <= 0. and selection_y == target_y:
		return
	pulse = move_toward(pulse, 0., delta * 2.85)
	selection_y = lerpf(selection_y,target_y,1. - exp(-delta * 20.))
	if absf(selection_y - target_y) < .01:
		selection_y = target_y
	$Title.material.set_shader_parameter("glitch", pulse)
	queue_redraw()

func _draw() -> void:
	if not is_visible_in_tree():
		return
	_draw_footer()
	_draw_selection()

func _diamond(c: Vector2, r: float, color: Color, width := 1.) -> void:
	var x := Vector2(r,0)
	var y := Vector2(0,r)
	draw_polyline(PackedVector2Array([c-y,c+x,c+y,c-x,c-y]),color,width,true)

func _draw_footer() -> void:
	var at := Vector2(110.,size.y*.5 + page.y*.5 - 45.)
	for key in ["↑","↓","ВЫБОР","ENTER","ПОДТВЕРДИТЬ","ESC","ПРОДОЛЖИТЬ"]:
		var w: float = key.length() * 6.7 + 12.
		if key in ["ВЫБОР","ПОДТВЕРДИТЬ","ПРОДОЛЖИТЬ"]:
			draw_string(MONO,at + Vector2(3,4),key,HORIZONTAL_ALIGNMENT_LEFT,-1,11,DIM)
			at.x += w + 12.
		else:
			draw_rect(Rect2(at - Vector2(0,10),Vector2(w,20)),Color(LINEN,.52),false,1.)
			draw_string(MONO,at + Vector2(6,4),key,HORIZONTAL_ALIGNMENT_LEFT,-1,11,LINEN)
			at.x += w + 5.

func _draw_selection() -> void:
	var x: float = $Actions.position.x
	var end: float = $Actions.get_rect().end.x
	var y := selection_y - 25.
	var hot := Color("b62b20",.84 + .14 * pulse)
	var cool := Color("721510",.035)
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(end,y),Vector2(end,y+50.),Vector2(x,y+50.)]),
		PackedColorArray([hot,cool,cool,hot]))
	for h in [y,y+50.]:
		draw_line(Vector2(x,h),Vector2(end-21.,h), Color(RED,.41),1.)
	draw_rect(Rect2(x,y,3,50),RED)
	for button in $Actions.get_children():
		var c: Vector2 = $Actions.position + button.position + Vector2(25,button.size.y*.5)
		var strength := maxf(0.,1. - absf(c.y-selection_y)/45.)
		_diamond(c,6.+strength*2.,DIM.lerp(LINEN,strength),1.25)
		draw_circle(c,strength*3.,LINEN,true,-1.,true)
		for side in [-1,1]:
			draw_line(c + Vector2(0,side*10),c + Vector2(0,side*15),Color(LINEN,strength),1.)
