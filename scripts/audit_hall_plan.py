"""Audit hall plan: roles, capacities, placement rules and hall-sign anchors.

Usage:
    .venv/Scripts/python.exe scripts/audit_hall_plan.py
    .venv/Scripts/python.exe scripts/audit_hall_plan.py --venue museum
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from venue_layout import VenueLayout, _entry_wall_hit  # noqa: E402

VENUES = ["museum", "gallery", "modern", "tech", "campus", "chinese"]
EXPORT_HINT = {
    "museum": "125e495e8faa4e638c6793bde84eb626",
    "gallery": "27916352c6924837a44ddb8ea0b0bdd1",
    "modern": "616f48b619974458ae23334ed632e0b7",
    "tech": "3c01df0a67cf449e9b6abcd2522a189f",
    "campus": "d8007118d9a54d24accff33b09fcaa2d",
    "chinese": "858ef8c2e6534ad78a660d3c42296216",
}
DOOR_HALF = 1.5


def check_venue(venue: str) -> int:
    payload = json.loads((ROOT / "godot" / "venues" / venue / "venue.json").read_text(encoding="utf-8"))
    ctx = VenueLayout(payload)
    rooms = {str(r.get("id")): r for r in payload.get("rooms", [])}
    print(f"==== {venue} ====")
    errors = 0
    # entries -> doors per room side
    entries = []
    for r in rooms.values():
        e = r.get("entry") or {}
        p = e.get("point")
        if isinstance(p, list) and len(p) == 3:
            entries.append([float(v) for v in p])
    doors_by_room: dict[str, list[tuple[str, float, float]]] = {}
    for r in rooms.values():
        if isinstance(r.get("circle"), dict):
            continue
        raw = r.get("bounds") or []
        if len(raw) != 4:
            continue
        bounds = (min(raw[0], raw[2]), min(raw[1], raw[3]), max(raw[0], raw[2]), max(raw[1], raw[3]))
        for p in entries:
            hit = _entry_wall_hit(bounds, p)
            if hit:
                doors_by_room.setdefault(str(r.get("id")), []).append((hit[0], hit[1], DOOR_HALF))
    styles_seen: dict[str, dict] = {}
    for rid, r in rooms.items():
        role = r.get("role")
        if role not in ("gallery", "open", "foyer"):
            continue
        cap = ctx.capacity(rid)
        layout = r.get("layout") or {}
        mode = str(layout.get("mode", ""))
        has_anchor = isinstance(r.get("chapter_anchor"), dict) or isinstance(r.get("signage_anchor"), dict)
        style = r.get("chapter_style") or {}
        form = style.get("form", "?")
        if role != "service" and cap > 0 and not style:
            print(f"  ERROR {rid}: exhibit hall has no chapter_style")
            errors += 1
        if cap <= 0:
            print(f"  -- {rid}: role={role} cap=0 (not an exhibit hall; mode={mode})")
            continue
        # style uniqueness (form + bg + frame)
        sig = (form, style.get("bg"), style.get("frame"), style.get("frame_style"), style.get("ornament"))
        if sig in styles_seen:
            print(f"  ERROR {rid}: duplicate sign style with {styles_seen[sig]}")
            errors += 1
        styles_seen[sig] = rid
        # preset self-check (slots + every count table entry)
        preset_problems = ctx.preset_problems(rid) if hasattr(ctx, "preset_problems") else []
        for problem in preset_problems[:4]:
            print(f"  ERROR {rid}: {problem}")
            errors += 1
        # placement check at every count 1..capacity
        for count in range(1, cap + 1):
            pts = ctx.place(rid, count)
            if len(pts) != count:
                print(f"  ERROR {rid}: requested {count} got {len(pts)} {ctx.last_warnings[:2]}")
                errors += 1
            issues = ctx.validate(rid, pts)
            if issues:
                print(f"  ERROR {rid}: placement issues {issues[:2]}")
                errors += 1
            # orientation consistency: yaw must be axis-aligned or radial (for circles)
            if not isinstance(r.get("circle"), dict):
                for p in pts:
                    if abs(p["yaw"] % 90.0) > 0.6 and abs(abs(p["yaw"] % 90.0) - 90.0) > 0.6:
                        print(f"  ERROR {rid}: non-orthogonal yaw {p['yaw']}")
                        errors += 1
        # chapter anchor checks
        anchor = r.get("chapter_anchor")
        if not isinstance(anchor, dict):
            print(f"  ERROR {rid}: missing chapter_anchor")
            errors += 1
            continue
        if not isinstance(r.get("circle"), dict):
            raw = r.get("bounds") or []
            x0, x1 = sorted((raw[0], raw[2]))
            z0, z1 = sorted((raw[1], raw[3]))
            ax, az = float(anchor["x"]), float(anchor["z"])
            yaw = float(anchor.get("yaw", 0.0))
            # panel must sit on a wall side and face into the room
            sides = {"W": abs(ax - x0), "E": abs(x1 - ax), "N": abs(az - z0), "S": abs(z1 - az)}
            side = min(sides, key=sides.get)
            wall_tol = 0.75 if rid == "approach_plaza" else 0.55
            if sides[side] > wall_tol:
                print(f"  ERROR {rid}: anchor {side} off={sides[side]:.2f} not on wall")
                errors += 1
            expected_yaw = {"W": -90.0, "E": 90.0, "N": 180.0, "S": 0.0}[side]
            if abs(((yaw - expected_yaw + 180.0) % 360.0) - 180.0) > 1.0:
                print(f"  ERROR {rid}: anchor yaw {yaw} does not face room from {side}")
                errors += 1
            width = float(style.get("width", anchor.get("width", 1.9)))
            along = ax if side in ("N", "S") else az
            low, high = (x0, x1) if side in ("N", "S") else (z0, z1)
            if along - width / 2 < low + 0.15 or along + width / 2 > high - 0.15:
                print(f"  ERROR {rid}: panel spans outside {side} wall ({along-width/2:.2f}..{along+width/2:.2f} vs {low:.2f}..{high:.2f})")
                errors += 1
            for dside, dpos, dhalf in doors_by_room.get(rid, []):
                if dside == side and abs(along - dpos) < width / 2 + dhalf + 0.15:
                    print(f"  ERROR {rid}: panel overlaps door on {side} at {dpos:.2f}")
                    errors += 1
        # display style presence
        if not isinstance(r.get("display_style"), dict):
            print(f"  ERROR {rid}: missing display_style")
            errors += 1
        print(f"  OK {rid:18s} cap={cap:2d} form={form:14s} anchor=({anchor.get('x')},{anchor.get('z')}) yaw={anchor.get('yaw')}")
    # display style uniqueness within venue
    disp_seen: dict[tuple, str] = {}
    for rid, r in rooms.items():
        d = r.get("display_style")
        if not isinstance(d, dict):
            continue
        sig = (d.get("style"), d.get("body"), d.get("foot"), d.get("cap"), d.get("trim"))
        if sig in disp_seen:
            print(f"  ERROR {rid}: duplicate pedestal style with {disp_seen[sig]}")
            errors += 1
        disp_seen[sig] = rid
    print(f"  errors={errors}")
    return errors


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--venue", default="")
    args = ap.parse_args()
    total = 0
    for v in ([args.venue] if args.venue else VENUES):
        total += check_venue(v)
    print(f"TOTAL ERRORS = {total}")
    return 1 if total else 0


if __name__ == "__main__":
    raise SystemExit(main())
