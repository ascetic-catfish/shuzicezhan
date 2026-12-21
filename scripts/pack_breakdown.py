"""Break the Web pack down by where its imported texture bytes come from.

Godot writes one `.import` sidecar per source asset; its `path=` line points at
the imported artifact under `.godot/imported/`. Summing those artifacts per
source directory answers the question the per-venue pack split depends on: how
much of the pack is museum-only, how much is the shared theme material library,
and how much is per-venue hero geometry.
"""

from __future__ import annotations

import re
from pathlib import Path

GODOT = Path(__file__).resolve().parents[1] / "godot"
IMPORTED = GODOT / ".godot" / "imported"
PATH_RE = re.compile(r'^path(?:\.[a-z0-9_]+)?="res://\.godot/imported/([^"]+)"', re.MULTILINE)


def group_for(source: Path) -> str:
    rel = source.relative_to(GODOT).as_posix()
    if rel.startswith("assets/gate3/materials/"):
        return "gate3 材质（六馆共用，materials.gd）"
    if rel.startswith("assets/library/materials/"):
        return "library 材质 26 套（hero 资产）"
    if rel.startswith("assets/library/assets/"):
        return "library 模型 48 个（按馆可拆）"
    if rel.startswith("assets/audio/"):
        return "音频"
    if rel.startswith("assets/fonts/"):
        return "字体"
    if rel.startswith("venues/"):
        return "场馆烘焙/场景"
    if rel.startswith("assets/gate3/hdri/"):
        return "HDRI"
    return "其它"


def main() -> None:
    totals: dict[str, int] = {}
    counts: dict[str, int] = {}
    for sidecar in GODOT.rglob("*.import"):
        text = sidecar.read_text(encoding="utf-8", errors="replace")
        match = PATH_RE.search(text)
        if not match:
            continue
        artifact = IMPORTED / match.group(1)
        if not artifact.is_file():
            continue
        size = artifact.stat().st_size
        group = group_for(sidecar)
        totals[group] = totals.get(group, 0) + size
        counts[group] = counts.get(group, 0) + 1

    overall = sum(totals.values())
    print(f"imported_total_mb={overall / 1e6:.1f}")
    for group, size in sorted(totals.items(), key=lambda kv: -kv[1]):
        print(
            f"{group:34s} {size / 1e6:7.1f} MB  {size / overall * 100:5.1f}%  files={counts[group]}"
        )


if __name__ == "__main__":
    main()