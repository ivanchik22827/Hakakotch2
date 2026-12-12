extends Control
## Линия голоса под именем: дрожит, пока говорят, и выпрямляется в паузе.

const STEP := 3.0

var color := Color.WHITE
var level := 0.0      ## 1 — говорят, 0 — тишина

var _swing := 0.0
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	_swing = lerpf(_swing, level, 1.0 - exp(-12.0 * delta))
	queue_redraw()


func _draw() -> void:
	var points := PackedVector2Array()
	var middle := size.y * 0.5
	var x := 0.0
	while x <= size.x:
		var edge := sin(PI * x / size.x)
		var wave := sin(x * 0.31 + _time * 17.0) * 0.6 + sin(x * 0.83 - _time * 29.0) * 0.4
		points.append(Vector2(x, middle + wave * edge * middle * (0.06 + 0.94 * _swing)))
		x += STEP
	draw_polyline(points, Color(color, 0.75), 1.2, true)
