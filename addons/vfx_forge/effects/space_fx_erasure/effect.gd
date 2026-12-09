@tool
extends "res://addons/vfx_forge/effects/space_fx_common.gd"

const SKIN := preload("surface.gdshader")

var chips: Array[MeshInstance3D] = []
var release_times: Array[float] = []
var origins: Array[Vector3] = []

func _init() -> void:
	default_duration = 3.9


func _build() -> void:
	chips.clear()
	release_times.clear()
	origins.clear()
	var count := clampi(int(params.get("columns", 7)), 3, 13)
	var prism := CylinderMesh.new()
	prism.radial_segments = 6
	prism.rings = 3
	prism.top_radius = 0.68
	prism.bottom_radius = 0.86
	prism.height = 1.0
	var flake := BoxMesh.new()
	flake.size = Vector3(0.09, 0.045, 0.05)
	var ash := surface(SKIN, Color(0.2, 1.0, 0.78))
	ash.set_shader_parameter("fragment_chip", true)
	for i in range(count):
		var lane := float(i) / (count - 1)
		var material := surface(SKIN, Color(0.2, 1.0, 0.78))
		material.set_shader_parameter("lane", lane)
		for j in range(3):
			var pillar := attach(prism, material)
			var height := (0.52 + 0.71*sin(PI*lane) + 0.10*cos(i*2.6+j)) * (1.0-0.17*j)
			var width := 1.45/count
			pillar.scale = Vector3(width,height,width*1.5)
			pillar.position = Vector3(lerpf(-1.12,1.12,lane)+j*0.045, height*0.5 + 0.045, (j-1)*width*1.85)
			pillar.rotation.y = 0.19*i
			var chip := attach(flake, ash)
			var slice := 0.23 + 0.26*j
			origins.append(pillar.position + Vector3(width*0.6, height*(slice-0.5), width*0.6))
			release_times.append(0.14 + lane*0.52 + (1.0-slice)*0.29)
			chips.append(chip)


func _pose(p: float) -> void:
	for i in range(chips.size()):
		var flight := clampf((p-release_times[i])/0.17,0.0,1.0)
		var chip := chips[i]
		chip.visible = flight > 0.0 and flight < 1.0
		if chip.visible:
			var drift := Vector3(-0.53-0.07*(i%3), 0.62+0.11*sin(i), 0.12*cos(i*2.4))
			chip.position = origins[i] + drift*flight + Vector3.DOWN*0.20*flight*flight
			chip.rotation = Vector3(flight*3.0, i+flight*2.6, -flight*1.3)
			chip.scale = Vector3(1.0+flight,1.0,1.0)*sin(PI*flight)
	stage.rotation.y = -0.20 + 0.14*p
	stage.scale.y = unit*(0.02+0.98*smoothstep(0.0,0.15,p))
