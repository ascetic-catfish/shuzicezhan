"""Rebuild a bundle's exhibit models: simplify with gltf-transform, then cap the
embedded textures. Called automatically by export_godot_bundle.py, and runnable
by hand for bundles exported before the pipeline existed.

    models/*.glb --simplify(gltf-transform)--> work/*.glb
                 --texture cap(Pillow)--------> models/*.glb

Originals are staged to `models_original/` on first run, so repeated exports
never compound the simplification.
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from optimize_bundle_media import rebuild  # noqa: E402

GLTF_CLI = Path(r"D:\szcz-godot\tools\gltf\node_modules\.bin\gltf-transform.cmd")


def stage_originals(bundle: Path, models_dir: str = "models") -> Path:
    """Keep a pristine copy of the exported models before simplifying.

    The copies live OUTSIDE the bundle (`data/exports/.originals/<id>/`): three
    hundred megabytes of untouched scans inside the published bundle would be
    served over HTTP and doubled the disk footprint for nothing.
    """
    originals = bundle.parent / ".originals" / bundle.name
    models = bundle / models_dir
    if originals.is_dir():
        return originals
    if not models.is_dir():
        raise SystemExit(f"no models directory: {models}")
    originals.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(models, originals)
    return originals


def run(
    bundle: Path,
    ratio: float = 0.2,
    max_side: int = 1536,
    quality: int = 90,
    models_dir: str = "models",
    verbose: bool = True,
) -> dict:
    """Simplify every exported GLB and cap its textures."""
    originals = stage_originals(bundle, models_dir)
    models = bundle / models_dir
    sources = sorted(originals.glob("*.glb"))
    if not sources:
        raise SystemExit("no source GLBs")
    if not GLTF_CLI.is_file():
        raise SystemExit(f"gltf-transform CLI missing at {GLTF_CLI}")

    total_before = 0.0
    total_after = 0.0
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        tmpdir = Path(tmp)
        for src in sources:
            simplified = tmpdir / src.name
            result = subprocess.run(
                [
                    str(GLTF_CLI),
                    "simplify",
                    str(src),
                    str(simplified),
                    "--ratio",
                    str(ratio),
                    "--error",
                    "0.001",
                ],
                capture_output=True,
                text=True,
                errors="replace",
            )
            if result.returncode != 0 or not simplified.is_file():
                failures.append(f"{src.name}: simplify failed ({result.stderr.strip()[:120]})")
                continue
            target = models / src.name
            report = rebuild(simplified, target, max_side, quality)
            total_before += report["src_mb"]
            total_after += report["dst_mb"]
            if verbose:
                print(
                    f"{src.name[:18]:20s} {report['src_mb']:6.1f} -> {report['dst_mb']:5.2f} MB "
                    f"tex={report['largest_texture']}"
                )
    return {
        "files": len(sources) - len(failures),
        "failed": len(failures),
        "src_mb": round(total_before, 1),
        "dst_mb": round(total_after, 1),
        "ratio": ratio,
        "max_side": max_side,
        "failures": failures,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle", required=True, type=Path)
    parser.add_argument("--ratio", type=float, default=0.2)
    parser.add_argument("--max", type=int, default=1536)
    parser.add_argument("--quality", type=int, default=90)
    parser.add_argument("--models-dir", default="models")
    args = parser.parse_args()

    summary = run(
        bundle=args.bundle,
        ratio=args.ratio,
        max_side=args.max,
        quality=args.quality,
        models_dir=args.models_dir,
    )
    print(json.dumps({k: v for k, v in summary.items() if k != "failures"}, ensure_ascii=False))
    for line in summary["failures"][:5]:
        print("FAIL", line)


if __name__ == "__main__":
    main()