#!/usr/bin/env python3
"""Fetch the CC0 PBR/HDRI set for the Gate 3 museum art pass.

All selected assets are published by Poly Haven under CC0 1.0. The script
downloads 1K/2K JPG maps and a 2K Radiance HDR, verifies them with Pillow and
writes a source manifest. It does not touch the Godot project or database.

Usage:
    python scripts/fetch_gate3_assets.py
"""
from __future__ import annotations

import hashlib
import json
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "godot" / "assets" / "gate3"
MATERIALS = OUT / "materials"
HDRI_DIR = OUT / "hdri"
MANIFEST = OUT / "ASSET_MANIFEST.json"
ASSET_PAGE = "https://polyhaven.com/a/{asset_id}"
LICENSE = "CC0-1.0"
LICENSE_URL = "https://polyhaven.com/license"

# short_id, Poly Haven asset id, resolution, intended use
TEXTURE_SETS = [
    ("wall_plaster", "white_stucco", "2k", "墙面与天花板：暖色石灰/灰泥"),
    ("floor_marble", "marble_01", "2k", "地面：暖色洞石/大理石大砖"),
    ("floor_parquet", "diagonal_parquet", "2k", "东西翼：斜纹实木拼花地面"),
    ("wood_walnut", "black_walnut_veneer_02", "2k", "木作：深胡桃木饰面、门套、框"),
    ("stone_limestone", "seaworn_sandstone_brick", "2k", "楼梯/台座/门套：浅色磨石石材"),
    ("metal_worn", "metal_plate_02", "1k", "黄铜/黑钢细节的粗糙度与法线基底"),
    ("leather_bench", "brown_leather", "1k", "长凳软包：棕色皮革"),
    ("velvet_runner", "velour_velvet", "1k", "回廊地毯/围栏绳：深红天鹅绒"),
    ("wool_acoustic", "poly_wool_herringbone", "1k", "特展厅吸音织物：灰羊毛"),
    ("paving_courtyard", "rectangular_paving", "1k", "室外前庭：暖色矩形石板"),
]
HDRI_ID = "kloppenheim_06_puresky"
HDRI_FILE = "kloppenheim_06_puresky_2k.hdr"

# The map subtypes exposed by the Poly Haven files API.
MAPS = {
    "albedo": "Diffuse",
    "normal": "nor_gl",
    "roughness": "Rough",
    "ao": "AO",
}
UA = {"User-Agent": "Mozilla/5.0 Gate3-asset-fetch/1.0"}


def get_json(url: str) -> dict:
    request = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.loads(response.read().decode("utf-8"))


def download(url: str, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and path.stat().st_size > 0:
        return
    request = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(request, timeout=180) as response:
        data = response.read()
    path.write_bytes(data)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def image_size(path: Path) -> tuple[int, int] | None:
    try:
        with Image.open(path) as image:
            image.verify()
        with Image.open(path) as image:
            return image.size
    except Exception as exc:  # noqa: BLE001 - report exact asset failure
        print(f"  !! cannot read {path.name}: {exc}")
        return None


def fetch_textures(all_assets: dict) -> list[dict]:
    entries: list[dict] = []
    for short_id, asset_id, resolution, usage in TEXTURE_SETS:
        print(f"=== {short_id} <- {asset_id} ({resolution}) ===")
        files = get_json(f"https://api.polyhaven.com/files/{asset_id}")
        meta = all_assets.get(asset_id, {})
        authors = ", ".join(str(a) for a in meta.get("authors", [])) or "Poly Haven contributors"
        target = MATERIALS / short_id
        target.mkdir(parents=True, exist_ok=True)
        maps: dict[str, dict] = {}
        for map_key, api_key in MAPS.items():
            map_info = files.get(api_key, {}).get(resolution, {})
            jpg = map_info.get("jpg", {}) if isinstance(map_info, dict) else {}
            url = jpg.get("url")
            if not url:
                print(f"  (no {api_key} JPG at {resolution})")
                continue
            local_name = f"{map_key}.jpg"
            path = target / local_name
            download(url, path)
            size = image_size(path)
            if size is None:
                continue
            item = {
                "path": str(path.relative_to(ROOT)).replace("\\", "/"),
                "download_url": url,
                "sha256": sha256(path),
                "bytes": path.stat().st_size,
                "width": size[0],
                "height": size[1],
            }
            maps[map_key] = item
            print(f"  {map_key:<10} {size[0]}x{size[1]} {path.stat().st_size/1024:.0f} KiB")
        entries.append({
            "asset_id": short_id,
            "polyhaven_id": asset_id,
            "usage": usage,
            "resolution": resolution,
            "source_page_url": ASSET_PAGE.format(asset_id=asset_id),
            "license": LICENSE,
            "license_url": LICENSE_URL,
            "author": authors,
            "downloaded_at": datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
            "maps": maps,
        })
    return entries


def fetch_hdri(all_assets: dict) -> dict:
    print(f"=== HDRI <- {HDRI_ID} (2k) ===")
    files = get_json(f"https://api.polyhaven.com/files/{HDRI_ID}")
    hdr_url = files["hdri"]["2k"]["hdr"]["url"]
    HDRI_DIR.mkdir(parents=True, exist_ok=True)
    target = HDRI_DIR / HDRI_FILE
    download(hdr_url, target)
    meta = all_assets.get(HDRI_ID, {})
    authors = ", ".join(str(a) for a in meta.get("authors", [])) or "Poly Haven contributors"
    print(f"  {target.name} {target.stat().st_size/1024/1024:.1f} MiB")
    return {
        "asset_id": "hdri_museum_courtyard",
        "polyhaven_id": HDRI_ID,
        "usage": "WorldEnvironment 天空/环境反射；暖色黄昏纯天空",
        "resolution": "2k",
        "file": str(target.relative_to(ROOT)).replace("\\", "/"),
        "download_url": hdr_url,
        "sha256": sha256(target),
        "bytes": target.stat().st_size,
        "source_page_url": ASSET_PAGE.format(asset_id=HDRI_ID),
        "license": LICENSE,
        "license_url": LICENSE_URL,
        "author": authors,
        "downloaded_at": datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
    }


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    MATERIALS.mkdir(parents=True, exist_ok=True)
    textures_catalog = get_json("https://api.polyhaven.com/assets?t=textures")
    hdri_catalog = get_json("https://api.polyhaven.com/assets?t=hdris")
    texture_entries = fetch_textures(textures_catalog)
    hdri_entry = fetch_hdri(hdri_catalog)
    manifest = {
        "schema": "gate3-asset-manifest/1",
        "generated_at": datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "source": "Poly Haven",
        "license": LICENSE,
        "license_url": LICENSE_URL,
        "materials": texture_entries,
        "hdri": hdri_entry,
        "notes": [
            "PBR maps are downloaded as JPG at 1K or 2K, no repacking/resampling.",
            "Godot imports the files under res://assets/gate3; the ledger records each map and hash.",
            "Metal albedo is intentionally used only as a subtle detail map; the museum brass uses color tinting plus this roughness/normal set.",
        ],
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (OUT / "README.md").write_text(
        "# Gate 3 外部资产\n\n"
        "本目录的 PBR 贴图与 HDRI 均来自 [Poly Haven](https://polyhaven.com/)，"
        "授权为 [CC0 1.0](https://polyhaven.com/license)。逐文件来源、作者、"
        "分辨率、字节数和 SHA256 见 `ASSET_MANIFEST.json`。\n\n"
        "贴图按 `materials/<用途>/albedo.jpg|normal.jpg|roughness.jpg|ao.jpg` 组织；"
        "HDRI 为 `hdri/evening_museum_courtyard_2k.hdr`。Godot 使用 triplanar "
        "世界空间采样保持墙面/地面 texel density。\n",
        encoding="utf-8",
    )
    total = sum(
        sum(int(m["bytes"]) for m in entry["maps"].values())
        for entry in texture_entries
    ) + int(hdri_entry["bytes"])
    print(f"\nDONE total={total/1024/1024:.1f} MiB manifest={MANIFEST}")


if __name__ == "__main__":
    main()
