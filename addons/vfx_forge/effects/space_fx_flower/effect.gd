@tool
extends "res://addons/vfx_forge/effects/space_fx_common.gd"

const SKIN := preload("surface.gdshader")

var hinges: Array[Node3D] = []
var levels: Array[int] = []
var pollen: Array[MeshInstance3D] = []

func _init() -> void:
	default_duration = 4.7


func _build() -> void:
	hinges.clear()
	levels.clear()
	pollen.clear()
	stage.position.y = unit*0.73
	var petals := clampi(int(params.get("petals", 7)), 4, 10)
	var material := surface(SKIN, Color(1.0, 0.21, 0.57))
	var blade := patch(12, 28, _petal)
	for i in range(petals):
		var root := Node3D.new()
		stage.add_child(root)
		root.rotation.y = TAU * i / petals
		_branch(root, 0, blade, material)
	var amber := StandardMaterial3D.new()
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.albedo_color = Color(1.0, 0.81, 0.33)
	var grain_mesh := sphere(0.019)
	grain_mesh.radial_segments = 8
	grain_mesh.rings = 4
	for i in range(18):
		var grain := MeshInstance3D.new()
		grain.mesh = grain_mesh
		grain.material_override = amber
		grain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(grain)
		pollen.append(grain)


func _branch(parent: Node3D, level: int, blade: Mesh, material: ShaderMaterial) -> void:
	var hinge := Node3D.new()
	parent.add_child(hinge)
	hinges.append(hinge)
	levels.append(level)
	var skin := MeshInstance3D.new()
	skin.mesh = blade
	skin.material_override = material
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hinge.add_child(skin)
	if level < 2:
		for side in [-1, 1]:
			var fork := Node3D.new()
			hinge.add_child(fork)
			fork.position = Vector3(0.085*side,0.36,0.075)
			fork.rotation.z = 0.73*side
			fork.scale = Vector3.ONE * 0.52
			_branch(fork, level+1, blade, material)


func _petal(uv: Vector2) -> Vector3:
	var span := pow(maxf(0.0, sin(PI*uv.y)), 0.84)
	var rib := uv.x * 2.0 - 1.0
	return Vector3(rib*span*0.17, uv.y*0.85, uv.y*uv.y*0.24 + span*(1.0-rib*rib)*0.09)


func _pose(p: float) -> void:
	stage.rotation.y = p*1.6
	stage.rotation.x = 0.35
	var size := 0.02+0.98*smoothstep(0,0.20,p)*(1.0-smoothstep(0.83,1.0,p))
	stage.scale = Vector3.ONE * unit * size * 1.22
	for i in range(pollen.size()):
		var flight := fposmod(p*1.8 + i*0.618, 1.0)
		var angle := i*2.40 + flight*1.7
		var radial := 0.08 + flight*0.22
		pollen[i].position = Vector3(cos(angle)*radial, 0.19+flight*0.72, sin(angle)*radial)
		pollen[i].scale = Vector3.ONE * maxf(0.005,sin(PI*flight)*smoothstep(0.27,0.40,p))
	for i in range(hinges.size()):
		var level := levels[i]
		var onset := 0.08 + 0.09*level
		var unfold := smoothstep(onset, onset+0.22,p)*(1.0-smoothstep(0.74,0.97,p))
		hinges[i].rotation.x = 0.12 + unfold*(1.13 if level == 0 else 0.27) + 0.036*sin(TAU*(p*2.0+level*0.2))
