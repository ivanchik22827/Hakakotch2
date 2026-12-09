# Pulse Ring and REEBOO Labs attribution

`surface.gdshader` contains adapted code from REEBOO Stylized VFX Free Sample. Copyright (c) 2026 REEBOO Labs. The complete upstream MIT license is included verbatim in [LICENSE](LICENSE).

- [Upstream radial UV and Ring mask, lines 70–83](https://github.com/reeboolabs/reeboo-stylized-vfx-free/blob/fddedf658887add1aa62c8bc532f08b43b23528a/addons/reeboo_vfx/shaders/vfx_particle.gdshaderinc#L70-L83)
- [Upstream scrolling noise, age threshold, cut and edge band, lines 97–110](https://github.com/reeboolabs/reeboo-stylized-vfx-free/blob/fddedf658887add1aa62c8bc532f08b43b23528a/addons/reeboo_vfx/shaders/vfx_particle.gdshaderinc#L97-L110)
- [Upstream add-on license at the same commit](https://github.com/reeboolabs/reeboo-stylized-vfx-free/blob/fddedf658887add1aa62c8bc532f08b43b23528a/addons/reeboo_vfx/LICENSE)

The adaptation retains the original mask profile and erosion equations. It evaluates the mask on a surface-aligned plane, with two expanding radii for the leading ring and the delayed echo. Procedural noise replaces the upstream texture lookup while keeping the UV scale and scroll. The threshold uses the normalized Forge playhead from the configurable erosion start, with a short blend into the cut. The shader uses the returned boundary to color the eroded edge. The center flash, surface wash, echo, style controls and node lifecycle are specific to Pulse Ring.

## Using the effect

Select `pulse_ring_teal.json` in Forge, or instantiate `effect.gd` on a `Node3D` and call `setup(recipe)` and `play()`. Place the origin on the surface and align local +Y with the surface normal. Each `play()` restarts the pulse. Natural completion hides it and emits `finished`.

`radius` controls the outer extent in local units. `width` controls the mask half-width as a fraction of the current radius. `duration` is in seconds. `expansion` and `erosion_start` are fractions of the duration. `erosion` sets how far the threshold eats into the ring, with zero preserving the continuous outline through the fade. Increasing `noise_scale` makes the breakup finer. `color`, `edge_color` and `intensity` control the glow.
