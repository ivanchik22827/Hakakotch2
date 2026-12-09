@tool
extends "res://addons/vfx_forge/effects/nature_fx_shared/timeline.gd"

var _splash: bool = false
var _slant: float = 0.32
var _impact_strength: float = 1.0
var _ripple_count: int = 3


func setup(recipe: Dictionary) -> void:
	var params := VALUES.params(recipe)
	_splash = int(VALUES.number(params, "mode", 0, 0, 1)) == 1
	if _splash:
		configure(params, Vector3(2.4, 0.77, 1.55), [Color(0.28, 0.65, 0.88), Color(0.82, 0.97, 1.0)], 26)
	else:
		configure(params, Vector3(2.7, 3.3, 4.5), [Color(0.39, 0.65, 0.91), Color(0.81, 0.93, 1.0)], 112)
	_slant = VALUES.number(params, "slant", 0.32, -0.65, 0.65)
	_ripple_count = int(VALUES.number(params, "ripples", 3, 1, 6))
	_impact_strength = VALUES.number(params, "impact_strength", 1.0, 0.0, 2.0)


func _draw_effect() -> void:
	if _splash:
		_draw_impact()
	else:
		_draw_rain()


func _draw_rain() -> void:
	var strength := envelope(age, 0.17, 0.81)
	var drift := Vector3(_slant, 0.0, -_slant * 0.34) * height
	batch(RIBBON)
	for i in samples.size():
		var drop := samples[i]
		var phase := _rain_phase(drop)
		if phase >= 0.73:
			continue
		var fall := pow(phase / 0.73, 1.25)
		var land := _rain_ground(drop)
		var head := land - drift * (1.0 - fall) + Vector3.UP * height * (1.0 - fall)
		var tail := head + (Vector3.UP * height - drift) * lerpf(0.065, 0.155, drop.w)
		var visibility := strength * smoothstep(0.0, 0.13, phase) * lerpf(0.46, 0.96, drop.w)
		var width := lerpf(0.013, 0.034, drop.z) * sqrt(radius / 2.7)
		streak(tail, head, width * 0.52, width, fade(tint, visibility * 0.05), fade(tint.lerp(foam, 0.21 + drop.w * 0.51), visibility))
	batch(RIBBON, -1)
	for i in range(0, samples.size(), 4):
		var drop := samples[i]
		var phase := _rain_phase(drop)
		if phase < 0.73:
			continue
		var ripple_age := (phase - 0.73) / 0.27
		var ripple_radius := lerpf(0.05, 0.27, ripple_age) * sqrt(radius / 2.7)
		ring(_rain_ground(drop), ripple_radius, 0.012, fade(tint.lerp(foam, 0.47),
			envelope(ripple_age, 0.19, 0.39) * strength * _impact_strength * 0.52), drop.z * TAU, 0.92)


func _rain_phase(drop: Vector4) -> float:
	return fposmod(age * duration * lerpf(1.18, 2.30, drop.z) + drop.w, 1.0)


func _rain_ground(drop: Vector4) -> Vector3:
	return planar(drop.x * TAU) * sqrt(drop.y) * radius * 0.85 + Vector3.UP * 0.016


func _draw_impact() -> void:
	batch(RIBBON, -1)
	for i in _ripple_count:
		var ripple_age := (age - i * 0.075) / (0.98 - i * 0.075)
		if ripple_age <= 0.0:
			continue
		var size := radius * (0.07 + pow(ripple_age, 0.74) * (0.90 - i * 0.092))
		var width := radius * lerpf(0.023, 0.008, ripple_age)
		var strength := envelope(ripple_age, 0.07, 0.40) * pow(0.79, i)
		var center := Vector3(0.014 * i, 0.018 + 0.002 * i, -0.018 * i)
		ring(center, size, width, fade(tint.lerp(foam, 0.55), strength), i * 2.33, 0.97, 0.017)
		ring(center, size - width * 1.17, width * 1.9, fade(tint, strength * 0.32), i * 2.33 + 0.39, 0.82, 0.022)
	batch(RIBBON)
	var crown := age / 0.33
	if crown < 1.0:
		var crown_height := sin(PI * crown) * height * _impact_strength * 0.37
		for i in 14:
			var angle := float(i) / 14.0 * TAU
			var axis := planar(angle)
			var foot := axis * radius * (0.036 + crown * 0.14) + Vector3.UP * 0.025
			var tip := foot + planar(angle + 0.18) * radius * crown * 0.093
			tip.y += crown_height * (0.78 + 0.22 * sin(i * 3.7))
			var strength := envelope(crown, 0.10, 0.60)
			streak(foot, tip, radius * 0.025, radius * 0.007, fade(tint, strength * 0.43), fade(foam, strength))
	batch(DROPLET, 1)
	for drop in samples:
		var toss := (age - drop.w * 0.07) / lerpf(0.31, 0.55, drop.y)
		if toss <= 0.0 or toss >= 1.0:
			continue
		var point := planar(drop.x * TAU) * radius * (0.035 + toss * lerpf(0.16, 0.52, drop.z))
		point.y = 0.021 + 4.0 * toss * (1.0 - toss) * height * lerpf(0.30, 1.0, drop.y) * _impact_strength
		var bead := radius * lerpf(0.009, 0.027, drop.w)
		billboard(point, bead, bead * 1.66, fade(foam, envelope(toss, 0.09, 0.76) * _impact_strength))
