"""Gate 9 · 中华传统馆专用构件资产族（6 件，项目 authored 简化件）。

Run: .venv\\Scripts\\python.exe scripts\\gate9\\gen_chinese.py
pivot 约定：floor_center / bracket_center / wall_center_bottom / sill_center / segment_start（Y-up，米）。
"""

from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from assetlib import (  # noqa: E402
    MATERIAL_SET_IDS,
    SPECIAL_MATERIAL_IDS,
    AssetBuilder,
    Mesh,
    box,
    cylinder,
    fix_orientation,
    lathe,
    torus,
)

ALLOWED = set(MATERIAL_SET_IDS) | set(SPECIAL_MATERIAL_IDS)
STONE = "stone_sandstone_carved"
DARK = "floor_granite_dark"
WOOD_D = "wood_walnut_veneer"
WOOD_L = "wood_teak_slat"
BRASS = "metal_brass_brushed"
WALL = "wall_limestone_ashlar"
PAPER = "wall_plaster_warm"
TILE = "roof_clay_tile"


def add(builder, mesh, material):
    if material not in ALLOWED:
        raise SystemExit(f"{builder.asset_id}: bad material {material}")
    return builder.add(mesh, material)


def _quad(vs, fs, pts, outward):
    a, b, c, d = [np.asarray(p, float) for p in pts]
    if float(np.dot(np.cross(b - a, c - a), np.asarray(outward, float))) < 0.0:
        b, c = c, b
    i = len(vs)
    vs.extend([a, b, c, d])
    fs.extend([[i, i + 1, i + 2], [i, i + 2, i + 3]])


def wall_with_hole(width, height, radius, center_y, thickness, segments=48):
    hw = width * 0.5
    fz, bz = thickness * 0.5, -thickness * 0.5
    vs, fs = [], []

    def ray(ang):
        cx, cy = math.cos(ang), math.sin(ang)
        cand = []
        if abs(cx) > 1e-9:
            cand.append(hw / abs(cx))
        if abs(cy) > 1e-9:
            cand.append(((height - center_y) if cy > 0 else center_y) / abs(cy))
        t = min(cand)
        return np.array([t * cx, center_y + t * cy])

    for i in range(segments):
        t0 = math.tau * i / segments
        t1 = math.tau * (i + 1) / segments
        i0 = np.array([radius * math.cos(t0), center_y + radius * math.sin(t0)])
        i1 = np.array([radius * math.cos(t1), center_y + radius * math.sin(t1)])
        o0, o1 = ray(t0), ray(t1)
        for zf, n in ((fz, (0, 0, 1)), (bz, (0, 0, -1))):
            _quad(
                vs,
                fs,
                [
                    np.array([i0[0], i0[1], zf]),
                    np.array([o0[0], o0[1], zf]),
                    np.array([o1[0], o1[1], zf]),
                    np.array([i1[0], i1[1], zf]),
                ],
                n,
            )
        tm = (t0 + t1) * 0.5
        rad = np.array([math.cos(tm), math.sin(tm), 0])
        _quad(
            vs,
            fs,
            [
                np.array([i0[0], i0[1], fz]),
                np.array([i1[0], i1[1], fz]),
                np.array([i1[0], i1[1], bz]),
                np.array([i0[0], i0[1], bz]),
            ],
            -rad,
        )
        _quad(
            vs,
            fs,
            [
                np.array([o0[0], o0[1], fz]),
                np.array([o0[0], o0[1], bz]),
                np.array([o1[0], o1[1], bz]),
                np.array([o1[0], o1[1], fz]),
            ],
            rad,
        )
    mesh = Mesh(np.array(vs), np.array(fs))
    fix_orientation(mesh)
    return mesh


def build_column_base():
    b = AssetBuilder("column_base_stone_01", "chinese", generator=__file__)
    add(b, box((0.50, 0.07, 0.50), (0, 0, 0), bevel=0.012), STONE)
    add(b, box((0.46, 0.05, 0.46), (0, 0.07, 0), bevel=0.010), STONE)
    add(b, box((0.465, 0.012, 0.465), (0, 0.108, 0), bevel=0.003), DARK)
    add(b, lathe([(0.19, 0.12), (0.225, 0.135), (0.245, 0.16), (0.238, 0.19), (0.215, 0.215), (0.19, 0.235)], segments=20), STONE)
    add(b, lathe([(0.15, 0.235), (0.172, 0.26), (0.18, 0.30), (0.172, 0.34), (0.155, 0.365)], segments=20), STONE)
    add(b, cylinder(0.128, 0.035, (0, 0.365, 0), segments=20), STONE)
    for sx in (-1, 1):
        for sz in (-1, 1):
            add(b, box((0.10, 0.045, 0.10), (sx * 0.185, 0.075, sz * 0.185), bevel=0.006), STONE)
    b.add_collision_box((0.50, 0.44, 0.50), (0, 0.22, 0))
    b.finalize(pivot="floor_center", import_note=(
        "LOD 6/14 m (LOD1 35%/LOD2 10%). Collision: 1 box 0.50x0.44x0.50 (centre y=0.22, floor). "
        "Materials: stone_sandstone_carved (基座/覆盆/鼓墩/鼓镜/四角海棠块), floor_granite_dark (影缝). "
        "项目 authored 简化件：覆盆+鼓墩+鼓镜轮廓；无莲瓣/卷草浮雕与榫槽，建议后续委托细化。"))


def build_dougong():
    b = AssetBuilder("dougong_bracket_01", "chinese", generator=__file__)
    add(b, box((0.32, 0.20, 0.32), (0, 0, 0), bevel=0.012), WOOD_D)
    for sx in (-1, 1):
        for sz in (-1, 1):
            add(b, box((0.075, 0.075, 0.075), (sx * 0.16, 0.14, sz * 0.16), bevel=0.006), WOOD_D)
    add(b, box((1.00, 0.10, 0.14), (0, 0.20, 0), bevel=0.010), WOOD_L)
    add(b, box((0.14, 0.10, 1.00), (0, 0.20, 0), bevel=0.010), WOOD_L)
    add(b, box((0.86, 0.09, 0.12), (0, 0.30, 0), bevel=0.009), WOOD_L)
    add(b, box((0.12, 0.09, 0.86), (0, 0.30, 0), bevel=0.009), WOOD_L)
    add(b, box((0.72, 0.08, 0.11), (0, 0.385, 0), bevel=0.008), WOOD_D)
    add(b, box((0.11, 0.08, 0.72), (0, 0.385, 0), bevel=0.008), WOOD_D)
    for axis in ("x", "z"):
        for sgn in (-1, 1):
            if axis == "x":
                m = box((0.44, 0.075, 0.11), (0, 0, 0), bevel=0.008)
                m = m.rotated((0, 0, -sgn * 12.0), (0, 0, 0), (sgn * 0.26, 0.46, 0))
            else:
                m = box((0.11, 0.075, 0.44), (0, 0, 0), bevel=0.008)
                m = m.rotated((-sgn * 12.0, 0, 0), (0, 0, 0), (0, 0.46, sgn * 0.26))
            add(b, m, WOOD_L)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for yy, off in ((0.24, 0.44), (0.325, 0.37)):
                add(b, box((0.095, 0.095, 0.095), (sx * off, yy, 0), bevel=0.006), WOOD_D)
                add(b, box((0.095, 0.095, 0.095), (0, yy, sz * off), bevel=0.006), WOOD_D)
    add(b, box((1.00, 0.12, 0.12), (0, 0.47, 0), bevel=0.010), WOOD_D)
    add(b, box((0.12, 0.11, 1.00), (0, 0.47, 0), bevel=0.010), WOOD_D)
    add(b, box((0.92, 0.10, 0.10), (0, 0.585, 0), bevel=0.008), WOOD_D)
    for sx in (-1, 1):
        add(b, cylinder(0.014, 0.025, (sx * 0.30, 0.585, 0), segments=10), BRASS)
    b.add_collision_box((1.0, 0.64, 1.0), (0, 0.32, 0))
    b.finalize(pivot="bracket_center", import_note=(
        "LOD 6/14 m. Collision: 1 box 1.0x0.64x1.0 (centre y=0.32) covering 枋至栌斗体积. "
        "Materials: wood_walnut_veneer (栌斗/斗欹/瓜子拱/枋), wood_teak_slat (华拱/泥道拱/慢拱/昂), metal_brass_brushed (斗口销钉). "
        "项目 authored 简化件：柱头斗拱（栌斗+两跳拱+昂+柱头/罗汉枋+8 散斗）；无卷杀/拱瓣剖面，建议后续委托。"))


def build_moon_gate():
    b = AssetBuilder("moon_gate_01", "chinese", generator=__file__)
    add(b, wall_with_hole(2.6, 2.8, 0.80, 1.30, 0.24, segments=48), WALL)
    for zf in (0.135, -0.135):
        add(b, torus(0.815, 0.045, 0.0, major_segments=36, minor_segments=6).rotated((90, 0, 0), (0, 0, 0), (0, 1.30, zf)), STONE)
    add(b, box((1.86, 0.14, 0.46), (0, 0, 0), bevel=0.020), STONE)
    add(b, box((2.70, 0.10, 0.40), (0, 2.80, 0), bevel=0.010), TILE)
    add(b, box((2.64, 0.08, 0.34), (0, 2.72, 0), bevel=0.008), STONE)
    for sx in (-1, 1):
        add(b, box((0.14, 0.70, 0.26), (sx * 1.23, 1.05, 0), bevel=0.008), STONE)
    b.add_collision_box((0.50, 2.80, 0.24), (-1.05, 1.40, 0))
    b.add_collision_box((0.50, 2.80, 0.24), (1.05, 1.40, 0))
    b.add_collision_box((1.60, 0.50, 0.24), (0, 0.25, 0))
    b.add_collision_box((1.60, 0.80, 0.24), (0, 2.40, 0))
    b.add_collision_box((0.22, 0.80, 0.24), (-0.70, 1.70, 0))
    b.add_collision_box((0.22, 0.80, 0.24), (0.70, 1.70, 0))
    b.finalize(pivot="wall_center_bottom", import_note=(
        "LOD 6/14 m. Collision: 6 boxes approximate 2.6x2.8 wall with 1.6 m circular opening (2 piers+sill+head+2 spandrels); opening remains walkable. "
        "Materials: wall_limestone_ashlar (墙身), stone_sandstone_carved (门圈石/门槛/角柱石/压顶石), roof_clay_tile (瓦顶). "
        "项目 authored 简化件：真圆孔墙身 mesh + 双面门圈石；总尺寸 2.6x2.8 墙身 + 0.1 m 压顶（bbox 高 2.9）；无砖缝/瓦当，建议后续委托。"))


def build_lattice():
    b = AssetBuilder("lattice_panel_01", "chinese", generator=__file__)
    for x in (-0.655, 0.655):
        add(b, box((0.09, 1.90, 0.09), (x, 0, 0), bevel=0.008), WOOD_L)
    for y in (0.0, 1.81):
        add(b, box((1.40, 0.09, 0.09), (0, y, 0), bevel=0.008), WOOD_L)
    add(b, box((1.22, 1.72, 0.012), (0, 0.09, -0.030)), PAPER)
    add(b, box((1.28, 0.07, 0.07), (0, 1.00, 0), bevel=0.006), WOOD_L)
    for x in (-0.35, 0.0, 0.35):
        add(b, box((0.035, 1.72, 0.040), (x, 0.09, 0.005), bevel=0.004), WOOD_D)
    for y in (0.30, 0.60, 1.20, 1.55):
        add(b, box((1.24, 0.035, 0.040), (0, y, 0.005), bevel=0.004), WOOD_D)
    add(b, box((1.26, 0.045, 0.050), (0, 0.92, 0.005), bevel=0.004), WOOD_D)
    add(b, box((1.50, 0.06, 0.16), (0, -0.06, 0), bevel=0.008), STONE)
    b.add_collision_box((1.4, 1.9, 0.14), (0, 0.95, 0))
    b.finalize(pivot="sill_center", import_note=(
        "LOD 6/14 m. Collision: 1 box 1.4x1.9x0.14 (centre y=0.95). Materials: wood_teak_slat (框/中槛), wood_walnut_veneer (棂条), "
        "wall_plaster_warm (纸面背板), stone_sandstone_carved (窗台). 项目 authored 简化件：双线框+直棂格；无冰裂纹/海棠棂，建议后续委托。"))


def build_pool_edge():
    b = AssetBuilder("pool_edge_stone_01", "chinese", generator=__file__)
    add(b, box((2.02, 0.06, 0.48), (1.0, 0, 0), bevel=0.008), STONE)
    add(b, box((2.00, 0.20, 0.44), (1.0, 0.06, 0), bevel=0.014), STONE)
    for x in (0.35, 0.70, 1.0, 1.30, 1.65):
        add(b, box((0.016, 0.20, 0.445), (x, 0.06, 0), bevel=0.002), DARK)
    for x in (0.20, 0.55, 0.90, 1.10, 1.45, 1.80):
        add(b, box((0.26, 0.10, 0.014), (x, 0.10, 0.224), bevel=0.003), STONE)
    add(b, box((2.04, 0.05, 0.50), (1.0, 0.26, 0), bevel=0.008), STONE)
    add(b, box((2.00, 0.035, 0.07), (1.0, 0.225, -0.235), bevel=0.004), DARK)
    b.add_collision_box((2.0, 0.31, 0.50), (1.0, 0.155, 0))
    b.finalize(pivot="segment_start", import_note=(
        "LOD 6/14 m. Collision: 1 box 2.0x0.31x0.50 (centre x=1.0,y=0.155) at segment start x=0..2. Materials: stone_sandstone_carved (岸石/压顶/錾面), "
        "floor_granite_dark (石缝/临水压边). 项目 authored 简化件：2 m 池岸石段（5 石缝+6 錾面）；无榫卯/转角石，建议后续委托。"))


def build_bridge_railing():
    b = AssetBuilder("bridge_railing_stone_01", "chinese", generator=__file__)
    add(b, box((2.00, 0.12, 0.24), (1.0, 0.02, 0), bevel=0.012), STONE)
    for px in (0.12, 1.88):
        add(b, box((0.18, 1.00, 0.26), (px, 0, 0), bevel=0.012), STONE)
        add(b, box((0.22, 0.06, 0.30), (px, 1.00, 0), bevel=0.008), STONE)
        add(b, box((0.10, 0.05, 0.30), (px, 1.06, 0), bevel=0.004), STONE)
    add(b, box((1.56, 0.62, 0.10), (1.0, 0.28, 0), bevel=0.010), STONE)
    for x in (0.62, 1.00, 1.38):
        for zf in (0.062, -0.062):
            add(b, cylinder(0.11, 0.022, (0, 0, 0), segments=14).rotated((90, 0, 0), (0, 0, 0), (x, 0.60, zf)), STONE)
    add(b, box((1.96, 0.012, 0.21), (1.0, 0.88, 0), bevel=0.002), DARK)
    add(b, box((2.00, 0.10, 0.20), (1.0, 0.89, 0), bevel=0.010), STONE)
    add(b, box((2.04, 0.04, 0.24), (1.0, 0.99, 0), bevel=0.006), STONE)
    b.add_collision_box((2.0, 1.03, 0.26), (1.0, 0.515, 0))
    b.finalize(pivot="segment_start", import_note=(
        "LOD 6/14 m. Collision: 1 box 2.0x1.03x0.26 (centre x=1.0,y=0.515) at segment start x=0..2. Materials: stone_sandstone_carved (地栿/望柱/栏板/扶手), "
        "floor_granite_dark (压线). 项目 authored 简化件：2 m 石桥栏板段（双望柱+栏板+圆形浮雕）；无卷云纹/榫头，建议后续委托。"))


def main():
    build_column_base()
    build_dougong()
    build_moon_gate()
    build_lattice()
    build_pool_edge()
    build_bridge_railing()
    print("[gate9] chinese assets: 6")


if __name__ == "__main__":
    main()