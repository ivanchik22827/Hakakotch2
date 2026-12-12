extends SubViewport
## Drawing primitives shared by the field and the enlarged specimen.

const GOLD := Color("ffe477")
const SEA := Color("93d9ba")
const WHITE := Color("fcf6d2")
const FROST := Color("bcefff")
const INK := Color("172027")


# Render the expensive ink strokes only once. The sample and three board
# variants share a texture, while the rods move independently in local space.
func _ready() -> void:
	size = Vector2i(768,576)
	disable_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_ONCE
	var page := Control.new()
	page.size = size
	page.draw.connect(_render.bind(page))
	add_child(page)


func _render(page: Control) -> void:
	_draw_mold(page,Vector2(288,288),248,1,true)
	for j in 3:
		_draw_mold(page,Vector2(672,j*192+96),83,j)


func mold(c: Control, at: Vector2, r: float, variant: int, enlarged := false) -> void:
	var src := Rect2(0,0,576,576) if enlarged else Rect2(576,variant*192,192,192)
	var extent := Vector2.ONE*r*src.size.x/(496. if enlarged else 166.)
	c.draw_texture_rect_region(get_texture(),Rect2(at-extent,2.*extent),src)


static func crosshair(c: Control, at: Vector2, radius: float, color: Color, width := 1.7) -> void:
	for arm in [Vector2.RIGHT, Vector2.DOWN]:
		c.draw_line(at-arm*radius, at+arm*radius, color, width, true)


static func corners(c: Control, box: Rect2, length: float, ink: Color, width := 2.) -> void:
	for dir in [Vector2.ONE, Vector2(-1,1), Vector2(1,-1), -Vector2.ONE]:
		var p: Vector2 = box.get_center()+box.size*dir*.5
		c.draw_polyline(PackedVector2Array([p-Vector2(dir.x*length,0),p,p-Vector2(0,dir.y*length)]),
				ink,width,true)


static func spore(c: Control, at: Vector2, r: float, time: float) -> void:
	var pulse := .5+.5*sin(time*3.1)
	c.draw_circle(at,r,Color(GOLD,.065+.08*pulse))
	for k in 8:
		var a := TAU*k/8.+time*.27
		c.draw_arc(at,r,a,a+.48,7,GOLD,2.7,true)
	c.draw_circle(at,r*(.14+.09*pulse),GOLD,true,-1,true)


static func culture(c: Control, at: Vector2, r: float, variant: int, time: float) -> void:
	var dark := Color("165748")
	var body := Color("6cf7b0")
	for i in 3:
		var phi := variant*1.24
		var axis := Vector2.RIGHT.rotated(phi)
		var side := axis.orthogonal()
		var along := -.37 if i==0 else (.34 if i==1 else .23)
		var across := -.15 if i==0 else (-.38 if i==1 else .45)
		var center := at + r*(axis*(along+.03*sin(time*2.+variant+i))+side*across)
		var wobble := .13*sin(time*1.65+i+variant)
		var v := side.rotated(wobble) * r*.55 if i==0 else axis.rotated(wobble+(1.33 if i==1 else -.25))*r*.31
		var w := r*(.24 if i==0 else .22)
		for j in 3:
			var size: float = w*[1.22,1.,.72][j]
			var color: Color = [INK,body,dark][j]
			c.draw_line(center-v,center+v,color,size*2.,true)
			for tip in [center+v,center-v]:
				c.draw_circle(tip,size,color,true,-1,true)
		c.draw_line(center-v-Vector2.ONE*w*.26,center+v-Vector2.ONE*w*.26,body,w*.52,true)
		c.draw_circle(center-v,w*.52,WHITE,true,-1,true)
		c.draw_circle(center+v,w*.4,body,true,-1,true)


static func _draw_mold(c: Control, at: Vector2, r: float, variant: int, enlarged := false) -> void:
	# Batches of bifurcating threads and seed heads, fixed for each silhouette.
	var factor := r/(81. if enlarged else 33.)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1817+71*variant
	var arms := 84 if enlarged else 27
	var branches := PackedVector2Array()
	var nodes := PackedVector2Array()
	var outlines := PackedVector2Array()
	var core := PackedVector2Array()
	for i in arms:
		var a := (i+rng.randf_range(-.25,.25))*TAU/arms
		var reach := r*(.92+.067*sin(5.*a+variant)+.052*sin(7.*a))*rng.randf_range(.74,1.05)
		var dir := Vector2.RIGHT.rotated(a)
		var normal := dir.orthogonal()
		var start := at+dir*reach*.33
		var joint := at+dir*reach*.61+normal*r*rng.randf_range(-.06,.06)
		var tip := at+dir*reach
		branches.append_array(PackedVector2Array([start,joint,joint,tip]))
		nodes.append(tip)
		if enlarged or i%2==0:
			var fork := joint+dir*r*rng.randf_range(.06,.22)+normal*r*rng.randf_range(.04,.13)
			branches.append_array(PackedVector2Array([joint,fork]))
			nodes.append(fork)
		outlines.append(at+dir*(reach*.71))
		core.append(at+dir*(reach*rng.randf_range(.37,.54)))
	c.draw_colored_polygon(outlines,Color("5a3826"))
	c.draw_multiline(branches,Color("442929"),4.3*factor,true)
	c.draw_multiline(branches,Color("ffb443"),(1.45 if enlarged else 1.8)*factor,true)
	for k in nodes.size():
		var dot_size := rng.randf_range(1.1,3.8)*factor if enlarged else r*.063
		c.draw_circle(nodes[k],dot_size,GOLD if k%3 else Color("f79244"),true,-1,true)
		if enlarged and k%4==0:
			c.draw_circle(nodes[k],dot_size*.58,INK,true,-1,true)
	c.draw_colored_polygon(core,Color("301f29"))
	core.append(core[0])
	c.draw_polyline(core,GOLD,1.5*factor,true)
	for k in (93 if enlarged else 8):
		var a := k*2.4+variant
		var pos := at+Vector2.RIGHT.rotated(a)*r*rng.randf_range(.05,.46)
		var dot_size := rng.randf_range(1.,4.7)*factor if enlarged else rng.randf_range(.06,.11)*r
		c.draw_circle(pos,dot_size,Color("f99643") if k%2 else GOLD,true,-1,true)
		if enlarged or k%2:
			c.draw_circle(pos,dot_size*.61,Color("4a2421"),true,-1,true)


static func ice(c: Control, at: Vector2, r: float, turns: int) -> void:
	c.draw_rect(Rect2(at-Vector2.ONE*r,Vector2.ONE*2*r),Color(.14,.55,.97,.56))
	for i in range(-2,3):
		var end := r*(1.-absf(i*.34))
		for sign_y in [-1,1]:
			var p := at+Vector2(i*.34,sign_y*i*.34)*r
			var v := Vector2(1,-sign_y)*end
			c.draw_line(p-v,p+v,Color(FROST,.77),1.6,true)
	for j in turns:
		var x := at.x + (j-(turns-1)*.5)*r*.47
		c.draw_line(Vector2(x-r*.16,at.y+r*.86),Vector2(x+r*.16,at.y+r*.86),WHITE,4,true)


static func drop(c: Control, p: Vector2, r: float, ink: Color) -> void:
	c.draw_circle(p,r,ink,true,-1,true)
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-.92,-.4)*r,
			p+Vector2(0,-2.16)*r,p+Vector2(.92,-.4)*r]),ink)


static func snow(c: Control, p: Vector2, r: float, ink: Color) -> void:
	for i in 6:
		var d := Vector2.UP.rotated(i*TAU/6.)
		c.draw_line(p,p+d*r,ink,3.,true)
		for a in [-.79,.79]:
			c.draw_line(p+d*r*.51,p+d*r*.51+d.rotated(a)*r*.31,ink,2.6,true)
