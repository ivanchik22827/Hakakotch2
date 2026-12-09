# Fire Plume

A local +Y one-shot from the node origin, about 2.1 units of flame and up to 3.5 units including smoke at scale 1. The ignition ramp takes roughly 14% of the duration. The flame holds, then collapses between 45% and 72%, leaving expanding smoke rolls to finish the cycle. Replay resets the phase on the same instance. Smoke and flame follow the parent transform.

Use `fire_plume_ember.json` or pick Fire Plume from the effect catalog. Scale changes physical size, duration stretches all phases, and stylization tightens the density contours. Fire and smoke use independent RGBA tints. Smoke density can be set to zero.

One proxy mesh integrates procedural fire and smoke along each view ray. Opaque geometry clips the volume using scene depth. The effect draws through the transparent pass, so intersecting transparent effects can sort at the proxy level. The shader makes up to 40 samples per covered pixel, making screen coverage and overlapping plumes relevant to GPU cost. Smoke and flame are local shader fields with no fluid simulation, collisions, scene light or shadow casting.
