@tool
extends "res://addons/vfx_forge/effects/combat_fx_shared/effect_base.gd"

const TINT := Color(1.0, 0.42, 0.10)

var _slash := false
var _radius := 2.15
var _height := 1.35
var _normal := Vector3.UP
var _sweep := 215.0
var _heading := -21.0
var _tilt := 0.64
var _debris := 22
var _seed := 41


func _init() -> void:
	_configure({})


func _configure(values: Dictionary) -> void:
	_slash = Values.number(values, "mode", 0, 0, 1) >= 0.5
	_radius = Values.number(values, "radius", 2.15, 0.4, 8.0)
	_height = Values.number(values, "height", 1.35, 0.2, 4.0)
	_normal = Values.vector(values, "surface_normal", Vector3.UP).normalized()
	if _normal == Vector3.ZERO:
		_normal = Vector3.UP
	_sweep = Values.number(values, "sweep_degrees", 215.0, 60.0, 290.0)
	_heading = Values.number(values, "heading_degrees", -21.0, -180.0, 180.0)
	_tilt = Values.number(values, "tilt", 0.64, 0.0, 1.0)
	_debris = roundi(Values.number(values, "particles", 22, 0, 42))
	_seed = roundi(Values.number(values, "seed", 41, 0, 4096))
	_tint = Values.rgba(values, "color", TINT)
	_duration = Values.number(values, "duration", 0.95, 0.27, 3.0)


func _draw(_seconds: float, age: float) -> void:
	if _slash:
		_draw_slash(age)
	else:
		_draw_impact(age)


func _draw_impact(age: float) -> void:
	var axes := _axes(_normal)
	var ground := _normal * 0.018
	var soot := Color(0.30, 0.20, 0.17, _tint.a).lerp(_tint, 0.15)
	var dust := Color(0.32, 0.26, 0.24, _tint.a).lerp(_tint, 0.22)
	_disc(ground, axes.x * _radius * 0.54, axes.y * _radius * 0.54, soot, 0.88 * sin(pow(age, 0.26) * PI))
	for index in _debris:
		var key := _seed * 97 + index * 19
		var angle := index * 2.39996 + _noise(key) * 0.37
		var radial := axes.x * cos(angle) + axes.y * sin(angle)
		var tangent := _normal.cross(radial)
		var speed := 0.30 + _noise(key + 1) * 0.77
		var landed := 0.44 + _noise(key + 3) * 0.33
		var travel := minf(age / landed, 1.0)
		var lift := sin(travel * PI) * _height * (0.36 + _noise(key + 2) * 0.82)
		var at := ground + radial * _radius * (0.13 + speed * travel) + _normal * lift
		var chip := _radius * (0.028 + _noise(key + 4) * 0.052)
		var roll := index + travel * (3.0 + _noise(key + 5) * 8.0)
		var left := (tangent * cos(roll) + _normal * sin(roll)) * chip
		var right := (tangent * -sin(roll) + _normal * cos(roll)) * chip
		var visibility := (1.0 - smoothstep(0.66, 1.0, age)) * smoothstep(0.015, 0.09, age)
		var top := at + right
		var front := at + radial * chip * 1.28
		var dark := _rgba(soot.darkened(0.27), visibility)
		var bright := _rgba(_tint.lerp(soot, 0.63), visibility)
		_triangle(top, at - left, front, bright, dark, dark)
		_triangle(top, front, at + left, bright, dark, bright)
		_triangle(at - right, at + left, front, dark, bright, dark)
		if index % 2 == 0:
			var cloud_age := (age - 0.047) / (0.73 + _noise(key + 6) * 0.26)
			if cloud_age > 0.0 and cloud_age < 1.0:
				var spread := sqrt(cloud_age) * speed
				var center := ground + radial * _radius * (0.19 + spread) + _normal * cloud_age * _height * 0.31
				var view := _axes(_facing)
				var size := _radius * (0.10 + cloud_age * 0.21)
				_disc(center, view.x * size * 1.47, view.y * size * 0.66, dust,
					sin(pow(cloud_age, 0.6) * PI) * 0.57)
	_flush(_ink)

	var compression := 1.0 - pow(1.0 - age, 3.9)
	var flash := 1.0 - smoothstep(0.0, 0.26, age)
	_flare(ground + _normal * _height * 0.14, _radius * (0.53 + age * 0.21), flash, _tint)
	_disc(ground + _normal * _height * 0.21, axes.x * _radius * 0.60, _normal * _height * 0.83, _tint, flash * 0.62)
	_ring(ground, axes, _radius * (0.09 + compression * 0.97), _radius * lerpf(0.075, 0.025, age),
		_tint, 0.86 * (1.0 - smoothstep(0.09, 0.65, age)), 0.012)
	_ring(ground, axes, _radius * (0.06 + compression * 0.74), _radius * 0.063,
		_tint, 0.37 * (1.0 - smoothstep(0.03, 0.56, age)))
	for index in 8:
		var angle := index * TAU / 8.0 + _noise(index + _seed) * 0.46
		var ray := axes.x * cos(angle) + axes.y * sin(angle)
		var side := _normal.cross(ray)
		var distance := _radius * (0.44 + _noise(index + 19 + _seed) * 0.37) * compression
		var joint := ground + ray * distance * 0.50 + side * distance * 0.17
		var fade := 1.0 - smoothstep(0.19, 0.91, age)
		_along(ground + ray * distance * 0.14, joint, _radius * 0.032, _radius * 0.018, _tint, fade * 0.72, fade * 0.82)
		_along(joint, ground + ray * distance, _radius * 0.018, 0.0, _tint, fade * 0.82, 0.0)
		var tip := ground + ray * distance * 0.71 + _normal * _height * (0.22 + sin(age * PI) * 0.53)
		_along(tip, ground + ray * distance * 0.34, _radius * 0.014, 0.0, _core(_tint), flash * 0.72, 0.0)


func _draw_slash(age: float) -> void:
	var floor_frame := _axes(_normal)
	var heading := deg_to_rad(_heading)
	var diam := floor_frame.x * cos(heading) + floor_frame.y * sin(heading)
	var depth := _normal.cross(diam)
	var rise := depth.lerp(_normal, _tilt).normalized()
	var center := _normal * (_height * 0.66)
	var head := minf(pow(age / 0.55, 0.62), 1.0)
	var expiry := smoothstep(0.43, 1.0, age)
	_crescent(center, diam, rise, head, expiry, 1.0, 1.0 - expiry)
	if age > 0.065:
		_crescent(center - depth * _radius * 0.08, diam, rise, maxf(0.0, head - 0.14),
			minf(1.0, expiry * 1.13), 0.82, (1.0 - expiry) * 0.46)
	var apex := _slash_ray(diam, rise, head)
	var flash := smoothstep(0.025, 0.13, age) * (1.0 - smoothstep(0.35, 0.65, age))
	_flare(center + apex * _radius, _radius * 0.19, flash, _tint)
	for index in _debris:
		var key := _seed * 67 + index * 9
		var step := 0.27 + _noise(key) * 0.71
		var born := pow(step, 1.0 / 0.62) * 0.55
		var life := (age - born) / (0.27 + _noise(key + 1) * 0.19)
		if life <= 0.0 or life >= 1.0:
			continue
		var ray := _slash_ray(diam, rise, step)
		var tangent := (_slash_ray(diam, rise, step + 0.02) - ray).normalized()
		var spark := center + ray * _radius + tangent * _radius * life * (0.18 + _noise(key + 2) * 0.33)
		spark += ray * _radius * life * 0.17 - _normal * (_height * life * life * 0.28)
		_along(spark, spark - tangent * _radius * (0.055 + _noise(key + 3) * 0.11), _radius * 0.013,
			0.0, _core(_tint), sin(pow(life, 0.55) * PI), 0.0)


func _slash_ray(diam: Vector3, rise: Vector3, f: float) -> Vector3:
	var angle := deg_to_rad(104.0 - _sweep * 0.5 + _sweep * f)
	return diam * cos(angle) + rise * sin(angle) * 0.72


func _crescent(center: Vector3, diam: Vector3, rise: Vector3, head: float, expiry: float, scale: float, alpha: float) -> void:
	var tail := clampf(head - 0.72 + expiry * 0.70, 0.0, head)
	if head <= tail or alpha < 0.006:
		return
	for index in 36:
		var a := index / 36.0
		var b := (index + 1) / 36.0
		var fa := lerpf(tail, head, a)
		var fb := lerpf(tail, head, b)
		var ray_a := _slash_ray(diam, rise, fa)
		var ray_b := _slash_ray(diam, rise, fb)
		var outer_a := center + ray_a * _radius * (scale + 0.06 * fa)
		var outer_b := center + ray_b * _radius * (scale + 0.06 * fb)
		var cut_a := pow(sin(a * PI), 0.75) * (0.89 + 0.11 * sin(fa * 51.0))
		var cut_b := pow(sin(b * PI), 0.75) * (0.89 + 0.11 * sin(fb * 51.0))
		var fill_a := outer_a - ray_a * _radius * cut_a * (0.34 if scale > 0.9 else 0.18)
		var fill_b := outer_b - ray_b * _radius * cut_b * (0.34 if scale > 0.9 else 0.18)
		var edge := _rgba(_tint, 0.0)
		var ca := _rgba(_tint, cut_a * alpha * 0.92)
		var cb := _rgba(_tint, cut_b * alpha * 0.92)
		_quad(fill_a, fill_b, outer_b, outer_a, edge, edge, cb, ca)
		_along(outer_a, outer_b, _radius * cut_a * 0.032, _radius * cut_b * 0.032, _core(_tint), cut_a * alpha, cut_b * alpha)
		_along(outer_a, outer_b, _radius * cut_a * 0.14, _radius * cut_b * 0.14, _tint, cut_a * alpha * 0.42, cut_b * alpha * 0.42)
