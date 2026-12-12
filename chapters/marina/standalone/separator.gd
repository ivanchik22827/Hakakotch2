extends Control

const Round := preload("res://chapters/marina/standalone/separator_round.gd")
const Sound := preload("res://chapters/marina/standalone/separator_audio.gd")
const SIZE := Vector2(1200, 670)
const BG := Color("182929")
const PANEL := Color("233738")
const EDGE := Color("45605c")
const TEXT := Color("f3eedc")
const SOFT := Color("adbfba")
const CYAN := Color("ffbd5b")
const RED := Color("ff6756")
const COLORS := [Color("c49bff"), Color("ffcc75"), Color("65e5ad"), RED]
const CENTERS := [Vector2(403,302), Vector2(737,302)]
const EXIT := Rect2(1060,25,100,44)
const ENAMEL := Color("d8d6c6")
const INK := Color("233130")
const BRASS := Color("e3ac60")
const REACH := 105.0
const TRANSIT := 0.53
const JOINT := [Round.INLET, Round.OUTLET]
const ACTION := Rect2(940,595,228,52)
const KEYS := [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]
const LABELS := ["A", "D", "←", "→"]
enum { READY, RUNNING, PAUSED, FAILED, BETWEEN, FINISHED, CLOSING }

@onready var audio = $Audio
var game: Round
var mode := READY
var wave := 0
var failures := 0
var total := 0
var angles := [0.0, 0.0]
var targets := [0.0, 0.0]
var flashes := [0.0, 0.0, 0.0, 0.0]
var bursts: Array[Dictionary] = []
var wash_fx := 0.0
const TRUNK := 6
var wash_source := -1
var wash_in := -1
var wash_out := -1
var wash_span := Vector2.ZERO
var hovered := -1

var fixed_paths: Array[PackedVector2Array] = []
var boxes := {}


func _ready() -> void:
	get_window().focus_exited.connect(_focus_lost)
	for station in 2:
		var dir := -1 if station == 0 else 1
		for lane in 3:
			var y := _y(lane)
			var bend := Vector2(CENTERS[station].x + dir*131, y)
			var end := Vector2(46 if station == 0 else 1020, y)
			var c: Vector2 = CENTERS[station]
			var axis := (bend-c).normalized()
			var mouth := c + axis*REACH
			var path := _bend(mouth,bend,end,36.0)
			fixed_paths.append(path)

	fixed_paths.append(PackedVector2Array([CENTERS[0]+Vector2(42,0),CENTERS[1]-Vector2(42,0)]))
	_prepare()


func _prepare() -> void:
	game = Round.new(wave, failures)
	game.impact.connect(_impact)
	game.tick.connect(func(): audio.play(Sound.TICK))
	angles.fill(0.0)
	targets.fill(0.0)
	flashes.fill(0.0)
	bursts.clear()
	wash_fx = 0.0


func _action() -> void:
	match mode:
		CLOSING:
			return
		RUNNING:
			_focus_lost()
			return
		BETWEEN:
			wave += 1
			failures = 0
			_prepare()
		FAILED:
			_prepare()
		FINISHED:
			wave = 0
			failures = 0
			total = 0
			_prepare()
	mode = RUNNING
	audio.flow(game.rinse <= 0)


func _focus_lost() -> void:
	if mode == RUNNING:
		mode = PAUSED
		audio.flow(false)


func _exit_game() -> void:
	if get_tree().current_scene == self:
		get_tree().quit()
	else:
		queue_free()


func _scale_factor() -> float:
	return minf(size.x/SIZE.x, size.y/SIZE.y)


func _key_rect(i: int) -> Rect2:
	var x: float = CENTERS[i/2].x
	return Rect2(x + (-122 if i%2 == 0 else 54), 506, 68, 48)


func _hit(p: Vector2) -> int:
	if EXIT.has_point(p):
		return 5
	if ACTION.has_point(p):
		return 4
	for i in 4:
		if _key_rect(i).has_point(p):
			return i
	for station in 2:
		if p.distance_to(CENTERS[station]) < 58:
			return station*2 + int(p.x >= CENTERS[station].x)
	return -1


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_exit_game()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_action()
		else:
			var key: int = event.physical_keycode if event.physical_keycode else event.keycode
			_rotate_key(KEYS.find(key))
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		var p: Vector2 = (event.position-size/2)/_scale_factor()+SIZE/2
		hovered = _hit(p)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if hovered >= 0 else CURSOR_ARROW
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			match hovered:
				5: _exit_game()
				4: _action()
				_: _rotate_key(hovered)


func _rotate_key(i: int) -> void:
	if i < 0 or mode not in [READY,RUNNING]:
		return
	var station := i / 2
	var dir := -1 if i%2 == 0 else 1
	game.turn(station,dir)
	targets[station] = (game.gates[station]-1) * PI/4
	flashes[i] = 0.16
	audio.play(Sound.VALVE)


func _impact(i: int, station: int, success: bool) -> void:
	var pos: Vector2
	if station == 2:
		pos = Vector2(1030,_y(game.exits[i]))
	elif station == 1:
		pos = CENTERS[1] - Vector2(48,0)
	else:
		pos = fixed_paths[game.lanes[i]][0]
	if not success:
		_start_wash(i, station)
	var broken := success and game.kinds[i] == Round.HAZARD
	bursts.append({"pos":pos,"age":0.0,"color":COLORS[game.kinds[i]] if success else RED,
			"shards":broken,"error":not success})
	if broken:
		audio.play(Sound.BREAK)
	else:
		audio.play(Sound.HIT if success else Sound.WASH)


# Ветки 0–2 — входы, 3–5 — выходы. Промывка начинается на участке ошибки.
func _start_wash(index: int, station: int) -> void:
	match station:
		0: wash_source = game.lanes[index]
		1: wash_source = TRUNK
		2: wash_source = 3 + game.exits[index]
	wash_in = _attached(0)
	wash_out = _attached(1)
	if station == 0:
		# Образец ударился в свободный торец, дальше вода не проходит.
		wash_in = -1
	elif station == 1:
		wash_out = -1
	if _washing(TRUNK):
		var start := fixed_paths[TRUNK][0] if wash_in < 0 else fixed_paths[wash_in][-1]
		var end := fixed_paths[TRUNK][-1] if wash_out < 0 else fixed_paths[wash_out][-1]
		wash_span = Vector2(start.x,end.x)
	else:
		var path := fixed_paths[wash_source]
		wash_span = Vector2(minf(path[0].x,path[-1].x),maxf(path[0].x,path[-1].x))


func _attached(station: int) -> int:
	for lane in 3:
		if is_equal_approx(angles[station],(lane-1)*PI/4):
			return station*3+lane
	return -1


func _washing(section: int) -> bool:
	if section == wash_source:
		return true
	# Поворот может разорвать исходный путь, но не загрязняет новую ветку.
	var inlet := wash_in >= 0 and wash_in == _attached(0)
	var outlet := wash_out >= 0 and wash_out == _attached(1)
	if wash_source != TRUNK and not (outlet and wash_source == wash_out):
		return false
	return section == TRUNK or (inlet and section == wash_in) or (outlet and section == wash_out)


func _process(delta: float) -> void:
	if mode == RUNNING:
		game.step(delta)
		wash_fx = game.rinse
		if game.state == Round.OUT_OF_WASHES:
			mode = CLOSING
			get_tree().create_timer(1.2).timeout.connect(_exit_game)
		elif game.state == Round.TIMEOUT:
			failures += 1
			mode = FAILED
		elif game.state == Round.CLEAR:
			total += game.counts[0]+game.counts[1]+game.counts[2]
			mode = FINISHED if wave == 2 else BETWEEN
		audio.flow(mode == RUNNING and game.rinse <= 0)
	elif mode == FAILED:
		# Остаток анимации не блокирует перезапуск и не двигает образцы.
		wash_fx = maxf(0.0, wash_fx-delta)
	if mode != PAUSED:
		for i in 2:
			var desired: float = targets[i]
			var occupied := false
			# Пока образец внутри колена, поворот относится к следующему образцу.
			for n in game.kinds.size():
				if not game.done.has(n) and game.age(n) >= JOINT[i] and game.age(n) < JOINT[i]+TRANSIT:
					var lane: int = game.lanes[n] if i==0 else game.exits.get(n,game.gates[i])
					occupied = true
					desired = (lane-1)*PI/4
					break
			if desired == PI/2 and angles[i]<0:
				desired = -PI/2
			if is_equal_approx(absf(angles[i]),PI/2) and angles[i]*desired<0:
				angles[i] = -angles[i]
			angles[i] = desired if occupied else move_toward(angles[i],desired,delta*8.0)
		for i in 4:
			flashes[i] = maxf(0,flashes[i]-delta)
		for fx in bursts:
			fx.age += delta
		while not bursts.is_empty() and bursts.front().age > 0.55:
			bursts.pop_front()
	queue_redraw()


func _y(lane: int) -> float:
	return 171.0 + lane*131.0


func _box(rect: Rect2, fill: Color, radius: int, border := Color.TRANSPARENT) -> void:
	var key := [fill,radius,border]
	if not boxes.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		if border.a > 0:
			style.border_color = border
			style.set_border_width_all(2)
		boxes[key] = style
	draw_style_box(boxes[key],rect)


func _text(at: Vector2, value: String, ink := TEXT, px := 19, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= width/2
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),BG)
	if not game:
		return
	var k := _scale_factor()
	draw_set_transform((size-SIZE*k)/2,0,Vector2.ONE*k)
	_chassis()
	_header()
	_network()
	for i in 3:
		_receiver(i)
	for i in 2:
		_joint(i)
	for i in game.kinds.size():
		if not game.done.has(i) and game.age(i) >= 0:
			_sample(game.kinds[i],_position(i),16,game.elapsed)
	for fx in bursts:
		_burst(fx)
	_controls()
	_footer()


func _sample(kind: int, at: Vector2, r: float, t: float) -> void:
	var ink: Color = COLORS[kind]
	draw_circle(at,r*1.35,Color(ink,0.10),true,-1,true)
	match kind:
		0:
			for j in 6:
				var p := at+Vector2.RIGHT.rotated(j*TAU/6+t*0.4)*r*0.63
				draw_circle(p,r*0.41,ink,true,-1,true)
				draw_circle(p-Vector2(2,2),1.8,TEXT,true,-1,true)
			draw_circle(at,r*0.35,ink.darkened(0.22),true,-1,true)
		1:
			var v := Vector2(r*0.61,-r*0.24)
			draw_line(at-v,at+v,ink,r,true)
			for p in [at-v,at+v]:
				draw_circle(p,r/2,ink,true,-1,true)
			draw_line(at-v-Vector2(0,3),at+v-Vector2(0,3),TEXT,2.5,true)
		2:
			var pts := PackedVector2Array()
			for j in 49:
				var x := j/48.0
				pts.append(at+Vector2((x-0.5)*2.12,sin(x*TAU*2.5+t*5)*0.63)*r)
			draw_polyline(pts,ink,r*0.35,true)
		3:
			var pts := PackedVector2Array()
			for j in 20:
				pts.append(at + Vector2.UP.rotated(j*PI/10+t)*r*(1.15 if j%2==0 else 0.72))
			draw_colored_polygon(pts,RED)
			for dir in [-1,1]:
				var v := Vector2(1,dir)*r*0.34
				draw_line(at-v,at+v,BG,3,true)


func _burst(fx: Dictionary) -> void:
	var t: float = fx.age/0.55
	var ink := Color(fx.color,1.0-t)
	draw_circle(fx.pos,18+34*t,ink,false,3,true)
	if fx.shards:
		for j in 15:
			var v := Vector2.RIGHT.rotated(j*2.4)
			var tip: Vector2 = fx.pos + v*(15+t*(40+j*3))
			draw_line(tip,tip+v*9,ink,4,true)
	elif fx.error:
		for dir in [-1,1]:
			var v := Vector2(1,dir)*13
			draw_line(fx.pos-v,fx.pos+v,ink,5,true)


func _bend(a: Vector2, pivot: Vector2, b: Vector2, radius: float) -> PackedVector2Array:
	var start := pivot + (a-pivot).normalized()*radius
	var end := pivot + (b-pivot).normalized()*radius
	var path := PackedVector2Array([a])
	for j in 17:
		path.append(start.bezier_interpolate(start.lerp(pivot,0.65),end.lerp(pivot,0.65),end,j/16.0))
	path.append(b)
	return path


func _connector(station: int, angle: float) -> PackedVector2Array:
	var c: Vector2 = CENTERS[station]
	var dir := -1.0 if station==0 else 1.0
	var arm := Vector2(dir*cos(angle),sin(angle))
	return _bend(c+arm*REACH,c,c-Vector2(dir*42,0),39.0)


func _on_path(path: PackedVector2Array, t: float) -> Vector2:
	var length := 0.0
	for j in range(1,path.size()):
		length += path[j-1].distance_to(path[j])
	var distance := length*clampf(t,0,1)
	for j in range(1,path.size()):
		var segment := path[j-1].distance_to(path[j])
		if distance <= segment:
			return path[j-1].move_toward(path[j],distance)
		distance -= segment
	return path[-1]


func _position(i: int) -> Vector2:
	var age := game.age(i)
	if age < Round.INLET:
		var path := fixed_paths[game.lanes[i]]
		return _on_path(path,(1-age/Round.INLET)*0.84)
	if age < Round.INLET+TRANSIT:
		return _on_path(_connector(0,(game.lanes[i]-1)*PI/4),(age-Round.INLET)/TRANSIT)
	if age < Round.OUTLET:
		return _on_path(fixed_paths[6],(age-Round.INLET-TRANSIT)/(Round.OUTLET-Round.INLET-TRANSIT))
	var lane: int = game.exits.get(i,1)
	if age < Round.OUTLET+TRANSIT:
		return _on_path(_connector(1,(lane-1)*PI/4),1-(age-Round.OUTLET)/TRANSIT)
	return _on_path(fixed_paths[3+lane],(age-Round.OUTLET-TRANSIT)/(Round.FINISH-Round.OUTLET-TRANSIT))


func _screw(p: Vector2) -> void:
	draw_circle(p+Vector2(0,1),6,Color("f7f4e3"),true,-1,true)
	draw_circle(p,6,Color("888e81"),true,-1,true)
	draw_line(p-Vector2(3,2),p+Vector2(3,2),INK,1.8,true)


func _chassis() -> void:
	draw_rect(Rect2(Vector2.ZERO,SIZE),ENAMEL)
	_box(Rect2(15,92,1170,397),Color("939689"),12)
	_box(Rect2(15,89,1170,397),Color("0c1516"),12)
	_box(Rect2(21,97,1158,384),BG,8)
	for j in 14:
		var y := 106+j*28
		draw_line(Vector2(24,y),Vector2(1176,y),Color("1c3030"),1)
	for j in 41:
		var x := 40+28*j
		draw_line(Vector2(x,99),Vector2(x,477),Color("1c3030"),1)
	for x in [16,1184]:
		for y in [16,654]:
			_screw(Vector2(x,y))
	draw_line(Vector2(0,574),Vector2(1200,574),Color("959a8c"),2)
	draw_line(Vector2(0,576),Vector2(1200,576),Color("f4f1de"),2)


func _button(rect: Rect2, label: String, lit: bool, primary := false, down := false) -> void:
	var color := Color("f5b858") if primary else Color("f6f2e3")
	if lit:
		color = color.lightened(0.35)
	_box(rect.grow(2),INK,6)
	_box(rect,Color("99836a") if primary else Color("92988e"),4)
	var top := rect.grow_individual(1,1,1,-5)
	if down:
		top.position.y += 4
		color = BRASS
	_box(top,color,4)
	draw_line(top.position+Vector2(4,2),Vector2(top.end.x-4,top.position.y+2),Color.WHITE,1)
	_text(top.get_center()+Vector2(0,7),label,INK,20)


func _header() -> void:
	for j in 3:
		var p := Vector2(41+j*12,60)
		draw_line(p,p+Vector2(11,-29),INK,7,true)
	_text(Vector2(98,56),"СЕПАРАТОР",INK,28,HORIZONTAL_ALIGNMENT_LEFT)
	_text(Vector2(403,54),"ВОЛНА    %d / 3" % (wave+1),INK,20)
	_text(Vector2(614,54),"ПРОМЫВКИ",INK,18)
	for j in Round.MAX_WASHES:
		var p := Vector2(699+j*30,47)
		draw_circle(p,11,INK,true,-1,true)
		draw_circle(p,8,Color("60c69a") if j>=game.errors else Color("53635b"),true,-1,true)
		draw_circle(p-Vector2(2,2),3,Color(1,1,1,0.45),true,-1,true)
	var sec := ceili(game.left)
	_box(Rect2(844,15,170,61),Color("949687"),6)
	_box(Rect2(846,17,166,55),Color("162320"),5)
	_text(Vector2(929,57),"%02d:%02d" % [sec/60,sec%60],RED if sec<=10 else CYAN,35)
	_button(EXIT,"Выйти",hovered==5)


# Стекло и продольные блики идут вдоль осевой линии трубы.
func _tube(path: PackedVector2Array, live: bool, movable := false, section := -1) -> void:
	var shadow := PackedVector2Array()
	var glint := PackedVector2Array()
	for i in path.size():
		var v := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var normal := v.orthogonal()
		if normal.y>0:
			normal = -normal
		shadow.append(path[i]+Vector2(0,6))
		glint.append(path[i]+normal*17)
	draw_polyline(shadow,Color("0c1a1b"),61,true)
	draw_polyline(path,Color("071312"),59,true)
	draw_polyline(path,BRASS if movable else Color("819994"),55,true)
	draw_polyline(path,Color("344947"),50,true)
	draw_polyline(path,Color("589a9a") if live else Color("395c61"),46,true)
	draw_polyline(path,Color("306d72") if live else Color("28454c"),39,true)
	draw_polyline(path,Color("275960") if live else Color("223c43"),30,true)
	if wash_fx > 0 and section >= 0 and _washing(section) and (not movable or _washing(TRUNK)):
		_draw_wash(path)
	draw_polyline(glint,Color(0.87,1,1,0.42 if live else 0.19),3,true)


func _sleeve(p: Vector2, axis: Vector2, copper := false, cap := false) -> void:
	var normal := axis.orthogonal()
	if normal.y > 0:
		normal = -normal
	var base := Color("b58045") if copper else Color("748886")
	var light := Color("ffda91") if copper else Color("e1e6d9")
	draw_line(p-normal*33,p+normal*33,Color("0b1718"),20,true)
	draw_line(p-normal*31,p+normal*31,base.darkened(0.45),16,true)
	draw_line(p-normal*23,p+normal*30,base,16,true)
	draw_line(p-normal*12,p+normal*19,base.lightened(0.27),16,true)
	draw_line(p+normal*13,p+normal*20,light,16,true)
	for j in [-5,5]:
		var a: Vector2 = p+axis*j
		draw_line(a-normal*30,a+normal*30,Color(0,0,0,0.28),1.5,true)
	if cap:
		var face := p-axis*11
		draw_line(face-normal*25,face+normal*25,Color("101c1f"),6,true)


func _network() -> void:
	for i in fixed_paths.size():
		var path := fixed_paths[i]
		var live: bool = i==6 or is_equal_approx(angles[i/3],(i%3-1)*PI/4)
		_tube(path,live,false,i)
		if live and wash_fx <= 0:
			for j in 5:
				var t := fmod(j*0.2+game.elapsed*0.31,1)
				if i<3:
					t=1-t
				var p := _on_path(path,t)
				draw_circle(p+Vector2(0,7*sin(j*13.0)),1.8,Color("81b8b2"),true,-1,true)
		if i<6:
			var dir := path[0].direction_to(path[1])
			_sleeve(path[0]+dir*9,dir,false,not live)
			_sleeve(path[-1],Vector2.RIGHT)
			if i<3:
				var p := path[-1]+Vector2(20,0)
				draw_polyline(PackedVector2Array([p+Vector2(-5,-7),p+Vector2(3,0),p+Vector2(-5,7)]),SOFT,2.4,true)


func _joint(i: int) -> void:
	var c: Vector2 = CENTERS[i]
	var dir := -1 if i==0 else 1
	var angle: float = angles[i]
	var closed := is_equal_approx(absf(angle),PI/2)
	var pivot := c-Vector2(dir*42,0)
	if closed:
		var a := c-Vector2(0,66)
		var b := c+Vector2(0,66)
		_tube(PackedVector2Array([a,b]),false,true)
		_sleeve(a,Vector2.DOWN,true)
		_sleeve(b,Vector2.UP,true)
		for j in range(-1,2):
			draw_line(c+Vector2(-15,j*16+6),c+Vector2(15,j*16-6),RED,7,true)
	else:
		var path := _connector(i,clampf(angle,-PI/4,PI/4))
		var parked := smoothstep(PI/4,PI/2,absf(angle))
		if parked>0:
			var end := Vector2.DOWN*signf(angle)*66
			for j in path.size():
				var vertical := c+end.lerp(-end,float(j)/(path.size()-1))
				path[j] = path[j].lerp(vertical,parked)
		_tube(path,true,true,_attached(i))
		var axis := path[0].direction_to(path[1])
		_sleeve(path[0]+axis*10*(1-parked),axis,true)
		if parked>0.15:
			_sleeve(path[-1],path[-1].direction_to(path[-2]),true)
	_sleeve(pivot,Vector2(-dir,0),true,closed)


func _receiver(i: int) -> void:
	var ink: Color = COLORS[i]
	var p := Vector2(1096,_y(i))
	_box(Rect2(p-Vector2(66,39),Vector2(135,81)),Color("0b1919"),7)
	_box(Rect2(p-Vector2(64,37),Vector2(131,74)),PANEL,5,EDGE)
	_sample(i,p+Vector2(-32,-4),16,0)
	_text(p+Vector2(26,3),"%d/%d" % [game.counts[i],game.targets[i]],TEXT,20)
	var width: float = 106.0/game.targets[i]
	for j in game.targets[i]:
		_box(Rect2(p.x-50+j*width,p.y+20,width-4,5),ink if j<game.counts[i] else EDGE,1)


func _controls() -> void:
	for i in 4:
		_button(_key_rect(i),LABELS[i],hovered==i,false,flashes[i]>0)
	_text(Vector2(403,536),"ВХОД",INK,18)
	_text(Vector2(737,536),"ВЫХОД",INK,18)
	_box(Rect2(34,507,57,44),INK,4)
	_sample(3,Vector2(62,529),14,0)
	_text(Vector2(105,536),"Примеси  %d/%d" % [game.broken,wave+1],INK,18,HORIZONTAL_ALIGNMENT_LEFT)
	var count: int = total
	if mode in [READY,RUNNING,PAUSED,FAILED,CLOSING]:
		count += game.counts[0]+game.counts[1]+game.counts[2]
	_text(Vector2(1057,536),"Собрано   %d / 24" % count,INK,19)


func _footer() -> void:
	var note := "Соедините входную трубу с потоком, выходную — с нужной камерой."
	match mode:
		PAUSED: note = "Пауза. Положения труб сохранены."
		FAILED: note = "Время вышло. Повторите волну %d." % (wave+1)
		CLOSING: note = "Третья ошибка. Сепаратор отключён."
		BETWEEN: note = "Волна %d завершена. Дальше поток ускорится." % (wave+1)
		FINISHED: note = "Образцы разделены и подписаны. Анализ — на Земле."
		RUNNING:
			if game.rinse>0:
				note = "%s. Промывка  %.1f с" % [game.last_error, game.rinse]
			elif game.errors == Round.MAX_WASHES:
				note = "Последняя попытка. Следующая ошибка завершит игру."
			elif game.done.size()==game.kinds.size():
				note = "Завершение цикла"
			else:
				note = "Чтобы разбить примесь, поверните одну из труб вертикально."
	_text(Vector2(36,629),note,INK,20,HORIZONTAL_ALIGNMENT_LEFT)
	if mode == CLOSING:
		return
	var caption := ["Начать", "Пауза", "Продолжить", "Ещё раз", "Следующая волна", "Сыграть снова"]
	_button(ACTION,caption[mode],hovered==4,true)


# Длительность волны одинакова для короткой ветки и всей соединённой линии.
func _draw_wash(path: PackedVector2Array) -> void:
	var progress := 1.0 - wash_fx / Round.WASH
	var front := lerpf(-40, 2070, progress)
	var reverse := path[0].x > path[-1].x
	var length := 0.0
	for i in range(1,path.size()):
		length += path[i-1].distance_to(path[i])
	var steps := ceili(length/9.0)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(steps+1):
		var point := _on_path(path,float(i)/steps)
		var behind := front - 1000.0*inverse_lerp(wash_span.x,wash_span.y,point.x)
		var strength := smoothstep(0,90,behind)*(1.0-smoothstep(770,1050,behind))
		var crest := 1.0-smoothstep(60,200,behind)
		var water := Color("40c5ef").lerp(Color("d3ffff"),crest)
		water.a = strength*0.68
		points.append(point)
		colors.append(water)
	draw_polyline_colors(points,colors,39,true)
	for i in ceili(length/10):
		var t := fposmod(i*13.7+progress*1420,length)/length
		if reverse:
			t = 1.0-t
		var point := _on_path(path,t)
		var behind := front - 1000.0*inverse_lerp(wash_span.x,wash_span.y,point.x)
		var alpha := smoothstep(10,80,behind)*(1.0-smoothstep(720,1000,behind))
		if alpha <= 0:
			continue
		var tangent := point.direction_to(_on_path(path,t+0.02))
		point += tangent.orthogonal()*sin(i*4.77+progress*18)*13
		var radius := 1.6+fmod(i*2.7,3.3)
		draw_circle(point,radius,Color(0.92,1,1,alpha*0.9),radius<3,-1.0 if radius<3 else 1.2,true)
