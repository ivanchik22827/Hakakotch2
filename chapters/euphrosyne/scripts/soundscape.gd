extends Node
## Звуки, которые живут сами: фон деревни, далёкие петухи и птицы, топор на стройке, шаги.
## Звуки по сюжету включает euphrosyne_chapter.gd. Файлы и громкость каждого звука —
## в инспекторе, у дочерних узлов.

## Узел → пауза между звуками, с. Каждый раз звук приходит с новой стороны.
const CALLS := {
	"Roosters": Vector2(16, 38),
	"Birds": Vector2(5, 14),
	"Dogs": Vector2(50, 110),
}
## Откуда доносятся далёкие голоса, м от камеры.
const CALL_DISTANCE := Vector2(25, 45)
## Стук топора: ударов подряд, пауза между ударами и между заходами, с.
const CHOPS := Vector2i(3, 7)
const CHOP_GAP := Vector2(0.75, 1.05)
const CHOP_REST := Vector2(9, 24)
## Длина шага, м. Быстрее этого сдвига за кадр — перенос, а не ходьба.
const STRIDE := 0.72
const TELEPORT := 0.6
## Чужие шаги дальше этого не слышны, м.
const STEPS_DISTANCE := 14.0

@export var day: AudioStream       ## фон с того часа, когда мальчика ищут у храма
@export var school: AudioStream    ## фон годы спустя
@export var player: Node3D
@export var people: Node3D

var hushed := false                ## перед речью замолкает всё, кроме слов
var building := true               ## на стройке ещё работают

var _left := {}
var _chops := 0
var _chop_left := 4.0
var _walk := {}                    ## кто → [где был, сколько осталось до шага]

@onready var _ambience_db: float = $Ambience.volume_db


func _ready() -> void:
	for id: String in CALLS:
		_left[id] = randf_range(2.0, CALLS[id].y * 0.5)
	for loop: Node in [$Wind, $LoomWork, $Fire]:
		loop.play(randf() * loop.stream.get_length())


## Время идёт: прежний фон затихает, новый приходит.
func change_ambience(to: AudioStream, seconds := 3.0) -> void:
	if $Ambience.stream == to:
		return
	var tween := create_tween()
	tween.tween_property($Ambience, "volume_db", _ambience_db - 30.0, seconds)
	tween.tween_callback(func() -> void:
		$Ambience.stream = to
		$Ambience.play())
	tween.tween_property($Ambience, "volume_db", _ambience_db, seconds)


## Годы спустя: стройка кончилась, станок в другом месте, рядом пишут дети.
func start_school() -> void:
	building = false
	$LoomWork.stop()
	$Pupils.play()
	change_ambience(school, 0.05)


## Тишина перед речью.
func hush(seconds := 1.6) -> void:
	hushed = true
	var tween := create_tween().set_parallel()
	for node: Node in [$Wind, $Pupils, $Roosters, $Birds, $Dogs]:
		tween.tween_property(node, "volume_db", node.volume_db - 30.0, seconds)


func _process(delta: float) -> void:
	if hushed:
		return
	for id: String in CALLS:
		_left[id] -= delta
		if _left[id] <= 0.0:
			_left[id] = randf_range(CALLS[id].x, CALLS[id].y)
			_call(get_node(id))
	if building:
		_chop(delta)


func _call(voice: AudioStreamPlayer3D) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var side := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		voice.global_position = camera.global_position + side * randf_range(CALL_DISTANCE.x, CALL_DISTANCE.y)
		voice.play()


func _chop(delta: float) -> void:
	_chop_left -= delta
	if _chop_left > 0.0:
		return
	if _chops <= 0:
		_chops = randi_range(CHOPS.x, CHOPS.y)
	$Axe.play()
	_chops -= 1
	var gap := CHOP_GAP if _chops > 0 else CHOP_REST
	_chop_left = randf_range(gap.x, gap.y)


func _physics_process(_delta: float) -> void:
	_step(player, $Steps)
	for body: Node3D in people.get_children():
		if body != player and body.is_visible_in_tree() and body.global_position.distance_to(player.global_position) < STEPS_DISTANCE:
			_step(body, null)


func _step(body: Node3D, voice: Node) -> void:
	var at := body.global_position
	var state: Array = _walk.get_or_add(body, [at, STRIDE * 0.5])
	var moved := Vector2(at.x - state[0].x, at.z - state[0].z).length()
	state[0] = at
	if moved < 0.002 or moved > TELEPORT:
		return
	state[1] -= moved
	if state[1] > 0.0:
		return
	state[1] += STRIDE
	if voice == null:
		# У каждого, кто прошёл рядом, свой источник: шаги идут вместе с человеком.
		voice = body.get_node_or_null("Steps")
		if voice == null:
			voice = $StepsNear.duplicate()
			voice.name = "Steps"
			body.add_child(voice)
	voice.play()
