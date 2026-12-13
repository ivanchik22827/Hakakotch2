extends Control
## The station's underline is the same red thread that touches the beak in the menu.

const RED := Color("ff4935")
const LINEN := Color("fff3cf")
const START := Vector2(26.0, 248.0)

var beak := Vector2(750.0, 204.0)
var pulse := 0.0


func trace(tip: Vector2, seconds: float) -> void:
	beak = tip - position
	pulse = fposmod(seconds * 0.42, 1.0)
	queue_redraw()


func _draw() -> void:
	var turn := Vector2(maxf(START.x, beak.x - 156.0), START.y)
	var path := PackedVector2Array([START, turn])
	for i in range(1, 49):
		var u := i / 48.0
		path.append(turn.bezier_interpolate(turn + Vector2(101, 0), beak + Vector2(-73, 35), beak, u))
	draw_polyline(path, Color(RED, 0.08), 12.0, true)
	draw_polyline(path, Color(RED, 0.21), 6.0, true)
	draw_polyline(path, RED, 2.4, true)

	var length := turn.distance_to(START) + 156.0
	var distance := pulse * length
	var dot := START + Vector2(distance, 0)
	if dot.x >= turn.x:
		var u := 1.0 - (length - distance) / 156.0
		dot = turn.bezier_interpolate(turn + Vector2(101, 0), beak + Vector2(-73, 35), beak, u)
	var light := sin(PI * pulse)
	draw_circle(dot, 8.0, Color(RED, 0.24 * light), true, -1, true)
	draw_circle(dot, 3.2, Color(LINEN, light), true, -1, true)

	# Stepped rosette at the woven end of the line.
	for i in 8:
		var dir := Vector2.from_angle(PI * i / 4.0)
		var middle := START - Vector2(13, 0)
		var wing := dir.orthogonal() * 3.2
		draw_colored_polygon(PackedVector2Array([
			middle + dir * 2, middle + dir * 8 + wing, middle + dir * 14, middle + dir * 8 - wing
		]), RED)
