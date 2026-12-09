@tool
extends "res://addons/vfx_forge/effects/space_fx_common.gd"

const SKIN := preload("surface.gdshader")

const HORIZON := preload("horizon.gdshader")

func _init() -> void:
	default_duration = 5.4


func _build() -> void:
	stage.position.y = unit * 0.64
	attach(sphere(0.385), surface(HORIZON, Color(1.0, 0.45, 0.11)))
	var plasma := surface(SKIN, Color(1.0, 0.45, 0.11))
	plasma.set_shader_parameter("shear", clampf(float(params.get("shear", 2.4)), 0.5, 5.0))
	var disk := attach(patch(144, 32, _disk), plasma)
	disk.rotation_degrees = Vector3(10, 0, -14)
	var lens := surface(SKIN, Color(1.0, 0.45, 0.11))
	lens.set_shader_parameter("lensed", true)
	attach(patch(96, 8, _arc), lens)


func _disk(uv: Vector2) -> Vector3:
	var angle := uv.x * TAU
	var r := lerpf(0.39,1.15,uv.y)
	return Vector3(r*cos(angle), 0.055*sin(angle*2.0+uv.y*6.0)*uv.y, r*sin(angle))


func _arc(uv: Vector2) -> Vector3:
	var a := TAU*uv.x
	var r := 0.40 + 0.085*uv.y
	# Lift the far image above the horizon; compress the returning underside.
	var lift := 0.70 + 1.0 * smoothstep(-0.28, 0.85, sin(a))
	return Vector3(cos(a)*r*1.42, sin(a)*r*lift, -0.14)


func _pose(p: float) -> void:
	var size := smoothstep(0.0,0.23,p)*(1.0-smoothstep(0.78,1.0,p))
	stage.scale = Vector3.ONE * unit * maxf(0.002,size)
	stage.rotation.z = -0.12 + 0.08*sin(TAU*p)
