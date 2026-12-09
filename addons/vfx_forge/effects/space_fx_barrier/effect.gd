@tool
extends "res://addons/vfx_forge/effects/space_fx_common.gd"

const SKIN := preload("surface.gdshader")

func _init() -> void:
	default_duration = 4.3


func _build() -> void:
	stage.position.y = unit * 0.88
	var material := surface(SKIN, Color(0.18, 0.9, 0.85))
	material.set_shader_parameter("amplitude", clampf(float(params.get("amplitude", 0.085)), 0.0, 0.16))
	attach(sphere(0.88), material)


func _pose(p: float) -> void:
	var size := 0.006 + smoothstep(0.0,0.19,p)*(1.0-smoothstep(0.86,1.0,p))
	stage.scale = unit*Vector3(size,sqrt(size),size)
