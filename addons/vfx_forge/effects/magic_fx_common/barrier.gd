@tool
extends "res://addons/vfx_forge/effects/magic_fx_common/timeline.gd"

const Membrane := preload("membrane.gdshader")

var shell: MeshInstance3D
var membrane: ShaderMaterial


func build_shell(hemisphere: bool) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 56
	sphere.rings = 28
	sphere.is_hemisphere = hemisphere
	shell = MeshInstance3D.new()
	shell.name = "Membrane"
	shell.mesh = sphere
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	membrane = ShaderMaterial.new()
	membrane.shader = Membrane
	membrane.set_shader_parameter("is_dome", hemisphere)
	shell.material_override = membrane
	add_child(shell)


func shade_shell(t: float, opacity: float, cells: float, wave: float) -> void:
	membrane.set_shader_parameter("phase", t)
	membrane.set_shader_parameter("opacity", opacity)
	membrane.set_shader_parameter("cells", cells)
	membrane.set_shader_parameter("wave", wave)
	membrane.set_shader_parameter("primary", primary)
	membrane.set_shader_parameter("accent", accent)
