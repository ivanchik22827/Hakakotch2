@tool
extends "res://addons/vfx_forge/effects/combat_fx_shared/effect_base.gd"

const START := Vector3(-2.5, 0.75, 0.0)
const END := Vector3(2.5, 1.05, 0.0)
const TINT := Color(0.15, 0.87, 1.0)

@export var start := START
@export var end := END

var _bolt := false
var _flight := 0.57
var _tail := 1.9
var _width := 0.17
var _contact := 0.7
var _twist := 2.5


func _init() -> void:
	_configure({})


func _configure(values: Dictionary) -> void:
	start = Values.vector(values, "start", START)
	end = Values.vector(values, "end", END)
	_bolt = Values.number(values, "mode", 0, 0, 1) >= 0.5
	_flight = Values.number(values, "flight_time", 0.57, 0.06, 3.0)
	_tail = Values.number(values, "tail_length", 1.9, 0.08, 8.0)
	_width = Values.number(values, "width", 0.17, 0.01, 0.7)
	_contact = Values.number(values, "contact_size", 0.7, 0.05, 2.0)
	_twist = Values.number(values, "turns", 2.5, 0.0, 6.0)
	_tint = Values.rgba(values, "color", TINT)
	_duration = _flight + (0.32 if _bolt else 0.48)


func _draw(seconds: float, _age: float) -> void:
	var track := end - start
	var length := track.length()
	var axes := _axes(track)
	var progress := clampf(seconds / _flight, 0.0, 1.0)
	if seconds < _flight and length > 0.001:
		var traveled := length * (pow(progress, 1.75) if _bolt else lerpf(progress, smoothstep(0.0, 1.0, progress), 0.36))
		var head := start + axes.z * traveled
		if _bolt:
			_draw_bolt(head, axes, minf(traveled, _tail), progress, seconds)
		else:
			_draw_comet(head, axes, minf(traveled, _tail), seconds)
		var ignition := 1.0 - smoothstep(0.0, minf(0.16, _flight * 0.75), seconds)
		_flare(start, _contact * 0.64, ignition, _tint)
	else:
		_draw_arrival(clampf((seconds - _flight) / (_duration - _flight), 0.0, 1.0), axes)


func _draw_comet(head: Vector3, axes: Basis, length: float, seconds: float) -> void:
	var view := _axes(_facing)
	_disc(head - axes.z * _width * 0.36, axes.z * _width * 2.8, view.y * _width * 2.1, _tint, 0.75)
	_disc(head + axes.z * _width * 0.1, axes.z * _width * 1.4, view.y * _width * 0.88, _core(_tint), 1.0)
	if length < 0.001:
		return
	for index in 18:
		var a := index / 18.0
		var b := (index + 1) / 18.0
		var pa := head - axes.z * (a * length)
		var pb := head - axes.z * (b * length)
		_along(pa, pb, _width * (2.9 - 2.7 * a), _width * (2.9 - 2.7 * b), _tint, 0.52 * (1.0 - a), 0.52 * (1.0 - b))
		_along(pa, pb, _width * 0.44 * (1.0 - a), _width * 0.44 * (1.0 - b), _core(_tint), 1.0 - a, 1.0 - b)
		for strand in 2:
			var phase := seconds * 18.0 + float(strand) * PI
			var curl_a := axes.x * cos(phase - a * TAU * _twist) + axes.y * sin(phase - a * TAU * _twist)
			var curl_b := axes.x * cos(phase - b * TAU * _twist) + axes.y * sin(phase - b * TAU * _twist)
			_along(pa + curl_a * sin(a * PI) * _width * 1.9, pb + curl_b * sin(b * PI) * _width * 1.9,
				_width * 0.23, _width * 0.16, _core(_tint) if strand == 0 else _tint,
				sin(a * PI) * 0.78, sin(b * PI) * 0.78)
	for index in 8:
		var f := fposmod(_noise(index + 61) + seconds * (0.68 + index * 0.04), 1.0)
		var angle := index * 2.4 + seconds * 2.0
		var wisp := head - axes.z * (f * length) + (axes.x * cos(angle) + axes.y * sin(angle)) * (f + 0.15) * _width * 2.5
		_along(wisp, wisp - axes.z * minf(length * 0.16, f * 0.45), _width * 0.13, 0.0, _tint, sin(f * PI) * 0.79, 0.0)


func _draw_bolt(head: Vector3, axes: Basis, length: float, progress: float, seconds: float) -> void:
	var tip := head + axes.z * _width * 1.4
	_along(tip, head - axes.z * length, _width * 2.8, 0.0, _tint, 0.78, 0.0)
	_along(tip, head - axes.z * length * 0.84, _width, _width * 0.09, _core(_tint), 1.0, 0.0)
	for index in 4:
		var stagger := float(index) * 0.14
		var side := axes.x * cos(float(index) * 2.4) + axes.y * sin(float(index) * 2.4)
		var slip := side * _width * (2.9 + sin(seconds * 40.0 + index))
		var from := head - axes.z * (length * stagger) + slip
		_along(from, from - axes.z * length * 0.42, _width * 0.25, 0.0, _tint, 0.8 * progress, 0.0)
	_flare(head, _width * 4.5, 0.8, _tint)


func _draw_arrival(age: float, axes: Basis) -> void:
	var fade := 1.0 - smoothstep(0.0, 1.0, age)
	_flare(end, _contact * (1.0 + age * 0.3), pow(fade, 4.0), _tint)
	if not _bolt:
		_ring(end + axes.z * age * 0.13, axes, _contact * (0.14 + sqrt(age) * 1.15), _contact * 0.065, _tint, fade * 0.68)
	for index in (6 if _bolt else 13):
		var angle := index * 2.39996
		var ray := axes.x * cos(angle) + axes.y * sin(angle) - axes.z * (0.22 if _bolt else 0.58)
		var spark := end + ray * _contact * (_noise(index + 14) * 0.64 + 0.36) * sqrt(age) * 1.8
		_along(spark, spark - ray * _contact * (0.24 + age * 0.11), _contact * 0.027, 0.0, _core(_tint), fade, 0.0)

