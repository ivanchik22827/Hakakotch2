@tool
extends Button

const LIGHT := Color("fff3dc")
var lit := 0.:
	set(value_lit):
		lit = value_lit
		queue_redraw()
var glow: Tween
var selected := false:
	set(on):
		if selected == on:
			return
		selected = on
		if is_inside_tree():
			if glow:
				glow.kill()
			glow = create_tween()
			glow.tween_property(self,"lit",1. if on else 0.,.14)
		queue_redraw()

func _ready() -> void:
	if Engine.is_editor_hint():
		lit = 1. if get_index() == 0 else 0.

func _draw() -> void:
	var y := size.y * .5
	var c := Vector2(26.,y)
	var ink := Color("aaa994").lerp(LIGHT,lit)
	if disabled:
		ink = Color("777b70")
		draw_arc(c - Vector2(0,1),4.,PI,TAU,16,ink,1.35,true)
		draw_rect(Rect2(c - Vector2(6,1),Vector2(12,9)),ink,false,1.35)
		draw_line(c + Vector2(0,2),c + Vector2(0,5),ink,1.5)
	else:
		var a := 6. + lit * 2.
		draw_polyline(PackedVector2Array([c + Vector2.UP*a,c + Vector2.RIGHT*a,c + Vector2.DOWN*a,c + Vector2.LEFT*a,c + Vector2.UP*a]),ink,1.25,true)
		if lit > .01:
			draw_circle(c,3.,Color(LIGHT,lit),true,-1.,true)
			for side in [-1,1]:
				draw_line(c + Vector2(0,side * 10),c + Vector2(0,side * 15),Color(LIGHT,lit),1.)
