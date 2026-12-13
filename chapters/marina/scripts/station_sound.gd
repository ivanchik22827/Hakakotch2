extends Node3D
## Звук станции. Фон, приборы отсеков, скрипы корпуса и шорох полёта живут сами,
## о событиях сообщает marina.gd. Файлы и громкость каждого звука — в инспекторе:
##
##   Station  — то, что звучит на самой станции. За головоломкой становится глуше;
##   Machines — приборы: садятся вместе с питанием и раскручиваются, когда оно вернулось;
##   Events   — интерфейс и связь, слышны всегда одинаково.

const BUS := &"MarinaStation"
const SILENT := -60.0
## Срез верха и громкость станции: когда Марина в отсеке и когда смотрит в прибор.
const OPEN := Vector2(20500.0, 0.0)
const MUFFLED := Vector2(1500.0, -7.0)

## Корпус скрипит раз в столько секунд. При свете — реже и тише.
const CREAK_REST := Vector2(10, 24)
const CALM_CREAKS := 3.0
const CREAK_DISTANCE := Vector2(4, 9)
const SPARK_REST := Vector2(2.5, 8)
## Сирена: сначала дважды в полный голос, потом изредка и издалека.
const ALARM_LOUD := 2
const ALARM_REST := Vector2(15, 24)
const ALARM_FAR_DB := -11.0
## Толчок слышен, если за спиной есть от чего оттолкнуться, м. И не чаще, чем раз в PUSH_REST с.
const PUSH_REACH := 1.2
const PUSH_REST := 0.9
const PUSH_OFF_DB := -5.0

@export var player: CharacterBody3D

var dark := false            ## питания нет
var running := false
var _levels := {}            ## узел → громкость из инспектора
var _fades := {}
var _creak_left := 12.0
var _spark_left := 4.0
var _alarm_left := 0.0
var _alarms := 0
var _push_left := 0.0
var _flight := 0.0
var _bus_tween: Tween

@onready var _machines: Array[Node] = $Station/Machines.get_children()


func _enter_tree() -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return
	var index := AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, BUS)
	var muffle := AudioEffectLowPassFilter.new()
	muffle.cutoff_hz = OPEN.x
	AudioServer.add_bus_effect(index, muffle)


func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(BUS)
	if index != -1:
		AudioServer.remove_bus(index)


func _ready() -> void:
	for node in find_children("*", "", true, false):
		if node is AudioStreamPlayer or node is AudioStreamPlayer3D:
			_levels[node] = node.volume_db
	for node in $Station.find_children("*", "", true, false):
		if node in _levels:
			node.bus = BUS
	player.bumped.connect(_on_bumped)
	player.pushed_off.connect(_on_pushed_off)


## Глава началась: станция проступает из тишины.
func start(without_power: bool, tuned: bool) -> void:
	running = true
	dark = without_power
	_fade($Station/Dark if dark else $Station/Calm, true, 3.0)
	_fade($Station/Space, true, 4.0)
	$Station/Drift.volume_db = SILENT
	$Station/Drift.play()
	if not dark:
		for machine in _machines:
			_fade(machine, true, 2.0)
	if not tuned and not dark:
		_fade($Station/Radio, true, 2.0)
	_alarms = ALARM_LOUD     # после загрузки сирена уже далеко
	_alarm_left = 4.0


# ================================================================= питание
func power_off() -> void:
	dark = true
	$Station/PowerDown.play()
	_fade($Station/Calm, false, 0.8)
	_fade($Station/Dark, true, 5.0)
	for machine in _machines:
		_fade(machine, false, randf_range(1.6, 3.2), true)
	_alarms = 0
	_alarm_left = 1.6


func power_on() -> void:
	dark = false
	$Station/PowerUp.play()
	_fade($Station/Dark, false, 2.5)
	_fade($Station/Calm, true, 4.5)
	_fade($Station/Alarm, false, 0.4)
	for machine in _machines:
		_fade(machine, true, randf_range(2.0, 4.0), true)


## Лампы мигнули.
func flicker() -> void:
	$Station/Relay.play()


## Приёмник настроен: у пульта больше не шипит.
func tuned() -> void:
	_fade($Station/Radio, false, 1.5)


# ================================================================ терминалы
func grip() -> void:
	$Station/Grip.play()


func open_window() -> void:
	$Events/WindowOpen.play()
	$Events/TerminalOn.play()
	_set_bus(MUFFLED, 1.2)


func close_window() -> void:
	$Events/TerminalOff.play()
	$Events/WindowClose.play()
	_set_bus(OPEN, 1.4)


## Сеанс с Землёй звучит сам по себе: станция уходит совсем.
func hush(seconds := 2.5) -> void:
	_set_bus(Vector2(MUFFLED.x, SILENT), seconds)


func notice() -> void:
	$Events/Notice.play()


func denied() -> void:
	$Events/Denied.play()


func earth_speaks() -> void:
	$Events/EarthIn.play()


func earth_lost() -> void:
	$Events/EarthCut.play()


# ============================================================ живая станция
func _process(delta: float) -> void:
	if not running:
		return
	_push_left -= delta
	_flight = lerpf(_flight, clampf(player.velocity.length() / player.speed, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	$Station/Drift.volume_db = _levels[$Station/Drift] + linear_to_db(maxf(0.001, pow(_flight, 1.4)))

	_creak_left -= delta
	if _creak_left <= 0.0:
		_creak_left = randf_range(CREAK_REST.x, CREAK_REST.y) * (1.0 if dark else CALM_CREAKS)
		_creak()
	if not dark:
		return
	_spark_left -= delta
	if _spark_left <= 0.0:
		_spark_left = randf_range(SPARK_REST.x, SPARK_REST.y)
		$Station/Sparks.play()
	_alarm_left -= delta
	if _alarm_left <= 0.0:
		var far := _alarms >= ALARM_LOUD
		_alarms += 1
		_stop_fade($Station/Alarm)
		$Station/Alarm.volume_db = _levels[$Station/Alarm] + (ALARM_FAR_DB if far else 0.0)
		$Station/Alarm.play()
		_alarm_left = randf_range(ALARM_REST.x, ALARM_REST.y) if _alarms >= ALARM_LOUD else 4.6


## Скрип приходит с любой стороны, в темноте — ближе.
func _creak() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var side := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) + Vector3.UP * randf_range(-0.4, 0.6)
	$Station/Creaks.global_position = camera.global_position + side * randf_range(CREAK_DISTANCE.x, CREAK_DISTANCE.y)
	$Station/Creaks.volume_db = _levels[$Station/Creaks] - (0.0 if dark else 6.0)
	$Station/Creaks.play()


func _on_bumped(impact: float) -> void:
	_push(linear_to_db(clampf(impact / player.speed, 0.15, 1.0)))


func _on_pushed_off(direction: Vector3) -> void:
	var center := player.to_global(player.CENTER)
	var ray := PhysicsRayQueryParameters3D.create(center, center - direction.normalized() * PUSH_REACH,
			player.collision_mask, [player.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_push(PUSH_OFF_DB)


func _push(db: float) -> void:
	if not running or _push_left > 0.0:
		return
	_push_left = PUSH_REST
	$Station/Push.volume_db = _levels[$Station/Push] + db
	$Station/Push.play()


# ================================================================= громкость
## spin — прибор набирает обороты или теряет их: вместе с громкостью меняется высота.
func _fade(node: Node, on: bool, seconds: float, spin := false) -> void:
	_stop_fade(node)
	if on and not node.playing:
		node.volume_db = SILENT
		node.pitch_scale = 0.4 if spin else 1.0
		node.play(randf() * node.stream.get_length())
	elif not node.playing:
		return
	var tween := create_tween().set_parallel()
	_fades[node] = tween
	# Из полной тишины громкость растёт сразу, а не последнюю секунду.
	tween.tween_method(func(level: float) -> void: node.volume_db = _levels[node] + linear_to_db(maxf(0.001, level)),
			db_to_linear(node.volume_db - _levels[node]), 1.0 if on else 0.0, seconds)
	if spin or on:
		tween.tween_property(node, "pitch_scale", 1.0 if on else 0.35, seconds)
	if not on:
		tween.chain().tween_callback(node.stop)


func _stop_fade(node: Node) -> void:
	if node in _fades:
		_fades[node].kill()
		_fades.erase(node)


func _set_bus(to: Vector2, seconds: float) -> void:
	if _bus_tween:
		_bus_tween.kill()
	var index := AudioServer.get_bus_index(BUS)
	var muffle: AudioEffectLowPassFilter = AudioServer.get_bus_effect(index, 0)
	_bus_tween = create_tween().set_parallel()
	_bus_tween.tween_property(muffle, "cutoff_hz", to.x, seconds).set_trans(Tween.TRANS_EXPO) \
			.set_ease(Tween.EASE_OUT if to.x < muffle.cutoff_hz else Tween.EASE_IN)
	_bus_tween.tween_method(func(db: float) -> void: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), db),
			AudioServer.get_bus_volume_db(index), to.y, seconds)
