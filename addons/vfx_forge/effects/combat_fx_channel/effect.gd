@tool
extends "res://addons/vfx_forge/effects/combat_fx_shared/effect_base.gd"

const START := Vector3(-2.5, 0.9, 0.0)
const END := Vector3(2.5, 1.15, 0.0)
const TINT := Color(0.31, 0.92, 0.50)

@export var start := START
@export var end := END

var _chain := false
var _width := 0.21
var _rise := 0.18
var _hold := 0.74
var _decay := 0.29
var _jaggedness := 0.46
var _jump := 0.16
var _forks := 2
var _contacts := 0.52


func _init() -> void:
	_configure({})


func _configure(values: Dictionary) -> void:
	start = Values.vector(values, "start", START)
	end = Values.vector(values, "end", END)
	_chain = Values.number(values, "mode", 0, 0, 1) >= 0.5
	_width = Values.number(values, "width", 0.21, 0.015, 0.65)
	_rise = Values.number(values, "rise_time", 0.18, 0.05, 2.0)
	_hold = Values.number(values, "hold_time", 0.74, 0.06, 4.0)
	_decay = Values.number(values, "decay_time", 0.29, 0.09, 2.0)
	_jaggedness = Values.number(values, "jaggedness", 0.46, 0.0, 2.0)
	_jump = Values.number(values, "hop_time", 0.16, 0.055, 0.9)
	_forks = roundi(Values.number(values, "forks", 2, 0, 4))
	_contacts = Values.number(values, "contact_size", 0.52, 0.04, 2.0)
	_tint = Values.rgba(values, "color", TINT)
	_duration = _rise + _hold + _decay + (_jump * 2.0 if _chain else 0.0)


func _draw(seconds: float, _age: float) -> void:
	var axes := _axes(end - start)
	if (end - start).length_squared() < 0.000001:
		_flare(start, _contacts, 1.0 - _age, _tint)
	elif _chain:
		_draw_chain(seconds, axes)
	else:
		_draw_beam(seconds, axes)


func _draw_beam(seconds: float, axes: Basis) -> void:
	var opening := smoothstep(0.0, _rise, seconds)
	var release := smoothstep(_rise + _hold, _duration, seconds)
	var alpha := (1.0 - release) * lerpf(0.5, 1.0, opening)
	var reach := 1.0 - pow(1.0 - opening, 2.3)
	var width := _width * lerpf(0.1, 1.0, opening) * lerpf(1.0, 0.04, release)
	var head := start.lerp(end, reach)
	for index in 28:
		var a := index / 28.0
		var b := (index + 1) / 28.0
		var pa := start.lerp(head, a)
		var pb := start.lerp(head, b)
		var envelope := 0.76 + sin(a * PI) * 0.24
		var scan := pow(0.5 + 0.5 * sin(a * 33.0 - seconds * 31.0), 5.0)
		_along(pa, pb, width * 2.7, width * 2.7, _tint, alpha * 0.34, alpha * 0.34)
		_along(pa, pb, width * envelope, width * envelope, _tint, alpha * 0.85, alpha * 0.85)
		_along(pa, pb, width * 0.31, width * 0.31, _core(_tint), alpha, alpha)
		for side in [-1.0, 1.0]:
			var cross := axes.z.cross(_facing).normalized() * float(side)
			var edge_a := cross * width * (0.73 + sin(a * 36.0 - seconds * 19.0) * 0.16)
			var edge_b := cross * width * (0.73 + sin(b * 36.0 - seconds * 19.0) * 0.16)
			_along(pa + edge_a, pb + edge_b, width * 0.15, width * 0.15, _core(_tint), alpha * scan * 0.85, alpha * scan * 0.85)
	_flare(start, _contacts * (0.54 + opening * 0.4), alpha, _tint)
	var muzzle_phase := fposmod(seconds * 2.8, 1.0)
	_ring(start + axes.z * muzzle_phase * _contacts, axes, _contacts * (0.42 + muzzle_phase * 0.53),
		_contacts * 0.052, _tint, alpha * (1.0 - muzzle_phase))
	var contact := smoothstep(0.63, 0.99, reach)
	_flare(head, _contacts * 1.2, alpha * contact, _tint)
	for index in 9:
		var phase := fposmod(_noise(index + 313) + seconds * (2.1 + _noise(index) * 4.0), 1.0)
		var radial := axes.x * cos(index * 2.4) + axes.y * sin(index * 2.4) - axes.z * 0.27
		var tip := end + radial * _contacts * phase * 1.55
		_along(tip, tip - radial * _contacts * 0.36, _contacts * 0.038, 0.0, _core(_tint), alpha * contact * sin(phase * PI), 0.0)


func _draw_chain(seconds: float, axes: Basis) -> void:
	var spacing := minf(1.0, start.distance_to(end) * 0.35) * _jaggedness
	var points := PackedVector3Array([
		start,
		start.lerp(end, 0.32) + axes.y * spacing * 1.43 + axes.x * spacing * 0.36,
		start.lerp(end, 0.66) - axes.y * spacing * 0.92 - axes.x * spacing * 0.62,
		end
	])
	for hop in 3:
		var time := seconds - hop * _jump
		if time < 0.0:
			continue
		var reach := smoothstep(0.0, _rise, time)
		var release := smoothstep(_rise + _hold, _rise + _hold + _decay, time)
		var frame := floori(time * 27.0)
		var strength := (1.0 - release) * lerpf(0.72, 1.0, _noise(frame + hop * 224)) * (1.0 - hop * 0.11)
		var tip := _draw_discharge(points[hop], points[hop + 1], reach, hop, frame, strength)
		var relay_flash := (1.0 - smoothstep(0.0, 0.13, absf(time - _rise))) * strength
		_flare(tip, _contacts, relay_flash, _tint)
		if time >= _rise:
			var age := clampf((time - _rise) / 0.32, 0.0, 1.0)
			_ring(points[hop + 1], _axes(_facing), _contacts * (0.22 + age * 0.73),
				_contacts * 0.057, _tint, pow(1.0 - age, 2.0) * strength, 0.022)
			for index in 5:
				var angle := index * 2.4 + hop * 3.0
				var ray := axes.x * cos(angle) + axes.y * sin(angle)
				var spark := points[hop + 1] + ray * _contacts * age * (0.5 + _noise(index + hop * 19))
				_along(spark, spark - ray * _contacts * 0.19, _width * 0.33, 0.0, _core(_tint), relay_flash, 0.0)
	_flare(start, _contacts * 0.69, 1.0 - smoothstep(0.0, _rise + 0.13, seconds), _tint)


func _draw_discharge(from: Vector3, to: Vector3, reach: float, hop: int, frame: int, alpha: float) -> Vector3:
	const STEPS := 10
	var axes := _axes(to - from)
	var noise_base := hop * 9257 + frame * 173
	var width := _width * (1.0 - hop * 0.10)
	var previous := from
	for index in range(1, STEPS + 1):
		var a := float(index - 1) / STEPS
		var b := float(index) / STEPS
		var spread := _jaggedness * sin(b * PI) * minf(1.0, from.distance_to(to) * 0.58)
		var point := from.lerp(to, b)
		point += axes.y * spread * (_noise(noise_base + index * 2) - 0.5)
		point += axes.x * spread * (_noise(noise_base + index * 2 + 1) - 0.5)
		if reach < b:
			point = previous.lerp(point, clampf(inverse_lerp(a, b, reach), 0.0, 1.0))
			_wire(previous, point, width, width * 0.28, alpha, _tint)
			return point
		_wire(previous, point, width, width, alpha, _tint)
		if index <= _forks * 2 and index % 2 == 0:
			var sign_y := 1.0 if _noise(noise_base + index + 76) > 0.5 else -1.0
			var branch := axes.y * (spread * sign_y * 0.96) + axes.x * (spread * 0.55)
			var elbow := point + branch * 0.64 + axes.z * spread * 0.22
			var tip := elbow + branch * 0.36 + axes.z * spread * 0.32
			_wire(point, elbow, width * 0.57, width * 0.39, alpha * 0.70, _tint)
			_wire(elbow, tip, width * 0.39, 0.001, alpha * 0.46, _tint)
		previous = point
	return to
