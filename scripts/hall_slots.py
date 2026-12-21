"""Bake fixed pedestal slots + per-count presets into ``godot/venues/*/venue.json``.

The old runtime layout engine solved positions on every plan.  The new model
freezes the geometry: each exhibition hall owns a small pool of fixed slots
(x, z, yaw) and a preset table mapping ``count -> [slot_index, ...]``.  A
planner only chooses how many exhibits go into a hall; the exact poses come
from the preset.

Authoring lives in ``scripts/hall_slot_specs.json`` (one entry per hall, group
of row/arc/point slots + a strategy).  This script builds the presets, checks
every slot/preset against walls, obstacles, doors and signage zones, and writes
the compact ``layout`` block back to the venue files.

Usage:
    python scripts/hall_slots.py --build-spec        # seed spec from legacy rows
    python scripts/hall_slots.py --check            # validate current spec
    python scripts/hall_slots.py --write            # bake into venue.json
    python scripts/hall_slots.py --preview DIR      # render 2D review sheets
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from venue_layout import VenueLayout, _blocked_by_obstacle, _in_signage_zone  # noqa: E402

VENUES = ["museum", "gallery", "modern", "tech", "campus", "chinese"]
SPEC_PATH = Path(__file__).with_name("hall_slot_specs.json")
EXHIBIT_ROLES = {"gallery", "open", "foyer"}


# ---------------------------------------------------------------------------
# symmetric selection inside one ordered group
# ---------------------------------------------------------------------------


def _rnd(x: float) -> int:
    return int(math.floor(x + 0.5))


def pick_symmetric(n_slots: int, k: int) -> list[int]:
    """Pick ``k`` of ``n_slots`` ordered slots as symmetrically as possible.

    Odd slot counts support exact symmetry for both odd and even ``k``:
    odd ``k`` keeps the centre slot and mirrored pairs; even ``k`` drops the
    centre and uses mirrored pairs.  Even slot counts can only be symmetric
    for even ``k``; odd ``k`` keeps a near-symmetric centre slot.
    """
    if k <= 0 or n_slots <= 0:
        return []
    if k >= n_slots:
        return list(range(n_slots))
    if k == 1:
        return [(n_slots - 1) // 2]
    if n_slots % 2 == 1:
        center = n_slots // 2
        if k % 2 == 1:
            m = (k - 1) // 2
            left = [_rnd(i * center / m) for i in range(m)]
            return left + [center] + [n_slots - 1 - i for i in reversed(left)]
        m = k // 2
        if m == 1:
            left = [0]
        else:
            left = [_rnd(i * (center - 1) / (m - 1)) for i in range(m)]
        return left + [n_slots - 1 - i for i in reversed(left)]
    # even slot count
    if k % 2 == 0:
        m = k // 2
        if m == 1:
            left = [0]
        else:
            left = [_rnd(i * (n_slots - 1) / (k - 1)) for i in range(m)]
        return left + [n_slots - 1 - i for i in reversed(left)]
    m = (k - 1) // 2
    # near-symmetric: mirrored pairs on the left half + one centre-leaning slot
    center_left = max(0, n_slots // 2 - 1)
    if m == 0:
        return [center_left]
    if m == 1 or center_left == 0:
        left = [0]
    else:
        left = [_rnd(i * (center_left - 1) / (m - 1)) for i in range(m)]
    while left and left[-1] >= center_left:
        left[-1] -= 1
    return left + [center_left] + [n_slots - 1 - i for i in reversed(left)]


def apportion(k: int, caps: list[int], weights: list[float] | None = None) -> list[int]:
    """Largest-remainder apportionment of ``k`` bounded by ``caps``."""
    n = len(caps)
    quotas = [0] * n
    if k <= 0 or not caps:
        return quotas
    total_cap = sum(caps)
    if k >= total_cap:
        return list(caps)
    w = weights or [float(c) for c in caps]
    total_w = sum(w) or 1.0
    raw = [k * w[i] / total_w for i in range(n)]
    quotas = [min(caps[i], int(math.floor(raw[i] + 1e-9))) for i in range(n)]
    # deterministic tie-break: rotate with every odd overflow so equal opposite
    # rows alternate which side takes the extra item.
    shift = (k // 2) % max(1, n)
    guard = 0
    while sum(quotas) < k and guard < 1000:
        guard += 1
        candidates = [i for i in range(n) if quotas[i] < caps[i]]
        if not candidates:
            break
        best = sorted(
            candidates,
            key=lambda i: (-(raw[i] - quotas[i]), (i - shift) % n),
        )[0]
        quotas[best] += 1
    return quotas


# ---------------------------------------------------------------------------
# spec -> slots / presets
# ---------------------------------------------------------------------------


def _group_slots(group: dict[str, Any]) -> list[list[float]]:
    kind = str(group.get("kind") or "line")
    if kind == "points":
        return [[float(p[0]), float(p[1]), float(p[2])] for p in group.get("points") or []]
    if kind == "line":
        ax, az = (float(v) for v in group["from"])
        bx, bz = (float(v) for v in group["to"])
        n = max(1, int(group.get("n") or 1))
        yaw = float(group.get("yaw") or 0.0)
        if n == 1:
            return [[round((ax + bx) / 2.0, 3), round((az + bz) / 2.0, 3), yaw]]
        return [
            [
                round(ax + (bx - ax) * i / (n - 1), 3),
                round(az + (bz - az) * i / (n - 1), 3),
                yaw,
            ]
            for i in range(n)
        ]
    if kind == "arc":
        cx, cz = float(group.get("cx") or 0.0), float(group.get("cz") or 0.0)
        r = float(group["r"])
        a0, a1 = float(group["a0"]), float(group["a1"])
        n = max(1, int(group.get("n") or 1))
        points: list[list[float]] = []
        for i in range(n):
            ang = math.radians(a0 + (a1 - a0) * (i / (n - 1) if n > 1 else 0.5))
            x = cx + math.cos(ang) * r
            z = cz + math.sin(ang) * r
            yaw = math.degrees(math.atan2(-(cx - x), -(cz - z)))
            points.append([round(x, 3), round(z, 3), round(yaw, 2)])
        return points
    if kind == "point":
        return [[float(group["x"]), float(group["z"]), float(group.get("yaw") or 0.0)]]
    raise ValueError(f"unknown group kind {kind!r}")


def _ring_pick(entries: list[dict[str, Any]], k: int, prefer_deg: float = 0.0) -> list[int]:
    """Pick k slots around a ring as evenly as the free arcs allow.

    ``entries`` carry ``index`` and ``angle`` (degrees).  We scan ideal k-gon
    orientations in 1-degree steps, snap each target to the nearest unused
    slot, and score the result by angular deviation plus a mild reflection-
    symmetry term so mirrored arc layouts stay mirrored.
    """
    n = len(entries)
    if k <= 0 or n == 0:
        return []
    if k >= n:
        return [e["index"] for e in entries]
    angles = [e["angle"] % 360.0 for e in entries]

    def cdist(a: float, b: float) -> float:
        d = (a - b) % 360.0
        return d if d <= 180.0 else d - 360.0

    def symmetry_cost(sel_angles: list[float]) -> float:
        # best reflection axis through the centre; measure how far the set is
        # from being mirrored about its own best axis.
        best = 1e9
        axes = []
        for a in sel_angles:
            for b in sel_angles:
                axes.append(((a + b) * 0.5) % 180.0)
        for ax in axes:
            total = 0.0
            for a in sel_angles:
                mirror = (2.0 * ax - a) % 360.0
                total += min(abs(cdist(a, x)) for x in sel_angles)
            best = min(best, total / max(1, len(sel_angles)))
        return best

    phases: list[tuple[float, float, list[int]]] = []
    for step in range(360):
        phase = float(step)
        targets = [(phase + j * 360.0 / k) % 360.0 for j in range(k)]
        used: set[int] = set()
        sel: list[int] = []
        dev = 0.0
        ok = True
        order = sorted(range(k), key=lambda j: (targets[j] - phase) % 360.0)
        for j in order:
            t = targets[j]
            cand = sorted(
                (i for i in range(n) if i not in used),
                key=lambda i: (abs(cdist(angles[i], t)), i),
            )
            if not cand:
                ok = False
                break
            pick = cand[0]
            used.add(pick)
            sel.append(pick)
            dev += cdist(angles[pick], t) ** 2
        if ok:
            phases.append((dev, phase, sel))
    phases.sort(key=lambda item: (item[0], item[1]))
    best_score = 1e18
    best_sel: list[int] | None = None
    for dev, phase, sel in phases[:max(24, k * 2)]:
        sel_angles = [angles[i] for i in sel]
        sym = symmetry_cost(sel_angles)
        pref = 0.0
        if k == 1:
            pref = abs(cdist(sel_angles[0], prefer_deg)) * 0.05
        score = dev + sym * sym * 0.15 + pref
        if score < best_score - 1e-6:
            best_score = score
            best_sel = sel[:]
    if best_sel is None:
        best_sel = [e["index"] for e in entries[:k]]
    angle_by_idx = {e["index"]: e["angle"] for e in entries}
    return sorted(best_sel, key=lambda i: angle_by_idx[i])


def build_room_layout(room_spec: dict[str, Any]) -> dict[str, Any]:
    groups = [g for g in room_spec.get("groups") or [] if isinstance(g, dict)]
    if not groups:
        raise ValueError("no groups")
    slots: list[list[float]] = []
    group_slots: dict[str, list[int]] = {}
    group_order: list[str] = []
    ring_entries: list[dict[str, Any]] = []
    ring_center: tuple[float, float] | None = None
    for index, group in enumerate(groups):
        gid = str(group.get("id") or f"g{index}")
        pts = _group_slots(group)
        if not pts:
            continue
        idxs = []
        for pt in pts:
            idxs.append(len(slots))
            slots.append(pt)
            if str(group.get("kind")) == "arc":
                cx = float(group.get("cx") or 0.0)
                cz = float(group.get("cz") or 0.0)
                ring_center = (cx, cz)
                ang = math.degrees(math.atan2(pt[1] - cz, pt[0] - cx)) % 360.0
                ring_entries.append({"index": idxs[-1], "angle": ang})
        group_slots[gid] = idxs
        group_order.append(gid)
    strategy = str(room_spec.get("strategy") or "balanced")
    total = len(slots)
    presets: list[list[int]] = [[]]
    if strategy == "ring" and ring_entries:
        ring_entries.sort(key=lambda e: e["angle"])
        prefer = float(room_spec.get("prefer_deg", 180.0))
        for k in range(1, total + 1):
            presets.append(_ring_pick(ring_entries, k, prefer))
        return {
            "mode": "presets",
            "slots": slots,
            "presets": presets,
            "slot_groups": {gid: group_slots[gid] for gid in group_order},
        }
    overrides = room_spec.get("quota_overrides") or {}
    weights_raw = room_spec.get("weights") or {}
    tiers: dict[int, list[str]] = {}
    for group, gid in zip([g for g in groups if _group_slots(g)], group_order):
        tier = int(group.get("tier") or 1)
        tiers.setdefault(tier, []).append(gid)
    caps_by_id = {gid: len(group_slots[gid]) for gid in group_order}
    side_by_gid: dict[str, str] = {}
    for group, gid in zip([g for g in groups if _group_slots(g)], group_order):
        side = str(group.get("side") or "").upper()
        if side in ("L", "R"):
            side_by_gid[gid] = side
    sides_active = len(set(side_by_gid.values())) == 2 and len(side_by_gid) == len(group_order)

    def fill_tier_groups(k: int, gids: list[str]) -> dict[str, int]:
        out = {gid: 0 for gid in gids}
        remaining = k
        tier_map: dict[int, list[str]] = {}
        # group tiers by original group metadata
        meta = {gid_: g for gid_, g in zip(group_order, [g for g in groups if _group_slots(g)])}
        for gid in gids:
            tier_map.setdefault(int(meta[gid].get("tier") or 1), []).append(gid)
        for tier in sorted(tier_map):
            tids = tier_map[tier]
            tcaps = [caps_by_id[g] for g in tids]
            tcap = sum(tcaps)
            take = min(remaining, tcap)
            if take <= 0:
                break
            if take >= tcap:
                for gid, c in zip(tids, tcaps):
                    out[gid] = c
            else:
                tw = [float(weights_raw.get(gid, c)) for gid, c in zip(tids, tcaps)]
                quotas = apportion(take, tcaps, tw)
                for gid, q in zip(tids, quotas):
                    out[gid] = q
            remaining -= take
            if remaining <= 0:
                break
        return out

    for k in range(1, total + 1):
        override = overrides.get(str(k)) or overrides.get(k)
        if isinstance(override, dict):
            quotas_by_id = {gid: int(override.get(gid, 0)) for gid in group_order}
        elif sides_active:
            l_ids = [g for g in group_order if side_by_gid.get(g) == "L"]
            r_ids = [g for g in group_order if side_by_gid.get(g) == "R"]
            cap_l, cap_r = sum(caps_by_id[g] for g in l_ids), sum(caps_by_id[g] for g in r_ids)
            q_l = (k + 1) // 2
            q_r = k // 2
            if q_l > cap_l:
                q_r += q_l - cap_l
                q_l = cap_l
            if q_r > cap_r:
                q_l += q_r - cap_r
                q_r = cap_r
            quotas_by_id = {gid: 0 for gid in group_order}
            quotas_by_id.update(fill_tier_groups(q_l, l_ids))
            quotas_by_id.update(fill_tier_groups(q_r, r_ids))
        elif strategy == "priority":
            remaining = k
            quotas_by_id = {}
            for gid in group_order:
                take = min(len(group_slots[gid]), remaining)
                quotas_by_id[gid] = take
                remaining -= take
        else:
            # tier cascade: fill tier 1 before touching tier 2, etc.
            quotas_by_id = fill_tier_groups(k, group_order)
        selected: list[int] = []
        for gid in group_order:
            idxs = group_slots[gid]
            take = max(0, min(len(idxs), int(quotas_by_id.get(gid, 0))))
            for local in pick_symmetric(len(idxs), take):
                selected.append(idxs[local])
        presets.append(selected)
    return {
        "mode": "presets",
        "slots": slots,
        "presets": presets,
        "doors": room_spec.get("doors") or [],
        "slot_groups": {gid: group_slots[gid] for gid in group_order},
    }


def load_specs() -> dict[str, dict[str, Any]]:
    if SPEC_PATH.is_file():
        return json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    return {}


def active_rooms(venue: str) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    payload = json.loads((ROOT / "godot" / "venues" / venue / "venue.json").read_text(encoding="utf-8"))
    rooms = [
        r for r in payload.get("rooms", [])
        if isinstance(r, dict) and r.get("role") in EXHIBIT_ROLES and r.get("layout", {}).get("mode") != "none"
    ]
    return payload, rooms


def seed_spec(venue: str) -> dict[str, Any]:
    """Seed initial groups from the legacy dynamic rows (one per valid span)."""
    payload, rooms = active_rooms(venue)
    ctx = VenueLayout(payload)
    out: dict[str, Any] = {}
    for r in rooms:
        rid = str(r["id"])
        layout = r.get("layout") or {}
        if layout.get("mode") == "none" or rid in ("vestibule", "gatehouse", "entry_hall"):
            continue
        segs = ctx.segments(rid)
        if not segs:
            continue
        groups = []
        for i, seg in enumerate(segs):
            if seg.arc:
                groups.append({
                    "id": f"arc{i}",
                    "kind": "arc",
                    "cx": round(seg.cx, 3),
                    "cz": round(seg.cz, 3),
                    "r": round(seg.radius, 3),
                    "a0": round(math.degrees(seg.a0), 2),
                    "a1": round(math.degrees(seg.a1), 2),
                    "n": int(seg.capacity),
                })
            else:
                groups.append({
                    "id": f"row{i}",
                    "kind": "line",
                    "from": [round(seg.ax, 3), round(seg.az, 3)],
                    "to": [round(seg.bx, 3), round(seg.bz, 3)],
                    "yaw": round(seg.yaw, 1),
                    "n": int(seg.capacity),
                })
        out[rid] = {"strategy": "balanced", "groups": groups}
    return out


def check_room(ctx: VenueLayout, rid: str, built: dict[str, Any], radius: float = 0.82) -> list[str]:
    issues: list[str] = []
    room = ctx.room(rid)
    if room is None:
        return [f"{rid}: unknown room"]
    slots = built["slots"]
    presets = built["presets"]
    door_clear = float(room.layout.get("door_clear") or 0.0)
    if door_clear <= 0:
        door_clear = 1.3 + radius + 0.75
    for si, (x, z, yaw) in enumerate(slots):
        if not ctx._valid_point(room, x, z, radius, door_clear):
            issues.append(f"slot {si} ({x:.2f},{z:.2f}) invalid (wall/obstacle/door/sign)")
    if len(presets) < 2:
        issues.append("presets empty")
        return issues
    max_preset = max(len(p) for p in presets)
    for k, preset in enumerate(presets):
        if len(preset) != k:
            issues.append(f"preset[{k}] has {len(preset)} slots")
        if len(set(preset)) != len(preset):
            issues.append(f"preset[{k}] repeats a slot")
        pts = [slots[i] for i in preset if 0 <= i < len(slots)]
        for a in range(len(pts)):
            for b in range(a + 1, len(pts)):
                d = math.hypot(pts[a][0] - pts[b][0], pts[a][1] - pts[b][1])
                if d < 2 * radius + 0.05:
                    issues.append(f"preset[{k}] slots too close ({d:.2f}m)")
        for x, z, _yaw in pts:
            if not ctx._valid_point(room, x, z, radius, door_clear):
                issues.append(f"preset[{k}] invalid slot ({x:.2f},{z:.2f})")
    if max_preset != len(presets) - 1:
        issues.append(f"max preset has {max_preset}, table has {len(presets) - 1}")
    return issues[:30]


def write_layouts(specs: dict[str, Any]) -> None:
    for venue in VENUES:
        path = ROOT / "godot" / "venues" / venue / "venue.json"
        payload = json.loads(path.read_text(encoding="utf-8"))
        venue_spec = specs.get(venue) or {}
        for room in payload.get("rooms", []):
            if not isinstance(room, dict):
                continue
            rid = str(room.get("id") or "")
            spec = venue_spec.get(rid)
            if spec is None:
                continue
            built = build_room_layout(spec)
            old = room.get("layout") if isinstance(room.get("layout"), dict) else {}
            new_layout = {k: v for k, v in old.items() if k in ("door_clear",)}
            new_layout["mode"] = "presets"
            new_layout["slots"] = built["slots"]
            new_layout["presets"] = built["presets"]
            if built.get("doors"):
                new_layout["doors"] = built["doors"]
            room["layout"] = new_layout
        path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"baked {venue}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--build-spec", action="store_true")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--preview", default="")
    args = ap.parse_args()
    if args.build_spec:
        specs = {v: seed_spec(v) for v in VENUES}
        SPEC_PATH.write_text(json.dumps(specs, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print("seeded", SPEC_PATH)
        return 0
    specs = load_specs()
    if not specs:
        print("no specs; run --build-spec first")
        return 1
    total_issues = 0
    for venue in VENUES:
        payload = json.loads((ROOT / "godot" / "venues" / venue / "venue.json").read_text(encoding="utf-8"))
        ctx = VenueLayout(payload)
        for rid, spec in (specs.get(venue) or {}).items():
            built = build_room_layout(spec)
            issues = check_room(ctx, rid, built)
            caps = [len(g) for g in built["slot_groups"].values()]
            print(f"{venue:8s} {rid:18s} slots={len(built['slots']):2d} groups={caps} presets={len(built['presets'])-1} issues={len(issues)}")
            for issue in issues[:6]:
                print("   !", issue)
            total_issues += len(issues)
    print("TOTAL ISSUES =", total_issues)
    if args.write:
        write_layouts(specs)
    return 1 if total_issues else 0


if __name__ == "__main__":
    raise SystemExit(main())
