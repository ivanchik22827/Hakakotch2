# AGENTS.md — VFX Forge

Instructions for AI coding agents working with the VFX Forge add-on. Read this
before changing files. Human documentation is in Russian under `docs/`; answer
the user in Russian when they write in Russian.

## Read order

1. `README.md` — package contents and install.
2. `docs/HUMAN_GUIDE.md` — editor workflow.
3. `docs/COMPOSITION_FORMAT.md` — exact JSON schemas.
4. `docs/RANDOMIZER.md` — deterministic layer randomization.
5. `addons/vfx_forge/README.md` — export filter requirement.
6. `addons/vfx_forge/recipes/README.md` — effect/composition contract.
7. `addons/vfx_forge/effects/<id>/spec.json` — source of truth for parameters.

Do not infer a schema from a single recipe. Read the relevant `spec.json` and
`addons/vfx_forge/catalog.gd`.

## Environment

- Godot **4.7.x** (tested with 4.7.2). GDScript only; no C# or external addons.
- Renderer: **GL Compatibility** is the tested configuration; Forward+ is
  allowed but not covered by the package checks.
- This package is an **add-on only**. It has no `project.godot`, demo project,
  gallery or test project. Use a host Godot 4.7 project.
- All add-on paths are under `res://addons/vfx_forge`. Keep paths portable and
  never hardcode an absolute path in scripts, scenes or recipes.

## Repository layout

```
addons/vfx_forge/
  plugin.gd                    EditorPlugin dock, preview, composition UI, randomizer dialog
  plugin.cfg                   Plugin metadata (version 1.0.0)
  catalog.gd                   Discovers specs/recipes; validates and writes JSON
  vfx_effect_node.gd           Runtime VFXForgeEffectNode (recipe_path, play(), overrides)
  composition/
    document.gd                add/remove/move layer, timing edits
    player.gd                  Runtime composition playback, layer scheduling
    randomizer.gd              Deterministic spec-aware layer randomizer
  effects/<id>/spec.json       Effect metadata + parameter definitions
  effects/<id>/effect.gd       Effect implementation
  recipes/**/*.json            Ready recipes, including compositions
  surface/                     Surface reaction helper (separate from the dock)
docs/                          Russian human and AI documentation
README.md                      Package overview
AGENTS.md                      This file
CHANGELOG.md                   Add-on history
VERSION                        Add-on version
```

## Hard rules

- Do **not** rename or move `addons/vfx_forge` paths, recipe types, or effect IDs.
  Scenes and saved recipes reference them.
- Do **not** edit `effects/**/spec.json` to add a new parameter without updating
  the matching `effect.gd` to read it. Conversely, do not add a parameter to an
  effect without a spec entry; the dock cannot edit it.
- Do **not** change the JSON schema versions. Effect recipes are
  `{"version":1,"type":"<id>","params":{...}}`; compositions are
  `{"version":1,"type":"composition","layers":[...]}`.
- Do **not** modify `.godot/`, generated `.uid` files, build output, or export
  artifacts. Do not commit large binaries.
- Do **not** "modernize" the `UndoRedo` calls in `plugin.gd` to `Callable`:
  Godot 4.7 still expects `add_do_method(object, "method", args...)`. A
  `Callable` first argument fails to parse.
- Do **not** use Godot 3 APIs (`get_node(path, true)`, `PoolStringArray`,
  `add_child_below_node`, old `OS` timing APIs, etc.). Target Godot 4.7.
- Do **not** use `Window.resizable`; in Godot 4.7 the property is `unresizable`
  (the randomizer uses `unresizable = false`).
- Preserve existing recipes and user scenes unless the task explicitly says to
  replace them. Make additive changes where possible.
- Run the checks below before claiming success. Report exact commands and output.

## Effect contract

An effect script extends `Node3D` and implements:

```gdscript
func setup(recipe: Dictionary) -> void
func play() -> void
signal finished
```

- `setup()` reads `recipe.params`, clamps values to the spec's `min`/`max`,
  applies defaults for missing keys and stops any current playback.
- `play()` starts from zero and may be called again to restart.
- `finished` is emitted once after natural completion. The node stays in the
  tree; the owner decides whether to `queue_free()`.
- Effects are visual only: no collision, damage or gameplay side effects.
- `spec.json` must contain `id`, `label`, `script` (absolute `res://` path to
  `addons/vfx_forge/effects/<id>/effect.gd`), and a `parameters` array.
  `id` must equal the folder name. `catalog.read_spec()` enforces this.
- Each parameter needs `key`, `label`, `type`, `default`, `min`, `max`, `step`.
  Allowed types: `float`, `int`, `color`, `vector3`, `scene_path`, `curve`, `gradient`.
- Optional `preview` metadata is allowed at the top level of `spec.json`
  (the catalog ignores it; `plugin.gd` uses it for camera framing). Example:
  `{"radius":3.6,"height":4.14,"center_y":2.07,"scale_param":"scale"}`.
  Do not remove it from `explosion`; it keeps the preview centered when the
  explosion scale changes.

## Recipe format

Effect:

```json
{
  "version": 1,
  "type": "explosion",
  "params": {
    "scale": 1,
    "duration": 2.2
  }
}
```

Composition:

```json
{
  "version": 1,
  "type": "composition",
  "layers": [
    {
      "start_time": 0.0,
      "offset": [0, 0, 0],
      "rotation": [0, 0, 0],
      "anchor": "origin",
      "repeat_count": 1,
      "repeat_interval": 0.0,
      "recipe": {
        "version": 1,
        "type": "aoe",
        "params": { "radius": 3.6 }
      }
    }
  ]
}
```

Layer semantics:

- `start_time` — seconds from composition start; non-negative.
- `offset` — local XYZ translation of the layer (array of 3 numbers).
- `rotation` — XYZ degrees around the layer origin.
- `anchor` — `origin`, `start`, or `end`: for effects with `start`/`end` params,
  `start`/`end` shifts the layer so that point is at `offset`.
- `repeat_count` — 1..32; `repeat_interval` — seconds between repeats; non-negative.
- `recipe` — a full effect recipe, or a nested composition (max depth 8).
- A composition must contain 1..64 layers. `catalog.validate_composition()` enforces
  these limits; do not bypass it when writing files.
- `start_time` equal across layers means parallel launch; stagger for sequences.

Parameter value shapes:

- `color`: `[r, g, b, a]`, each 0..1.
- `vector3`: `[x, y, z]`.
- `curve`: `{"interpolation":"linear","points":[{"x":0,"y":1},...]}`.
  Points must be ordered by `x`, 2..32 points, `x` in 0..1.
- `gradient`: `{"interpolation":"linear","points":[{"position":0,"color":[r,g,b,a]},...]}`.
  Ordered by `position`, 2..32 stops, RGBA 0..1.
- `scene_path`: a `res://` string pointing at an existing `.tscn`/`.scn` inside the
  current project. The dock validates this; do not accept arbitrary paths.
- `int` values should be stored as JSON integers; `float` as numbers.

## Editor dock workflow

- **Effects** list: filter by label/ID; selecting an effect edits its defaults.
- **Recipes** list: opens a JSON effect or composition.
- **Play Preview** previews the selected effect, or the composition when a layer
  is selected. `_preview_target_is_composition()` intentionally returns true only
  when `composition_draft` is non-empty **and** `selected_layer_index >= 0`.
  Selecting an effect clears the layer selection; do not reintroduce the old
  "always preview the composition" behavior.
- **Add Layer** converts the current effect/params into a composition layer and
  selects it. It does not create a second effect node.
- **Save variant…** writes JSON. It refuses to write under
  `addons/vfx_forge/effects` (the protected spec directory).
- **Open JSON…** accepts any JSON inside the project or filesystem; saved recipes
  must remain inside the project for runtime use.
- **Add to Scene** requires a saved `composition_draft`/effect JSON path. It creates
  a `VFXForgeEffectNode` with `recipe_path` and `play_on_ready=true`. It requires
  an edited 3D scene root. It uses `UndoRedo` with object+method calls; keep that.
- **Randomize** opens the layer randomizer dialog; see below.

## Randomizer

`randomizer.gd` is a `RefCounted` utility. Entry point:

```gdscript
RANDOMIZER.randomize_layers(
    composition: Dictionary,
    indices: Array,
    mode: int,             # RANDOMIZER.Mode.SHAPE / POSITION / OVERALL
    strength: float,       # 0..1
    spread: float,         # horizontal radius, meters
    time_spread: float,    # seconds
    seed_value: int,
    distribute: bool       # true when randomizing all layers
) -> void
```

Rules that must remain true unless the task explicitly changes them:

- Only existing layers are changed; no layers are added or removed.
- `SHAPE` changes nested effect params only; layer offset/rotation/start stay.
- `POSITION` changes layer offset/rotation/start only; nested params stay.
- `OVERALL` does both.
- All values are clamped to `spec.json` min/max/step; colors are jittered in HSV.
- `start`/`end` are treated as a pair: rotated around their midpoint and scaled
  together, never independently.
- Seed parameters are fully randomized; mode/style ints change with low probability.
- Deterministic for a given seed and input. Each layer gets a stable derived seed.
- When `distribute` is true, layers are placed in symmetric opposite pairs at
  evenly spaced angles and radii up to `spread * strength`; an odd count keeps
  one layer at the exact center. The horizontal centroid (x/z) is preserved.
  Y is not scattered. Do not replace this with independent random offsets.
- One level of Undo is provided by the dock. The backup is cleared on manual
  timing/parameter edits and structural changes (add/remove/move layer).

The dialog supports Target (selected/all), Mode, Strength 0–100 %, position
spread, start-time spread, seed/New seed, Randomize, Re-roll, Undo, Close.
A zero strength is a no-op.

## Runtime node

`VFXForgeEffectNode` (`addons/vfx_forge/vfx_effect_node.gd`) exports:

- `recipe_path: String` — `res://...json` (effect or composition).
- `play_on_ready: bool` (default true).
- `start: Vector3`, `end: Vector3` — override zap endpoints when the recipe type
  has both parameters.
- `parameter_overrides: Dictionary` — per-instance overrides; the JSON file is
  not modified.

Methods: `play()`, `swap_recipe(path, restart=true)`,
`set_parameter_override(key, value, restart=true)`,
`clear_parameter_override(key, restart=true)`, `clear_parameter_overrides(restart=true)`.
Signal: `finished`.

At runtime it reads JSON with `FileAccess`, so exported builds need `*.json` in
the export preset's non-resource filter. Add the filter to every platform preset.

## Common tasks

### Add a recipe (no code)

1. Choose an effect spec in `addons/vfx_forge/effects/<id>/spec.json`.
2. Copy an existing recipe of the same type.
3. Change only params defined by the spec; keep values within min/max/step.
4. Save under `addons/vfx_forge/recipes/` (or a project folder).
5. Open the JSON in the dock; it reports validation errors.
6. Preview the effect or composition before saving.

### Add a new effect

1. Create `addons/vfx_forge/effects/<new_id>/`.
2. Add `spec.json` with id = folder name, label, script path, parameters.
3. Add `effect.gd` implementing `setup`/`play`/`finished`; follow an existing
   effect of the same family.
4. Add at least one recipe under `recipes/`.
5. Open the effect in the dock; verify `catalog.discover_specs()` includes it and
   the preview camera frames it.
6. Do not hardcode colors/sizes that belong in params; expose them in the spec.

### Create a composition

In the dock: select effect → tune params → Add Layer → select the layer → set
start/offset/rotation/anchor/repeats → Add more layers → Save variant. Or write
the JSON following `docs/COMPOSITION_FORMAT.md` and open it.

### Randomize layers

Open Randomize, choose Target, Mode, Strength, Spread, Time spread, Seed, then
Randomize. Use Undo for one step. For 20 lightning layers in a ring, select all,
Overall/Position, spread = desired radius, strength 100 %, distribute = all; the
center stays centered and layers go outward in symmetric pairs.

## Verification

There is no bundled test project or smoke test. Verify in the host Godot 4.7
project:

```powershell
# Plugin parse/load. Watch for SCRIPT ERROR or "Failed to load script".
godot --headless --editor --path <host_project> --quit-after 15
```

Then:

- Open the **VFX Forge** dock.
- Select an effect and press **Play Preview**.
- Open a recipe/composition and verify parameters, layers and timing.
- For runtime checks, run a host scene containing `VFXForgeEffectNode`.
- If the host project has its own gallery/self-check, run it and report the result.

Headless checks do not validate GPU appearance. Report what was not visually
verified.

## Style and pitfalls

- GDScript 4.7, tabs, typed locals where practical, `snake_case` functions and
  variables, `PascalCase` classes. Match the surrounding code.
- Connect signals with explicit callables; use `CONNECT_ONE_SHOT` where the
  existing code does.
- Avoid `@tool` side effects that run expensive work every editor frame.
- Do not rely on `get_editor_interface()` in runtime scripts. It is only valid in
  `EditorPlugin`.
- In `.tscn` files, ext_resource paths must be `res://...`; `load_steps` should
  match the number of ext/sub resources + 1.
- If a scene fails to load, test it explicitly in the host project:
  `godot --headless --path <host_project> res://<scene>.tscn --quit-after 2`.
- If the dock is missing, check the host `project.godot` plugin entry and the
  editor Output panel. A parse error in `plugin.gd` prevents the dock from appearing.
- For UI work in the dock, the minimum is 580×620; the left pane is 260 wide and
  the effects list is at least 220 tall. Preserve filter, tooltips and ellipsis.
- Keep `plugin.cfg` version coherent with `VERSION` and the package README.

## Reporting

When done, report:

1. Files changed.
2. What behavior changed for a user.
3. Exact verification commands and the observed pass/fail output.
4. Any unverified visual/performance aspect.

Do not claim "done" or "works" without a fresh command result. If a check fails,
report the failure and the next hypothesis, not a success claim.
