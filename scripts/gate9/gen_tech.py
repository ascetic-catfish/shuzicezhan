"""Gate 9 · 科技沉浸馆专用资产族（3 件：环幕面板/媒体面板/环形灯）。

Run: .venv\\Scripts\\python.exe scripts/gate9/gen_tech.py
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
    torus,
    tube_between,
)

ALLOWED = set(MATERIAL_SET_IDS) | set(SPECIAL_MATERIAL_IDS)
STEEL = "metal_steel_blackened"
IRON = "metal_cast_iron"
BRASS = "metal_brass_brushed"
SCREEN = "special_screen_lit"
DIFF = "special_diffuser_warm"
RING = "special_ring_glow"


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


def curved_band(radius, half_angle_deg, height, thickness, segments=10):
    r0, r1 = radius, radius + thickness
    half = math.radians(half_angle_deg)
    c = r0 * math.cos(half)

    def p(r, a, y):
        return np.array([r * math.sin(a), y, -c + r * math.cos(a)])

    y0, y1 = -height * 0.5, height * 0.5
    vs, fs = [], []
    for i in range(segments):
        a0 = -half + 2 * half * i / segments
        a1 = -half + 2 * half * (i + 1) / segments
        _quad(vs, fs, [p(r0, a0, y1), p(r1, a0, y1), p(r1, a1, y1), p(r0, a1, y1)], (0, 1, 0))
        _quad(vs, fs, [p(r0, a0, y0), p(r0, a1, y0), p(r1, a1, y0), p(r1, a0, y0)], (0, -1, 0))
        am = (a0 + a1) * 0.5
        rad = np.array([math.sin(am), 0, math.cos(am)])
        _quad(vs, fs, [p(r1, a0, y0), p(r1, a1, y0), p(r1, a1, y1), p(r1, a0, y1)], rad)
        _quad(vs, fs, [p(r0, a0, y0), p(r0, a0, y1), p(r0, a1, y1), p(r0, a1, y0)], -rad)
    for a, sgn in ((-half, -1.0), (half, 1.0)):
        tan = np.array([math.cos(a), 0, -math.sin(a)]) * sgn
        _quad(vs, fs, [p(r0, a, y0), p(r0, a, y1), p(r1, a, y1), p(r1, a, y0)], tan)
    mesh = Mesh(np.array(vs), np.array(fs))
    fix_orientation(mesh)
    return mesh


def curved_strip(radius, half_angle_deg, y0, y1, segments=10):
    half = math.radians(half_angle_deg)
    c = radius * math.cos(half)
    vs, fs = [], []
    for i in range(segments):
        a0 = -half + 2 * half * i / segments
        a1 = -half + 2 * half * (i + 1) / segments
        p0 = np.array([radius * math.sin(a0), y0, -c + radius * math.cos(a0)])
        p1 = np.array([radius * math.sin(a1), y0, -c + radius * math.cos(a1)])
        p2 = np.array([radius * math.sin(a1), y1, -c + radius * math.cos(a1)])
        p3 = np.array([radius * math.sin(a0), y1, -c + radius * math.cos(a0)])
        am = (a0 + a1) * 0.5
        _quad(vs, fs, [p0, p1, p2, p3], (-math.sin(am), 0, -math.cos(am)))
    return Mesh(np.array(vs), np.array(fs))


def build_screen_ring_panel():
    b = AssetBuilder("screen_ring_panel_01", "tech", generator=__file__)
    R, HALF = 2.63, 20.0
    add(b, curved_band(R, HALF, 1.10, 0.08, segments=10), STEEL)
    for y0, y1 in ((0.55, 0.62), (-0.62, -0.55)):
        band = curved_band(R - 0.02, HALF + 0.8, y1 - y0, 0.12, segments=10)
        add(b, band.translated((0, (y0 + y1) * 0.5, 0)), STEEL)
    add(b, curved_strip(R - 0.004, HALF - 1.2, -0.49, 0.49, segments=10), SCREEN)
    c = R * math.cos(math.radians(HALF))
    for adeg in (-13.0, 0.0, 13.0):
        a = math.radians(adeg)
        rail = box((0.026, 1.06, 0.026), (0, -0.53, 0), bevel=0.004)
        add(b, rail.rotated((0, -adeg, 0), (0, 0, 0), (R * math.sin(a), 0.0, -c + R * math.cos(a))), STEEL)
    for sx in (-1, 1):
        ang = sx * (HALF - 0.6)
        a = math.radians(ang)
        post = box((0.05, 1.16, 0.16), (0, -0.58, 0), bevel=0.006)
        add(b, post.rotated((0, -ang, 0), (0, 0, 0), (R * math.sin(a), 0.0, -c + R * math.cos(a))), STEEL)
    for x in (-0.55, 0.0, 0.55):
        add(b, cylinder(0.018, 0.02, (x, 0.60, 0.08), segments=8), BRASS)
    b.add_collision_box((1.86, 1.24, 0.32), (0, 0.0, 0.10))
    b.finalize(pivot="panel_center", import_note=(
        "LOD 6/14 m. Collision: 1 box 1.86x1.24x0.32 (chord approximation, panel_center). Materials: metal_steel_blackened (弧壳/上下框/3 竖框/2 端柱), "
        "special_blackout (凹面屏幕面), metal_brass_brushed (铜钉). 项目 authored：真弧 mesh（弦长 1.80 m / 曲率半径 2.63 m）；屏幕面不烘焙内容，由运行时材质/纹理接管。"))


def build_media_panel():
    b = AssetBuilder("media_panel_01", "tech", generator=__file__)
    add(b, box((1.20, 0.82, 0.07), (0, 0, -0.035), bevel=0.008), IRON)
    for y in (0.38, -0.38):
        add(b, box((1.20, 0.06, 0.09), (0, y, 0.02), bevel=0.006), STEEL)
    for x in (-0.57, 0.57):
        add(b, box((0.06, 0.70, 0.09), (x, 0, 0.02), bevel=0.006), STEEL)
    add(b, box((1.06, 0.66, 0.014), (0, 0, 0.050)), SCREEN)
    add(b, box((1.14, 0.74, 0.008), (0, 0, 0.043)), STEEL)
    for sx in (-1, 1):
        add(b, tube_between((sx * 0.16, 0.41, 0.0), (sx * 0.18, 0.95, -0.02), 0.018, segments=8), STEEL)
        add(b, tube_between((sx * 0.18, 0.95, -0.02), (0.0, 0.95, -0.02), 0.014, segments=8), STEEL)
    add(b, box((0.55, 0.03, 0.18), (0, 0.965, -0.02), bevel=0.005), STEEL)
    for sx in (-1, 1):
        for sy in (-1, 1):
            add(b, cylinder(0.014, 0.012, (sx * 0.53, sy * 0.35, 0.058), segments=8), BRASS)
    b.add_collision_box((1.20, 0.82, 0.14), (0, 0.0, 0.02))
    b.finalize(pivot="panel_center", import_note=(
        "LOD 6/14 m. Collision: 1 box 1.20x0.82x0.14 at panel (bracket is visual only). Materials: metal_cast_iron (背板), metal_steel_blackened (边框/吊杆/连接板/压边), "
        "special_blackout (屏幕面), metal_brass_brushed (铜钉). 项目 authored：媒体面板（1.2x0.8 屏 + 双吊杆 + 吊顶连接板）。"))


def build_ring_light():
    b = AssetBuilder("ring_light_01", "tech", generator=__file__)
    add(b, cylinder(0.18, 0.04, (0, -0.04, 0), segments=20), STEEL)
    for sx, sz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        add(b, tube_between((0, -0.02, 0), (sx * 0.66, -0.74, sz * 0.66), 0.012, segments=8), STEEL)
    add(b, cylinder(0.09, 0.12, (0, -0.40, 0), segments=14), STEEL)
    add(b, torus(1.00, 0.055, -0.74, major_segments=28, minor_segments=8), STEEL)
    add(b, torus(1.00, 0.028, -0.775, major_segments=28, minor_segments=6), RING)
    add(b, torus(0.93, 0.020, -0.74, major_segments=28, minor_segments=6), STEEL)
    for ang in (30, 150, 270):
        a = math.radians(ang)
        add(
            b,
            tube_between(
                (0.10 * math.cos(a), -0.46, 0.10 * math.sin(a)),
                (0.98 * math.cos(a), -0.72, 0.98 * math.sin(a)),
                0.014,
                segments=8,
            ),
            STEEL,
        )
    b.add_collision_box((0.40, 0.10, 0.40), (0, -0.02, 0))
    b.finalize(
        pivot="hang_point",
        extra={"light": {"kind": "omni", "offset_m": [0, -0.1, 0], "energy": 1.8, "range_m": 6.5, "color": [1.0, 0.86, 0.66]}},
        import_note=(
            "LOD 6/14 m. Collision: 1 box 0.40x0.10x0.40 at canopy (ceiling lamp; ring non-walkable). Materials: metal_steel_blackened (吊顶盘/吊索/灯体/接线盒/辐条), "
            "special_diffuser_warm (扩散罩). 项目 authored：环形吊灯（直径 2.0 m，4 吊索+中心接线盒）；extra.light = omni offset [0,-0.1,0] energy 1.8 range 6.5 warm。"
        ),
    )


def main():
    build_screen_ring_panel()
    build_media_panel()
    build_ring_light()
    print("[gate9] tech assets: 3")


if __name__ == "__main__":
    main()