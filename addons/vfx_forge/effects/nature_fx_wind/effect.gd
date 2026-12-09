@tool
extends "res://addons/vfx_forge/effects/nature_fx_shared/timeline.gd"

const DUST := preload("res://addons/vfx_forge/effects/nature_fx_wind/dust.gdshader")
const LEAF := preload("res://addons/vfx_forge/effects/nature_fx_wind/leaf.gdshader")

var _sandstorm: bool = false
var _heading: float = 0.0
var _turns: float = 1.75
var _gust: float = 0.78
var _dust_density: float = 0.72


func setup(recipe: Dictionary) -> void:
	var params := VALUES.params(recipe)
	_sandstorm = int(VALUES.number(params, "mode", 0, 0, 1)) == 1
	if _sandstorm:
		configure(params, Vector3(3.8, 0.77, 5.2), [Color(0.69, 0.40, 0.20), Color(0.98, 0.73, 0.42)], 92)
	else:
		configure(params, Vector3(1.88, 3.18, 3.65), [Color(0.40, 0.78, 0.68), Color(0.85, 0.98, 0.81)], 42)
	_heading = deg_to_rad(VALUES.number(params, "heading", 0.0, -180.0, 180.0))
	_turns = VALUES.number(params, "turns", 1.75, 0.75, 3.0)
	_gust = VALUES.number(params, "gust", 0.78, 0.0, 1.0)
	_dust_density = VALUES.number(params, "dust_density", 0.72, 0.0, 1.0)


func _draw_effect() -> void:
	if _sandstorm:
		_draw_sandstorm()
	else:
		_draw_vortex()


func _draw_vortex() -> void:
	batch(RIBBON)
	for arm in 5:
		var t := (age - arm * 0.034) / 0.84
		if t <= 0.0 or t >= 1.0:
			continue
		var crest := lerpf(0.10, 1.22, pow(t, 0.87))
		var tail := maxf(0.0, crest - (0.30 + _gust * 0.20))
		for i in 34:
			var a := float(i) / 34.0
			var b := float(i + 1) / 34.0
			var along_a := lerpf(tail, minf(crest, 1.0), a)
			var along_b := lerpf(tail, minf(crest, 1.0), b)
			var angle := arm * TAU / 5.0 + t * 2.1
			var point_a := _vortex_point(along_a, angle, 1.0)
			var point_b := _vortex_point(along_b, angle, 1.0)
			var alpha := envelope(t, 0.13, 0.60) * (0.80 - arm * 0.07)
			var wind_color := tint.lerp(foam, 0.35 + float(arm % 3) * 0.18)
			var width := radius * (0.018 + 0.014 * float(arm % 3))
			streak(point_a, point_b, width * sin(a * PI), width * sin(b * PI),
				fade(wind_color, alpha * sin(a * PI)), fade(wind_color, alpha * sin(b * PI)))
	batch(LEAF, 1)
	for leaf in samples:
		var life := (age - leaf.x * 0.35) / lerpf(0.31, 0.62, leaf.w)
		if life <= 0.0 or life >= 1.0:
			continue
		var angle := leaf.y * TAU + life * (1.0 + 2.5 * _gust)
		var point := _vortex_point(life * lerpf(0.75, 1.0, leaf.z), angle, lerpf(0.63, 1.18, leaf.w))
		var forward := (planar(angle + PI * 0.5) + Vector3.UP * 0.50).normalized()
		var lean := sin(life * 22.0 + leaf.z * TAU)
		var across := forward.cross(Vector3.UP).lerp(Vector3.UP, absf(lean)) * signf(lean)
		var size := radius * lerpf(0.026, 0.060, leaf.y)
		var color := fade(tint.lerp(foam, leaf.w * 0.74), envelope(life, 0.10, 0.63))
		quad(point - across * size - forward * size, point + across * size - forward * size,
			point + across * size + forward * size, point - across * size + forward * size, color, color)


func _vortex_point(s: float, angle: float, scale_factor: float) -> Vector3:
	var axis := planar(_heading)
	var orbit := radius * (0.16 + 0.57 * pow(s, 0.72)) * scale_factor
	return axis * radius * s * s * 0.39 + planar(angle + s * _turns * TAU + _heading) * orbit + Vector3.UP * (0.04 + s * height)


func _draw_sandstorm() -> void:
	var direction := planar(_heading)
	var lateral := direction.cross(Vector3.UP)
	var activity := envelope(age, 0.17, 0.74)
	batch(DUST, -1).set_shader_parameter("effect_time", age * duration)
	for i in range(0, samples.size(), 3):
		var grain := samples[i]
		var t := _sand_phase(grain)
		var strength := envelope(t, 0.18, 0.62) * activity * _dust_density
		var point := _sand_point(grain, t, direction, lateral)
		var depth := height * lerpf(0.43, 0.76, grain.w)
		var width := radius * lerpf(0.22, 0.48, grain.z)
		billboard(point, width, depth, fade(tint.lerp(foam, grain.z * 0.45), strength * lerpf(0.36, 0.83, grain.y)))
	batch(RIBBON, 0)
	for grain in samples:
		var t := _sand_phase(grain)
		var strength := envelope(t, 0.10, 0.67) * activity
		var head := _sand_point(grain, t, direction, lateral)
		head.y *= 0.27 + 0.64 * grain.z
		var tail := head - direction * radius * lerpf(0.027, 0.17 + _gust * 0.08, grain.z)
		tail.y = maxf(0.019, head.y * 0.6)
		var width := radius * lerpf(0.0021, 0.008, grain.x)
		streak(tail, head, width * 0.6, width, fade(tint, strength * 0.07), fade(tint.lerp(foam, grain.y), strength * 0.87))


func _sand_phase(grain: Vector4) -> float:
	return fposmod(age * duration * lerpf(0.49, 0.85, grain.w) * (0.64 + _gust * 0.51) + grain.x, 1.0)


func _sand_point(grain: Vector4, t: float, direction: Vector3, lateral: Vector3) -> Vector3:
	var across := (grain.y - 0.5) * 1.23 + sin(t * 6.5 + grain.z * TAU) * (0.07 + _gust * 0.11)
	var point := direction * radius * lerpf(-0.92, 0.92, t) + lateral * radius * across
	var crest := pow(maxf(sin(PI * t), 0.0), 1.4)
	point.y = 0.05 + height * crest * lerpf(0.10, 0.83, grain.w) * (0.76 + 0.24 * sin(t * TAU + grain.x * 9.0))
	return point
