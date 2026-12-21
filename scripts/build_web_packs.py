"""Generate the per-venue Web export presets and build every pack.

Layout produced under `godot/build/web/packs/`:

    base.pck            scripts, scenes, UI, fonts, audio, hero GLB, pack loader
    venue_<id>.pck      gate3 material set (shared by all venues), the venue's
                        hero PBR material subset, its HDRI, and (museum) the bake

The base pack deliberately excludes every texture set so the page opens fast;
each venue pack carries the full shared material library so a venue pack can be
mounted on its own without the other five.

Usage:
    python scripts/build_web_packs.py [--dry-run]
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from analyze_venue_assets import (  # noqa: E402
    ASSET_MANIFEST,
    GODOT,
    LIBRARY,
    SHARED_SCRIPTS,
    VENUE_SCRIPTS,
    load_json,
    tokens,
)

PRESET_FILE = GODOT / "export_presets.cfg"
WEB_OUT = GODOT / "build" / "web"
PACK_DIR = WEB_OUT / "packs"
GODOT_BIN = Path("D:/szcz-godot/tools/godot/Godot_v4.7.2-stable_win64_console.exe")

VENUE_ORDER = ["gallery", "modern", "tech", "chinese", "campus", "museum"]

BASE_EXCLUDES = [
    "build/*",
    "tools/*",
    "assets/gate3/materials/*",
    "assets/gate3/hdri/*",
    "assets/library/materials/*",
    "venues/museum/baked/*",
]

# Everything the base pack already ships; a venue pack must not duplicate it.
VENUE_SHARED_EXCLUDES = [
    "build/*",
    "tools/*",
    "scripts/*",
    "ui/*",
    "shaders/*",
    "autoload/*",
    "*.tscn",
    "*.tres",
    "assets/fonts/*",
    "assets/audio/*",
    "assets/library/assets/*",
    "venues/*/venue.json",
    "venues/museum/baked/*",
]

OPTIONS = """custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=true
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
progressive_web_app/ensure_cross_origin_isolation_headers=true"""


def preset_block(index: int, name: str, export_path: str, exclude: list[str]) -> str:
    return (
        f"\n[preset.{index}]\n\n"
        f'name="{name}"\n'
        'platform="Web"\n'
        "runnable=false\n"
        "advanced_options=false\n"
        "dedicated_server=false\n"
        'custom_features=""\n'
        'export_filter="all_resources"\n'
        'include_filter=""\n'
        f'exclude_filter="{",".join(exclude)}"\n'
        f'export_path="{export_path}"\n'
        "patches=PackedStringArray()\n"
        'encryption_include_filters=""\n'
        'encryption_exclude_filters=""\n'
        "seed=0\n"
        "encrypt_pck=false\n"
        "encrypt_directory=false\n"
        "script_export_mode=2\n"
        f"\n[preset.{index}.options]\n\n"
        f"{OPTIONS}\n"
    )


def venue_specs() -> dict[str, dict]:
    assets = load_json(ASSET_MANIFEST).get("assets", {})
    if not isinstance(assets, dict):
        assets = {}
    shared_tokens = tokens(SHARED_SCRIPTS)
    all_sets = sorted(p.name for p in (LIBRARY / "materials").iterdir() if p.is_dir())
    all_hdri = sorted(p.name for p in (GODOT / "assets" / "gate3" / "hdri").glob("*.hdr"))

    specs: dict[str, dict] = {}
    for venue in VENUE_ORDER:
        venue_tokens = tokens(VENUE_SCRIPTS[venue])
        used = venue_tokens | shared_tokens
        venue_assets = sorted(aid for aid in assets if aid in used)
        sets: set[str] = set()
        for aid in venue_assets:
            for name in (assets.get(aid) or {}).get("materials", []) or []:
                if name in all_sets:
                    sets.add(str(name))
        # A venue may construct its architecture with a library PBR set instead
        # of assigning that set to a hero GLB (for example the campus brick,
        # paving and roof). Keep those explicitly named theme materials in the
        # self-contained per-venue Web export too.
        sets.update(name for name in all_sets if name in venue_tokens)
        venue_doc = load_json(GODOT / "venues" / venue / "venue.json")
        hdri = str((venue_doc.get("environment") or {}).get("hdri", "")).rsplit("/", 1)[-1]
        if not hdri:
            # The museum has no environment block; Main falls back to HDRI_PATH.
            hdri = "kloppenheim_06_puresky_2k.hdr"
        specs[venue] = {
            "assets": venue_assets,
            "materials": sorted(sets),
            "hdri": hdri,
        }
    return specs


def full_venue_excludes(venue: str, specs: dict[str, dict]) -> list[str]:
    """Excludes for a self-contained per-venue build: everything in the project
    except the other venues' hero material sets and HDRIs. Scripts, scenes, UI,
    fonts and audio all stay in, because there is no separate base pack in this
    layout.

    Also strips assets that the venue's builder scripts never reference:
    other venues' own ``assets/<venue>/materials`` and ``hdri`` folders, and
    library GLBs whose asset ids are not in the analysed spec. Godot's export
    filter only follows scene dependencies, so without these rules every
    full per-venue pack carried all three theme texture folders, all HDRIs and
    all hero GLBs (about half the pack size)."""
    spec = specs[venue]
    excludes = ["build/*", "tools/*"]
    for name in sorted(p.name for p in (LIBRARY / "materials").iterdir() if p.is_dir()):
        if name not in spec["materials"]:
            excludes.append(f"assets/library/materials/{name}/*")
    for hdri in sorted(p.name for p in (GODOT / "assets" / "gate3" / "hdri").glob("*.hdr")):
        if hdri != spec["hdri"]:
            excludes.append(f"assets/gate3/hdri/{hdri}")
    # Per-venue theme material folders and HDRIs live under assets/<venue>/.
    # library/ and gate3/ are shared pools handled above by the analysed spec.
    for other_dir in sorted(p for p in (GODOT / "assets").iterdir() if p.is_dir()):
        other = other_dir.name
        if other in ("library", "gate3"):
            continue
        if (other_dir / "materials").is_dir() and other != venue:
            excludes.append(f"assets/{other}/materials/*")
        hdri_dir = other_dir / "hdri"
        if hdri_dir.is_dir():
            for hdr in sorted(hdri_dir.glob("*.hdr")):
                if other != venue or hdr.name != spec["hdri"]:
                    excludes.append(f"assets/{other}/hdri/{hdr.name}")
    # Hero GLBs not spawned by this venue's scripts (asset ids are literal
    # tokens in the theme builders, see analyze_venue_assets.py).
    asset_doc = load_json(ASSET_MANIFEST).get("assets", {})
    used_assets = set(spec["assets"])
    if isinstance(asset_doc, dict):
        for asset_id, entry in sorted(asset_doc.items()):
            if asset_id in used_assets:
                continue
            path = str((entry or {}).get("path", ""))
            if path.startswith("res://"):
                excludes.append(path[len("res://"):])
    if venue != "museum":
        excludes.append("venues/museum/baked/*")
    # The bake source EXR is 74 MB on disk and only feeds LightmapGI, which the
    # Compatibility renderer cannot use; the 50 KB .lmbake stays.
    excludes.append("venues/museum/baked/*.exr")
    return excludes


def write_presets(specs: dict[str, dict]) -> None:
    text = PRESET_FILE.read_text(encoding="utf-8")
    # Drop previously generated pack presets (preset.2 onward).
    text = re.split(r"\n\[preset\.2\]", text, maxsplit=1)[0].rstrip() + "\n"
    blocks = [preset_block(2, "Web Base", "build/web/packs/base.pck", BASE_EXCLUDES)]
    index = 3
    for venue in VENUE_ORDER:
        spec = specs[venue]
        excludes = list(VENUE_SHARED_EXCLUDES)
        # Only this venue's hero material sets and HDRI travel in its pack; the
        # shared gate3 material library is included in full for every venue pack.
        for name in sorted(p.name for p in (LIBRARY / "materials").iterdir() if p.is_dir()):
            if name not in spec["materials"]:
                excludes.append(f"assets/library/materials/{name}/*")
        for hdri in sorted(p.name for p in (GODOT / "assets" / "gate3" / "hdri").glob("*.hdr")):
            if hdri != spec["hdri"]:
                excludes.append(f"assets/gate3/hdri/{hdri}")
        if venue != "museum":
            excludes.append("venues/museum/baked/*")
        elif not excludes.count("venues/museum/baked/*"):
            excludes = [item for item in excludes if item != "venues/museum/baked/*"]
        blocks.append(preset_block(index, f"Web {venue.capitalize()}", f"build/web/packs/venue_{venue}.pck", excludes))
        index += 1
    for venue in VENUE_ORDER:
        blocks.append(
            preset_block(
                index,
                f"Web Full {venue.capitalize()}",
                f"build/web/{venue}/index.html",
                full_venue_excludes(venue, specs),
            )
        )
        index += 1
    PRESET_FILE.write_text(text + "".join(blocks), encoding="utf-8")
    print(f"presets_written={index - 2}")


def export(presets: list[str]) -> None:
    PACK_DIR.mkdir(parents=True, exist_ok=True)
    for preset in presets:
        out = PACK_DIR / ("base.pck" if preset == "Web Base" else f"venue_{preset.split()[-1].lower()}.pck")
        command = [
            str(GODOT_BIN),
            "--headless",
            "--path",
            str(GODOT),
            "--export-pack",
            preset,
            str(out),
        ]
        result = subprocess.run(command, capture_output=True, text=True, errors="replace")
        bad = [line for line in (result.stdout + result.stderr).splitlines() if "ERROR" in line]
        size = out.stat().st_size / 1e6 if out.is_file() else 0.0
        print(f"{preset:16s} exit={result.returncode} size_mb={size:7.1f} errors={len(bad)}")
        for line in bad[:4]:
            print("   ", line)


def export_full_builds() -> None:
    """One complete Godot Web build per venue under build/web/<venue>/.

    Godot's Web runtime cannot stream a 100 MB .pck through its own HTTP stack
    reliably, so the shipping layout gives every venue its own index.pck. The
    wasm/js are identical between builds and are hard-linked afterwards.
    """
    for venue in VENUE_ORDER:
        out_dir = WEB_OUT / venue
        out_dir.mkdir(parents=True, exist_ok=True)
        out = out_dir / "index.html"
        command = [
            str(GODOT_BIN),
            "--headless",
            "--path",
            str(GODOT),
            "--export-release",
            f"Web Full {venue.capitalize()}",
            str(out),
        ]
        result = subprocess.run(command, capture_output=True, text=True, errors="replace")
        bad = [line for line in (result.stdout + result.stderr).splitlines() if "ERROR" in line]
        pck = out_dir / "index.pck"
        size = pck.stat().st_size / 1e6 if pck.is_file() else 0.0
        print(f"{venue:10s} exit={result.returncode} pck_mb={size:7.1f} errors={len(bad)}")
        for line in bad[:3]:
            print("   ", line)


def main() -> None:
    specs = venue_specs()
    for venue, spec in specs.items():
        print(f"{venue:8s} hero_materials={len(spec['materials']):2d} hdri={spec['hdri']}")
    write_presets(specs)
    if "--dry-run" in sys.argv:
        return
    if "--full" in sys.argv:
        export_full_builds()
        total = sum(p.stat().st_size for p in WEB_OUT.glob("*/index.pck")) / 1e6
        print(f"venue_builds_total_mb={total:.1f}")
        return
    names = ["Web Base"] + [f"Web {venue.capitalize()}" for venue in VENUE_ORDER]
    export(names)
    total = sum(p.stat().st_size for p in PACK_DIR.glob("*.pck")) / 1e6
    print(f"packs_total_mb={total:.1f}")


if __name__ == "__main__":
    main()
