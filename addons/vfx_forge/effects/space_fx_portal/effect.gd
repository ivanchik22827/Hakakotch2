@tool
extends "res://addons/vfx_forge/effects/space_fx_common.gd"

const SKIN := preload("surface.gdshader")

var half_height := 1.2


func _init() -> void:
	default_duration = 4.8


func _build() -> void:
	half_height = 0.5 * clampf(float(params.get("height", 2.4)), 0.2, 12.0)
	stage.position.y = half_height * 1.02
	var material := surface(SKIN, Color(0.19, 0.72, 1.0))
	material.set_shader_parameter("turns", clampf(float(params.get("turns", 1.7)), 0.25, 5.0))
	attach(patch(128, 28, _throat), material)
	var collar := surface(SKIN, Color(0.19, 0.72, 1.0))
	collar.set_shader_parameter("collar", true)
	attach(patch(160, 4, _rim), collar)


func _throat(uv: Vector2) -> Vector3:
	var angle := uv.x * TAU
	var radial := lerpf(0.006, 0.89, uv.y)
	return Vector3(cos(angle)*radial, sin(angle)*radial, -0.70 * pow(1.0-uv.y, 1.4))


func _rim(uv: Vector2) -> Vector3:
	var angle := uv.x * TAU
	var radial := 0.9 + 0.12 * uv.y + 0.014*cos(angle*12.0)
	return Vector3(cos(angle)*radial, sin(angle)*radial, 0.05*sin(uv.y*PI))


func _pose(p: float) -> void:
	var open := smoothstep(0, 0.18, p) * (1.0-smoothstep(0.80, 1.0, p))
	stage.scale = unit * Vector3(maxf(0.002, open), 0.02 + 0.98*sqrt(open), 0.3 + 0.7*open)
	stage.rotation.z = p * 0.38
	stage.scale.y *= half_height / unit
