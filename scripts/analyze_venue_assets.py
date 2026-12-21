"""Report which shared library assets and PBR material sets each venue uses.

The Web build is split into per-venue packs, so every pack must carry exactly
the shared resources its builder script references. The builders address those
resources by string id (`spawn("bench_walnut_01")`, `kit.box(..., "wall_plaster")`),
which Godot's dependency scanner cannot see, so this pass reads the manifests
and the builder sources and intersects the two.

Usage:
    python scripts/analyze_venue_assets.py [--json] [--sample]
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GODOT = Path(__file__).resolve().parents[1] / "godot"
LIBRARY = GODOT / "assets" / "library"
ASSET_MANIFEST = LIBRARY / "assets" / "manifest.json"
MATERIAL_MANIFEST = LIBRARY / "materials" / "manifest.json"

VENUE_SCRIPTS = {
    "museum": [GODOT / "scripts" / "museum_builder.gd"],
    "gallery": [GODOT / "scripts" / "themes" / "gallery_venue.gd"],
    "modern": [GODOT / "scripts" / "themes" / "modern_venue.gd"],
    "tech": [GODOT / "scripts" / "themes" / "tech_venue.gd"],
    "chinese": [GODOT / "scripts" / "themes" / "chinese_venue.gd"],
    "campus": [GODOT / "scripts" / "themes" / "campus_venue.gd"],
}
SHARED_SCRIPTS = [
    GODOT / "scripts" / "venue_build_kit.gd",
    GODOT / "scripts" / "venue_base.gd",
    GODOT / "scripts" / "materials.gd",
]

TOKEN_RE = re.compile(r'"([a-z0-9_]{3,64})"')


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8-sig"))


def tokens(paths: list[Path]) -> set[str]:
    found: set[str] = set()
    for path in paths:
        if not path.is_file():
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        found.update(TOKEN_RE.findall(text))
    return found


def dir_bytes(path: Path) -> int:
    if not path.is_dir():
        return 0
    return sum(item.stat().st_size for item in path.rglob("*") if item.is_file())


def main() -> None:
    assets_doc = load_json(ASSET_MANIFEST)
    assets = assets_doc.get("assets", {})
    if not isinstance(assets, dict):
        assets = {}
    material_doc = load_json(MATERIAL_MANIFEST)
    sets = material_doc.get("sets", [])
    if isinstance(sets, dict):
        sets = list(sets.values())
    set_ids = [str(item.get("set_id")) for item in sets]

    if "--sample" in sys.argv:
        sample = next(iter(assets.items()), None)
        print("asset_sample=", json.dumps(sample, ensure_ascii=False)[:600])
        print("set_sample=", json.dumps(sets[0] if sets else None, ensure_ascii=False)[:300])

    # Map asset id -> glb file path on disk.
    glb_index: dict[str, Path] = {}
    for glb in LIBRARY.joinpath("assets").rglob("*.glb"):
        glb_index[glb.stem] = glb

    shared_tokens = tokens(SHARED_SCRIPTS)
    report: dict[str, dict] = {}
    for venue, scripts in VENUE_SCRIPTS.items():
        used = tokens(scripts) | shared_tokens
        venue_assets = sorted(aid for aid in assets if aid in used)
        venue_sets = sorted(sid for sid in set_ids if sid in used)
        report[venue] = {
            "assets": venue_assets,
            "asset_glb_bytes": sum(
                glb_index[aid].stat().st_size for aid in venue_assets if aid in glb_index
            ),
            "material_sets": venue_sets,
            "material_dir_bytes": sum(
                dir_bytes(LIBRARY / "materials" / sid) for sid in venue_sets
            ),
        }

    all_sets = set().union(*(set(v["material_sets"]) for v in report.values()))
    all_assets = set().union(*(set(v["assets"]) for v in report.values()))
    print(f"material_sets_defined={len(set_ids)} used_by_some_venue={len(all_sets)}")
    print(f"assets_defined={len(assets)} used_by_some_venue={len(all_assets)}")
    print(f"glb_files_on_disk={len(glb_index)} used={len(all_assets & set(glb_index))}")

    # Hero assets carry their own material list; that is what the runtime
    # actually builds when a venue spawns them.
    for venue, data in report.items():
        needed: set[str] = set()
        for aid in data["assets"]:
            entry = assets.get(aid) or {}
            for name in entry.get("materials", []) or []:
                if name in set_ids:
                    needed.add(str(name))
        data["hero_materials"] = sorted(needed)
        data["hero_material_bytes"] = sum(
            dir_bytes(LIBRARY / "materials" / sid) for sid in needed
        )

    for venue, data in report.items():
        print(
            f"{venue:8s} assets={len(data['assets']):3d} "
            f"hero_sets={len(data['hero_material_sets'] if 'hero_material_sets' in data else data['hero_materials']):2d} "
            f"glb_mb={data['asset_glb_bytes'] / 1e6:6.1f} "
            f"hero_mat_mb={data['hero_material_bytes'] / 1e6:6.1f}"
        )
    if "--json" in sys.argv:
        print(json.dumps(report, indent=1, ensure_ascii=False))


if __name__ == "__main__":
    main()