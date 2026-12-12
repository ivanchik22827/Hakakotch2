extends Control

const Audio := preload("res://chapters/marina/standalone/electricity_audio.gd")
const SIZE := Vector2(1280,720)
const SYSTEMS := ["Рубка","Связь","Свет","Биолаборатория","Узел","Микробиология","Тепло","Вентиляция","Вода"]
const OFF := [[1,2,3,5,8],[2,4,5,7,8]]
const SOLUTIONS := [[1,3,5],[2,4,6,9]]
const ALL := 0x1ff
const LIMIT := 12
const PAPER := Color("dedac8")
const INK := Color("202729")
const DARK := Color("101517")
const WHITE := Color("fff3db")
const MUTED := Color("b8c5c6")
const GOLD := Color("ffb64b")
const RED := Color("f36c46")
const EXIT := Rect2(962,609,246,48)
const WIN_DURATION := 4.0
const COUNTER := Rect2(1110,325,94,64)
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
var needle := 0.0
var levers := PackedFloat32Array()
var styles := {}
var history: Array[int] = []
var grain: ImageTexture


func _ready() -> void:
	levers.resize(9)
	_make_grain()
	resized.connect(_fit)
	_fit()
	_start(0)


func _factor() -> float:
	return minf(size.x/SIZE.x, size.y/SIZE.y)


func _fit() -> void:
	var k := _factor()
	%OperationsValue.size = COUNTER.size
	%OperationsValue.scale = Vector2.ONE*k
	%OperationsValue.position = (size-SIZE*k)/2 + COUNTER.position*k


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
	%OperationsValue.text = str(remaining)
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
	%OperationsValue.text = "%02d" % remaining
	audio.play(Audio.SWITCH)
	if powered == ALL:
		phase = 0
		state = NEXT if stage == 0 else WON
		if state == WON:
			audio.play(Audio.VENT)
			get_tree().create_timer(WIN_DURATION).timeout.connect(_exit_game)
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
	needle = lerpf(needle,float(_count())/9,1.0-exp(-8*delta))
	%OperationsValue.modulate = Color("ff9578") if remaining<=3 else Color.WHITE
	queue_redraw()


func _card(i: int) -> Rect2:
	return Rect2(47+290*(i%3),112+186*(i/3),244,146)


func _hit(p: Vector2) -> int:
	for i in 9:
		if _card(i).has_point(p) and state == PLAY:
			return i
	if EXIT.has_point(p):
		return 9
	return -1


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
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		var p: Vector2 = (event.position-size/2)/_factor()+SIZE/2
		hover = _hit(p)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover>=0 else CURSOR_ARROW
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			match hover:
				9: _exit_game()
				_: _press(hover)


func _box(rect: Rect2, color: Color, r: int, edge := Color.TRANSPARENT) -> void:
	var key := [color,r,edge]
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(r)
		if edge.a>0:
			style.border_color = edge
			style.set_border_width_all(2)
		styles[key] = style
	draw_style_box(styles[key],rect)


func _text(p: Vector2, value: String, color := WHITE, px := 19, center := false) -> void:
	var font := get_theme_default_font()
	if center:
		p.x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func _screw(p: Vector2, dark := false) -> void:
	draw_circle(p+Vector2.DOWN,6,Color("586063") if dark else WHITE,true,-1,true)
	draw_circle(p,6,DARK if dark else Color("939586"),true,-1,true)
	draw_line(p-Vector2(3,2),p+Vector2(3,2),Color("586063") if dark else INK,1.6,true)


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


func _shape(center: Vector2, points: Array, ink: Color) -> void:
	var polygon := PackedVector2Array()
	for p in points: polygon.append(center+p)
	draw_colored_polygon(polygon,ink)

func _icon(i: int, c: Vector2, ink: Color) -> void:
	match i:
		0:
			draw_circle(c,16,ink,false,2.6,true)
			for j in 4:
				var v := Vector2.UP.rotated(j*PI/2)
				draw_line(c+v*8,c+v*21,ink,2.5,true)
			draw_circle(c,4,ink,true,-1,true)
		1:
			draw_circle(c,4,ink,true,-1,true)
			for r in [11,18]:
				for a in [0,PI]:
					draw_arc(c,r,a-0.8,a+0.8,20,ink,2.8,true)
			draw_line(c,c+Vector2(0,18),ink,3,true)
		2:
			draw_circle(c,10,ink,false,2.5,true)
			for j in 8:
				var dir := Vector2.UP.rotated(j*PI/4)
				draw_line(c+dir*14,c+dir*20,ink,2.6,true)
		3:
			draw_polyline(PackedVector2Array([c+Vector2(-6,-18),c+Vector2(-6,-5),
					c+Vector2(-17,15),c+Vector2(17,15),c+Vector2(6,-5),c+Vector2(6,-18)]),ink,2.5,true)
			draw_line(c+Vector2(-10,-18),c+Vector2(10,-18),ink,3,true)
			draw_line(c+Vector2(-11,5),c+Vector2(11,5),ink,2.5,true)
		4:
			for j in 6:
				var end := c+Vector2.UP.rotated(j*PI/3)*17
				draw_line(c,end,ink,2.4,true)
				draw_circle(end,4,ink,true,-1,true)
			draw_circle(c,6,ink,true,-1,true)
		5:
			for j in 3:
				var p := c+Vector2.RIGHT.rotated(j*TAU/3)*11
				draw_circle(p,7,ink,false,2.4,true)
				draw_circle(p,2,ink,true,-1,true)
		6:
			for x in [-11,0,11]:
				var pts := PackedVector2Array()
				for j in 25:
					pts.append(c+Vector2(x+sin(j*TAU/24)*3,j*1.35-16))
				draw_polyline(pts,ink,3,true)
		7:
			for j in 4:
				var v := Vector2.UP.rotated(j*PI/2+elapsed*2.7 if state==WON else j*PI/2)
				var u := v.orthogonal()
				_shape(c,[v*2,v*16+u*5,v*19-u*3,v*13-u*9],ink)
			draw_circle(c,4,ink,true,-1,true)
		8:
			draw_arc(c+Vector2.DOWN*5,13,-0.52,PI+0.52,28,ink,2.8,true)
			draw_polyline(PackedVector2Array([c+Vector2(-11,-1),c+Vector2(0,-19),c+Vector2(11,-1)]),ink,2.8,true)


const RISE := Color("9fead7")
const FALL := Color("ff9c83")


func _make_grain() -> void:
	var noise := RandomNumberGenerator.new()
	noise.seed = 919
	var data := PackedByteArray()
	data.resize(256*256)
	for i in data.size():
		data[i] = noise.randi_range(0,255)
	grain = ImageTexture.create_from_image(Image.create_from_data(256,256,false,Image.FORMAT_L8,data))


func _shade(rect: Rect2, top: Color, bottom: Color) -> void:
	var p := rect.position
	var q := rect.end
	draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
			PackedColorArray([top,top,bottom,bottom]))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("101719"))
	if not is_node_ready():
		return
	var k := _factor()
	draw_set_transform((size-SIZE*k)/2,0,Vector2.ONE*k)
	_shade(Rect2(Vector2.ZERO,SIZE),Color("42565b"),Color("202e33"))
	_box(Rect2(18,16,885,683),Color("19272c"),9,Color("667478"))
	_shade(Rect2(22,20,877,675),Color("394d53"),Color("26363c"))
	for x in [34,886]:
		for y in [33,684]:
			_screw(Vector2(x,y),true)
	_text(Vector2(55,69),"КОНТУРЫ ПИТАНИЯ",WHITE,28)
	_text(Vector2(692,66),"ЭТАП   %02d / 02" % (stage+1),WHITE,20)
	_rule(49,87,820)
	var mask := affected(hover) if state==PLAY else 0
	var hints := _hints()
	for i in 9:
		if i%3 < 2: _wire(i,i+1)
		if i < 6: _wire(i,i+3)
	for i in 9:
		_module(i,(mask & (1<<i))!=0,(hints & (1<<i))!=0)
	_instruments()
	_rule(49,649,820)
	_explain(mask)
	for y in 3:
		for x in 5:
			draw_texture(grain,Vector2(x*256,y*256),Color(1,1,1,0.043))


func _rule(x: float, y: float, length: float) -> void:
	draw_line(Vector2(x,y),Vector2(x+length,y),Color("101a20"),2)
	draw_line(Vector2(x,y+2),Vector2(x+length,y+2),Color("53666b"),1)


func _explain(mask: int) -> void:
	var note := "Рычаг меняет свой контур и соседей по стороне."
	if state==TRIPPED: note = "Перегрузка. Защита возвращает щит в исходное состояние."
	elif state==NEXT: note = "Проверка пройдена. Подключение основных систем…"
	elif state==WON: note = "Вентиляция запущена."
	elif mask:
		var up := PackedStringArray()
		var down := PackedStringArray()
		for i in 9:
			if mask & (1<<i):
				if _on(i): down.append(str(i+1))
				else: up.append(str(i+1))
		_text(Vector2(58,681),"Рычаг %d" % (hover+1),WHITE,19)
		_text(Vector2(211,681),"Включит    " + (", ".join(up) if up else "—"),RISE)
		_text(Vector2(552,681),"Погасит    " + (", ".join(down) if down else "—"),FALL)
		return
	_text(Vector2(460,681),note,RED if state==TRIPPED else WHITE,19,true)


func _wire(a: int,b: int) -> void:
	var horizontal := b==a+1
	var dir := Vector2.RIGHT if horizontal else Vector2.DOWN
	var dist := 116 if horizontal else 68
	var start := _card(a).get_center()+dir*dist
	var end := _card(b).get_center()-dir*dist
	var hot := state==PLAY and hover in [a,b]
	for j in 2:
		var shift := dir.orthogonal()*(j*13-6.5)
		var p := start+shift
		var q := end+shift
		var ink := Color("bd7441") if j==0 else Color("779c9e")
		if hot: ink = GOLD
		draw_line(p+Vector2.DOWN*3,q+Vector2.DOWN*3,Color("1a2529"),11,true)
		draw_line(p,q,ink.darkened(0.55),10,true)
		draw_line(p,q,ink,7,true)
		draw_line(p-Vector2(2,2),q-Vector2(2,2),ink.lightened(0.42),1.6,true)
		for f in [0.19,0.81]:
			var collar := p.lerp(q,f)
			draw_line(collar-dir*3,collar+dir*3,INK,12,true)
		if hot:
			var t := fmod(elapsed*1.35,1)
			draw_circle(p.lerp(q,t if hover==a else 1-t),3.7,WHITE,true,-1,true)


func _module(i: int, preview: bool, spark: bool) -> void:
	var rect := _card(i)
	var p := rect.position
	var wave := phase-0.18*(absi(i%3-1)+absi(i/3-1))
	var pulse := state in [NEXT,WON] and wave>=0 and wave<0.44
	var lit := _on(i)
	var accent := FALL if lit else RISE
	_box(Rect2(p+Vector2(0,4),rect.size),Color("142025"),7)
	_box(rect,Color("172326"),6,accent if preview else Color("0d171a"))
	_shade(rect.grow(-4),Color("475a5f"),Color("314146"))
	draw_line(p+Vector2(5,5),p+Vector2(239,5),Color("748285"),2)
	# Матовая пластина с подсветкой изнутри.
	var glass := Rect2(p+Vector2(14,14),Vector2(216,42))
	if lit:
		for j in 6:
			_box(glass.grow(6+j*2),Color(1,0.57,0.12,0.045 if pulse else 0.021),6)
	_box(glass.grow(4),Color("10191b"),4)
	var light := Color("ffbd51") if lit else Color("283336")
	if pulse: light = Color("fff3be")
	_shade(glass,light.darkened(0.2),light.lightened(0.20))
	draw_line(glass.position+Vector2.DOWN*2,glass.position+Vector2(216,2),Color(1,1,1,0.2),2)
	var print_color := Color("382811") if lit else Color("c2cdca")
	_text(p+Vector2(34,42),str(i+1),print_color,21,true)
	draw_line(p+Vector2(54,21),p+Vector2(54,49),Color(print_color,0.45),1.5)
	_text(p+Vector2(141,42),SYSTEMS[i],print_color,18,true)
	_icon(i,p+Vector2(43,101),PAPER if lit else MUTED)
	var center := p+Vector2(122,102)
	_lever(center,levers[i],hover==i and state==PLAY)
	var indicator := p+Vector2(200,101)
	if preview:
		draw_circle(indicator,17,accent,true,-1,true)
		draw_line(indicator-Vector2(9,0),indicator+Vector2(9,0),DARK,3.5,true)
		if not lit: draw_line(indicator-Vector2(0,9),indicator+Vector2(0,9),DARK,3.5,true)
	elif lit:
		_shape(indicator,[Vector2(3,-15),Vector2(-10,2),Vector2(0,2),Vector2(-3,15),Vector2(11,-4),Vector2(2,-4)],GOLD)
	else:
		draw_line(indicator+Vector2(-10,4),indicator+Vector2(7,-7),MUTED,3,true)
		for x in [-10,10]:
			draw_circle(indicator+Vector2(x,5),3.5,MUTED,true,-1,true)
	if spark:
		var point := p+Vector2(164,90)
		for j in 8:
			var dir := Vector2.UP.rotated(j*PI/4)
			draw_line(point+dir*3,point+dir*(9+3*sin(elapsed*6)),GOLD,2,true)
		draw_circle(point,4,WHITE,true,-1,true)


func _lever(c: Vector2, amount: float, hot: bool) -> void:
	draw_circle(c+Vector2.DOWN*3,29,Color("192326"),true,-1,true)
	draw_circle(c,28,GOLD if hot else Color("697779"),true,-1,true)
	draw_circle(c,26,Color("1b2425"),true,-1,true)
	var hex := []
	for j in 6:
		hex.append(Vector2.UP.rotated(j*PI/3)*22)
	_shape(c+Vector2.DOWN*2,hex,Color("536060"))
	_shape(c,hex,Color("a9afaa"))
	draw_circle(c,15,Color("484f4e"),true,-1,true)
	draw_circle(c,13,Color("101819"),true,-1,true)
	var top := c+Vector2(0,23-amount*46)
	draw_line(c+Vector2(5,5),top+Vector2(5,5),Color(0,0,0,0.35),17,true)
	for j in 5:
		var shift := Vector2(-6+j*3,0)
		var chrome: Color = [Color("616864"),Color("bdc3b9"),Color("fbf8de"),Color("9fa59d"),Color("5d6665")][j]
		draw_line(c+shift,top+shift,chrome,3.2,true)
	draw_circle(top+Vector2(2,3),13,Color("121819"),true,-1,true)
	draw_circle(top,13,Color("596362"),true,-1,true)
	draw_circle(top+Vector2(-1,-1),11,PAPER if not hot else WHITE,true,-1,true)
	draw_circle(top+Vector2(-3,-4),5,WHITE,true,-1,true)

func _instruments() -> void:
	_box(Rect2(919,16,334,683),Color("19272c"),9,Color("667478"))
	_shade(Rect2(923,20,326,675),Color("33454a"),Color("222f33"))
	for x in [936,1236]:
		for y in [33,684]:
			_screw(Vector2(x,y),true)
	_text(Vector2(1086,64),"СЕТЬ СТАНЦИИ",WHITE,22,true)
	_rule(946,87,278)
	_box(Rect2(945,107,281,197),DARK,10,Color("647277"))
	_box(Rect2(955,117,261,175),PAPER,5)
	_shade(Rect2(958,120,255,169),Color("d4cdb5"),Color("faf4da"))
	var center := Vector2(1086,252)
	draw_arc(center,108,PI+0.43,TAU-0.43,64,Color("68685c"),1.5,true)
	draw_arc(center,114,TAU-0.63,TAU-0.43,10,Color("39806d"),6,true)
	for j in 37:
		var dir := Vector2.RIGHT.rotated(PI+0.43+(PI-0.86)*j/36)
		draw_line(center+dir*(95 if j%4==0 else 103),center+dir*110,INK,2.4 if j%4==0 else 1,true)
		if j%4==0: _text(center+dir*81+Vector2(0,6),str(j/4),INK,18,true)
	var arm := Vector2.RIGHT.rotated(PI+0.43+(PI-0.86)*needle)
	draw_line(center+Vector2(3,3),center+arm*106+Vector2(3,3),Color(0,0,0,0.12),3,true)
	draw_line(center-arm*8,center+arm*106,Color("bc4022"),3.5,true)
	draw_circle(center,9,INK,true,-1,true)
	draw_circle(center,4,Color("899287"),true,-1,true)
	_text(Vector2(1086,282),"Включено   %d / 9" % _count(),INK,18,true)
	_text(Vector2(954,352),"Осталось",WHITE,20)
	_text(Vector2(954,378),"операций",WHITE,20)
	_box(COUNTER.grow(3),Color("647274"),6)
	_box(COUNTER,Color("0c1517"),5)
	_rule(946,410,278)
	_text(Vector2(1086,446),"Нажатые рычаги",PAPER,19,true)
	for j in LIMIT:
		var p := Vector2(979+43*(j%6),478+35*(j/6))
		if j<history.size():
			_text(p+Vector2(0,6),str(history[j]),GOLD,21,true)
		else:
			draw_line(p-Vector2(9,0),p+Vector2(9,0),Color("607479"),2)
	if state==WON:
		_text(Vector2(1086,571),"Питание в норме",RISE,22,true)
	else:
		_text(Vector2(1086,558),"Включите все 9 контуров",WHITE,18,true)
		_text(Vector2(1086,583),"Мышь  /  Клавиши 1–9",MUTED,18,true)
	_button(EXIT,"Выйти     Esc",hover==9)


func _button(rect: Rect2, value: String, hot: bool) -> void:
	_box(rect.grow(2),DARK,5)
	_box(rect,Color("777f79"),4)
	var face := rect.grow_individual(0,0,0,-5)
	_box(face,GOLD if hot else PAPER,4)
	draw_line(face.position+Vector2(4,2),Vector2(face.end.x-4,face.position.y+2),WHITE,1)
	_text(face.get_center()+Vector2(0,7),value,INK,20,true)
