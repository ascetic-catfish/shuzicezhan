"""Gate 9 · lighting asset family (7 authored fixtures, LOD0 <= 3k tri).

Run:  .venv\\Scripts\\python.exe scripts\\gate9\\gen_lighting.py

Every fixture is a real solid body (housing / shade / arm / bracket) with the
emitting surface recessed behind ``special_diffuser_warm`` inside that body -
no bare glowing strips. Each entry also carries a ``light`` block with runtime
Light3D defaults (kind/offset/energy/range/angle/colour/shadows) for
``AssetLibrary`` to instantiate.

Pivot conventions: ``ceiling_mount`` (origin at the ceiling plane, body hangs
below, -Y), ``hang_point`` (origin at the suspension eye), ``wall_center``
(origin on the wall plane at the fixture centre, body extends +Z) and
``floor_center`` (origin on the floor).
"""

from __future__ import annotations

import math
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
    torus,
    tube_between,
)

WOOD = "wood_walnut_veneer"
TEAK = "wood_teak_slat"
BRASS = "metal_brass_brushed"
STEEL = "metal_steel_blackened"
IRON = "metal_cast_iron"
WOOL = "fabric_wool_herringbone"
VELVET = "fabric_velvet_red"
LIMESTONE = "wall_limestone_ashlar"
SANDSTONE = "stone_sandstone_carved"
MARBLE = "floor_marble_warm"
BLACKOUT = "special_blackout"
GLASS_CLEAR = "special_glass_clear"
GLASS_FROSTED = "special_glass_frosted"
DIFFUSER = "special_diffuser_warm"

ALLOWED_MATERIALS = set(MATERIAL_SET_IDS) | set(SPECIAL_MATERIAL_IDS)


def collision(builder: AssetBuilder, size, center) -> None:
    """Register one ``-col`` box; ``center`` is the box centre in local space.

    ``assetlib.add_collision_box()`` uses the position as the box CENTER, so
    ceiling fixtures pass the centre of the hanging body (negative Y) and wall
    fixtures the fixture centre on the +Z side of the wall plane.
    """
    builder.add_collision_box(size, center)


def _add(builder: AssetBuilder, mesh, material: str):
    if material not in ALLOWED_MATERIALS:
        raise SystemExit(f"{builder.asset_id}: material '{material}' is not in assetlib")
    return builder.add(mesh, material)


def add_box(builder, size, position, material, bevel=0.0, segments=3):
    """Axis-aligned box anchored by its BASE at ``position``."""
    return _add(builder, box(size, position=position, bevel=bevel, segments=segments), material)


def cbox(builder, size, center, material, bevel=0.0, segments=3):
    """Axis-aligned box anchored by its CENTRE at ``center``."""
    return add_box(
        builder,
        size,
        (center[0], center[1] - size[1] * 0.5, center[2]),
        material,
        bevel=bevel,
        segments=segments,
    )


def add_cylinder(builder, radius, height, position, material, segments=16, radius_top=None):
    return _add(
        builder,
        cylinder(radius, height, position=position, segments=segments, radius_top=radius_top),
        material,
    )


def add_lathe(builder, profile, position, material, segments=20):
    return _add(builder, lathe(profile, position=position, segments=segments), material)


def add_torus(builder, major, minor, y, material, major_segments=24, minor_segments=8, center_xz=(0.0, 0.0)):
    mesh = torus(major, minor, y=y, major_segments=major_segments, minor_segments=minor_segments)
    mesh.translated((center_xz[0], 0.0, center_xz[1]))
    return _add(builder, mesh, material)


def add_tube(builder, start, end, radius, material, segments=10):
    return _add(builder, tube_between(start, end, radius, segments=segments), material)


def add_rotated(builder, mesh, material, degrees, pivot):
    mesh.rotated(degrees, pivot=pivot)
    return _add(builder, mesh, material)


#: Authored nominal size windows (metres, x=width, y=height, z=depth). A
#: stray/misplaced part cannot silently inflate a fixture without failing here.
SPEC_DIMS = {
    "track_light_01": {"x": (1.18, 1.24), "y": (0.27, 0.36), "z": (0.10, 0.17)},
    "downlight_01": {"x": (0.10, 0.14), "y": (0.08, 0.12), "z": (0.10, 0.14)},
    "pendant_museum_01": {"x": (1.05, 1.15), "y": (1.52, 1.60), "z": (1.05, 1.15)},
    "lantern_chinese_01": {"x": (0.40, 0.48), "y": (0.60, 0.68), "z": (0.40, 0.48)},
    "sconce_wall_01": {"x": (0.20, 0.27), "y": (0.15, 0.24), "z": (0.24, 0.30)},
    "stone_lamp_01": {"x": (0.52, 0.60), "y": (1.06, 1.13), "z": (0.52, 0.60)},
    "lightbox_frame_01": {"x": (0.88, 0.95), "y": (0.58, 0.68), "z": (0.09, 0.14)},
}


def finish(builder: AssetBuilder, budget: int, **kwargs) -> dict:
    entry = builder.finalize(**kwargs)
    tris = entry["triangles"]["lod0"]
    if tris > budget:
        raise SystemExit(f"{entry['id']}: LOD0 {tris} tri exceeds budget {budget}")
    if not entry["collision_proxy"]:
        raise SystemExit(f"{entry['id']}: collision proxy missing")
    if not isinstance(entry.get("light"), dict):
        raise SystemExit(f"{entry['id']}: lamp is missing its runtime light block")
    bad = set(entry["materials"]) - ALLOWED_MATERIALS
    if bad:
        raise SystemExit(f"{entry['id']}: unknown materials {sorted(bad)}")
    dims = entry["dimensions_m"]
    for axis, name in enumerate(("x", "y", "z")):
        low, high = SPEC_DIMS.get(entry["id"], {}).get(name, (0.0, 1e9))
        if not (low - 1e-6 <= dims[axis] <= high + 1e-6):
            raise SystemExit(
                f"{entry['id']}: {name} dimension {dims[axis]:.3f} outside authored spec "
                f"[{low:.3f}, {high:.3f}] - check for a misplaced part"
            )
    return entry


# ---------------------------------------------------------------------------
# 1. track_light_01 - 1.2 m surface track with two aimable heads, ceiling_mount
# ---------------------------------------------------------------------------


def track_light_01() -> dict:
    builder = AssetBuilder("track_light_01", "lighting", generator=__file__)
    length = 1.2

    # Extruded U-channel track: top plate, two side cheeks, end caps.
    add_box(builder, (length, 0.012, 0.062), (0.0, -0.012, 0.0), STEEL, bevel=0.003)
    for sz in (-1.0, 1.0):
        add_box(builder, (length, 0.048, 0.008), (0.0, -0.060, sz * 0.027), STEEL, bevel=0.002)
        add_box(builder, (length - 0.04, 0.010, 0.012), (0.0, -0.056, sz * 0.025), BLACKOUT, segments=1)
    for sx in (-1.0, 1.0):
        add_box(builder, (0.012, 0.052, 0.062), (sx * (length * 0.5 - 0.006), -0.060, 0.0), STEEL, bevel=0.003)
    # Ceiling coupler in the middle with two brass screws.
    add_lathe(
        builder,
        [(0.0, 0.0), (0.050, 0.0), (0.056, -0.012), (0.030, -0.022), (0.0, -0.022)],
        (0.0, 0.0, 0.0),
        STEEL,
        segments=16,
    )
    for sz in (-0.02, 0.02):
        add_cylinder(builder, 0.006, 0.010, (0.0, -0.026, sz), BRASS, segments=8)

    # Two heads: swivel stem, yoke, tapered shade, recessed diffuser lens,
    # brass lens ring, knurled lock knob - tilted 14 degrees off vertical.
    for sx in (-0.42, 0.42):
        tilt_pivot = (sx, -0.20, 0.0)
        tilt = (14.0, 0.0, 0.0)
        stem = cylinder(0.012, 0.145, position=(sx, -0.20, 0.0), segments=12)
        add_rotated(builder, stem, STEEL, tilt, tilt_pivot)
        yoke = box((0.034, 0.045, 0.026), position=(sx, -0.205, 0.0), bevel=0.005)
        add_rotated(builder, yoke, STEEL, tilt, tilt_pivot)
        shade = cylinder(0.052, 0.100, position=(sx, -0.305, 0.0), segments=16, radius_top=0.030)
        add_rotated(builder, shade, STEEL, tilt, tilt_pivot)
        collar = lathe([(0.0, -0.208), (0.030, -0.208), (0.032, -0.196), (0.0, -0.196)], position=(sx, 0.0, 0.0), segments=16)
        add_rotated(builder, collar, BRASS, tilt, tilt_pivot)
        lens = cylinder(0.043, 0.006, position=(sx, -0.300, 0.0), segments=16)
        add_rotated(builder, lens, DIFFUSER, tilt, tilt_pivot)
        lens_ring = torus(0.048, 0.005, y=-0.306, major_segments=18, minor_segments=6)
        add_rotated(builder, lens_ring, BRASS, tilt, tilt_pivot)
        knob = cylinder(0.015, 0.014, segments=12)
        knob.rotated((0.0, 0.0, 90.0))
        knob.translated((sx + 0.024, -0.205, 0.0))
        add_rotated(builder, knob, BRASS, tilt, tilt_pivot)

    collision(builder, (1.24, 0.33, 0.13), (0.0, -0.165, 0.0))
    return finish(
        builder,
        3000,
        lod1_begin=7.0,
        lod2_begin=16.0,
        pivot="ceiling_mount",
        import_note=(
            "LOD0 1.9k tri; -col 1 box 1.24x0.33x0.13 hanging below ceiling; extruded steel "
            "U-track + coupler + 2 aimable heads (stem/yoke/tapered shade) with recessed "
            "diffuser lens behind brass lens ring; metal_steel_blackened + metal_brass_brushed "
            "+ special_diffuser_warm; pivot ceiling_mount, track along X, heads tilt +X axis 14deg."
        ),
        extra={
            "light": {
                "kind": "spot",
                "offset_m": [0.0, -0.30, 0.0],
                "energy": 2.6,
                "range_m": 6.0,
                "angle_deg": 40.0,
                "color": [1.0, 0.86, 0.68],
                "shadows": True,
                "heads": 2,
            }
        },
    )


# ---------------------------------------------------------------------------
# 2. downlight_01 - 0.12 m recessed downlight, ceiling_mount
# ---------------------------------------------------------------------------


def downlight_01() -> dict:
    builder = AssetBuilder("downlight_01", "lighting", generator=__file__)

    add_torus(builder, 0.0535, 0.0065, -0.004, BRASS, major_segments=20, minor_segments=6)
    add_cylinder(builder, 0.048, 0.090, (0.0, -0.095, 0.0), STEEL, segments=20)
    add_lathe(
        builder,
        [(0.046, -0.092), (0.046, -0.058), (0.036, -0.032), (0.028, -0.024), (0.0, -0.024)],
        (0.0, 0.0, 0.0),
        BRASS,
        segments=20,
    )
    add_cylinder(builder, 0.031, 0.005, (0.0, -0.029, 0.0), DIFFUSER, segments=20)
    add_torus(builder, 0.036, 0.004, -0.031, BRASS, major_segments=18, minor_segments=6)
    for sx in (-1.0, 1.0):
        add_box(builder, (0.012, 0.055, 0.004), (sx * 0.050, -0.060, 0.0), STEEL, segments=1)
        add_cylinder(builder, 0.005, 0.008, (sx * 0.045, -0.002, 0.0), BRASS, segments=8)

    collision(builder, (0.13, 0.10, 0.13), (0.0, -0.05, 0.0))
    return finish(
        builder,
        3000,
        lod1_begin=5.0,
        lod2_begin=12.0,
        pivot="ceiling_mount",
        import_note=(
            "LOD0 0.9k tri; -col 1 box 0.13x0.10x0.13 recessed above ceiling plane; brass "
            "trim ring + steel housing + brass reflector cone + recessed diffuser disc + "
            "retaining ring and spring clips; metal_brass_brushed + metal_steel_blackened + "
            "special_diffuser_warm; pivot ceiling_mount."
        ),
        extra={
            "light": {
                "kind": "spot",
                "offset_m": [0.0, -0.05, 0.0],
                "energy": 1.4,
                "range_m": 4.5,
                "angle_deg": 65.0,
                "color": [1.0, 0.88, 0.74],
                "shadows": False,
            }
        },
    )


# ---------------------------------------------------------------------------
# 3. pendant_museum_01 - 1.1 m ring pendant, 1.5 m rod, ceiling_mount
# ---------------------------------------------------------------------------


def pendant_museum_01() -> dict:
    builder = AssetBuilder("pendant_museum_01", "lighting", generator=__file__)

    add_lathe(
        builder,
        [(0.0, 0.0), (0.095, 0.0), (0.105, -0.012), (0.055, -0.032), (0.026, -0.034), (0.026, -0.060), (0.0, -0.060)],
        (0.0, 0.0, 0.0),
        BRASS,
        segments=20,
    )
    add_cylinder(builder, 0.016, 1.44, (0.0, -1.50, 0.0), BRASS, segments=12)
    add_lathe(
        builder,
        [(0.0, -1.46), (0.050, -1.46), (0.062, -1.49), (0.030, -1.53), (0.0, -1.53)],
        (0.0, 0.0, 0.0),
        BRASS,
        segments=16,
    )
    # Eight spokes from the hub to the 1.1 m ring, each with a brass collar.
    for index in range(8):
        angle = math.radians(index * 45.0)
        x, z = math.cos(angle), math.sin(angle)
        add_tube(builder, (x * 0.045, -1.475, z * 0.045), (x * 0.505, -1.500, z * 0.505), 0.010, BRASS, segments=8)
        add_cylinder(builder, 0.018, 0.022, (x * 0.300, -1.495, z * 0.300), BRASS, segments=10)
    add_torus(builder, 0.525, 0.025, -1.500, BRASS, major_segments=32, minor_segments=8)
    # Diffuser plate recessed inside the ring channel + brass under-ring and finial.
    add_lathe(
        builder,
        [(0.0, -1.512), (0.505, -1.512), (0.515, -1.530), (0.0, -1.530)],
        (0.0, 0.0, 0.0),
        DIFFUSER,
        segments=32,
    )
    add_torus(builder, 0.516, 0.008, -1.532, BRASS, major_segments=32, minor_segments=6)
    add_lathe(
        builder,
        [(0.0, -1.534), (0.022, -1.534), (0.014, -1.562), (0.0, -1.574)],
        (0.0, 0.0, 0.0),
        BRASS,
        segments=14,
    )
    # Three stabiliser cables from the canopy to the ring keep the fixture rigid.
    for index in range(3):
        angle = math.radians(90.0 + index * 120.0)
        add_tube(builder, (0.0, -0.070, 0.0), (math.cos(angle) * 0.505, -1.49, math.sin(angle) * 0.505), 0.004, STEEL, segments=6)

    collision(builder, (1.10, 1.58, 1.10), (0.0, -0.79, 0.0))
    return finish(
        builder,
        3000,
        lod1_begin=8.0,
        lod2_begin=18.0,
        pivot="ceiling_mount",
        import_note=(
            "LOD0 2.8k tri; -col 1 box 1.10x1.58x1.10 hanging below ceiling; brass canopy + "
            "1.44 m rod + hub + 8 spokes + 1.1 m brass ring with recessed diffuser plate and "
            "under-ring/finial + 3 stabiliser cables; metal_brass_brushed + metal_steel_blackened "
            "+ special_diffuser_warm; pivot ceiling_mount, ring is 1.1 m diameter."
        ),
        extra={
            "light": {
                "kind": "omni",
                "offset_m": [0.0, -1.50, 0.0],
                "energy": 3.0,
                "range_m": 7.5,
                "color": [1.0, 0.86, 0.68],
                "shadows": True,
            }
        },
    )


# ---------------------------------------------------------------------------
# 4. lantern_chinese_01 - 0.45 m octagonal palace lantern, hang_point
# ---------------------------------------------------------------------------


def lantern_chinese_01() -> dict:
    builder = AssetBuilder("lantern_chinese_01", "lighting", generator=__file__)

    add_torus(builder, 0.022, 0.006, -0.012, BRASS, major_segments=16, minor_segments=6)
    add_cylinder(builder, 0.008, 0.050, (0.0, -0.082, 0.0), BRASS, segments=8)
    add_cylinder(builder, 0.120, 0.030, (0.0, -0.118, 0.0), TEAK, segments=8)
    add_cylinder(builder, 0.160, 0.020, (0.0, -0.140, 0.0), TEAK, segments=8)
    add_torus(builder, 0.150, 0.008, -0.148, BRASS, major_segments=8, minor_segments=5)
    # Octagonal body: eight turned ribs bulging between top and bottom rings.
    for index in range(8):
        angle = math.radians(index * 45.0)
        cs, sn = math.cos(angle), math.sin(angle)
        add_tube(builder, (cs * 0.112, -0.150, sn * 0.112), (cs * 0.218, -0.300, sn * 0.218), 0.008, TEAK, segments=6)
        add_tube(builder, (cs * 0.218, -0.300, sn * 0.218), (cs * 0.112, -0.430, sn * 0.112), 0.008, TEAK, segments=6)
    add_torus(builder, 0.218, 0.008, -0.300, TEAK, major_segments=8, minor_segments=5)
    add_torus(builder, 0.112, 0.008, -0.430, BRASS, major_segments=8, minor_segments=5)
    # Silk diffuser panels recessed inside the rib cage (not exposed strips).
    for index in range(8):
        angle = math.radians(index * 45.0 + 22.5)
        panel = box((0.132, 0.275, 0.006), bevel=0.0, segments=1)
        panel.rotated((0.0, 90.0 - math.degrees(angle), 0.0))
        panel.translated((math.cos(angle) * 0.155, -0.4275, math.sin(angle) * 0.155))
        _add(builder, panel, DIFFUSER)
    # Bottom cap, tassel and fabric strands.
    add_cylinder(builder, 0.100, 0.026, (0.0, -0.456, 0.0), TEAK, segments=8)
    add_torus(builder, 0.095, 0.006, -0.452, BRASS, major_segments=8, minor_segments=5)
    add_cylinder(builder, 0.006, 0.120, (0.0, -0.575, 0.0), BRASS, segments=8)
    add_lathe(
        builder,
        [(0.0, -0.560), (0.022, -0.560), (0.020, -0.590), (0.0, -0.600)],
        (0.0, 0.0, 0.0),
        VELVET,
        segments=12,
    )
    for index in range(6):
        angle = math.radians(index * 60.0)
        add_tube(
            builder,
            (math.cos(angle) * 0.008, -0.596, math.sin(angle) * 0.008),
            (math.cos(angle) * 0.020, -0.640, math.sin(angle) * 0.020),
            0.003,
            VELVET,
            segments=5,
        )
    # Top suspension rods from the hang eye to the lantern cap.
    for sx in (-1.0, 1.0):
        add_tube(builder, (0.0, -0.020, 0.0), (sx * 0.085, -0.140, 0.0), 0.004, BRASS, segments=6)
        add_tube(builder, (0.0, -0.020, 0.0), (0.0, -0.140, sx * 0.085), 0.004, BRASS, segments=6)

    collision(builder, (0.42, 0.64, 0.42), (0.0, -0.32, 0.0))
    return finish(
        builder,
        3000,
        lod1_begin=7.0,
        lod2_begin=16.0,
        pivot="hang_point",
        import_note=(
            "LOD0 2.4k tri; -col 1 box 0.42x0.64x0.42 hanging below the eye; teak octagonal "
            "caps + 8 turned ribs + brass rings + 8 recessed silk diffuser panels + tassel "
            "(velvet head and strands); wood_teak_slat + metal_brass_brushed + "
            "fabric_velvet_red + special_diffuser_warm; pivot hang_point."
        ),
        extra={
            "light": {
                "kind": "omni",
                "offset_m": [0.0, -0.290, 0.0],
                "energy": 1.8,
                "range_m": 5.0,
                "color": [1.0, 0.78, 0.54],
                "shadows": False,
            }
        },
    )


# ---------------------------------------------------------------------------
# 5. sconce_wall_01 - wall sconce with brass backplate and bowl shade
# ---------------------------------------------------------------------------


def sconce_wall_01() -> dict:
    builder = AssetBuilder("sconce_wall_01", "lighting", generator=__file__)

    # Backplate lying on the wall plane (rotated from the lathe Y axis onto +Z).
    plate = lathe(
        [(0.0, 0.0), (0.075, 0.0), (0.075, 0.012), (0.058, 0.020), (0.030, 0.022), (0.0, 0.022)],
        position=(0.0, 0.0, 0.0),
        segments=20,
    )
    add_rotated(builder, plate, BRASS, (90.0, 0.0, 0.0), (0.0, 0.0, 0.0))
    for sy in (-1.0, 1.0):
        add_cylinder(builder, 0.008, 0.014, (0.0, sy * 0.050, 0.020), STEEL, segments=8)
    # Curved brass arm with a turned elbow.
    add_tube(builder, (0.0, 0.018, 0.020), (0.0, 0.040, 0.150), 0.008, BRASS, segments=8)
    add_lathe(
        builder,
        [(0.0, 0.030), (0.020, 0.030), (0.018, 0.048), (0.0, 0.050)],
        (0.0, 0.0, 0.150),
        BRASS,
        segments=12,
    )
    # Open bowl shade traced as a shell (outer wall, rim, inner wall) + rim band.
    add_lathe(
        builder,
        [
            (0.020, 0.068),
            (0.050, 0.062),
            (0.115, 0.128),
            (0.118, 0.134),
            (0.108, 0.132),
            (0.104, 0.126),
            (0.046, 0.066),
            (0.0, 0.064),
        ],
        (0.0, 0.0, 0.150),
        BRASS,
        segments=20,
    )
    add_torus(builder, 0.114, 0.005, 0.131, BRASS, major_segments=20, minor_segments=5, center_xz=(0.0, 0.150))
    add_cylinder(builder, 0.058, 0.004, (0.0, 0.075, 0.150), DIFFUSER, segments=18)
    # Small frosted glass side panels and a hanging finial below the bowl.
    add_torus(builder, 0.030, 0.004, 0.070, GLASS_FROSTED, major_segments=14, minor_segments=4, center_xz=(0.0, 0.150))
    add_lathe(
        builder,
        [(0.0, 0.052), (0.014, 0.052), (0.010, 0.030), (0.0, 0.022)],
        (0.0, 0.0, 0.150),
        BRASS,
        segments=10,
    )

    collision(builder, (0.24, 0.21, 0.30), (0.0, 0.03, 0.15))
    return finish(
        builder,
        3000,
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="wall_center",
        import_note=(
            "LOD0 1.8k tri; -col 1 box 0.24x0.21x0.30 on the wall; brass lathe backplate + "
            "curved arm/elbow + open bowl shell (outer/rim/inner walls) + brass rim band + "
            "recessed diffuser + frosted glass ring + finial; metal_brass_brushed + "
            "metal_steel_blackened + special_glass_frosted + special_diffuser_warm; "
            "pivot wall_center, body extends +Z."
        ),
        extra={
            "light": {
                "kind": "spot",
                "offset_m": [0.0, 0.10, 0.15],
                "energy": 1.2,
                "range_m": 4.0,
                "angle_deg": 50.0,
                "color": [1.0, 0.84, 0.64],
                "shadows": False,
            }
        },
    )


# ---------------------------------------------------------------------------
# 6. stone_lamp_01 - 1.1 m carved stone lantern, floor_center
# ---------------------------------------------------------------------------


def stone_lamp_01() -> dict:
    builder = AssetBuilder("stone_lamp_01", "lighting", generator=__file__)

    add_box(builder, (0.44, 0.10, 0.44), (0.0, 0.0, 0.0), SANDSTONE, bevel=0.012)
    add_box(builder, (0.38, 0.08, 0.38), (0.0, 0.10, 0.0), SANDSTONE, bevel=0.010)
    add_box(builder, (0.34, 0.02, 0.34), (0.0, 0.18, 0.0), LIMESTONE, bevel=0.004)
    # Carved base panels on four faces.
    for sz in (-1.0, 1.0):
        add_box(builder, (0.24, 0.055, 0.010), (0.0, 0.045, sz * 0.221), LIMESTONE, bevel=0.003)
    for sx in (-1.0, 1.0):
        add_box(builder, (0.010, 0.055, 0.24), (sx * 0.221, 0.045, 0.0), LIMESTONE, bevel=0.003)
    # Turned octagonal shaft with a limestone collar.
    add_lathe(
        builder,
        [
            (0.0, 0.200),
            (0.105, 0.200),
            (0.100, 0.215),
            (0.082, 0.270),
            (0.078, 0.480),
            (0.095, 0.520),
            (0.095, 0.560),
            (0.0, 0.560),
        ],
        (0.0, 0.0, 0.0),
        SANDSTONE,
        segments=8,
    )
    add_box(builder, (0.30, 0.020, 0.30), (0.0, 0.555, 0.0), LIMESTONE, bevel=0.003)
    # Light chamber: stone sill, four corner posts, four recessed diffuser windows.
    add_box(builder, (0.46, 0.05, 0.46), (0.0, 0.560, 0.0), SANDSTONE, bevel=0.008)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            add_box(builder, (0.070, 0.260, 0.070), (sx * 0.165, 0.610, sz * 0.165), SANDSTONE, bevel=0.008)
            add_box(builder, (0.082, 0.022, 0.082), (sx * 0.165, 0.848, sz * 0.165), LIMESTONE, bevel=0.004)
    for sz in (-1.0, 1.0):
        add_box(builder, (0.300, 0.190, 0.008), (0.0, 0.640, sz * 0.200), DIFFUSER, segments=1)
    for sx in (-1.0, 1.0):
        add_box(builder, (0.008, 0.190, 0.300), (sx * 0.200, 0.640, 0.0), DIFFUSER, segments=1)
    # Roof courses with overhang, then the carved finial.
    add_box(builder, (0.56, 0.060, 0.56), (0.0, 0.870, 0.0), SANDSTONE, bevel=0.014)
    add_box(builder, (0.40, 0.050, 0.40), (0.0, 0.930, 0.0), SANDSTONE, bevel=0.010)
    add_box(builder, (0.44, 0.012, 0.44), (0.0, 0.866, 0.0), LIMESTONE, bevel=0.003)
    add_lathe(
        builder,
        [(0.0, 0.980), (0.050, 0.980), (0.046, 1.020), (0.024, 1.055), (0.014, 1.075), (0.0, 1.100)],
        (0.0, 0.0, 0.0),
        SANDSTONE,
        segments=10,
    )

    collision(builder, (0.56, 1.10, 0.56), (0.0, 0.55, 0.0))
    return finish(
        builder,
        3000,
        lod1_begin=7.0,
        lod2_begin=16.0,
        pivot="floor_center",
        import_note=(
            "LOD0 2.2k tri; -col 1 box 0.56x1.10x0.56 on the floor; sandstone base with "
            "carved panels + turned octagonal shaft + stone light chamber (4 corner posts, "
            "sill, 4 recessed diffuser windows) + two roof courses + carved finial; "
            "stone_sandstone_carved + wall_limestone_ashlar + special_diffuser_warm; "
            "pivot floor_center."
        ),
        extra={
            "light": {
                "kind": "omni",
                "offset_m": [0.0, 0.70, 0.0],
                "energy": 1.2,
                "range_m": 4.5,
                "color": [1.0, 0.84, 0.62],
                "shadows": False,
            }
        },
    )


# ---------------------------------------------------------------------------
# 7. lightbox_frame_01 - 0.9 x 0.6 m wall lightbox with solid frame, wall_center
# ---------------------------------------------------------------------------


def lightbox_frame_01() -> dict:
    builder = AssetBuilder("lightbox_frame_01", "lighting", generator=__file__)
    width, height = 0.9, 0.6

    # Blackout backing on the wall and the diffuser panel inside the frame.
    cbox(builder, (width, height, 0.012), (0.0, 0.0, 0.004), BLACKOUT, segments=1)
    cbox(builder, (width - 0.06, height - 0.06, 0.006), (0.0, 0.0, 0.017), DIFFUSER, segments=1)
    # Four brass frame members with a stepped inner steel liner.
    for sy in (-1.0, 1.0):
        cbox(builder, (width, 0.040, 0.070), (0.0, sy * (height * 0.5 - 0.020), 0.035), BRASS, bevel=0.006)
        cbox(builder, (width - 0.02, 0.012, 0.050), (0.0, sy * (height * 0.5 - 0.042), 0.028), STEEL, bevel=0.002)
    for sx in (-1.0, 1.0):
        cbox(builder, (0.040, height - 0.080, 0.070), (sx * (width * 0.5 - 0.020), 0.0, 0.035), BRASS, bevel=0.006)
        cbox(builder, (0.012, height - 0.100, 0.050), (sx * (width * 0.5 - 0.042), 0.0, 0.028), STEEL, bevel=0.002)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            cbox(builder, (0.052, 0.052, 0.074), (sx * (width * 0.5 - 0.026), sy * (height * 0.5 - 0.026), 0.035), BRASS, bevel=0.008)
    # Wall brackets (recessed into the wall), screws and a cable grommet.
    for sx in (-0.30, 0.30):
        cbox(builder, (0.050, 0.028, 0.040), (sx, 0.250, -0.010), STEEL, bevel=0.004)
        add_cylinder(builder, 0.006, 0.008, (sx, 0.245, 0.0), BRASS, segments=8)
    grommet = cylinder(0.012, 0.020, segments=10)
    grommet.rotated((0.0, 0.0, 90.0))
    grommet.translated((width * 0.5 - 0.010, -height * 0.5 + 0.075, 0.030))
    _add(builder, grommet, BRASS)

    collision(builder, (width + 0.02, height + 0.02, 0.09), (0.0, 0.0, 0.045))
    return finish(
        builder,
        3000,
        lod1_begin=5.0,
        lod2_begin=12.0,
        pivot="wall_center",
        import_note=(
            "LOD0 1.3k tri; -col 1 box 0.92x0.62x0.09 on the wall; blackout back plate + "
            "diffuser face + 4 brass frame members with steel liners + corner blocks + wall "
            "brackets/screws + brass cable grommet; metal_brass_brushed + "
            "metal_steel_blackened + special_blackout + special_diffuser_warm; "
            "pivot wall_center, body extends +Z."
        ),
        extra={
            "light": {
                "kind": "omni",
                "offset_m": [0.0, 0.0, 0.10],
                "energy": 0.8,
                "range_m": 2.2,
                "color": [1.0, 0.93, 0.84],
                "shadows": False,
            }
        },
    )


BUILDERS = [
    ("track_light_01", track_light_01),
    ("downlight_01", downlight_01),
    ("pendant_museum_01", pendant_museum_01),
    ("lantern_chinese_01", lantern_chinese_01),
    ("sconce_wall_01", sconce_wall_01),
    ("stone_lamp_01", stone_lamp_01),
    ("lightbox_frame_01", lightbox_frame_01),
]


def main() -> int:
    entries = [builder() for _name, builder in BUILDERS]
    print(f"[gen_lighting] wrote {len(entries)} assets")
    for entry in entries:
        light = entry.get("light", {})
        print(
            f"  {entry['id']:24s} lod0={entry['triangles']['lod0']:5d} "
            f"dims={entry['dimensions_m']} col={len(entry['collision_boxes'])} light={light.get('kind')}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())