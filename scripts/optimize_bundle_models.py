"""Downscale every GLB texture inside an exported bundle, in place.

    python scripts/optimize_bundle_models.py --bundle data/exports/<id> --max 1536

Originals are copied to `models_original/` once (skipped if present), so the
optimization is repeatable and reversible. Files already at or below the limit
are left untouched.
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from optimize_bundle_media import rebuild  # noqa: E402


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle", required=True, type=Path)
    parser.add_argument("--max", type=int, default=1536)
    parser.add_argument("--quality", type=int, default=90)
    parser.add_argument("--models-dir", default="models")
    args = parser.parse_args()

    models = args.bundle / args.models_dir
    if not models.is_dir():
        raise SystemExit(f"no models directory: {models}")
    backup = args.bundle / "models_original"
    backup.mkdir(exist_ok=True)

    total_src = 0
    total_dst = 0
    rows = []
    for glb in sorted(models.glob("*.glb")):
        original = backup / glb.name
        if not original.is_file():
            shutil.copyfile(glb, original)
        src = original
        report = rebuild(src, glb, args.max, args.quality)
        total_src += report["src_mb"]
        total_dst += report["dst_mb"]
        rows.append((glb.name, report["src_mb"], report["dst_mb"], report["largest_texture"]))
        print(
            f"{glb.name[:28]:30s} {report['src_mb']:6.2f} -> {report['dst_mb']:6.2f} MB  "
            f"tex={report['largest_texture']}"
        )
    print(
        json.dumps(
            {
                "files": len(rows),
                "src_mb": round(total_src, 1),
                "dst_mb": round(total_dst, 1),
                "max_side": args.max,
            },
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()