@tool
class_name VFXSurfaceReactions
extends Node3D

const EFFECT_NODE = preload("res://addons/vfx_forge/vfx_effect_node.gd")
const LAYER = preload("res://addons/vfx_forge/surface/layer.gd")

## Each matching layer produces an independent VFX Forge effect.
@export var layers: Array[VFXSurfaceLayer] = _default_layers()
@export_range(0.0, 10.0, 0.01) var size_multiplier: float = 1.0
@export_range(0.0, 10.0, 0.01) var speed_multiplier: float = 1.0

func _default_layers() -> Array[VFXSurfaceLayer]:
    var result: Array[VFXSurfaceLayer] = []
    for entry in [["rain", "water", "rain"], ["footstep", "water", "water"], ["footstep", "snow", "snow"], ["footstep", "sand", "sand"], ["impact", "", "impact"]]:
        var layer: VFXSurfaceLayer = LAYER.new()
        layer.event = entry[0]
        layer.surface = entry[1]
        layer.recipe_path = "res://addons/vfx_forge/surface/recipes/%s.json" % entry[2]
        result.append(layer)
    return result

## speed is a nonnegative scalar in world units/second. Returns the spawned roots.
func react(world_point: Vector3, world_normal: Vector3, speed: float, surface_type: String, event: String = "footstep") -> Array[Node3D]:
    var spawned: Array[Node3D] = []
    if not is_inside_tree():
        push_warning("Surface reactions must be inside the scene tree.")
        return spawned
    var normal: Vector3 = world_normal.normalized() if world_normal.length_squared() > 0.000001 else Vector3.UP
    var tangent: Vector3 = Vector3.FORWARD if absf(normal.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
    var x: Vector3 = normal.cross(tangent).normalized()
    var basis: Basis = Basis(x, normal, x.cross(normal).normalized())
    for layer: VFXSurfaceLayer in layers:
        if layer == null or not layer.enabled or (not layer.event.is_empty() and layer.event != event) or (not layer.surface.is_empty() and layer.surface != surface_type) or layer.recipe_path.is_empty():
            continue
        var effect: Node3D = EFFECT_NODE.new()
        effect.play_on_ready = false
        effect.recipe_path = layer.recipe_path
        effect.parameter_overrides = layer.parameter_overrides.duplicate(true)
        if effect._load_recipe().is_empty():
            effect.free()
            continue
        var amount: float = clampf(1.0 + (maxf(speed, 0.0) * speed_multiplier - layer.reference_speed) * layer.speed_response, minf(layer.min_multiplier, layer.max_multiplier), maxf(layer.min_multiplier, layer.max_multiplier))
        var root: Node3D = Node3D.new()
        root.name = "SurfaceReaction"
        add_child(root)
        root.global_transform = Transform3D(basis.scaled(Vector3.ONE * maxf(0.001, layer.base_scale * size_multiplier * amount)), world_point + basis * layer.local_offset)
        root.add_child(effect)
        effect.finished.connect(root.queue_free, CONNECT_ONE_SHOT)
        effect.play()
        spawned.append(root)
    return spawned
