extends "res://chapters/marina/puzzles/biology/biology_puzzle.gd"
## Standalone presentation; the chapter still owns the original turn rules and audio.

const Art := preload("specimens.gd")
const GOLD := Art.GOLD
const SEA := Art.SEA
const WHITE := Art.WHITE
const INK := Art.INK
const DIM := Color("928759")
const SCREEN := Vector2(1600,900)
const SAMPLE := Vector2(117,268)
const RADIUS := 358.
const STEP := 71.
const BOARD := Vector2(380,380)

@onready var optics: ShaderMaterial = %Optics.material
@onready var face: FontVariation = theme.default_font.duplicate()
@onready var bold: FontVariation = theme.get_font("font","TitleLabel").duplicate()

var specimens := Art.new()
var time := 0.
var cold := 0.
var pulse := 0.
var strike := NONE
var last_point := Vector2.ZERO
var pointer_inside := false
var front := {}
var last_dish: Dish
var colonies := {}
var changed := {}
var expansion := 0.
var gutter := 0.
var buttons: Array[Button]
var pressure := {}
var hot := {}


func _ready() -> void:
	$AnalogScreen/Display.add_child(specimens)
	face.variation_embolden = .75
	bold.variation_embolden = 1.05
	bold.spacing_glyph = 1
	%Turn.add_theme_font_override("font",bold)
	%Turn.add_theme_font_size_override("font_size",29)
	%Turn.add_theme_color_override("font_color",GOLD)
	%Status.add_theme_font_override("font",face)
	%Status.add_theme_font_size_override("font_size",26)
	%Status.add_theme_color_override("font_color",WHITE)
	buttons = [%Divide,%Freeze,%Next,%Undo,%Retry,%Exit]
	for button in buttons:
		pressure[button] = 0.
		hot[button] = 0.
		button.button_down.connect(func(): pressure[button] = 1.)
		button.focus_mode = Control.FOCUS_NONE
	%Divide.pressed.connect(_divide)
	%Exit.pressed.connect(exit)
	resized.connect(_fit)
	_fit()
	super()
	board.mouse_exited.connect(_status)


func _fit() -> void:
	if not board:
		return
	if size.x <= 0. or size.y <= 0.:
		return
	var portrait := size.aspect() < 1.12
	var design := Vector2(832,1770) if portrait else SCREEN
	var k := minf(size.x/design.x,size.y/design.y)
	var page := size/k
	var left := Vector2(page.x*.238,page.y*.5)
	var right := Vector2(page.x*.724,page.y*.5)
	var zoom := minf(page.y/900.,page.x/1540.)
	if portrait:
		left = Vector2(page.x*.5,page.y-430)
		right = Vector2(page.x*.5,450)
		zoom = 1.
	# Keep circles round on 4:3 displays and distribute extra height at the edges.
	gutter = 0. if portrait else clampf((page.y/zoom-900.)*.28,0.,96.)
	%Turn.position.y = -gutter
	for action in [%Exit,%Undo,%Next]:
		action.position.y = 703.+gutter
	board.queue_redraw()
	legend.queue_redraw()
	legend.scale = Vector2.ONE*k*zoom
	board.scale = Vector2.ONE*k*zoom
	legend.position = left*k - legend.size*.5*legend.scale
	board.position = right*k - BOARD*board.scale
	optics.set_shader_parameter("dimensions",size)
	optics.set_shader_parameter("dish",right/page)
	optics.set_shader_parameter("sample_center",(legend.position+SAMPLE*legend.scale)/size)
	optics.set_shader_parameter("dish_radius",RADIUS*k*zoom)
	optics.set_shader_parameter("lens_radius",106.*k*zoom)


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
		local.relative = point-last_point
	last_point = point
	local.position = point
	local.global_position = point
	viewport.push_input(local,true)


func _step() -> float:
	return STEP


func _divide() -> void:
	audio.play(Sounds.BUTTON)
	freezing = false
	_refresh()


func _refresh() -> void:
	super()
	# Interpolate only the cells whose occupant changed this turn.
	var next := {}
	for p in game.culture:
		next[p] = 1
	for p in game.mold:
		next[p] = 2
	changed.clear()
	if last_dish == game:
		for p in next:
			if next[p] != colonies.get(p,0):
				changed[p] = true
	else:
		pulse = 0.
		hover = NONE
	last_dish = game
	colonies = next
	expansion = 0.
	%Divide.visible = game.result == Dish.PLAY
	front.clear()
	for p in game.cells:
		if game.can_place(p):
			front[p] = true
	optics.set_shader_parameter("alarm",smoothstep(.42,1.,game.mold.size()/25.))
	if game.result != Dish.PLAY:
		hover = NONE
		shake = NONE
	board.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _status() -> void:
	if game.result == Dish.WIN:
		%Status.text = "Образец сохранён"
	elif game.result == Dish.LOSS:
		%Status.text = "Плесень заняла чашку. Осталась копия образца."
	elif freezing:
		%Status.text = "Заморозка на три хода. Выберите область."
	elif clock < shake_until and game.mold.has(shake):
		%Status.text = "Ещё один сосед — и плесень отступит."
	elif game.mold.has(hover):
		%Status.text = "Клетки культуры вокруг плесени   %d / %d" % [game.neighbors(hover),game.threshold]
	elif clock < 5:
		%Status.text = "Споры прорастут в отмеченных кружках."
	else:
		%Status.text = "Выберите клетку рядом с культурой."


func _mouse(event: InputEvent) -> void:
	if game.result != Dish.PLAY:
		return
	var last := hover
	var old := game.drops
	super(event)
	if hover not in game.cells:
		hover = NONE
	if hover != last:
		_status()
	var valid := not game.targets(hover).is_empty() if freezing else front.has(hover)
	board.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if valid else Control.CURSOR_ARROW
	if game.drops != old:
		strike = hover
		pulse = 1.


func _process(delta: float) -> void:
	super(delta)
	time += delta
	expansion = minf(1.,expansion+delta*3.1)
	cold = move_toward(cold,float(freezing),delta*4.5)
	pulse = maxf(0.,pulse-delta*2.35)
	optics.set_shader_parameter("seconds",time)
	optics.set_shader_parameter("chill",cold)
	optics.set_shader_parameter("pulse",pulse)
	var redraw := false
	for button in buttons:
		var old: float = pressure[button]
		var glow: float = hot[button]
		pressure[button] = move_toward(old,float(button.button_pressed and not button.toggle_mode),delta*7.)
		hot[button] = move_toward(glow,float(button.is_hovered() and not button.disabled),delta*7.)
		if old != pressure[button] or glow != hot[button]:
			redraw = true
	if redraw:
		legend.queue_redraw()
	if game.result != Dish.PLAY:
		board.queue_redraw()


func _text_line(c: Control, at: Vector2, value: String, height: int, color: Color,
		width := -1., strong := true) -> void:
	c.draw_string(bold if strong else face,at,value,HORIZONTAL_ALIGNMENT_CENTER if width > 0 else
			HORIZONTAL_ALIGNMENT_LEFT,width,height,color)


func _arrow(c: Control, p: Vector2, size_px: float, ink: Color, direction := 1) -> void:
	var d := Vector2.RIGHT*direction*size_px
	var v := Vector2.DOWN*size_px*.79
	c.draw_colored_polygon(PackedVector2Array([p-d*.5-v,p+d*.5,p-d*.5+v]),ink)


func _draw_legend() -> void:
	# Inverse-video title and turn counter share one continuous baseline.
	legend.draw_set_transform(Vector2.UP*gutter)
	legend.draw_rect(Rect2(0,0,656,56),GOLD)
	legend.draw_rect(Rect2(474,4,178,48),INK)
	for i in 3:
		var x := 19.+i*12.
		legend.draw_line(Vector2(x,41),Vector2(x+10,15),INK,6,true)
	_text_line(legend,Vector2(80,39),"БИОЛАБОРАТОРИЯ",30,INK)
	legend.draw_set_transform(Vector2.UP*gutter*.5)
	var heading := "ОКРУЖИТЕ ПЛЕСЕНЬ"
	if game.result == Dish.WIN:
		heading = "РОСТ ОСТАНОВЛЕН"
	elif game.result == Dish.LOSS:
		heading = "ОБРАЗЕЦ ПОТЕРЯН"
	_text_line(legend,Vector2(0,126),heading,40,GOLD,656)
	for j in 3:
		_arrow(legend,Vector2(10+19*j,112),13,GOLD)
		_arrow(legend,Vector2(646-19*j,112),13,GOLD,-1)
	legend.draw_set_transform(Vector2.ZERO)
	_draw_sample()
	if game.result == Dish.PLAY:
		_tool(%Divide,"ДЕЛЕНИЕ",not freezing,false)
		_tool(%Freeze,"ЗАМОРОЗКА",freezing,true)
	elif game.result == Dish.LOSS:
		_retry()
	for j in 31:
		legend.draw_line(Vector2(21.5*j,674+gutter*.5),Vector2(21.5*j+10,674+gutter*.5),Color(GOLD,.79),3.)
	if game.result == Dish.PLAY:
		_command(%Undo,"Z","Отменить")
		_command(%Next,"ПРОБЕЛ","Завершить ход")
	_command(%Exit,"ESC","Выйти")


func _draw_sample() -> void:
	# Magnified silhouette from the same type of colony as the field.
	var n := game.mold.size()
	var fraction := n/float(game.cells.size())
	var tint := GOLD if n < 20 else Color("ff8352")
	legend.draw_circle(SAMPLE,105,Color(GOLD,.45),false,1.4,true)
	for j in 48:
		var d := Vector2.UP.rotated(j*TAU/48.)
		legend.draw_line(SAMPLE+d*98.,SAMPLE+d*(87. if j%6==0 else 94.),Color(GOLD,.66),1.3,true)
	Art.corners(legend,Rect2(SAMPLE-Vector2.ONE*106.,Vector2.ONE*212.),20.,GOLD,3.)
	if n > 0:
		specimens.mold(legend,SAMPLE,81,1,true)
	else:
		Art.culture(legend,SAMPLE,67,0,time)
	legend.draw_polyline(PackedVector2Array([SAMPLE+Vector2(51,-41),Vector2(199,195),
			Vector2(252,195)]),GOLD,2.,true)
	legend.draw_circle(SAMPLE+Vector2(51,-41),4,WHITE)
	_text_line(legend,Vector2(269,204),"ПЛЕСЕНЬ",26,tint)
	_text_line(legend,Vector2(264,291),"%d%%" % roundi(fraction*100.),82,tint)
	_text_line(legend,Vector2(480,284),"Предел 40%",25,GOLD,-1,false)
	for j in 25:
		legend.draw_rect(Rect2(270+j*15.3,315,11,26),tint if j<n else Color(GOLD,.2))
	legend.draw_line(Vector2(652,307),Vector2(652,349),tint,3,true)


func _tool(btn: Button, caption: String, selected: bool, freeze: bool) -> void:
	var box := btn.get_rect()
	var p := box.position
	var color := DIM if btn.disabled else GOLD
	var face_color := GOLD.lerp(WHITE,hot[btn])
	var text_color := INK if selected else color
	var travel: float = pressure[btn]*5.
	legend.draw_rect(box,Color(color,.35),false,3.)
	box.position.y += travel
	box.size.y -= 6.
	legend.draw_rect(box,face_color if selected else INK.lerp(color,hot[btn]*.18))
	legend.draw_rect(box,color,false,4.)
	var center := box.get_center()
	if freeze:
		Art.snow(legend,Vector2(p.x+40,center.y),20,text_color)
	else:
		Art.drop(legend,Vector2(p.x+43,center.y+7),13,text_color)
	_text_line(legend,Vector2(p.x+77,center.y+9),caption,26,text_color)
	if freeze:
		_text_line(legend,Vector2(p.x+268,center.y+8),"F",22,text_color)
	else:
		_text_line(legend,Vector2(p.x+235,center.y+8),"ЛКМ",21,text_color)
	var amt := game.doses if freeze else game.drops
	_text_line(legend,p+Vector2(0,150),"%s  %d/2" % ["Ампулы" if freeze else "Капли",amt],23,color,-1,false)
	legend.draw_rect(Rect2(p+Vector2(164,112),Vector2(146,42)),color,false,2.5)
	for j in 2:
		legend.draw_rect(Rect2(p+Vector2(170+j*69,119),Vector2(64,28)),color if j<amt else Color(color,.1))


func _command(btn: Button, key: String, action: String) -> void:
	var center: Vector2 = btn.get_rect().get_center()+Vector2.DOWN*pressure[btn]*4.
	var color := DIM if btn.disabled else GOLD.lerp(WHITE,hot[btn])
	var w := maxf(55.,key.length()*16.+25)
	legend.draw_rect(Rect2(center-Vector2(w*.5,41),Vector2(w,36)),color)
	_text_line(legend,center+Vector2(-w*.5,-15),key,22,INK,w)
	_text_line(legend,center+Vector2(-130,36),action,26,color,260,false)


func _retry() -> void:
	var box: Rect2 = %Retry.get_rect()
	box.position.y += pressure[%Retry]*4.
	legend.draw_rect(box,GOLD.lerp(WHITE,hot[%Retry]))
	_text_line(legend,box.position+Vector2(0,83),"ПОВТОРИТЬ",34,INK,box.size.x)


func _draw_board() -> void:
	var playing := game.result == Dish.PLAY
	var preview := playing and freezing and not game.targets(hover).is_empty()
	var valid := playing and not freezing and front.has(hover)
	_draw_graticule()
	for p in game.cells:
		var point := _center(p)
		var tile := Rect2(point-Vector2.ONE*STEP*.5,Vector2.ONE*STEP)
		if front.has(p) and playing and not freezing:
			board.draw_rect(tile.grow(-2),Color(MINT,.085))
			Art.crosshair(board,point,6,Color(MINT,.77),2.)
		if game.mold.has(p):
			board.draw_rect(tile.grow(-1),Color("703a2fc7"))
		elif game.culture.has(p):
			board.draw_rect(tile.grow(-1),Color("256457ba"))
		if preview and game.near(p,hover):
			board.draw_rect(tile.grow(-1),Color(ICE,.27))
		elif valid and p == hover:
			board.draw_rect(tile.grow(-1),Color(MINT,.27))
		for side in Dish.SIDES:
			var outer: bool = (p+side) not in game.cells
			if not outer and (side.x<0 or side.y<0):
				continue
			var edge := point+Vector2(side)*STEP*.5
			var v := Vector2(side).orthogonal()*STEP*.5
			board.draw_line(edge-v,edge+v,SEA if outer else Color(SEA,.42),2.6 if outer else 1.4,true)
		board.draw_circle(tile.position,2.,Color(SEA,.7),true,-1,true)
	for p in game.mold:
		for side in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE,Vector2i(-1,1)]:
			if side.x and side.y and (game.mold.has(p+Vector2i(side.x,0)) or game.mold.has(p+Vector2i(0,side.y))):
				continue
			if game.mold.has(p+side):
				board.draw_line(_center(p),_center(p+side),Color("703926"),13.,true)
				board.draw_line(_center(p),_center(p+side),Color("da843e"),2.5,true)
	for p in game.cells:
		var at := _center(p)
		var variant := (p.x+2*p.y)%3
		var growth := .35+.65*ease(expansion,.35) if changed.has(p) else 1.
		if game.culture.has(p) or (valid and p==hover):
			Art.culture(board,at,STEP*.409*growth,variant,time)
		elif game.mold.has(p):
			if p == shake and clock < shake_until and playing:
				at.x += 1.7*sin(36*clock)
			specimens.mold(board,at,STEP*.465*growth,variant)
			if game.mold[p]>0 or (preview and game.near(p,hover)):
				Art.ice(board,at,STEP*.47,game.mold[p])
		elif p in game.spores and game.active_spore(p):
			Art.spore(board,at,STEP*.305,time)
	if hover != NONE and playing:
		var color := ICE if preview else (MINT if valid else Color(WHITE,.55))
		Art.corners(board,Rect2(_center(hover)-Vector2.ONE*33,Vector2.ONE*66),15,color,3.8)
	if pulse > 0. and strike != NONE:
		board.draw_circle(_center(strike),STEP*(1.15-pulse*.87),Color(WHITE,pulse*.8),false,3.*pulse,true)
	if game.result == Dish.WIN:
		for p in game.mold:
			for side in Dish.SIDES:
				if not game.mold.has(p+side):
					var edge := _center(p)+Vector2(side)*STEP*.5
					var half := Vector2(side).orthogonal()*STEP*.5
					board.draw_line(edge-half,edge+half,Color(MINT,.38),10.,true)
					board.draw_line(edge-half,edge+half,WHITE,3.,true)


func _draw_graticule() -> void:
	var ink := SEA.lerp(ICE,cold)
	var stripe := GOLD if game.mold.size() < 20 else Color("ff8352")
	for j in 28:
		var p := Vector2(5+j*27.3,-17-gutter)
		board.draw_colored_polygon(PackedVector2Array([p,p+Vector2(14,0),p+Vector2(10,13),p+Vector2(-4,13)]),stripe)
	board.draw_circle(BOARD,RADIUS,Color(ink,.7),false,2.1,true)
	board.draw_circle(BOARD,RADIUS+10.,Color(ink,.36),false,1.3,true)
	for j in 144:
		var d := Vector2.UP.rotated(j*TAU/144.)
		var major := j%6==0
		board.draw_line(BOARD+d*(RADIUS+2.),BOARD+d*(RADIUS+(17. if major else 7.)),
				ink if major else Color(ink,.46),2. if major else 1.3,true)
	for j in 4:
		var a := PI*.5*j
		board.draw_arc(BOARD,RADIUS-4.,a-.15,a+.15,40,ink,3.,true)
	var y := 781.+gutter*.75
	Art.culture(board,Vector2(21,y),16.,0,time)
	_text_line(board,Vector2(48,y+8),"Культура",23,MINT)
	Art.spore(board,Vector2(244,y),13.,time)
	_text_line(board,Vector2(271,y+8),"Спора",23,GOLD)
	Art.ice(board,Vector2(418,y),14.,2)
	_text_line(board,Vector2(446,y+8),"Заморозка",23,ICE)
	Art.crosshair(board,Vector2(629,y),9,MINT,2.6)
	_text_line(board,Vector2(651,y+8),"Деление",23,MINT)
