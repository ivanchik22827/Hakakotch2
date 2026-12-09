@tool
extends "res://addons/vfx_forge/effects/magic_fx_common/timeline.gd"

var _motes: int
var _lift_cycles: float
var _sway: float
var _breaths: int


func _configure(p: Dictionary) -> void:
	radius = Values.number(p, "radius", 1.45, 0.25, 7.0)
	height = Values.number(p, "height", 3.0, 0.5, 10.0)
	duration = Values.number(p, "duration", 3.2, 0.5, 16.0)
	primary = Values.rgba(p, "primary", Color(0.24, 0.95, 0.44))
	accent = Values.rgba(p, "accent", Color(1.0, 0.95, 0.50))
	_motes = int(Values.number(p, "mote_count", 24.0, 6.0, 48.0))
	_lift_cycles = Values.number(p, "lift_cycles", 1.3, 0.5, 4.0)
	_sway = Values.number(p, "sway", 0.38, 0.0, 0.8)
	_breaths = int(Values.number(p, "breath_count", 3.0, 1.0, 5.0))


func _pose(t: float) -> void:
	var life := pulse(t, 0.13, 0.77)
	for j in _breaths:
		var phase := clampf((t - 0.65 * float(j) / _breaths) * 2.5, 0.0, 1.0)
		arc(radius * lerpf(0.30, 1.0, phase), 0.035, phase * 0.6, TAU, radius * 0.069,
			tone(primary, pulse(phase, 0.16, 0.43) * life * 0.83))
	for i in _motes:
		var offset := float(i) / _motes
		var climb := fposmod(t * _lift_cycles + offset, 1.0)
		var angle := i * 2.399963 + sin(t * TAU + i) * _sway
		var size := radius * (0.085 + 0.010 * (i % 6))
		var flare := pulse(climb, 0.26, 0.69) * life
		var width := radius * (0.34 + 0.065 * (i % 7)) * (1.0 + _sway * sin(climb * PI))
		var point := polar(angle, width, height * (0.07 + 0.93 * pow(climb, 0.78)))
		var side := polar(angle + PI * 0.5, size, 0.0)
		var tint := primary.lerp(accent, climb * 0.8 + float(i % 2) * 0.2)
		if i % 4 == 0:
			_cross(point, side, size, tone(tint, flare))
		else:
			var rise := Vector3.UP * size * 1.7 + side * cos(climb * TAU)
			kite(point, rise, side * 0.76, tone(tint, flare * 0.86))
			kite(point - rise * 1.3, rise * 0.82, side * 0.36, tone(primary, flare * 0.28))


func _cross(point: Vector3, side: Vector3, size: float, color: Color) -> void:
	kite(point, Vector3.UP * size * 1.55, side * 0.45, color)
	kite(point, side * 1.45, Vector3.UP * size * 0.44, color)
	var crossed_side := side.rotated(Vector3.UP, PI * 0.5)
	kite(point, Vector3.UP * size * 1.55, crossed_side * 0.35, color)
	kite(point, crossed_side * 1.45, Vector3.UP * size * 0.44, color)
