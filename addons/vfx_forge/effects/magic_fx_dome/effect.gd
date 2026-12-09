@tool
extends "res://addons/vfx_forge/effects/magic_fx_common/barrier.gd"

var _rays: int
var _burst: float
var _travel: float


func _configure(p: Dictionary) -> void:
	radius = Values.number(p, "radius", 2.55, 0.35, 12.0)
	height = Values.number(p, "height", 1.62, 0.25, 8.0)
	duration = Values.number(p, "duration", 1.48, 0.3, 8.0)
	primary = Values.rgba(p, "primary", Color(0.12, 0.87, 0.72))
	accent = Values.rgba(p, "accent", Color(0.90, 1.0, 0.63))
	_rays = int(Values.number(p, "ray_count", 18.0, 6.0, 32.0))
	_burst = Values.number(p, "impact_fraction", 0.27, 0.12, 0.55)
	_travel = Values.number(p, "ground_reach", 1.35, 0.85, 1.6)


func _build() -> void:
	build_shell(true)


func _pose(t: float) -> void:
	var build := smoothstep(0.0, _burst * 0.63, t)
	var sweep := smoothstep(_burst * 0.14, _burst + 0.40, t)
	var spread := lerpf(0.18, 1.0, 1.0 - pow(1.0 - build, 2.0))
	var dome_opacity := pulse(t, _burst * 0.24, _burst + 0.27)
	shell.scale = Vector3(radius, height * lerpf(0.14, 1.0, build), radius) * spread
	shade_shell(t, dome_opacity, 15.0, lerpf(1.08, -0.17, sweep))
	var belt := radius * spread
	arc(belt, 0.035, 0.0, TAU, radius * 0.041, tone(accent, dome_opacity * 0.8))
	var release := clampf((t - _burst) / (1.0 - _burst), 0.0, 1.0)
	var ripple := pulse(release, 0.11, 0.49)
	var outer := radius * lerpf(0.46, _travel, 1.0 - pow(1.0 - release, 2.0))
	for ray in _rays:
		var angle := TAU * ray / _rays
		var arc_width := TAU / _rays * lerpf(0.85, 0.29, release)
		arc(outer, 0.024, angle, arc_width, radius * lerpf(0.036, 0.009, release),
			tone(primary, ripple))
		var stagger := clampf(release * 1.28 - float(ray % 4) * 0.092, 0.0, 1.0)
		var distance := radius * lerpf(0.68, _travel, stagger)
		var lift := height * (0.04 + sin(stagger * PI) * (0.12 + 0.055 * (ray % 3)))
		var motion := polar(angle, radius * (0.055 + stagger * 0.07), height * 0.035)
		kite(polar(angle, distance, lift), motion, polar(angle + PI * 0.5, radius * 0.026, 0.0),
			tone(accent, pulse(stagger, 0.15, 0.4)))
