extends Control

const Story := preload("contact_bridge.gd")
const VeraHUD := preload("res://characters/interrogation/game/hud.gd")
const LINEN := Color(.86,.82,.69)
const MADDER := Color(.76,.14,.16)
const PINE := Color(.25,.41,.32)
const BLUE := Color(.26,.50,.94)
const BG := Color(.018,.025,.022,.94)
var session
var tiles: Array[MouseTile] = []
var font := FontVariation.new()


# Use Vera's timer, glyph animation, hit recoil and active key frame at the
# actual cursor target. The keycap holds an illustrated mouse instead of a key.
class MouseTile extends VeraHUD.QteRing:
	var side := 1
	var caption := ""
	var wide := false

	func _tile_width(_st: Dictionary) -> float:
		return 470. if wide else 126.

	func _draw() -> void:
		super()
		if not active:
			return
		var shake := Vector2(sin(_time*67.),cos(_time*59.))*(hit_tremor*6.+miss_flash*9.)
		var p := size*.5+shake+Vector2(-32 if not wide else -188,-6)
		var ink := Color(.86,.82,.69)
		var shell := StyleBoxFlat.new()
		shell.bg_color = Color(.025,.03,.026)
		shell.set_corner_radius_all(12)
		shell.set_border_width_all(2)
		shell.border_color = ink
		draw_style_box(shell,Rect2(p-Vector2(13,20),Vector2(26,40)))
		var cap := StyleBoxFlat.new()
		cap.bg_color = Color(.99,.86,.58)
		cap.corner_radius_top_left = 9 if side==1 else 1
		cap.corner_radius_top_right = 9 if side==2 else 1
		draw_style_box(cap,Rect2(p+Vector2(-11 if side==1 else 1,-18),Vector2(10,16)))
		draw_line(p+Vector2(-12,0),p+Vector2(12,0),ink,1.5,true)
		draw_line(p+Vector2(0,-18),p,ink,1.5,true)
		draw_string(ring_font,p+Vector2(22,7),"ЛКМ" if side==1 else "ПКМ",HORIZONTAL_ALIGNMENT_LEFT,-1,20,ink)
		if wide:
			draw_line(p+Vector2(84,-17),p+Vector2(84,17),Color(ink,.45),1.)
			draw_string(ring_font,p+Vector2(98,6),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)


func _ready() -> void:
	font.base_font = VeraHUD.FONT_JURA
	font.variation_opentype = {&"wght":600}
	font.variation_embolden = .65
	for i in 2:
		var tile := MouseTile.new()
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		tile.ring_font = font
		tile.steps = [{"label":""}]
		tile.visible = false
		add_child(tile)
		tiles.append(tile)


func hit() -> void:
	tiles[0].hit_tremor = 1.


func miss() -> void:
	for tile in tiles:
		if tile.visible:
			tile.miss_flash = 1.


func _tile(i: int, p: Vector2, factor: float, side: int, caption := "") -> void:
	var s = session
	var tile := tiles[i]
	tile.visible = true
	tile.active = true
	tile.wide = not caption.is_empty()
	tile.caption = caption
	tile.side = side
	tile.hint = ""
	tile.steps[0].held = s.dragging
	tile.scale = Vector2.ONE*s.scale_ui*factor
	tile.position = s.origin+p*s.scale_ui
	tile.timing = Vector2.ZERO
	if s.state==s.INPUT:
		tile.progress = clampf(s.elapsed/s.window,0.,1.)
		if s.item.kind==Story.TIMING:
			tile.timing = Vector2((s.timing()-s.tolerance())/s.window,1.)
			tile.steps[0].held = absf(s.elapsed-s.timing())<=s.tolerance()
	tile.charge = 1.-tile.progress


func _draw() -> void:
	var s = session
	if not s:
		return
	var retry: bool = s.state==s.RETRY and s.elapsed<.24
	if s.state!=s.INPUT and not retry:
		for tile in tiles:
			tile.visible = false
		return
	draw_set_transform(s.origin,0.,Vector2.ONE*s.scale_ui)
	if s.item.kind==Story.CHOICE:
		for i in 2:
			_tile(i,Vector2(326+628*i,466),.91,i+1,s.item.actions[int(i!=s.answer)])
		return
	tiles[1].visible = false
	if retry:
		return
	var p: Vector2 = s.target()
	if s.item.kind==Story.TRACE:
		_path()
		tiles[0].visible = not s.dragging
		if not s.dragging:
			_tile(0,p,.71,s.required_button())
		return
	_tile(0,p,.8,s.required_button())
	if s.item.kind==Story.TIMING:
		var remaining: float = maxf(0.,1.-s.elapsed/(s.timing()-s.tolerance()))
		var extent := Vector2(95,53)+Vector2(60,45)*remaining
		var ink := BLUE if absf(s.elapsed-s.timing())<=s.tolerance() else LINEN
		for x in [-1,1]:
			for y in [-1,1]:
				var corner := p+extent*Vector2(x,y)
				draw_line(corner,corner-Vector2(x*15,0),ink,3)
				draw_line(corner,corner-Vector2(0,y*15),ink,3)
	elif s.dragging:
		for j in range(2,9):
			var t: float = s.held+j*.055
			if t<s.HOLD_TIME:
				draw_rect(Rect2(s.hold_point(t)-Vector2(3,3),Vector2(6,6)),Color(BLUE,1.-j*.085))


func _path() -> void:
	var s = session
	var path: Array = s.route()
	for i in path.size()-1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i+1]
		var dir := (b-a).normalized()
		var normal := dir.orthogonal()
		draw_line(a,b,Color(BG,.8),5,true)
		draw_line(a,b,PINE if i<s.step else Color(LINEN,.62),2,true)
		if i==s.step:
			for j in 3:
				var p := a.lerp(b,fmod(s.seconds*.68+j/3.,1.))
				draw_polyline(PackedVector2Array([p-dir*8+normal*5,p,p-dir*8-normal*5]),LINEN,2.,true)
	if s.dragging:
		draw_line(path[s.step],s.pointer,BLUE,3,true)
	for i in path.size():
		if i==s.step and not s.dragging:
			continue
		var p: Vector2 = path[i]
		var active: bool = i==s.step+1
		var done: bool = i<=s.step
		var w := 50. if active else 40.
		var rect := Rect2(p-Vector2.ONE*w*.5,Vector2.ONE*w)
		draw_rect(rect,BG)
		if active or done:
			draw_rect(rect,Color(PINE,.55) if done else Color(MADDER,.32+.16*sin(s.seconds*10.)))
		draw_rect(rect,PINE if done else Color(LINEN,1. if active else .57),false,2.)
		draw_string(font,p+Vector2(-20,7),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,40,20,LINEN)
