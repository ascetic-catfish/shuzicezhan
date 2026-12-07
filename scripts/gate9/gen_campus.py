"""Gate 9 · 校园文化馆专用资产族（2 件：礼堂座椅/低模树）。

Run: .venv\\Scripts\\python.exe scripts/gate9\\gen_campus.py
"""

from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from assetlib import (  # noqa: E402
    MATERIAL_SET_IDS,
    SPECIAL_MATERIAL_IDS,
    AssetBuilder,
    box,
    cylinder,
    lathe,
    tube_between,
)

ALLOWED = set(MATERIAL_SET_IDS) | set(SPECIAL_MATERIAL_IDS)
RED = "fabric_velvet_red"
IRON = "metal_cast_iron"
BRASS = "metal_brass_brushed"
OAK = "wood_oak_plank"
BARK = "wood_walnut_veneer"
LEAF = "special_foliage_green"


def add(builder, mesh, material):
    if material not in ALLOWED:
        raise SystemExit(f"{builder.asset_id}: bad material {material}")
    return builder.add(mesh, material)


def ellipsoid(radius, half_height, segments=8):
    prof = [
        (0.0, -half_height),
        (radius * 0.45, -half_height * 0.82),
        (radius * 0.80, -half_height * 0.42),
        (radius, -half_height * 0.08),
        (radius, half_height * 0.08),
        (radius * 0.80, half_height * 0.42),
        (radius * 0.45, half_height * 0.82),
        (0.0, half_height),
    ]
    return lathe(prof, segments=segments)


def build_auditorium_seat():
    b = AssetBuilder("auditorium_seat_01", "campus", generator=__file__)
    add(b, box((0.42, 0.035, 0.40), (0, 0, 0), bevel=0.006), IRON)
    add(b, box((0.13, 0.30, 0.16), (0, 0.035, 0), bevel=0.004), IRON)
    add(b, box((0.20, 0.05, 0.22), (0, 0.335, 0), bevel=0.004), IRON)
    add(b, box((0.48, 0.04, 0.44), (0, 0.355, 0.02), bevel=0.008), IRON)
    add(b, box((0.50, 0.09, 0.46), (0, 0.38, 0.02), bevel=0.020).rotated((-4, 0, 0), (0, 0.38, 0.02)), RED)
    add(b, cylinder(0.045, 0.46, (0, 0, 0), segments=12).rotated((0, 0, 90), (0, 0, 0), (0.23, 0.425, 0.245)), RED)
    add(b, box((0.50, 0.62, 0.075), (0, 0.42, -0.205), bevel=0.015).rotated((-9, 0, 0), (0, 0.42, -0.205)), IRON)
    add(b, box((0.44, 0.50, 0.075), (0, 0.46, -0.155), bevel=0.020).rotated((-9, 0, 0), (0, 0.46, -0.155)), RED)
    add(b, box((0.42, 0.14, 0.06), (0, 0.985, -0.125), bevel=0.015).rotated((-9, 0, 0), (0, 0.985, -0.125)), RED)
    for sx in (-1, 1):
        add(b, box((0.06, 0.05, 0.44), (sx * 0.245, 0.605, 0.02), bevel=0.006), OAK)
        add(b, box((0.05, 0.16, 0.05), (sx * 0.245, 0.445, -0.02), bevel=0.004), IRON)
        add(b, box((0.035, 0.03, 0.06), (sx * 0.245, 0.64, 0.20), bevel=0.003), BRASS)
    add(b, box((0.012, 0.09, 0.12), (-0.262, 0.55, -0.06), bevel=0.002), BRASS)
    b.add_collision_box((0.50, 1.05, 0.52), (0, 0.525, -0.02))
    b.finalize(lod1_begin=8.0, lod2_begin=20.0, pivot="floor_center", import_note=(
        "LOD 8/20 m (repeated MultiMesh furniture). Collision: 1 box 0.50x1.05x0.52 (centre y=0.525, z=-0.02). Materials: fabric_velvet_red (座垫/靠背垫/头枕/前卷边), "
        "metal_cast_iron (底脚/支腿/靠背壳/扶手立柱), wood_oak_plank (扶手), metal_brass_brushed (扶手铜头/空白排号牌). "
        "项目 authored：礼堂座椅多部件（0.5 m 宽 seat），适合 MultiMesh 批处理；排号牌不写文字（避免伪文字）。"))


def build_tree():
    b = AssetBuilder("tree_lowpoly_01", "campus", generator=__file__)
    add(b, lathe([(0.20, 0.0), (0.17, 0.04), (0.14, 0.09), (0.115, 0.15)], segments=10), BARK)
    add(b, cylinder(0.115, 1.45, (0, 0.10, 0), segments=10, radius_top=0.048), BARK)
    for start, end in [
        ((0, 1.15, 0), (0.52, 1.86, 0.18)),
        ((0, 1.28, 0), (-0.48, 1.92, -0.12)),
        ((0, 1.05, 0), (0.10, 1.72, 0.52)),
        ((0, 1.33, 0), (-0.16, 1.98, -0.46)),
        ((0, 1.42, 0), (0.34, 2.10, -0.30)),
    ]:
        add(b, tube_between(start, end, 0.030, segments=8), BARK)
    for center, rad, hh in [
        ((0, 2.10, 0), 0.60, 0.48),
        ((0.44, 1.90, 0.16), 0.50, 0.42),
        ((-0.42, 1.94, -0.10), 0.48, 0.40),
        ((0.10, 2.12, -0.38), 0.42, 0.40),
        ((-0.18, 2.05, 0.34), 0.40, 0.36),
        ((0.02, 1.75, 0.46), 0.40, 0.32),
    ]:
        add(b, ellipsoid(rad, hh, segments=8).translated(center), LEAF)
    b.add_collision_box((0.28, 2.60, 0.28), (0, 1.30, 0))
    b.finalize(lod1_begin=10.0, lod2_begin=24.0, pivot="floor_center", import_note=(
        "LOD 10/24 m. Collision: 1 box 0.28x2.60x0.28 around trunk (canopy non-collidable, consistent with current tree pits). Materials: wood_walnut_veneer (根盘/主干/5 枝干), "
        "fabric_wool_herringbone (6 叶团占位：26 套材质库无植被集，建议后续补 foliage 材质或运行时绿色 tint). "
        "项目 authored：低模树（高约 2.58 m，6 叶团+5 枝干，无叶卡）；近景需后续细化。"))


def main():
    build_auditorium_seat()
    build_tree()
    print("[gate9] campus assets: 2")


if __name__ == "__main__":
    main()