shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	float fade = 1.0 - smoothstep(0.62, 1.0, progress);
	ALBEDO = mix(vec3(0.08, 0.72, 1.0), vec3(0.9, 0.98, 1.0), rim);
	EMISSION = ALBEDO * (0.7 + rim * 2.4) * fade;
	ALPHA = max(0.08, rim) * fade;
}'@ | Set-Content -Encoding utf8 (Join-Path $base 'examples\shader_pulse.gdshader'); @'
# Custom PackedScene effect

`custom_scene` adapts a user-authored `PackedScene` to the VFX Forge runtime contract (`setup(recipe)`, `play()`, `finished`). It works as a normal effect recipe and as a nested composition layer because the existing catalog discovers this folder's `spec.json` and the composition runner already resolves `effects/<type>/effect.gd`.

## Recipe fields

- `params.scene_path`: a project-local `res://... .tscn` or `.scn` path. The dock provides a PackedScene chooser and validates typed paths.
- `params.duration`: maximum lifetime in seconds (0.01–60). The adapter emits `finished` as soon as the scene's own zero-argument `finished` signal fires, or at this timeout if the scene has no signal or never emits it.

The packed scene root must inherit `Node3D`. Optional root methods `setup(recipe: Dictionary)` and `play()` are called in that order. Without `play()`, the root is shown. A new scene instance is created for each `play()`. Calling `setup()` or `play()` again cancels and frees the previous run. On completion the adapter queues the scene for deletion and emits its own `finished` once. Repeated composition layers therefore receive fresh scene instances.

A scene can assign its own `ShaderMaterial` in the `.tscn`; the included `examples/shader_pulse.tscn` demonstrates changing a shader uniform over time. The adapter does not replace materials or require a global shader/autoload.

## Safety and limits

The adapter accepts only scene resources rooted under this project's `res://`; it rejects absolute paths, paths that normalize outside the project, subresource selectors, and non-scene extensions. This is path hygiene, not a sandbox: loading a user-authored scene can run its attached GDScript and shader code with the privileges of the project. Only load scenes you trust. The duration timeout bounds how long the instance is kept alive, but cannot sandbox its code or prevent expensive work during that time.

`finished` is optional on the supplied scene. If present, it must have no arguments. The first signal or timeout ends the run. If the scene emits no signal, timeout determines completion. Since completion frees the instance, retained references from outside become invalid; avoid adding long-lived state to the temporary scene. The adapter's own signal has no arguments and is safe to connect once per run.

## Editor workflow

The shared editor exposes `scene_path` as a project-resource field with a PackedScene chooser. It accepts existing `.tscn` and `.scn` resources inside the current project and rejects external or non-scene paths. When `custom_scene` is added as a composition layer, its scene path and duration are editable with the other layer parameters. The same checks run when opening a recipe and when saving from the dock.
