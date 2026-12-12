extends Control
## A single instrument readout. The two selectors and all hits use the same
## geometry as the moving samples, even while the screen changes aspect.

const Console := preload("../separator.gd")
const Round := preload("../separator_round.gd")
const Samples := preload("samples.gd")
const GOLD := Color("ffe477")
const SEA := Color("93d9ba")
const LIGHT := Color("fcf6d2")
const DIM := Color("998e68")
const INK := Color("1b1b22")
const ALERT := Color("ff785a")
const NAMES := ["КОККИ", "ПАЛОЧКИ", "СПИРАЛИ"]
const CAPTIONS := ["ПУСК","ПАУЗА","ПРОДОЛЖИТЬ","ЕЩЁ РАЗ","ГОТОВО"]

@onready var model: Console = $"../../.."
@onready var field: ShaderMaterial = %Optics.material
@onready var face: FontVariation = model.theme.default_font.duplicate()
@onready var bold: FontVariation = model.theme.get_font("font","TitleLabel").duplicate()

var game: Round
var pad: Vector2
var y_extra: float
var t: float


func _ready() -> void:
	face.variation_embolden = .75
	bold.variation_embolden = 1.05
	bold.spacing_glyph = 1
	field.set_shader_parameter("inlet",Console.CENTERS[0])
	field.set_shader_parameter("outlet",Console.CENTERS[1])


func _draw() -> void:
	game = model.game
	if not game:
		return
	pad = model.margin
	y_extra = model.footer_offset()
	t = model.clock
	field.set_shader_parameter("seconds",t)
	var alarm := maxf(model.error_flash,1.-smoothstep(0.,10.,game.left))
	field.set_shader_parameter("alarm",0. if model.mode==Console.FINISHED else alarm)
	_header()
	for i in 2:
		_dial(i)
	for section in model.fixed_paths.size():
		_branch(section)
	for i in 2:
		_selector(i)
	for i in 3:
		_receiver(i)
	for i in game.kinds.size():
		if game.state == Round.CLEAR or game.age(i)<0.:
			break
		if not game.done.has(i):
			var pos := model._position(i)
			draw_circle(pos,22,Color("141c20"),true,-1,true)
			Samples.draw(self,game.kinds[i],pos,17.4,t)
	for fx in model.bursts:
		_burst(fx)
	_controls()
	_footer()


func _text(at: Vector2, value: String, ink: Color, px: int, strong := true, centered := true) -> void:
	var font: Font = bold if strong else face
	if centered:
		at.x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)


func _chevron(at: Vector2, ink: Color, r: float) -> void:
	draw_polyline(PackedVector2Array([at+Vector2(-.5,-1)*r,at+Vector2(.5,0)*r,
			at+Vector2(-.5,1)*r]),ink,2.4,true)


func _header() -> void:
	var x := 36.-pad.x
	var y := 25.-y_extra
	var band := Rect2(x,y,433,46)
	draw_rect(band,GOLD)
	draw_rect(Rect2(x+250,y+3,180,40),INK)
	for i in 3:
		var p := Vector2(x+15+i*10,y+34)
		draw_line(p,p+Vector2(9,-23),INK,5.5,true)
	_text(Vector2(x+65,y+32),"СЕПАРАТОР",INK,25,true,false)
	_text(Vector2(x+340,y+31),"ВОЛНА  %d / %d" % [game.wave+1,Round.WAVES],
			LIGHT if model.wave_flash>0. else GOLD,21)
	var sec := ceili(game.left)
	var warning := model.mode!=Console.FINISHED and (sec<=10 or model.error_flash>.48)
	var time_text := "%02d:%02d" % [sec/60,sec%60]
	if game.left <= 10. and game.left > 0.:
		var tenths := ceili(game.left*10.)
		time_text = "%02d,%d с" % [tenths/10,tenths%10]
	_text(Vector2(914+pad.x,y+37),time_text,ALERT if warning else GOLD,42)
	if model.error_flash>0.:
		_text(Vector2(786+pad.x,y+33),"−%d с" % model.lost_seconds,ALERT,25)
	else:
		_text(Vector2(786+pad.x,y+30),"ВРЕМЯ",GOLD,17)
	var attempts := Console.ATTEMPTS - model.failures
	_text(Vector2(545,y+30),"ПОПЫТКИ",GOLD,17)
	for i in Console.ATTEMPTS:
		var p := Vector2(617+i*24,y+12)
		draw_colored_polygon(PackedVector2Array([p,p+Vector2(14,0),p+Vector2(7,22),
				p+Vector2(-7,22)]),GOLD if i<attempts else Color(GOLD,.17))
	var exit_key := model.exit_rect()
	var bright := model.hovered==5
	draw_rect(Rect2(exit_key.position+Vector2(0,8),Vector2(53,30)),LIGHT if bright else GOLD)
	_text(exit_key.position+Vector2(26,30),"ESC",INK,18)
	_text(exit_key.position+Vector2(94,30),"Выйти",LIGHT if bright else GOLD,19,false)
	# Count down in seconds; extinguished divisions are lost time.
	var step := (1128.+pad.x*2.)/Round.LIMIT
	for i in int(Round.LIMIT):
		var p := Vector2(x+step*i+3,y+63)
		var ink := ALERT if warning else GOLD
		if i >= sec:
			ink = Color(ALERT,.57) if i<sec+model.lost_seconds and model.error_flash>0. else Color(GOLD,.16)
		var w := Vector2(step*.48,0)
		var tilt := Vector2(3,-11)
		draw_colored_polygon(PackedVector2Array([p,p+w,p+w+tilt,p+tilt]),ink)


func _dial(station: int) -> void:
	var c: Vector2 = Console.CENTERS[station]
	var dir := -1. if station==0 else 1.
	draw_circle(c,99.,Color(SEA,.55),false,1.4,true)
	draw_circle(c,91.,Color(SEA,.28),false,1.,true)
	for i in 64:
		var arm := Vector2.RIGHT.rotated(TAU*i/64.)
		var major := i%8==0
		draw_line(c+arm*92.,c+arm*(106. if major else 97.),
				GOLD if major else Color(SEA,.65),2.3 if major else 1.3,true)
	for j in [-1,1]:
		var a := PI if station==0 else 0.
		var arm := Vector2(dir*cos(j*PI/4.),sin(j*PI/4.))
		draw_line(c+arm*24.,c+arm*85.,Color(SEA,.26),1.2,true)
		var k: int = station*2+int(j==1)
		var hot: bool = model.hovered==k or model.flashes[k]>0.
		var theta: float = a+j*PI*.373
		draw_arc(c,108.,theta-.21,theta+.21,16,LIGHT if hot else Color(GOLD,.72),2.6,true)
		var endpoint := Vector2.RIGHT.rotated(theta+.21*j)
		var tip := c+endpoint*108.
		draw_colored_polygon(PackedVector2Array([tip+endpoint*5,tip-endpoint*5,
				tip-endpoint.orthogonal()*j*10]),LIGHT if hot else GOLD)
	# Show a queued turn while a previous sample is inside the elbow.
	if not is_equal_approx(absf(model.targets[station]),absf(model.angles[station])) or (
			game.gates[station]!=Round.BLOCK and not is_equal_approx(model.targets[station],model.angles[station])):
		var goal: float = model.targets[station]
		var point := c+Vector2(dir*cos(goal),sin(goal))*115.
		draw_circle(point,5.,GOLD,true,-1,true)


func _tube(path: PackedVector2Array, live: bool, moving := false, blocked := false) -> void:
	var line := GOLD if moving else SEA
	if blocked:
		line = ALERT
	var fill := Color("21423c") if live else Color("222c2c")
	if moving:
		fill = Color("4c4027") if not blocked else Color("612f2a")
	var edge := line if live or moving else Color("618f7c")
	draw_polyline(path,Color(edge,.10),58.,true)
	draw_polyline(path,edge,52.,true)
	draw_polyline(path,fill,47.,true)
	draw_polyline(path,Color("151b20") if not live else Color("162926"),36.,true)
	if not live:
		return
	# Light trails run inside the lumen, always from inlet to receiver.
	for j in 3:
		var pos := fposmod(game.elapsed*.58+j*.3333,1.)
		var p := model._on_path(path,pos)
		var v := p.direction_to(model._on_path(path,pos+.025))
		var opacity := smoothstep(.02,.13,pos)*(1.-smoothstep(.88,.99,pos))
		draw_line(p-v*9,p+v*5,Color(line,.28*opacity),1.8,true)
		draw_circle(p+v*5,1.9,Color(line,.72*opacity),true,-1,true)


func _end_mark(at: Vector2, axis: Vector2, ink: Color, open: bool) -> void:
	var n := axis.orthogonal()
	if open:
		for j in [-1,1]:
			draw_line(at+n*j*18,at+n*j*29,ink,3.8,true)
	else:
		draw_line(at-n*26,at+n*26,ink,3.5,true)
		draw_line(at+axis*6-n*19,at+axis*6+n*19,Color(ink,.55),1.7,true)


func _branch(i: int) -> void:
	var path := model.fixed_paths[i]
	var trunk := i == Console.TRUNK
	var live := trunk or model._attached(i/3)==i
	# The stored inlet paths run upstream for hit testing.
	if i<3:
		path = path.duplicate()
		path.reverse()
	_tube(path,live)
	if trunk:
		return
	var arm := model.fixed_paths[i]
	var axis := arm[0].direction_to(arm[1])
	_end_mark(arm[0],axis,SEA if live else Color("749889"),live)
	if i<3:
		var start := arm[-1]
		for k in 3:
			_chevron(start+Vector2(3+k*10,0),GOLD if live else SEA,6)
		for j in [-1,1]:
			draw_line(start+Vector2(-9,j*25),start+Vector2(-9,j*12),SEA,2.5,true)


func _selector(i: int) -> void:
	var c: Vector2 = Console.CENTERS[i]
	var angle: float = model.angles[i]
	var dir := -1. if i==0 else 1.
	var closed := is_equal_approx(absf(angle),PI/2.)
	var fold := smoothstep(PI/4.,PI/2.,absf(angle))
	var path := model._connector(i,clampf(angle,-PI/4.,PI/4.))
	if fold>0.:
		var end := Vector2.DOWN*signf(angle)*69.
		for j in path.size():
			var vertical := c+end.lerp(-end,j/float(path.size()-1))
			path[j] = path[j].lerp(vertical,fold)
	if i==1:
		path.reverse()
	_tube(path,not closed,true,closed)
	for j in [0,-1]:
		var axis := path[j].direction_to(path[1 if j==0 else -2])
		_end_mark(path[j],axis,ALERT if closed else GOLD,not closed)
	if closed:
		for j in range(-2,3):
			var p := c+Vector2(0,j*15)
			draw_line(p+Vector2(-15,6),p+Vector2(15,-6),ALERT,5,true)
	elif fold<.1:
		_chevron(c+Vector2(-dir*22.,0),GOLD,7.)


func _receiver(i: int) -> void:
	var center := Vector2(992.+pad.x,model._y(i))
	var ink: Color = Samples.COLORS[i]
	var filled: int = game.counts[i]
	draw_circle(center,47.,Color(ink,.085),true,-1,true)
	draw_circle(center,47.,Color(ink,.69),false,1.4,true)
	for j in 36:
		var d := Vector2.UP.rotated(TAU*j/36.)
		draw_line(center+d*44.,center+d*(38. if j%3==0 else 41.),Color(ink,.8),1.5,true)
	Samples.draw(self,i,center,26,t*.38)
	var x := center.x+63
	_text(Vector2(x,center.y-18),NAMES[i],ink,18,true,false)
	_text(Vector2(x,center.y+15),"%02d / %02d" % [filled,game.targets[i]],LIGHT,25,true,false)
	for j in game.targets[i]:
		draw_rect(Rect2(x+j*13.4,center.y+27,10,9),ink if j<filled else Color(ink,.23))


func _controls() -> void:
	var y := 520.+y_extra*.71
	for k in 4:
		var rect := model._key_rect(k)
		var down: float = smoothstep(.0,.115,model.flashes[k])
		var color := LIGHT if model.hovered==k else GOLD
		var active := model.mode in [Console.RUNNING,Console.READY]
		if not active:
			color = DIM
		draw_rect(rect,Color(color,.4),false,2.)
		rect.size.y -= 5.
		rect.position.y += down*5.
		draw_rect(rect,INK if down>.6 else color)
		draw_rect(rect,color,false,2.)
		var p := rect.get_center()
		var ink := color if down>.6 else INK
		if k<2:
			_text(p+Vector2(0,9),Console.LABELS[k],ink,26)
		else:
			var dir := -1. if k==2 else 1.
			draw_line(p-Vector2(13*dir,0),p+Vector2(13*dir,0),ink,3.,true)
			draw_polyline(PackedVector2Array([p+Vector2(2*dir,-10),p+Vector2(13*dir,0),
					p+Vector2(2*dir,10)]),ink,3.,true)
	for i in 2:
		var x: float = Console.CENTERS[i].x
		_text(Vector2(x,y+5),"ВХОД" if i==0 else "ВЫХОД",GOLD,20)
	var left := 37.-pad.x
	Samples.draw(self,Round.HAZARD,Vector2(left+18,y),17,t*.7)
	_text(Vector2(left+51,y-6),"РАЗБИТО",ALERT,16,true,false)
	_text(Vector2(left+51,y+22),"%02d" % game.broken,LIGHT,24,true,false)
	var right := 1164.+pad.x
	_text(Vector2(right-174,y+6),"СОБРАНО",GOLD,17)
	var count: int = game.counts[0]+game.counts[1]+game.counts[2]
	_text(Vector2(right-53,y+9),"%02d / %02d" % [count,Round.PER_KIND*game.counts.size()],LIGHT,26)


func _footer() -> void:
	var x := 36.-pad.x
	var y := 565.+y_extra
	var length := 1128.+pad.x*2.
	draw_dashed_line(Vector2(x,y),Vector2(x+length,y),Color(GOLD,.73),2.2,9.)
	var note := "Соберите по %d каждого вида. Вертикальная труба разбивает примеси." % Round.PER_KIND
	var ink := LIGHT
	match model.mode:
		Console.PAUSED: note = "Пауза. Поток остановлен."
		Console.FAILED: note = "Время вышло. Попробуйте ещё раз."
		Console.CLOSING: note = "Время вышло. Сепаратор отключён."
		Console.FINISHED: note = "Сортировка завершена."
		Console.RUNNING:
			if model.error_flash>0.:
				note = "%s.  −%d с" % [game.last_error,model.lost_seconds]
				ink = ALERT
			elif game.extra_slots > 0:
				note = "Заполните оставшиеся камеры. Подача продолжается."
			elif model.wave_flash>0.:
				note = "Волна %d. Интервал подачи сокращается." % (game.wave+1)
				ink = GOLD
			else:
				note = "Чтобы разбить примесь, поверните трубу вертикально."
	_text(Vector2(x,y+40),note,ink,21,false,false)
	if model.mode in [Console.FINISHED,Console.FAILED,Console.CLOSING]:
		_text(Vector2(x,y+72),"Потеряно времени   %d с" % game.penalty,GOLD,18,false,false)
	else:
		_text(Vector2(x,y+72),"Ошибка сортировки   −%d с      /      Пропущенная примесь   −%d с" % [
				Round.SAMPLE_COST,Round.HAZARD_COST],GOLD,17,false,false)
	if model.mode==Console.CLOSING:
		return
	var box := model.action_rect()
	draw_rect(box,Color(GOLD,.38),false,2.)
	box.size.y -= 5.
	box.position.y += model.action_pressure*5.
	draw_rect(box,LIGHT if model.hovered==4 else GOLD)
	var center := box.get_center()
	_text(center+Vector2(-50,8),CAPTIONS[model.mode],INK,20)
	draw_rect(Rect2(center+Vector2(41,-17),Vector2(92,34)),INK)
	_text(center+Vector2(87,6),"ПРОБЕЛ",GOLD,16)


func _burst(fx: Dictionary) -> void:
	var age: float = fx.age/.55
	var ink := Color(ALERT if fx.error else Samples.COLORS[fx.kind],1.-age)
	draw_circle(fx.pos,18+34*age,ink,false,3,true)
	if fx.shards:
		for j in 15:
			var v := Vector2.RIGHT.rotated(j*2.4)
			var tip: Vector2 = fx.pos + v*(15+age*(40+j*3))
			draw_line(tip,tip+v*9,ink,4,true)
	elif fx.error:
		for dir in [-1,1]:
			var v := Vector2(1,dir)*13
			draw_line(fx.pos-v,fx.pos+v,ink,5,true)
		var cost := Round.HAZARD_COST if fx.kind==Round.HAZARD else Round.SAMPLE_COST
		_text(fx.pos-Vector2(0,35+age*32),"−%d с" % cost,ink,21)
