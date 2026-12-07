"""Self test for scripts/gate9/assetlib.py (bench prototype).

Run: .venv\\Scripts\\python.exe scripts\\gate9\\selftest_assetlib.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from assetlib import AssetBuilder, box, cylinder, tube_between  # noqa: E402

WOOD = "wood_walnut_veneer"
METAL = "metal_steel_blackened"


def build_bench() -> None:
    builder = AssetBuilder("bench_selftest_01", "furniture", generator=__file__)
    # seat slats
    for index in range(3):
        builder.add(box((1.8, 0.045, 0.13), (0.0, 0.44, -0.14 + index * 0.14), bevel=0.008), WOOD)
    # apron
    builder.add(box((1.7, 0.09, 0.34), (0.0, 0.33, 0.0), bevel=0.006), WOOD)
    # legs with a slight taper
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            builder.add(cylinder(0.034, 0.32, (sx * 0.76, 0.0, sz * 0.21), segments=12, radius_top=0.026), METAL)
    # stretchers
    for sz in (-1.0, 1.0):
        builder.add(box((1.52, 0.04, 0.04), (0.0, 0.12, sz * 0.21), bevel=0.004), METAL)
    builder.add_collision_box((1.8, 0.5, 0.55), (0.0, 0.25, 0.0))
    builder.finalize(lod1_begin=6.0, lod2_begin=14.0, pivot="floor_center", import_note="selftest")
    # kid-safe: triangle ceiling
    print("[selftest] done")


if __name__ == "__main__":
    build_bench()