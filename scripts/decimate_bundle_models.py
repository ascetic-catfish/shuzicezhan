"""Decimate the exhibit GLBs in an exported bundle, keeping textures and the
up-axis marker intact.

The 25 museum scans carry 3.68 M triangles (6–29 万/件). That geometry, not the
textures, is what keeps the Web build around 30 fps: the texture pass already
brought 1789 MB of 4K maps down to 1536 px. This script reduces triangles per
model while leaving the rest of the glTF untouched.

Requires `fast-simplification` (trimesh delegates quadric decimation to it):

    pip install fast-simplification
    python scripts/decimate_bundle_models.py \
        --bundle data/exports/<id> --ratio 0.2 --min-faces 8000

Originals are backed up to `models_original/` (skip if it already exists), so
running it twice never compounds. Each output GLB keeps the source's
`asset.extras` (notably `up_axis_fixed`) because `attach_model()` relies on that
marker instead of guessing orientation from the bounding box.
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from optimize_bundle_media import read_glb, write_glb  # noqa: E402

try:
    import trimesh
except ImportError:  # pragma: no cover - reported to the user
    raise SystemExit("trimesh is not installed in this interpreter")

try:
    import fast_simplification  # noqa: F401
except ImportError:
    raise SystemExit(
        "fast-simplification is missing: run `pip install fast-simplification` "
        "first (trimesh uses it for quadric decimation)"
    )


def face_count(mesh) -> int:
    total = 0
    for geometry in mesh.geometry.values():
        faces = getattr(geometry, "faces", None)
        if faces is not None:
            total += len(faces)
    return total


def decimate(src: Path, dst: Path, ratio: float, min_faces: int) -> dict:
    scene = trimesh.load(src, force="scene")
    before = face_count(scene)
    after = 0
    for name, geometry in list(scene.geometry.items()):
        faces = getattr(geometry, "faces", None)
        if faces is None or len(faces) == 0:
            continue
        target = max(min_faces, int(len(faces) * ratio))
        if target >= len(faces):
            after += len(faces)
            continue
        try:
            simplified = geometry.simplify_quadric_decimation(face_count=target)
        except Exception as exc:  # noqa: BLE001
            print(f"  decimate failed for {name}: {exc}")
            after += len(faces)
            continue
        scene.geometry[name] = simplified
        after += len(simplified.faces)

    scene.export(dst)

    # Preserve asset.extras (up_axis_fixed and friends) from the source.
    src_doc, _ = read_glb(src)
    dst_doc, dst_bin = read_glb(dst)
    src_extras = (src_doc.get("asset") or {}).get("extras")
    if src_extras:
        dst_doc.setdefault("asset", {})["extras"] = src_extras
        write_glb(dst, dst_doc, dst_bin)
    return {
        "faces_before": before,
        "faces_after": after,
        "src_mb": round(src.stat().st_size / 1e6, 2),
        "dst_mb": round(dst.stat().st_size / 1e6, 2),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle", required=True, type=Path)
    parser.add_argument("--ratio", type=float, default=0.2)
    parser.add_argument("--min-faces", type=int, default=8000)
    parser.add_argument("--models-dir", default="models")
    args = parser.parse_args()

    models = args.bundle / args.models_dir
    if not models.is_dir():
        raise SystemExit(f"no models directory: {models}")
    backup = args.bundle / "models_original"
    if not backup.is_dir():
        raise SystemExit(
            f"missing {backup}; run optimize_bundle_models.py first so originals exist"
        )

    total_before = 0
    total_after = 0
    for glb in sorted(models.glob("*.glb")):
        original = backup / glb.name
        if not original.is_file():
            continue
        report = decimate(original, glb, args.ratio, args.min_faces)
        total_before += report["faces_before"]
        total_after += report["faces_after"]
        print(
            f"{glb.name[:20]:22s} {report['faces_before']:7d} -> {report['faces_after']:6d} faces  "
            f"{report['src_mb']:5.1f} -> {report['dst_mb']:5.1f} MB"
        )
    print(
        json.dumps(
            {
                "faces_before": total_before,
                "faces_after": total_after,
                "ratio": round(total_after / max(1, total_before), 3),
            },
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()