@tool
extends "res://addons/vfx_forge/effects/nature_fx_shared/timeline.gd"

const BUBBLE := preload("res://addons/vfx_forge/effects/nature_fx_water/bubble.gdshader")

var _bubbles: bool = false
var _spread: float = 0.82
var _oscillation: float = 0.55
var _pop: float = 0.45


func setup(recipe: Dictionary) -> void:
	var params := VALUES.params(recipe)
	_bubbles = int(VALUES.number(params, "mode", 0, 0, 1)) == 1
	if _bubbles:
		configure(params, Vector3(1.32, 3.08, 4.6), [Color(0.30, 0.91, 0.78), Color(0.88, 1.0, 0.98)], 46)
	else:
		configure(params, Vector3(2.1, 2.95, 2.08), [Color(0.11, 0.62, 0.82), Color(0.84, 0.98, 1.0)], 50)
	_spread = VALUES.number(params, "spread", 0.82, 0.25, 1.25)
	_oscillation = VALUES.number(params, "oscillation", 0.55, 0.0, 1.0)
	_pop = VALUES.number(params, "pop", 0.45, 0.0, 1.0)


func _draw_effect() -> void:
	if _bubbles:
		_draw_bubbles()
	else:
		_draw_jet()


func _draw_jet() -> void:
	batch(RIBBON)
	for i in 8:
		var t := (age - i * 0.009) / lerpf(0.43, 0.61, float(i) / 7.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var axis := planar(float(i) * TAU / 8.0)
		var growth := sin(pow(t, 0.76) * PI)
		var width_direction := axis.cross(Vector3.UP)
		for step in 17:
			var low := float(step) / 17.0
			var high := float(step + 1) / 17.0
			var a := _sheet_point(axis, low, t, growth, i)
			var b := _sheet_point(axis, high, t, growth, i)
			var wa := radius * lerpf(0.080, 0.004, low) * (0.43 + growth * 0.57)
			var wb := radius * lerpf(0.080, 0.004, high) * (0.43 + growth * 0.57)
			var strength := envelope(t, 0.14, 0.65) * (0.55 + 0.45 * pow(sin(float(i) * 7.1), 2.0))
			quad(a - width_direction * wa, a + width_direction * wa, b + width_direction * wb, b - width_direction * wb,
				fade(tint.lerp(foam, low), strength * (0.51 + low * 0.40)),
				fade(tint.lerp(foam, high), strength * (0.51 + high * 0.40)))
	batch(DROPLET, 1)
	for drop in samples:
		var t := (age - lerpf(0.035, 0.22, drop.w)) / lerpf(0.46, 0.75, drop.y)
		if t <= 0.0 or t >= 1.0:
			continue
		var point := planar(drop.x * TAU) * radius * _spread * (0.04 + t * lerpf(0.17, 0.94, drop.z))
		point.y = 0.03 + pow(maxf(4.0 * t * (1.0 - t), 0.0), 1.3) * height * lerpf(0.36, 1.0, drop.y)
		var size := radius * lerpf(0.012, 0.034, drop.z)
		billboard(point, size, size * (1.2 + absf(0.5 - t) * 2.9), fade(tint.lerp(foam, drop.y), envelope(t, 0.12, 0.77)))
	batch(RIBBON, -1)
	for i in 3:
		var t := (age - 0.50 - i * 0.092) / 0.31
		if t <= 0.0 or t >= 1.0:
			continue
		var center := planar(i * 2.39) * radius * (0.22 + 0.13 * i) * _spread
		center.y = 0.019
		ring(center, radius * (0.055 + 0.25 * t), radius * 0.012,
			fade(tint.lerp(foam, 0.35), envelope(t, 0.13, 0.43) * 0.56), i * 3.1, 0.87, 0.034)


func _sheet_point(axis: Vector3, s: float, t: float, growth: float, strand: int) -> Vector3:
	var curl := 0.055 + s * s * (0.24 + t * 0.67)
	var point := axis * radius * _spread * curl
	point += axis.cross(Vector3.UP) * sin(s * 4.0 + strand) * s * _oscillation * 0.18 * radius
	point.y = 0.04 + height * growth * sin(s * 1.73) * (0.68 + 0.22 * sin(strand * 6.32 + 1.7 * strand))
	return point


func _draw_bubbles() -> void:
	batch(BUBBLE)
	for drop in samples:
		var t := _rise_age(drop)
		if t <= 0.0 or t >= 0.91:
			continue
		var point := _bubble_point(drop, t)
		var size := radius * lerpf(0.035, 0.186, pow(drop.y, 2.0)) * lerpf(0.61, 1.0, smoothstep(0.0, 0.72, t))
		var wobble := sin(t * 13.0 + drop.x * TAU) * _oscillation
		var bursts := drop.w < _pop
		var release := 0.89 if bursts else 0.58
		var alpha := envelope(t / 0.91, 0.13, release)
		var color := tint.lerp(foam, drop.z * 0.35)
		billboard(point, size * (1.0 + 0.17 * wobble), size * (1.0 - 0.20 * wobble), fade(color, alpha))
	batch(DROPLET, 1)
	for drop in samples:
		var pop_age := (_rise_age(drop) - 0.89) / 0.21
		if drop.w >= _pop or pop_age <= 0.0 or pop_age >= 1.0:
			continue
		var center := _bubble_point(drop, 0.91)
		for i in 5:
			var axis := planar(float(i) / 5.0 * TAU + drop.x)
			var point := center + axis * radius * (0.036 + pop_age * (0.18 + 0.09 * drop.y))
			point.y += radius * (0.21 * pop_age - 0.37 * pop_age * pop_age)
			var size := radius * 0.015 * (1.0 - pop_age * 0.67)
			billboard(point, size, size * 1.27, fade(foam, envelope(pop_age, 0.13, 0.31) * 0.79))


func _rise_age(drop: Vector4) -> float:
	return (age - drop.x * 0.48) / lerpf(0.29, 0.46, drop.z)


func _bubble_point(drop: Vector4, t: float) -> Vector3:
	var axis := planar(drop.z * TAU + sin(t * 5.0 + drop.y * TAU) * _oscillation)
	var point := axis * radius * sqrt(drop.w) * (0.18 + t * 0.71) * _spread
	point.x += sin(t * 7.4 + drop.y * TAU) * radius * _oscillation * 0.22
	point.y = 0.06 + height * pow(t, 1.19) * lerpf(0.67, 1.0, drop.y)
	return point
