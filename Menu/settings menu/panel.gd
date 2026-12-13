extends Control

const MONO := preload("res://chapters/intro/fonts/JetBrainsMono-Medium.ttf")
const JURA := preload("res://chapters/intro/fonts/Jura-Variable.ttf")
const LINEN := Color("fff0d6")
const MUTED := Color("b0ac99")
const RED := Color("f34936")
const WIDTH := 526.
const LEFT := 92.
var face := FontVariation.new()
var active := -1
var glitch := .8
var drift := Vector2.ZERO
var status := ""
var warning := false
var flash_index := -1
var light := 0.
var status_time := 0.
@onready var screen := get_parent()

func _ready() -> void:
	face.base_font = JURA
	face.variation_opentype = {&"wght":700}
	face.variation_embolden = .44
	face.spacing_glyph = 1
	screen.resized.connect(_layout)
	_layout()

func _layout() -> void:
	var zoom: float = minf(screen.size.x / size.x,screen.size.y / size.y)
	if zoom <= 0.:
		return
	scale = Vector2.ONE * zoom
	position = (screen.size - size * zoom) * .5
	$"../Evening".material.set_shader_parameter("page",screen.size / zoom)

func highlight(index: int) -> void:
	active = index
	glitch = maxf(.18,glitch)

func flash(index: int) -> void:
	flash_index = index
	light = 1.

func notify(message: String, error := false) -> void:
	status = message
	status_time = 3.2
	warning = error

func _process(delta: float) -> void:
	var target := (get_local_mouse_position() / size - Vector2(.5,.5)).limit_length(.65)
	drift = drift.lerp(target * 16.,1.-exp(-delta*3.))
	$"../Evening".material.set_shader_parameter("drift",drift)
	var art: ShaderMaterial = $"../Evening".material
	var amount: float = art.get_shader_parameter("ascii_amount")
	var target_amount: float = 1.0 - $Mode.ratio
	if amount != target_amount:
		art.set_shader_parameter("ascii_amount", move_toward(amount,target_amount,delta / .42))
	glitch = move_toward(glitch,0.,delta*2.7)
	$Title.material.set_shader_parameter("glitch",glitch)
	light = move_toward(light,0.,delta*3.8)
	if screen.listening < 0:
		status_time -= delta
	queue_redraw()

func _text(at: Vector2, value: String, height: int, color: Color, mono := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.) -> void:
	draw_string(MONO if mono else face,at,value,align,width,height,color)

func _line(a: Vector2, b: Vector2, dye: Color, thickness := 1.) -> void:
	draw_line(a,b,dye,thickness,true)

func _diamond(p: Vector2, r: float, color: Color) -> void:
	var x := Vector2(r,0)
	var y := Vector2(0,r)
	draw_polyline(PackedVector2Array([p-x,p-y,p+x,p+y,p-x]),color,1.35,true)

func _wash(box: Rect2, intensity: float) -> void:
	var a := Color("b02c20",intensity)
	var b := Color("761911",intensity*.04)
	draw_polygon(PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]),PackedColorArray([a,b,b,a]))
	draw_rect(Rect2(box.position,Vector2(2.,box.size.y)),RED)

func _heading(index: int, y: float, caption: String, start: float) -> void:
	var c := Vector2(LEFT+12.,y-6.)
	if index == 0:
		draw_rect(Rect2(c-Vector2(10,8),Vector2(20,13)),RED,false,1.5)
		_line(c+Vector2(0,5),c+Vector2(0,9),RED,1.5)
		_line(c+Vector2(-6,9),c+Vector2(6,9),RED,1.5)
	elif index == 1:
		draw_polyline(PackedVector2Array([c+Vector2(-10,-3),c+Vector2(-6,-3),c+Vector2(0,-8),c+Vector2(0,8),c+Vector2(-6,3),c+Vector2(-10,3),c+Vector2(-10,-3)]),RED,1.5,true)
		for r in [6.,10.]:
			draw_arc(c,r,-.81,.81,12,RED,1.5,true)
	else:
		draw_rect(Rect2(c-Vector2(11,7),Vector2(22,14)),RED,false,1.5)
		for k in 5:
			draw_rect(Rect2(c+Vector2(-9+k*4,-4),Vector2(2,2)),RED)
		_line(c+Vector2(-6,3),c+Vector2(6,3),RED,1.6)
	_text(c+Vector2(22,6),caption,19,LINEN)
	_line(Vector2(start,y-6.),Vector2(LEFT+WIDTH-(68. if index==1 else 0.),y-6.),Color(LINEN,.19))

func _slider(item: HSlider, y: float) -> void:
	var first := Vector2(LEFT+9.,y)
	var last := Vector2(LEFT+WIDTH-9.,y)
	var at := first.lerp(last,item.ratio)
	var focused := item.has_focus()
	if focused:
		_wash(Rect2(LEFT-12.,y-14.,WIDTH+24.,28.),.17)
	_line(first,last,Color(LINEN,.29),2.)
	_line(first,at,RED,2.)
	if item == $Mode:
		for i in 3:
			if i != int(item.value):
				_diamond(first.lerp(last, i * 0.5), 5., MUTED)
	for i in range(51 if item == $Volume else 0):
		var p := first.lerp(last,i/50.)
		var h := 4. if i%5==0 else 2.
		var color := RED if p.x <= at.x else MUTED
		_line(p-Vector2(0,h),p+Vector2(0,h),Color(color,.74),1.)
	draw_circle(at,10.,Color("161816"),true,-1.,true)
	_diamond(at,9.,LINEN if focused else RED)
	draw_circle(at,3.8 if focused else 3.,RED,true,-1.,true)

func _binding(index: int) -> void:
	var box: Rect2 = screen.controls[index+2].get_rect()
	var selected := active == index+2
	var waiting: bool = screen.listening == index
	var test := light if flash_index == index else 0.
	if selected or test > 0.:
		_wash(box,.63 if selected else test*.44)
	_line(Vector2(box.position.x,box.end.y),box.end,Color(LINEN,.13))
	var center := box.position + Vector2(0,box.size.y*.5)
	_text(center+Vector2(10,6),screen.LABELS[index],17,LINEN if selected else Color("dcd3bd"))
	var name_key := OS.get_keycode_string(screen.keys[index]).to_upper()
	if waiting:
		name_key = "···"
	var width := clampf(14.+name_key.length()*8.,35.,109.)
	var cap := Rect2(center+Vector2(box.size.x-width-6.,-12.),Vector2(width,24.))
	var border := RED if selected or test > 0. else Color(LINEN,.42)
	draw_rect(cap,Color(RED,.18 + .48*test) if selected or test > 0. else Color(LINEN,.035))
	draw_rect(cap,border,false,1.)
	_text(cap.position+Vector2(0,17),name_key,13,LINEN,true,HORIZONTAL_ALIGNMENT_CENTER,width)

func _buttons() -> void:
	for i in 3:
		var box: Rect2 = screen.controls[i+8].get_rect()
		var selected := active == i+8
		var p := box.position + Vector2(0,22)
		if selected:
			_wash(box,.84)
		elif i == 0 and active < 8:
			_wash(box,.32)
		if i == 2:
			draw_rect(Rect2(p+Vector2(7,-10),Vector2(36,20)),Color(LINEN,.54),false,1.)
			_text(p+Vector2(14,4),"ESC",12,LINEN,true)
		else:
			_diamond(p+Vector2(19,0),7.,LINEN if selected else MUTED)
			if selected:
				draw_circle(p+Vector2(19,0),2.8,LINEN)
		_text(p+Vector2(52. if i==2 else 35.,6.),["СОХРАНИТЬ","СБРОСИТЬ","НАЗАД"][i],17,LINEN if selected or i==0 else MUTED)

func _draw() -> void:
	_heading(0,145.,"ГРАФИКА",237.)
	_text(Vector2(LEFT,180),"Производительность",17,LINEN if $Mode.value==0 else MUTED)
	_text(Vector2(LEFT,180),"Баланс",17,LINEN if $Mode.value==1 else MUTED,false,HORIZONTAL_ALIGNMENT_CENTER,WIDTH)
	_text(Vector2(LEFT,180),"Качество",17,LINEN if $Mode.value==2 else MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT,WIDTH)
	_slider($Mode,202.)
	_heading(1,248.,"ЗВУК",199.)
	_text(Vector2(LEFT,248),"%d%%" % int($Volume.value),17,LINEN,true,HORIZONTAL_ALIGNMENT_RIGHT,WIDTH)
	_slider($Volume,283.)
	_heading(2,337.,"УПРАВЛЕНИЕ",272.)
	for i in 6:
		_binding(i)
	_buttons()
	var hint := "↑ ↓  Выбор     ← →  Изменить     Enter  Подтвердить"
	if active >= 8:
		hint = "← →  Выбор     Enter  Подтвердить     Esc  Назад"
	if active >= 2 and active < 8:
		hint = "Enter  Назначить клавишу     Esc  Назад"
	if status_time > 0. and status != "":
		hint = status
	_text(Vector2(LEFT,600),hint,12,Color("ff7258") if warning and status_time>0. else MUTED,true)
