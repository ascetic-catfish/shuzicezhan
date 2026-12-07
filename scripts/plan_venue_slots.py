# -*- coding: utf-8 -*-
"""Plan per-venue extra exhibit slots (extend anchors from 13-14 to 30 total).

Extra slots are hand-planned per venue structure:
  * wall slots extend an existing wall plane (same y / same offset from the
    wall surface), sliding along the wall tangent with ~3-4 m spacing;
  * standing slots (plinth) sit in open floor areas away from the tour path;
  * everything is validated against room bounds, slot spacing and tour
    clearance before being written into venue.json as "extra_slots".
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

VENUE_DIR = Path(r"D:/szcz-godot/godot/venues")

# id -> (kind, room, [x, y, z], yaw_deg)
EXTRA_SLOTS: dict[str, list[tuple]] = {
    # ---------------------------------------------------------------- museum
    "museum": [
        ("foyer_wall_02", "wall", "entrance_foyer", [-6.82, 0.0, 19.9], -90.0),
        ("foyer_wall_03", "wall", "entrance_foyer", [6.82, 0.0, 21.5], 90.0),
        ("central_wall_02", "wall", "central_hall", [-4.2, 0.0, -1.82], 180.0),
        ("central_plinth_02", "plinth", "central_hall", [-9.5, 0.0, 6.5], -90.0),
        ("west_wall_02", "wall", "west_wing", [-27.4, 0.0, 2.18], 180.0),
        ("west_wall_03", "wall", "west_wing", [-20.6, 0.0, 2.18], 180.0),
        ("west_plinth_02", "plinth", "west_wing", [-21.0, 0.0, 9.0], -90.0),
        ("east_wall_02", "wall", "east_wing", [27.4, 0.0, 2.18], 180.0),
        ("east_wall_03", "wall", "east_wing", [20.6, 0.0, 2.18], 180.0),
        ("east_plinth_02", "plinth", "east_wing", [21.0, 0.0, 9.0], 90.0),
        ("rear_wall_02", "wall", "rear_hall", [-5.6, 0.0, -15.79], 180.0),
        ("rear_wall_03", "wall", "rear_hall", [5.6, 0.0, -15.79], 180.0),
        ("gallery_wall_02", "wall", "upper_gallery", [-12.82, 6.6, 5.5], -90.0),
        ("gallery_plinth_02", "plinth", "upper_gallery", [-11.2, 6.6, 8.0], -90.0),
        ("special_wall_02", "wall", "special_exhibition", [-5.6, 6.6, -15.79], 180.0),
        ("special_wall_03", "wall", "special_exhibition", [5.6, 6.6, -15.79], 180.0),
    ],
    # ---------------------------------------------------------------- gallery
    "gallery": [
        ("approach_wall_01", "wall", "approach", [-6.82, 0.0, 15.5], -90.0),
        ("seq1_wall_west_02", "wall", "seq1", [-6.3, 0.0, 3.15], -90.0),
        ("seq1_wall_east_02", "wall", "seq1", [6.3, 0.0, 3.4], 90.0),
        ("seq1_wall_north_02", "wall", "seq1", [2.8, 0.0, 2.72], 180.0),
        ("seq1_plinth_02", "plinth", "seq1", [-3.0, 0.0, 6.8], 180.0),
        ("seq2_wall_west", "wall", "seq2", [-4.82, 0.0, 0.8], -90.0),
        ("seq2_wall_east", "wall", "seq2", [4.82, 0.0, 0.8], 90.0),
        ("tall_wall_west_02", "wall", "tall_room", [-7.8, 0.0, -5.0], -90.0),
        ("tall_wall_west_03", "wall", "tall_room", [-7.8, 0.0, -10.8], -90.0),
        ("tall_wall_east", "wall", "tall_room", [7.8, 0.0, -7.5], 90.0),
        ("tall_plinth_02", "plinth", "tall_room", [4.5, 0.0, -10.0], 180.0),
        ("court_wall_south_02", "wall", "courtyard", [11.0, 0.0, -3.22], 0.0),
        ("court_wall_south_03", "wall", "courtyard", [18.6, 0.0, -3.22], 0.0),
        ("court_plinth_02", "plinth", "courtyard", [18.0, 0.0, -8.0], 180.0),
        ("mezz_wall_north_02", "wall", "mezzanine", [15.5, 3.9, -15.42], 180.0),
        ("mezz_wall_east_02", "wall", "mezzanine", [19.78, 3.9, -11.2], 90.0),
        ("mezz_plinth_02", "plinth", "mezzanine", [16.5, 3.9, -12.8], 180.0),
    ],
    # ---------------------------------------------------------------- modern
    "modern": [
        ("plaza_wall_west", "wall", "entry_plaza", [-5.82, 0.0, 12.0], -90.0),
        ("plaza_wall_east", "wall", "entry_plaza", [5.82, 0.0, 12.0], 90.0),
        ("atrium_wall_west_02", "wall", "atrium", [-5.82, 0.0, -6.5], -90.0),
        ("atrium_wall_north_02", "wall", "atrium", [-3.0, 0.0, -11.82], 180.0),
        ("atrium_plinth_02", "plinth", "atrium", [2.8, 0.0, -6.0], 180.0),
        ("north_court_wall", "wall", "north_court", [0.0, 0.0, -17.82], 0.0),
        ("west_hall_wall_02", "wall", "west_volume", [-19.28, 0.0, -12.5], -90.0),
        ("west_hall_wall_03", "wall", "west_volume", [-19.28, 0.0, -3.5], -90.0),
        ("west_hall_plinth_02", "plinth", "west_volume", [-13.0, 0.0, -3.0], 180.0),
        ("west_mezz_wall_02", "wall", "west_mezzanine", [-19.28, 4.0, 2.0], -90.0),
        ("west_mezz_plinth_02", "plinth", "west_mezzanine", [-12.5, 4.0, 6.5], 180.0),
        ("east_gallery_wall_02", "wall", "east_volume", [18.78, 0.0, -9.0], 90.0),
        ("east_gallery_wall_03", "wall", "east_volume", [18.78, 0.0, 2.0], 90.0),
        ("east_gallery_plinth_02", "plinth", "east_volume", [13.0, 0.0, -9.0], 180.0),
        ("east_upper_wall_02", "wall", "east_upper_hall", [18.78, 4.0, -4.0], 90.0),
        ("east_upper_plinth_02", "plinth", "east_upper_hall", [12.0, 4.0, -7.0], 180.0),
        ("south_terrace_wall", "wall", "south_terrace", [12.5, 0.0, 17.02], 180.0),
    ],
    # ---------------------------------------------------------------- tech
    "tech": [
        ("plaza_wall_west", "wall", "approach_plaza", [-8.2, 0.0, 29.5], -90.0),
        ("plaza_wall_east", "wall", "approach_plaza", [8.2, 0.0, 29.5], 90.0),
        ("plaza_wall_north", "wall", "approach_plaza", [-5.0, 0.0, 25.98], 180.0),
        ("tunnel_wall_west_02", "wall", "media_tunnel", [-2.37, 0.0, 20.6], -90.0),
        ("tunnel_wall_east_02", "wall", "media_tunnel", [2.37, 0.0, 20.6], 90.0),
        ("foyer_wall_west_02", "wall", "ring_foyer", [-7.78, 0.0, 7.5], -90.0),
        ("foyer_wall_west_03", "wall", "ring_foyer", [-7.78, 0.0, 16.5], -90.0),
        ("foyer_plinth_02", "plinth", "ring_foyer", [3.5, 0.0, 11.0], 45.0),
        ("hall_plinth_02", "plinth", "immersion_hall", [0.0, 0.0, -13.0], 180.0),
        ("hall_plinth_03", "plinth", "immersion_hall", [-5.0, 0.0, -10.5], 180.0),
        ("hall_plinth_04", "plinth", "immersion_hall", [5.0, 0.0, -10.5], 180.0),
        ("hall_plinth_05", "plinth", "immersion_hall", [-6.0, 0.0, -15.0], 180.0),
        ("stair_annex_wall", "wall", "stair_annex", [13.0, 0.0, 9.28], 180.0),
        ("upper_gallery_wall_west", "wall", "upper_gallery", [-7.78, 4.2, 12.0], -90.0),
        ("upper_gallery_wall_east", "wall", "upper_gallery", [7.78, 4.2, 12.0], 90.0),
        ("upper_gallery_plinth", "plinth", "upper_gallery", [0.0, 4.2, 9.0], 180.0),
    ],
    # ---------------------------------------------------------------- campus
    "campus": [
        ("forecourt_wall", "wall", "forecourt", [-8.0, 0.0, 26.32], 180.0),
        ("entry_wall_west_02", "wall", "entry_hall", [-5.75, 0.0, 17.9], -90.0),
        ("entry_wall_east", "wall", "entry_hall", [5.75, 0.0, 15.4], 90.0),
        ("entry_wall_east_02", "wall", "entry_hall", [5.75, 0.0, 13.0], 90.0),
        ("entry_plinth_02", "plinth", "entry_hall", [-3.6, 0.0, 15.2], 180.0),
        ("courtyard_south_wall_w", "wall", "courtyard", [-4.5, 0.0, -1.82], 0.0),
        ("courtyard_south_wall_e", "wall", "courtyard", [4.5, 0.0, -1.82], 0.0),
        ("courtyard_plinth_02", "plinth", "courtyard", [6.3, 0.0, 9.9], 90.0),
        ("honor_wall_c", "wall", "honor_corridor", [-17.75, 0.0, 7.6], -90.0),
        ("honor_wall_d", "wall", "honor_corridor", [-17.75, 0.0, 2.4], -90.0),
        ("honor_plinth", "plinth", "honor_corridor", [-12.5, 0.0, 5.0], 0.0),
        ("club_wall_north", "wall", "club_gallery", [13.5, 0.0, 11.82], 180.0),
        ("club_wall_east", "wall", "club_gallery", [17.82, 0.0, 5.0], -90.0),
        ("club_plinth", "plinth", "club_gallery", [13.0, 0.0, 7.5], 180.0),
        ("auditorium_wall_west_02", "wall", "auditorium", [-17.21, 0.0, -11.5], -90.0),
        ("honor_gallery_wall_02", "wall", "honor_gallery", [-17.75, 3.8, 4.0], -90.0),
        ("reading_wall_c", "wall", "reading_gallery", [17.75, 3.8, 9.5], 90.0),
    ],
    # ---------------------------------------------------------------- chinese
    "chinese": [
        ("approach_wall_west", "wall", "approach", [-7.82, 0.0, 17.0], -90.0),
        ("courtyard_north_wall_w", "wall", "courtyard", [-5.0, 0.0, 12.82], 180.0),
        ("courtyard_north_wall_e", "wall", "courtyard", [5.0, 0.0, 12.82], 180.0),
        ("courtyard_plinth_02", "plinth", "courtyard", [5.0, 0.0, 8.3], 180.0),
        ("corridor_west_wall_02", "wall", "west_corridor", [-12.62, 0.0, 5.5], -90.0),
        ("corridor_west_wall_03", "wall", "west_corridor", [-12.62, 0.0, 11.5], -90.0),
        ("corridor_east_wall_02", "wall", "east_corridor", [12.62, 0.0, 5.5], 90.0),
        ("corridor_east_wall_03", "wall", "east_corridor", [12.62, 0.0, 11.5], 90.0),
        ("hall_front_wall_w", "wall", "main_hall", [-9.5, 0.0, 4.3], 180.0),
        ("hall_front_wall_e", "wall", "main_hall", [9.5, 0.0, 4.3], 180.0),
        ("hall_west_wall_02", "wall", "main_hall", [-12.74, 0.0, -4.5], -90.0),
        ("hall_plinth_02", "plinth", "main_hall", [-7.5, 0.0, 1.5], 180.0),
        ("upper_wall_west_02", "wall", "upper_loft", [-8.0, 3.8, -6.76], 180.0),
        ("upper_wall_east_02", "wall", "upper_loft", [8.0, 3.8, -6.76], 180.0),
        ("garden_wall_west", "wall", "rear_garden", [-10.82, 0.0, -10.8], -90.0),
        ("garden_wall_east", "wall", "rear_garden", [10.82, 0.0, -10.8], 90.0),
        ("garden_plinth_02", "plinth", "rear_garden", [5.0, 0.0, -11.3], 180.0),
    ],
}

KIND_CN = {"wall": "墙面", "plinth": "台座", "vitrine": "展柜", "floor": "地面"}
MIN_SPACING_STANDING = 3.0   # standing vs standing (same floor)
MIN_SPACING_WALL_PLANE = 2.4  # wall vs wall on the same wall plane
MIN_SPACING_MIXED = 1.5      # wall vs standing, or walls on different planes
MIN_TOUR_CLEARANCE = 2.0     # standing slot vs tour polyline (horizontal)
FLOOR_Y_TOLERANCE = 1.0      # slots on different levels don't constrain each other


def wall_inner_offset(spec: dict) -> float:
    """Offset from the room-boundary wall plane the venue convention uses.

    Wall anchors sit slightly inside the room; each venue's existing anchors
    already encode the convention, so new slots reuse the offset of the anchor
    they extend (the caller guarantees the same wall plane)."""
    return 0.0  # informational only; extra slots reuse explicit coordinates


def seg_dist(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> float:
    vx, vz = bx - ax, bz - az
    wx, wz = px - ax, pz - az
    denom = vx * vx + vz * vz
    t = 0.0 if denom == 0 else max(0.0, min(1.0, (wx * vx + wz * vz) / denom))
    dx, dz = wx - t * vx, wz - t * vz
    return math.hypot(dx, dz)


def validate(venue_id: str, data: dict, extras: list[dict]) -> list[str]:
    problems: list[str] = []
    rooms: dict[str, list[list]] = {}
    for r in data.get("rooms", []):
        rooms[r["id"]] = [r["bounds"]]
    # circulation areas (e.g. the museum upper gallery) are not "rooms" but
    # their bounds still constrain slot placement.
    for c in data.get("circulation", []):
        rects = c.get("bounds", [])
        if rects and isinstance(rects[0], list):
            rooms.setdefault(c["id"], []).extend(rects)
    tour_raw = data.get("tour", {})
    points = tour_raw.get("points", []) if isinstance(tour_raw, dict) else []
    for e in extras:
        rects = rooms.get(e["room"])
        if not rects:
            problems.append(f"{venue_id}:{e['id']} 房间不存在 {e['room']}")
            continue
        inside = False
        for b in rects:
            if b[0] - 0.35 <= e["position"][0] <= b[2] + 0.35 and b[1] - 0.35 <= e["position"][2] <= b[3] + 0.35:
                inside = True
                break
        if not inside:
            problems.append(f"{venue_id}:{e['id']} 超出房间 {e['room']} 边界 {rects}")
        # standing slots must not sit inside a wall
        if e["kind"] in ("plinth", "vitrine"):
            b = rects[0]
            inset = 1.0
            if not (b[0] + inset <= e["position"][0] <= b[2] - inset and b[1] + inset <= e["position"][2] <= b[3] - inset):
                problems.append(f"{venue_id}:{e['id']} 台座太贴墙（需离墙 1m）")
            for i in range(len(points) - 1):
                a, c = points[i], points[i + 1]
                if abs(float(a.get("y", 0)) - e["position"][1]) > 0.6:
                    continue
                d = seg_dist(e["position"][0], e["position"][2], a["x"], a["z"], c["x"], c["z"])
                if d < MIN_TOUR_CLEARANCE:
                    problems.append(
                        f"{venue_id}:{e['id']} 距动线 {d:.2f}m < {MIN_TOUR_CLEARANCE}m")
                    break
    # pairwise spacing (floor-aware)
    all_slots = [
        {"id": a["id"], "kind": a["kind"], "position": a["position"]}
        for a in data.get("anchors", [])
    ] + extras
    for i in range(len(all_slots)):
        for j in range(i + 1, len(all_slots)):
            s1, s2 = all_slots[i], all_slots[j]
            if abs(s1["position"][1] - s2["position"][1]) > FLOOR_Y_TOLERANCE:
                continue  # different floor / level
            d = math.hypot(s1["position"][0] - s2["position"][0], s1["position"][2] - s2["position"][2])
            w1, w2 = s1["kind"] == "wall", s2["kind"] == "wall"
            if w1 and w2:
                same_plane = (
                    abs(s1["position"][0] - s2["position"][0]) < 0.15
                    or abs(s1["position"][2] - s2["position"][2]) < 0.15
                )
                limit = MIN_SPACING_WALL_PLANE if same_plane else MIN_SPACING_MIXED
            elif w1 or w2:
                limit = MIN_SPACING_MIXED
            else:
                limit = MIN_SPACING_STANDING
            if d < limit:
                problems.append(f"{venue_id}: 槽位间距过小 {s1['id']} <-> {s2['id']} = {d:.2f}m (限 {limit})")
    return problems


def main() -> int:
    any_problem = False
    for venue_id, defs in EXTRA_SLOTS.items():
        path = VENUE_DIR / venue_id / "venue.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        existing_ids = {a["id"] for a in data.get("anchors", [])}
        extras = []
        for slot_id, kind, room, position, yaw in defs:
            if slot_id in existing_ids:
                problems = [f"{venue_id}: 槽位 id 与既有锚点冲突：{slot_id}"]
                print("\n".join(problems))
                any_problem = True
                continue
            extras.append({
                "id": slot_id,
                "kind": kind,
                "room": room,
                "position": position,
                "rotation_y_deg": yaw,
                "title": f"{KIND_CN[kind]}扩展槽位 · {slot_id}",
                "placeholder_note": "扩展展陈槽位，尚未绑定展览素材",
                "extra": True,
            })
        problems = validate(venue_id, data, extras)
        total = len(data.get("anchors", [])) + len(extras)
        standing = sum(1 for a in data.get("anchors", []) if a["kind"] != "wall") + sum(
            1 for e in extras if e["kind"] != "wall")
        print(f"[{venue_id}] anchors={len(data.get('anchors', []))} extras={len(extras)} "
              f"total={total} standing={standing} wall={total - standing}")
        if problems:
            any_problem = True
            for p in problems:
                print("  PROBLEM:", p)
            continue
        data["extra_slots"] = extras
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"  wrote {path}")
    return 1 if any_problem else 0


if __name__ == "__main__":
    sys.exit(main())
