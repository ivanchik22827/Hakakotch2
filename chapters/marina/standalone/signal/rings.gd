extends ColorRect

var target := PackedVector3Array()
var pose := PackedVector3Array()
var tint := PackedVector3Array()


func _ready() -> void:
	target.resize(3)
	tint.resize(3)


func update_ring(i: int, error: Vector3, color: Color) -> void:
	target[i] = Vector3(deg_to_rad(error.x + i * 30), deg_to_rad(error.y), error.z)
	tint[i] = Vector3(color.r, color.g, color.b)
	if pose.is_empty() and i == 2:
		pose = target.duplicate()
	material.set_shader_parameter("tint", tint)


func advance(delta: float, elapsed: float, settled: float) -> void:
	var weight := 1.0 - exp(-27.0 * delta)
	for i in 3:
		# The curve repeats every 90 degrees. Never spin backwards at the seam.
		var turn := wrapf(target[i].x - pose[i].x, -PI / 4, PI / 4)
		pose[i] = pose[i].lerp(Vector3(pose[i].x + turn, target[i].y, target[i].z), weight)
	material.set_shader_parameter("tuning", pose)
	material.set_shader_parameter("clock", elapsed)
	material.set_shader_parameter("lock_in", smoothstep(0.0, 0.65, settled))

