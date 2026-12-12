extends "res://chapters/euphrosyne/scripts/camera_rig.gd"
## Камера Марины: общая камера от третьего лица, но с обзором почти до зенита
## и точкой опоры, которая следует за позой. Когда тело лежит вдоль движения,
## плеч на прежней высоте нет, а под потолком прежняя точка оказалась бы в стене.

const MIN_PITCH := deg_to_rad(-72.0)
const MAX_PITCH := deg_to_rad(62.0)
const CENTER_HEIGHT := 0.84
const SWIM_PIVOT := 1.15
const CEILING_GAP := 0.3

@onready var _stand_pivot := pivot_height


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		yaw -= event.relative.x * mouse_sensitivity
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, MIN_PITCH, MAX_PITCH)
		_no_mouse_t = 0.0


func _apply(delta: float, force: float) -> void:
	pivot_height = lerpf(_stand_pivot, SWIM_PIVOT, clampf(follow.lean_amount(), 0.0, 1.0))
	var center := follow.global_position + Vector3.UP * CENTER_HEIGHT
	var top := follow.global_position + Vector3.UP * (pivot_height + CEILING_GAP)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center, top, 1))
	if not hit.is_empty():
		pivot_height = maxf(CENTER_HEIGHT, hit.position.y - follow.global_position.y - CEILING_GAP)
	super(delta, force)
