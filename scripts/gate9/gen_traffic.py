"""Gate 9 traffic / circulation asset family (6 authored GLB assets).

Family: glass / steel / stone railings, stone / wood stair flights and a steel
bridge deck segment. Composed from authored profiles (handrail sections, turned
newel/ball lathes, solid balustrade panels, slab/tread stacks, built-up I-beams,
base plates and bolts), not raw primitive boxes; LOD1/LOD2 and the collision
proxy come from ``assetlib.AssetBuilder.finalize()``.

Run:
    .venv\\Scripts\\python.exe scripts\\gate9\\gen_traffic.py

Placement conventions: metres, Y up. Railings pivot at the segment start on the
floor and run along +X. Stairs pivot at the first tread's front edge on the
floor and rise along +X. The bridge deck pivot is the segment start on the deck
top surface. Glass faces use the `floor_marble_gray` placeholder until runtime
(`glass_placeholder = true`).
"""

import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from assetlib import (  # noqa: E402
    AssetBuilder,
    box,
    cylinder,
    extrude_profile,
    lathe,
    rot_x,
    rot_y,
    rot_z,
    tube_between,
)

STEEL = "metal_steel_blackened"
BRASS = "metal_brass_brushed"
GLASS_PLACEHOLDER = "floor_marble_gray"
SANDSTONE = "stone_sandstone_carved"
LIMESTONE = "wall_limestone_ashlar"
GRANITE_DARK = "floor_granite_dark"
WOOD_OAK = "wood_oak_plank"

BEVEL = 0.006
SEG = 1


# ---------------------------------------------------------------------------
# Placement helpers (same explicit bottom / centre contract as architecture)
# ---------------------------------------------------------------------------


def bx(builder, material, size, xc, y_bottom, zc, bevel=BEVEL, segments=SEG, detail=False):
    mesh = box(size, (0.0, 0.0, 0.0), bevel=bevel, segments=segments)
    mesh.translated((xc, y_bottom, zc))
    return builder.add(mesh, material, detail=detail)


def bxc(builder, material, size, centre, rot, bevel=BEVEL, segments=SEG, detail=False):
    mesh = box(size, (0.0, 0.0, 0.0), bevel=bevel, segments=segments)
    local = np.array([0.0, size[1] * 0.5, 0.0])
    mesh.vertices -= local
    mesh.transform(rot_z(rot[2]) @ rot_y(rot[1]) @ rot_x(rot[0]))
    mesh.vertices += local
    mesh.uvs = None
    mesh.translated((centre[0], centre[1] - size[1] * 0.5, centre[2]))
    return builder.add(mesh, material, detail=detail)


def cyl_lo(builder, material, radius, height, xc, y_bottom, zc, segments=10, radius_top=None, detail=False):
    mesh = cylinder(radius, height, (0.0, 0.0, 0.0), segments=segments, radius_top=radius_top)
    mesh.translated((xc, y_bottom, zc))
    return builder.add(mesh, material, detail=detail)


def cyl_c(builder, material, radius, height, centre, rot=(0.0, 0.0, 0.0), segments=10,
          radius_top=None, detail=False):
    mesh = cylinder(radius, height, (0.0, 0.0, 0.0), segments=segments, radius_top=radius_top)
    local = np.array([0.0, height * 0.5, 0.0])
    mesh.vertices -= local
    mesh.transform(rot_z(rot[2]) @ rot_y(rot[1]) @ rot_x(rot[0]))
    mesh.vertices += local
    mesh.uvs = None
    mesh.translated((centre[0], centre[1] - height * 0.5, centre[2]))
    return builder.add(mesh, material, detail=detail)


def lathe_lo(builder, material, profile, xc, y_bottom, zc, segments=12, detail=False):
    mesh = lathe(profile, (0.0, 0.0, 0.0), segments=segments)
    mesh.translated((xc, y_bottom, zc))
    return builder.add(mesh, material, detail=detail)


def run(builder, material, profile, length, x0, y0, z0, depth_sign=1.0, detail=False):
    points = [(-depth_sign * float(d), float(h)) for d, h in profile]
    mesh = extrude_profile(points, length)
    mesh.rotated((0.0, 90.0, 0.0))
    mesh.translated((x0, y0, z0))
    return builder.add(mesh, material, detail=detail)


def tube(builder, material, start, end, radius, segments=8, detail=False):
    mesh = tube_between(start, end, radius, segments=segments)
    return builder.add(mesh, material, detail=detail)


# Authored cross-sections (metres)
HANDRAIL_PROFILE = [
    (0.000, 0.000),
    (0.052, 0.000),
    (0.052, 0.022),
    (0.030, 0.044),
    (0.000, 0.044),
]
STONE_HANDRAIL_PROFILE = [
    (0.000, 0.000),
    (0.090, 0.000),
    (0.090, 0.030),
    (0.070, 0.046),
    (0.045, 0.066),
    (0.000, 0.066),
]
BALL_FINIAL_PROFILE = [
    (0.000, 0.000),
    (0.060, 0.010),
    (0.078, 0.038),
    (0.050, 0.080),
    (0.000, 0.098),
]
POST_BALL_PROFILE = [
    (0.000, 0.000),
    (0.030, 0.004),
    (0.036, 0.018),
    (0.024, 0.038),
    (0.000, 0.048),
]


# ---------------------------------------------------------------------------
# 1. railing_glass_01  (2.0 m, pivot = segment start on floor)
# ---------------------------------------------------------------------------


def build_railing_glass() -> dict:
    builder = AssetBuilder("railing_glass_01", "traffic", generator=__file__)
    length = 2.00
    # continuous base shoe: sole, two lips, cover strips, end caps
    bx(builder, STEEL, (length, 0.020, 0.120), length * 0.5, 0.0, 0.0, bevel=0.004, segments=2)
    for side in (-1.0, 1.0):
        bx(builder, STEEL, (length, 0.090, 0.018), length * 0.5, 0.020, side * 0.051,
           bevel=0.003, segments=2)
        bx(builder, STEEL, (length, 0.014, 0.040), length * 0.5, 0.102, side * 0.040,
           bevel=0.003, detail=True)
    for x in (0.0, length):
        bx(builder, STEEL, (0.020, 0.102, 0.126), x + 0.010 if x == 0.0 else x - 0.010, 0.0, 0.0,
           bevel=0.003)
    # two glass infill panels + clamp bars
    for centre_x in (0.500, 1.500):
        bx(builder, GLASS_PLACEHOLDER, (0.940, 0.880, 0.015), centre_x, 0.120, 0.0, bevel=0.002)
        for side in (-1.0, 1.0):
            bx(builder, STEEL, (0.940, 0.024, 0.024), centre_x, 0.112, side * 0.012,
               bevel=0.002, detail=True)
    # three posts on base plates with anchor bolts
    for px in (0.0, 1.0, 2.0):
        bx(builder, STEEL, (0.050, 1.040, 0.050), px, 0.020, 0.0, bevel=0.004, segments=2)
        bx(builder, STEEL, (0.130, 0.014, 0.130), px, 0.020, 0.0, bevel=0.003, segments=2)
        bx(builder, STEEL, (0.058, 0.010, 0.058), px, 1.060, 0.0, bevel=0.003, detail=True)
        for bolt_z in (-0.048, 0.048):
            cyl_lo(builder, STEEL, 0.009, 0.014, px, 0.034, bolt_z, segments=6, detail=True)
        for side in (-1.0, 1.0):
            bx(builder, STEEL, (0.052, 0.060, 0.026), px, 0.128, side * 0.026,
               bevel=0.003, detail=True)
    # moulded D-section handrail + turned end caps
    run(builder, STEEL, HANDRAIL_PROFILE, length, 0.0, 1.060, 0.0)
    for x in (0.0, length):
        cyl_c(builder, STEEL, 0.024, 0.014, (x, 1.082, 0.0), rot=(0.0, 0.0, 90.0), segments=10,
              detail=True)
    builder.add_collision_box((length, 1.100, 0.130), (length * 0.5, 0.550, 0.0))
    return builder.finalize(
        lod1_begin=9.0, lod2_begin=20.0, pivot="segment_start",
        import_note="LOD0/1/2 auto-decimated; collision=2.00x1.10x0.13 m thin railing box "
                    "(centre y=0.55); authored glass balustrade: continuous shoe with lips and "
                    "covers, three posts on base plates with anchor bolts and clamp plates, "
                    "two glass infill panels (placeholder floor_marble_gray), D-section "
                    "handrail with turned end caps; glass_placeholder=true; pivot = segment "
                    "start on floor, +X = run direction.",
        extra={"glass_placeholder": True},
    )


# ---------------------------------------------------------------------------
# 2. railing_steel_01  (2.0 m, pivot = segment start on floor)
# ---------------------------------------------------------------------------


def build_railing_steel() -> dict:
    builder = AssetBuilder("railing_steel_01", "traffic", generator=__file__)
    length = 2.00
    for px in (0.0, 1.0, 2.0):
        bx(builder, STEEL, (0.046, 1.000, 0.046), px, 0.0, 0.0, bevel=0.004, segments=2)
        bx(builder, STEEL, (0.140, 0.014, 0.140), px, 0.0, 0.0, bevel=0.003, segments=2)
        bx(builder, STEEL, (0.058, 0.016, 0.058), px, 0.984, 0.0, bevel=0.003, detail=True)
        for bolt_z in (-0.052, 0.052):
            cyl_lo(builder, STEEL, 0.009, 0.014, px, 0.014, bolt_z, segments=6, detail=True)
    # D-section handrail on the posts; mid and bottom tube rails
    run(builder, STEEL, HANDRAIL_PROFILE, length, 0.0, 1.000, 0.0)
    tube(builder, STEEL, (0.0, 0.620, 0.0), (length, 0.620, 0.0), 0.014, segments=10)
    tube(builder, STEEL, (0.0, 0.160, 0.0), (length, 0.160, 0.0), 0.014, segments=10)
    for index in range(8):
        cyl_lo(builder, STEEL, 0.010, 0.460, 0.125 + index * 0.250, 0.160, 0.0, segments=8,
               detail=True)
    # end returns + rail end caps
    for x in (0.0, length):
        tube(builder, STEEL, (x, 0.620, 0.0), (x, 0.620, -0.080), 0.014, segments=8, detail=True)
        tube(builder, STEEL, (x, 0.160, 0.0), (x, 0.160, -0.080), 0.014, segments=8, detail=True)
        bx(builder, STEEL, (0.014, 0.044, 0.020), x, 1.000, 0.0, bevel=0.002, detail=True)
    builder.add_collision_box((length, 1.050, 0.120), (length * 0.5, 0.525, 0.0))
    return builder.finalize(
        lod1_begin=9.0, lod2_begin=20.0, pivot="segment_start",
        import_note="LOD0/1/2 auto-decimated; collision=2.00x1.05x0.12 m thin railing box "
                    "(centre y=0.525); authored steel railing: square posts with base plates/"
                    "anchor bolts/collars, D-section handrail with end caps, mid+bottom tube "
                    "rails, 8 round balusters, end returns; pivot = segment start on floor.",
    )


# ---------------------------------------------------------------------------
# 3. railing_stone_01  (2.0 m, pivot = segment start on floor)
# ---------------------------------------------------------------------------


def build_railing_stone() -> dict:
    builder = AssetBuilder("railing_stone_01", "traffic", generator=__file__)
    length = 2.00
    bx(builder, LIMESTONE, (length, 0.100, 0.280), length * 0.5, 0.0, 0.0, bevel=0.008, segments=2)
    for px in (0.0, length):
        bx(builder, SANDSTONE, (0.220, 0.140, 0.220), px, 0.100, 0.0, bevel=0.008, segments=2)
        bx(builder, SANDSTONE, (0.160, 0.620, 0.160), px, 0.240, 0.0, bevel=0.006, segments=2)
        bx(builder, SANDSTONE, (0.196, 0.050, 0.196), px, 0.860, 0.0, bevel=0.005, segments=2)
        bx(builder, SANDSTONE, (0.240, 0.060, 0.240), px, 0.910, 0.0, bevel=0.006, segments=2)
        lathe_lo(builder, SANDSTONE, BALL_FINIAL_PROFILE, px, 0.970, 0.0, segments=12)
        for face in (1.0, -1.0):
            bx(builder, SANDSTONE, (0.100, 0.300, 0.012), px, 0.400, face * 0.082,
               bevel=0.004, detail=True)
    # bottom rail, solid carved balustrade panel, recessed fields + rosettes
    bx(builder, LIMESTONE, (1.760, 0.080, 0.150), 1.0, 0.100, 0.0, bevel=0.006, segments=2)
    bx(builder, SANDSTONE, (1.760, 0.540, 0.110), 1.0, 0.180, 0.0, bevel=0.006, segments=2)
    for face in (1.0, -1.0):
        bx(builder, SANDSTONE, (1.540, 0.420, 0.020), 1.0, 0.240, face * 0.052,
           bevel=0.004, segments=2)
        cyl_c(builder, SANDSTONE, 0.075, 0.014, (1.0, 0.450, face * 0.062),
              rot=(90.0, 0.0, 0.0), segments=12, detail=True)
        cyl_c(builder, SANDSTONE, 0.040, 0.016, (1.0, 0.450, face * 0.066),
              rot=(90.0, 0.0, 0.0), segments=10, detail=True)
    run(builder, LIMESTONE, STONE_HANDRAIL_PROFILE, length, 0.0, 0.720, 0.0)
    builder.add_collision_box((length, 1.070, 0.300), (length * 0.5, 0.535, 0.0))
    return builder.finalize(
        lod1_begin=9.0, lod2_begin=20.0, pivot="segment_start",
        import_note="LOD0/1/2 auto-decimated; collision=2.00x1.07x0.30 m stone railing box "
                    "(centre y=0.535); authored stone balustrade: plinth, carved newels "
                    "(pedestal/shaft/neck/cap/turned ball) with recessed shaft panels, solid "
                    "carved panel with recessed fields + rosette discs, moulded stone handrail; "
                    "sandstone + limestone; pivot = segment start on floor.",
    )


# ---------------------------------------------------------------------------
# 4./5. stair flights (1.2 m wide, 10 risers x 0.12 = 1.2 m, run 2.8 m)
# ---------------------------------------------------------------------------

STEPS = 10
RISE = 0.12
TREAD = 0.28
WIDTH = 1.20
RUN = STEPS * TREAD          # 2.80
RISE_TOTAL = STEPS * RISE    # 1.20
SLOPE_DEG = math.degrees(math.atan2(RISE_TOTAL, RUN))


def _stair_collision(builder) -> None:
    """Three stepped boxes approximate the flight (asset capability only)."""
    builder.add_collision_box((0.94, 0.40, WIDTH), (0.470, 0.200, 0.0))
    builder.add_collision_box((0.93, 0.80, WIDTH), (1.395, 0.400, 0.0))
    builder.add_collision_box((0.94, 1.20, WIDTH), (2.330, 0.600, 0.0))


def build_stair_stone() -> dict:
    builder = AssetBuilder("stair_flight_stone_01", "traffic", generator=__file__)
    for index in range(STEPS):
        top = RISE * float(index + 1)
        x0 = TREAD * float(index)
        bx(builder, LIMESTONE, (TREAD, top, WIDTH), x0 + TREAD * 0.5, 0.0, 0.0,
           bevel=0.006, segments=1)
        bx(builder, LIMESTONE, (TREAD + 0.030, 0.040, WIDTH + 0.040),
           x0 + TREAD * 0.5 + 0.010, top - 0.005, 0.0, bevel=0.005, segments=2)
        for offset_x in (0.030, 0.120):
            bx(builder, GRANITE_DARK, (0.040, 0.006, WIDTH - 0.040), x0 + offset_x,
               top + 0.035, 0.0, bevel=0.002, detail=True)
        bx(builder, LIMESTONE, (0.016, RISE - 0.015, WIDTH - 0.030), x0 - 0.008,
           top - RISE + 0.005, 0.0, bevel=0.003, segments=1)
    # closed stone side stringers: trapezoid wall extruded along Z
    for side in (-1.0, 1.0):
        profile = [(0.0, 0.0), (RUN, 0.0), (RUN, RISE_TOTAL - 0.020), (0.0, 0.100)]
        mesh = extrude_profile(profile, 0.060)
        mesh.translated((0.0, 0.0, side * 0.600 if side > 0 else -0.660))
        builder.add(mesh, LIMESTONE)
    # top landing + granite nosing
    bx(builder, LIMESTONE, (0.600, 0.120, WIDTH), RUN + 0.300, 1.080, 0.0, bevel=0.006, segments=2)
    bx(builder, GRANITE_DARK, (0.100, 0.012, WIDTH + 0.040), RUN + 0.050, RISE_TOTAL - 0.010, 0.0,
       bevel=0.002, detail=True)
    _stair_collision(builder)
    return builder.finalize(
        lod1_begin=10.0, lod2_begin=22.0, pivot="first_tread_floor_center",
        import_note="LOD0/1/2 auto-decimated; collision=3 stepped boxes (approx. slope, asset "
                    "capability only); authored stone flight: 10 solid steps, 20 mm nosing "
                    "treads, paired granite anti-slip strips, recessed riser shadow lines, "
                    "closed stone side stringers, top landing + granite nosing; limestone + "
                    "dark granite; pivot = first tread front edge on floor, rises along +X.",
    )


def _sloped_plate(builder, material, x0, y0, x1, y1, thickness, depth, z, detail=False):
    """Steel plate following the stair slope between two points (above floor)."""
    length = math.hypot(x1 - x0, y1 - y0)
    angle = math.degrees(math.atan2(y1 - y0, x1 - x0))
    bxc(builder, material, (length + 0.020, depth, thickness),
        ((x0 + x1) * 0.5, (y0 + y1) * 0.5, z), (0.0, 0.0, angle), bevel=0.004, detail=detail)


def build_stair_wood() -> dict:
    builder = AssetBuilder("stair_flight_wood_01", "traffic", generator=__file__)
    for index in range(STEPS):
        top = RISE * float(index + 1)
        x0 = TREAD * float(index)
        bx(builder, WOOD_OAK, (TREAD + 0.030, 0.050, WIDTH + 0.020),
           x0 + TREAD * 0.5 + 0.010, top - 0.050, 0.0, bevel=0.006, segments=2)
        bx(builder, WOOD_OAK, (0.018, RISE - 0.010, WIDTH - 0.030), x0 - 0.019,
           top - RISE + 0.005, 0.0, bevel=0.003, segments=1)
        bx(builder, BRASS, (0.040, 0.010, WIDTH - 0.020), x0 + 0.030, top + 0.001, 0.0,
           bevel=0.002, detail=True)
        if index % 3 == 2:
            bx(builder, STEEL, (0.060, 0.140, WIDTH - 0.060), x0 + TREAD * 0.5, top - 0.190, 0.0,
               bevel=0.004, detail=True)
    # two segmented steel stringers (kept above the floor line)
    for side in (-1.0, 1.0):
        z = side * (WIDTH * 0.5 + 0.030)
        for k in range(3):
            x0 = 0.010 + 0.930 * k
            x1 = min(x0 + 0.930, RUN)
            y0 = 0.12 + (x0 / RUN) * (RISE_TOTAL - 0.12) - 0.040
            y1 = 0.12 + (x1 / RUN) * (RISE_TOTAL - 0.12) - 0.040
            _sloped_plate(builder, STEEL, x0, y0, x1, y1, 0.050, 0.160, z)
        for x in (0.020, RUN - 0.020):
            y = 0.12 + (x / RUN) * (RISE_TOTAL - 0.12) - 0.120
            bx(builder, STEEL, (0.140, 0.020, 0.100), x + 0.030, max(0.0, y), z,
               bevel=0.004, detail=True)
    # landing bearer + brass top nosing
    bx(builder, BRASS, (0.100, 0.012, WIDTH + 0.020), RUN + 0.050, RISE_TOTAL - 0.010, 0.0,
       bevel=0.002, detail=True)
    bx(builder, STEEL, (0.600, 0.080, WIDTH), RUN + 0.300, 1.120, 0.0, bevel=0.005, segments=2)
    _stair_collision(builder)
    return builder.finalize(
        lod1_begin=10.0, lod2_begin=22.0, pivot="first_tread_floor_center",
        import_note="LOD0/1/2 auto-decimated; collision=3 stepped boxes (approx. slope, asset "
                    "capability only); authored wood flight: 10 oak treads with nosing, "
                    "recessed oak risers, brass anti-slip nosings, steel support brackets, "
                    "segmented steel stringers (kept above the floor) with base plates, brass "
                    "top nosing + landing bearer; pivot = first tread front edge on floor, "
                    "rises along +X.",
    )


# ---------------------------------------------------------------------------
# 6. bridge_deck_steel_01  (2.4 m wide x 2.0 m segment, pivot = deck-top start)
# ---------------------------------------------------------------------------


def build_bridge_deck() -> dict:
    builder = AssetBuilder("bridge_deck_steel_01", "traffic", generator=__file__)
    length, width = 2.00, 2.40
    half = width * 0.5
    bx(builder, STEEL, (length, 0.050, width), length * 0.5, -0.050, 0.0, bevel=0.004, segments=2)
    for z in (-0.800, 0.000, 0.800):
        bx(builder, STEEL, (length - 0.040, 0.006, 0.090), length * 0.5, 0.001, z,
           bevel=0.002, detail=True)
    for side in (-1.0, 1.0):
        z = side * (half - 0.070)
        bx(builder, STEEL, (length, 0.020, 0.160), length * 0.5, -0.070, z, bevel=0.003, segments=2)
        bx(builder, STEEL, (length, 0.180, 0.022), length * 0.5, -0.250, z, bevel=0.002, segments=1)
        bx(builder, STEEL, (length, 0.020, 0.200), length * 0.5, -0.270, z, bevel=0.003, segments=2)
        # continuous railing base plate + bolt rows
        bx(builder, STEEL, (length, 0.018, 0.120), length * 0.5, 0.000, side * (half - 0.060),
           bevel=0.003, segments=2)
        for index in range(6):
            cyl_lo(builder, STEEL, 0.008, 0.026, 0.180 + index * 0.330, 0.018,
                   side * (half - 0.060), segments=6, detail=True)
    for index in range(5):
        bx(builder, STEEL, (0.050, 0.080, width - 0.160), 0.200 + index * 0.400, -0.130, 0.0,
           bevel=0.003, segments=1)
    # diagonal cross bracing between the edge beams
    for index in range(2):
        x0 = 0.200 + index * 0.800
        tube(builder, STEEL, (x0, -0.230, -half + 0.090), (x0 + 0.800, -0.230, half - 0.090),
             0.018, segments=6, detail=True)
        tube(builder, STEEL, (x0, -0.230, half - 0.090), (x0 + 0.800, -0.230, -half + 0.090),
             0.018, segments=6, detail=True)
    # end diaphragms, modular splice plates + bolts
    for x in (0.010, length - 0.010):
        bx(builder, STEEL, (0.020, 0.220, width - 0.020), x, -0.270, 0.0, bevel=0.003, segments=2)
    for x in (0.060, length - 0.060):
        for side in (-1.0, 1.0):
            bx(builder, STEEL, (0.100, 0.020, 0.320), x, -0.110, side * (half - 0.360),
               bevel=0.003)
            for bz in (-0.100, 0.100):
                cyl_lo(builder, STEEL, 0.010, 0.030, x, -0.090,
                       side * (half - 0.360) + bz, segments=6, detail=True)
    # fascia angles + bearing pads
    for side in (-1.0, 1.0):
        bx(builder, STEEL, (length, 0.110, 0.020), length * 0.5, -0.150, side * (half - 0.010),
           bevel=0.003, segments=2, detail=True)
        for x in (0.150, length - 0.150):
            bx(builder, STEEL, (0.220, 0.040, 0.300), x, -0.310, side * (half - 0.400),
               bevel=0.004, detail=True)
    builder.add_collision_box((length, 0.300, width), (length * 0.5, -0.150, 0.0))
    return builder.finalize(
        lod1_begin=12.0, lod2_begin=26.0, pivot="segment_start_deck_top",
        import_note="LOD0/1/2 auto-decimated; collision=2.00x0.30x2.40 m deck box "
                    "(centre y=-0.15); authored steel bridge segment: deck plate with chequer "
                    "strips, built-up edge I-beams (flange/web/flange), railing base plates "
                    "with bolt rows, transverse ribs, diagonal cross bracing, end diaphragms, "
                    "splice plates + bolts, fascia angles, bearing pads; pivot = segment start "
                    "on the deck top surface, +X = bridge axis, Z = deck width.",
    )


ASSETS = [
    build_railing_glass,
    build_railing_steel,
    build_railing_stone,
    build_stair_stone,
    build_stair_wood,
    build_bridge_deck,
]


def main() -> None:
    entries = [build() for build in ASSETS]
    print(f"[family] traffic assets written: {len(entries)}")


if __name__ == "__main__":
    main()