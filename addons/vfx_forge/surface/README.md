# Surface reactions

Instance `surface_reactions.tscn` in the scene, or attach `surface_reactions.gd` to a Node3D. It must be in the scene tree. Copy this directory together with the VFX Forge addon into another Godot 4 project; no autoload or editor plugin is required.

```gdscript
@onready var reactions: VFXSurfaceReactions = $SurfaceReactions

# World position, world normal, scalar speed in world units/second, surface, event.
reactions.react(hit.position, hit.normal, velocity.length(), "water", "footstep")
reactions.react(hit.position, hit.normal, rain_speed, "water", "rain")
reactions.react(hit.position, hit.normal, impact_speed, "sand", "impact")
```

`react` returns an array of spawned Node3D roots, one per matching layer. The default event is `footstep`; an unknown combination returns an empty array. A zero normal uses world up. Local +Y follows the world normal, independently of the placed node transform. Roots are freed when their VFX Forge effect emits `finished`; freeing the system also frees active reactions. Calling code must determine the hit, normal, speed and surface type; this module performs no raycasts or game integration.

The Inspector's `layers` array contains editable `VFXSurfaceLayer` resources. Add, remove, disable, reorder or replace layers; all matches play together. `event` and `surface` are exact case-sensitive strings; empty values match anything. Each layer has a JSON `recipe_path`, per-instance `parameter_overrides`, local offset and base scale. Edit and save the JSON recipes in VFX Forge as usual; overrides never rewrite the file. A custom recipe must be a valid VFX Forge effect or composition and should emit `finished`. Invalid recipes are skipped. Avoid shared Resource edits when independent instances are needed: use Make Unique in the Inspector or duplicate the resource in code.

```gdscript
var layer := VFXSurfaceLayer.new()
layer.event = "footstep"
layer.surface = "mud"
layer.recipe_path = "res://my_mud_recipe.json"
layer.parameter_overrides = {"count": 20}
reactions.layers.append(layer)
```

Speed changes overall spatial scale, not simulation playback rate. Per layer, `clamp(1 + (max(speed, 0) * speed_multiplier - reference_speed) * speed_response, min_multiplier, max_multiplier)` is multiplied by `base_scale` and the node's `size_multiplier`. Adjust these in the Inspector or script; the final scale has a small positive floor. `local_offset` is in the surface-aligned frame and is not scaled by speed.

Defaults: rain on water; footsteps on water, snow and sand; and a heavy impact on any surface. Snow and sand are tinted stylized splash approximations using existing Forge geometry, not physical footprints or granular simulation. The default heavy impact similarly uses splash geometry; swap its recipe for a material-specific effect if desired. Existing effect geometry and shaders determine final appearance and may have their own parameter clamps. JSON files must be included in exported builds (configure Godot export filters for non-resource files). High event rates create one node/effect per layer; callers should throttle or pool at their discretion. Headless tests check behavior, not visual quality.

The original add-on surface test harness (`tests/surface_run.ps1`) is not included in this add-on package. Verify surface reactions in your host project.
