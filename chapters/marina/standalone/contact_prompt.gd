extends Control

const Story := preload("res://chapters/marina/standalone/contact_bridge.gd")
const LINEN := Color("eee5ce")
const GOLD := Color("e3c180")
const CORN := Color("a6cfff")
const RED := Color("ee937a")
const BLACK := Color("061014")
const MONO := preload("res://chapters/intro/fonts/JetBrainsMono-Regular.ttf")
var session
@onready var font: Font = $Speech.get_theme_font("font")


func _label(pos: Vector2, value: String, ink := LINEN, px := 19, center := false, mono := false) -> void:
	var f := MONO if mono else font
	if center:
		pos.x -= f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2
	draw_string(f,pos+Vector2(1,2),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(0,0,0,0.8))
	draw_string(f,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)


func exit_rect() -> Rect2:
	return Rect2(size.x-144*session.scale_ui,9*session.scale_ui,126*session.scale_ui,48*session.scale_ui)


func _draw() -> void:
	var s = session
	if not s or s.state==s.CLOSED: return
	var k: float = s.scale_ui
	var top := size.y*2/3
	# Рамка и телеметрия над видеосигналом. Текст и цели не рвутся вместе с ним.
	draw_rect(Rect2(0,0,size.x,64*k),Color(0.01,0.03,0.05,0.62))
	draw_line(Vector2(0,top),Vector2(size.x,top),Color(GOLD,0.62),2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
	var width := size.x/k
	draw_circle(Vector2(42,32),5.5,GOLD if s.state!=s.SIGNED_OFF else Color("607177"),true,-1,true)
	_label(Vector2(64,40),"СЕАНС С ЗЕМЛЁЙ",LINEN,23)
	var signal_level := roundi((1.0-s.interference)*5)
	for j in 5:
		var h := 6+4*j
		draw_rect(Rect2(width-232+10*j,43-h,6,h),CORN if j<signal_level else Color("475564"))
	draw_line(Vector2(width-155,18),Vector2(width-155,46),Color(GOLD,0.55),1.5)
	var over := exit_rect().has_point(get_local_mouse_position())
	_label(Vector2(width-82,39),"ВЫХОД",GOLD if over else LINEN,19,true)
	for j in 2:
		var x := 34.0 if j==0 else width-34.0
		var sign_x := 1 if j==0 else -1
		for row in 2:
			var p := Vector2(x,83 if row==0 else top/k-23)
			draw_line(p,p+Vector2(sign_x*28,0),Color(LINEN,0.62),1.7)
			draw_line(p,p+Vector2(0,20 if row==0 else -20),Color(LINEN,0.62),1.7)
	draw_set_transform(s.field_origin,0,Vector2.ONE*k)
	if s.state==s.INPUT:
		match s.item.kind:
			Story.TIMING: _timing()
			Story.TRACE: _trace()
			Story.HOLD: _hold()
	elif s.state==s.RESTORED:
		var p: Vector2 = s.target()
		_ring(p,50,GOLD,3)
		_ring(p,58+4*sin(s.elapsed*3),LINEN,1.5)
		_mouse(p,0)
	draw_set_transform(s.dialog_origin,0,Vector2.ONE*k)
	_dialog()


func _dialog() -> void:
	var s = session
	var final_line: bool = s.restored
	_label(Vector2(48,34),"МАРИНА",GOLD,21)
	draw_line(Vector2(164,16),Vector2(164,36),Color(GOLD,0.45),1.5)
	var title := "РЕЗУЛЬТАТЫ" if s.index<3 else "ОБРАЩЕНИЕ К ПОТОМКАМ"
	if final_line: title = "ЗЕМЛЯ НА СВЯЗИ" if s.state!=s.SIGNED_OFF else "СЕАНС ЗАВЕРШЁН"
	_label(Vector2(188,33),title,Color("abb9bf"),17)
	if s.state in [s.INPUT,s.RESTORED]:
		var remaining: float = s.remaining()
		var ratio: float = remaining/s.limit()
		var ink := RED if ratio<0.25 else GOLD
		draw_rect(Rect2(881,23,245,6),Color("354249"))
		draw_rect(Rect2(881,23,245*ratio,6),ink)
		_label(Vector2(1187,34),"%.1f с" % (ceilf(remaining*10)/10),ink,22,true,true)
	else:
		for j in 54:
			var h := 1.0
			if s.state in [s.OPENING,s.SPEAKING] or (s.state==s.SIGNED_OFF and s.elapsed<0.7):
				h += absf(sin(s.seconds*4+j*0.34)*cos(j*0.56-s.seconds*2))*11
			draw_line(Vector2(966+j*5,26-h),Vector2(966+j*5,26+h),Color(GOLD,0.75),2)
	if s.state==s.INPUT and s.item.kind==Story.CHOICE:
		for j in 2:
			_choice(j,s.item.actions[0 if s.answer==j else 1],s.item.end if s.answer==j else s.item.wrong)
		return
	var note := ""
	if s.state==s.RETRY:
		note = s.message
	elif s.state==s.RESTORED:
		note = "ЛКМ    /    Нажмите на значок, чтобы закончить передачу."
	elif s.state==s.INPUT:
		match s.item.kind:
			Story.TIMING:
				note = "%s    /    Нажмите в круге при совпадении колец.     %d из %d" % [
					s.button_name(),s.beat+1,Story.BEATS[s.index-3].size()]
			Story.TRACE:
				note = s.button_name()+"    /    Зажмите на точке 1 и ведите по линии через все точки по порядку."
			Story.HOLD:
				note = "ЛКМ    /    Удерживайте кнопку и следуйте за кругом 5,4 секунды."
	elif s.state==s.OPENING and s.item.kind==Story.CHOICE:
		note = "Выберите продолжение фразы левой или правой кнопкой мыши."
	if note!="":
		draw_line(Vector2(48,155),Vector2(1232,155),Color(GOLD,0.23),1)
		var action: bool = s.state in [s.INPUT,s.RESTORED]
		if action:
			_mouse(Vector2(68,196),s.required_button()-1)
		_label(Vector2(110 if action else 48,205),note,RED if s.state==s.RETRY else CORN,22)


func _mouse(p: Vector2, side: int) -> void:
	draw_circle(p-Vector2(0,7),16,BLACK,true,-1,true)
	draw_circle(p+Vector2(0,7),16,BLACK,true,-1,true)
	draw_rect(Rect2(p-Vector2(16,7),Vector2(32,14)),BLACK)
	draw_arc(p-Vector2(0,7),16,PI,TAU,24,LINEN,2,true)
	draw_arc(p+Vector2(0,7),16,0,PI,24,LINEN,2,true)
	for sign_x in [-1,1]:
		var a := p+Vector2(16*sign_x,0)
		draw_line(a-Vector2(0,7),a+Vector2(0,7),LINEN,2)
	draw_line(p-Vector2(16,1),p+Vector2(16,-1),LINEN,2)
	draw_line(p-Vector2(0,23),p-Vector2(0,1),LINEN,1.5)
	var start := PI if side==0 else PI*1.5
	var pts := PackedVector2Array([p-Vector2(0,7)])
	for i in 13:
		pts.append(p-Vector2(0,7)+Vector2.RIGHT.rotated(start+PI*0.5*i/12)*13)
	draw_colored_polygon(pts,GOLD)
	draw_rect(Rect2(p+Vector2(-13 if side==0 else 0,-8),Vector2(13,5)),GOLD)


func _choice(i: int, action: String, value: String) -> void:
	var p := Vector2(48+604*i,126)
	draw_rect(Rect2(p,Vector2(580,104)),Color("112229"))
	draw_line(p,p+Vector2(580,0),Color(GOLD,0.6),2)
	_mouse(p+Vector2(44,37),i)
	_label(p+Vector2(44,87),"ЛКМ" if i==0 else "ПКМ",GOLD,19,true,true)
	draw_line(p+Vector2(85,15),p+Vector2(85,89),Color(GOLD,0.3),1)
	_label(p+Vector2(105,31),action,GOLD,21)
	draw_multiline_string(font,p+Vector2(105,62),value,HORIZONTAL_ALIGNMENT_LEFT,460,22,-1,LINEN)


func _ring(p: Vector2,r: float,ink: Color,w: float) -> void:
	draw_circle(p,r,Color(0.015,0.026,0.038,0.8),false,w+4,true)
	draw_circle(p,r,ink,false,w,true)


func _timing() -> void:
	var s = session
	var p: Vector2 = s.target()
	var gap: float = absf(s.timing()-s.elapsed)
	var ready: bool = gap<=s.tolerance()
	var radius: float = s.radius()
	draw_circle(p,radius,Color(BLACK,0.85),true,-1,true)
	_ring(p,radius,GOLD if ready else LINEN,3)
	_ring(p,radius+gap*61,GOLD if ready else CORN,3)
	_label(p+Vector2(0,7),s.button_name(),GOLD if ready else LINEN,22,true,true)


func _trace() -> void:
	var s = session
	var nodes: Array = s.route()
	for j in range(1,nodes.size()):
		var end: Vector2 = nodes[j]
		draw_line(nodes[j-1],end,Color(BLACK,0.86),9,true)
		draw_line(nodes[j-1],end,GOLD if j<s.next_node else Color(LINEN,0.6),3,true)
	if s.dragging:
		draw_line(nodes[s.next_node-1],s.pointer,GOLD,4,true)
	for j in nodes.size():
		var p: Vector2 = nodes[j]
		var ink := GOLD if j<=s.next_node else LINEN
		draw_circle(p,30,BLACK,true,-1,true)
		_ring(p,30,ink,2.4)
		if j==s.next_node:
			_ring(p,39+3*sin(s.seconds*4),GOLD,2)
		if j<s.next_node:
			draw_circle(p,9,GOLD,true,-1,true)
		else:
			_label(p+Vector2(0,9),str(j+1),ink,26,true,true)


func _hold() -> void:
	var s = session
	var p: Vector2 = s.target()
	var r: float = s.radius()
	var ratio: float = s.held/s.HOLD_TIME
	draw_circle(p,r,Color(BLACK,0.88),true,-1,true)
	_ring(p,r,RED if s.outside>0 else LINEN,2)
	_ring(p,r+14,Color("4b5c62"),5)
	if ratio>0:
		draw_arc(p,r+14,-PI/2,-PI/2+TAU*ratio,100,GOLD,7,true)
		_label(p+Vector2(0,7),"%d%%" % floori(100*ratio),GOLD,20,true,true)
	else:
		_mouse(p,0)
