"""策展规划：识别清单之后、进入展厅之前的那一步。

输入是已经校对过的展品清单和一座场馆的几何数据，输出是一份可执行的
策展方案：主题怎么分、每个主题放哪个厅、展厅里每件摆在哪、朝哪、怎么展。

设计约束（来自产品讨论）：
- 主题划分与命名由模型完成，不预设分类法，任何素材都能跑；
- 厅位是算出来的：主题需求（件数/照度/楼层）与房间属性（面积/净高/动线）
  逐项打分后求全局最优，不写死任何“某厅放某类”；
- 槽位不再是容量。展厅能摆几件由展线长度和地面面积现算，
  锚点只贡献“墙在哪、朝哪”的几何信息。
"""

from __future__ import annotations

import json
import math
import re
from dataclasses import dataclass, field
from datetime import datetime, timezone
from itertools import combinations, permutations
from pathlib import Path
import sys
from typing import Any

from sqlalchemy.orm.attributes import flag_modified

from ..core.config import settings
from ..models import Exhibit, Exhibition
from .ai.registry import get_llm

_SCRIPTS_DIR = Path(__file__).resolve().parents[3] / "scripts"
if str(_SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(_SCRIPTS_DIR))
from venue_layout import VenueLayout  # noqa: E402

TOTAL_LIMIT = 70
WALL_SPACING = 1.7
WALL_EDGE_MARGIN = 1.2
DOOR_HALF_WIDTH = 1.3
# 展台缩小到 1.10 m（模型）/ 1.36 m（图片）之后，内圈和间距同步收紧：
# 1.10 的台面 + 1.10 的观展走道 = 2.20 m 一个位，距墙 1.35 m。
FLOOR_SPACING = 2.2
FLOOR_EDGE_MARGIN = 1.8
FLOOR_INSET = 1.35
# 台座实际占位：模型台 0.90 m 方台 + 展签，图片台 1.18×0.60 m。统一按外接
# 圆 0.78 m 做碰撞预算，墙中心线到台座中心至少 WALL_PAD（含墙半厚与 10 cm 余量）。
PEDESTAL_RADIUS = 0.78
LAYOUT_RADIUS = 0.82
WALL_PAD = 1.15
WALL_PAD_OPEN = 0.85
MIN_PED_GAP = 0.15
# 1.10~1.36 m 的台座 + 1.0 m 观展距离 ≈ 5 m²；开放空间要留观演与通行，
# 放宽到 7.5 m²；门厅只放点题件。
FLOOR_AREA_PER_ITEM = 5.0
FLOOR_AREA_DENSITY = {"gallery": 5.0, "open": 7.5, "foyer": 6.0, "service": 0.0}

# 布展角色：只有这几种。service 是媒体隧道、连接廊、设备楼梯厅这类
# 纯交通/设备空间，任何体量都不布展；其余"空间够大就布展"。
EXHIBIT_ROLES = ("gallery", "open", "foyer")

_LOW_LIGHT_HINTS = ("漆", "书画", "纸", "绢", "织物", "丝", "唐卡", "照片", "胶片")
_HEAVY_HINTS = ("青铜", "石", "碑", "大型", "装置", "铁", "陶俑")

# Web 侧的展厅叫 minimal，Godot 场馆目录叫 modern。与 godot_bridge /
# routes._GODOT_VENUE_ALIASES 保持同一映射，否则规划器会找不到场馆。
VENUE_ALIASES = {"minimal": "modern"}

# 描述里出现这些词，说明这个厅有天光直射，怕光的主题要避开。
_DAYLIGHT_HINTS = ("侧光", "天窗", "天光", "直射")


def _now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


@dataclass
class Room:
    id: str
    name: str
    role: str
    x1: float
    z1: float
    x2: float
    z2: float
    floor_y: float
    ceiling_y: float
    level: int
    description: str
    anchors: list[dict[str, Any]] = field(default_factory=list)
    door_gaps: dict[str, list[tuple[float, float]]] = field(default_factory=dict)
    obstacles: list[dict[str, Any]] = field(default_factory=list)
    # 圆形房间：环形门厅、沉浸厅这类围合空间不是矩形，bounds 只是它的
    # 外接框。按矩形内圈排台座会跑到圆墙外面，必须走极坐标。
    # shape="circle" 时 cx/cz 是圆心，r_in~r_out 是可用环形带（r_in>0 表示
    # 中间有下沉坑/全息台/核心筒），door_arcs 是门洞的弧度区间。
    shape: str = "rect"
    cx: float = 0.0
    cz: float = 0.0
    r_in: float = 0.0
    r_out: float = 0.0
    door_arcs: list[tuple[float, float]] = field(default_factory=list)
    capacity_hint: int = 0
    placement_radius: float = 0.0
    # Room-level spacing/inset lets a large ceremonial hall keep generous
    # viewing distance without changing the denser defaults in smaller venues.
    placement_spacing: float = 0.0
    placement_inset: float = 0.0
    area_per_item: float = 0.0
    # 明确指定的"排位线"：广场、礼堂这类开放空间的家具把贴墙外圈占满了，
    # 沿墙一圈会把台座塞进座椅背后那种死胡同。这里直接给线，规划器沿线均匀取点。
    placement_lines: list[dict[str, Any]] = field(default_factory=list)
    # 厅牌/前言墙前的净空区：台座不能挡在牌面正前方，也不能压住牌下墙脚。
    # 大房间按 2 m 进深留观展视线，窄回廊只留物理间隙（靠排位线自身断开让位）。
    signage_zones: list[dict[str, float]] = field(default_factory=list)
    raw: dict[str, Any] = field(default_factory=dict)
    layout: dict[str, Any] = field(default_factory=dict)
    layout_ctx: Any = None

    @property
    def is_circle(self) -> bool:
        return self.shape == "circle" and self.r_out > 0.0

    @property
    def width(self) -> float:
        return abs(self.x2 - self.x1)

    @property
    def depth(self) -> float:
        return abs(self.z2 - self.z1)

    @property
    def area(self) -> float:
        if self.is_circle:
            return max(0.0, math.pi * (self.r_out**2 - self.r_in**2))
        return self.width * self.depth

    @property
    def perimeter(self) -> float:
        if self.is_circle:
            return 2 * math.pi * (self.r_in + self.r_out) / 2
        return 2 * (self.width + self.depth)

    @property
    def is_daylit(self) -> bool:
        text = self.description or ""
        return any(hint in text for hint in _DAYLIGHT_HINTS)


@dataclass
class WallRun:
    side: str
    yaw: float
    fixed: float
    start: float
    end: float

    @property
    def length(self) -> float:
        return max(0.0, self.end - self.start)


@dataclass
class WallPoint:
    can_anchor: bool
    anchor_id: str = ""
    anchor_kind: str = "wall"
    position: list[float] = field(default_factory=list)
    rotation_y_deg: float = 0.0


def _as_float(value: Any, default: float = 0.0) -> float:
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def venue_path(room_style: str) -> Path:
    slug = VENUE_ALIASES.get(room_style, room_style)
    return Path(settings.godot_project_dir) / "venues" / slug / "venue.json"


def _signage_zones(raw: dict[str, Any], room: Room) -> list[dict[str, Any]]:
    """把厅牌/前言墙的固定挂点转成台座净空区（有朝向的长方形）。

    数据集约定：门厅前言墙用 ``signage_anchor``（默认宽 2.9 m，可由 anchor.width
    覆盖；只有 role=foyer 才生效），每厅章节牌用 ``chapter_anchor``（默认宽
    1.9 m，同可由 anchor.width 覆盖）。净空区在牌面正前方展开：大房间
    （≥60 m² 且短边≥6 m）进深 2.0 m 留观展视线，窄回廊只留 0.55 m 物理间隙。
    坐标按挂点 yaw 旋转，圆形厅任意角度的弧墙挂点同样成立。
    """
    zones: list[dict[str, Any]] = []
    for key in ("signage_anchor", "chapter_anchor"):
        is_foyer = key == "signage_anchor"
        if is_foyer and room.role != "foyer":
            continue
        anchor = raw.get(key)
        if not isinstance(anchor, dict):
            continue
        if "x" not in anchor or "z" not in anchor:
            continue
        yaw = math.radians(_as_float(anchor.get("yaw"), 0.0))
        default_width = 2.9 if is_foyer else 1.9
        width = max(0.5, _as_float(anchor.get("width"), default_width))
        half_width = width * 0.5
        depth = 2.0 if (room.area >= 60.0 and min(room.width, room.depth) >= 6.0) else 0.55
        zones.append({
            "x": _as_float(anchor.get("x")),
            "z": _as_float(anchor.get("z")),
            "sin": math.sin(yaw),
            "cos": math.cos(yaw),
            "half_width": half_width,
            "depth": depth,
        })
    return zones


def load_venue(room_style: str = "museum") -> tuple[dict[str, Any], list[Room]]:
    path = venue_path(room_style)
    if not path.is_file():
        raise ValueError(f"场馆 {room_style} 不存在：{path}")
    payload = json.loads(path.read_text(encoding="utf-8"))
    anchors = [item for item in payload.get("anchors", []) if isinstance(item, dict)]
    for item in payload.get("extra_slots", []) or []:
        if isinstance(item, dict):
            anchors.append({**item, "extra": True})
    floor_obstacles = [item for item in payload.get("floor_obstacles", []) or [] if isinstance(item, dict)]
    entries: dict[str, list[float]] = {}
    rooms: list[Room] = []
    layout_ctx = VenueLayout(payload)
    for raw in payload.get("rooms", []) or []:
        if not isinstance(raw, dict):
            continue
        bounds = raw.get("bounds") or []
        if len(bounds) != 4:
            continue
        room_id = str(raw.get("id") or "")
        name = str(raw.get("name") or room_id)
        role = str(raw.get("role") or "")
        if not role:
            role = "foyer" if ("门厅" in name or "序厅" in name or room_id.startswith("entrance")) else "gallery"
        entry = raw.get("entry")
        point = entry.get("point") if isinstance(entry, dict) else None
        if isinstance(point, list) and len(point) == 3:
            entries[room_id] = [float(value) for value in point]
        circle = raw.get("circle")
        if not isinstance(circle, dict):
            circle = {}
        door_arcs: list[tuple[float, float]] = []
        for arc in raw.get("door_arcs", []) or []:
            if not isinstance(arc, dict):
                continue
            angle = math.radians(_as_float(arc.get("angle_deg"), 0.0))
            half = math.radians(_as_float(arc.get("half_deg"), 10.0))
            door_arcs.append((angle - half, angle + half))
        room = Room(
            id=room_id,
            name=name,
            role=role,
            x1=_as_float(bounds[0]),
            z1=_as_float(bounds[1]),
            x2=_as_float(bounds[2]),
            z2=_as_float(bounds[3]),
            floor_y=_as_float(raw.get("floor_y")),
            ceiling_y=_as_float(raw.get("ceiling_y"), 6.0),
            level=int(_as_float(raw.get("level"))),
            description=str(raw.get("description") or ""),
            anchors=[item for item in anchors if str(item.get("room") or "") == room_id],
            obstacles=[item for item in floor_obstacles if str(item.get("room") or "") == room_id],
            shape="circle" if circle else "rect",
            cx=_as_float(circle.get("center_x"), (_as_float(bounds[0]) + _as_float(bounds[2])) / 2),
            cz=_as_float(circle.get("center_z"), (_as_float(bounds[1]) + _as_float(bounds[3])) / 2),
            r_in=_as_float(circle.get("radius_in"), 0.0),
            r_out=_as_float(circle.get("radius_out"), 0.0),
            door_arcs=door_arcs,
            capacity_hint=int(_as_float(raw.get("capacity_hint"))),
            placement_radius=_as_float(circle.get("placement_radius")),
            placement_spacing=_as_float(raw.get("placement_spacing")),
            placement_inset=_as_float(raw.get("placement_inset")),
            area_per_item=_as_float(raw.get("area_per_item")),
            placement_lines=[
                item for item in (raw.get("placement_lines") or []) if isinstance(item, dict)
            ],
            raw=dict(raw),
            layout=dict(raw.get("layout") or {}) if isinstance(raw.get("layout"), dict) else {},
            layout_ctx=layout_ctx,
        )
        room.signage_zones = _signage_zones(raw, room)
        rooms.append(room)
    _infer_door_gaps(rooms, entries)
    return payload, rooms


def _shared_edge(first: Room, second: Room) -> tuple[str, str, float, float] | None:
    """两个矩形房间贴合时，返回 (first 的墙, second 的墙, 门洞中心, 重叠长度)。"""
    tol = 0.6
    # 共享竖边：x 相接，z 区间重叠
    for x_first, side_first in ((first.x1, "west"), (first.x2, "east")):
        for x_second, side_second in ((second.x1, "west"), (second.x2, "east")):
            if abs(x_first - x_second) > tol:
                continue
            low = max(min(first.z1, first.z2), min(second.z1, second.z2))
            high = min(max(first.z1, first.z2), max(second.z1, second.z2))
            if high - low > 2.0:
                return side_first, side_second, (low + high) / 2, high - low
    for z_first, side_first in ((first.z1, "north"), (first.z2, "south")):
        for z_second, side_second in ((second.z1, "north"), (second.z2, "south")):
            if abs(z_first - z_second) > tol:
                continue
            low = max(min(first.x1, first.x2), min(second.x1, second.x2))
            high = min(max(first.x1, first.x2), max(second.x1, second.x2))
            if high - low > 2.0:
                return side_first, side_second, (low + high) / 2, high - low
    return None


def _entry_wall_hit(room: Room, point: list[float]) -> tuple[str, float] | None:
    """entry 点落在房间哪面墙上：返回 (side, 沿墙坐标)。"""
    x_low, x_high = min(room.x1, room.x2), max(room.x1, room.x2)
    z_low, z_high = min(room.z1, room.z2), max(room.z1, room.z2)
    x, z = point[0], point[2]
    tol = 1.4
    best: tuple[str, float] | None = None
    best_distance = tol
    if x_low - tol <= x <= x_high + tol:
        for side, fixed in (("south", z_high), ("north", z_low)):
            distance = abs(z - fixed)
            if distance < best_distance:
                best_distance, best = distance, (side, x)
    if z_low - tol <= z <= z_high + tol:
        for side, fixed in (("east", x_high), ("west", x_low)):
            distance = abs(x - fixed)
            if distance < best_distance:
                best_distance, best = distance, (side, z)
    return best


def _merge_gaps(gaps: list[tuple[float, float]]) -> list[tuple[float, float]]:
    ordered = sorted(gaps)
    merged: list[tuple[float, float]] = []
    for low, high in ordered:
        if merged and low <= merged[-1][1]:
            merged[-1] = (merged[-1][0], max(merged[-1][1], high))
        else:
            merged.append((low, high))
    return merged


def _infer_door_gaps(rooms: list[Room], entries: dict[str, list[float]] | None = None) -> None:
    """门洞：以每个房间的 entry 点为唯一事实来源，与导出层保持一致。

    entry 点贴着相邻房间的共享边，所以它同时说明「本厅从哪进」和「邻厅
    那面墙有个门」；两件事都要从沿墙可用段里减掉，台座才不会顶着门摆。
    场馆完全没有 entry 时（旧数据），退回用相邻矩形贴合边中点推断。
    """
    for room in rooms:
        room.door_gaps = {"north": [], "south": [], "west": [], "east": []}
    entries = entries or {}
    used_entry = False
    for point in entries.values():
        for room in rooms:
            if room.is_circle:
                continue
            hit = _entry_wall_hit(room, point)
            if hit is None:
                continue
            used_entry = True
            side, along = hit
            room.door_gaps[side].append((along - DOOR_HALF_WIDTH, along + DOOR_HALF_WIDTH))
    for room in rooms:
        for side, gaps in room.door_gaps.items():
            room.door_gaps[side] = _merge_gaps(gaps)
        if room.is_circle:
            room.door_arcs = _merge_gaps(room.door_arcs)
    if used_entry or any(room.is_circle for room in rooms):
        return
    for first, second in combinations(rooms, 2):
        if first.level != second.level:
            continue
        shared = _shared_edge(first, second)
        if not shared:
            continue
        side_first, side_second, center, overlap = shared
        half = min(DOOR_HALF_WIDTH, max(0.6, overlap / 2 - 0.2))
        first.door_gaps.setdefault(side_first, []).append((center - half, center + half))
        second.door_gaps.setdefault(side_second, []).append((center - half, center + half))


def _subtract(segments: list[tuple[float, float]], gaps: list[tuple[float, float]]) -> list[tuple[float, float]]:
    result = list(segments)
    for gap_low, gap_high in gaps:
        next_result: list[tuple[float, float]] = []
        for low, high in result:
            if gap_high <= low or gap_low >= high:
                next_result.append((low, high))
                continue
            if gap_low > low:
                next_result.append((low, gap_low))
            if gap_high < high:
                next_result.append((gap_high, high))
        result = next_result
    return [(low, high) for low, high in result if high - low >= 1.4]


def wall_runs(room: Room) -> list[WallRun]:
    runs: list[WallRun] = []
    x_low, x_high = min(room.x1, room.x2), max(room.x1, room.x2)
    z_low, z_high = min(room.z1, room.z2), max(room.z1, room.z2)
    plan = (
        ("south", 0.0, z_high, x_low, x_high),
        ("west", -90.0, x_low, z_low, z_high),
        ("east", 90.0, x_high, z_low, z_high),
        ("north", 180.0, z_low, x_low, x_high),
    )
    for side, yaw, fixed, low, high in plan:
        usable = [(low + WALL_EDGE_MARGIN, high - WALL_EDGE_MARGIN)]
        for seg_low, seg_high in _subtract(usable, room.door_gaps.get(side, [])):
            runs.append(WallRun(side=side, yaw=yaw, fixed=fixed, start=seg_low, end=seg_high))
    return [run for run in runs if run.length >= 1.4]


def _usable_area(room: Room) -> float:
    """扣掉地面禁区之后还能摆台座的面积。

    礼堂 540 m² 里有一半是观众席、广场中间是主步道、庭院里有树池和连桥：
    这些地方不能摆。沿墙一圈的采样点贴边，禁区在房间中间时全被漏掉，
    所以容量不能只看环点数量，要按真实可站地面算。0.4 m 网格累加，
    矩形与圆形共用一套口径。
    """
    cell = 0.4
    if room.is_circle:
        # 环形空间不能用矩形网格：扣掉两侧各 1.35 m 走道后带宽会归零。
        # 台座沿环中线摆，占的是一条 "周长 × 有效深度" 的环带。
        band = room.r_out - room.r_in
        depth = max(0.0, band - 1.1)
        if depth <= 0:
            return 0.0
        radius = (room.r_in + room.r_out) / 2.0
        circumference = 2 * math.pi * radius
        area = circumference * depth
        # 门洞按弧长比例扣，地面禁区按圆面积扣（落在环带内才扣）。
        blocked_arc = sum(high - low for low, high in room.door_arcs)
        if circumference > 0:
            area *= max(0.0, 1.0 - blocked_arc / (2 * math.pi))
        for obstacle in room.obstacles:
            if str(obstacle.get("shape") or "") != "circle":
                continue
            center = obstacle.get("center") or []
            radius_hit = _as_float(obstacle.get("radius"), 0.0)
            if len(center) < 2:
                continue
            offset = math.hypot(_as_float(center[0]) - room.cx, _as_float(center[1]) - room.cz)
            if offset + radius_hit <= room.r_in + 0.6 or offset - radius_hit >= room.r_out:
                # 禁区完全落在环带内侧或外侧，占不到台座的环带
                continue
            area = max(0.0, area - math.pi * radius_hit**2)
        return area
    else:
        low = 0.0
        high = 0.0
        # 窄条（走廊、环廊、礼堂两侧通道）放不下整圈 1.35 m 内缩，按短边收窄。
        short_side = min(abs(room.x2 - room.x1), abs(room.z2 - room.z1))
        configured_inset = room.placement_inset or FLOOR_INSET
        inset = min(configured_inset, max(0.45, short_side / 2.0 - 0.45))
        x_low = min(room.x1, room.x2) + inset
        x_high = max(room.x1, room.x2) - inset
        z_low = min(room.z1, room.z2) + inset
        z_high = max(room.z1, room.z2) - inset
    if x_high <= x_low or z_high <= z_low:
        return 0.0
    steps_x = int((x_high - x_low) / cell)
    steps_z = int((z_high - z_low) / cell)
    if steps_x <= 0 or steps_z <= 0:
        return 0.0
    count = 0
    for ix in range(steps_x):
        for iz in range(steps_z):
            x = x_low + (ix + 0.5) * cell
            z = z_low + (iz + 0.5) * cell
            if room.is_circle:
                distance = math.hypot(x - room.cx, z - room.cz)
                if distance < low or distance > high:
                    continue
            if _blocked_by_obstacle(room, x, z):
                continue
            count += 1
    return count * cell * cell


def room_capacity(room: Room) -> int:
    """一个厅能摆几件：可用地面面积 ÷ 每件占地，再用环点数兜住上限。

    2026-12-05 起不再按"建筑功能"一刀切：广场、庭院、环形门厅、礼堂、
    环幕环廊这些空间够大的地方都布展，只是密度比白盒展厅低（open 档），
    以免台座吃掉通行与观演动线。只有 service（媒体隧道、连接廊、设备
    楼梯厅）任何体量都不布展。
    """
    density = room.area_per_item or FLOOR_AREA_DENSITY.get(room.role)
    if density is None or density <= 0:
        return 0
    if room.capacity_hint > 0:
        # 家具极复杂的厅（观众席、书架、环幕环廊）几何估不准，由场馆数据
        # 按真实家具坐标给出准确上限。
        return room.capacity_hint
    if room.layout_ctx is not None and (room.layout or room.is_circle or room.placement_lines):
        # 每厅独立 layout（排位线 / 圆厅环带）：容量 = 真实可落位的等距槽数。
        return int(room.layout_ctx.capacity(room.id, radius=LAYOUT_RADIUS))
    spacing = room.placement_spacing or FLOOR_SPACING
    inset = room.placement_inset or FLOOR_INSET
    ring = len(_floor_candidates(room, inset, spacing))
    by_area = int(_usable_area(room) / density)
    if room.placement_lines:
        # 排位线给几个位就是几个位，虚报容量会让展品在 _even_pick 里被丢掉。
        slots = 0
        for line in room.placement_lines:
            start = line.get("from") or []
            end = line.get("to") or []
            if len(start) < 2 or len(end) < 2:
                continue
            length = math.hypot(
                _as_float(end[0]) - _as_float(start[0]), _as_float(end[1]) - _as_float(start[1])
            )
            spacing = _as_float(line.get("spacing"), FLOOR_SPACING) or FLOOR_SPACING
            slots += max(1, int(math.floor(length / spacing + 1e-6)) + 1)
        # 排位线是人工排过的：线给几个位就是几个位，不再让面积密度二次砍掉
        # （窄走廊、山门外前道这类地方面积算得很亏，但沿墙确实排得下）。
        return int(max(0, slots))
    if room.is_circle:
        # 环形厅只有一圈环带，中心不能加岛台（那是环幕/核心筒/全息台）。
        return int(max(0, min(ring, by_area)))
    # 矩形厅贴墙一圈之外，中心还能补岛台，允许 1.6 倍，但不无限堆。
    return int(max(0, min(ring * 1.6, by_area)))


def _low_light(theme: dict[str, Any], exhibits: list[Exhibit]) -> bool:
    text = " ".join([str(theme.get("name") or ""), str(theme.get("thesis") or "")])
    text += " ".join(item.category or "" for item in exhibits)
    return any(hint in text for hint in _LOW_LIGHT_HINTS)


def _is_heavy(theme: dict[str, Any], exhibits: list[Exhibit]) -> bool:
    text = " ".join([str(theme.get("name") or ""), str(theme.get("thesis") or "")])
    text += " ".join(item.category or "" for item in exhibits)
    return any(hint in text for hint in _HEAVY_HINTS)


def _catalog(exhibits: list[Exhibit]) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    for exhibit in exhibits:
        summary = (exhibit.introduction or "")[:160]
        items.append(
            {
                "id": exhibit.id,
                "title": (exhibit.title or "")[:80],
                "category": (exhibit.category or "")[:40],
                "summary": summary,
            }
        )
    return items


def _fallback_themes(exhibits: list[Exhibit]) -> list[dict[str, Any]]:
    """模型不可用时的兜底：按既有分类聚簇，保证流程能走完。"""
    buckets: dict[str, list[Exhibit]] = {}
    for exhibit in exhibits:
        key = (exhibit.category or "其他").strip() or "其他"
        buckets.setdefault(key, []).append(exhibit)
    ordered = sorted(buckets.items(), key=lambda pair: min(int(item.display_order or 0) for item in pair[1]))
    themes: list[dict[str, Any]] = []
    for index, (name, items) in enumerate(ordered, start=1):
        themes.append(
            {
                "name": name,
                "thesis": f"以{name}为线索的一组展品。",
                "exhibit_ids": [item.id for item in sorted(items, key=lambda row: int(row.display_order or 0))],
                "order": index,
            }
        )
    return themes


def _normalize_themes(raw: Any, exhibits: list[Exhibit]) -> list[dict[str, Any]] | None:
    if not isinstance(raw, list):
        return None
    known = {item.id for item in exhibits}
    seen: dict[str, str] = {}
    themes: list[dict[str, Any]] = []
    for entry in raw:
        if not isinstance(entry, dict):
            continue
        ids = [str(value) for value in (entry.get("exhibit_ids") or []) if str(value) in known]
        ids = [value for value in dict.fromkeys(ids) if value not in seen]
        if not ids:
            continue
        for value in ids:
            seen[value] = str(entry.get("name") or "")
        themes.append(
            {
                "name": str(entry.get("name") or "未命名主题")[:40],
                "thesis": str(entry.get("thesis") or "")[:200],
                "exhibit_ids": ids,
                "order": int(_as_float(entry.get("order"), len(themes) + 1)),
                "light": str(entry.get("light") or ""),
            }
        )
    if not themes:
        return None
    missing = known - set(seen)
    if missing:
        # 模型没有归入任何主题的展品，不硬塞进别组，单独成“其他”。
        themes.append(
            {
                "name": "其他",
                "thesis": "与上述主题不同类的一组展品，单独陈列，保留其自身的线索。",
                "exhibit_ids": sorted(missing),
                "order": len(themes) + 1,
                "light": "",
                "outlier": True,
            }
        )
    themes.sort(key=lambda item: (item["order"], -len(item["exhibit_ids"])))
    # “其他”永远排在最后，不打断故事线
    themes.sort(key=lambda item: bool(item.get("outlier")))
    for index, theme in enumerate(themes, start=1):
        theme["order"] = index
    return themes


async def _ask_themes(exhibition: Exhibition, exhibits: list[Exhibit], galleries: list[Room]) -> list[dict[str, Any]]:
    catalog = _catalog(exhibits)
    preview = json.dumps(catalog, ensure_ascii=False)[:14000]
    room_count = len(galleries)
    # 主题与展厅按参观顺序一一对位（第 i 个主题进第 i 个厅），所以必须把每座厅
    # 的容量先告诉模型，否则它可能排出 2/10/3/10 这种分布，把 10 件压进只有
    # 5 个展位的白盒小厅。这是"件数失衡"的根因，靠后端兜底只能补救不能避免。
    room_lines = "\n".join(
        f"{index}. {room.name}（净高 {room.ceiling_y:.1f} m{', 天光' if room.is_daylit else ''}）· 建议 {room_capacity(room)} 件"
        for index, room in enumerate(galleries, start=1)
    )
    # 一个展厅只讲一条线索时，件数够就该多用几个厅：25 件压进 3 个厅会让
    # 另外两个厅整场空着，观众走过去像误入封闭展区。16 件以上至少分 4 个主题。
    min_themes = min(max(2, 4), len(galleries)) if len(exhibits) >= 16 else 2
    max_themes = max(min_themes, min(len(galleries), 5))
    system = (
        "你是博物馆策展人。给你一份已经校对过的展品清单，请把它们组织成一次有主张的展览："
        "先给整场展览起一个标题，再划分主题、为每个主题命名并写一句能站得住的判断，最后排出故事线的先后。"
        "不要套用固定的分类法，主题应当从这批材料本身长出来；主题数量控制在 "
        f"{min_themes} 到 {max_themes} 个。"
        "件数允许时不要低于下限：每个主题至少 3 件，宁可把一个大主题按工艺、年代或用途再拆一层，"
        "也不要让可用展厅整场空置。"
        "主题按参观顺序排列，第 i 个主题会进入第 i 个展厅，所以第 i 个主题的件数不得超过该厅建议容量，"
        "并尽量贴近这个数字；展厅件数差距过大会导致展线拥挤。"
        "个别展品若确实无法归入任何主题，不要硬塞，直接不写进任何主题，系统会把它们归入「其他」。"
        "只输出 JSON，不要解释。"
    )
    user = (
        f"展览主题线索：{exhibition.theme or exhibition.title or '未命名'}\n"
        f"可用展厅（按参观顺序，第 i 个主题进第 i 个厅）：\n{room_lines}\n"
        f"展品清单（共 {len(catalog)} 件）：\n{preview}\n\n"
        '输出格式：{"title":"展览标题（6–14 字，正式、有主张，不要出现“展览”“策展”字样）",'
        '"thesis":"整场展览的一句话主张（严格不超过60字）","themes":[{"name":"主题名","thesis":"本主题一句判断（不超过30字）",'
        '"exhibit_ids":["展品id"],"order":1,"light":"low 或 normal"}]}'
    )
    try:
        data = await get_llm().chat_json(system, user)
    except Exception:  # noqa: BLE001 - 模型不可用时走兜底，不阻断流程
        return _fallback_themes(exhibits)
    if not isinstance(data, dict) or data.get("mock"):
        return _fallback_themes(exhibits)
    themes = _normalize_themes(data.get("themes"), exhibits)
    if not themes:
        return _fallback_themes(exhibits)
    if isinstance(data.get("thesis"), str):
        themes[0].setdefault("exhibition_thesis", data["thesis"][:100])
    if isinstance(data.get("title"), str) and data["title"].strip():
        themes[0].setdefault("exhibition_title", data["title"].strip()[:40])
    return themes


def _score(theme: dict[str, Any], theme_index: int, theme_count: int, room: Room, room_index: int, room_count: int,
           items: list[Exhibit], capacity: int) -> float:
    count = len(items)
    score = 0.0
    # 容量：装得下才谈别的
    score += min(1.0, capacity / max(1, count)) * 40
    if capacity < count:
        score -= (count - capacity) * 3
    # 动线：开篇靠入口，收束靠尽端
    if theme_count > 1 and room_count > 1:
        want = theme_index / (theme_count - 1)
        have = room_index / (room_count - 1)
        score += (1 - abs(want - have)) * 25
    else:
        score += 12
    # 光照：怕光的主题避开侧光厅
    if _low_light(theme, items):
        score -= 10 if room.is_daylit else 0
        score += 4 if room.ceiling_y < 7 else 0
    # 承重与搬运：重器不上二层；成组的大主题也不适合搬到楼上
    if room.level > 0:
        score -= 6
        if count > 6:
            score -= 30
    if _is_heavy(theme, items) and room.level > 0:
        score -= 25
    # 挑高留给大体量
    if count >= 8 and room.ceiling_y >= 10:
        score += 4
    return score


def _fit_to_capacity(theme_rows: list[dict[str, Any]], rooms: list[Room], warnings: list[str]) -> None:
    """主题 i 必然进第 i 个展厅，先把件数压回该厅容量，避免展位挤成一团。

    只做"把溢出件挪给相邻且有余量的主题"，不改主题顺序、命名与主张；
    每个主题至少保留 1 件，挪不动就交给 _build 原有的超容量提示。
    """
    caps = [room_capacity(room) for room in rooms]
    for _ in range(4):
        changed = False
        for index, theme in enumerate(theme_rows):
            over = len(theme["exhibit_ids"]) - caps[index]
            if over <= 0:
                continue
            # 先并给最近的、还有余量的主题（同一章放不下的件尽量留在相邻段落）；
            # 相邻主题都满了才去找更远的——容量优先于段落连贯。
            neighbours = sorted(
                (j for j in range(len(theme_rows)) if j != index and caps[j] > len(theme_rows[j]["exhibit_ids"])),
                key=lambda j: (abs(j - index), -max(0, caps[j] - len(theme_rows[j]["exhibit_ids"]))),
            )
            for j in neighbours:
                slack = caps[j] - len(theme_rows[j]["exhibit_ids"])
                if slack <= 0:
                    continue
                move = min(over, slack, len(theme["exhibit_ids"]) - 1)
                if move <= 0:
                    continue
                moved = theme["exhibit_ids"][-move:]
                del theme["exhibit_ids"][-move:]
                theme_rows[j]["exhibit_ids"].extend(moved)
                warnings.append(
                    f"「{theme['name']}」{len(theme['exhibit_ids']) + move} 件，超过「{rooms[index].name}」"
                    f"建议容量 {caps[index]} 件，已把 {move} 件并入相邻主题「{theme_rows[j]['name']}」。"
                )
                over -= move
                changed = True
                if over <= 0:
                    break
        if not changed:
            break


def _assign(theme_rows: list[dict[str, Any]], rooms: list[Room], exhibits_by_id: dict[str, Exhibit]) -> dict[str, Any]:
    capacity = {room.id: room_capacity(room) for room in rooms}
    count = len(theme_rows)
    room_count = len(rooms)
    best: tuple[float, tuple[Room, ...]] | None = None
    # 只考虑“按观展顺序依次占用展厅”的组合：主题顺序与动线顺序一致，
    # 观众不会为了看第 4 章再折回上一层。用组合而非排列，搜索量也更小。
    for combo in combinations(rooms, count):
        total = 0.0
        for index, (theme, room) in enumerate(zip(theme_rows, combo)):
            total += _score(
                theme,
                index,
                count,
                room,
                rooms.index(room),
                room_count,
                [exhibits_by_id[item] for item in theme["exhibit_ids"] if item in exhibits_by_id],
                capacity[room.id],
            )
        if best is None or total > best[0]:
            best = (total, combo)
    assert best is not None
    mapping: dict[str, Any] = {}
    for index, (theme, room) in enumerate(zip(theme_rows, best[1])):
        mapping[theme["name"] + f"#{index}"] = {
            "room_id": room.id,
            "room_name": room.name,
            "capacity": capacity[room.id],
            "score": round(
                _score(
                    theme,
                    index,
                    count,
                    room,
                    rooms.index(room),
                    room_count,
                    [exhibits_by_id[item] for item in theme["exhibit_ids"] if item in exhibits_by_id],
                    capacity[room.id],
                ),
                1,
            ),
        }
    return mapping


def _even_pick(points: list[WallPoint], count: int) -> list[WallPoint]:
    """候选位比展品多时，按位置均匀取样，别让一个厅的展品挤在同一面墙。"""
    if count <= 0 or not points:
        return []
    if len(points) <= count:
        return points
    step = len(points) / count
    return [points[min(len(points) - 1, int(round(index * step)))] for index in range(count)]


def _wall_points(room: Room, count: int) -> list[WallPoint]:
    runs = sorted(wall_runs(room), key=lambda run: (run.side != "south", run.side != "west", run.fixed))
    candidates: list[WallPoint] = []
    for run in runs:
        usable = run.length
        slots = int(usable // WALL_SPACING) + 1
        if usable < WALL_SPACING * 0.5:
            continue
        margin = (usable - (slots - 1) * WALL_SPACING) / 2
        for index in range(slots):
            offset = margin + index * WALL_SPACING
            if run.side in ("south", "north"):
                x = run.start + offset
                z = run.fixed + (0.12 if run.side == "south" else -0.12)
            else:
                z = run.start + offset
                x = run.fixed + (0.12 if run.side == "east" else -0.12)
            candidates.append(
                WallPoint(
                    can_anchor=True,
                    position=[round(x, 3), round(room.floor_y, 3), round(z, 3)],
                    rotation_y_deg=run.yaw,
                )
            )
    return _even_pick(candidates, count)


def _arc_gap_hit(angle: float, arcs: list[tuple[float, float]]) -> bool:
    """角度是否落在某个门洞弧内（弧用弧度存，可能跨 0 度）。"""
    for low, high in arcs:
        size = high - low
        if size <= 0:
            continue
        # 把 angle 平移到 [low, low+2π) 再比
        offset = (angle - low) % (2 * math.pi)
        if offset <= size:
            return True
    return False


def _circle_points(room: Room, inset: float, spacing: float) -> list[tuple[float, float]]:
    """环形房间的台座环：默认取带宽中线，场馆可用 placement_radius 钉死半径。

    沉浸厅这类"圆盘厅"中线上什么都没有，环幕在 r_out 内侧，台座必须贴幕墙
    外圈摆，中线摆一圈会把投影全挡住；环幕环廊则要贴外栏留出内圈通道。
    """
    band = room.r_out - room.r_in
    inset = min(inset, max(0.45, band / 2.0 - 0.55))
    if room.placement_radius > 0:
        radius = min(max(room.placement_radius, room.r_in + 0.6), room.r_out - 0.6)
    else:
        low = room.r_in + (inset if room.r_in > 0 else 0.0)
        high = room.r_out - inset
        if high - low < 1.6:
            # 环廊太窄：贴着外圈走，宁可牺牲走道也不穿幕墙
            low = max(room.r_in, high - 1.6)
        if high <= low:
            return []
        radius = (low + high) / 2
    count = max(1, int(round(2 * math.pi * radius / spacing)))
    points: list[tuple[float, float]] = []
    for index in range(count):
        angle = 2 * math.pi * index / count
        if _arc_gap_hit(angle, room.door_arcs):
            continue
        x = room.cx + math.cos(angle) * radius
        z = room.cz + math.sin(angle) * radius
        if _blocked_by_obstacle(room, x, z) or _in_signage_zone(room, x, z, PEDESTAL_RADIUS):
            continue
        points.append((x, z))
    return points


def _ring_points(room: Room, inset: float, spacing: float) -> list[tuple[float, float]]:
    if room.is_circle:
        return _circle_points(room, inset, spacing)
    x_low, x_high = min(room.x1, room.x2) + inset, max(room.x1, room.x2) - inset
    z_low, z_high = min(room.z1, room.z2) + inset, max(room.z1, room.z2) - inset
    if x_high <= x_low or z_high <= z_low:
        return []
    ring: list[tuple[float, float]] = []
    steps_x = max(1, int(round((x_high - x_low) / spacing)))
    steps_z = max(1, int(round((z_high - z_low) / spacing)))
    for index in range(steps_x + 1):
        ring.append((x_low + (x_high - x_low) * index / steps_x, z_high))
    for index in range(1, steps_z + 1):
        ring.append((x_high, z_high - (z_high - z_low) * index / steps_z))
    for index in range(1, steps_x + 1):
        ring.append((x_high - (x_high - x_low) * index / steps_x, z_low))
    for index in range(1, steps_z):
        ring.append((x_low, z_low + (z_high - z_low) * index / steps_z))
    return ring


def _blocked_by_obstacle(room: Room, x: float, z: float) -> bool:
    """地面家具/构筑物（乔木、楼梯、阅读长桌）占位，台座不能落在里面。

    展厅从博物馆推广到其他馆后，房间不再只是空矩形：内院有树和上行楼梯、
    阅读廊有桌椅地毯。这些位置由 venue.json 的 floor_obstacles 声明，规划
    和导出两层共用同一份口径。判定要按台座外接圆外扩：只判中心点会让
    0.6~0.8 m 的台面边缘压进树池/花池/长凳里。
    """
    for obstacle in room.obstacles:
        shape = str(obstacle.get("shape") or "")
        if shape == "circle":
            center = obstacle.get("center") or []
            radius = _as_float(obstacle.get("radius"), 0.0)
            if len(center) >= 2 and math.hypot(
                x - _as_float(center[0]), z - _as_float(center[1])
            ) < radius + PEDESTAL_RADIUS:
                return True
        elif shape == "rect":
            bounds = obstacle.get("bounds") or []
            if len(bounds) == 4:
                x1, x2 = sorted((_as_float(bounds[0]), _as_float(bounds[2])))
                z1, z2 = sorted((_as_float(bounds[1]), _as_float(bounds[3])))
                if (
                    x1 - PEDESTAL_RADIUS <= x <= x2 + PEDESTAL_RADIUS
                    and z1 - PEDESTAL_RADIUS <= z <= z2 + PEDESTAL_RADIUS
                ):
                    return True
    return False


def _in_signage_zone(room: Room, x: float, z: float, radius: float = PEDESTAL_RADIUS) -> bool:
    """台座外接圆不能压进厅牌/前言墙正前方的净空区（按挂点朝向做局部坐标）。"""
    for zone in room.signage_zones:
        dx = x - float(zone["x"])
        dz = z - float(zone["z"])
        sin_y = float(zone.get("sin", 0.0))
        cos_y = float(zone.get("cos", 1.0))
        along = dx * cos_y - dz * sin_y
        # 局部 +Z 朝墙内，-Z 是牌面正前方
        front = dx * sin_y + dz * cos_y
        pad = radius + 0.10
        if abs(along) <= float(zone["half_width"]) + pad and -float(zone["depth"]) - pad <= front <= pad:
            return True
    return False


def _door_mids(room: Room) -> list[tuple[float, float]]:
    doors: list[tuple[float, float]] = []
    for side, gaps in room.door_gaps.items():
        fixed = {"south": max(room.z1, room.z2), "north": min(room.z1, room.z2),
                 "west": min(room.x1, room.x2), "east": max(room.x1, room.x2)}[side]
        for low, high in gaps:
            mid = (low + high) / 2
            doors.append((mid, fixed) if side in ("south", "north") else (fixed, mid))
    return doors


def _line_points(room: Room) -> list[WallPoint]:
    """按场馆数据给的排位线均匀取点：端点保留，中间等距，朝向由线的 yaw 定。"""
    points: list[WallPoint] = []
    used: list[tuple[float, float]] = []
    doors = _door_mids(room)
    for line in room.placement_lines:
        start = line.get("from") or []
        end = line.get("to") or []
        if len(start) < 2 or len(end) < 2:
            continue
        ax, az = _as_float(start[0]), _as_float(start[1])
        bx, bz = _as_float(end[0]), _as_float(end[1])
        length = math.hypot(bx - ax, bz - az)
        spacing = _as_float(line.get("spacing"), FLOOR_SPACING) or FLOOR_SPACING
        steps = max(1, int(round(length / spacing)))
        yaw = _as_float(line.get("yaw"), 0.0)
        for index in range(steps + 1):
            ratio = index / steps
            x = ax + (bx - ax) * ratio
            z = az + (bz - az) * ratio
            x, z = _clamp_inside_walls(room, x, z)
            if any(math.hypot(x - dx, z - dz) < 2.2 for dx, dz in doors):
                continue
            if _blocked_by_obstacle(room, x, z) or _in_signage_zone(room, x, z, PEDESTAL_RADIUS):
                continue
            if any(math.hypot(x - ux, z - uz) < 1.7 for ux, uz in used):
                continue
            used.append((x, z))
            points.append(
                WallPoint(
                    can_anchor=True,
                    position=[round(x, 3), round(room.floor_y, 3), round(z, 3)],
                    rotation_y_deg=round(yaw, 2),
                )
            )
    return points


def _floor_candidates(room: Room, inset: float, spacing: float) -> list[WallPoint]:
    """内圈候选台座位：距墙 inset 走一圈，跳过门洞，朝向房间中心。"""
    if room.placement_lines:
        return _line_points(room)
    ring = _ring_points(room, inset, spacing)
    if not ring:
        return []
    if room.is_circle:
        center_x, center_z = room.cx, room.cz
    else:
        x_low = min(room.x1, room.x2) + inset
        x_high = max(room.x1, room.x2) - inset
        z_low = min(room.z1, room.z2) + inset
        z_high = max(room.z1, room.z2) - inset
        center_x = (x_low + x_high) / 2
        center_z = (z_low + z_high) / 2
    doors: list[tuple[float, float]] = []
    for side, gaps in room.door_gaps.items():
        fixed = {"south": max(room.z1, room.z2), "north": min(room.z1, room.z2),
                 "west": min(room.x1, room.x2), "east": max(room.x1, room.x2)}[side]
        for low, high in gaps:
            mid = (low + high) / 2
            doors.append((mid, fixed) if side in ("south", "north") else (fixed, mid))

    points: list[WallPoint] = []
    for x, z in ring:
        if any(math.hypot(x - dx, z - dz) < 2.0 for dx, dz in doors):
            continue
        if _blocked_by_obstacle(room, x, z) or _in_signage_zone(room, x, z, PEDESTAL_RADIUS):
            continue
        dx, dz = center_x - x, center_z - z
        yaw = math.degrees(math.atan2(-dx, -dz))
        if not room.is_circle:
            # 矩形厅：台座朝向取"最近的那面墙"的正交法线，别用指向房间中心
            # 的角度——广场 40 m 宽，靠近短边的台座会被算成斜 73°，看着是歪的。
            dist = {
                "south": abs(z - z_high),
                "north": abs(z - z_low),
                "east": abs(x - x_high),
                "west": abs(x - x_low),
            }
            yaw = {"south": 0.0, "north": 180.0, "east": 90.0, "west": -90.0}[
                min(dist, key=dist.get)
            ]
        points.append(
            WallPoint(
                can_anchor=True,
                position=[round(x, 3), round(room.floor_y, 3), round(z, 3)],
                rotation_y_deg=round(yaw, 2),
            )
        )
    return points


def _clamp_inside_walls(room: Room, x: float, z: float) -> tuple[float, float]:
    """把台座中心压回墙内：墙中心线内缩（含墙半厚 + 台座半径）。"""
    pad = WALL_PAD if room.role in ("gallery", "foyer") else WALL_PAD_OPEN
    if room.is_circle:
        distance = math.hypot(x - room.cx, z - room.cz)
        low = room.r_in + (pad if room.r_in > 0.0 else 0.0)
        high = room.r_out - pad
        if high <= low:
            return x, z
        if distance < low:
            scale = low / max(distance, 1e-6)
            return room.cx + (x - room.cx) * scale, room.cz + (z - room.cz) * scale
        if distance > high:
            scale = high / max(distance, 1e-6)
            return room.cx + (x - room.cx) * scale, room.cz + (z - room.cz) * scale
        return x, z
    x_low = min(room.x1, room.x2) + pad
    x_high = max(room.x1, room.x2) - pad
    z_low = min(room.z1, room.z2) + pad
    z_high = max(room.z1, room.z2) - pad
    if x_high <= x_low or z_high <= z_low:
        return x, z
    return min(max(x, x_low), x_high), min(max(z, z_low), z_high)


def _line_layout(room: Room, count: int) -> list[WallPoint]:
    """按件数把展品均分到各条排位线上：先按线长配额，再等距落位。

    固定网格 + 均匀抽样会出"前三个等距、最后一个贴着前一个"的尾巴；直接按
    需要的件数把线等分，每排才是真正等距的。
    """
    lines: list[tuple[float, float, float, float, float, float, float]] = []
    total = 0.0
    for line in room.placement_lines:
        start = line.get("from") or []
        end = line.get("to") or []
        if len(start) < 2 or len(end) < 2:
            continue
        ax, az = _as_float(start[0]), _as_float(start[1])
        bx, bz = _as_float(end[0]), _as_float(end[1])
        length = math.hypot(bx - ax, bz - az)
        if length < 0.3:
            continue
        spacing = _as_float(line.get("spacing"), FLOOR_SPACING) or FLOOR_SPACING
        lines.append((ax, az, bx, bz, length, _as_float(line.get("yaw"), 0.0), spacing))
        total += length
    if not lines or total <= 0.0 or count <= 0:
        return []

    limits = [max(1, int(math.floor(line[4] / line[6] + 1e-6)) + 1) for line in lines]
    want = [count * l[4] / total for l in lines]
    quota = [min(limits[i], max(0, int(math.floor(want[i])))) for i in range(len(lines))]
    # 最大余数法补齐，保证配额之和等于件数（受每行容量限制）。
    while sum(quota) < count:
        best = None
        for index, line in enumerate(lines):
            if quota[index] >= limits[index]:
                continue
            remainder = want[index] - math.floor(want[index])
            if best is None or remainder > best[0]:
                best = (remainder, index)
        if best is None:
            break
        quota[best[1]] += 1

    points: list[WallPoint] = []
    doors = _door_mids(room)
    for index, (ax, az, bx, bz, length, yaw, _spacing) in enumerate(lines):
        take = quota[index]
        if take <= 0:
            continue
        # 端点各让 0.3 m，别把台座顶在墙根/柱子上。
        margin = min(0.3, length * 0.1)
        usable = max(0.0, length - 2 * margin)
        for step in range(take):
            ratio = 0.5 if take == 1 else step / (take - 1)
            along = margin + usable * ratio
            x = ax + (bx - ax) * (along / length)
            z = az + (bz - az) * (along / length)
            x, z = _clamp_inside_walls(room, x, z)
            if (
                any(math.hypot(x - dx, z - dz) < 2.2 for dx, dz in doors)
                or _blocked_by_obstacle(room, x, z)
                or _in_signage_zone(room, x, z, PEDESTAL_RADIUS)
            ):
                # 被门洞或家具挡住：沿线以 0.15 m 步长向两侧找最近的空位，
                # 只挪一点点就够，排距看着仍然是等距的。
                moved = False
                shifts: list[float] = []
                for step_index in range(1, 13):
                    shifts.append(0.15 * float(step_index))
                    shifts.append(-0.15 * float(step_index))
                for shift in shifts:
                    alt = min(length - margin, max(margin, along + shift))
                    ax2 = ax + (bx - ax) * (alt / length)
                    az2 = az + (bz - az) * (alt / length)
                    ax2, az2 = _clamp_inside_walls(room, ax2, az2)
                    if any(math.hypot(ax2 - dx, az2 - dz) < 2.2 for dx, dz in doors):
                        continue
                    if _blocked_by_obstacle(room, ax2, az2) or _in_signage_zone(
                        room, ax2, az2, PEDESTAL_RADIUS
                    ):
                        continue
                    if any(
                        math.hypot(ax2 - p.position[0], az2 - p.position[2]) < 1.7
                        for p in points
                    ):
                        continue
                    x, z, moved = ax2, az2, True
                    break
                if not moved:
                    continue
            if any(math.hypot(x - p.position[0], z - p.position[2]) < 1.7 for p in points):
                continue
            points.append(
                WallPoint(
                    can_anchor=True,
                    position=[round(x, 3), round(room.floor_y, 3), round(z, 3)],
                    rotation_y_deg=round(yaw, 2),
                )
            )
    return points


def _floor_points(room: Room, count: int) -> list[WallPoint]:
    """沿房间内圈摆台座：距墙 FLOOR_INSET 走一圈，中间留出通行与对望的空间。

    候选点不够时先加密间距，再补一圈内环，避免多件展品叠在同一个位置。
    """
    if room.placement_lines:
        # 排位线按件数等分：每排严格等距，不够的位置宁可空着也不乱插。
        points = _line_layout(room, count)
        if points:
            return points
    spacing = room.placement_spacing or FLOOR_SPACING
    inset = room.placement_inset or FLOOR_INSET
    points = _floor_candidates(room, inset, spacing)
    if room.placement_lines:
        # 排位线是人工钉死的整齐排布，缺位就空着，不许再补内环把排列打乱。
        return _even_pick(points, count)
    if len(points) < count:
        points = _floor_candidates(room, inset, max(1.5, spacing / 2))
    if len(points) < count:
        points = points + _floor_candidates(room, inset + 2.0, max(1.5, spacing / 2))
    if not points:
        # 兜底：家具把整圈都占了，就试着往墙边靠，实在没有才用正中心。
        for fallback_inset in (1.0, 0.6):
            points = _floor_candidates(room, fallback_inset, 1.5)
            if points:
                break
    if not points:
        center_x = round((room.x1 + room.x2) / 2, 3)
        center_z = round((room.z1 + room.z2) / 2, 3)
        points = [
            WallPoint(
                can_anchor=True,
                position=[center_x, round(room.floor_y, 3), center_z],
                rotation_y_deg=0.0,
            )
        ]
    return _even_pick(points, count)


def _anchor_kind(room: Room, anchor_id: str) -> str:
    for anchor in room.anchors:
        if str(anchor.get("id") or "") == anchor_id:
            return str(anchor.get("kind") or "plinth")
    return "plinth"


def _pick_anchor(room: Room, kind: str) -> str:
    for anchor in room.anchors:
        if str(anchor.get("kind") or "") == kind:
            return str(anchor.get("id") or "")
    for anchor in room.anchors:
        return str(anchor.get("id") or "")
    return ""


def _pedestal_radius(display: str) -> float:
    return 0.82 if display == "model" else 0.70


def _spot_free(
    room: Room,
    x: float,
    z: float,
    radius: float,
    settled: list[tuple[float, float, float]],
) -> bool:
    pad = radius + (0.38 if room.role in ("gallery", "foyer") else 0.15)
    if room.is_circle:
        distance = math.hypot(x - room.cx, z - room.cz)
        if not (room.r_in + pad <= distance <= room.r_out - pad):
            return False
    else:
        x_low = min(room.x1, room.x2) + pad
        x_high = max(room.x1, room.x2) - pad
        z_low = min(room.z1, room.z2) + pad
        z_high = max(room.z1, room.z2) - pad
        if not (x_low <= x <= x_high and z_low <= z <= z_high):
            return False
    if _blocked_by_obstacle(room, x, z):
        return False
    if _in_signage_zone(room, x, z, radius):
        return False
    for ox, oz, other in settled:
        if math.hypot(x - ox, z - oz) < radius + other + MIN_PED_GAP:
            return False
    return True


def _find_free_spot(
    room: Room,
    x: float,
    z: float,
    radius: float,
    settled: list[tuple[float, float, float]],
) -> tuple[float, float] | None:
    """优先沿圆形厅的环向找空位，再考虑内外一档，最后才全屋搜。"""
    if room.is_circle:
        pad = radius + (0.38 if room.role in ("gallery", "foyer") else 0.15)
        low = room.r_in + (pad if room.r_in > 0.0 else 0.0)
        high = room.r_out - pad
        base_r = math.hypot(x - room.cx, z - room.cz)
        base_angle = math.atan2(z - room.cz, x - room.cx)
        for dr in (0.0, -0.2, -0.4, -0.6, 0.2, -0.9):
            probe_r = min(high, max(low, base_r + dr))
            if probe_r <= 0.0:
                continue
            for step in range(0, 37):
                for sign in ((1.0,) if step == 0 else (1.0, -1.0)):
                    angle = base_angle + sign * math.radians(4.0 * step)
                    nx = room.cx + math.cos(angle) * probe_r
                    nz = room.cz + math.sin(angle) * probe_r
                    if _spot_free(room, nx, nz, radius, settled):
                        return nx, nz
    for ring in range(1, 41):
        distance = 0.15 * ring
        for step in range(24):
            angle = 2.0 * math.pi * step / 24.0
            nx = x + math.cos(angle) * distance
            nz = z + math.sin(angle) * distance
            if _spot_free(room, nx, nz, radius, settled):
                return nx, nz
    best: tuple[float, float] | None = None
    best_distance = float("inf")
    if room.is_circle:
        pad = radius + (0.38 if room.role in ("gallery", "foyer") else 0.15)
        radial = room.r_in + pad
        while radial <= room.r_out - pad:
            steps = max(8, int(2 * math.pi * radial / 0.35))
            for step in range(steps):
                angle = 2.0 * math.pi * step / steps
                nx = room.cx + math.cos(angle) * radial
                nz = room.cz + math.sin(angle) * radial
                if _spot_free(room, nx, nz, radius, settled):
                    gap = math.hypot(nx - x, nz - z)
                    if gap < best_distance:
                        best_distance, best = gap, (nx, nz)
            radial += 0.35
        return best
    pad = radius + (0.38 if room.role in ("gallery", "foyer") else 0.15)
    gx = min(room.x1, room.x2) + pad
    x_high = max(room.x1, room.x2) - pad
    z_low = min(room.z1, room.z2) + pad
    z_high = max(room.z1, room.z2) - pad
    while gx <= x_high:
        gz = z_low
        while gz <= z_high:
            if _spot_free(room, gx, gz, radius, settled):
                gap = math.hypot(gx - x, gz - z)
                if gap < best_distance:
                    best_distance, best = gap, (gx, gz)
            gz += 0.25
        gx += 0.25
    return best


def _line_shift(
    room: Room,
    x: float,
    z: float,
    radius: float,
    settled: list[tuple[float, float, float]],
) -> tuple[float, float] | None:
    """台座被厅牌/家具挡住时，优先沿原排位线挪，不整排跳出线外。

    只接受离原落点 1.2 m 内的线；沿线以 0.2 m 步长左右找第一个空位，
    这样一排台座仍然是同一条直线，只是间距被局部拉大/压缩。
    """
    best_line: tuple[float, float, float, float, float, float] | None = None
    best_distance = 1.2
    for line in room.placement_lines:
        start = line.get("from") or []
        end = line.get("to") or []
        if len(start) < 2 or len(end) < 2:
            continue
        ax, az = _as_float(start[0]), _as_float(start[1])
        bx, bz = _as_float(end[0]), _as_float(end[1])
        length = math.hypot(bx - ax, bz - az)
        if length < 0.4:
            continue
        t = ((x - ax) * (bx - ax) + (z - az) * (bz - az)) / (length * length)
        t = min(1.0, max(0.0, t))
        px, pz = ax + (bx - ax) * t, az + (bz - az) * t
        distance = math.hypot(x - px, z - pz)
        if distance < best_distance:
            best_distance = distance
            best_line = (ax, az, bx, bz, length, _as_float(line.get("yaw"), 0.0))
    if best_line is None:
        return None
    ax, az, bx, bz, length, _yaw = best_line
    margin = min(0.3, length * 0.1)
    usable = max(0.0, length - 2.0 * margin)
    if usable <= 0.0:
        return None
    base_t = ((x - ax) * (bx - ax) + (z - az) * (bz - az)) / (length * length)
    base_along = margin + usable * min(1.0, max(0.0, base_t))
    for step in range(1, 15):
        for sign in (1.0, -1.0):
            along = base_along + sign * 0.2 * float(step)
            if along < margin or along > length - margin:
                continue
            px = ax + (bx - ax) * (along / length)
            pz = az + (bz - az) * (along / length)
            if _spot_free(room, px, pz, radius, settled):
                return px, pz
    return None


def _settle_room(room: Room, placements: list[dict[str, Any]], warnings: list[str]) -> None:
    """校验引擎给出的落位；引擎已把墙体/家具/门洞/厅牌净空算进排位段。

    这里只做最终复核，不再静默挪动台座——落位一旦被挪，整排等距就散了。
    """
    if room.layout_ctx is None or not placements:
        return
    issues = room.layout_ctx.validate(room.id, placements, radius=LAYOUT_RADIUS)
    for issue in issues[:6]:
        warnings.append(f"「{room.name}」{issue}")


def _layout_room(
    room: Room, items: list[dict[str, Any]], warnings: list[str] | None = None
) -> list[dict[str, Any]]:
    """厅内落位：由每厅独立的排位段等距排布，朝向随排位线/圆心。

    同一排台座共用同一朝向、等距（间距 ≤ 厅的 spacing），件数少时居中成组，
    件数多时按配额铺开到各排，始终不压墙、不压装饰、不堵门、不挡厅牌。
    """
    target_warnings = warnings if warnings is not None else []
    placements: list[dict[str, Any]] = []
    anchor_id = _pick_anchor(room, "plinth")
    anchor_kind = _anchor_kind(room, anchor_id)
    points: list[dict[str, float]] = []
    if room.layout_ctx is not None:
        points = room.layout_ctx.place(room.id, len(items), radius=LAYOUT_RADIUS)
        for message in room.layout_ctx.last_warnings:
            if message not in target_warnings:
                target_warnings.append(message)
    if len(points) < len(items):
        # 兜底（只有场馆数据错误才会走到）：厅心按 1.9 m 横排，仍避免重叠。
        center_x = room.cx if room.is_circle else (room.x1 + room.x2) / 2.0
        center_z = room.cz if room.is_circle else (room.z1 + room.z2) / 2.0
        missing = len(items) - len(points)
        for index in range(missing):
            points.append({
                "x": center_x + (index - (missing - 1) / 2.0) * 1.9,
                "y": room.floor_y,
                "z": center_z,
                "yaw": 0.0,
            })
    for index, item in enumerate(items):
        if index >= len(points):
            break
        point = points[index]
        placements.append(
            {
                "exhibit_id": item["id"],
                "room_id": room.id,
                "room_name": room.name,
                "anchor_id": anchor_id,
                "anchor_kind": anchor_kind,
                "display": item["display"],
                "position": [round(float(point["x"]), 3), round(float(room.floor_y), 3), round(float(point["z"]), 3)],
                "rotation_y_deg": round(float(point["yaw"]), 2),
                "order": index,
            }
        )
    _settle_room(room, placements, target_warnings)
    return placements


def _display_kind(exhibit: Exhibit) -> tuple[str, bool]:
    has_model = bool(getattr(exhibit, "model_asset_id", ""))
    return ("model" if has_model else "image", has_model)


def _read_run(exhibition: Exhibition) -> dict[str, Any] | None:
    notes = exhibition.generation_notes or {}
    plan = notes.get("curation_plan")
    return plan if isinstance(plan, dict) else None


def build_plan(db, exhibition: Exhibition, room_style: str = "museum") -> dict[str, Any]:
    exhibits = (
        db.query(Exhibit)
        .filter(Exhibit.exhibition_id == exhibition.id)
        .order_by(Exhibit.display_order, Exhibit.id)
        .all()
    )
    if not exhibits:
        raise ValueError("展览还没有展品，无法规划")
    payload, rooms = load_venue(room_style)
    galleries = [room for room in rooms if room.role in EXHIBIT_ROLES and room_capacity(room) > 0]
    if not galleries:
        raise ValueError("场馆没有可用展厅")
    return _build(db, exhibition, exhibits, payload, galleries, room_style)


async def plan_exhibition(db, exhibition: Exhibition, room_style: str = "museum") -> dict[str, Any]:
    exhibits = (
        db.query(Exhibit)
        .filter(Exhibit.exhibition_id == exhibition.id)
        .order_by(Exhibit.display_order, Exhibit.id)
        .all()
    )
    if not exhibits:
        raise ValueError("展览还没有展品，无法规划")
    payload, rooms = load_venue(room_style)
    galleries = [room for room in rooms if room.role in EXHIBIT_ROLES and room_capacity(room) > 0]
    if not galleries:
        raise ValueError("场馆没有可用展厅")
    themes = await _ask_themes(exhibition, exhibits, galleries)
    return _build(db, exhibition, exhibits, payload, galleries, room_style, themes)


def _build(
    db,
    exhibition: Exhibition,
    exhibits: list[Exhibit],
    payload: dict[str, Any],
    galleries: list[Room],
    room_style: str,
    themes: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
    warnings: list[str] = []
    if len(exhibits) > TOTAL_LIMIT:
        warnings.append(f"展品 {len(exhibits)} 件，超过单馆建议上限 {TOTAL_LIMIT} 件，展线会明显拥挤。")
    if themes is None:
        themes = _fallback_themes(exhibits)
    # 厅数上限：主题数必须落得下。优先合并普通主题，“其他”留到最后再动。
    if len(themes) > len(galleries):
        while len(themes) > len(galleries):
            pool = [item for item in themes if not item.get("outlier")] or themes
            victim = min(pool, key=lambda item: len(item["exhibit_ids"]))
            target = max(
                [item for item in themes if item is not victim],
                key=lambda item: len(item["exhibit_ids"]),
            )
            themes[:] = [item for item in themes if item is not victim]
            target["exhibit_ids"].extend(victim["exhibit_ids"])
            warnings.append(f"主题「{victim['name']}」并入「{target['name']}」：展厅数量不足。")
        themes.sort(key=lambda item: item["order"])
    for index, theme in enumerate(themes, start=1):
        theme["order"] = index

    # 主题数 == 展厅数时没有落厅自由度（第 i 个主题只能进第 i 个厅），
    # 一旦模型给出的件数失衡就会直接把大主题压进小厅。这里按容量把溢出件
    # 挪给相邻主题，只调件数、不动主题顺序与命名。
    if len(themes) == len(galleries):
        _fit_to_capacity(themes, galleries, warnings)

    by_id = {item.id: item for item in exhibits}
    mapping = _assign(themes, galleries, by_id)

    plan_themes: list[dict[str, Any]] = []
    placements: list[dict[str, Any]] = []
    for index, theme in enumerate(themes):
        slot = mapping[theme["name"] + f"#{index}"]
        room = next(item for item in galleries if item.id == slot["room_id"])
        items = []
        for exhibit_id in theme["exhibit_ids"]:
            exhibit = by_id.get(exhibit_id)
            if not exhibit:
                continue
            display, has_model = _display_kind(exhibit)
            items.append(
                {
                    "id": exhibit.id,
                    "title": exhibit.title,
                    "display": display,
                    "has_model": has_model,
                }
            )
        # 厅内顺序沿用主题内的叙事顺序
        room_placements = _layout_room(room, items, warnings)
        if len(items) > slot["capacity"]:
            warnings.append(
                f"主题「{theme['name']}」{len(items)} 件，超过「{room.name}」建议容量 {slot['capacity']} 件，展线会偏挤。"
            )
        placements.extend(room_placements)
        plan_themes.append(
            {
                "id": f"theme-{index + 1}",
                "order": index + 1,
                "name": theme["name"],
                "thesis": theme.get("thesis") or "",
                "room_id": room.id,
                "room_name": room.name,
                "exhibit_count": len(items),
                "capacity": slot["capacity"],
                "score": slot["score"],
                "exhibit_ids": [item["id"] for item in items],
            }
        )

    # 让展品顺序跟随策展顺序，展厅里的编号与导览才对得上
    for index, placement in enumerate(placements):
        exhibit = by_id.get(str(placement.get("exhibit_id") or ""))
        if exhibit is not None:
            exhibit.display_order = index

    used_rooms = {theme["room_id"] for theme in plan_themes}
    unused = [
        {"id": room.id, "name": room.name, "reason": "本展品数量不足以填满，建议留白或作临时展"}
        for room in galleries
        if room.id not in used_rooms
    ]

    plan = {
        "version": 1,
        "venue": room_style,
        "venue_name": payload.get("name") or room_style,
        "generated_at": _now(),
        "title": next((theme.get("exhibition_title") for theme in themes if theme.get("exhibition_title")), ""),
        "thesis": next((theme.get("exhibition_thesis") for theme in themes if theme.get("exhibition_thesis")), ""),
        "exhibit_count": len(exhibits),
        "themes": plan_themes,
        "placements": placements,
        "unused_rooms": unused,
        "warnings": warnings,
    }
    notes = dict(exhibition.generation_notes or {})
    notes["curation_plan"] = plan
    notes["flow_stage"] = "planned"
    exhibition.generation_notes = notes
    flag_modified(exhibition, "generation_notes")
    exhibition.room_style = room_style
    exhibition.visual_style = room_style
    exhibition.updated_at = datetime.now(timezone.utc)
    db.commit()
    return plan


def plan_summary(plan: dict[str, Any]) -> dict[str, Any]:
    return {
        "themes": len(plan.get("themes") or []),
        "rooms": len({item.get("room_id") for item in plan.get("placements") or []}),
        "placements": len(plan.get("placements") or []),
        "warnings": len(plan.get("warnings") or []),
    }
