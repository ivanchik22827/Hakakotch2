extends Node3D
## Превью анимаций Марины: тело плавает, камера медленно облетает.

@onready var body: Node3D = $Body
@onready var camera: Camera3D = $Camera
@onready var hint: Label = $Hint

var _t := 0.0


func _ready() -> void:
	hint.text = "Марина — превью анимаций"


func _process(delta: float) -> void:
	_t += delta
	body.animate(delta, 0.75, Basis.IDENTITY, Vector3.ZERO)
	var radius := 3.2
	camera.position = Vector3(sin(_t * 0.35) * radius, 1.25, cos(_t * 0.35) * radius)
	camera.look_at(Vector3(0, 0.9, 0))
