@tool
extends "res://addons/vfx_forge/effects/magic_fx_common/barrier.gd"

var _cells: int
var _spin: float
var _deployment: float
var _collapse: float


func _configure(p: Dictionary) -> void:
	radius = Values.number(p, "radius", 1.28, 0.2, 6.0)
	height = Values.number(p, "height", 2.56, 0.4, 12.0)
	duration = Values.number(p, "duration", 3.6, 0.45, 30.0)
	primary = Values.rgba(p, "primary", Color(0.08, 0.46, 1.0))
	accent = Values.rgba(p, "accent", Color(0.6, 1.0, 1.0))
	_cells = int(Values.number(p, "cells", 12.0, 4.0, 24.0))
	_spin = Values.number(p, "orbit_turns", 0.68, -3.0, 3.0)
	_deployment = Values.number(p, "deploy_fraction", 0.17, 0.04, 0.38)
	_collapse = 1.0 - Values.number(p, "collapse_fraction", 0.20, 0.05, 0.45)


func _build() -> void:
	build_shell(false)


func _pose(t: float) -> void:
	var opening := 1.0 - pow(1.0 - clampf(t / _deployment, 0.0, 1.0), 3.0)
	var collapse := smoothstep(_collapse, 1.0, t)
	var opacity := pulse(t, _deployment * 0.64, _collapse)
	var spread := (0.08 + opening * 0.92) * (1.0 - collapse * 0.82)
	var center := height * 0.5
	shell.position.y = center
	shell.scale = Vector3(radius, center, radius) * spread
	shell.rotation.y = t * _spin * TAU * 0.32
	var scan := sin(t * TAU * 2.05 - PI * 0.5)
	shade_shell(t, opacity, float(_cells), scan)
	for orbit: int in 2:
		for panel: int in 4:
			var phase := float(orbit) * PI * 0.25 + panel * PI * 0.5
			var turn := t * _spin * TAU * (1.0 if orbit == 0 else -0.77)
			_panel(phase + turn, orbit, center, spread, opacity)


func _panel(angle: float, orbit: int, center: float, spread: float, opacity: float) -> void:
	var tilt := 0.39 if orbit == 0 else -0.59
	var spin_axis := Vector3.RIGHT if orbit == 0 else Vector3.BACK
	var rr := radius * spread * 1.065
	for i in 12:
		var a := angle + i * 0.049 - 0.294
		var b := a + 0.049
		var v1 := polar(a, 1.0, 0.0).rotated(spin_axis, tilt)
		var v2 := polar(b, 1.0, 0.0).rotated(spin_axis, tilt)
		var fade := sin(PI * (i + 0.5) / 12.0)
		var p1 := Vector3(v1.x * rr, center + v1.y * center * spread, v1.z * rr)
		var p2 := Vector3(v2.x * rr, center + v2.y * center * spread, v2.z * rr)
		band(p1, p2, v1 * radius * 0.037 * spread, v2 * radius * 0.037 * spread,
			tone(accent, opacity * fade * 0.85), tone(accent, opacity * fade * 0.85))
	var v := polar(angle + 0.32, 1.0, 0.0).rotated(spin_axis, tilt)
	var point := Vector3(v.x * rr, center + v.y * center * spread, v.z * rr)
	kite(point, Vector3.UP * center * spread * 0.105, Vector3.UP.cross(v) * rr * 0.047,
		tone(accent, opacity))
