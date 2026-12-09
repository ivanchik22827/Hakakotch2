# Shader Manager for Godot 4

Editor add-on with 12 original built-in demo shaders. It also finds local shaders and `ShaderMaterial` resources, previews supported types, edits material uniforms in Godot Inspector, saves materials, and applies them to a selected compatible node.

## Compatibility

The original project README declares Godot 4.3+ and says it was checked with Godot 4.7.2. This package has not been checked on every intermediate version.

## Install

Extract `addons/shader_manager/` into the root of a Godot project so `res://addons/shader_manager/plugin.cfg` exists. Enable **Shader Manager** under **Project > Project Settings > Plugins**. The dock appears in the upper-right dock area.

The built-in shaders are in `addons/shader_manager/library/` and appear automatically; no manual import is required. The add-on also scans project `.gdshader` files and `.tres`/`.res` resources that load as `ShaderMaterial`. See [MANUAL_RU.md](MANUAL_RU.md) and [AGENTS.md](AGENTS.md).

## Features and limits

- Search by name/path; filter by parsed `shader_type` and `// tags: tag1, tag2` comments. All requested tags must match.
- Import local `.gdshader`, `.tres`, and `.res` files. Text dependency discovery recognizes quoted `#include` and `path=` references. Binary dependencies may not be discovered.
- Import ZIP packs into `res://shader_library/imported/<archive-name>/`. Unsafe paths containing `..`, absolute paths, or `:` are skipped. Other extensions are copied too.
- Preview is implemented only for `canvas_item` (flat panel) and `spatial` (sphere). Other types can be listed, opened in Inspector, and saved, but not previewed or applied.
- Editing opens a deep-copied `ShaderMaterial` in the standard Inspector. Save writes `.tres` or `.res`.
- Apply supports one selected `CanvasItem` for `canvas_item`, or `GeometryInstance3D` for `spatial`, through editor undo/redo.

## Package contents and assets

The archive includes the add-on, 12 original standalone shader examples, and documentation. It excludes `.godot` caches, the demo project, and third-party shader packs. The separate project research catalog lists 12 source pages, but those downloadable files were not present locally and some licenses prohibit bundling. Obtain third-party assets from their author/original source, confirm redistribution rights, then import them into your project.

Bundled library: Aurora, Water, Fire, Dissolve, Pixel, Scanlines (2D); Ceramic, Toon, Hologram, Fresnel, Force Field, and Woodgrain (3D).
