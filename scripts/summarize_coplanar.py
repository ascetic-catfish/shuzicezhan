# -*- coding: utf-8 -*-
"""Summarize venue_coplanar_audit JSON reports by visibility class.

Visibility heuristic (walking view, eye height ~1.6 m):
  - axis x/z (vertical faces): always potentially visible -> "wall"
  - axis y side=min (down-facing): visible from below when plane > 0.05
  - axis y side=max (up-facing): visible only from above; low priority
"""
import json
import sys
from pathlib import Path

AUDIT_DIR = Path(__file__).resolve().parent.parent / "tmp" / "audit"


def classify(entry: dict) -> str:
    axis = entry["axis"]
    side = entry["side"]
    plane = float(entry["plane"])
    if axis in ("x", "z"):
        return "wall"
    if side == "min":
        return "soffit" if plane > 0.05 else "under-floor"
    return "up-facing"


def main() -> None:
    venues = sys.argv[1:] or ["museum", "gallery", "tech", "campus", "modern", "chinese"]
    for venue in venues:
        path = AUDIT_DIR / f"coplanar_{venue}.json"
        if not path.exists():
            print(f"== {venue}: MISSING {path}")
            continue
        data = json.loads(path.read_text(encoding="utf-8"))
        rows = []
        for slot in data.get("coplanar", []):
            e = slot["pair"]
            rows.append((classify(e), float(slot["max_area"]), e, int(slot["count"])))
        rows.sort(key=lambda r: -r[1])
        buckets: dict[str, int] = {}
        for cls, area, _, _ in rows:
            buckets[cls] = buckets.get(cls, 0) + 1
        print(f"== {venue}: slots={len(rows)} " + " ".join(f"{k}={v}" for k, v in sorted(buckets.items())))
        shown = 0
        for cls, area, e, count in rows:
            if cls in ("under-floor",):
                continue
            if area < 0.03:
                continue
            mat = f"[{e['mat_a']}|{e['mat_b']}]" if e.get("mat_a") else ""
            print(f"  {cls:9s} {mat} {e['a']} | {e['b']}  {e['axis']}/{e['side']} gap={e['gap']*1000:.2f}mm area={area:.2f} plane={e['plane']} span={e['span']} (x{count})")
            shown += 1
            if shown >= 45:
                break
        print()


if __name__ == "__main__":
    main()
