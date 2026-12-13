extends "res://chapters/marina/puzzles/puzzle.gd"

const Channel := preload("res://chapters/marina/puzzles/signal/channel.gd")
const Radio := preload("res://chapters/marina/puzzles/signal/radio.gd")
const COLORS := [Color("63dcff"), Color("ffc485"), Color("ba9bff")]
const NAMES := ["А    Несущая", "Б    Голос", "В    Данные"]
const MOUNTS := [-18, 12, 24]

@onready var field: Panel = %WorkArea
@onready var scope: Control = %Scope
@onready var rings = %Rings
@onready var radio = $Radio

var channels: Array[Channel] = []
var aligned := [false, false, false]
var signal_quality := 0.0
var elapsed := 0.0
var settled := 0.0
var dragging := false
var won := false


func _ready() -> void:
	for i in 3:
		var channel := Channel.new()
		%Controls.add_child(channel)
		channel.setup(NAMES[i], COLORS[i], MOUNTS[i], i * 30.0)
		var sign_x := 1 if randi() % 2 else -1
		var sign_y := -1 if MOUNTS[i] > 0 else 1
		channel.reset_channel(sign_x * randf_range(12, 40),
				MOUNTS[i] + sign_y * randi_range(27, 47), 2 * (randi() % 2))
		channel.adjusted.connect(_update_rings)
		channel.depth.pressed.connect(radio.tick)
		channels.append(channel)
	field.gui_input.connect(_mouse)
	field.draw.connect(_draw_target)
	scope.draw.connect(_draw_scope)
	_update_rings()
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		exit()


func _mouse(event: InputEvent) -> void:
	if won:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
	elif event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		for channel in channels:
			channel.shift(event.relative.x * 0.22, 0)
		_update_rings()


func _update_rings() -> void:
	var quality := Vector3.ZERO
	for i in 3:
		var error := channels[i].deviation()
		if error == Vector3.ZERO and not aligned[i]:
			radio.play(Radio.LOCK)
		aligned[i] = error == Vector3.ZERO
		rings.update_ring(i, error, COLORS[i])
		quality[i] = 1.0 - (absf(error.x) / 45 + absf(error.y) / 84 + absf(error.z) * 2) / 3
	signal_quality = (quality.x + quality.y + quality.z) / 3
	radio.tune(quality)
	if aligned.has(false):
		settled = 0.0


func _process(delta: float) -> void:
	if won or _closed:
		return
	elapsed += delta
	scope.queue_redraw()
	if aligned.has(false) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	settled += delta
	if settled >= 0.65:
		won = true
		radio.play(Radio.WON)
		%Controls.process_mode = PROCESS_MODE_DISABLED
		get_tree().create_timer(1.6, false).timeout.connect(complete)


func _draw_target() -> void:
	var c := field.size * 0.5
	var radius: float = rings.radius()
	var line := Color("244154")
	for scale_factor in [0.20, 0.36, 1.0, 1.13]:
		field.draw_circle(c, radius * scale_factor, line, false, 1.2, true)
	for j in 120:
		var dir := Vector2.UP.rotated(j * TAU / 120)
		var major := j % 10 == 0
		field.draw_line(c + dir * radius * (1.07 if major else 1.105),
				c + dir * radius * 1.13, line, 1.5, true)
		if major:
			var i := floori(j / 10.0) % 3
			var point := c + dir * radius
			field.draw_circle(point, 5, COLORS[i], false, 1.7, true)
			for k in range(i + 1):
				field.draw_circle(c + dir * radius * 1.17 + dir.orthogonal() * (k - i*0.5) * 7,
						2, COLORS[i], true, -1, true)
			field.draw_line(c + dir * radius * 0.20, c + dir * radius * 0.28, line, 1, true)
	field.draw_circle(c, 4, Color("96bbd2"), true, -1, true)


func _draw_scope() -> void:
	var middle := scope.size.y * 0.5
	var wave := PackedVector2Array()
	for x in int(scope.size.x):
		var phase := x * 0.075 - elapsed * 3
		var noise := sin(phase * 9.1) * cos(phase * 3.2) + 0.4 * sin(phase * 22)
		wave.append(Vector2(x, middle + 13 * (sin(phase) + noise * (1 - signal_quality))))
	scope.draw_line(Vector2(0, middle), Vector2(scope.size.x, middle), Color("294153"))
	scope.draw_polyline(wave, COLORS[0], 1.5, true)
