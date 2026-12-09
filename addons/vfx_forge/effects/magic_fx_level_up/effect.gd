@tool
extends "res://addons/vfx_forge/effects/magic_fx_common/timeline.gd"

var _turns: float
var _strands: int
var _burst: int
var _crown_time: float


func _configure(p: Dictionary) -> void:
	radius = Values.number(p, "radius", 1.55, 0.4, 8.0)
	height = Values.number(p, "height", 3.85, 0.8, 14.0)
	duration = Values.number(p, "duration", 2.26, 0.45, 12.0)
	primary = Values.rgba(p, "primary", Color(1.0, 0.61, 0.12))
	accent = Values.rgba(p, "accent", Color(1.0, 1.0, 0.79))
	_turns = Values.number(p, "spiral_turns", 1.72, 0.55, 3.0)
	_strands = int(Values.number(p, "strands", 2.0, 1.0, 3.0))
	_burst = int(Values.number(p, "burst_points", 22.0, 6.0, 42.0))
	_crown_time = Values.number(p, "crown_fraction", 0.69, 0.52, 0.82)


func _pose(t: float) -> void:
	var surge := clampf(t / _crown_time, 0.0, 1.0)
	var climb := lerpf(surge, smoothstep(0.0, 1.0, surge), 0.72)
	var tail_end := maxf(0.0, climb - 0.61 * pulse(t, 0.15, _crown_time - 0.10))
	var live := pulse(t, 0.13, _crown_time)
	for strand in _strands:
		_spiral(climb, tail_end, t, float(strand) / _strands, live)
	var launch := clampf(t * 3.4, 0.0, 1.0)
	arc(radius * lerpf(0.28, 1.2, launch), 0.032, 0.0, TAU,
		radius * lerpf(0.11, 0.018, launch), tone(primary, pulse(launch, 0.2, 0.38)))
	var peak := clampf((t - _crown_time + 0.055) / (1.055 - _crown_time), 0.0, 1.0)
	_crown(peak)


func _spiral(head: float, tail: float, t: float, offset: float, live: float) -> void:
	if head - tail < 0.001:
		return
	var spin := t * 0.25 + offset
	for i in 45:
		var s1 := float(i) / 45.0
		var s2 := float(i + 1) / 45.0
		var h1 := lerpf(tail, head, s1)
		var h2 := lerpf(tail, head, s2)
		var a1 := TAU * (spin + h1 * _turns)
		var a2 := TAU * (spin + h2 * _turns)
		var p1 := polar(a1, radius * lerpf(0.92, 0.47, h1), height * h1)
		var p2 := polar(a2, radius * lerpf(0.92, 0.47, h2), height * h2)
		var tint := primary.lerp(accent, s2 * s2)
		var width := radius * 0.118 * smoothstep(0.0, 0.93, s2)
		var weight := live * smoothstep(0.0, 0.72, s2)
		band(p1, p2, Vector3.UP * width, Vector3.UP * width, tone(tint, weight), tone(tint, weight))
		var echo := Vector3.UP * radius * 0.10
		band(p1 - echo, p2 - echo, Vector3.UP * width * 0.46, Vector3.UP * width * 0.46,
			tone(primary, weight * 0.33), tone(primary, weight * 0.33))
	var tip_angle := TAU * (spin + head * _turns)
	var tip := polar(tip_angle, radius * lerpf(0.92, 0.47, head), height * head)
	kite(tip, Vector3.UP * radius * 0.14, polar(tip_angle + PI * 0.5, radius * 0.16, 0.0), tone(accent, live))


func _crown(p: float) -> void:
	var bloom := pulse(p, 0.12, 0.43)
	var spread := 1.0 - pow(1.0 - p, 2.0)
	arc(radius * (0.19 + spread * 0.71), height * (0.97 + 0.05 * p), 0.0, TAU,
		radius * (0.057 - spread * 0.045), tone(accent, bloom * 0.87))
	for i in _burst:
		var angle := TAU * float(i) / _burst
		var altitude := height * (0.94 + (0.18 + 0.045 * (i % 4)) * p - 0.20 * p * p)
		var center := polar(angle, radius * (0.26 + spread * (0.60 + 0.105 * (i % 4))), altitude)
		var outward := polar(angle, radius * 0.17, height * (0.027 + 0.028 * (i % 3)))
		var crosswise := polar(angle + PI * 0.5, radius * 0.036, 0.0)
		kite(center, outward * (1.2 - 0.65 * p), crosswise, tone(accent if i % 3 != 0 else primary, bloom))
