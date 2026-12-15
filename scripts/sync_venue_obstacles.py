"""把场馆场景里的落地装饰/家具同步进 venue.json 的 floor_obstacles。

用法（先由 Godot 导出装饰清单）：
    .venv/Scripts/python.exe scripts/sync_venue_obstacles.py \
        --inventory tmp/venue-inventory --venues godot/venues --apply

清单来源：godot/tools/venue_decor_inventory.gd（--audit-no-batch 运行）。
规则：
- 只处理可能布展的房间（role 不是 service/exterior/reading）。
- 只取贴地的装饰簇（底面在楼层标高 +0.65 m 内、与 [floor+0.1, floor+1.25]
  高度带相交、水平占地 >= 0.06 m² 且两边 >= 0.12 m）。
- 排除建筑构件/灯具/栏杆等细线构件。
- 每个簇按外接矩形外扩 0.12 m 写为 rect 禁区；重叠的合并。
- 已被现有禁区完全包住的跳过。
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

MARGIN = 0.12
SKIP_WORDS = (
    "rail", "handrail", "post", "stair", "step", "riser", "tread", "curb",
    "grille", "soffit", "beam", "cable", "track", "diffuser", "lens", "cove",
    "fascia", "trim", "mullion", "sill", "casing", "reveal", "inlay", "joint",
    "seam", "window", "door", "glass", "skylight", "mirror",
)
DISPLAY_ROLES = {"gallery", "open", "foyer"}


def _room_for(venue: dict, cx: float, cz: float, bottom: float) -> dict | None:
    cands = []
    for room in venue.get("rooms", []):
        if not isinstance(room, dict):
            continue
        bounds = room.get("bounds") or []
        if len(bounds) != 4:
            continue
        x1, x2 = sorted((float(bounds[0]), float(bounds[2])))
        z1, z2 = sorted((float(bounds[1]), float(bounds[3])))
        ox = max(x1 - cx, 0.0, cx - x2)
        oz = max(z1 - cz, 0.0, cz - z2)
        outside = math.hypot(ox, oz)
        if outside > 0.7:
            continue
        fy = float(room.get("floor_y") or 0.0)
        if bottom < fy - 0.35 or bottom > fy + 0.65:
            continue
        cands.append((round(outside, 3), abs(bottom - fy), room))
    if not cands:
        return None
    # 先看台座中心是否严格落在房间内（贴着两房共享边时别被相邻房间抢走），
    # 再看楼层是否吻合。
    cands.sort(key=lambda item: (item[0], item[1]))
    return cands[0][2]


def _covered_by_existing(venue: dict, room_id: str, rect: tuple[float, float, float, float]) -> bool:
    x1, z1, x2, z2 = rect
    for obs in venue.get("floor_obstacles", []):
        if str(obs.get("room") or "") != room_id:
            continue
        shape = str(obs.get("shape") or "")
        if shape == "rect":
            b = obs.get("bounds") or []
            if len(b) != 4:
                continue
            ox1, ox2 = sorted((float(b[0]), float(b[2])))
            oz1, oz2 = sorted((float(b[1]), float(b[3])))
            if x1 >= ox1 - 0.03 and x2 <= ox2 + 0.03 and z1 >= oz1 - 0.03 and z2 <= oz2 + 0.03:
                return True
        elif shape == "circle":
            c = obs.get("center") or []
            if len(c) < 2:
                continue
            r = float(obs.get("radius") or 0.0)
            if all(math.hypot(x - float(c[0]), z - float(c[1])) <= r + 0.04
                   for x in (x1, x2) for z in (z1, z2)):
                return True
    return False


def _merge(rects: list[tuple[float, float, float, float]]) -> list[tuple[float, float, float, float]]:
    out: list[tuple[float, float, float, float]] = []
    for rect in rects:
        x1, z1, x2, z2 = rect
        merged = True
        while merged:
            merged = False
            nxt = []
            for ox1, oz1, ox2, oz2 in out:
                if x1 <= ox2 + 0.02 and ox1 <= x2 + 0.02 and z1 <= oz2 + 0.02 and oz1 <= z2 + 0.02:
                    x1, z1 = min(x1, ox1), min(z1, oz1)
                    x2, z2 = max(x2, ox2), max(z2, oz2)
                    merged = True
                else:
                    nxt.append((ox1, oz1, ox2, oz2))
            out = nxt
        out.append((x1, z1, x2, z2))
    return out


def sync_venue(venue_id: str, inventory_dir: Path, venues_dir: Path, apply: bool) -> None:
    venue_path = venues_dir / venue_id / "venue.json"
    inventory_path = inventory_dir / f"{venue_id}.json"
    if not venue_path.is_file() or not inventory_path.is_file():
        print(f"{venue_id}: missing venue.json or inventory, skipped")
        return
    venue = json.loads(venue_path.read_text(encoding="utf-8"))
    inventory = json.loads(inventory_path.read_text(encoding="utf-8"))
    rooms = {str(r.get("id") or ""): r for r in venue.get("rooms", []) if isinstance(r, dict)}
    obstacles = venue.setdefault("floor_obstacles", [])
    per_room: dict[str, list[tuple[float, float, float, float]]] = {}
    notes: dict[str, set[str]] = {}
    for cluster in inventory.get("clusters", []):
        name = str(cluster.get("name") or "")
        source = str(cluster.get("source") or "")
        if source in ("VenueSigns", "RoomSigns"):
            continue
        low = name.lower()
        if any(word in low for word in SKIP_WORDS):
            continue
        aabb = cluster.get("aabb") or []
        if len(aabb) != 6:
            continue
        x, y, z, sx, sy, sz = (float(v) for v in aabb)
        pole_like = sy >= 0.8 and min(sx, sz) >= 0.08 and sx * sz >= 0.015
        if not pole_like and (sx < 0.12 or sz < 0.12 or sx * sz < 0.06):
            continue
        cx, cz = x + sx * 0.5, z + sz * 0.5
        room = _room_for(venue, cx, cz, y)
        if not room or str(room.get("role") or "") not in DISPLAY_ROLES:
            continue
        fy = float(room.get("floor_y") or 0.0)
        if y + sy < fy + 0.12 or y > fy + 1.25:
            continue
        if y > fy + 0.65:
            continue
        pad = max(MARGIN, 0.25 - min(sx, sz) * 0.5) if pole_like else MARGIN
        x1, z1 = x - pad, z - pad
        x2, z2 = x + sx + pad, z + sz + pad
        if _covered_by_existing(venue, str(room["id"]), (x1, z1, x2, z2)):
            continue
        per_room.setdefault(str(room["id"]), []).append((x1, z1, x2, z2))
        notes.setdefault(str(room["id"]), set()).add(name.split("[")[0])

    added = 0
    for room_id, rects in sorted(per_room.items()):
        for x1, z1, x2, z2 in _merge(rects):
            if _covered_by_existing(venue, room_id, (x1, z1, x2, z2)):
                continue
            if not apply:
                print(f"  {venue_id}/{room_id}: would add rect [{x1:.2f}, {z1:.2f}, {x2:.2f}, {z2:.2f}] <- {','.join(sorted(notes[room_id])[:4])}")
                continue
            obstacles.append({
                "room": room_id,
                "shape": "rect",
                "bounds": [round(x1, 2), round(z1, 2), round(x2, 2), round(z2, 2)],
                "note": "落地装饰占位：" + "/".join(sorted(notes[room_id])[:4]),
            })
            added += 1
    print(f"{venue_id}: +{added} obstacles (total {len(obstacles)})")
    if apply and added:
        venue_path.write_text(json.dumps(venue, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory", default="tmp/venue-inventory")
    parser.add_argument("--venues", default="godot/venues")
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    inventory_dir = Path(args.inventory)
    venues_dir = Path(args.venues)
    venue_ids = [args.only] if args.only else [
        "museum", "gallery", "tech", "campus", "modern", "chinese"
    ]
    for venue_id in venue_ids:
        sync_venue(venue_id, inventory_dir, venues_dir, args.apply)


if __name__ == "__main__":
    main()
