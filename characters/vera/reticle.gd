extends Control

var spread_radius := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var center := size * 0.5
	var dark := Color(0.02, 0.025, 0.02, 0.8)
	var white := Color(1, 0.96, 0.84, 0.95)
	if spread_radius > 2.0:
		draw_arc(center, spread_radius, 0, TAU, 64, dark, 3.5, true)
		draw_arc(center, spread_radius, 0, TAU, 64, white, 1.4, true)
	else:
		draw_circle(center, 3.3, dark)
		draw_circle(center, 1.7, white)
