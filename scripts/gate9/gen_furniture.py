"""Gate 9 · furniture asset family (8 authored props, LOD0 <= 4k tri).

Run:  .venv\\Scripts\\python.exe scripts\\gate9\\gen_furniture.py

Every asset is composed only from ``assetlib`` primitives, but no bare box is
shipped as final art: seats are slat/leather assemblies with piping, legs are
turned with ``lathe``, frames get brass reveals, feet/hardware are modelled.
``AssetBuilder.finalize()`` writes LOD0/1/2 + a ``-col`` collision proxy and
upserts this family's entries into the shared assets manifest.

Pivot convention: ``floor_center`` (asset idles on y=0, origin under its
footprint centre, front facing +Z where asymmetric).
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
    torus,
    tube_between,
)

# --- material vocabulary (only ids declared by assetlib) --------------------
WOOD = "wood_walnut_veneer"
OAK = "wood_oak_plank"
TEAK = "wood_teak_slat"
BRASS = "metal_brass_brushed"
STEEL = "metal_steel_blackened"
IRON = "metal_cast_iron"
LEATHER = "fabric_leather_brown"
WOOL = "fabric_wool_herringbone"
LIMESTONE = "wall_limestone_ashlar"
SANDSTONE = "stone_sandstone_carved"
MARBLE = "floor_marble_warm"
BLACKOUT = "special_blackout"

ALLOWED_MATERIALS = set(MATERIAL_SET_IDS) | set(SPECIAL_MATERIAL_IDS)

# --- small composition helpers ---------------------------------------------


def collision(builder: AssetBuilder, size, center) -> None:
    """Register one ``-col`` box; ``center`` is the box centre in local space.

    ``assetlib.add_collision_box()`` uses the position as the box CENTER, so
    floor furniture passes y = height / 2 (landed on the floor) and the proxy
    stays axis-aligned to the footprint.
    """
    builder.add_collision_box(size, center)


def _add(builder: AssetBuilder, mesh, material: str):
    if material not in ALLOWED_MATERIALS:
        raise SystemExit(f"{builder.asset_id}: material '{material}' is not in assetlib")
    return builder.add(mesh, material)


def add_box(builder, size, position, material, bevel=0.0, segments=3):
    return _add(builder, box(size, position=position, bevel=bevel, segments=segments), material)


def add_cylinder(builder, radius, height, position, material, segments=16, radius_top=None):
    return _add(
        builder,
        cylinder(radius, height, position=position, segments=segments, radius_top=radius_top),
        material,
    )


def add_lathe(builder, profile, position, material, segments=20):
    return _add(builder, lathe(profile, position=position, segments=segments), material)


def add_torus(builder, major, minor, y, material, major_segments=24, minor_segments=10, center_xz=(0.0, 0.0)):
    mesh = torus(major, minor, y=y, major_segments=major_segments, minor_segments=minor_segments)
    mesh.translated((center_xz[0], 0.0, center_xz[1]))
    return _add(builder, mesh, material)


def add_tube(builder, start, end, radius, material, segments=10):
    return _add(builder, tube_between(start, end, radius, segments=segments), material)


def piping_rect(builder, half_w, half_z, y, radius, material, center=(0.0, 0.0)) -> None:
    """Soft upholstery piping around a rectangular cushion."""

    def point(dx, dz):
        return (center[0] + dx, y, center[1] + dz)

    corners = [
        point(-half_w, -half_z),
        point(half_w, -half_z),
        point(half_w, half_z),
        point(-half_w, half_z),
        point(-half_w, -half_z),
    ]
    for start, end in zip(corners, corners[1:]):
        add_tube(builder, start, end, radius, material, segments=6)


def turned_leg(builder, position, height, radius, material, segments=12):
    """Lathe-turned leg with collar, swell and taper - no straight box legs."""
    profile = [
        (radius * 0.92, 0.0),
        (radius * 1.06, height * 0.045),
        (radius * 0.80, height * 0.13),
        (radius * 0.70, height * 0.32),
        (radius * 0.88, height * 0.50),
        (radius * 0.74, height * 0.70),
        (radius * 0.96, height * 0.88),
        (radius * 0.96, height),
    ]
    return add_lathe(builder, profile, position, material, segments=segments)


#: Authored nominal size windows (metres, x=length, y=height, z=depth). A
#: stray/misplaced part cannot silently inflate an asset without failing here.
SPEC_DIMS = {
    "bench_walnut_01": {"x": (1.78, 1.84), "y": (0.44, 0.50), "z": (0.50, 0.60)},
    "bench_steel_wood_01": {"x": (1.58, 1.64), "y": (0.44, 0.50), "z": (0.46, 0.54)},
    "bench_leather_01": {"x": (1.58, 1.64), "y": (0.45, 0.52), "z": (0.53, 0.60)},
    "table_reading_01": {"x": (1.18, 1.24), "y": (0.74, 0.78), "z": (0.68, 0.74)},
    "stool_round_01": {"x": (0.34, 0.40), "y": (0.44, 0.48), "z": (0.34, 0.42)},
    "planter_stone_01": {"x": (0.78, 0.84), "y": (0.50, 0.58), "z": (0.78, 0.84)},
    "planter_steel_01": {"x": (0.87, 0.93), "y": (0.56, 0.62), "z": (0.87, 0.93)},
    "reception_desk_01": {"x": (2.38, 2.48), "y": (1.01, 1.09), "z": (0.72, 0.80)},
}


def finish(builder: AssetBuilder, budget: int, **kwargs) -> dict:
    entry = builder.finalize(**kwargs)
    tris = entry["triangles"]["lod0"]
    if tris > budget:
        raise SystemExit(f"{entry['id']}: LOD0 {tris} tri exceeds budget {budget}")
    if not entry["collision_proxy"]:
        raise SystemExit(f"{entry['id']}: collision proxy missing")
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
# 1. bench_walnut_01 - 1.8 m solid walnut museum bench, floor_center
# ---------------------------------------------------------------------------


def bench_walnut_01() -> dict:
    builder = AssetBuilder("bench_walnut_01", "furniture", generator=__file__)
    length, depth = 1.8, 0.55

    # Three rule-jointed seat slats with a soft edge; a slight stagger keeps the
    # grain reading as separate boards instead of one slab.
    slat_depth = 0.163
    for index, z in enumerate((-0.185, 0.0, 0.185)):
        add_box(builder, (length, 0.042, slat_depth), (0.0, 0.418, z), WOOD, bevel=0.012)
    # Apron, brass reveal under the seat and a shadow-gap batten.
    add_box(builder, (length - 0.14, 0.10, depth - 0.12), (0.0, 0.30, 0.0), WOOD, bevel=0.008)
    add_box(builder, (length - 0.14, 0.012, depth - 0.115), (0.0, 0.406, 0.0), BRASS, bevel=0.004)
    add_box(builder, (length - 0.24, 0.03, depth - 0.20), (0.0, 0.375, 0.0), BLACKOUT, segments=1)
    # Stretchers: walnut rails plus a slender brass tie rod.
    for z in (-0.21, 0.21):
        add_box(builder, (length - 0.34, 0.055, 0.055), (0.0, 0.12, z), WOOD, bevel=0.006)
        add_tube(builder, (-0.66, 0.155, z), (0.66, 0.155, z), 0.007, BRASS, segments=8)
    # Turned legs with brass foot ferrules and corner blocks.
    for sx in (-0.76, 0.76):
        for sz in (-0.2, 0.2):
            add_cylinder(builder, 0.05, 0.035, (sx, 0.0, sz), BRASS, segments=14)
            turned_leg(builder, (sx, 0.03, sz), 0.27, 0.045, WOOD)
            add_box(builder, (0.10, 0.05, 0.10), (sx, 0.30, sz), WOOD, bevel=0.005)
    # Brass corner bolts on the apron.
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            bolt = cylinder(0.012, 0.022, segments=10)
            bolt.rotated((0.0, 0.0, 90.0))
            bolt.translated((sx * 0.755, 0.35, sz * 0.185))
            _add(builder, bolt, BRASS)

    collision(builder, (1.84, 0.50, 0.60), (0.0, 0.25, 0.0))
    return finish(
        builder,
        4000,
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.5k tri / LOD1 35% / LOD2 10%; -col 1 box 1.84x0.50x0.60 on floor; "
            "3 walnut slats + apron + brass reveal + turned legs/ferrules + brass bolts; "
            "wood_walnut_veneer + metal_brass_brushed; pivot floor_center, long axis X."
        ),
    )


# ---------------------------------------------------------------------------
# 2. bench_steel_wood_01 - 1.6 m blackened steel frame + oak slat bench
# ---------------------------------------------------------------------------


def bench_steel_wood_01() -> dict:
    builder = AssetBuilder("bench_steel_wood_01", "furniture", generator=__file__)
    length, depth, seat_y = 1.6, 0.50, 0.36

    # Four oak slats, edge-bevelled, resting on two steel bearers.
    slat_depth = 0.105
    for index, z in enumerate((-0.1845, -0.0615, 0.0615, 0.1845)):
        add_box(builder, (length, 0.040, slat_depth), (0.0, seat_y, z), OAK, bevel=0.009)
    for z in (-0.123, 0.123):
        add_box(builder, (length - 0.10, 0.025, 0.022), (0.0, seat_y - 0.025, z), STEEL, bevel=0.003)
    # Two fabricated steel side frames: legs, top rail, bottom tie and gussets.
    for sx in (-0.72, 0.72):
        for sz in (-0.2, 0.2):
            add_box(builder, (0.045, 0.40, 0.045), (sx, 0.0, sz), STEEL, bevel=0.006)
            add_cylinder(builder, 0.026, 0.008, (sx, 0.0, sz), BLACKOUT, segments=12)
        add_box(builder, (0.045, 0.05, 0.46), (sx, 0.405, 0.0), STEEL, bevel=0.005)
        add_box(builder, (0.042, 0.04, 0.38), (sx, 0.14, 0.0), STEEL, bevel=0.004)
        for y, z in ((0.385, 0.0), (0.16, 0.2), (0.16, -0.2)):
            gusset = box((0.04, 0.075, 0.075), bevel=0.004)
            gusset.rotated((45.0, 0.0, 0.0))
            gusset.translated((sx, y, z))
            _add(builder, gusset, STEEL)
    # Longitudinal steel braces under the slats.
    for z in (-0.2, 0.2):
        add_tube(builder, (-0.72, 0.15, z), (0.72, 0.15, z), 0.013, STEEL, segments=8)
    # Brass cap plates on the end rails and rivet heads on the side frames.
    for sx in (-0.7425, 0.7425):
        add_box(builder, (0.012, 0.056, 0.47), (sx, 0.405, 0.0), BRASS, bevel=0.003)
    for sx in (-0.72, 0.72):
        for z in (-0.2, 0.2):
            rivet = cylinder(0.010, 0.014, segments=8)
            rivet.rotated((0.0, 0.0, 90.0))
            rivet.translated((sx + (0.025 if sx > 0 else -0.025), 0.325, z))
            _add(builder, rivet, BRASS)

    collision(builder, (1.62, 0.47, 0.54), (0.0, 0.235, 0.0))
    return finish(
        builder,
        4000,
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.4k tri; -col 1 box 1.62x0.47x0.54 on floor; 4 oak slats + blackened "
            "steel side frames/gussets/braces + brass cap plates and rivets; "
            "wood_oak_plank + metal_steel_blackened + metal_brass_brushed; pivot floor_center."
        ),
    )


# ---------------------------------------------------------------------------
# 3. bench_leather_01 - 1.6 m leather cushion bench with brass legs
# ---------------------------------------------------------------------------


def bench_leather_01() -> dict:
    builder = AssetBuilder("bench_leather_01", "furniture", generator=__file__)
    length, depth = 1.6, 0.55

    # Walnut seat frame, brass reveal, then a domed leather cushion with piping
    # and four tuft buttons.
    add_box(builder, (length - 0.08, 0.09, depth - 0.06), (0.0, 0.245, 0.0), WOOD, bevel=0.008)
    add_box(builder, (length - 0.10, 0.012, depth - 0.05), (0.0, 0.335, 0.0), BRASS, bevel=0.003)
    add_box(builder, (length, 0.085, depth), (0.0, 0.347, 0.0), LEATHER, bevel=0.030)
    add_box(builder, (length - 0.12, 0.035, depth - 0.10), (0.0, 0.428, 0.0), LEATHER, bevel=0.016)
    piping_rect(builder, length * 0.5 - 0.02, depth * 0.5 - 0.005, 0.355, 0.009, LEATHER)
    for x in (-0.52, -0.17, 0.17, 0.52):
        add_lathe(
            builder,
            [(0.0, 0.463), (0.016, 0.463), (0.014, 0.470), (0.007, 0.476), (0.0, 0.478)],
            (x, 0.0, 0.0),
            LEATHER,
            segments=12,
        )
    # Tapered brass legs with blackened foot caps and corner blocks.
    for sx in (-0.66, 0.66):
        for sz in (-0.18, 0.18):
            add_lathe(
                builder,
                [(0.030, 0.014), (0.032, 0.034), (0.024, 0.104), (0.020, 0.234), (0.030, 0.245), (0.0, 0.245)],
                (sx, 0.0, sz),
                BRASS,
                segments=12,
            )
            add_cylinder(builder, 0.034, 0.014, (sx, 0.0, sz), BLACKOUT, segments=12)
            add_box(builder, (0.11, 0.045, 0.11), (sx, 0.245, sz), WOOD, bevel=0.005)

    collision(builder, (1.64, 0.52, 0.58), (0.0, 0.26, 0.0))
    return finish(
        builder,
        4000,
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.6k tri; -col 1 box 1.64x0.52x0.58 on floor; walnut frame + brass "
            "reveal + domed leather cushion with piping/tuft buttons + tapered brass "
            "legs; fabric_leather_brown + wood_walnut_veneer + metal_brass_brushed."
        ),
    )


# ---------------------------------------------------------------------------
# 4. table_reading_01 - 1.2 x 0.7 m reading table with drawer
# ---------------------------------------------------------------------------


def table_reading_01() -> dict:
    builder = AssetBuilder("table_reading_01", "furniture", generator=__file__)
    width, depth, height = 1.2, 0.7, 0.75

    add_box(builder, (width, 0.04, depth), (0.0, height - 0.04, 0.0), WOOD, bevel=0.010)
    # Teak edge banding around the top and a brass reveal under it.
    for sz in (-1.0, 1.0):
        add_box(builder, (width, 0.048, 0.016), (0.0, height - 0.048, sz * (depth * 0.5 - 0.008)), TEAK, bevel=0.004)
    for sx in (-1.0, 1.0):
        add_box(builder, (0.016, 0.048, depth - 0.032), (sx * (width * 0.5 - 0.008), height - 0.048, 0.0), TEAK, bevel=0.004)
    add_box(builder, (width - 0.10, 0.012, depth - 0.10), (0.0, height - 0.055, 0.0), BRASS, bevel=0.003)
    # Apron with a shallow drawer and a brass bow pull.
    add_box(builder, (width - 0.10, 0.10, depth - 0.10), (0.0, height - 0.13, 0.0), WOOD, bevel=0.008)
    add_box(builder, (0.46, 0.072, 0.02), (0.0, height - 0.132, depth * 0.5 - 0.055), TEAK, bevel=0.004)
    add_tube(builder, (-0.09, height - 0.128, depth * 0.5 - 0.042), (0.09, height - 0.128, depth * 0.5 - 0.042), 0.008, BRASS, segments=8)
    for sx in (-0.09, 0.09):
        add_box(builder, (0.014, 0.022, 0.012), (sx, height - 0.128, depth * 0.5 - 0.048), BRASS, bevel=0.003)
    # Tapered legs, H-stretchers and corner brackets.
    for sx in (-0.52, 0.52):
        for sz in (-0.28, 0.28):
            add_lathe(
                builder,
                [(0.036, 0.0), (0.040, 0.02), (0.030, 0.20), (0.026, 0.52), (0.038, 0.60), (0.0, 0.60)],
                (sx, 0.0, sz),
                WOOD,
                segments=12,
            )
            add_cylinder(builder, 0.040, 0.016, (sx, 0.0, sz), BLACKOUT, segments=12)
            add_box(builder, (0.10, 0.055, 0.10), (sx, 0.56, sz), WOOD, bevel=0.005)
    for sz in (-0.28, 0.28):
        add_box(builder, (1.04, 0.035, 0.035), (0.0, 0.16, sz), TEAK, bevel=0.005)
    add_box(builder, (0.035, 0.035, 0.56), (0.0, 0.16, 0.0), TEAK, bevel=0.005)
    for sx in (-0.52, 0.52):
        add_box(builder, (0.035, 0.035, 0.50), (sx, 0.05, 0.0), WOOD, bevel=0.004)

    collision(builder, (1.24, 0.75, 0.74), (0.0, 0.375, 0.0))
    return finish(
        builder,
        4000,
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 2.0k tri; -col 1 box 1.24x0.75x0.74 on floor; walnut top + teak "
            "edge banding + brass reveal + drawer with brass bow pull + tapered legs "
            "and H-stretchers; wood_walnut_veneer + wood_teak_slat + metal_brass_brushed; "
            "pivot floor_center, long axis X."
        ),
    )


# ---------------------------------------------------------------------------
# 5. stool_round_01 - 0.35 m round stool, cast iron tripod, walnut seat
# ---------------------------------------------------------------------------


def stool_round_01() -> dict:
    builder = AssetBuilder("stool_round_01", "furniture", generator=__file__)

    # Turned walnut seat: dished top, rounded rim, recessed underside.
    seat = lathe(
        [
            (0.0, 0.385),
            (0.155, 0.385),
            (0.175, 0.400),
            (0.175, 0.432),
            (0.152, 0.450),
            (0.0, 0.450),
        ],
        position=(0.0, 0.0, 0.0),
        segments=24,
    )
    _add(builder, seat, WOOD)
    add_torus(builder, 0.148, 0.009, 0.382, BRASS, major_segments=28, minor_segments=8)
    # Cast-iron tripod legs splaying to the floor with foot pads and a base ring.
    import math

    for index in range(3):
        angle = math.radians(30.0 + index * 120.0)
        top = (math.cos(angle) * 0.135, 0.378, math.sin(angle) * 0.135)
        bottom = (math.cos(angle) * 0.175, 0.022, math.sin(angle) * 0.175)
        add_tube(builder, top, bottom, 0.014, IRON, segments=8)
        add_cylinder(builder, 0.024, 0.022, (bottom[0], 0.0, bottom[2]), IRON, segments=12)
        add_lathe(
            builder,
            [(0.0, 0.36), (0.020, 0.36), (0.016, 0.39), (0.0, 0.395)],
            (top[0], 0.0, top[2]),
            BRASS,
            segments=12,
        )
    add_torus(builder, 0.168, 0.011, 0.028, IRON, major_segments=24, minor_segments=8)

    collision(builder, (0.38, 0.46, 0.38), (0.0, 0.23, 0.0))
    return finish(
        builder,
        4000,
        lod1_begin=5.0,
        lod2_begin=12.0,
        pivot="floor_center",
        import_note=(
            "LOD0 0.9k tri; -col 1 box 0.38x0.46x0.38 on floor; turned walnut seat + "
            "brass seat ring + cast-iron tripod/base ring/foot pads; "
            "wood_walnut_veneer + metal_cast_iron + metal_brass_brushed; pivot floor_center."
        ),
    )


# ---------------------------------------------------------------------------
# 6. planter_stone_01 - 0.8 m square carved stone planter
# ---------------------------------------------------------------------------


def planter_stone_01() -> dict:
    builder = AssetBuilder("planter_stone_01", "furniture", generator=__file__)

    add_box(builder, (0.72, 0.06, 0.72), (0.0, 0.0, 0.0), SANDSTONE, bevel=0.010)
    add_box(builder, (0.80, 0.42, 0.80), (0.0, 0.06, 0.0), LIMESTONE, bevel=0.018)
    # Recessed carved fields on all four faces, framed by corner quoins.
    for sz in (-1.0, 1.0):
        add_box(builder, (0.50, 0.26, 0.012), (0.0, 0.14, sz * 0.400), SANDSTONE, bevel=0.004)
    for sx in (-1.0, 1.0):
        add_box(builder, (0.012, 0.26, 0.50), (sx * 0.400, 0.14, 0.0), SANDSTONE, bevel=0.004)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            add_box(builder, (0.070, 0.42, 0.070), (sx * 0.365, 0.06, sz * 0.365), SANDSTONE, bevel=0.008)
            add_box(builder, (0.080, 0.026, 0.080), (sx * 0.358, 0.455, sz * 0.358), LIMESTONE, bevel=0.005)
    # Flush rim, brass reveal and dark soil with a cast drainage grid.
    add_box(builder, (0.80, 0.05, 0.80), (0.0, 0.48, 0.0), LIMESTONE, bevel=0.012)
    add_box(builder, (0.752, 0.012, 0.752), (0.0, 0.474, 0.0), BRASS, bevel=0.003)
    add_box(builder, (0.66, 0.030, 0.66), (0.0, 0.490, 0.0), BLACKOUT, segments=1)
    for offset in (-0.20, -0.067, 0.067, 0.20):
        add_box(builder, (0.62, 0.010, 0.012), (0.0, 0.520, offset), BRASS, bevel=0.002, segments=1)
    add_box(builder, (0.012, 0.010, 0.62), (0.0, 0.522, 0.0), BRASS, bevel=0.002, segments=1)

    collision(builder, (0.82, 0.53, 0.82), (0.0, 0.265, 0.0))
    return finish(
        builder,
        4000,
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.0k tri; -col 1 box 0.82x0.53x0.82 centred on y=0.265 (lands on floor); "
            "limestone body with sandstone carved fields/quoins + flush stone rim + brass "
            "reveal + blackout soil with brass drainage grid; wall_limestone_ashlar + "
            "stone_sandstone_carved + metal_brass_brushed; pivot floor_center, 0.8 m square."
        ),
    )




# ---------------------------------------------------------------------------
# 7. planter_steel_01 - 0.9 m tapered steel planter with brass bands
# ---------------------------------------------------------------------------


def planter_steel_01() -> dict:
    builder = AssetBuilder("planter_steel_01", "furniture", generator=__file__)

    import math

    # Three splayed feet and a foot ring.
    for index in range(3):
        angle = math.radians(90.0 + index * 120.0)
        x, z = math.cos(angle) * 0.33, math.sin(angle) * 0.33
        add_cylinder(builder, 0.028, 0.10, (x, 0.0, z), STEEL, segments=12)
        add_cylinder(builder, 0.040, 0.012, (x, 0.0, z), BLACKOUT, segments=12)
    # Tapered steel bucket: lathe shell with a rolled rim and closed base.
    bucket = lathe(
        [
            (0.0, 0.10),
            (0.35, 0.10),
            (0.39, 0.115),
            (0.44, 0.28),
            (0.44, 0.52),
            (0.42, 0.555),
            (0.435, 0.575),
            (0.405, 0.585),
            (0.0, 0.585),
        ],
        position=(0.0, 0.0, 0.0),
        segments=28,
    )
    _add(builder, bucket, STEEL)
    add_torus(builder, 0.440, 0.010, 0.545, BRASS, major_segments=32, minor_segments=8)
    add_torus(builder, 0.402, 0.010, 0.130, BRASS, major_segments=32, minor_segments=8)
    # Vertical seam straps and rivets keep it from reading as a smooth pot.
    for index in range(4):
        angle = math.radians(index * 90.0 + 45.0)
        x, z = math.cos(angle) * 0.436, math.sin(angle) * 0.436
        add_box(builder, (0.022, 0.40, 0.010), (x, 0.14, z), STEEL, bevel=0.003)
        add_box(builder, (0.010, 0.090, 0.030), (x, 0.36, z), BRASS, bevel=0.003)
    # Soil disc inside the rolled rim and a brass drainage plug.
    add_cylinder(builder, 0.395, 0.035, (0.0, 0.545, 0.0), BLACKOUT, segments=24)
    plug = cylinder(0.018, 0.020, segments=10)
    plug.rotated((0.0, 0.0, 90.0))
    plug.translated((0.428, 0.20, 0.0))
    _add(builder, plug, BRASS)

    collision(builder, (0.91, 0.59, 0.91), (0.0, 0.295, 0.0))
    return finish(
        builder,
        4000,
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.3k tri; -col 1 box 0.91x0.59x0.91 centred on y=0.295 (lands on floor); "
            "lathe-turned steel bucket + brass bands/vertical seam straps/rivets + blackout "
            "soil + brass drain plug; metal_steel_blackened + metal_brass_brushed + "
            "special_blackout; pivot floor_center, 0.9 m diameter."
        ),
    )




# ---------------------------------------------------------------------------
# 8. reception_desk_01 - 2.4 m reception desk (top/front/kick/storage)
# ---------------------------------------------------------------------------


def reception_desk_01() -> dict:
    builder = AssetBuilder("reception_desk_01", "furniture", generator=__file__)
    width, depth = 2.4, 0.7

    # Recessed kick, walnut carcass and side gables (1.05 m overall height).
    add_box(builder, (width - 0.16, 0.10, depth - 0.12), (0.0, 0.0, 0.0), BLACKOUT, segments=1)
    add_box(builder, (width, 0.90, depth), (0.0, 0.10, 0.0), WOOD, bevel=0.010)
    for sx in (-1.0, 1.0):
        add_box(builder, (0.020, 0.90, depth + 0.010), (sx * (width * 0.5 - 0.004), 0.10, 0.0), TEAK, bevel=0.004)
        add_box(builder, (0.016, 0.92, depth + 0.020), (sx * (width * 0.5 - 0.016), 0.10, 0.0), BRASS, bevel=0.003)
    # Three raised front bays with brass reveals between them.
    for index, x in enumerate((-0.78, 0.0, 0.78)):
        add_box(builder, (0.66, 0.60, 0.014), (x, 0.22, depth * 0.5 - 0.004), TEAK, bevel=0.008)
        add_box(builder, (0.60, 0.54, 0.012), (x, 0.25, depth * 0.5 + 0.004), WOOD, bevel=0.010)
    for x in (-0.39, 0.39):
        add_box(builder, (0.022, 0.90, 0.020), (x, 0.10, depth * 0.5 - 0.002), BRASS, bevel=0.004)
    add_box(builder, (width - 0.02, 0.020, 0.020), (0.0, 0.96, depth * 0.5 - 0.002), BRASS, bevel=0.004)
    # Counter top: warm marble slab, brass edge, cable grommet.
    add_box(builder, (width + 0.02, 0.05, depth + 0.04), (0.0, 1.00, 0.0), MARBLE, bevel=0.012)
    add_box(builder, (width + 0.03, 0.012, depth + 0.05), (0.0, 0.988, 0.0), BRASS, bevel=0.003)
    add_torus(builder, 0.035, 0.007, 1.050, BRASS, major_segments=20, minor_segments=6, center_xz=(0.62, 0.12))
    add_cylinder(builder, 0.030, 0.004, (0.62, 1.046, 0.12), BLACKOUT, segments=16)
    # Staff side: two door fronts with bow pulls, centre knee recess.
    for x in (-0.64, 0.64):
        add_box(builder, (0.72, 0.56, 0.016), (x, 0.22, -depth * 0.5 - 0.002), TEAK, bevel=0.008)
        add_box(builder, (0.66, 0.50, 0.012), (x, 0.25, -depth * 0.5 - 0.010), WOOD, bevel=0.008)
        for px in (-0.10, 0.10):
            add_tube(
                builder,
                (x + px - 0.03, 0.42, -depth * 0.5 - 0.020),
                (x + px + 0.03, 0.42, -depth * 0.5 - 0.020),
                0.006,
                BRASS,
                segments=6,
            )
    add_box(builder, (0.46, 0.62, 0.012), (0.0, 0.20, -depth * 0.5 - 0.004), BLACKOUT, segments=1)
    # Toe-level brass corner caps.
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            add_box(builder, (0.05, 0.10, 0.05), (sx * (width * 0.5 - 0.03), 0.10, sz * (depth * 0.5 - 0.03)), BRASS, bevel=0.006)

    collision(builder, (2.44, 1.05, 0.76), (0.0, 0.525, 0.0))
    return finish(
        builder,
        8000,
        lod1_begin=8.0,
        lod2_begin=18.0,
        pivot="floor_center",
        import_note=(
            "LOD0 2.0k tri; -col 1 box 2.44x1.05x0.76 centred on y=0.525 (whole desk on floor); "
            "walnut carcass + three raised front bays with teak/brass reveals + marble counter "
            "with brass edge and cable grommet + staff doors with bow pulls + brass corner "
            "caps; wood_walnut_veneer + wood_teak_slat + floor_marble_warm + metal_brass_brushed; "
            "pivot floor_center, front (public) faces +Z, 2.4 m nominal."
        ),
    )




# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------


BUILDERS = [
    ("bench_walnut_01", bench_walnut_01),
    ("bench_steel_wood_01", bench_steel_wood_01),
    ("bench_leather_01", bench_leather_01),
    ("table_reading_01", table_reading_01),
    ("stool_round_01", stool_round_01),
    ("planter_stone_01", planter_stone_01),
    ("planter_steel_01", planter_steel_01),
    ("reception_desk_01", reception_desk_01),
]


def main() -> int:
    entries = [builder() for _name, builder in BUILDERS]
    print(f"[gen_furniture] wrote {len(entries)} assets")
    for entry in entries:
        print(
            f"  {entry['id']:24s} lod0={entry['triangles']['lod0']:5d} "
            f"dims={entry['dimensions_m']} col={len(entry['collision_boxes'])}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())