@tool
extends "res://addons/vfx_forge/effects/magic_fx_common/timeline.gd"

var _runes: int
var _drop_fraction: float
var _turns: float
var _seal: float


func _configure(p: Dictionary) -> void:
	radius = Values.number(p, "radius", 1.64, 0.4, 8.0)
	height = Values.number(p, "height", 3.15, 0.7, 12.0)
	duration = Values.number(p, "duration", 2.78, 0.6, 16.0)
	primary = Values.rgba(p, "primary", Color(0.63, 0.15, 1.0))
	accent = Values.rgba(p, "accent", Color(1.0, 0.39, 0.68))
	_runes = int(Values.number(p, "rune_count", 9.0, 4.0, 18.0))
	_drop_fraction = Values.number(p, "drop_fraction", 0.42, 0.21, 0.59)
	_turns = Values.number(p, "rotation_turns", -0.18, -1.5, 1.5)
	_seal = Values.number(p, "seal_strength", 0.86, 0.0, 1.0)


func _pose(t: float) -> void:
	var ring := pulse(t, 0.13, 0.39) * (1.0 - 0.62 * smoothstep(0.34, 0.52, t))
	for tooth in 8:
		arc(radius * 0.91, height * 0.94, tooth * TAU / 8.0 - t * 1.2, 0.60,
			radius * 0.032, tone(primary, ring))
	var impacts := 0.0
	for i in _runes:
		var phase := clampf((t - 0.045 - float(i) / _runes * 0.35) / _drop_fraction, 0.0, 1.0)
		var fall := pow(phase, 1.92)
		var angle := TAU * (float(i) / _runes + _turns * fall)
		var center := polar(angle, radius * lerpf(0.91, 0.57, fall), lerpf(height * 0.84, 0.11, fall))
		var strength := pulse(phase, 0.18, 0.89)
		_rune(center, angle, radius * lerpf(0.206, 0.115, fall), i % 3, strength)
		kite(center + Vector3.UP * height * 0.115, Vector3.UP * height * (0.05 + fall * 0.10),
			polar(angle + PI * 0.5, radius * 0.050, 0.0), tone(primary, strength * 0.39))
		var impact := exp(-pow((phase - 0.94) * 24.0, 2.0)) * (1.0 - smoothstep(0.97, 1.0, phase))
		impacts = maxf(impacts, impact)
		arc(radius * 0.67, 0.044, angle - 0.34, 0.68, radius * 0.042, tone(accent, impact))
	var seal_alpha := _seal * pulse(t, 0.58, 0.79)
	for i in 6:
		var angle := TAU * i / 6.0
		stroke(polar(angle, radius * 0.79, 0.035), polar(angle + TAU / 3.0, radius * 0.79, 0.035),
			Vector3.UP, radius * 0.023, tone(primary, seal_alpha + impacts * 0.14))
	arc(radius * 0.96, 0.036, 0.0, TAU, radius * 0.016, tone(accent, seal_alpha * 0.54))


func _rune(center: Vector3, angle: float, size: float, shape: int, strength: float) -> void:
	var sideways := polar(angle + PI * 0.5, size, 0.0)
	var normal := polar(angle, 1.0, 0.0)
	var up := Vector3.UP * size
	var top := center + up * 1.16
	var bottom := center - up * 1.16
	var left := center - sideways
	var right := center + sideways
	var tint := tone(accent, strength * 0.9)
	var weight := size * 0.21
	match shape:
		0:
			stroke(top, left, normal, weight, tint)
			stroke(left, bottom, normal, weight, tint)
			stroke(bottom, right, normal, weight, tint)
			stroke(right, top, normal, weight, tint)
			stroke(top, bottom, normal, weight * 0.65, tone(primary, strength))
		1:
			stroke(top, bottom, normal, weight, tint)
			stroke(left + up * 0.77, bottom + up * 0.73, normal, weight, tint)
			stroke(right + up * 0.77, bottom + up * 0.73, normal, weight, tint)
			stroke(left - up * 0.63, right - up * 0.63, normal, weight, tint)
		2:
			stroke(left + up, top - up * 0.35, normal, weight, tint)
			stroke(right + up, top - up * 0.35, normal, weight, tint)
			stroke(top - up * 0.35, bottom, normal, weight, tint)
			stroke(left - up * 0.77, right - up * 0.77, normal, weight, tint)
