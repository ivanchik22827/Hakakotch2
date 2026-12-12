extends Node3D
## Временная фигура Марины из примитивов. Контроллер игрока
## (chapters/euphrosyne/scripts/player.gd) выставляет _walking, фигура шагает.
## Готовая модель встаёт на место узла Body (см. ASSETS.md).

const STRIDE := 8.5
const SWING := 0.55

var _walking := false
var _phase := 0.0
var _amount := 0.0

@onready var _hips := [$HipL, $HipR]
@onready var _shoulders := [$ShoulderL, $ShoulderR]


func _process(delta: float) -> void:
	_amount = move_toward(_amount, float(_walking), delta * 6.0)
	_phase = fmod(_phase + delta * STRIDE, TAU)
	var swing := sin(_phase) * SWING * _amount
	_hips[0].rotation.x = swing
	_hips[1].rotation.x = -swing
	_shoulders[0].rotation.x = -swing * 0.8
	_shoulders[1].rotation.x = swing * 0.8
