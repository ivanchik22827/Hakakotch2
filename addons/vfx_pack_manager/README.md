# VFX Pack Manager

Self-contained Godot 4.7 editor plugin for browsing, previewing, tuning and adding the bundled VFX packs.
No external addons or plugins are required.

## Install

1. Copy the whole `vfx_pack_manager` folder into your project's `addons/` folder.
2. Open **Project → Project Settings → Plugins** and enable **VFX Pack Manager**.
3. Open the **VFX Packs** tab in the right dock.

Godot 4.7, Forward+ recommended (the bundled effects use 3D particles and shaders).

## Size

The folder is about **347 MB** including all effect assets. No generated caches are included.

## Usage

- Pick a group: **Characters**, **Level / World**, **Nature**, **Global / Impact**.
- Filter by pack or search by name/tag.
- Click an effect to load it in the embedded preview.
- **Play / Restart / Stop / Frame** control the preview.
- Editable parameters are collected automatically:
  - `@export` script properties (including `@export_range`),
  - shader uniforms from the effect's materials.
- Tune the values, then press **Add to Scene**.
  - If exactly one `Node3D` is selected, the effect node is attached to it.
  - Otherwise it is added to the edited scene root.
  - **Copy effect into project** (on by default) copies only this effect and its dependencies to `res://vfx_baked/` and points the wrapper there. This keeps the game repo/build small.
  - The tuned values are stored in the added node's `overrides` and applied at runtime.

The added node is a `VFX Pack Manager` runtime wrapper (`vfx_instance.gd`). It instantiates the baked effect scene, applies the saved overrides and plays it. The pack scenes themselves are untouched, so they can still be used directly.

## Git / project size

The full `packs/` folder (≈347 MB) is a local browsing library, not game content.

- Add this to `.gitignore`:
  ```text
  addons/vfx_pack_manager/packs/
  ```
- Used effects are copied by **Add to Scene** into `res://vfx_baked/`; commit that folder.
- Existing wrappers can be rewritten with:
  ```powershell
  godot --headless --path <project> --script res://addons/vfx_pack_manager/tools/bake_used_effects.gd
  ```
- Install the local pack library once:
  ```powershell
  powershell -File addons/vfx_pack_manager/tools/setup_vfx_packs.ps1 -Archive <zip>
  ```
- On export, the plugin automatically excludes `addons/vfx_pack_manager/packs/*` from the PCK. Keep `vfx_baked/**` in the export.

## Bundled packs

- Emberset sample
- Binbun Beam + Loot
- REEBOO Stylized VFX + Status Effects
- Shield VFX
- Tornado
- Ultimate Lightning
- Vefects Bubbles, Distortion, Impact Frames, Shockwaves, Blood, Fire, Stylized Fire, Tentacles, Trails, Wind, Zap

Demo/gallery scenes are excluded. `Vefects Invisible` is a material/demo-only pack with no standalone effect scene, so it is not indexed.

## Notes

- Preview fidelity is best for particle/shader effects. Some effects use runtime-only scripts; their shader and exported parameters are exposed, but a few script-driven timeline details may differ in the editor preview from the running game.
- All pack asset paths were rewritten to live inside this addon. The plugin is portable as long as the folder keeps the name `vfx_pack_manager` under `addons/`.
- Original pack license/readme files are kept inside the pack folders.

## Validation

```powershell
godot --headless --path <project> --script res://addons/vfx_pack_manager/tools/validate_effects.gd
```

Expected output:

```text
Validated 318 / 318 effects, failures: 0
```

