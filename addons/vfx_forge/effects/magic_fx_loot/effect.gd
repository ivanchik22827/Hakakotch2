@tool
extends "res://addons/vfx_forge/effects/magic_fx_common/timeline.gd"

const Column := preload("column.gdshader")

var _width: float
var _veins: int
var _hover: float
var _glints: int
var _shaft: MeshInstance3D
var _shaft_material: ShaderMaterial


func _configure(p: Dictionary) -> void:
	radius = Values.number(p, "radius", 0.94, 0.25, 5.0)
	height = Values.number(p, "height", 4.25, 0.8, 14.0)
	duration = Values.number(p, "duration", 4.1, 0.6, 30.0)
	primary = Values.rgba(p, "primary", Color(1.0, 0.42, 0.09))
	accent = Values.rgba(p, "accent", Color(1.0, 0.90, 0.47))
	_width = Values.number(p, "beam_width", 0.43, 0.10, 1.0)
	_veins = int(Values.number(p, "veins", 5.0, 2.0, 12.0))
	_hover = Values.number(p, "hover_fraction", 0.19, 0.09, 0.42)
	_glints = int(Values.number(p, "glint_count", 17.0, 4.0, 40.0))


func _build() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.58
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 36
	tube.rings = 5
	tube.cap_top = false
	tube.cap_bottom = false
	_shaft = MeshInstance3D.new()
	_shaft.name = "TaperedBeacon"
	_shaft.mesh = tube
	_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shaft_material = ShaderMaterial.new()
	_shaft_material.shader = Column
	_shaft.material_override = _shaft_material
	add_child(_shaft)


func _pose(t: float) -> void:
	var life := pulse(t, 0.085, 0.82)
	var rise := 1.0 - pow(1.0 - smoothstep(0.0, 0.26, t), 2.0)
	var visible_height := height * maxf(0.04, rise) * (1.0 - smoothstep(0.86, 1.0, t) * 0.75)
	var beam_radius := radius * _width * (1.0 - smoothstep(0.80, 1.0, t) * 0.85)
	_shaft.position.y = visible_height * 0.5 + 0.025
	_shaft.scale = Vector3(beam_radius, visible_height, beam_radius)
	_shaft.rotation.y = t * 0.88
	_shaft_material.set_shader_parameter("phase", t)
	_shaft_material.set_shader_parameter("opacity", life)
	_shaft_material.set_shader_parameter("veins", float(_veins))
	_shaft_material.set_shader_parameter("primary", primary)
	_shaft_material.set_shader_parameter("accent", accent)

	for i in 6:
		var angle := TAU * i / 6.0 + t * 0.78
		var flare := 0.52 + 0.26 * sin(t * TAU * 2.0 + i)
		arc(radius * 0.71, 0.025, angle, 0.66, radius * 0.042, tone(primary, life * flare))
		kite(polar(angle, radius * 0.86, 0.025), polar(angle, radius * 0.09, 0.0),
			polar(angle + PI * 0.5, radius * 0.055, 0.0), tone(accent, life * flare))
	arc(radius * 0.39, 0.028, 0.0, TAU, radius * 0.074, tone(accent, life * 0.78))
	var locator_height := minf(visible_height, height * (_hover + 0.024 * sin(t * TAU * 2.15)))
	_locator(locator_height, t * TAU * 0.74, life * rise)
	for i in _glints:
		var phase := fposmod(t * (1.12 + (i % 3) * 0.19) + float(i) / _glints, 1.0)
		var angle := i * 2.399963 + phase * 0.36
		var distance := beam_radius * (0.63 + 0.18 * (i % 6)) * (1.0 + phase * 0.48)
		var center := polar(angle, distance, visible_height * phase)
		kite(center, Vector3.UP * height * (0.019 + 0.009 * (i % 3)),
			polar(angle + PI * 0.5, radius * 0.04, 0.0), tone(accent, pulse(phase, 0.10, 0.49) * life * 0.84))


func _locator(altitude: float, turn: float, strength: float) -> void:
	var size := radius * 0.31
	var top := Vector3.UP * (altitude + size * 1.1)
	var bottom := Vector3.UP * maxf(0.035, altitude - size * 1.1)
	for i in 4:
		var angle := turn + PI * 0.5 * i
		var point := polar(angle, size * 0.73, altitude)
		var next := polar(angle + PI * 0.5, size * 0.73, altitude)
		var normal := polar(angle + PI * 0.25, 1.0, 0.0)
		stroke(top, point, normal, size * 0.14, tone(accent, strength))
		stroke(point, bottom, normal, size * 0.12, tone(accent, strength))
		stroke(point, next, Vector3.UP, size * 0.10, tone(primary, strength))
