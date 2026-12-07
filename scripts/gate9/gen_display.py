"""Gate 9 · display/fixture asset family (5 authored pieces, LOD0 <= 8k tri).

Run:  .venv\\Scripts\\python.exe scripts\\gate9\\gen_display.py

Covers the museum's display plinth, glass vitrine, framed art, exhibition label
bracket and the special-exhibition pedestal. Every piece is composed from
``assetlib`` primitives with authored detail (bevelled volumes, mouldings,
brass reveals, mitred frame borders, glass panes, hangers, clips); no bare box
is shipped as final art. ``AssetBuilder.finalize()`` writes LOD0/1/2 plus a
``-col`` collision proxy and upserts this family's entries in the shared
manifest.

Positioning convention: ``cbox()`` places a box by its CENTRE (the natural way
to lay out a frame or a shelf step); ``add_box()`` still anchors the base at
position.y for stacked floor assemblies.

Pivots: ``floor_center`` (base sits on y=0), ``wall_center`` (origin on the
wall plane at the piece centre, body toward +Z) and ``wall_mount`` (origin at
the wall fixing point).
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
OAK = "wood_oak_plank"
TEAK = "wood_teak_slat"
BRASS = "metal_brass_brushed"
STEEL = "metal_steel_blackened"
IRON = "metal_cast_iron"
VELVET = "fabric_velvet_red"
WOOL = "fabric_wool_herringbone"
LIMESTONE = "wall_limestone_ashlar"
SANDSTONE = "stone_sandstone_carved"
MARBLE = "floor_marble_warm"
WALL_PLASTER = "wall_plaster_warm"
BLACKOUT = "special_blackout"
GLASS_CLEAR = "special_glass_clear"
GLASS_FROSTED = "special_glass_frosted"
DIFFUSER = "special_diffuser_warm"

ALLOWED_MATERIALS = set(MATERIAL_SET_IDS) | set(SPECIAL_MATERIAL_IDS)


def collision(builder: AssetBuilder, size, center) -> None:
    """Register one ``-col`` box; ``center`` is the box centre in local space.

    ``assetlib.add_collision_box()`` treats position as the box CENTER, so
    floor pieces pass y = height / 2, wall pieces the wall-plane centre and the
    thin panels a shallow box just off the wall.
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
    base = (center[0], center[1] - size[1] * 0.5, center[2])
    return add_box(builder, size, base, material, bevel=bevel, segments=segments)


def add_cylinder(builder, radius, height, position, material, segments=16, radius_top=None):
    """Cylinder anchored by its BASE at ``position.y``."""
    return _add(
        builder,
        cylinder(radius, height, position=position, segments=segments, radius_top=radius_top),
        material,
    )


def ccylinder(builder, radius, height, center, material, segments=16, radius_top=None):
    """Cylinder anchored by its CENTRE at ``center``."""
    base = (center[0], center[1] - height * 0.5, center[2])
    return add_cylinder(builder, radius, height, base, material, segments=segments, radius_top=radius_top)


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


def finish(builder: AssetBuilder, budget: int, spec: dict, **kwargs) -> dict:
    """Finalize, enforce the tri budget, collision proxy and nominal dimensions.

    ``spec`` maps axis -> (min, max) in metres (x = width, y = height,
    z = depth) so a stray/misplaced part cannot silently inflate an asset.
    """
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
        low, high = spec.get(name, (0.0, 1e9))
        if not (low - 1e-6 <= dims[axis] <= high + 1e-6):
            raise SystemExit(
                f"{entry['id']}: {name} dimension {dims[axis]:.3f} outside authored spec "
                f"[{low:.3f}, {high:.3f}] - check for a misplaced part"
            )
    return entry


# ---------------------------------------------------------------------------
# 1. plinth_stone_01 - 0.6 x 0.6 x 0.9 m stone display plinth, floor_center
# ---------------------------------------------------------------------------


def plinth_stone_01() -> dict:
    builder = AssetBuilder("plinth_stone_01", "display", generator=__file__)

    cbox(builder, (0.54, 0.06, 0.54), (0.0, 0.03, 0.0), SANDSTONE, bevel=0.008)
    cbox(builder, (0.60, 0.74, 0.60), (0.0, 0.43, 0.0), LIMESTONE, bevel=0.012)
    # Recessed carved fields on all four faces, framed by corner quoins.
    for sz in (-1.0, 1.0):
        cbox(builder, (0.40, 0.42, 0.010), (0.0, 0.42, sz * 0.303), SANDSTONE, bevel=0.004)
    for sx in (-1.0, 1.0):
        cbox(builder, (0.010, 0.42, 0.40), (sx * 0.303, 0.42, 0.0), SANDSTONE, bevel=0.004)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            cbox(builder, (0.055, 0.74, 0.055), (sx * 0.282, 0.43, sz * 0.282), SANDSTONE, bevel=0.006)
            cbox(builder, (0.075, 0.024, 0.075), (sx * 0.282, 0.768, sz * 0.282), LIMESTONE, bevel=0.005)
    # Stepped stone cap with a brass reveal and a dark display pad.
    cbox(builder, (0.66, 0.045, 0.66), (0.0, 0.8225, 0.0), LIMESTONE, bevel=0.012)
    cbox(builder, (0.605, 0.012, 0.605), (0.0, 0.851, 0.0), BRASS, bevel=0.003)
    cbox(builder, (0.62, 0.040, 0.62), (0.0, 0.877, 0.0), LIMESTONE, bevel=0.010)
    cbox(builder, (0.56, 0.012, 0.56), (0.0, 0.903, 0.0), BLACKOUT, segments=1)
    cbox(builder, (0.50, 0.006, 0.50), (0.0, 0.912, 0.0), WOOL, segments=1)

    collision(builder, (0.66, 0.90, 0.66), (0.0, 0.45, 0.0))
    return finish(
        builder,
        4000,
        {"x": (0.60, 0.70), "y": (0.88, 0.93), "z": (0.60, 0.70)},
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.3k tri; -col 1 box 0.66x0.90x0.66 centred on y=0.45 (lands on floor); "
            "sandstone kick + limestone shaft with recessed carved fields/quoins + stepped "
            "stone cap with brass reveal + blackout/wool display pad; wall_limestone_ashlar + "
            "stone_sandstone_carved + metal_brass_brushed; pivot floor_center, 0.6x0.6x0.9 m."
        ),
    )


# ---------------------------------------------------------------------------
# 2. vitrine_glass_01 - 0.9 x 0.5 x 1.9 m glass display case, floor_center
# ---------------------------------------------------------------------------


def vitrine_glass_01() -> dict:
    builder = AssetBuilder("vitrine_glass_01", "display", generator=__file__)
    width, depth = 0.9, 0.5

    # Recessed blackout kick, walnut cabinet, teak door fronts, brass reveals.
    cbox(builder, (width - 0.10, 0.08, depth - 0.10), (0.0, 0.04, 0.0), BLACKOUT, segments=1)
    cbox(builder, (width, 0.72, depth), (0.0, 0.44, 0.0), WOOD, bevel=0.010)
    for sx in (-1.0, 1.0):
        cbox(builder, (0.020, 0.72, depth + 0.006), (sx * 0.446, 0.44, 0.0), TEAK, bevel=0.003)
    for x in (-0.22, 0.22):
        cbox(builder, (0.38, 0.58, 0.014), (x, 0.47, depth * 0.5 - 0.002), TEAK, bevel=0.006)
        cbox(builder, (0.012, 0.58, 0.012), (x + 0.19, 0.47, depth * 0.5 + 0.002), BRASS, bevel=0.003)
        add_tube(
            builder,
            (x - 0.06, 0.52, depth * 0.5 + 0.008),
            (x + 0.06, 0.52, depth * 0.5 + 0.008),
            0.006,
            BRASS,
            segments=6,
        )
    cbox(builder, (width - 0.02, 0.016, depth + 0.02), (0.0, 0.808, 0.0), BRASS, bevel=0.004)
    # Marble display cap slab (the sealed base of the glass case).
    cbox(builder, (width + 0.04, 0.05, depth + 0.04), (0.0, 0.841, 0.0), MARBLE, bevel=0.008)
    cbox(builder, (width + 0.05, 0.012, depth + 0.05), (0.0, 0.812, 0.0), BRASS, bevel=0.003)
    # Interior deck with dark back panel and a fabric liner.
    cbox(builder, (width - 0.06, 0.020, depth - 0.06), (0.0, 0.876, 0.0), BLACKOUT, segments=1)
    cbox(builder, (width - 0.08, 0.016, depth - 0.08), (0.0, 0.894, 0.0), WOOL, segments=1)
    cbox(builder, (width - 0.08, 0.86, 0.010), (0.0, 1.32, -0.195), BLACKOUT, segments=1)
    # Glass box: four brass corner posts, four clear panes, brass top/bottom rails.
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            cbox(builder, (0.028, 0.97, 0.028), (sx * 0.436, 1.351, sz * 0.236), BRASS, bevel=0.005)
    for sz in (-1.0, 1.0):
        cbox(builder, (width - 0.06, 0.91, 0.010), (0.0, 1.351, sz * 0.242), GLASS_CLEAR, segments=1)
    for sx in (-1.0, 1.0):
        cbox(builder, (0.010, 0.91, depth - 0.06), (sx * 0.442, 1.351, 0.0), GLASS_CLEAR, segments=1)
    for sy, y in ((-1.0, 0.881), (1.0, 1.821)):
        for sz in (-1.0, 1.0):
            cbox(builder, (width - 0.02, 0.030, 0.030), (0.0, y, sz * 0.238), BRASS, bevel=0.004)
        for sx in (-1.0, 1.0):
            cbox(builder, (0.030, 0.030, depth - 0.03), (sx * 0.437, y, 0.0), BRASS, bevel=0.004)
    # Top cap with a restrained cornice and brass reveal.
    cbox(builder, (width + 0.06, 0.045, depth + 0.06), (0.0, 1.8585, 0.0), TEAK, bevel=0.010)
    cbox(builder, (width + 0.07, 0.012, depth + 0.07), (0.0, 1.833, 0.0), BRASS, bevel=0.003)
    cbox(builder, (width + 0.02, 0.030, depth + 0.02), (0.0, 1.896, 0.0), STEEL, bevel=0.006)

    collision(builder, (0.96, 1.91, 0.57), (0.0, 0.955, 0.0))
    return finish(
        builder,
        8000,
        {"x": (0.90, 0.99), "y": (1.86, 1.94), "z": (0.50, 0.60)},
        lod1_begin=7.0,
        lod2_begin=16.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.8k tri; -col 1 box 0.96x1.91x0.57 centred on y=0.955 (whole case on floor); "
            "walnut cabinet with teak door fronts and brass pulls, marble cap, blackout/wool "
            "deck and dark back, four brass corner posts + 4 clear glass panes + brass rails, "
            "teak/steel top cornice; wood_walnut_veneer + wood_teak_slat + floor_marble_warm + "
            "metal_brass_brushed + special_glass_clear; pivot floor_center, 0.9x0.5x1.9 m."
        ),
    )


# ---------------------------------------------------------------------------
# 3. frame_art_01 - 1.0 x 1.4 m framed artwork, wall_center
# ---------------------------------------------------------------------------


def frame_art_01() -> dict:
    builder = AssetBuilder("frame_art_01", "display", generator=__file__)
    width, height = 1.0, 1.4
    border = 0.07  # frame border width; opening = 0.86 x 1.26

    # Blackout backing, plaster mat board and brass inner sight edge.
    cbox(builder, (0.98, 1.38, 0.008), (0.0, 0.0, 0.004), BLACKOUT, segments=1)
    cbox(builder, (0.92, 1.32, 0.006), (0.0, 0.0, 0.012), WALL_PLASTER, segments=1)
    for sy in (-1.0, 1.0):
        cbox(builder, (0.86, 0.016, 0.010), (0.0, sy * 0.622, 0.019), BRASS, bevel=0.002)
    for sx in (-1.0, 1.0):
        cbox(builder, (0.016, 1.26, 0.010), (sx * 0.422, 0.0, 0.019), BRASS, bevel=0.002)
    # Four walnut frame borders with a stepped profile and brass fillet.
    for sy in (-1.0, 1.0):
        cbox(builder, (width, border, 0.060), (0.0, sy * (height * 0.5 - border * 0.5), 0.035), WOOD, bevel=0.008)
        cbox(builder, (width - 0.02, border - 0.02, 0.026), (0.0, sy * (height * 0.5 - border * 0.5), 0.068), WOOD, bevel=0.005)
    for sx in (-1.0, 1.0):
        cbox(builder, (border, height - border * 2.0, 0.060), (sx * (width * 0.5 - border * 0.5), 0.0, 0.035), WOOD, bevel=0.008)
        cbox(builder, (border - 0.02, height - border * 2.0 - 0.02, 0.026), (sx * (width * 0.5 - border * 0.5), 0.0, 0.068), WOOD, bevel=0.005)
    for sy in (-1.0, 1.0):
        cbox(builder, (width - 0.04, 0.010, 0.008), (0.0, sy * (height * 0.5 - border + 0.010), 0.079), BRASS, bevel=0.002)
    for sx in (-1.0, 1.0):
        cbox(builder, (0.010, height - border * 2.0, 0.008), (sx * (width * 0.5 - border + 0.010), 0.0, 0.079), BRASS, bevel=0.002)
    # Mitre blocks at the four corners suggest the joined frame seams.
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            mitre = box((0.034, 0.034, 0.062), bevel=0.004)
            mitre.rotated((0.0, 0.0, 45.0))
            mitre.translated((sx * (width * 0.5 - border * 0.5), sy * (height * 0.5 - border * 0.5), 0.030))
            _add(builder, mitre, WOOD)
    # Hanging hardware: two brass D-rings, a steel wire and four bumper pads.
    for sx in (-1.0, 1.0):
        ring = torus(0.016, 0.004, y=-0.016, major_segments=10, minor_segments=5)
        ring.rotated((90.0, 0.0, 0.0))
        ring.translated((sx * 0.18, 0.50, -0.006))
        _add(builder, ring, BRASS)
        add_tube(builder, (sx * 0.18, 0.495, -0.010), (0.0, 0.42, -0.016), 0.002, STEEL, segments=5)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            cbox(builder, (0.024, 0.024, 0.004), (sx * (width * 0.5 - 0.04), sy * (height * 0.5 - 0.04), -0.002), BLACKOUT, segments=1)

    collision(builder, (1.04, 1.42, 0.085), (0.0, 0.0, 0.042))
    return finish(
        builder,
        4000,
        {"x": (1.00, 1.06), "y": (1.40, 1.45), "z": (0.08, 0.13)},
        lod1_begin=5.0,
        lod2_begin=12.0,
        pivot="wall_center",
        import_note=(
            "LOD0 1.8k tri; -col 1 thin box 1.04x1.42x0.085 centred on the wall plane "
            "(z=0.042); walnut stepped frame borders with brass fillets, mitre blocks, "
            "blackout backing + plaster mat board + brass sight edge, brass D-rings/steel "
            "hanger wire/bumper pads; art image is supplied at runtime in the mat opening; "
            "pivot wall_center, body extends +Z, 1.0x1.4 m."
        ),
    )


# ---------------------------------------------------------------------------
# 4. label_bracket_01 - wall-mounted exhibition label bracket, wall_mount
# ---------------------------------------------------------------------------


def label_bracket_01() -> dict:
    builder = AssetBuilder("label_bracket_01", "display", generator=__file__)

    # Wall plate with countersunk screws (the wall_mount pivot is its centre).
    cbox(builder, (0.060, 0.100, 0.008), (0.0, 0.0, 0.004), STEEL, bevel=0.006)
    for sy in (-1.0, 1.0):
        add_cylinder(builder, 0.007, 0.010, (0.0, sy * 0.032 - 0.005, 0.012), BRASS, segments=8)
    # Square steel post with brass collar and elbow.
    cbox(builder, (0.018, 0.520, 0.018), (0.0, 0.290, 0.010), STEEL, bevel=0.004)
    ccylinder(builder, 0.014, 0.024, (0.0, 0.550, 0.010), BRASS, segments=10)
    cbox(builder, (0.030, 0.030, 0.030), (0.0, 0.566, 0.012), STEEL, bevel=0.005)
    cbox(builder, (0.016, 0.016, 0.200), (0.0, 0.566, 0.112), STEEL, bevel=0.004)
    ccylinder(builder, 0.013, 0.010, (0.0, 0.566, 0.212), BRASS, segments=10)
    # Tilted label tray: plate, edge lips, backing board, two brass spring clips.
    pivot = (0.0, 0.552, 0.212)
    tilt = (-18.0, 0.0, 0.0)
    tray = box((0.170, 0.005, 0.096), position=(0.0, 0.5495, 0.214), bevel=0.002)
    add_rotated(builder, tray, STEEL, tilt, pivot)
    for z in (0.170, 0.258):
        lip = box((0.170, 0.014, 0.008), position=(0.0, 0.552, z), bevel=0.002)
        add_rotated(builder, lip, BRASS, tilt, pivot)
    backing = box((0.150, 0.060, 0.004), position=(0.0, 0.562, 0.248), bevel=0.002)
    add_rotated(builder, backing, BLACKOUT, tilt, pivot)
    for sx in (-1.0, 1.0):
        clip = box((0.018, 0.012, 0.022), position=(sx * 0.062, 0.548, 0.238), bevel=0.003)
        add_rotated(builder, clip, BRASS, tilt, pivot)
    pad = box((0.100, 0.004, 0.004), position=(0.0, 0.545, 0.226), bevel=0.001)
    add_rotated(builder, pad, BLACKOUT, tilt, pivot)

    collision(builder, (0.070, 0.660, 0.290), (0.0, 0.290, 0.145))
    return finish(
        builder,
        4000,
        {"x": (0.10, 0.22), "y": (0.64, 0.70), "z": (0.24, 0.30)},
        lod1_begin=5.0,
        lod2_begin=12.0,
        pivot="wall_mount",
        import_note=(
            "LOD0 1.0k tri; -col 1 thin box 0.07x0.66x0.29 centred at y=0.29/z=0.13 against "
            "the wall; steel wall plate with brass screws, square steel post, brass collar, "
            "elbow, horizontal arm, tilted label tray with brass lips, blackout backing and "
            "two brass spring clips; metal_steel_blackened + metal_brass_brushed + "
            "special_blackout; pivot wall_mount, tray tilts -18deg about X, label is runtime text."
        ),
    )


# ---------------------------------------------------------------------------
# 5. pedestal_special_01 - 1.0 m octagonal special-exhibition pedestal
# ---------------------------------------------------------------------------


def pedestal_special_01() -> dict:
    builder = AssetBuilder("pedestal_special_01", "display", generator=__file__)

    # Octagonal steel base (segments=8 lathe/cylinder keeps the eight facets).
    add_cylinder(builder, 0.480, 0.060, (0.0, 0.0, 0.0), STEEL, segments=8)
    add_cylinder(builder, 0.430, 0.080, (0.0, 0.060, 0.0), BLACKOUT, segments=8)
    add_cylinder(builder, 0.460, 0.660, (0.0, 0.140, 0.0), STEEL, segments=8)
    # Eight vertical brass reveals on the shaft facets.
    for index in range(8):
        angle = math.radians(index * 45.0 + 22.5)
        reveal = box((0.020, 0.660, 0.020), bevel=0.003)
        reveal.rotated((0.0, 45.0 - index * 45.0, 0.0))
        reveal.translated((math.cos(angle) * 0.435, 0.140, math.sin(angle) * 0.435))
        _add(builder, reveal, BRASS)
    # Top cap: steel ring, brass reveal band, velvet display deck.
    add_cylinder(builder, 0.490, 0.045, (0.0, 0.800, 0.0), STEEL, segments=8)
    add_cylinder(builder, 0.495, 0.012, (0.0, 0.798, 0.0), BRASS, segments=8)
    add_cylinder(builder, 0.470, 0.030, (0.0, 0.845, 0.0), STEEL, segments=8)
    add_cylinder(builder, 0.430, 0.030, (0.0, 0.875, 0.0), VELVET, segments=8)
    add_torus(builder, 0.440, 0.008, 0.878, BRASS, major_segments=8, minor_segments=5)
    # Foot glides under the base.
    for index in range(4):
        angle = math.radians(index * 90.0 + 45.0)
        add_cylinder(builder, 0.030, 0.012, (math.cos(angle) * 0.360, 0.0, math.sin(angle) * 0.360), BLACKOUT, segments=10)
    # Shallow display deck inlay ring.
    add_torus(builder, 0.280, 0.005, 0.878, VELVET, major_segments=8, minor_segments=4)

    collision(builder, (1.00, 0.91, 1.00), (0.0, 0.455, 0.0))
    return finish(
        builder,
        4000,
        {"x": (0.94, 1.04), "y": (0.88, 0.94), "z": (0.94, 1.04)},
        lod1_begin=6.0,
        lod2_begin=14.0,
        pivot="floor_center",
        import_note=(
            "LOD0 1.0k tri; -col 1 box 1.00x0.91x1.00 centred on y=0.455 (octagon simplified); "
            "eight-facet blackened steel base/shaft/cap with eight brass corner reveals, "
            "brass reveal band, velvet display deck with brass edge ring, blackout foot glides; "
            "metal_steel_blackened + metal_brass_brushed + fabric_velvet_red + "
            "special_blackout; pivot floor_center, 1.0 m nominal diameter."
        ),
    )


BUILDERS = [
    ("plinth_stone_01", plinth_stone_01),
    ("vitrine_glass_01", vitrine_glass_01),
    ("frame_art_01", frame_art_01),
    ("label_bracket_01", label_bracket_01),
    ("pedestal_special_01", pedestal_special_01),
]


def main() -> int:
    entries = [builder() for _name, builder in BUILDERS]
    print(f"[gen_display] wrote {len(entries)} assets")
    for entry in entries:
        print(
            f"  {entry['id']:24s} lod0={entry['triangles']['lod0']:5d} "
            f"dims={entry['dimensions_m']} col={len(entry['collision_boxes'])}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())