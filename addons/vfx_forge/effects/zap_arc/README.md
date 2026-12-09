# Zap Arc

Zap Arc leads with a thin line that advances toward the receiver. The main discharge lights the same channel, adds tapered branches and fires a contact flash at each end. Fading rings and short sparks mark both endpoints. Repeated pulses reuse the channel and lose strength geometrically.

Open `zap_arc_blue.json` in VFX Forge for a cool blue discharge with a weaker repeat. `width` controls the channel's half-width. `jaggedness` controls its lateral displacement and the reach of its branches. `smoothing` blends the angular knots into a spline without moving either endpoint. `branch_count` can be zero. `contact_size` controls the scale of the endpoint rings and sparks. Use `pulse_duration` and `leader_fraction` to time the approach and decay. `pulse_count`, `interval` and `repeat_strength` set the repetition.

Attach `effect.gd` directly to a `Node3D` to expose local `start` and `end` in the Inspector. Set the endpoints and call `play()`; `finished` is emitted once when the last visible pulse has faded. `setup(recipe)` accepts a VFX Forge recipe dictionary and stops the current playback. Recipe endpoints override the current direct node properties when supplied. Set the properties after `setup()` to override the recipe for a particular instance. Coincident points produce a single contact.

The shared `VFXForgeEffectNode` uses its exported local `start` and `end` values for effects that declare both keys in their catalog spec. VFX Forge opens the recipe with its JSON endpoints, frames the preview around them, and copies them into the exported fields when placing the node in a scene.
