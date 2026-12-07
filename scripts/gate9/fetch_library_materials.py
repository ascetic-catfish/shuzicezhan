#!/usr/bin/env python3
"""Gate 9 shared PBR material library fetcher (ambientCG, CC0).

Downloads 1K-JPG PBR material sets from ambientCG and stores them under
``godot/assets/library/materials/<set_id>/`` as four maps::

    albedo.jpg   normal.jpg   roughness.jpg   ao.jpg

plus ``godot/assets/library/materials/manifest.json``. Every material is
runtime-loadable from the Godot project root: manifest ``maps.*.path`` values are
``res://assets/library/materials/<set_id>/<file>``.

The script is re-runnable:
* ``status == "ok"`` sets with matching SHA256 files are skipped unless --force;
* skipped entries are refreshed against the current LIBRARY definition
  (texel density, runtime metallic/roughness, map paths) without re-downloading;
* failed candidates fall through to the next candidate asset, and a set that
  cannot source all four maps is recorded as ``status: "missing"`` (never faked).

Requires only the Python standard library, ``httpx`` and Pillow (image decoding
validation). Godot is not invoked; the 1K JPEG bytes are copied verbatim out of
the ambientCG zip — no resampling, no re-encoding.

Usage::

    python scripts/gate9/fetch_library_materials.py --only wall_plaster_warm,floor_oak_herringbone
    python scripts/gate9/fetch_library_materials.py
    python scripts/gate9/fetch_library_materials.py --verify-only

ambientCG: https://ambientcg.com — all assets are CC0-1.0 (public domain).
"""

from __future__ import annotations

import argparse
import datetime as _dt
import hashlib
import io
import json
import os
import shutil
import sys
import tempfile
import time
import zipfile

import httpx

try:
    from PIL import Image
except ImportError:  # pragma: no cover - Pillow is present in the project venv
    Image = None

API_URL = "https://ambientcg.com/api/v2/full_json"
ASSET_PAGE_URL = "https://ambientcg.com/a/{asset_id}"
DOWNLOAD_URL = "https://ambientcg.com/get?file={asset_id}_1K-JPG.zip"
LICENSE = "CC0-1.0"
USER_AGENT = "gate9-material-fetcher/1.0 (gdk museum project; CC0 ambientCG library)"
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TARGET_ROOT = os.path.join(REPO_ROOT, "godot", "assets", "library", "materials")
RES_ROOT = "res://assets/library/materials"
MANIFEST_PATH = os.path.join(TARGET_ROOT, "manifest.json")
MANIFEST_SCHEMA = "gate9-material-library/1"
MAP_NAMES = ("albedo", "normal", "roughness", "ao")
DOWNLOAD_ATTEMPTS = 3  # first try + 2 retries
HTTP_TIMEOUT = httpx.Timeout(30.0, read=240.0, write=60.0)
MIN_TEXEL_DENSITY = 512.0
MAX_TEXEL_DENSITY = 1024.0

# ---------------------------------------------------------------------------
# Library definition.
#
# ``candidates`` is ordered: the first ambientCG asset that provides a 1K-JPG
# zip with all four maps (Color / NormalGL / Roughness / AmbientOcclusion) wins.
# ``world_repeat_m`` is kept inside 1.0-2.0 m so 1024 px maps land at
# 512-1024 px/m texel density (Lead's Gate 9 acceptance range).
# ``approx`` flags a closest-match substitution when ambientCG has no exact CC0
# equivalent; the reason is copied into the manifest.
# ---------------------------------------------------------------------------
LIBRARY = [
    {
        "set_id": "wall_plaster_warm",
        "tags": ["wall", "plaster", "painted", "warm", "interior", "matte"],
        "world_repeat_m": 2.0,
        "metallic": 0.0,
        "roughness": 0.90,
        "candidates": ["PaintedPlaster018", "PaintedPlaster004", "Plaster002"],
        "approx": "ambientCG 无“暖色抹灰”专用套；用暖米色涂刷抹灰近似（可后续 tint）。",
    },
    {
        "set_id": "wall_plaster_cool",
        "tags": ["wall", "plaster", "painted", "cool", "interior", "matte"],
        "world_repeat_m": 2.0,
        "metallic": 0.0,
        "roughness": 0.92,
        "candidates": ["Concrete025", "Plaster001", "Concrete030"],
        "approx": "ambientCG 无“冷色抹灰”专用套；用冷灰细混凝土/中性抹灰近似（偏冷白）。",
    },
    {
        "set_id": "wall_limestone_ashlar",
        "tags": ["wall", "limestone", "ashlar", "masonry", "stone", "exterior"],
        "world_repeat_m": 2.0,
        "metallic": 0.0,
        "roughness": 0.82,
        "candidates": ["Bricks083", "Bricks008", "Bricks066", "Tiles143"],
        "approx": "ambientCG 无 limestone ashlar 墙面专用套；用暖色/中性砂岩砌块（Bricks 族）近似方整石砌墙，实际资产见 ambientcg.asset_id。",
    },
    {
        "set_id": "wall_brick_red",
        "tags": ["wall", "brick", "red", "masonry", "exterior", "campus", "chinese"],
        "world_repeat_m": 1.8,
        "metallic": 0.0,
        "roughness": 0.86,
        "candidates": ["Bricks051", "Bricks092", "Bricks059", "Bricks085"],
        "approx": None,
    },
    {
        "set_id": "wall_brick_gray",
        "tags": ["wall", "brick", "gray", "masonry", "exterior", "tech", "modern"],
        "world_repeat_m": 1.8,
        "metallic": 0.0,
        "roughness": 0.88,
        "candidates": ["Bricks060", "Bricks066", "Bricks038", "Bricks019"],
        "approx": None,
    },
    {
        "set_id": "wall_concrete_board",
        "tags": ["wall", "concrete", "board", "formwork", "panel", "modern", "tech"],
        "world_repeat_m": 2.0,
        "metallic": 0.0,
        "roughness": 0.84,
        "candidates": ["Concrete042A", "Concrete046", "Concrete034", "Concrete030"],
        "approx": "ambientCG 无带模板板缝的混凝土板套；用平滑浇筑混凝土近似（板缝需 shader/几何补）。",
    },
    {
        "set_id": "wall_terrazzo_white",
        "tags": ["wall", "terrazzo", "white", "polished", "gallery", "modern", "approx"],
        "world_repeat_m": 1.6,
        "metallic": 0.0,
        "roughness": 0.52,
        "candidates": ["Tiles110", "Tiles105"],
        "approx": "ambientCG 的 Terrazzo 族与白色瓷砖套 1K-JPG 基本不含 AO；用含 AO 的米色水磨石地砖 Tiles110 近似白色水磨石（白色可由 tint 提亮）。",
    },
    {
        "set_id": "floor_marble_warm",
        "tags": ["floor", "marble", "warm", "beige", "polished", "museum", "gallery", "approx"],
        "world_repeat_m": 1.8,
        "metallic": 0.0,
        "roughness": 0.46,
        "candidates": ["Marble014", "Marble015", "Travertine009", "Marble020"],
        "approx": "ambientCG Marble 族 1K-JPG 不含 AO；优先取含 AO 的暖米色洞石/大理石近似（实际资产见 ambientcg.asset_id）。",
    },
    {
        "set_id": "floor_marble_gray",
        "tags": ["floor", "marble", "gray", "polished", "gallery", "modern", "approx"],
        "world_repeat_m": 1.8,
        "metallic": 0.0,
        "roughness": 0.46,
        "candidates": ["Travertine002", "Travertine005", "Travertine001"],
        "approx": "ambientCG Marble 族 1K-JPG 不含 AO；用含 AO 的冷灰洞石 Travertine002 近似灰色大理石。",
    },
    {
        "set_id": "floor_granite_dark",
        "tags": ["floor", "granite", "dark", "polished", "museum", "modern", "approx"],
        "world_repeat_m": 1.8,
        "metallic": 0.0,
        "roughness": 0.50,
        "candidates": ["Tiles093", "PavingStones127"],
        "approx": "ambientCG Granite/Marble 族 1K-JPG 不含 AO；用含 AO 的深色旧石板 Tiles093 近似深色花岗岩地面。",
    },
    {
        "set_id": "floor_parquet_walnut",
        "tags": ["floor", "parquet", "walnut", "dark", "wood", "museum", "chinese"],
        "world_repeat_m": 2.0,
        "metallic": 0.0,
        "roughness": 0.58,
        "runtime_hint": "wood",
        "candidates": ["WoodFloor005", "WoodFloor008", "WoodFloor025", "WoodFloor011"],
        "approx": None,
    },
    {
        "set_id": "floor_oak_herringbone",
        "tags": ["floor", "oak", "herringbone", "parquet", "light", "gallery", "modern"],
        "world_repeat_m": 2.0,
        "metallic": 0.0,
        "roughness": 0.60,
        "runtime_hint": "wood",
        "candidates": ["WoodFloor036", "WoodFloor034", "WoodFloor037", "WoodFloor035"],
        "approx": None,
    },
    {
        "set_id": "floor_terrazzo_speckle",
        "tags": ["floor", "terrazzo", "speckle", "colorful", "campus", "modern", "approx"],
        "world_repeat_m": 1.6,
        "metallic": 0.0,
        "roughness": 0.54,
        "candidates": ["Rocks022", "Rocks006"],
        "approx": "ambientCG 彩色水磨石族 1K-JPG 不含 AO；用含 AO 的骨料/碎石面 Rocks022 近似水磨石斑点地面，彩色骨料需 shader tint 补。",
    },
    {
        "set_id": "floor_stone_paving",
        "tags": ["floor", "stone", "paving", "blocks", "exterior", "campus", "chinese"],
        "world_repeat_m": 2.0,
        "metallic": 0.0,
        "roughness": 0.84,
        "candidates": ["PavingStones125A", "PavingStones127", "PavingStones136", "PavingStones111"],
        "approx": None,
    },
    {
        "set_id": "roof_clay_tile",
        "tags": ["roof", "clay", "tile", "terracotta", "exterior", "chinese", "campus"],
        "world_repeat_m": 1.2,
        "metallic": 0.0,
        "roughness": 0.78,
        "candidates": ["RoofingTiles012A", "RoofingTiles014A", "RoofingTiles011A"],
        "approx": None,
    },
    {
        "set_id": "roof_slate_tile",
        "tags": ["roof", "slate", "tile", "dark", "exterior", "gallery", "modern"],
        "world_repeat_m": 1.2,
        "metallic": 0.0,
        "roughness": 0.72,
        "candidates": ["RoofingTiles003", "RoofingTiles001", "RoofingTiles009", "RoofingTiles002"],
        "approx": None,
    },
    {
        "set_id": "wood_walnut_veneer",
        "tags": ["wood", "walnut", "veneer", "furniture", "dark", "interior", "approx"],
        "world_repeat_m": 1.2,
        "metallic": 0.0,
        "roughness": 0.52,
        "runtime_hint": "wood",
        "candidates": ["WoodFloor011", "WoodFloor052"],
        "approx": "ambientCG 实木/饰面族 Wood 1K-JPG 不含 AO；用含 AO 的深胡桃色木地板 WoodFloor011 近似胡桃木饰面（板缝可忽略/由几何遮蔽）。",
    },
    {
        "set_id": "wood_oak_plank",
        "tags": ["wood", "oak", "plank", "light", "interior", "campus", "modern"],
        "world_repeat_m": 1.8,
        "metallic": 0.0,
        "roughness": 0.62,
        "runtime_hint": "wood",
        "candidates": ["Wood021", "Wood068", "Wood061", "Wood047"],
        "approx": None,
    },
    {
        "set_id": "wood_teak_slat",
        "tags": ["wood", "teak", "slat", "golden", "exterior", "modern", "tech"],
        "world_repeat_m": 1.2,
        "metallic": 0.0,
        "roughness": 0.58,
        "runtime_hint": "wood",
        "candidates": ["Planks021", "Wood052", "Wood023", "WoodSiding009"],
        "approx": "ambientCG 无“柚木条板/格栅”套；用暖黄色木板条（Planks021）近似，板条细分需几何补。",
    },
    {
        "set_id": "metal_brass_brushed",
        "tags": ["metal", "brass", "brushed", "warm", "fixture", "detail", "approx"],
        "world_repeat_m": 1.0,
        "metallic": 1.0,
        "roughness": 0.45,
        "runtime_hint": "metal",
        "candidates": ["CorrugatedSteel004", "Foil002", "Foil001"],
        "approx": "ambientCG 的金属族 1K-JPG 基本不含 AO（brass 专用套也不存在）；改用含 AO 的暖金色金属板 CorrugatedSteel004 近似拉丝黄铜，"
                  "波纹/拉丝方向需 shader 法线与 tint 弱化。",
    },
    {
        "set_id": "metal_steel_blackened",
        "tags": ["metal", "steel", "blackened", "dark", "fixture", "structure", "tech", "modern", "approx"],
        "world_repeat_m": 1.0,
        "metallic": 1.0,
        "roughness": 0.50,
        "runtime_hint": "metal",
        "candidates": ["CorrugatedSteel005", "Foil001", "CorrugatedSteel003"],
        "approx": "ambientCG 发黑钢专用套不含 AO；用含 AO 的中性灰钢板 CorrugatedSteel005 近似发黑钢，暗色由 shader tint/roughness 压暗。",
    },
    {
        "set_id": "metal_cast_iron",
        "tags": ["metal", "cast_iron", "iron", "dark", "detail", "museum", "approx"],
        "world_repeat_m": 1.0,
        "metallic": 1.0,
        "roughness": 0.66,
        "runtime_hint": "metal",
        "candidates": ["Rust001", "Grate001", "CorrugatedSteel009"],
        "approx": "ambientCG 铸铁专用套不含 AO；用含 AO 的深色铸铁/格栅金属面近似（实际资产见 ambientcg.asset_id），铸件粗糙度/颜色接近。",
    },
    {
        "set_id": "fabric_velvet_red",
        "tags": ["fabric", "velvet", "red", "textile", "chinese", "campus"],
        "world_repeat_m": 1.0,
        "metallic": 0.0,
        "roughness": 0.86,
        "runtime_hint": "fabric",
        "candidates": ["Fabric026", "Carpet015", "Fabric016"],
        "approx": "ambientCG 无 velvet 套且 Fabric 族多数不含 AO；用含 AO 的红色绒毯/织物近似丝绒（实际资产见 ambientcg.asset_id），绒面反光需 shader 补。",
    },
    {
        "set_id": "fabric_wool_herringbone",
        "tags": ["fabric", "wool", "herringbone", "textile", "acoustic", "museum", "campus"],
        "world_repeat_m": 1.0,
        "metallic": 0.0,
        "roughness": 0.94,
        "runtime_hint": "fabric",
        "candidates": ["Fabric019", "Fabric031", "Fabric032", "Fabric045"],
        "approx": "ambientCG 无 herringbone 毛料套；用含 AO 的羊毛/粗织物近似（实际资产见 ambientcg.asset_id），人字纹需 shader 补。",
    },
    {
        "set_id": "fabric_leather_brown",
        "tags": ["fabric", "leather", "brown", "seat", "furniture", "museum", "approx"],
        "world_repeat_m": 1.0,
        "metallic": 0.0,
        "roughness": 0.56,
        "runtime_hint": "fabric",
        "candidates": ["Fabric053", "Fabric009", "Cork001"],
        "approx": "ambientCG Leather 族 1K-JPG 均不含 AO；用含 AO 的棕色粗织物 Fabric053 近似棕色皮革，皮革颗粒/高光需 shader 补。",
    },
    {
        "set_id": "stone_sandstone_carved",
        "tags": ["stone", "sandstone", "carved", "relief", "exterior", "chinese", "campus"],
        "world_repeat_m": 1.4,
        "metallic": 0.0,
        "roughness": 0.86,
        "candidates": ["Rocks025", "Rocks004", "Rock051", "Rock018"],
        "approx": "ambientCG 无“雕刻砂岩浮雕”套；用中世纪石墙凿面（Rocks025）近似雕刻面，具体浮雕轮廓需几何补。",
    },
]

MAP_SUFFIXES = {
    "albedo": ("_color",),
    "normal": ("_normalgl",),
    "roughness": ("_roughness",),
    "ao": ("_ambientocclusion", "_ao"),
}


def log(message: str) -> None:
    print(message, flush=True)


def utc_now() -> str:
    return _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def texel_density(world_repeat_m: float) -> float:
    return round(1024.0 / float(world_repeat_m), 1)


def res_path(set_id: str, file_name: str) -> str:
    return "%s/%s/%s" % (RES_ROOT, set_id, file_name)


def load_manifest() -> dict:
    if not os.path.exists(MANIFEST_PATH):
        return {"schema": MANIFEST_SCHEMA, "sets": []}
    try:
        with open(MANIFEST_PATH, encoding="utf-8") as fh:
            data = json.load(fh)
        if not isinstance(data, dict) or not isinstance(data.get("sets"), list):
            raise ValueError("unexpected manifest shape")
        return data
    except (OSError, ValueError) as exc:
        log("[warn] manifest unreadable (%s); starting a fresh one" % exc)
        return {"schema": MANIFEST_SCHEMA, "sets": []}


def _manifest_totals(sets: list) -> dict:
    ok = [s for s in sets if s.get("status") == "ok"]
    missing = [s["set_id"] for s in sets if s.get("status") != "ok"]
    total_bytes = 0
    map_count = 0
    for entry in ok:
        for map_info in (entry.get("maps") or {}).values():
            total_bytes += int(map_info.get("bytes", 0))
            map_count += 1
    return {
        "sets_total": len(sets),
        "sets_ok": len(ok),
        "sets_missing": len(missing),
        "missing": missing,
        "maps_total": map_count,
        "map_bytes_total": total_bytes,
        "texel_density_px_per_m_min": MIN_TEXEL_DENSITY,
        "texel_density_px_per_m_max": MAX_TEXEL_DENSITY,
    }


def write_manifest(manifest: dict) -> None:
    os.makedirs(TARGET_ROOT, exist_ok=True)
    payload = dict(manifest)
    payload["schema"] = MANIFEST_SCHEMA
    payload["generated_at_utc"] = utc_now()
    payload["source"] = "ambientCG (https://ambientcg.com)"
    payload["license"] = LICENSE
    payload["resolution"] = "1K (1024x1024 JPEG)"
    payload["base_path"] = "godot/assets/library/materials"
    payload["res_root"] = RES_ROOT
    payload["sets"] = payload["sets"]
    payload["totals"] = _manifest_totals(payload["sets"])
    tmp_path = MANIFEST_PATH + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, ensure_ascii=False, indent=2, sort_keys=False)
        fh.write("\n")
    os.replace(tmp_path, MANIFEST_PATH)


def find_set(manifest: dict, set_id: str) -> dict | None:
    for entry in manifest["sets"]:
        if entry.get("set_id") == set_id:
            return entry
    return None


def _map_disk_path(set_id: str, map_name: str) -> str:
    return os.path.join(TARGET_ROOT, set_id, map_name + ".jpg")


def existing_ok(set_spec: dict, entry: dict | None) -> bool:
    if not entry or entry.get("status") != "ok":
        return False
    asset_id = (entry.get("ambientcg") or {}).get("asset_id")
    if asset_id not in set_spec["candidates"]:
        return False
    maps = entry.get("maps") or {}
    for name in MAP_NAMES:
        info = maps.get(name) or {}
        path = _map_disk_path(set_spec["set_id"], name)
        if not os.path.isfile(path):
            return False
        if info.get("sha256") != sha256_file(path):
            return False
    return True


def build_maps_entry(set_id: str, maps: dict) -> dict:
    """Normalises a maps dict to disk files + runtime res:// paths."""
    result = {}
    for name in MAP_NAMES:
        info = dict(maps.get(name) or {})
        file_name = name + ".jpg"
        info["file"] = file_name
        info["path"] = res_path(set_id, file_name)
        info.pop("disk_path", None)
        result[name] = info
    return result


def refresh_entry(set_spec: dict, entry: dict) -> dict:
    """Re-applies LIBRARY metadata (repeat/texel/runtime params/paths) to an ok entry."""
    set_id = set_spec["set_id"]
    maps = build_maps_entry(set_id, entry.get("maps") or {})
    for name in MAP_NAMES:
        disk = _map_disk_path(set_id, name)
        if not os.path.isfile(disk):
            raise RuntimeError("missing %s map on disk: %s" % (name, disk))
        info = maps[name]
        if Image is not None:
            try:
                with Image.open(disk) as image:
                    info["width"], info["height"] = image.size
                    info["mode"] = image.mode
            except Exception as exc:  # noqa: BLE001
                raise RuntimeError("PIL cannot decode %s: %s" % (disk, exc))
        info["bytes"] = os.path.getsize(disk)
        info["sha256"] = sha256_file(disk)
    refreshed = dict(entry)
    refreshed["maps"] = maps
    refreshed["map_bytes_total"] = sum(int(m["bytes"]) for m in maps.values())
    refreshed["world_repeat_m"] = float(set_spec["world_repeat_m"])
    refreshed["texel_density_px_per_m"] = texel_density(set_spec["world_repeat_m"])
    refreshed["metallic"] = float(set_spec.get("metallic", 0.0))
    refreshed["roughness"] = float(set_spec.get("roughness", 0.75))
    if set_spec.get("runtime_hint"):
        refreshed["runtime_hint"] = set_spec["runtime_hint"]
    else:
        refreshed.pop("runtime_hint", None)
    refreshed["semantic_tags"] = list(set_spec["tags"])
    refreshed["approx"] = set_spec.get("approx") is not None
    refreshed["approx_reason"] = set_spec.get("approx")
    return refreshed


def fetch_asset_meta(client: httpx.Client, asset_id: str) -> dict:
    response = client.get(
        API_URL,
        params={"id": asset_id, "include": "downloadData"},
        headers={"User-Agent": USER_AGENT},
    )
    response.raise_for_status()
    payload = response.json()
    for asset in payload.get("foundAssets") or []:
        if asset.get("assetId") == asset_id:
            return asset
    raise RuntimeError("ambientCG API returned no asset for %s" % asset_id)


def one_k_zip_info(asset: dict) -> dict:
    folders = asset.get("downloadFolders") or {}
    default = folders.get("default") or {}
    categories = default.get("downloadFiletypeCategories") or {}
    zips = (categories.get("zip") or {}).get("downloads") or []
    for item in zips:
        if str(item.get("attribute", "")).upper() == "1K-JPG":
            return item
    raise RuntimeError("asset %s has no 1K-JPG zip" % asset.get("assetId"))


def download_zip(client: httpx.Client, asset_id: str, url: str, dest: str) -> int:
    last_error = ""
    for attempt in range(1, DOWNLOAD_ATTEMPTS + 1):
        try:
            with client.stream("GET", url, headers={"User-Agent": USER_AGENT}) as response:
                response.raise_for_status()
                written = 0
                with open(dest, "wb") as fh:
                    for chunk in response.iter_bytes(256 * 1024):
                        if not chunk:
                            continue
                        fh.write(chunk)
                        written += len(chunk)
            if written < 4096:
                raise RuntimeError("downloaded zip is too small (%d bytes)" % written)
            with zipfile.ZipFile(dest) as archive:
                bad = archive.testzip()
                if bad is not None:
                    raise RuntimeError("corrupt zip member: %s" % bad)
            return written
        except Exception as exc:  # noqa: BLE001 - network/zip errors are retryable here
            last_error = str(exc)
            if attempt < DOWNLOAD_ATTEMPTS:
                wait = 2 if attempt == 1 else 5
                log("[retry] %s attempt %d/%d failed: %s (retrying in %ss)" % (
                    asset_id, attempt, DOWNLOAD_ATTEMPTS, last_error, wait))
                time.sleep(wait)
    raise RuntimeError("download failed after %d attempts: %s" % (DOWNLOAD_ATTEMPTS, last_error))


def classify_member(name: str) -> str | None:
    base = os.path.basename(name).lower()
    for map_name, suffixes in MAP_SUFFIXES.items():
        for suffix in suffixes:
            if suffix in base and base.endswith(".jpg"):
                return map_name
    return None


def extract_maps(archive_path: str, asset_id: str, set_id: str, out_dir: str) -> dict:
    """Copies the four JPEG maps verbatim out of the ambientCG zip into out_dir."""
    found: dict[str, tuple[str, bytes]] = {}
    with zipfile.ZipFile(archive_path) as archive:
        for info in archive.infolist():
            if info.is_dir():
                continue
            map_name = classify_member(info.filename)
            if map_name is None or map_name in found:
                continue
            found[map_name] = (info.filename, archive.read(info))
    missing = [name for name in MAP_NAMES if name not in found]
    if missing:
        raise RuntimeError("zip for %s lacks maps: %s" % (asset_id, ",".join(missing)))
    os.makedirs(out_dir, exist_ok=True)
    maps: dict[str, dict] = {}
    for name in MAP_NAMES:
        source_name, data = found[name]
        if Image is None:
            width = height = 0
            mode = ""
        else:
            try:
                with Image.open(io.BytesIO(data)) as image:
                    image.verify()
                with Image.open(io.BytesIO(data)) as image:
                    width, height = image.size
                    mode = image.mode
            except Exception as exc:  # noqa: BLE001
                raise RuntimeError("PIL cannot decode %s map (%s): %s" % (name, source_name, exc))
            if width != 1024 or height != 1024:
                raise RuntimeError("expected 1024x1024 %s map, got %dx%d" % (name, width, height))
        target = os.path.join(out_dir, name + ".jpg")
        with open(target, "wb") as fh:
            fh.write(data)
        maps[name] = {
            "file": name + ".jpg",
            "path": res_path(set_id, name + ".jpg"),
            "source_file": source_name,
            "bytes": len(data),
            "sha256": sha256_bytes(data),
            "width": width,
            "height": height,
            "mode": mode,
        }
    return maps


def fetch_set(client: httpx.Client, set_spec: dict, verbose: bool) -> dict:
    set_id = set_spec["set_id"]
    errors: list[str] = []
    for asset_id in set_spec["candidates"]:
        temp_zip = os.path.join(tempfile.gettempdir(), "gate9_%s.zip" % asset_id)
        stage_dir = os.path.join(TARGET_ROOT, set_id + ".__fetch__")
        final_dir = os.path.join(TARGET_ROOT, set_id)
        try:
            if verbose:
                log("  · trying %s" % asset_id)
            asset = fetch_asset_meta(client, asset_id)
            zip_info = one_k_zip_info(asset)
            url = str(zip_info.get("downloadLink") or zip_info.get("fullDownloadPath")
                      or DOWNLOAD_URL.format(asset_id=asset_id))
            zip_bytes = download_zip(client, asset_id, url, temp_zip)
            if os.path.isdir(stage_dir):
                shutil.rmtree(stage_dir)
            maps = extract_maps(temp_zip, asset_id, set_id, stage_dir)
            # Commit: staged dir replaces the visible set directory.
            if os.path.isdir(final_dir):
                shutil.rmtree(final_dir)
            os.replace(stage_dir, final_dir)
            total_bytes = sum(int(m["bytes"]) for m in maps.values())
            repeat = float(set_spec["world_repeat_m"])
            entry = {
                "set_id": set_id,
                "status": "ok",
                "semantic_tags": list(set_spec["tags"]),
                "metallic": float(set_spec.get("metallic", 0.0)),
                "roughness": float(set_spec.get("roughness", 0.75)),
                "approx": set_spec.get("approx") is not None,
                "approx_reason": set_spec.get("approx"),
                "ambientcg": {
                    "asset_id": asset_id,
                    "display_name": asset.get("displayName", asset_id),
                    "page_url": ASSET_PAGE_URL.format(asset_id=asset_id),
                    "short_link": asset.get("shortLink", ""),
                    "download_url": url,
                    "download_bytes": zip_bytes,
                    "license": LICENSE,
                    "author": None,
                    "author_note": "ambientCG API 未提供作者字段；ambientCG 素材为 CC0-1.0，站点署名 Lennart Demes。",
                    "asset_creation_method": asset.get("creationMethodName", ""),
                    "asset_tags": list(asset.get("tags") or []),
                },
                "resolution": "1K",
                "world_repeat_m": repeat,
                "texel_density_px_per_m": texel_density(repeat),
                "maps": build_maps_entry(set_id, maps),
                "map_bytes_total": total_bytes,
                "downloaded_at_utc": utc_now(),
            }
            if set_spec.get("runtime_hint"):
                entry["runtime_hint"] = set_spec["runtime_hint"]
            log("[mat] %s maps=%d bytes=%d asset=%s" % (set_id, len(maps), total_bytes, asset_id))
            return entry
        except Exception as exc:  # noqa: BLE001 - try the next candidate asset
            errors.append("%s: %s" % (asset_id, exc))
            log("[warn] %s candidate %s failed: %s" % (set_id, asset_id, exc))
        finally:
            if os.path.isfile(temp_zip):
                try:
                    os.remove(temp_zip)
                except OSError:
                    pass
            if os.path.isdir(stage_dir):
                shutil.rmtree(stage_dir, ignore_errors=True)
    log("[fail] %s: no candidate produced 4 maps (%s)" % (set_id, "; ".join(errors)))
    return {
        "set_id": set_id,
        "status": "missing",
        "semantic_tags": list(set_spec["tags"]),
        "metallic": float(set_spec.get("metallic", 0.0)),
        "roughness": float(set_spec.get("roughness", 0.75)),
        "approx": set_spec.get("approx") is not None,
        "approx_reason": set_spec.get("approx"),
        "candidates_tried": [c for c in set_spec["candidates"]],
        "errors": errors,
        "ambientcg": None,
        "maps": {},
        "downloaded_at_utc": utc_now(),
    }


def verify_manifest(manifest: dict) -> int:
    """Audits the on-disk library against the manifest; returns problem count."""
    problems: list[str] = []
    entries = {entry.get("set_id"): entry for entry in manifest.get("sets") or []}
    for spec in LIBRARY:
        set_id = spec["set_id"]
        entry = entries.get(set_id)
        if not entry:
            problems.append("%s: not in manifest" % set_id)
            continue
        if entry.get("status") != "ok":
            problems.append("%s: status=%s" % (set_id, entry.get("status")))
            continue
        repeat = float(entry.get("world_repeat_m") or 0.0)
        texel = float(entry.get("texel_density_px_per_m") or 0.0)
        if not (1.0 <= repeat <= 2.0):
            problems.append("%s: world_repeat_m=%s out of 1.0-2.0" % (set_id, repeat))
        if not (MIN_TEXEL_DENSITY <= texel <= MAX_TEXEL_DENSITY):
            problems.append("%s: texel_density=%s out of 512-1024" % (set_id, texel))
        for name in MAP_NAMES:
            info = (entry.get("maps") or {}).get(name) or {}
            want_path = res_path(set_id, name + ".jpg")
            if info.get("path") != want_path:
                problems.append("%s.%s: path %r != %r" % (set_id, name, info.get("path"), want_path))
            disk = _map_disk_path(set_id, name)
            if not os.path.isfile(disk):
                problems.append("%s.%s: missing file %s" % (set_id, name, disk))
            elif info.get("sha256") != sha256_file(disk):
                problems.append("%s.%s: sha256 mismatch" % (set_id, name))
    for problem in problems:
        log("[verify] %s" % problem)
    log("[verify] problems=%d" % len(problems))
    return len(problems)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", default="", help="comma separated set_id list (default: all)")
    parser.add_argument("--force", action="store_true", help="re-download even when the manifest says ok")
    parser.add_argument("--verbose", action="store_true", help="print per-candidate progress")
    parser.add_argument("--verify-only", action="store_true", help="audit manifest/disk only, no network")
    args = parser.parse_args(argv)

    only = [part.strip() for part in args.only.split(",") if part.strip()]
    known = {spec["set_id"] for spec in LIBRARY}
    unknown = [set_id for set_id in only if set_id not in known]
    if unknown:
        log("[error] unknown set ids: %s" % ", ".join(unknown))
        return 2
    selected = [spec for spec in LIBRARY if not only or spec["set_id"] in only]

    os.makedirs(TARGET_ROOT, exist_ok=True)
    manifest = load_manifest()
    if args.verify_only:
        problems = verify_manifest(manifest)
        return 0 if problems == 0 else 1

    by_id = {entry.get("set_id"): entry for entry in manifest["sets"] if isinstance(entry, dict)}
    started = time.time()
    downloaded = 0
    skipped = 0
    failed = 0

    log("[gate9] material library -> %s" % TARGET_ROOT)
    log("[gate9] sets selected=%d" % len(selected))
    with httpx.Client(timeout=HTTP_TIMEOUT, follow_redirects=True) as client:
        for spec in selected:
            set_id = spec["set_id"]
            previous = find_set(manifest, set_id)
            if not args.force and existing_ok(spec, previous):
                refreshed = refresh_entry(spec, previous)
                by_id[set_id] = refreshed
                manifest["sets"] = [by_id[s["set_id"]] for s in LIBRARY if s["set_id"] in by_id]
                write_manifest(manifest)
                skipped += 1
                log("[skip] %s already ok; refreshed metadata (4 maps, %d bytes)" % (
                    set_id, refreshed["map_bytes_total"]))
                continue
            entry = fetch_set(client, spec, args.verbose)
            if entry["status"] == "ok":
                downloaded += 1
            else:
                failed += 1
            by_id[set_id] = entry
            # Keep the manifest in the canonical LIBRARY order.
            manifest["sets"] = [by_id[s["set_id"]] for s in LIBRARY if s["set_id"] in by_id]
            write_manifest(manifest)

    totals = _manifest_totals(manifest["sets"])
    elapsed = time.time() - started
    log("")
    log("[gate9] done in %.1fs: sets=%d ok=%d missing=%d maps=%d bytes=%d (downloaded=%d refreshed=%d)" % (
        elapsed,
        totals["sets_total"],
        totals["sets_ok"],
        totals["sets_missing"],
        totals["maps_total"],
        totals["map_bytes_total"],
        downloaded,
        skipped,
    ))
    if totals["missing"]:
        log("[gate9] FAILED SETS: %s" % ", ".join(totals["missing"]))
        for set_id in totals["missing"]:
            entry = by_id.get(set_id) or {}
            for err in entry.get("errors") or []:
                log("  - %s: %s" % (set_id, err))
    else:
        log("[gate9] all sets ok")
    problems = verify_manifest(manifest)
    log("[gate9] manifest: %s" % MANIFEST_PATH)
    return 0 if problems == 0 and totals["sets_missing"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))