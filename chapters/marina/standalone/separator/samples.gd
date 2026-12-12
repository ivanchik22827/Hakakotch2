extends RefCounted

const COLORS := [Color("cba3ff"),Color("ffcc74"),Color("79f4af"),Color("ff745c")]
const DARK := Color("181a21")
const PAPER := Color("fff9d8")


static func draw(c: Control, kind: int, p: Vector2, radius: float, t: float) -> void:
	var ink: Color = COLORS[kind]
	c.draw_circle(p,radius*1.28,Color(ink,.095),true,-1,true)
	match kind:
		0: _cluster(c,p,radius,ink,t)
		1: _rod(c,p,radius,ink,t)
		2: _helix(c,p,radius,ink,t)
		3: _shard(c,p,radius,ink,t)


static func _cluster(c: Control, p: Vector2, r: float, ink: Color, t: float) -> void:
	# Two focal planes; the larger cells occlude their neighbours.
	for i in 9:
		var arm := Vector2.RIGHT.rotated(i*2.4+t*.19)
		var center := p+arm*r*(.73 if i<6 else .31)+arm.orthogonal()*r*.045*sin(t*4.+i)
		var size := r*(.27 if i<6 else .365)
		c.draw_circle(center,size+1.,DARK,true,-1,true)
		c.draw_circle(center,size,ink,true,-1,true)
		c.draw_circle(center,size*.74,ink.darkened(.62),true,-1,true)
		c.draw_circle(center-Vector2.ONE*size*.16,size*.44,ink,true,-1,true)
		c.draw_circle(center-Vector2.ONE*size*.32,size*.19,PAPER,true,-1,true)


static func _rod(c: Control, p: Vector2, r: float, ink: Color, t: float) -> void:
	var axis := Vector2.RIGHT.rotated(-.58+.09*sin(t*2.))
	var up := axis.orthogonal()
	var v := axis*r*.60
	for j in 3:
		var w: float = [.54,.46,.34][j]*r
		var shade: Color = [DARK,ink,ink.darkened(.69)][j]
		c.draw_line(p-v,p+v,shade,2.*w,true)
		for end in [p-v,p+v]:
			c.draw_circle(end,w,shade,true,-1,true)
	for j in 4:
		var center := p+axis*r*(j-1.5)*.37
		c.draw_circle(center,r*.12,ink,true,-1,true)
		c.draw_circle(center+up*r*.2,r*.05,PAPER,true,-1,true)
	c.draw_line(p-v+up*r*.39,p+v+up*r*.39,PAPER,1.35,true)
	for j in 3:
		var start := p+v+axis*r*.44+up*r*(j-1)*.14
		var tail := PackedVector2Array([start])
		for n in range(1,10):
			tail.append(start+axis*r*n*.04+up*r*.063*sin(n*.65-t*3.+j))
		c.draw_polyline(tail,ink,1.25,true)


static func _helix(c: Control, p: Vector2, r: float, ink: Color, t: float) -> void:
	var axis := Vector2.RIGHT.rotated(-.35)
	var line := PackedVector2Array()
	var colors := PackedColorArray()
	var highlight := PackedVector2Array()
	for i in 49:
		var x := i/48.
		var a := x*TAU*2.25+t*3.1
		var center := p+axis*r*(x-.5)*2.12+axis.orthogonal()*r*sin(a)*.59
		line.append(center)
		colors.append(ink.darkened(.22+.21*cos(a)))
		highlight.append(center-Vector2.UP*r*.05)
	c.draw_polyline(line,DARK,r*.50,true)
	c.draw_polyline_colors(line,colors,r*.34,true)
	c.draw_polyline(highlight,PAPER,r*.069,true)
	for tip in [line[0],line[-1]]:
		c.draw_circle(tip,r*.17,ink,true,-1,true)


static func _shard(c: Control, p: Vector2, r: float, ink: Color, t: float) -> void:
	var hull := PackedVector2Array()
	for i in 16:
		var arm := Vector2.UP.rotated(i*PI/8+t*.67)
		hull.append(p+arm*r*(1.16 if i%2==0 else .7))
	c.draw_colored_polygon(hull,ink)
	hull.append(hull[0])
	c.draw_polyline(hull,Color("ffb07a"),1.4,true)
	c.draw_circle(p,r*.58,Color("4a1d22"),true,-1,true)
	for d in [-1,1]:
		var v := Vector2(1,d)*r*.30
		c.draw_line(p-v,p+v,PAPER,r*.16,true)
