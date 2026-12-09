@tool
class_name VFXSurfaceLayer
extends Resource

## Match an event and surface. Empty strings match any value.
@export var event: String = "footstep"
@export var surface: String = "water"
@export var enabled: bool = true
@export_file("*.json") var recipe_path: String = ""
@export var parameter_overrides: Dictionary = {}
@export var local_offset: Vector3 = Vector3.ZERO
@export var base_scale: float = 1.0
## Size multiplier = clamp(1 + (speed - reference_speed) * speed_response, min, max).
@export var reference_speed: float = 1.0
@export var speed_response: float = 0.25
@export var min_multiplier: float = 0.5
@export var max_multiplier: float = 2.0
