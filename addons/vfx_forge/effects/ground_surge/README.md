# Ground Surge

The Sol recipe adapts the approved Ground Impact Sol from `v3/ground_sol`. An expanding gold wave opens into four staggered groups of shale wedges with a clear center. The rock heaves, tips and sinks while chips follow ballistic arcs and low dust drifts over the impact plane. The wedge meshes and all three shaders live in the effect folder.

Use `ground_surge_sol.json` with `VFXForgeEffectNode`, or attach `effect.gd` directly to a `Node3D`. The node's origin is the impact point and its local +Y is the surface normal. For sloped surfaces, orient the node before playing.

    const GroundSurge := preload("res://addons/vfx_forge/effects/ground_surge/effect.gd")

    func spawn_surge(point: Vector3, normal: Vector3, recipe: Dictionary) -> void:
        var surge := GroundSurge.new()
        add_child(surge)
        surge.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal.normalized())), point)
        surge.setup(recipe)
        surge.finished.connect(surge.queue_free)
        surge.play()

Call `setup(recipe)` with a version 1 recipe and a `params` dictionary. `play()` starts the timeline again from the beginning. At natural completion, the effect hides and emits `finished`. Calling `setup()` during playback stops the current run. The caller owns the lifetime of the node.

| Parameter | Sol default | Art direction |
| --- | --- | --- |
| `radius` | 3 m | Scales the ring and the horizontal distribution of stone, dust and debris. Dust and sparks can travel past the ring. |
| `height` | 1.47 m | Nominal height of the tallest shale wedge before shape variation and tilt. Set this independently of `radius` to control the silhouette. |
| `duration` | 2.65 s | Stretches the entire sequence, including the wave, heave, settling and dust. |
| `wave_color` | Gold | Sets the hue of the wave, hot seams, embers and bounce light. |
| `stone_color` | Brown shale | Sets the base tone of the stone, preserving its faceted shading. |
| `dust_color` | Ochre | Sets the dust palette. |
| `wave_intensity` | 1 | Controls the brightness of the ring, hot seams, bounce light and embers. Zero suppresses the ring and sparks. |
| `dust_density` | 1 | Multiplies dust opacity. Zero hides the dust. |

The catalog stores colors as RGBA arrays. The three palette controls use the RGB channels. Use the intensity and density controls for the brightness of the wave and the opacity of the dust.

In the Sol recipe the ring opens in 0.42 s, the four groups are up by 0.75 s, and rock begins settling around 1.34 s. Dust from settling and residual arcs carry the last beat.
