@tool
extends "res://addons/vfx_forge/effects/space_fx_common.gd"

const SKIN := preload("surface.gdshader")

var half_height := 1.2


func _init() -> void:
	default_duration = 2.3


func _build() -> void:
	half_height = 0.5 * clampf(float(params.get("height", 2.4)), 0.2, 12.0)
	stage.position.y = half_height * 1.02
	var material := surface(SKIN, Color(0.80, 0.19, 0.98))
	material.set_shader_parameter("split", clampf(float(params.get("split", 0.32)), 0.1, 0.7))
	attach(patch(12, 96, _fissure), material)
	for i in range(5):
		var branch := surface(SKIN, Color(0.80, 0.19, 0.98))
		branch.set_shader_parameter("split", material.get_shader_parameter("split"))
		branch.set_shader_parameter("delay", 0.10 + i * 0.036)
		var splinter := attach(patch(4, 32, _fissure), branch)
		var side := 1.0 if i % 2 == 0 else -1.0
		var anchor := _fissure(Vector2(0.5, 0.18+0.14*i))
		splinter.rotation.z = -side * (0.70 + 0.11*i)
		splinter.scale = Vector3(0.22, 0.23+0.026*i, 0.36)
		var foot := _fissure(Vector2(0.5, 0.0))
		splinter.position = anchor - splinter.transform.basis * foot + Vector3.BACK*0.035


func _fissure(uv: Vector2) -> Vector3:
	var y := uv.y * 2.0 - 1.0
	var kink := 0.20*y + 0.10*asin(sin(y*6.7)) + 0.047*asin(sin(y*18.0))
	return Vector3(kink, y, 0.04*cos(y*5.0))


func _pose(p: float) -> void:
	var reach := 0.001 + smoothstep(0, 0.11, p)*(1.0-smoothstep(0.88,1.0,p))
	stage.scale = unit * Vector3(reach, reach, reach)
	stage.scale.y = half_height * reach
