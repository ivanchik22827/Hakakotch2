extends Node3D
## Временная фигура Марины из примитивов. Контроллер (scripts/float_player.gd)
## выставляет _swimming и сам наклоняет корпус, фигура двигает руками и ногами.
## Готовая модель встаёт на место узла Body (см. ASSETS.md): клипы swim и float_idle.

const STROKE := 3.4          ## темп гребка, рад/с
const KICK := 7.0            ## темп ног, рад/с

var _swimming := false
var _phase := 0.0
var _amount := 0.0
var _idle := 0.0

@onready var _hips := [$HipL, $HipR]
@onready var _shoulders := [$ShoulderL, $ShoulderR]


func _process(delta: float) -> void:
	_amount = move_toward(_amount, float(_swimming), delta * 2.0)
	_phase += delta * _amount
	_idle += delta
	# Брасс: руки выходят вперёд над головой, расходятся в стороны и гребут к бёдрам.
	var pull := 0.5 - 0.5 * cos(_phase * STROKE)
	var spread := sin(pull * PI)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var breath := sin(_idle * 0.9 + i) * 0.06
		var rest := Vector3(0.55 + breath, 0, side * 0.35)
		var stroke := Vector3(lerpf(2.8, 0.5, pull), 0, side * (0.15 + spread * 0.8))
		_shoulders[i].rotation = rest.lerp(stroke, _amount)
		var kick := sin(_phase * KICK + i * PI) * 0.28
		_hips[i].rotation.x = lerpf(0.22 + breath * (1.0 - i * 2.0), kick, _amount)
