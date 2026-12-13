"""Refresh explicit runtime roots for the Godot Windows Compact preset."""
import argparse
import json
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PRESET = ROOT / "export_presets.cfg"
# Godot follows external resources in scenes, but a headless scan can miss
# preloads, paths in built-in scripts, and files opened by a computed name.
ABSOLUTE = re.compile(r"""["']res://([^"'\n]+)["']""")
RELATIVE = re.compile(r"""(?:\b(?:preload|load)\(\s*|extends\s+|#include\s+)["']([^"']+)["']""")


def references(source):
    for line in source.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line.startswith(("//", "#")) and not line.startswith("#include"):
            continue
        if source.suffix == ".tscn":
            # Embedded GDScript in the village scene.
            if '\\"' not in line:
                continue
            line = line.replace('\\"', '"')
        for path in ABSOLUTE.findall(line):
            if not path.endswith("/") and "%" not in path:
                yield ROOT / path
        for path in RELATIVE.findall(line):
            if "://" not in path:
                yield (source.parent / path).resolve()


def runtime_roots():
    roots = set((ROOT / "chapters/vera/sounds/voices").glob("*.res"))
    roots.add(ROOT / "Menu/stork_sun.png")
    roots.update((ROOT / "vfx_baked").rglob("*.gdshaderinc"))
    pending = [ROOT / "chapters/euphrosyne/euphrosyne.tscn"]
    for folder in ("core", "Menu", "characters", "chapters"):
        for path in (ROOT / folder).rglob("*"):
            if path.suffix not in {".gd", ".gdshader", ".gdshaderinc"}:
                continue
            if "tools" in path.relative_to(ROOT).parts or path.stem.endswith("preview"):
                continue
            pending.append(path)
    seen = set()
    while pending:
        source = pending.pop()
        if source in seen:
            continue
        seen.add(source)
        for path in references(source):
            if not path.is_file():
                raise FileNotFoundError(f"{source}: {path}")
            roots.add(path)
            if path.suffix in {".gd", ".gdshader", ".gdshaderinc"}:
                pending.append(path)
    return sorted("res://" + p.relative_to(ROOT).as_posix() for p in roots)


def imported_dependencies(godot, roots):
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / "roots.txt"
        result = Path(directory) / "dependencies.txt"
        source.write_text("\n".join(roots), encoding="utf-8", newline="\n")
        script = Path(__file__).with_name("imported_dependencies.gd").resolve()
        subprocess.run([godot, "--headless", "--path", ROOT, "--script", script,
                        "--", source, result], check=True, timeout=120)
        return result.read_text(encoding="utf-8").splitlines()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Check without writing")
    parser.add_argument("--godot", default="godot", help="Godot 4.7 executable")
    args = parser.parse_args()
    roots = runtime_roots()
    roots = sorted(set(roots).union(imported_dependencies(args.godot, roots)))
    line = "export_files=PackedStringArray(" + ", ".join(json.dumps(p, ensure_ascii=False) for p in roots) + ")"
    text = PRESET.read_text(encoding="utf-8")
    section, suffix = text.split("[preset.0.options]", 1)
    if 'name="Windows Compact"' not in section or section.count("export_files=") != 1:
        raise SystemExit("Expected Windows Compact at preset.0 with one export_files list")
    updated = re.sub(r"^export_files=.*$", lambda _: line, section, flags=re.M) + "[preset.0.options]" + suffix
    if updated != text:
        if args.check:
            raise SystemExit("Stale export roots. Run python tools/export/refresh.py")
        PRESET.write_text(updated, encoding="utf-8", newline="\n")
    print(f"Windows Compact: {len(roots)} explicit resources")
