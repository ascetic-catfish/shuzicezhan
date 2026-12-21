"""Per-hall exhibition layout engine (stdlib only).

Shared by the planner (backend/app/services/curation_plan.py) and the Godot
bundle exporter (scripts/export_godot_bundle.py) so both sides always agree on
where a pedestal may stand.

Each room in ``venue.json`` may declare a ``layout`` block:

    "layout": {
        "mode": "lines" | "ring" | "circle",   # default: lines if lines given, circle for round rooms, ring otherwise
        "spacing": 2.4,                       # max centre-to-centre pitch along a row
        "radius": 7.6,                        # circle rooms: preferred radius (default circle.placement_radius / band mid)
        "door_clear": 2.6,                    # min distance from a door centre to a pedestal centre
        "wall_pad": 1.35,                     # ring mode: distance from wall to pedestal centre
        "corner_gap": 1.5,                    # ring mode: trim at corners so rows never crowd each other
        "lines": [{"from": [x, z], "to": [x, z], "yaw": 0, "spacing": 2.4}, ...],
        "keep_clear": [{"shape": "rect", "bounds": [x1, z1, x2, z2]}, ...]
    }

`lines` / `keep_clear` also fall back to the legacy ``placement_lines`` /
``floor_obstacles`` fields.  The engine works for any requested count:

* every row (valid uninterrupted span) is found by sampling the line against
  walls, floor obstacles, doors, signage zones and keep-clear zones;
* the requested count is apportioned across rows with a largest-remainder
  quota bounded by each row's capacity;
* points on one row are always placed with one equal pitch (<= spacing),
  centred on the row, so spacing stays even whether the hall holds 2 or 20
  objects;
* every point on one row shares the same yaw (facing the room / aisle).
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import Any, Iterable

DOOR_HALF_WIDTH = 1.3
DEFAULT_SPACING = 2.3
DEFAULT_RADIUS = 0.82  # model pedestal outer circle (conservative for images too)
MIN_PED_GAP = 0.18
DEFAULT_DOOR_CLEAR = 2.6
SAMPLE_STEP = 0.05
CIRCLE_SAMPLES = 720


def _f(value: Any, default: float = 0.0) -> float:
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def _norm_bounds(raw: Any) -> tuple[float, float, float, float] | None:
    if not isinstance(raw, (list, tuple)) or len(raw) != 4:
        return None
    try:
        x1, z1, x2, z2 = (float(value) for value in raw)
    except (TypeError, ValueError):
        return None
    return min(x1, x2), min(z1, z2), max(x1, x2), max(z1, z2)


def _merge_intervals(intervals: Iterable[tuple[float, float]]) -> list[tuple[float, float]]:
    ordered = sorted(intervals)
    merged: list[tuple[float, float]] = []
    for low, high in ordered:
        if merged and low <= merged[-1][1] + 1e-6:
            merged[-1] = (merged[-1][0], max(merged[-1][1], high))
        else:
            merged.append((low, high))
    return merged


@dataclass
class Segment:
    """One usable uninterrupted span along a row (line) or an arc."""

    ax: float
    az: float
    bx: float
    bz: float
    length: float
    yaw: float
    spacing: float
    capacity: int
    arc: bool = False
    cx: float = 0.0
    cz: float = 0.0
    radius: float = 0.0
    a0: float = 0.0
    a1: float = 0.0

    def point_at(self, fraction_or_dist: float, by_distance: bool = True) -> tuple[float, float, float]:
        if self.arc and self.radius > 0.0:
            if by_distance:
                angle = self.a0 + (self.a1 - self.a0) * (fraction_or_dist / max(self.length, 1e-6))
            else:
                angle = self.a0 + (self.a1 - self.a0) * fraction_or_dist
            x = self.cx + math.cos(angle) * self.radius
            z = self.cz + math.sin(angle) * self.radius
            yaw = math.degrees(math.atan2(-(self.cx - x), -(self.cz - z)))
            return x, z, yaw
        if self.length <= 1e-6:
            return self.ax, self.az, self.yaw
        t = (fraction_or_dist / self.length) if by_distance else fraction_or_dist
        t = max(0.0, min(1.0, t))
        return self.ax + (self.bx - self.ax) * t, self.az + (self.bz - self.az) * t, self.yaw


@dataclass
class RoomLayout:
    id: str
    name: str
    role: str
    floor_y: float
    bounds: tuple[float, float, float, float] | None
    circle: dict[str, Any] | None
    layout: dict[str, Any]
    obstacles: list[dict[str, Any]] = field(default_factory=list)
    doors: list[tuple[float, float, float]] = field(default_factory=list)
    door_arcs: list[tuple[float, float]] = field(default_factory=list)
    signage_zones: list[dict[str, float]] = field(default_factory=list)
    slots: list[tuple[float, float, float]] = field(default_factory=list)
    presets: list[list[int]] = field(default_factory=list)


def _parse_presets(layout: dict[str, Any]) -> tuple[list[tuple[float, float, float]], list[list[int]]]:
    """Fixed slot pool + count->slot presets (the authored layout model)."""
    raw_slots = layout.get("slots")
    raw_presets = layout.get("presets")
    if not isinstance(raw_slots, list) or not isinstance(raw_presets, list) or not raw_slots:
        return [], []
    slots: list[tuple[float, float, float]] = []
    for item in raw_slots:
        if isinstance(item, dict):
            slots.append((_f(item.get("x")), _f(item.get("z")), _f(item.get("yaw"))))
        elif isinstance(item, (list, tuple)) and len(item) >= 3:
            slots.append((_f(item[0]), _f(item[1]), _f(item[2])))
        else:
            return [], []
    presets: list[list[int]] = []
    for preset in raw_presets:
        if not isinstance(preset, list):
            return [], []
        presets.append([int(i) for i in preset if isinstance(i, (int, float)) and 0 <= int(i) < len(slots)])
    if not presets or presets[0]:
        presets.insert(0, [])
    return slots, presets


class VenueLayout:
    """Geometry-aware pedestal layout for one venue payload."""

    def __init__(self, payload: dict[str, Any]):
        self.payload = payload
        self.rooms: dict[str, RoomLayout] = {}
        self.last_warnings: list[str] = []
        rooms = [room for room in payload.get("rooms", []) or [] if isinstance(room, dict)]
        obstacles_by_room: dict[str, list[dict[str, Any]]] = {}
        for obstacle in payload.get("floor_obstacles", []) or []:
            if isinstance(obstacle, dict):
                obstacles_by_room.setdefault(str(obstacle.get("room") or ""), []).append(obstacle)
        self._entries: list[tuple[str, list[float]]] = []
        for raw in rooms:
            room_id = str(raw.get("id") or "")
            bounds = _norm_bounds(raw.get("bounds"))
            circle = raw.get("circle") if isinstance(raw.get("circle"), dict) else None
            entry = raw.get("entry") if isinstance(raw.get("entry"), dict) else {}
            point = entry.get("point")
            if isinstance(point, list) and len(point) == 3:
                self._entries.append((room_id, [float(v) for v in point]))
            layout = raw.get("layout") if isinstance(raw.get("layout"), dict) else {}
            if not layout and isinstance(raw.get("placement_lines"), list):
                layout = {"mode": "lines", "lines": raw.get("placement_lines")}
            obstacles = list(obstacles_by_room.get(room_id, []))
            for extra in layout.get("keep_clear", []) or []:
                if isinstance(extra, dict):
                    item = dict(extra)
                    item["room"] = room_id
                    if "shape" not in item:
                        item["shape"] = "rect" if "bounds" in item else "circle"
                    obstacles.append(item)
            door_arcs: list[tuple[float, float]] = []
            for arc in raw.get("door_arcs", []) or []:
                if isinstance(arc, dict):
                    center = math.radians(_f(arc.get("angle_deg")))
                    half = math.radians(_f(arc.get("half_deg"), 10.0))
                    door_arcs.append((center - half, center + half))
            circle_norm = None
            if circle is not None:
                circle_norm = {
                    "center_x": _f(circle.get("center_x")),
                    "center_z": _f(circle.get("center_z")),
                    "radius_in": _f(circle.get("radius_in")),
                    "radius_out": _f(circle.get("radius_out")),
                    "placement_radius": _f(circle.get("placement_radius")),
                }
            if bounds is None and circle_norm is None:
                continue
            preset_slots, preset_table = _parse_presets(layout)
            self.rooms[room_id] = RoomLayout(
                id=room_id,
                name=str(raw.get("name") or room_id),
                role=str(raw.get("role") or ""),
                floor_y=_f(raw.get("floor_y")),
                bounds=bounds,
                circle=circle_norm,
                layout=dict(layout),
                obstacles=obstacles,
                door_arcs=_merge_intervals(door_arcs),
                signage_zones=_signage_zones(raw, bounds, circle_norm),
                slots=preset_slots,
                presets=preset_table,
            )
        # Doors from every room's entry point projected onto every rectangular
        # room wall (same rule as the planner's _infer_door_gaps).
        gaps: dict[str, dict[str, list[tuple[float, float]]]] = {
            room_id: {"north": [], "south": [], "west": [], "east": []} for room_id in self.rooms
        }
        for _owner, point in self._entries:
            for room in self.rooms.values():
                if room.circle is not None or room.bounds is None:
                    continue
                hit = _entry_wall_hit(room.bounds, point)
                if hit is None:
                    continue
                side, along = hit
                gaps[room.id][side].append((along - DOOR_HALF_WIDTH, along + DOOR_HALF_WIDTH))
        for room_id, room in self.rooms.items():
            if room.circle is not None or room.bounds is None:
                continue
            # Explicit ground doors from venue data win over inference: several
            # venues spawn the player away from the real doorway, so entry-point
            # projection alone misses (or misplaces) actual openings.
            explicit = room.layout.get("doors")
            if isinstance(explicit, list) and explicit:
                parsed: list[tuple[float, float, float]] = []
                for door in explicit:
                    if isinstance(door, (list, tuple)) and len(door) >= 2:
                        hw = float(door[2]) if len(door) > 2 else DOOR_HALF_WIDTH
                        parsed.append((float(door[0]), float(door[1]), max(0.4, hw)))
                if parsed:
                    room.doors = parsed
                    continue
            x0, z0, x1, z1 = room.bounds
            for side, raw_gaps in gaps[room_id].items():
                for low, high in _merge_intervals(raw_gaps):
                    mid = (low + high) / 2.0
                    if side == "south":
                        room.doors.append((mid, z1, DOOR_HALF_WIDTH))
                    elif side == "north":
                        room.doors.append((mid, z0, DOOR_HALF_WIDTH))
                    elif side == "east":
                        room.doors.append((x1, mid, DOOR_HALF_WIDTH))
                    else:
                        room.doors.append((x0, mid, DOOR_HALF_WIDTH))

    # ------------------------------------------------------------------ public
    def room(self, room_id: str) -> RoomLayout | None:
        return self.rooms.get(room_id)

    def _line_specs(self, room: RoomLayout, radius: float) -> list[dict[str, Any]]:
        layout = room.layout
        if str(layout.get("mode") or "").strip().lower() in ("none", "off", "disabled"):
            return []
        lines = layout.get("lines")
        if "lines" in layout and isinstance(lines, list):
            lines = list(lines)
        else:
            lines = None
        spacing = _f(layout.get("spacing"), DEFAULT_SPACING) or DEFAULT_SPACING
        if lines is not None:
            out = []
            if not lines:
                return []
            for line in lines:
                if not isinstance(line, dict):
                    continue
                start, end = line.get("from"), line.get("to")
                if not (isinstance(start, (list, tuple)) and isinstance(end, (list, tuple)) and len(start) >= 2 and len(end) >= 2):
                    continue
                out.append({
                    "from": (float(start[0]), float(start[1])),
                    "to": (float(end[0]), float(end[1])),
                    "yaw": _f(line.get("yaw")),
                    "spacing": _f(line.get("spacing"), spacing) or spacing,
                    "weight": _f(line.get("weight"), 1.0) or 1.0,
                })
            if out:
                return out
        if room.circle is not None:
            return []
        if room.bounds is None:
            return []
        x0, z0, x1, z1 = room.bounds
        pad = _f(layout.get("wall_pad"), 0.0)
        if pad <= 0.0:
            pad = _f(room.circle.get("placement_radius") if room.circle else 0.0, 0.0) or 1.35
        short = min(x1 - x0, z1 - z0)
        pad = min(pad, max(radius + 0.25, short / 2.0 - radius - 0.35))
        corner = _f(layout.get("corner_gap"), max(1.5, 2.0 * radius + 0.2))
        return [
            {"from": (x0 + pad + corner, z1 - pad), "to": (x1 - pad - corner, z1 - pad), "yaw": 0.0, "spacing": spacing, "weight": 1.0},
            {"from": (x1 - pad, z1 - pad - corner), "to": (x1 - pad, z0 + pad + corner), "yaw": 90.0, "spacing": spacing, "weight": 1.0},
            {"from": (x1 - pad - corner, z0 + pad), "to": (x0 + pad + corner, z0 + pad), "yaw": 180.0, "spacing": spacing, "weight": 1.0},
            {"from": (x0 + pad, z0 + pad + corner), "to": (x0 + pad, z1 - pad - corner), "yaw": -90.0, "spacing": spacing, "weight": 1.0},
        ]

    def _valid_point(self, room: RoomLayout, x: float, z: float, radius: float, door_clear: float) -> bool:
        if room.circle is not None:
            c = room.circle
            dist = math.hypot(x - c["center_x"], z - c["center_z"])
            low = c["radius_in"] + (radius + 0.12 if c["radius_in"] > 0.0 else 0.0)
            high = c["radius_out"] - radius - 0.20
            if dist < low or dist > high:
                return False
        elif room.bounds is not None:
            x0, z0, x1, z1 = room.bounds
            edge = radius + 0.16
            if not (x0 + edge <= x <= x1 - edge and z0 + edge <= z <= z1 - edge):
                return False
        for obstacle in room.obstacles:
            if _blocked_by_obstacle(obstacle, x, z, radius):
                return False
        base_clear = door_clear if door_clear > 0 else (DOOR_HALF_WIDTH + radius + 0.75)
        # wider openings push pedestals proportionally further from the edge
        for dx, dz, hw in room.doors:
            if math.hypot(x - dx, z - dz) < base_clear + (hw - DOOR_HALF_WIDTH) * 1.5:
                return False
        if _in_signage_zone(room, x, z, radius):
            return False
        return True

    def segments(self, room_id: str, radius: float = DEFAULT_RADIUS) -> list[Segment]:
        room = self.rooms.get(room_id)
        if room is None:
            return []
        layout = room.layout
        mode = str(layout.get("mode") or "").strip().lower()
        if mode in ("none", "off", "disabled"):
            return []
        if room.presets:
            return []
        radius = max(0.35, _f(layout.get("radius_override"), radius))
        spacing_default = _f(layout.get("spacing"), DEFAULT_SPACING) or DEFAULT_SPACING
        door_clear = _f(layout.get("door_clear"), 0.0)
        if door_clear <= 0.0:
            door_clear = DOOR_HALF_WIDTH + radius + 0.75
        if room.circle is not None and (mode in ("circle", "") or not self._line_specs(room, radius)):
            return self._circle_segments(room, radius, spacing_default, door_clear)
        segments: list[Segment] = []
        for spec in self._line_specs(room, radius):
            segments.extend(self._line_segments(room, spec, radius, door_clear))
        return _trim_crossing_segments(segments, 2.0 * radius + MIN_PED_GAP + 0.04)

    def _door_arc_blocked(self, room: RoomLayout, angle: float, radius: float, door_extra: float) -> bool:
        for low, high in room.door_arcs:
            span = high - low
            if span <= 0.0:
                continue
            expand = door_extra / max(radius, 0.5)
            delta = (angle - (low - expand)) % (2.0 * math.pi)
            if delta <= span + 2.0 * expand:
                return True
        return False

    def _circle_segments(self, room: RoomLayout, radius: float, spacing: float, door_clear: float) -> list[Segment]:
        circle = room.circle or {}
        cx, cz = circle.get("center_x", 0.0), circle.get("center_z", 0.0)
        r_in, r_out = circle.get("radius_in", 0.0), circle.get("radius_out", 0.0)
        preferred = _f(room.layout.get("radius"), 0.0) or _f(circle.get("placement_radius"), 0.0)
        if preferred > 0.0:
            r = preferred
        else:
            low = r_in + (radius + 0.55 if r_in > 0.0 else 0.0)
            high = r_out - radius - 0.45
            r = (low + high) / 2.0 if high > low else max(r_in + radius + 0.3, r_out - radius - 0.3)
        r = min(max(r, r_in + radius + 0.15 if r_in > 0.0 else radius + 0.2), r_out - radius - 0.2)
        if r <= 0.0:
            return []
        valid = [False] * CIRCLE_SAMPLES
        angles = [2.0 * math.pi * i / CIRCLE_SAMPLES for i in range(CIRCLE_SAMPLES)]
        door_extra = max(0.0, door_clear - DOOR_HALF_WIDTH)
        for index, angle in enumerate(angles):
            x = cx + math.cos(angle) * r
            z = cz + math.sin(angle) * r
            ok = True
            for obstacle in room.obstacles:
                if _blocked_by_obstacle(obstacle, x, z, radius):
                    ok = False
                    break
            if ok and _in_signage_zone(room, x, z, radius):
                ok = False
            if ok and room.door_arcs and self._door_arc_blocked(room, angle, r, door_extra):
                ok = False
            if ok:
                # A door whose arc wasn't declared still projects as a point.
                for dx, dz in room.doors:
                    if math.hypot(x - dx, z - dz) < door_clear:
                        ok = False
                        break
            valid[index] = ok
        # Circular runs -> start the scan right after a blocked sample.
        if all(valid):
            runs = [(0, CIRCLE_SAMPLES)]
        elif not any(valid):
            return []
        else:
            start = next(i for i in range(CIRCLE_SAMPLES) if not valid[i])
            runs = []
            run_start: int | None = None
            for offset in range(1, CIRCLE_SAMPLES + 1):
                index = (start + offset) % CIRCLE_SAMPLES
                if valid[index] and run_start is None:
                    run_start = index
                elif not valid[index] and run_start is not None:
                    # number of valid samples going backwards from index-1
                    count = (index - run_start) % CIRCLE_SAMPLES
                    if count <= 0:
                        count = CIRCLE_SAMPLES
                    runs.append((run_start, count))
                    run_start = None
                if offset == CIRCLE_SAMPLES and run_start is not None:
                    count = (start + 1 - run_start) % CIRCLE_SAMPLES
                    if count <= 0:
                        count = CIRCLE_SAMPLES
                    runs.append((run_start, count))
        segments: list[Segment] = []
        step = 2.0 * math.pi / CIRCLE_SAMPLES
        for run_start, count in runs:
            if count < 2:
                continue
            a0 = angles[run_start]
            a1 = a0 + (count - 1) * step
            length = r * (count - 1) * step
            if length < 0.35:
                continue
            seg = Segment(
                ax=cx + math.cos(a0) * r,
                az=cz + math.sin(a0) * r,
                bx=cx + math.cos(a1) * r,
                bz=cz + math.sin(a1) * r,
                length=length,
                yaw=0.0,
                spacing=spacing,
                capacity=max(1, int(math.floor(length / spacing + 1e-6)) + 1),
                arc=True,
                cx=cx,
                cz=cz,
                radius=r,
                a0=a0,
                a1=a1,
            )
            segments.append(seg)
        return _trim_arc_segments(segments, 2.0 * radius + MIN_PED_GAP + 0.04)

    def _line_segments(self, room: RoomLayout, spec: dict[str, Any], radius: float, door_clear: float) -> list[Segment]:
        ax, az = spec["from"]
        bx, bz = spec["to"]
        length = math.hypot(bx - ax, bz - az)
        if length < 0.2:
            return []
        spacing = max(1.2, _f(spec.get("spacing"), DEFAULT_SPACING) or DEFAULT_SPACING)
        steps = max(2, int(length / SAMPLE_STEP) + 1)
        valid: list[bool] = []
        for index in range(steps):
            t = index / (steps - 1)
            x = ax + (bx - ax) * t
            z = az + (bz - az) * t
            valid.append(self._valid_point(room, x, z, radius, door_clear))
        runs: list[tuple[int, int]] = []
        start: int | None = None
        for index, ok in enumerate(valid):
            if ok and start is None:
                start = index
            elif not ok and start is not None:
                runs.append((start, index - 1))
                start = None
        if start is not None:
            runs.append((start, steps - 1))
        total = length * (steps - 1) / steps if steps > 1 else 0.0
        segments: list[Segment] = []
        for first, last in runs:
            if last - first < 1:
                continue
            t0 = first / (steps - 1)
            t1 = last / (steps - 1)
            seg_len = (t1 - t0) * length
            if seg_len < 0.3:
                continue
            a_x = ax + (bx - ax) * t0
            a_z = az + (bz - az) * t0
            b_x = ax + (bx - ax) * t1
            b_z = az + (bz - az) * t1
            segments.append(
                Segment(
                    ax=a_x,
                    az=a_z,
                    bx=b_x,
                    bz=b_z,
                    length=seg_len,
                    yaw=_f(spec.get("yaw")),
                    spacing=spacing,
                    capacity=max(1, int(math.floor(seg_len / spacing + 1e-6)) + 1),
                )
            )
        return segments

    def capacity(self, room_id: str, radius: float = DEFAULT_RADIUS, density_area: float = 0.0) -> int:
        room = self.rooms.get(room_id)
        if room is not None and room.presets:
            return max(0, len(room.presets) - 1)
        segments = self.segments(room_id, radius)
        slots = sum(seg.capacity for seg in segments)
        if density_area > 0.0:
            usable = self.usable_area(room_id)
            slots = min(slots, int(usable / density_area))
        return max(0, int(slots))

    def usable_area(self, room_id: str, radius: float = DEFAULT_RADIUS) -> float:
        room = self.rooms.get(room_id)
        if room is None:
            return 0.0
        if room.circle is not None:
            c = room.circle
            band = c["radius_out"] - c["radius_in"]
            depth = max(0.0, band - 2.0 * (radius + 0.35))
            mid = (c["radius_in"] + c["radius_out"]) / 2.0
            return max(0.0, 2.0 * math.pi * mid * depth)
        if room.bounds is None:
            return 0.0
        x0, z0, x1, z1 = room.bounds
        edge = radius + 0.45
        width, depth = (x1 - x0) - 2 * edge, (z1 - z0) - 2 * edge
        if width <= 0 or depth <= 0:
            return 0.0
        cell = 0.4
        nx, nz = int(width / cell), int(depth / cell)
        count = 0
        for ix in range(nx):
            for iz in range(nz):
                x = x0 + edge + (ix + 0.5) * cell
                z = z0 + edge + (iz + 0.5) * cell
                blocked = any(_blocked_by_obstacle(o, x, z, radius + 0.25) for o in room.obstacles)
                if not blocked and not _in_signage_zone(room, x, z, radius):
                    count += 1
        return count * cell * cell

    def place(self, room_id: str, count: int, radius: float = DEFAULT_RADIUS) -> list[dict[str, float]]:
        """Return ``count`` placements ``[{x, z, yaw}]`` arranged evenly by row."""
        self.last_warnings = []
        room = self.rooms.get(room_id)
        if room is None or count <= 0:
            return []
        layout = room.layout
        if room.presets:
            return self._place_preset(room, count)
        spacing_default = _f(layout.get("spacing"), DEFAULT_SPACING) or DEFAULT_SPACING
        mode = str(layout.get("mode") or "").strip().lower()
        door_clear = _f(layout.get("door_clear"), 0.0)
        if door_clear <= 0.0:
            door_clear = DOOR_HALF_WIDTH + radius + 0.75
        segments = self.segments(room_id, radius)
        if not segments:
            self.last_warnings.append(f"「{room.name}」没有可用排位段，{count} 件无法落位。")
            return []
        caps = [seg.capacity for seg in segments]
        total_cap = sum(caps)
        if count > total_cap:
            self.last_warnings.append(
                f"「{room.name}」可排 {total_cap} 件，本次 {count} 件超出，多出的件只能居中加塞。"
            )
        quotas = _apportion(count, caps)
        placements: list[dict[str, float]] = []
        for seg, take in zip(segments, quotas):
            if take <= 0:
                continue
            if take == 1:
                x, z, yaw = seg.point_at(seg.length * 0.5)
                placements.append({"x": x, "z": z, "yaw": yaw, "y": room.floor_y})
                continue
            # Even pitch: never tighter than the row's spacing, and allowed to
            # breathe up to 1.6x spacing so 2-3 objects use the wall/room span
            # instead of bunching in the middle.
            max_pitch = seg.spacing * 1.6
            pitch = min(max_pitch, seg.length / (take - 1)) if seg.length > 1e-6 else seg.spacing
            span = pitch * (take - 1)
            start = (seg.length - span) / 2.0
            for index in range(take):
                x, z, yaw = seg.point_at(start + index * pitch)
                placements.append({"x": x, "z": z, "yaw": yaw, "y": room.floor_y})
        # Resolve rare cross-row conflicts without breaking a row's even pitch:
        # drop the conflicting point, then append an overflow row point if any.
        if len(placements) > 1:
            kept: list[dict[str, float]] = []
            for item in placements:
                ok = True
                for other in kept:
                    if math.hypot(item["x"] - other["x"], item["z"] - other["z"]) < 2.0 * radius + MIN_PED_GAP:
                        ok = False
                        break
                if ok:
                    kept.append(item)
                else:
                    self.last_warnings.append(
                        f"「{room.name}」({item['x']:.2f}, {item['z']:.2f}) 与另一排台座过近，已略去。"
                    )
            placements = kept
        # Still short (pathological request): fill the longest free spots on the
        # same rows with deterministic 0.25 m search so nothing is dropped.
        if len(placements) < count:
            extra = self._fill_extra(room, placements, count - len(placements), radius, door_clear, segments)
            placements.extend(extra)
        return placements[:count]

    def _place_preset(self, room: RoomLayout, count: int) -> list[dict[str, float]]:
        """Return the pre-authored subset of fixed slots for ``count`` items.

        No geometry is solved at planning time: the slot pool and every count's
        subset were baked and validated ahead of time.
        """
        capacity = max(0, len(room.presets) - 1)
        if count > capacity:
            self.last_warnings.append(f"「{room.name}」预置最多 {capacity} 件，本次 {count} 件超出。")
            count = capacity
        if count <= 0:
            return []
        out: list[dict[str, float]] = []
        for index in room.presets[count]:
            if 0 <= index < len(room.slots):
                x, z, yaw = room.slots[index]
                out.append({"x": x, "z": z, "yaw": yaw, "y": room.floor_y})
        if len(out) < count:
            self.last_warnings.append(f"「{room.name}」预置档位 {count} 只有 {len(out)} 个有效槽位。")
        return out

    def preset_problems(self, room_id: str, radius: float = DEFAULT_RADIUS) -> list[str]:
        """Validate the whole slot pool + every preset count for one room."""
        room = self.rooms.get(room_id)
        if room is None:
            return [f"未知房间 {room_id}"]
        if not room.presets:
            return []
        issues: list[str] = []
        door_clear = _f(room.layout.get("door_clear"), 0.0) or (DOOR_HALF_WIDTH + radius + 0.75)
        for index, (x, z, _yaw) in enumerate(room.slots):
            if not self._valid_point(room, x, z, radius, door_clear):
                issues.append(f"槽位 {index} ({x:.2f},{z:.2f}) 压到墙/障碍/门洞/厅牌")
        for count in range(1, len(room.presets)):
            preset = room.presets[count]
            if len(preset) != count:
                issues.append(f"档位 {count} 选了 {len(preset)} 个槽位")
            if len(set(preset)) != len(preset):
                issues.append(f"档位 {count} 重复槽位")
            points = [room.slots[i] for i in preset if 0 <= i < len(room.slots)]
            for i, (x, z, _yaw) in enumerate(points):
                if not self._valid_point(room, x, z, radius, door_clear):
                    issues.append(f"档位 {count} 槽位 ({x:.2f},{z:.2f}) 无效")
                for ox, oz, _oyaw in points[:i]:
                    if math.hypot(x - ox, z - oz) < 2.0 * radius + 0.05:
                        issues.append(f"档位 {count} 有两个台座过近 ({x:.2f},{z:.2f})")
        return issues[:20]

    def _fill_extra(
        self,
        room: RoomLayout,
        existing: list[dict[str, float]],
        missing: int,
        radius: float,
        door_clear: float,
        segments: list[Segment],
    ) -> list[dict[str, float]]:
        out: list[dict[str, float]] = []
        taken = [dict(item) for item in existing]
        for seg in segments:
            for step in range(int(seg.length / 0.25) + 1):
                if len(out) >= missing:
                    return out
                dist = min(seg.length, step * 0.25)
                x, z, yaw = seg.point_at(dist)
                if not self._valid_point(room, x, z, radius, door_clear):
                    continue
                if any(math.hypot(x - o["x"], z - o["z"]) < 2.0 * radius + MIN_PED_GAP for o in taken):
                    continue
                item = {"x": x, "z": z, "yaw": yaw, "y": room.floor_y}
                out.append(item)
                taken.append(item)
        if len(out) < missing:
            self.last_warnings.append(f"「{room.name}」还差 {missing - len(out)} 件未找到空位。")
        return out

    # --------------------------------------------------------------- validation
    def validate(self, room_id: str, placements: list[dict[str, Any]], radius: float = DEFAULT_RADIUS) -> list[str]:
        """Return a list of rule violations for pedestals in one room."""
        issues: list[str] = []
        room = self.rooms.get(room_id)
        if room is None:
            return [f"未知房间 {room_id}"]
        door_clear = _f(room.layout.get("door_clear"), 0.0) or (DOOR_HALF_WIDTH + radius + 0.75)
        points: list[tuple[float, float]] = []
        for i, p in enumerate(placements):
            x, z = _f(p.get("x", p.get("position", [0, 0, 0])[0] if isinstance(p.get("position"), list) else 0.0)), _f(
                p.get("z", p.get("position", [0, 0, 0])[2] if isinstance(p.get("position"), list) else 0.0)
            )
            label = str(p.get("exhibit_id") or p.get("id") or f"#{i + 1}")
            if not self._valid_point(room, x, z, radius, door_clear):
                reason = "压到墙体/障碍/厅牌净空或堵门"
                issues.append(f"{room.name}:{label} ({x:.2f},{z:.2f}) {reason}")
            for ox, oz in points:
                if math.hypot(x - ox, z - oz) < 2.0 * radius + 0.05:
                    issues.append(f"{room.name}:{label} 与另一台座过近 ({x:.2f},{z:.2f})")
                    break
            points.append((x, z))
        return issues


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------


def _dist_point_segment(px: float, pz: float, seg: Segment) -> float:
    dx, dz = seg.bx - seg.ax, seg.bz - seg.az
    length2 = dx * dx + dz * dz
    if length2 <= 1e-9:
        return math.hypot(px - seg.ax, pz - seg.az)
    t = max(0.0, min(1.0, ((px - seg.ax) * dx + (pz - seg.az) * dz) / length2))
    return math.hypot(px - (seg.ax + dx * t), pz - (seg.az + dz * t))


def _trim_crossing_segments(segments: list[Segment], min_sep: float) -> list[Segment]:
    """Shrink row endpoints that crowd another row (corners / crossings).

    Each segment keeps its original line direction; endpoints only move inward
    (never outward, never swap). If two rows are parallel and closer than
    ``min_sep`` the shorter one is dropped, so ``capacity == placeable count``
    always holds.
    """
    arcs = [seg for seg in segments if seg.arc]
    infos: list[list[float]] = []
    for seg in segments:
        if seg.arc:
            continue
        dx, dz = seg.bx - seg.ax, seg.bz - seg.az
        length = math.hypot(dx, dz)
        if length <= 1e-6:
            continue
        infos.append([float(seg.index if hasattr(seg, "index") else 0), seg.ax, seg.az, dx / length, dz / length, 0.0, length])
    segs = [item[1] if False else None for item in []]  # placeholder (unused)
    live_segments = [seg for seg in segments if not seg.arc]
    # align infos with live_segments
    kept_infos = []
    for item in infos:
        pass
    # rebuild cleanly: each info=[seg, ox, oz, ux, uz, t0, t1]
    infos2: list[list] = []
    for seg in live_segments:
        dx, dz = seg.bx - seg.ax, seg.bz - seg.az
        length = math.hypot(dx, dz)
        if length <= 1e-6:
            continue
        infos2.append([seg, seg.ax, seg.az, dx / length, dz / length, 0.0, length])
    for _ in range(80):
        changed = False
        for ia, A in enumerate(infos2):
            seg_a: Segment = A[0]
            if A[6] - A[5] <= 0.35:
                continue
            dropped = False
            for end in (0, 1):
                if A[6] - A[5] <= 0.35:
                    dropped = True
                    break
                t = A[5] if end == 0 else A[6]
                ex = A[1] + A[3] * t
                ez = A[2] + A[4] * t
                for ib, B in enumerate(infos2):
                    if ia == ib or B[6] - B[5] <= 0.35:
                        continue
                    seg_b: Segment = B[0]
                    seg_b.ax = B[1] + B[3] * B[5]
                    seg_b.az = B[2] + B[4] * B[5]
                    seg_b.bx = B[1] + B[3] * B[6]
                    seg_b.bz = B[2] + B[4] * B[6]
                    seg_b.length = B[6] - B[5]
                    d = _dist_point_segment(ex, ez, seg_b)
                    if d >= min_sep - 1e-6:
                        continue
                    # Move the endpoint inward along A's own direction until clear.
                    max_step = (A[6] - A[5]) - 0.05
                    step = 0.05
                    solved = False
                    while step <= max_step + 1e-9:
                        nt = t - step if end == 1 else t + step
                        nx = A[1] + A[3] * nt
                        nz = A[2] + A[4] * nt
                        if _dist_point_segment(nx, nz, seg_b) >= min_sep - 1e-6:
                            solved = True
                            break
                        step += 0.05
                    if not solved:
                        A[6] = A[5]  # whole row cannot be separated -> drop it
                        seg_a.length = 0.0
                        dropped = True
                        changed = True
                        break
                    if end == 0:
                        A[5] = t + step
                    else:
                        A[6] = t - step
                    seg_a.ax = A[1] + A[3] * A[5]
                    seg_a.az = A[2] + A[4] * A[5]
                    seg_a.bx = A[1] + A[3] * A[6]
                    seg_a.bz = A[2] + A[4] * A[6]
                    seg_a.length = A[6] - A[5]
                    changed = True
                    break
                if dropped:
                    break
            if dropped:
                continue
        live = [A[0] for A in infos2 if A[6] - A[5] > 0.35]
        if not changed:
            break
    # Final sync + capacity
    result = []
    for A in infos2:
        if A[6] - A[5] <= 0.35:
            continue
        seg: Segment = A[0]
        seg.ax = A[1] + A[3] * A[5]
        seg.az = A[2] + A[4] * A[5]
        seg.bx = A[1] + A[3] * A[6]
        seg.bz = A[2] + A[4] * A[6]
        seg.length = A[6] - A[5]
        seg.capacity = max(1, int(math.floor(seg.length / seg.spacing + 1e-6)) + 1)
        result.append(seg)
    arcs = _trim_arc_segments(arcs, min_sep)
    return result + arcs


def _trim_arc_segments(arcs: list[Segment], min_sep: float) -> list[Segment]:
    """Separate adjacent free arcs on the same ring so slots never collide."""
    live = [seg for seg in arcs if seg.radius > 0.0]
    for _ in range(80):
        changed = False
        for i, a in enumerate(live):
            if a.length <= 0.4:
                continue
            for j, b in enumerate(live):
                if i == j:
                    continue
                for end in (0, 1):
                    angle = a.a0 if end == 0 else a.a1
                    # nearest angle inside b's span (consider wrap by +/- 2pi)
                    best_chord = 1e9
                    for shift in (-2.0 * math.pi, 0.0, 2.0 * math.pi):
                        lo = b.a0 + shift
                        hi = b.a1 + shift
                        cand = min(max(angle, lo), hi)
                        chord = 2.0 * a.radius * abs(math.sin((angle - cand) * 0.5))
                        if chord < best_chord:
                            best_chord = chord
                    if best_chord >= min_sep - 1e-6:
                        continue
                    need_angle = 2.0 * math.asin(min(0.999, (min_sep + 0.02) / (2.0 * a.radius)))
                    if end == 0:
                        a.a0 += need_angle
                        if a.a0 >= a.a1:
                            a.a1 = a.a0
                    else:
                        a.a1 -= need_angle
                        if a.a1 <= a.a0:
                            a.a0 = a.a1
                    a.length = a.radius * max(0.0, a.a1 - a.a0)
                    changed = True
                if a.length <= 0.4:
                    break
        live = [seg for seg in live if seg.length > 0.4]
        if not changed:
            break
    for seg in live:
        seg.capacity = max(1, int(math.floor(seg.length / seg.spacing + 1e-6)) + 1)
    return live


def _apportion(count: int, caps: list[int]) -> list[int]:
    """Largest-remainder apportionment of ``count`` bounded by ``caps``."""
    n = len(caps)
    quotas = [0] * n
    if count <= 0 or not caps:
        return quotas
    total_cap = sum(caps)
    count = min(count, total_cap)
    if count >= total_cap:
        return list(caps)
    weights = [float(c) for c in caps]
    total_w = sum(weights)
    raw = [count * w / total_w for w in weights]
    quotas = [min(caps[i], int(math.floor(raw[i]))) for i in range(n)]
    remainders = [raw[i] - math.floor(raw[i]) for i in range(n)]
    # Symmetric tie-break: alternate front/back rows so 2 items go to opposite walls.
    order = sorted(range(n), key=lambda i: (-remainders[i], (i * 2) % n))
    while sum(quotas) < count:
        progressed = False
        for i in order:
            if quotas[i] >= caps[i] or quotas[i] > math.floor(raw[i]) + 1:
                continue
            quotas[i] += 1
            progressed = True
            if sum(quotas) >= count:
                break
        if not progressed:
            break
    return quotas


def _merge_touching_arcs(segments: list[Segment], spacing: float) -> list[Segment]:
    return segments


def _entry_wall_hit(bounds: tuple[float, float, float, float], point: list[float]) -> tuple[str, float] | None:
    x0, z0, x1, z1 = bounds
    x, z = point[0], point[2]
    tol = 1.4
    best: tuple[str, float] | None = None
    best_distance = tol
    if x0 - tol <= x <= x1 + tol:
        for side, fixed in (("south", z1), ("north", z0)):
            distance = abs(z - fixed)
            if distance < best_distance:
                best_distance, best = distance, (side, x)
    if z0 - tol <= z <= z1 + tol:
        for side, fixed in (("east", x1), ("west", x0)):
            distance = abs(x - fixed)
            if distance < best_distance:
                best_distance, best = distance, (side, z)
    return best


def _blocked_by_obstacle(obstacle: dict[str, Any], x: float, z: float, radius: float) -> bool:
    shape = str(obstacle.get("shape") or "")
    if shape == "circle":
        center = obstacle.get("center") or []
        if len(center) >= 2:
            return math.hypot(x - _f(center[0]), z - _f(center[1])) < _f(obstacle.get("radius")) + radius
    elif shape == "rect" or "bounds" in obstacle:
        bounds = _norm_bounds(obstacle.get("bounds"))
        if bounds is not None:
            x0, z0, x1, z1 = bounds
            return x0 - radius <= x <= x1 + radius and z0 - radius <= z <= z1 + radius
    return False


def _signage_zones(
    raw: dict[str, Any],
    bounds: tuple[float, float, float, float] | None,
    circle: dict[str, Any] | None,
) -> list[dict[str, float]]:
    role = str(raw.get("role") or "")
    area = 0.0
    min_side = 0.0
    if bounds is not None:
        width = bounds[2] - bounds[0]
        depth = bounds[3] - bounds[1]
        area = width * depth
        min_side = min(width, depth)
    elif circle is not None:
        area = math.pi * (circle["radius_out"] ** 2 - circle["radius_in"] ** 2)
        min_side = 2.0 * (circle["radius_out"] - circle["radius_in"])
    zones: list[dict[str, float]] = []
    for key in ("signage_anchor", "chapter_anchor"):
        is_foyer = key == "signage_anchor"
        if is_foyer and role != "foyer":
            continue
        anchor = raw.get(key)
        if not isinstance(anchor, dict) or "x" not in anchor or "z" not in anchor:
            continue
        yaw = math.radians(_f(anchor.get("yaw")))
        default_width = 2.9 if is_foyer else 1.9
        width = max(0.5, _f(anchor.get("width"), default_width))
        zones.append({
            "x": _f(anchor.get("x")),
            "z": _f(anchor.get("z")),
            "sin": math.sin(yaw),
            "cos": math.cos(yaw),
            "half_width": width * 0.5,
            "depth": 2.0 if (area >= 60.0 and min_side >= 6.0) else 0.55,
        })
    return zones


def _in_signage_zone(room: RoomLayout, x: float, z: float, radius: float) -> bool:
    pad = radius + 0.10
    for zone in room.signage_zones:
        dx = x - zone["x"]
        dz = z - zone["z"]
        along = dx * zone["cos"] - dz * zone["sin"]
        front = dx * zone["sin"] + dz * zone["cos"]
        if abs(along) <= zone["half_width"] + pad and -zone["depth"] - pad <= front <= pad:
            return True
    return False
