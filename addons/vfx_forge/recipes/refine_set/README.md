# Refined effects

These three types use independently authored procedural geometry, shaders and animation.
They share only refine_fx_common and the add-on's recipe_values.gd.

- Faultline Impact responds to aoe with a warning, branching ground fractures, an uneven pressure front, flying chips and dust. The staged cast/burst idea comes from the descriptions of Stylized AoE and Easy Shockwaves. Ground Surge remains a separate effect.
- Breaker Strike responds to zap and zap_arc with a travelling leader, a bright contact and a brief secondary channel, followed by scattered sparks. The layering is informed by the Zap VFX listing.
- Backdraft Bloom responds to fire_plume and explosion with a brief flash, broken ground front, individual tapered flames, smoke billows and embers. Free Fire and Stylized Fire informed the layered fire direction.

Reference reports: ../../../research/sources_a/source_report.md and ../../../research/sources_b/sources_report_ru.md in the VFX Forge workspace. These reports list 24 sources. Most source internals were unavailable, so the comparisons use descriptions and existing effect code. No external source assets were incorporated.

The shader cards face the camera and approximate fire and smoke with procedural masks. Artistic acceptance remains for the user.

