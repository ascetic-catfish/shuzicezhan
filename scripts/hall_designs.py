"""Curated per-hall plan for the six venues.

Run this script to write the layout / signage / pedestal design blocks into
``godot/venues/<venue>/venue.json``.  The planning engine
(``scripts/venue_layout.py``) and the Godot runtime (story_signage.gd,
exhibit_builder.gd) read these blocks at runtime.

    .venv/Scripts/python.exe scripts/hall_designs.py            # apply
    .venv/Scripts/python.exe scripts/hall_designs.py --check    # print capacities only
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VENUE_ROOT = ROOT / "godot" / "venues"
if str(ROOT / "scripts") not in sys.path:
    sys.path.insert(0, str(ROOT / "scripts"))
from venue_layout import VenueLayout  # noqa: E402


def L(*lines):
    out = []
    for ax, az, bx, bz, yaw, spacing in lines:
        out.append({
            "from": [ax, az],
            "to": [bx, bz],
            "yaw": yaw,
            "spacing": spacing,
        })
    return out


def L(**kw):
    return dict(kw)


def line(ax, az, bx, bz, yaw, spacing=2.4, weight=1.0):
    d = {"from": [ax, az], "to": [bx, bz], "yaw": yaw, "spacing": spacing}
    if weight != 1.0:
        d["weight"] = weight
    return d


# ---------------------------------------------------------------------------
# Per-room design overrides
# ---------------------------------------------------------------------------
# Each entry:
#   role: override room role ("service" / "reading" / "open" ...)
#   layout: dict passed to venue_layout (mode lines/circle/none, lines, radius, spacing, keep_clear)
#   chapter_anchor: replace / remove (None removes)
#   chapter_style / display_style: visual design specs (consumed by Godot)
# ---------------------------------------------------------------------------

DESIGNS: dict[str, dict[str, dict]] = {
    "museum": {
        "entrance_foyer": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-3.2, 19.4, -3.2, 24.6, -90, 2.3),
                    line(3.2, 19.4, 3.2, 24.6, 90, 2.3),
                ],
            },
        },
        "central_hall": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-11.65, -0.9, -11.65, 10.9, -90, 2.5),
                    line(11.65, -0.9, 11.65, 10.9, 90, 2.5),
                    line(-8.4, 14.75, -4.4, 14.75, 180, 2.2),
                    line(3.0, 14.75, 6.6, 14.75, 180, 2.2),
                ],
            },
        },
        "west_wing": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-28.65, 3.3, -28.65, 15.7, -90, 2.4),
                    line(-27.2, 3.35, -19.4, 3.35, 180, 2.4),
                    line(-28.2, 15.65, -14.2, 15.65, 0, 2.4),
                    line(-14.35, 3.35, -14.35, 10.9, 90, 2.4),
                ],
            },
        },
        "east_wing": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(28.65, 3.3, 28.65, 15.7, 90, 2.4),
                    line(19.4, 3.35, 27.2, 3.35, 180, 2.4),
                    line(14.2, 15.65, 28.2, 15.65, 0, 2.4),
                    line(14.35, 3.35, 14.35, 10.9, -90, 2.4),
                ],
            },
        },
        "rear_hall": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-11.65, -14.8, -11.65, -3.3, -90, 2.4),
                    line(11.65, -14.8, 11.65, -7.7, 90, 2.4),
                    line(-11.5, -14.65, 11.5, -14.65, 180, 2.4),
                    line(-11.5, -3.35, -3.0, -3.35, 0, 2.4),
                    line(3.0, -3.35, 7.2, -3.35, 0, 2.4),
                ],
            },
        },
        "special_exhibition": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-11.65, -14.8, -11.65, -3.3, -90, 2.4),
                    line(11.65, -14.8, 11.65, -7.7, 90, 2.4),
                    line(-11.5, -14.65, 11.5, -14.65, 180, 2.4),
                    line(-11.5, -3.35, -3.0, -3.35, 0, 2.4),
                    line(3.0, -3.35, 7.2, -3.35, 0, 2.4),
                ],
            },
        },
    },
    "gallery": {
        "approach": {"role": "exterior", "layout": {"mode": "none"}, "chapter_anchor": None},
        "vestibule": {
            "role": "foyer",
            "layout": {"mode": "none"},
            "chapter_anchor": None,
        },
        "seq1": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-9.15, 3.02, -9.15, 7.98, -90, 2.3),
                    line(9.15, 3.06, 9.15, 7.98, 90, 2.3),
                    line(-5.2, 3.05, -5.2, 7.75, -90, 2.3),
                    line(5.2, 3.05, 5.2, 5.45, 90, 2.3),
                ],
            },
            "chapter_anchor": {"x": 6.3, "z": 8.78, "yaw": 0.0},
        },
        "seq2": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-5.0, -2.72, -2.72, -2.72, 180, 2.1),
                    line(2.72, -2.72, 5.0, -2.72, 180, 2.1),
                    line(-5.0, 1.02, -2.72, 1.02, 0, 2.1),
                    line(2.72, 1.02, 5.0, 1.02, 0, 2.1),
                ],
            },
        },
        "tall_room": {
            "chapter_anchor": {"x": -9.4, "z": -3.922, "yaw": 0.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-10.3, -6.4, 5.6, -6.4, 0, 2.3),
                    line(-10.4, -12.0, 5.8, -12.0, 180, 2.3),
                    line(-9.4, -15.0, 6.4, -15.0, 180, 2.3),
                ],
            },
        },
        "courtyard": {
            "chapter_anchor": {"x": 13.0, "z": -4.242, "yaw": 0.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(9.4, -11.2, 21.0, -11.2, 180, 2.3),
                    line(10.4, -14.2, 21.0, -14.2, 180, 2.4),
                    line(16.4, -4.98, 21.6, -4.98, 0, 2.3),
                ],
            },
        },
        "mezzanine": {"role": "reading", "layout": {"mode": "none"}},
        "salon": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-22.65, -13.2, -22.65, -3.7, -90, 2.4),
                    line(-21.5, -14.65, -18.4, -14.65, 180, 2.4),
                    line(-21.6, -2.35, -13.6, -2.35, 0, 2.4),
                    line(-13.35, -5.8, -13.35, -2.9, 90, 2.2),
                ],
            },
            "chapter_anchor": {"x": -15.8, "z": -15.758, "yaw": 180.0},
        },
    },
    "modern": {
        "entry_plaza": {
            "role": "service",
            "layout": {"mode": "none"},
            "chapter_anchor": None,
        },
        "atrium": {
            "chapter_anchor": {"x": 5.798, "z": -5.3, "yaw": 90.0, "bottom": 2.0},
            "signage_anchor": {"x": -5.798, "z": 0.6, "yaw": -90.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-4.65, -10.9, -4.65, -2.2, -90, 2.5),
                    line(4.65, -10.9, 4.65, -7.6, 90, 2.2),
                    line(4.65, -2.8, 4.65, 6.8, 90, 2.4),
                    line(-4.65, -10.78, -2.75, -10.78, 180, 2.0),
                    line(2.75, -10.78, 4.65, -10.78, 180, 2.0),
                ],
            },
        },
        "north_court": {
            "chapter_anchor": {"x": 3.0, "z": -17.808, "yaw": 180.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-4.65, -17.0, -4.65, -12.95, -90, 2.2),
                    line(-4.4, -16.95, -0.9, -16.95, 180, 2.2),
                    line(4.65, -14.4, 4.65, -12.95, 90, 2.0),
                ],
            },
        },
        "west_volume": {
            "chapter_anchor": {"x": -19.258, "z": -3.0, "yaw": -90.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-18.15, -14.8, -18.15, -5.6, -90, 2.5),
                    line(-18.2, -14.65, -7.2, -14.65, 180, 2.5),
                    line(-7.35, -14.2, -7.35, -6.9, 90, 2.5),
                    line(-18.2, 6.65, -7.4, 6.65, 0, 2.5),
                    line(-13.0, -14.2, -13.0, 5.6, -90, 2.5),
                ],
            },
        },
        "west_mezzanine": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-17.8, 6.65, -9.2, 6.65, 0, 2.4),
                    line(-12.8, 2.0, -12.8, 6.2, -90, 2.3),
                ],
            },
            "chapter_anchor": {"x": -19.258, "z": 5.2, "yaw": -90.0},
        },
        "east_volume": {
            "chapter_anchor": {"x": 18.758, "z": -3.0, "yaw": 90.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(17.65, -10.9, 17.65, -5.5, 90, 2.4),
                    line(17.65, -0.5, 17.65, 12.6, 90, 2.4),
                    line(7.6, -10.65, 17.4, -10.65, 180, 2.4),
                    line(7.35, -10.5, 7.35, 2.2, -90, 2.4),
                    line(7.5, 12.65, 9.8, 12.65, 0, 2.0),
                    line(15.1, 12.65, 17.4, 12.65, 0, 2.0),
                ],
            },
        },
        "east_upper_hall": {
            "chapter_anchor": {"x": 18.758, "z": 1.5, "yaw": 90.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(7.6, -10.65, 17.4, -10.65, 180, 2.4),
                    line(17.65, -10.9, 17.65, -0.5, 90, 2.4),
                    line(17.65, 3.9, 17.65, 6.3, 90, 2.2),
                    line(7.35, -10.8, 7.35, 2.2, -90, 2.4),
                ],
            },
        },
        "south_terrace": {
            "role": "service",
            "layout": {"mode": "none"},
            "chapter_anchor": None,
        },
    },
    "tech": {
        "approach_plaza": {
            "layout": {
                "mode": "lines",
                "keep_clear": [{"shape": "rect", "bounds": [-1.8, 25.8, 1.8, 32.8]}],
                "lines": [
                    line(-5.4, 27.5, -5.4, 32.0, 180, 1.95),
                    line(-3.0, 28.4, -3.0, 32.0, 180, 1.95),
                    line(2.9, 29.6, 2.9, 32.0, 180, 2.0),
                    line(5.4, 29.5, 5.4, 32.0, 180, 1.95),
                ],
            },
        },
        "ring_foyer": {
            "layout": {"mode": "circle", "radius": 4.45, "spacing": 2.15},
        },
        "immersion_hall": {
            "layout": {"mode": "circle", "radius": 7.6, "spacing": 2.3},
        },
        "upper_gallery": {
            "layout": {"mode": "circle", "radius": 6.3, "spacing": 2.2},
        },
        "upper_catwalk": {
            "layout": {"mode": "circle", "radius": 8.5, "spacing": 2.3},
        },
    },
    "campus": {
        "forecourt": {
            "chapter_anchor": {"x": -3.84, "z": 19.292, "yaw": 180.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-9.8, 21.4, -9.8, 26.0, -90, 2.3),
                    line(9.8, 21.4, 9.8, 26.0, 90, 2.3),
                ],
            },
        },
        "entry_hall": {
            "role": "foyer",
            "layout": {"mode": "none"},
            "chapter_anchor": {"x": 5.708, "z": 15.4, "yaw": 90.0},
            "signage_anchor": {"x": -5.708, "z": 15.4, "yaw": -90.0},
        },
        "courtyard": {
            "chapter_anchor": {"x": 6.6, "z": -1.708, "yaw": 180.0, "bottom": 1.45},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-6.2, 0.7, 6.2, 0.7, 180, 2.3),
                    line(4.8, 5.6, 4.8, 11.0, 90, 2.3),
                ],
            },
        },
        "honor_corridor": {
            "chapter_anchor": {"x": -10.5, "z": 11.708, "yaw": 0.0, "bottom": 1.08},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-16.6, -0.65, -10.4, -0.65, 180, 2.4),
                    line(-16.65, 0.0, -16.65, 5.0, -90, 2.4),
                    line(-11.1, 8.2, -11.1, 10.6, 90, 2.0),
                    line(-10.35, 8.1, -10.35, 10.6, 90, 2.0),
                ],
            },
        },
        "club_gallery": {
            "chapter_anchor": {"x": 17.708, "z": 5.3, "yaw": 90.0, "bottom": 1.08},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(10.4, -0.65, 16.5, -0.65, 180, 2.4),
                    line(10.35, 0.0, 10.35, 2.6, -90, 2.4),
                    line(10.35, 8.0, 10.35, 10.6, -90, 2.0),
                    line(16.0, 10.5, 16.0, 12.2, 90, 1.8),
                    line(16.65, -0.5, 16.65, 4.3, 90, 2.3),
                ],
            },
        },
        "auditorium": {
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-7.1, -14.6, -7.1, -4.4, -90, 2.3),
                    line(-3.7, -14.6, -3.7, -4.4, -90, 2.3),
                ],
            },
            "chapter_anchor": {"x": -17.708, "z": -10.5, "yaw": -90.0, "bottom": 1.1},
        },
        "honor_gallery": {
            "chapter_anchor": {"x": -13.5, "z": 11.708, "yaw": 0.0, "bottom": 1.08},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-16.65, -0.65, -10.5, -0.65, 180, 2.4),
                    line(-16.65, -0.4, -16.65, 5.0, -90, 2.3),
                    line(-10.35, 8.1, -10.35, 10.6, 90, 2.0),
                ],
            },
        },
        "reading_gallery": {
            "chapter_anchor": {"x": 17.708, "z": 5.0, "yaw": 90.0, "bottom": 1.08},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(10.3, -0.5, 10.3, 2.0, -90, 2.2),
                    line(10.3, 8.0, 10.3, 10.7, -90, 2.2),
                    line(10.35, 0.0, 11.3, 0.0, 90, 2.0),
                    line(15.8, 10.65, 16.6, 10.65, 0, 1.8),
                ],
            },
        },
    },
    "chinese": {
        "approach": {
            "chapter_anchor": {"x": 9.158, "z": 23.6, "yaw": 90.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-4.8, 16.9, -4.8, 23.9, 180, 2.5),
                    line(4.8, 16.9, 4.8, 23.9, 180, 2.5),
                ],
            },
        },
        "gatehouse": {
            "layout": {"mode": "none"},
            "signage_anchor": {"x": -9.158, "z": 20.6, "yaw": -90.0, "bottom": 1.2, "width": 4.2, "height": 1.44},
        },
        "courtyard": {
            "chapter_anchor": {"x": 7.7, "z": 12.738, "yaw": 0.0, "bottom": 1.45},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-5.3, 5.9, -5.3, 10.8, -90, 2.4),
                    line(5.3, 5.9, 5.3, 10.8, 90, 2.4),
                ],
            },
        },
        "west_corridor": {
            "layout": {
                "mode": "lines",
                "door_clear": 2.2,
                "lines": [line(-11.7, 4.98, -11.7, 11.8, -90, 2.05)],
            },
            "chapter_anchor": {"x": -11.9, "z": 12.738, "yaw": 0.0, "bottom": 1.45},
        },
        "east_corridor": {
            "layout": {
                "mode": "lines",
                "door_clear": 2.2,
                "lines": [line(11.7, 4.98, 11.7, 11.8, 90, 2.05)],
            },
            "chapter_anchor": {"x": 11.9, "z": 12.738, "yaw": 0.0, "bottom": 1.45},
        },
        "main_hall": {
            "chapter_anchor": {"x": -8.6, "z": -6.708, "yaw": 180.0},
            "layout": {
                "mode": "lines",
                "lines": [
                    line(-4.8, 1.2, -4.8, -4.2, -90, 2.6),
                    line(4.8, 1.2, 4.8, -4.2, 90, 2.6),
                    line(-11.0, 0.6, -11.0, -4.4, -90, 2.5),
                    line(11.0, 0.6, 11.0, -4.4, 90, 2.5),
                ],
            },
        },
        "rear_garden": {
            "chapter_anchor": {"x": 13.158, "z": -8.6, "yaw": 90.0},
            "layout": {
                "mode": "lines",
                "keep_clear": [
                    {"shape": "rect", "bounds": [-1.8, -24.0, 1.8, -7.0]},
                    {"shape": "rect", "bounds": [-3.8, -21.0, 3.8, -15.5]},
                ],
                "lines": [
                    line(-7.3, -8.9, -7.3, -14.8, 180, 2.5),
                    line(7.3, -8.9, 7.3, -14.8, 180, 2.5),
                    line(-7.8, -17.4, -7.8, -21.1, 180, 2.5),
                    line(7.8, -17.4, 7.8, -21.1, 180, 2.5),
                ],
            },
        },
    },
}


# ---------------------------------------------------------------------------
# Obstacle patches (keep floor_obstacles consistent with the real decorations)
# ---------------------------------------------------------------------------
# removes: list of substrings matched against "note"
# keep/add: extra obstacles appended
OBSTACLE_PATCH: dict[str, dict[str, dict]] = {
    "museum": {
        "central_hall": {
            "add": [
                {"room": "central_hall", "shape": "rect", "bounds": [-2.95, 1.7, 2.95, 12.65],
                 "note": "中央大楼梯、扶手与起步平台"},
            ],
        },
    },
    "gallery": {
        "seq1": {"remove_notes": ["南墙长凳", "西墙长凳"]},
        "seq2": {"remove_notes": ["南墙长凳"]},
        "tall_room": {"remove_notes": ["中央长凳"]},
        "salon": {"remove_notes": ["沙龙阅读桌", "北墙长凳", "东墙长凳"]},
    },
    "modern": {
        "east_upper_hall": {"remove_notes": ["落地装饰占位：bench_steel_wood_01"]},
    },
    "chinese": {
        "main_hall": {
            "remove_notes": ["ming_chair", "屏风", "罗汉榻"],
            "add": [
                {"room": "main_hall", "shape": "circle", "center": [11.7, 3.0], "radius": 0.55,
                 "note": "铜钟与钟架"},
            ],
        },
    },
    "campus": {
        "auditorium": {
            "clear": True,
            "add": [
                {"room": "auditorium", "shape": "rect", "bounds": [3.4, -14.35, 5.8, -12.05],
                 "note": "藏书楼阅览桌（西列北）"},
                {"room": "auditorium", "shape": "rect", "bounds": [7.2, -14.35, 9.6, -12.05],
                 "note": "藏书楼阅览桌（中列北）"},
                {"room": "auditorium", "shape": "rect", "bounds": [11.0, -14.35, 13.4, -12.05],
                 "note": "藏书楼阅览桌（东列北）"},
                {"room": "auditorium", "shape": "rect", "bounds": [3.4, -7.95, 5.8, -5.65],
                 "note": "藏书楼阅览桌（西列南）"},
                {"room": "auditorium", "shape": "rect", "bounds": [7.2, -7.95, 9.6, -5.65],
                 "note": "藏书楼阅览桌（中列南）"},
                {"room": "auditorium", "shape": "rect", "bounds": [11.0, -7.95, 13.4, -5.65],
                 "note": "藏书楼阅览桌（东列南）"},
                {"room": "auditorium", "shape": "rect", "bounds": [2.2, -17.05, 15.4, -15.75],
                 "note": "藏书楼北墙书架"},
                {"room": "auditorium", "shape": "rect", "bounds": [16.75, -15.5, 18.0, -4.3],
                 "note": "藏书楼东墙书架"},
                {"room": "auditorium", "shape": "rect", "bounds": [9.45, -3.75, 12.35, -2.55],
                 "note": "借还书台"},
                {"room": "auditorium", "shape": "rect", "bounds": [12.75, -3.8, 14.15, -2.75],
                 "note": "借还台旁书柜"},
            ],
        },
        "club_gallery": {
            "clear": True,
            "remove_notes": ["club_stool"],
            "add": [
                {"room": "club_gallery", "shape": "rect", "bounds": [12.2, 5.2, 15.0, 10.9],
                 "note": "东翼室内楼梯与栏杆"},
            ],
        },
        "honor_corridor": {
            "clear": True,
            "remove_notes": ["bench_steel_wood_01", "trophy_case"],
            "add": [
                {"room": "honor_corridor", "shape": "rect", "bounds": [-15.0, 5.2, -12.2, 10.9],
                 "note": "西翼室内楼梯与栏杆"},
            ],
        },
        "honor_gallery": {
            "clear": True,
            "remove_notes": ["bench_steel_wood_01", "showcase"],
            "add": [
                {"room": "honor_gallery", "shape": "rect", "bounds": [-15.0, 4.4, -12.2, 10.9],
                 "note": "二层西侧楼梯井与护栏"},
            ],
        },
        "reading_gallery": {
            "clear": True,
            "remove_notes": ["", "reading_chair", "reading_stool"],
            "add": [
                {"room": "reading_gallery", "shape": "rect", "bounds": [12.2, 4.4, 15.0, 10.9],
                 "note": "二层东侧楼梯井与护栏"},
                {"room": "reading_gallery", "shape": "rect", "bounds": [12.1, -2.0, 15.1, 1.05],
                 "note": "阅读廊北墙阅读桌与方凳"},
                {"room": "reading_gallery", "shape": "rect", "bounds": [16.65, -0.35, 18.0, 2.35],
                 "note": "阅读廊东墙书架（北）"},
                {"room": "reading_gallery", "shape": "rect", "bounds": [16.65, 8.55, 18.0, 11.25],
                 "note": "阅读廊东墙书架（南）"},
                {"room": "reading_gallery", "shape": "rect", "bounds": [16.05, 6.25, 17.25, 8.35],
                 "note": "东墙阅读角官帽椅与茶几"},
            ],
        },
    },
}


# ---------------------------------------------------------------------------
# Per-hall sign face designs (story_signage.gd reads chapter_style/signage_style)
# Every hall gets a distinct form + palette that matches its walls/theme.
# ---------------------------------------------------------------------------

def S(**kw):
    return kw


STYLES: dict[str, dict[str, dict]] = {
    "museum": {
        "entrance_foyer": {
            "chapter_style": S(form="brass", width=1.95, height=1.25, bottom=1.05, bg="#2a211b",
                frame="#b58a4b", accent="#caa25e", text="#f4ecdc", muted="#c8b895", thesis="#e8dcc4",
                frame_style="full", ornament="rosettes", accent_side="bottom"),
            "signage_style": S(form="brass", width=2.9, height=2.35, bottom=1.05, bg="#262e2a",
                frame="#b58a4b", accent="#caa25e", text="#f4ecdc", muted="#c8b895", thesis="#e8dcc4",
                frame_style="double", ornament="rosettes", accent_side="bottom"),
        },
        "central_hall": {
            "chapter_style": S(form="monolith", width=2.2, height=1.25, bottom=1.2, bg="#46413a",
                frame="#b58a4b", accent="#caa25e", text="#f6efe1", muted="#cfc3ad", thesis="#e9dfcd",
                frame_style="double", ornament="pilasters", accent_side="top"),
        },
        "west_wing": {
            "chapter_style": S(form="arch", width=1.95, height=1.45, bottom=1.05, bg="#4b2520",
                frame="#c39a55", accent="#d8b36b", text="#f3e7d2", muted="#d1b78d", thesis="#eadcc2",
                frame_style="arch", ornament="arch", accent_side="bottom"),
        },
        "east_wing": {
            "chapter_style": S(form="slate", width=2.1, height=1.25, bottom=1.05, bg="#2d3a3b",
                frame="#b08d55", accent="#8fb0a6", text="#eef0e6", muted="#b9c6bd", thesis="#d9e2d8",
                frame_style="rails", ornament="bars", accent_side="top", align="left"),
        },
        "rear_hall": {
            "chapter_style": S(form="timber", width=2.0, height=1.25, bottom=1.05, bg="#4a3526",
                frame="#a8834e", accent="#c9a86a", text="#f2e6cf", muted="#cbb694", thesis="#e6d6b8",
                frame_style="full", ornament="slats", accent_side="left", align="left"),
        },
        "special_exhibition": {
            "chapter_style": S(form="velvet", width=2.0, height=1.3, bottom=1.1, bg="#201f26",
                frame="#c9a45c", accent="#e0c07a", text="#f5f2ea", muted="#bdb7a4", thesis="#e6dfcf",
                frame_style="double", ornament="crown", accent_side="bottom"),
        },
    },
    "gallery": {
        "vestibule": {
            "signage_style": S(form="portal", width=2.9, height=2.35, bottom=1.05, bg="#223a32",
                frame="#b99255", accent="#c7a468", text="#f4efe2", muted="#c7c0a9", thesis="#ebe4d2",
                frame_style="full", ornament="standoffs", accent_side="left"),
        },
        "seq1": {
            "chapter_style": S(form="glass", width=2.0, height=1.25, bottom=1.1, bg="#332c24",
                frame="#b08c52", accent="#caa25e", text="#f6f0e2", muted="#cfc2aa", thesis="#e9dfca",
                frame_style="rails", ornament="standoffs", accent_side="none", depth=0.05),
        },
        "seq2": {
            "chapter_style": S(form="colorbox", width=2.0, height=1.2, bottom=1.05, bg="#1f2c52",
                frame="#c79a3f", accent="#d9b45a", text="#f4ecd9", muted="#cbb98f", thesis="#eadfc5",
                frame_style="full", ornament="tiles", accent_side="left"),
        },
        "tall_room": {
            "chapter_style": S(form="atelier", width=1.75, height=1.55, bottom=1.05, bg="#23313a",
                frame="#b98f52", accent="#d2ab6d", text="#f4efe4", muted="#c9c1ad", thesis="#e6dfcd",
                frame_style="full", ornament="sconces", accent_side="top"),
        },
        "courtyard": {
            "chapter_style": S(form="garden", width=2.1, height=1.25, bottom=1.1, bg="#1f4741",
                frame="#b47a45", accent="#c99763", text="#f0eadc", muted="#c2cdc4", thesis="#dfe8df",
                frame_style="rails", ornament="pergola", accent_side="top"),
        },
        "salon": {
            "chapter_style": S(form="salon", width=1.9, height=1.3, bottom=1.08, bg="#34402f",
                frame="#d0a862", accent="#d8b574", text="#f5ecd9", muted="#cdc3a7", thesis="#e8dfc7",
                frame_style="double", ornament="rosettes", accent_side="bottom"),
        },
    },
    "modern": {
        "atrium": {
            "chapter_style": S(form="concrete", width=2.1, height=1.25, bottom=2.0, bg="#3a3f42",
                frame="#15171a", accent="#c9a25c", text="#f3f0e8", muted="#c8c4b8", thesis="#e4dfd2",
                frame_style="full", ornament="bars", accent_side="bottom"),
            "signage_style": S(form="concrete_wide", width=2.9, height=2.35, bottom=1.05, bg="#343a3d",
                frame="#14171a", accent="#c9a25c", text="#f2efe8", muted="#c3c2ba", thesis="#e6e2d8",
                frame_style="double", ornament="bars", accent_side="left"),
        },
        "north_court": {
            "chapter_style": S(form="garden_plaque", width=1.85, height=1.2, bottom=1.08, bg="#333b39",
                frame="#6e5138", accent="#c2a067", text="#f0ebdf", muted="#c2c7be", thesis="#e2e4db",
                frame_style="full", ornament="pins", accent_side="none"),
        },
        "west_volume": {
            "chapter_style": S(form="oak", width=2.0, height=1.25, bottom=1.05, bg="#6f5234",
                frame="#1d2023", accent="#d0aa70", text="#f6ecd9", muted="#d3c2a4", thesis="#e8dcc4",
                frame_style="rails", ornament="tabs", accent_side="left"),
        },
        "west_mezzanine": {
            "chapter_style": S(form="steel", width=1.9, height=1.28, bottom=1.05, bg="#22313a",
                frame="#141a1f", accent="#b08a55", text="#f1f3ee", muted="#c0cac8", thesis="#e0e6e3",
                frame_style="double", ornament="standoffs", accent_side="top"),
        },
        "east_volume": {
            "chapter_style": S(form="terrazzo", width=2.0, height=1.25, bottom=1.05, bg="#403c36",
                frame="#191c1e", accent="#c67a52", text="#f5efe5", muted="#cfc7b9", thesis="#e7dfd0",
                frame_style="full", ornament="pilasters", accent_side="left"),
        },
        "east_upper_hall": {
            "chapter_style": S(form="tall_plate", width=1.85, height=1.4, bottom=1.1, bg="#3a342c",
                frame="#a5844e", accent="#c7a469", text="#f5f0e5", muted="#cec5b3", thesis="#e8e0cf",
                frame_style="rails", ornament="crown", accent_side="top"),
        },
    },
    "tech": {
        "approach_plaza": {
            "chapter_style": S(form="beacon", width=2.0, height=1.25, bottom=1.15, bg="#0b1320",
                frame="#16283c", accent="#38c7ff", text="#eaf7ff", muted="#9fc6de", thesis="#cfe9f7",
                frame_style="thick", ornament="led", accent_side="left"),
        },
        "ring_foyer": {
            "chapter_style": S(form="orbit", width=1.9, height=1.3, bottom=1.05, bg="#0d1a2b",
                frame="#1d3b55", accent="#35d6e8", text="#eaf8ff", muted="#9ec3d6", thesis="#cde7f2",
                frame_style="rails", ornament="tabs", accent_side="top"),
            "signage_style": S(form="orbit_wide", width=2.9, height=2.35, bottom=1.05, bg="#0c1524",
                frame="#1b344c", accent="#35d6e8", text="#eef9ff", muted="#a7c8da", thesis="#d7edf7",
                frame_style="double", ornament="led", accent_side="left"),
        },
        "immersion_hall": {
            "chapter_style": S(form="hud", width=2.1, height=1.25, bottom=1.15, bg="#060b14",
                frame="#1b1730", accent="#e24aa8", text="#f4f1ff", muted="#b9aed6", thesis="#ddd4ef",
                frame_style="double", ornament="ticks", accent_side="bottom"),
        },
        "upper_gallery": {
            "chapter_style": S(form="hologram", width=1.95, height=1.25, bottom=1.08, bg="#0b1826",
                frame="#1f4960", accent="#39cfff", text="#e9fbff", muted="#96c2d5", thesis="#c7e8f4",
                frame_style="full", ornament="led", accent_side="right"),
        },
        "upper_catwalk": {
            "chapter_style": S(form="signal", width=2.0, height=1.25, bottom=1.08, bg="#141821",
                frame="#2d3442", accent="#e14aa5", text="#f5f2f8", muted="#b6b9c6", thesis="#ddd8e4",
                frame_style="rails", ornament="bars", accent_side="left"),
        },
    },
    "campus": {
        "forecourt": {
            "chapter_style": S(form="school_gate", width=2.0, height=1.25, bottom=1.15, bg="#22392d",
                frame="#a97c4a", accent="#d2b071", text="#f4eedf", muted="#c8c2ae", thesis="#e6dfc9",
                frame_style="full", ornament="tabs", accent_side="bottom"),
        },
        "entry_hall": {
            "signage_style": S(form="school_board", width=2.9, height=2.35, bottom=1.05, bg="#233b2f",
                frame="#a97c4a", accent="#d2b071", text="#f4eedf", muted="#c8c2ae", thesis="#e6dfc9",
                frame_style="double", ornament="rosettes", accent_side="bottom"),
        },
        "courtyard": {
            "chapter_style": S(form="garden_board", width=1.9, height=1.25, bottom=1.45, bg="#1e3329",
                frame="#6d4f36", accent="#cdbb96", text="#f2efe2", muted="#c3c7b6", thesis="#e2e4d4",
                frame_style="rails", ornament="pins", accent_side="top"),
        },
        "honor_corridor": {
            "chapter_style": S(form="honor", width=1.95, height=1.25, bottom=1.1, bg="#4a2018",
                frame="#b99355", accent="#d3b375", text="#f6ecd8", muted="#d0bb95", thesis="#ead9ba",
                frame_style="double", ornament="rosettes", accent_side="bottom"),
        },
        "club_gallery": {
            "chapter_style": S(form="notice", width=2.0, height=1.22, bottom=1.1, bg="#2f4a3b",
                frame="#b08a55", accent="#d7bb82", text="#f4efdf", muted="#c9cdb9", thesis="#e4e3cf",
                frame_style="full", ornament="pins", accent_side="top"),
        },
        "auditorium": {
            "chapter_style": S(form="library", width=2.1, height=1.25, bottom=1.12, bg="#3d2b1e",
                frame="#b48c52", accent="#cda965", text="#f4ead6", muted="#cbb795", thesis="#e8d9bd",
                frame_style="full", ornament="books", accent_side="top"),
        },
        "honor_gallery": {
            "chapter_style": S(form="archival", width=1.95, height=1.28, bottom=1.1, bg="#2c3f45",
                frame="#9a7a4a", accent="#d0b278", text="#f2efe6", muted="#c3cbc7", thesis="#e0e4dc",
                frame_style="double", ornament="tabs", accent_side="left"),
        },
        "reading_gallery": {
            "chapter_style": S(form="reader", width=1.85, height=1.25, bottom=1.1, bg="#27423d",
                frame="#b08c55", accent="#d2b27a", text="#f2efe4", muted="#c5d0c8", thesis="#e0e7dd",
                frame_style="rails", ornament="standoffs", accent_side="top"),
        },
    },
    "chinese": {
        "gatehouse": {
            "signage_style": S(form="lacquer_wide", width=4.2, height=1.44, bottom=1.2, bg="#2c1c15",
                frame="#7a231a", accent="#d1a85d", text="#f6ead0", muted="#dcc29a", thesis="#efdcbb",
                frame_style="full", ornament="plaque_ears", accent_side="top"),
        },
        "approach": {
            "chapter_style": S(form="stone_stela", width=1.85, height=1.25, bottom=1.25, bg="#2c2a27",
                frame="#8c6c42", accent="#c9a566", text="#f2e8d4", muted="#c3b493", thesis="#e5d9bf",
                frame_style="full", ornament="seal", accent_side="bottom"),
        },
        "courtyard": {
            "chapter_style": S(form="lacquer", width=1.9, height=1.25, bottom=1.45, bg="#7a231a",
                frame="#2a1a12", accent="#d1a85d", text="#f6ead0", muted="#dcc29a", thesis="#efdcbb",
                frame_style="full", ornament="tabs", accent_side="top"),
        },
        "west_corridor": {
            "chapter_style": S(form="bamboo_slip", width=1.38, height=1.15, bottom=1.45, bg="#4a3520",
                frame="#22150d", accent="#c9a25c", text="#f5e9d0", muted="#d2bd98", thesis="#e8d8ba",
                frame_style="rails", ornament="slats", accent_side="none"),
        },
        "east_corridor": {
            "chapter_style": S(form="ink_scroll", width=1.38, height=1.15, bottom=1.45, bg="#2b2f2c",
                frame="#59402c", accent="#c23a2c", text="#f4f0e3", muted="#c8c4b4", thesis="#e4e0d2",
                frame_style="rails", ornament="roller", accent_side="none"),
        },
        "main_hall": {
            "chapter_style": S(form="imperial_plaque", width=2.3, height=1.2, bottom=1.45, bg="#251a13",
                frame="#7a231a", accent="#d4ad62", text="#f5e3b8", muted="#cdb58a", thesis="#ead6a7",
                frame_style="thick", ornament="plaque_ears", accent_side="top"),
        },
        "rear_garden": {
            "chapter_style": S(form="moon_gate", width=1.9, height=1.3, bottom=1.05, bg="#25423a",
                frame="#2a1a12", accent="#c9a25c", text="#f1ead8", muted="#c4cdbd", thesis="#e1e6d8",
                frame_style="double", ornament="moon", accent_side="bottom"),
        },
    },
}


# ---------------------------------------------------------------------------
# Per-hall pedestal designs (exhibit_builder.gd reads rooms[].display_style)
# Every hall has a distinct form + palette matching its walls and exhibits.
# ---------------------------------------------------------------------------

def D(**kw):
    return kw


DISPLAY_STYLES: dict[str, dict[str, dict]] = {
    "museum": {
        "entrance_foyer": D(style="box", height=0.90, body="#3b2f28", foot="#26231f", cap="#c7b79a",
            trim="#b08a4f", plaque_material="#2a211b"),
        "central_hall": D(style="column", height=0.88, body="#d6cdb9", foot="#5a5147", cap="#b9a98d",
            trim="#8c6b3e", plaque_material="#3b3328"),
        "west_wing": D(style="fluted", height=0.92, body="#4a3a2d", foot="#2e2a26", cap="#cfc3aa",
            trim="#b58a4b", plaque_material="#2f241c"),
        "east_wing": D(style="tiered", height=0.94, body="#3a4344", foot="#24292a", cap="#b7c2bc",
            trim="#b08d55", plaque_material="#222728"),
        "rear_hall": D(style="frame", height=0.88, body="#4a3526", foot="#2b211a", cap="#cbb894",
            trim="#a8834e", plaque_material="#2b1f16"),
        "special_exhibition": D(style="octagon", height=0.94, body="#26242c", foot="#17161b", cap="#c9a45c",
            trim="#e0c07a", plaque_material="#1d1b22"),
    },
    "gallery": {
        "seq1": D(style="round", height=0.90, body="#e7e2d7", foot="#c9c3b5", cap="#f4efe4",
            trim="#b08c52", plaque_material="#e7e2d7"),
        "seq2": D(style="box", height=0.88, body="#1f2c52", foot="#141a2e", cap="#c79a3f",
            trim="#c79a3f", plaque_material="#141a2e"),
        "tall_room": D(style="column", height=0.90, body="#e6dfd0", foot="#5b4431", cap="#b98f52",
            trim="#b98f52", plaque_material="#3a2c20"),
        "courtyard": D(style="stone", height=0.92, body="#6d6a62", foot="#3f3d39", cap="#9fa39a",
            trim="#b47a45", plaque_material="#3f3d39"),
        "salon": D(style="tapered", height=0.90, body="#efe7d8", foot="#6b4d35", cap="#b38b4e",
            trim="#b38b4e", plaque_material="#4a3524"),
    },
    "modern": {
        "atrium": D(style="stone", height=0.90, body="#b9b5ad", foot="#8f8b84", cap="#d4cfc5",
            trim="#c9a25c", plaque_material="#2a2d30"),
        "north_court": D(style="tiered", height=0.90, body="#333b39", foot="#232928", cap="#6e5138",
            trim="#c2a067", plaque_material="#232928"),
        "west_volume": D(style="box", height=0.88, body="#c8a171", foot="#1d2023", cap="#2f3337",
            trim="#1d2023", plaque_material="#1d2023"),
        "west_mezzanine": D(style="frame", height=0.90, body="#dfe4e2", foot="#202326", cap="#b08a55",
            trim="#202326", plaque_material="#202326"),
        "east_volume": D(style="tapered", height=0.90, body="#d8d3c7", foot="#2a2e31", cap="#a65f3c",
            trim="#2a2e31", plaque_material="#2a2e31"),
        "east_upper_hall": D(style="cantilever", height=0.92, body="#eeece6", foot="#9c7a45", cap="#eeece6",
            trim="#9c7a45", plaque_material="#3a3226"),
    },
    "tech": {
        "approach_plaza": D(style="tech", height=0.92, body="#0b1320", foot="#16283c", cap="#1f3648",
            trim="#38c7ff", glow=True, plaque_material="#0b1320"),
        "ring_foyer": D(style="round", height=0.90, body="#0d1a2b", foot="#1d3b55", cap="#14304a",
            trim="#35d6e8", glow=True, plaque_material="#0d1a2b"),
        "immersion_hall": D(style="octagon", height=0.92, body="#060b14", foot="#1b1730", cap="#241a38",
            trim="#e24aa8", glow=True, plaque_material="#060b14"),
        "upper_gallery": D(style="frame", height=0.90, body="#0b1826", foot="#1f4960", cap="#27384a",
            trim="#39cfff", glow=True, plaque_material="#0b1826"),
        "upper_catwalk": D(style="fluted", height=0.90, body="#141821", foot="#0c0f15", cap="#2d3442",
            trim="#e14aa5", glow=True, plaque_material="#141821"),
    },
    "campus": {
        "forecourt": D(style="stone", height=0.90, body="#22392d", foot="#3a3b36", cap="#a97c4a",
            trim="#d2b071", plaque_material="#22392d"),
        "courtyard": D(style="octagon", height=0.88, body="#1e3329", foot="#6d4f36", cap="#cdbb96",
            trim="#6d4f36", plaque_material="#3a2a1c"),
        "honor_corridor": D(style="tiered", height=0.92, body="#4a2018", foot="#2e140f", cap="#d3b375",
            trim="#b99355", plaque_material="#2e140f"),
        "club_gallery": D(style="box", height=0.88, body="#6b4a32", foot="#3d2a1d", cap="#d9c9a8",
            trim="#3f6b52", plaque_material="#3d2a1d"),
        "auditorium": D(style="fluted", height=0.90, body="#3d2b1e", foot="#261a12", cap="#cda965",
            trim="#b48c52", plaque_material="#261a12"),
        "honor_gallery": D(style="frame", height=0.90, body="#e8e2d4", foot="#5a3f2c", cap="#2f5a45",
            trim="#5a3f2c", plaque_material="#3a2c20"),
        "reading_gallery": D(style="round", height=0.88, body="#cfd9cd", foot="#4a3a2c", cap="#b08c55",
            trim="#4a3a2c", plaque_material="#3a2e22"),
    },
    "chinese": {
        "approach": D(style="stone", height=0.88, body="#2c2a27", foot="#1b1917", cap="#8c6c42",
            trim="#c9a566", plaque_material="#1b1917"),
        "courtyard": D(style="tiered", height=0.90, body="#7a231a", foot="#2a1a12", cap="#d1a85d",
            trim="#d1a85d", plaque_material="#2a1a12"),
        "west_corridor": D(style="box", height=0.86, body="#d9c48f", foot="#4a3222", cap="#3a2e20",
            trim="#8c2a20", plaque_material="#3a2e20"),
        "east_corridor": D(style="round", height=0.86, body="#ede4cf", foot="#3b271a", cap="#f6f0e2",
            trim="#9c2c20", plaque_material="#3b271a"),
        "main_hall": D(style="column", height=0.92, body="#251a13", foot="#7a231a", cap="#d4ad62",
            trim="#d4ad62", plaque_material="#251a13"),
        "rear_garden": D(style="octagon", height=0.88, body="#25423a", foot="#2a1a12", cap="#c9a25c",
            trim="#c9a25c", plaque_material="#2a1a12"),
    },
}


def apply_patch(payload: dict, venue_id: str) -> None:
    designs = DESIGNS.get(venue_id, {})
    for room in payload.get("rooms", []):
        rid = str(room.get("id") or "")
        spec = designs.get(rid)
        if not spec:
            continue
        if "role" in spec:
            room["role"] = spec["role"]
        if "layout" in spec:
            room["layout"] = spec["layout"]
            room.pop("placement_lines", None)
        if "chapter_anchor" in spec:
            if spec["chapter_anchor"] is None:
                room.pop("chapter_anchor", None)
            else:
                room["chapter_anchor"] = spec["chapter_anchor"]
        for key in ("chapter_style", "display_style", "signage_style"):
            if key in spec:
                if spec[key] is None:
                    room.pop(key, None)
                else:
                    room[key] = spec[key]
        style_spec = STYLES.get(venue_id, {}).get(rid, {})
        for key in ("chapter_style", "signage_style"):
            if key in style_spec:
                room[key] = style_spec[key]
        display_spec = DISPLAY_STYLES.get(venue_id, {}).get(rid)
        if display_spec:
            room["display_style"] = display_spec

    obstacles = list(payload.get("floor_obstacles", []) or [])
    patches = OBSTACLE_PATCH.get(venue_id, {})
    for rid, patch in patches.items():
        removes = patch.get("remove_notes") or []
        clear = bool(patch.get("clear"))
        kept = []
        for obstacle in obstacles:
            if not isinstance(obstacle, dict):
                continue
            if str(obstacle.get("room") or "") != rid:
                kept.append(obstacle)
                continue
            if clear:
                continue
            note = str(obstacle.get("note") or "")
            if any(token and token in note for token in removes):
                continue
            kept.append(obstacle)
        obstacles = kept
        obstacles.extend(patch.get("add") or [])
    payload["floor_obstacles"] = obstacles


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    ok = True
    for venue in DESIGNS:
        path = VENUE_ROOT / venue / "venue.json"
        payload = json.loads(path.read_text(encoding="utf-8"))
        before_rooms = {r["id"]: r.get("layout") for r in payload.get("rooms", [])}
        if not args.check:
            apply_patch(payload, venue)
            path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        ctx = VenueLayout(payload)
        print(f"=== {venue} ===")
        for room in payload.get("rooms", []):
            rid = str(room.get("id") or "")
            role = room.get("role")
            cap = ctx.capacity(rid)
            lines = ctx.segments(rid)
            note = ""
            if role not in ("gallery", "open", "foyer"):
                note = f"(role={role}, 不作展厅)" if role not in ("foyer",) else "(foyer)"
            elif cap <= 0:
                note = "(无展位)"
            print(f"  {rid:20s} role={role:9s} cap={cap:2d}{note}  segs={[(round(s.length,1), s.capacity) for s in lines]}")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
