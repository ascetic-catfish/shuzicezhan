"""Import CC0 Poly Haven models as campus reading-room hero assets.

Source models are downloaded as 1K glTF into ``tmp/ph_assets/<id>/`` by
``tmp/ph_assets/download.py`` (Poly Haven, CC0-1.0).  This script converts the
ones the campus venue uses into the Gate 9 asset contract:

  * root node named ``<asset_id>`` with ``LOD0`` / ``LOD1`` / ``LOD2`` children
  * one ``m_<material_set_id>`` mesh per material set (runtime PBR material)
  * UVs preserved (native Poly Haven atlas UVs, box-projected metres for the
    custom book-row macro), 1K textures extracted to
    ``godot/assets/library/materials/<set_id>/`` and registered in
    ``materials/manifest.json``
  * quadric decimation via ``fast_simplification`` for LOD0 / LOD1 / LOD2 with
    nearest-vertex UV transfer
  * manifest entry written to ``godot/assets/library/assets/manifest.json``
    with CC0 attribution and the source URL.

Run:  .venv/Scripts/python.exe scripts/gate9/import_polyhaven.py [--only id,..]
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(r"D:/szcz-godot")
sys.path.insert(0, str(ROOT / "scripts" / "gate9"))
import assetlib  # noqa: E402

PH_ROOT = ROOT / "tmp" / "ph_assets"
MAT_ROOT = ROOT / "godot" / "assets" / "library" / "materials"
MAT_MANIFEST = MAT_ROOT / "manifest.json"
ASSET_MANIFEST = ROOT / "godot" / "assets" / "library" / "assets" / "manifest.json"

SPECIAL = {
    "special_glass_clear",
    "special_glass_frosted",
    "special_diffuser_warm",
    "special_blackout",
    "special_foliage_green",
    "special_screen_lit",
    "special_ring_glow",
}

# ---------------------------------------------------------------------------
# Material sets: source model material name -> library material set id.
# Special runtime materials are remapped for emissive / glass parts.
# ---------------------------------------------------------------------------
MATERIAL_MAP = {
    "wooden_bookshelf_worn": {"wooden_bookshelf_worn": "ph_oak_bookshelf"},
    "book_encyclopedia_set_01": {
        "book_encyclopedia_set_01_cover": "ph_book_cover",
        "book_encyclopedia_set_01_paper": "ph_book_paper",
    },
    "chinese_tea_table": {"chinese_tea_table": "ph_ming_table_wood"},
    "chinese_stool": {"chinese_stool": "ph_ming_stool_wood"},
    "chinese_armchair": {"chinese_armchair": "ph_ming_armchair_wood"},
    "chinese_console_table": {"chinese_console_table": "ph_ming_console_wood"},
    "chinese_cabinet": {"chinese_cabinet": "ph_ming_cabinet_wood"},
    "antique_ceramic_vase_01": {"antique_ceramic_vase_01": "ph_blue_white_porcelain"},
    "tea_set_01": {"tea_set_01": "ph_porcelain_white"},
    "vintage_oil_lamp": {
        "vintage_oil_lamp": "ph_oil_lamp_base",
        "vintage_oil_lamp_glass": "special_glass_clear",
        "vintage_oil_lamp_flame": "special_diffuser_warm",
    },
    "modern_ceiling_lamp_01": {
        "modern_ceiling_lamp_01": "ph_pendant_metal",
        "modern_ceiling_lamp_01_glass": "special_diffuser_warm",
        "modern_ceiling_globe": "special_diffuser_warm",
    },
    "industrial_wall_lamp": {
        "industrial_wall_lamp": "ph_wall_lamp_metal",
        "industrial_wall_lamp_glass": "special_diffuser_warm",
    },
}


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


# ---------------------------------------------------------------------------
# Material extraction (Poly Haven diff / nor_gl / arm -> library maps)
# ---------------------------------------------------------------------------
def _gltf_material_textures(model: str) -> dict:
    folder = PH_ROOT / model
    gltf = json.loads((folder / f"{model}.gltf").read_text(encoding="utf-8"))
    textures = gltf.get("textures", [])
    images = gltf.get("images", [])

    def image_uri(index):
        if index is None:
            return None
        src = textures[index].get("source")
        if src is None:
            return None
        return images[src].get("uri")

    out = {}
    for mat in gltf.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        out[mat["name"]] = {
            "base": image_uri((pbr.get("baseColorTexture") or {}).get("index")),
            "mr": image_uri((pbr.get("metallicRoughnessTexture") or {}).get("index")),
            "normal": image_uri((mat.get("normalTexture") or {}).get("index")),
            "emissive": image_uri((mat.get("emissiveTexture") or {}).get("index")),
        }
    return out


def build_material_set(set_id: str, source_model: str, source_mat: str, tex: dict) -> None:
    if set_id in SPECIAL:
        return
    folder = PH_ROOT / source_model
    out_dir = MAT_ROOT / set_id
    out_dir.mkdir(parents=True, exist_ok=True)
    maps = {}

    def register(key: str, filename: str, data: bytes):
        (out_dir / filename).write_bytes(data)
        maps[key] = {
            "file": filename,
            "path": f"res://assets/library/materials/{set_id}/{filename}",
            "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
        }

    if not tex.get("base"):
        raise RuntimeError(f"{source_model}/{source_mat}: no base colour texture")
    base_bytes = (folder / tex["base"]).read_bytes()
    register("albedo", "albedo.jpg", base_bytes)

    if tex.get("normal"):
        register("normal", "normal.jpg", (folder / tex["normal"]).read_bytes())

    metallic = 0.0
    if tex.get("mr"):
        mr_name = tex["mr"]
        img = Image.open(folder / mr_name).convert("RGB")
        r, g, b = img.split()
        # G = roughness (glTF metallicRoughness green channel; Poly Haven ARM
        # has R=AO, G=Roughness, B=Metal; *_rough_* maps are grey roughness).
        r_bytes = io.BytesIO()
        g.save(r_bytes, format="JPEG", quality=92)
        register("roughness", "roughness.jpg", r_bytes.getvalue())
        is_arm = "_arm_" in mr_name.lower() or mr_name.lower().endswith("arm_1k.jpg")
        if is_arm:
            a_bytes = io.BytesIO()
            r.save(a_bytes, format="JPEG", quality=90)
            register("ao", "ao.jpg", a_bytes.getvalue())
            arr = np.asarray(b, dtype=np.float32) / 255.0
            metallic = float(arr.mean())
            if metallic < 0.03:
                metallic = 0.0

    manifest = json.loads(MAT_MANIFEST.read_text(encoding="utf-8"))
    entry = {
        "set_id": set_id,
        "status": "ok",
        "resolution": "1K",
        "world_repeat_m": 1.0,
        "metallic": round(metallic, 3),
        "roughness": 1.0,
        "cull_disabled": True,
        "normal_scale": 1.0,
        "maps": maps,
        "source": "Poly Haven (CC0-1.0)",
        "source_model": source_model,
        "source_material": source_mat,
        "source_url": f"https://polyhaven.com/a/{source_model}",
        "generator": "scripts/gate9/import_polyhaven.py",
    }
    sets = manifest.get("sets", [])
    replaced = False
    for i, existing in enumerate(sets):
        if existing.get("set_id") == set_id:
            sets[i] = entry
            replaced = True
            break
    if not replaced:
        sets.append(entry)
    manifest["sets"] = sets
    MAT_MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


# ---------------------------------------------------------------------------
# Source mesh loading
# ---------------------------------------------------------------------------
def load_source(model: str, material_map: dict | None = None):
    """Return {(set_id): (V, F, UV)} for the model in world coordinates."""
    import trimesh

    folder = PH_ROOT / model
    scene = trimesh.load(folder / f"{model}.gltf", process=False)
    mapping = material_map or MATERIAL_MAP[model]
    buckets: dict[str, dict] = {}

    def push(set_id, V, F, UV):
        b = buckets.setdefault(set_id, {"v": [], "f": [], "uv": [], "n": 0})
        b["v"].append(V)
        b["f"].append(F + b["n"])
        b["uv"].append(UV)
        b["n"] += len(V)

    if isinstance(scene, trimesh.Trimesh):
        nodes = [("__single__", np.eye(4), scene)]
    else:
        nodes = []
        for node in scene.graph.nodes_geometry:
            T, gname = scene.graph[node]
            nodes.append((node, np.asarray(T, dtype=float), scene.geometry[gname]))

    for node_name, T, geom in nodes:
        mat_name = None
        mat = getattr(geom.visual, "material", None)
        if mat is not None:
            mat_name = getattr(mat, "name", None)
        if mat_name not in mapping:
            if len(mapping) == 1:
                mat_name = next(iter(mapping))
            else:
                raise RuntimeError(f"{model}: unmapped material {mat_name} on {node_name}")
        set_id = mapping[mat_name]
        V = trimesh.transform_points(np.asarray(geom.vertices, dtype=np.float64), T)
        F = np.asarray(geom.faces, dtype=np.int64)
        uv = getattr(geom.visual, "uv", None)
        if uv is None:
            uv = np.zeros((len(V), 2), dtype=np.float64)
        UV = np.asarray(uv, dtype=np.float64)
        push(set_id, V, F, UV)
    return buckets


def _compact(V, F, UV):
    V = np.asarray(V, dtype=np.float64)
    F = np.asarray(F, dtype=np.int64)
    UV = np.asarray(UV, dtype=np.float64)
    if len(F) == 0:
        return V[:0], F[:0], UV[:0]
    used, inv = np.unique(F.reshape(-1), return_inverse=True)
    return V[used], inv.reshape(-1, 3).astype(np.int64), UV[used]


# ---------------------------------------------------------------------------
# Decimation + UV transfer
# ---------------------------------------------------------------------------
def nearest_uv(new_v: np.ndarray, old_v: np.ndarray, old_uv: np.ndarray, chunk: int = 128) -> np.ndarray:
    out = np.zeros((len(new_v), 2), dtype=np.float64)
    old32 = old_v.astype(np.float32)
    for start in range(0, len(new_v), chunk):
        part = new_v[start:start + chunk].astype(np.float32)
        d = ((part[:, None, :] - old32[None, :, :]) ** 2).sum(axis=-1)
        idx = d.argmin(axis=1)
        out[start:start + chunk] = old_uv[idx]
    return out


def simplify_mesh(V, F, UV, target_faces: int):
    """Quadric-decimate to about `target_faces`; transfer UVs by nearest vertex."""
    import fast_simplification

    V, F, UV = _compact(V, F, UV)
    if target_faces <= 0 or len(F) <= int(target_faces * 1.06):
        return V, F, UV
    ratio = 1.0 - float(target_faces) / float(len(F))
    ratio = min(max(ratio, 0.05), 0.995)
    try:
        v2, f2 = fast_simplification.simplify(
            np.ascontiguousarray(V, dtype=np.float64),
            np.ascontiguousarray(F, dtype=np.int32),
            target_reduction=ratio,
            agg=5.0,
            preserve_border=True,
        )
    except Exception as exc:  # pragma: no cover
        print(f"  [warn] simplify failed ({exc}); keeping source mesh", flush=True)
        return V, F, UV
    v2 = np.asarray(v2, dtype=np.float64)
    f2 = np.asarray(f2, dtype=np.int64)
    if len(f2) == 0:
        return V, F, UV
    v2, f2, _ = _compact(v2, f2, np.zeros((len(v2), 2)))
    uv2 = nearest_uv(v2, V, UV)
    return v2, f2, uv2


# ---------------------------------------------------------------------------
# Transform helpers
# ---------------------------------------------------------------------------
def yaw_matrix(deg: float) -> np.ndarray:
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]], dtype=np.float64)


def transform_mesh(V, F, UV, normalize: str = "floor_center", center=None, pivot=None):
    """Normalize the pivot of a mesh (no extra scale/rotation)."""
    V = np.asarray(V, dtype=np.float64)
    lo = V.min(axis=0)
    hi = V.max(axis=0)
    if normalize == "floor_center":
        cx = (lo[0] + hi[0]) * 0.5
        cz = (lo[2] + hi[2]) * 0.5
        V = V - np.array([cx, lo[1], cz])
    elif normalize == "ceiling_hang":
        cx = (lo[0] + hi[0]) * 0.5
        cz = (lo[2] + hi[2]) * 0.5
        V = V - np.array([cx, hi[1], cz])
    elif normalize == "wall_back_center":
        cx = (lo[0] + hi[0]) * 0.5
        cy = (lo[1] + hi[1]) * 0.5
        V = V - np.array([cx, cy, lo[2]])
    else:
        raise ValueError(normalize)
    return _compact(V, F, UV)


def apply_scale_yaw_translate(V, F, UV, scale, yaw, translate):
    V = V * np.asarray(scale, dtype=np.float64)
    if abs(yaw) > 1e-9:
        V = V @ yaw_matrix(yaw).T
    V = V + np.asarray(translate, dtype=np.float64)
    return V, F, UV


# ---------------------------------------------------------------------------
# Custom detailed book row (uses Poly Haven encyclopedia atlas texture)
# ---------------------------------------------------------------------------
def build_book_row(atlas_cfg: dict, width: float = 0.74) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Build 20 leather-bound encyclopedia volumes with beveled spines.

    Returns (V,F,UV) for the cover material and (V,F,UV) for the paper material.
    Atlas UV rectangles come from the downloaded Poly Haven
    `book_encyclopedia_set_01` cover / paper textures.
    """
    rng = np.random.default_rng(20261220)
    thick = 0.030 + rng.random(20) * 0.005
    gap = 0.0015 + rng.random(19) * 0.002
    total = float(thick.sum() + gap.sum())
    xscale = width / total
    heights = 0.222 + rng.random(20) * 0.016
    depths = 0.156 + rng.random(20) * 0.010
    # Spine atlas: 20 gold-band spines along the top-right strip of the 1K atlas.
    px0, px1, py0, py1 = atlas_cfg["spine_px"]
    # Leather cover patch (dark brown cover area of the atlas).
    cx0, cy0, cx1, cy1 = atlas_cfg["cover_px"]
    # Paper page block patch.
    qx0, qy0, qx1, qy1 = atlas_cfg["paper_px"]

    def uv_px(x, y):
        return (x / 1024.0, 1.0 - y / 1024.0)

    cover_v, cover_f, cover_uv = [], [], []
    paper_v, paper_f, paper_uv = [], [], []

    def add_quad(vlist, flist, uvlist, p0, p1, p2, p3, t0, t1, t2, t3):
        base = len(vlist) // 3
        vlist.extend([p0, p1, p2, p3])
        uvlist.extend([t0, t1, t2, t3])
        flist.extend([(base, base + 1, base + 2), (base, base + 2, base + 3)])

    x = -width * 0.5
    for i in range(20):
        t = float(thick[i]) * xscale
        h = float(heights[i])
        d = float(depths[i])
        c = 0.0045  # spine corner bevel
        xl, xr = x, x + t
        x += t + (float(gap[i]) * xscale if i < 19 else 0.0)
        zf = d * 0.5
        zb = -d * 0.5
        # Spine cell in atlas (books run left to right in the strip).
        u0 = (px0 + (px1 - px0) * (i / 20.0)) / 1024.0
        u1 = (px0 + (px1 - px0) * ((i + 1) / 20.0)) / 1024.0
        v_top = 1.0 - py0 / 1024.0
        v_bot = 1.0 - py1 / 1024.0
        bev = 0.0028
        # Spine front face (slightly rounded: 3 strips across thickness).
        seg = 3
        for k in range(seg):
            xa = xl + t * (k / seg)
            xb = xl + t * ((k + 1) / seg)
            ua = u0 + (u1 - u0) * (k / seg)
            ub = u0 + (u1 - u0) * ((k + 1) / seg)
            add_quad(
                cover_v, cover_f, cover_uv,
                (xa, 0.0, zf - (bev if k == 0 else 0.0)),
                (xb, 0.0, zf - (bev if k == 2 else 0.0)),
                (xb, h, zf - (bev if k == 2 else 0.0)),
                (xa, h, zf - (bev if k == 0 else 0.0)),
                (ua, v_bot), (ub, v_bot), (ub, v_top), (ua, v_top),
            )
        # Left/right cover faces.
        cuv = [uv_px(cx0, cy1), uv_px(cx1, cy1), uv_px(cx1, cy0), uv_px(cx0, cy0)]
        add_quad(cover_v, cover_f, cover_uv,
                 (xl, 0.0, zb), (xl, 0.0, zf - bev), (xl, h, zf - bev), (xl, h, zb),
                 cuv[0], cuv[1], cuv[2], cuv[3])
        add_quad(cover_v, cover_f, cover_uv,
                 (xr, 0.0, zf - bev), (xr, 0.0, zb), (xr, h, zb), (xr, h, zf - bev),
                 cuv[0], cuv[1], cuv[2], cuv[3])
        # Paper: top & bottom page blocks and back edge.
        puv = [uv_px(qx0, qy1), uv_px(qx1, qy1), uv_px(qx1, qy0), uv_px(qx0, qy0)]
        add_quad(paper_v, paper_f, paper_uv,
                 (xl, h, zb), (xr, h, zb), (xr, h, zf - bev), (xl, h, zf - bev),
                 puv[0], puv[1], puv[2], puv[3])
        add_quad(paper_v, paper_f, paper_uv,
                 (xl, 0.0, zf - bev), (xr, 0.0, zf - bev), (xr, 0.0, zb), (xl, 0.0, zb),
                 puv[0], puv[1], puv[2], puv[3])
        add_quad(paper_v, paper_f, paper_uv,
                 (xr, 0.0, zb), (xl, 0.0, zb), (xl, h, zb), (xr, h, zb),
                 puv[0], puv[1], puv[2], puv[3])

    def pack(vl, fl, ul):
        v = np.asarray(vl, dtype=np.float64).reshape(-1, 3)
        f = np.asarray(fl, dtype=np.int64).reshape(-1, 3)
        u = np.asarray(ul, dtype=np.float64).reshape(-1, 2)
        return _compact(v, f, u)

    return pack(cover_v, cover_f, cover_uv) + pack(paper_v, paper_f, paper_uv)


# ---------------------------------------------------------------------------
# Asset definitions
# ---------------------------------------------------------------------------
# transform keys: normalize (str), scale [x,y,z], yaw (deg), translate [x,y,z]
# part keys: source, subset (exact node names), node_adjust {node: [dx,dy,dz]},
#            transform, faces (LOD0 face target for this part)
BOOK_ATLAS = {
    "spine_px": (598.0, 1016.0, 2.0, 150.0),
    "cover_px": (340.0, 310.0, 470.0, 420.0),
    "paper_px": (40.0, 240.0, 240.0, 880.0),
}

# Bookshelf bay geometry after P1 scale (1.95, 1.05, 0.80) of wooden_bookshelf_worn.
SHELF_LEVELS = [0.067, 0.395, 0.682, 0.994, 1.318, 1.722]
SHELF_COLS = [-0.83, 0.83]
SHELF_BOOK_Z = 0.115

BOOKSHELF_PARTS = [{
    "source": "wooden_bookshelf_worn",
    "transform": {"normalize": "floor_center", "scale": [1.95, 1.05, 0.80], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
    "faces": 5200,
}]
for _lv in SHELF_LEVELS:
    for _cx in SHELF_COLS:
        BOOKSHELF_PARTS.append({
            "kind": "book_row",
            "transform": {"normalize": "none", "scale": [1.0, 1.0, 1.0], "yaw": 0.0, "translate": [_cx, _lv, SHELF_BOOK_Z]},
        })

TEA_DELTAS = {
    "tea_set_01_teapot_01": [0.197, 0.0, -0.066],
    "tea_set_01_teapot_01_lid": [0.197, 0.0, -0.066],
    "tea_set_01_plate_large_square_01": [0.197, 0.0, 0.189],
    "tea_set_01_cup_small_01": [0.017, 0.0, 0.062],
    "tea_set_01_saucer_circular_04": [0.017, 0.0, 0.299],
    "tea_set_01_cup_small_02": [-0.233, 0.0, -0.148],
    "tea_set_01_saucer_circular_03": [-0.233, 0.0, 0.089],
}

ASSETS = {
    "ph_bookshelf_filled_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 7.0, "lod2_begin": 17.0,
        "lod1_ratio": 0.36, "lod2_ratio": 0.13,
        "parts": BOOKSHELF_PARTS,
        "note": "Poly Haven wooden_bookshelf_worn (scaled bay) + 12 encyclopedia rows built from book_encyclopedia_set_01 atlas",
    },
    "ph_reading_table_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 7.0, "lod2_begin": 16.0,
        "lod1_ratio": 0.45, "lod2_ratio": 0.18,
        "parts": [{
            "source": "chinese_tea_table",
            "transform": {"normalize": "floor_center", "scale": [2.25, 1.50, 1.05], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 2300,
        }],
        "note": "Poly Haven chinese_tea_table scaled to a 1.89 x 0.75 x 0.88 m Ming-style reading table",
    },
    "ph_stool_chinese_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 5.0, "lod2_begin": 13.0,
        "lod1_ratio": 0.45, "lod2_ratio": 0.20,
        "parts": [{
            "source": "chinese_stool",
            "transform": {"normalize": "floor_center", "scale": [1.0, 0.72, 1.0], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 1090,
        }],
    },
    "ph_tea_table_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 5.0, "lod2_begin": 13.0,
        "lod1_ratio": 0.45, "lod2_ratio": 0.20,
        "parts": [{
            "source": "chinese_tea_table",
            "transform": {"normalize": "floor_center", "scale": [1.0, 1.0, 1.0], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 2508,
        }],
        "note": "Poly Haven chinese_tea_table at native 0.84 x 0.50 x 0.84 m as a side tea table",
    },
    "ph_armchair_chinese_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 6.0, "lod2_begin": 15.0,
        "lod1_ratio": 0.42, "lod2_ratio": 0.18,
        "parts": [{
            "source": "chinese_armchair",
            "transform": {"normalize": "floor_center", "scale": [0.98, 0.85, 0.98], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 2600,
        }],
    },
    "ph_counter_console_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 7.0, "lod2_begin": 16.0,
        "lod1_ratio": 0.40, "lod2_ratio": 0.16,
        "parts": [{
            "source": "chinese_console_table",
            "transform": {"normalize": "floor_center", "scale": [1.35, 1.30, 1.90], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 9800,
        }],
    },
    "ph_cabinet_chinese_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 7.0, "lod2_begin": 16.0,
        "lod1_ratio": 0.38, "lod2_ratio": 0.15,
        "parts": [{
            "source": "chinese_cabinet",
            "transform": {"normalize": "floor_center", "scale": [0.82, 0.82, 0.82], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 7600,
        }],
    },
    "ph_vase_bluewhite_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 5.0, "lod2_begin": 12.0,
        "lod1_ratio": 0.42, "lod2_ratio": 0.18,
        "parts": [{
            "source": "antique_ceramic_vase_01",
            "transform": {"normalize": "floor_center", "scale": [1.0, 1.0, 1.0], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 1700,
        }],
    },
    "ph_tea_service_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 4.5, "lod2_begin": 11.0,
        "lod1_ratio": 0.40, "lod2_ratio": 0.18,
        "parts": [{
            "source": "tea_set_01",
            "subset": list(TEA_DELTAS.keys()),
            "node_adjust": TEA_DELTAS,
            "transform": {"normalize": "floor_center", "scale": [1.0, 1.0, 1.0], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 4200,
        }],
    },
    "ph_oil_lamp_01": {
        "category": "furniture",
        "pivot": "floor_center",
        "lod1_begin": 4.5, "lod2_begin": 11.0,
        "lod1_ratio": 0.45, "lod2_ratio": 0.20,
        "parts": [{
            "source": "vintage_oil_lamp",
            "transform": {"normalize": "floor_center", "scale": [0.56, 0.56, 0.56], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 2000,
        }],
        "note": "Poly Haven vintage_oil_lamp scaled to a 0.45 m table lamp; flame uses special_diffuser_warm",
    },
    "ph_pendant_globe_01": {
        "category": "lighting",
        "pivot": "ceiling_mount",
        "lod1_begin": 7.0, "lod2_begin": 16.0,
        "lod1_ratio": 0.42, "lod2_ratio": 0.18,
        "parts": [{
            "source": "modern_ceiling_lamp_01",
            "transform": {"normalize": "ceiling_hang", "scale": [1.0, 1.0, 1.0], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 1700,
        }],
        "note": "Poly Haven modern_ceiling_lamp_01, pivot moved to ceiling mount; globe -> special_diffuser_warm",
    },
    "ph_wall_lamp_cage_01": {
        "category": "lighting",
        "pivot": "wall_mount",
        "lod1_begin": 6.0, "lod2_begin": 14.0,
        "lod1_ratio": 0.45, "lod2_ratio": 0.20,
        "parts": [{
            "source": "industrial_wall_lamp",
            "transform": {"normalize": "wall_back_center", "scale": [1.0, 1.0, 1.0], "yaw": 0.0, "translate": [0.0, 0.0, 0.0]},
            "faces": 1500,
        }],
        "note": "Poly Haven industrial_wall_lamp (caged bulkhead), glass -> special_diffuser_warm",
    },
}


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
def _part_mesh(part: dict) -> dict:
    """Return {material_set_id: (V,F,UV)} for a part in asset-local space."""
    transform = part.get("transform", {})
    scale = transform.get("scale", [1.0, 1.0, 1.0])
    yaw = float(transform.get("yaw", 0.0))
    translate = transform.get("translate", [0.0, 0.0, 0.0])

    if part.get("kind") == "book_row":
        V, F, UV, V2, F2, UV2 = build_book_row(BOOK_ATLAS)
        meshes = {"ph_book_cover": (V, F, UV), "ph_book_paper": (V2, F2, UV2)}
        meshes = {
            k: _compact(*apply_scale_yaw_translate(Vm, Fm, UVm, scale, yaw, translate))
            for k, (Vm, Fm, UVm) in meshes.items()
        }
    else:
        source = part["source"]
        raw = {
            sid: _compact(np.vstack(b["v"]), np.vstack(b["f"]), np.vstack(b["uv"]))
            for sid, b in load_source(source).items()
        }
        subset = part.get("subset")
        adjust = part.get("node_adjust", {})
        if subset is not None or adjust:
            # Reload per node for filtering / offsets.
            import trimesh
            folder = PH_ROOT / source
            scene = trimesh.load(folder / f"{source}.gltf", process=False)
            mapping = MATERIAL_MAP[source]
            meshes = {}
            for node in scene.graph.nodes_geometry:
                if subset is not None and node not in subset:
                    continue
                T, gname = scene.graph[node]
                geom = scene.geometry[gname]
                mat_name = getattr(getattr(geom.visual, "material", None), "name", None)
                if mat_name not in mapping:
                    mat_name = next(iter(mapping))
                set_id = mapping[mat_name]
                V = trimesh.transform_points(np.asarray(geom.vertices, dtype=np.float64), np.asarray(T, dtype=float))
                if node in adjust:
                    V = V + np.asarray(adjust[node], dtype=np.float64)
                F = np.asarray(geom.faces, dtype=np.int64)
                UV = np.asarray(getattr(geom.visual, "uv", np.zeros((len(V), 2))), dtype=np.float64)
                b = meshes.setdefault(set_id, {"v": [], "f": [], "uv": [], "n": 0})
                b["v"].append(V)
                b["f"].append(F + b["n"])
                b["uv"].append(UV)
                b["n"] += len(V)
            meshes = {k: _compact(np.vstack(b["v"]), np.vstack(b["f"]), np.vstack(b["uv"])) for k, b in meshes.items()}
        else:
            meshes = raw

        normalize = transform.get("normalize", "floor_center")
        offset = np.zeros(3, dtype=np.float64)
        if normalize != "none":
            all_lo = np.min([m[0].min(axis=0) for m in meshes.values()], axis=0)
            all_hi = np.max([m[0].max(axis=0) for m in meshes.values()], axis=0)
            if normalize == "floor_center":
                offset = np.array([(all_lo[0] + all_hi[0]) * 0.5, all_lo[1], (all_lo[2] + all_hi[2]) * 0.5])
            elif normalize == "ceiling_hang":
                offset = np.array([(all_lo[0] + all_hi[0]) * 0.5, all_hi[1], (all_lo[2] + all_hi[2]) * 0.5])
            elif normalize == "wall_back_center":
                offset = np.array([(all_lo[0] + all_hi[0]) * 0.5, (all_lo[1] + all_hi[1]) * 0.5, all_lo[2]])
            else:
                raise ValueError(normalize)
        out = {}
        for set_id, (V, F, UV) in meshes.items():
            if normalize != "none":
                V = V - offset
            V, F, UV = apply_scale_yaw_translate(V, F, UV, scale, yaw, translate)
            out[set_id] = _compact(V, F, UV)
        meshes = out

    target = part.get("faces")
    if target:
        total = sum(len(f) for _, f, _ in meshes.values())
        if total > target:
            # allocate target across materials
            alloc = {}
            remain = target
            keys = list(meshes.keys())
            for idx, k in enumerate(keys):
                cnt = len(meshes[k][1])
                if idx == len(keys) - 1:
                    alloc[k] = max(24, remain)
                else:
                    share = int(round(target * cnt / total))
                    alloc[k] = max(24, share)
                    remain -= share
            for k in keys:
                V, F, UV = meshes[k]
                meshes[k] = simplify_mesh(V, F, UV, alloc[k])
    return meshes


def build_asset(asset_id: str, cfg: dict) -> dict:
    # Ensure material sets referenced exist (and textures extracted).
    needed = set()
    for part in cfg["parts"]:
        if part.get("kind") == "book_row":
            needed.update(["ph_book_cover", "ph_book_paper"])
            tex_all = _gltf_material_textures("book_encyclopedia_set_01")
            for src_mat, set_id in MATERIAL_MAP["book_encyclopedia_set_01"].items():
                if set_id in SPECIAL:
                    continue
                if not (MAT_ROOT / set_id / "albedo.jpg").exists():
                    build_material_set(set_id, "book_encyclopedia_set_01", src_mat, tex_all[src_mat])
        else:
            src = part["source"]
            mapping = MATERIAL_MAP[src]
            tex_all = _gltf_material_textures(src)
            for src_mat, set_id in mapping.items():
                if set_id in SPECIAL:
                    continue
                needed.add(set_id)
                if not (MAT_ROOT / set_id / "albedo.jpg").exists():
                    build_material_set(set_id, src, src_mat, tex_all[src_mat])

    # Merge all parts per material set (LOD0 base).
    merged: dict[str, dict] = {}
    for part in cfg["parts"]:
        meshes = _part_mesh(part)
        for set_id, (V, F, UV) in meshes.items():
            b = merged.setdefault(set_id, {"v": [], "f": [], "uv": [], "n": 0})
            b["v"].append(V)
            b["f"].append(F + b["n"])
            b["uv"].append(UV)
            b["n"] += len(V)

    lod0 = {}
    for set_id, b in merged.items():
        V, F, UV = _compact(np.vstack(b["v"]), np.vstack(b["f"]), np.vstack(b["uv"]))
        lod0[set_id] = (V, F, UV)

    all_v = np.vstack([m[0] for m in lod0.values()])
    lo = all_v.min(axis=0)
    hi = all_v.max(axis=0)

    lod1 = {}
    lod2 = {}
    for set_id, (V, F, UV) in lod0.items():
        r1, r2 = float(cfg.get("lod1_ratio", 0.4)), float(cfg.get("lod2_ratio", 0.15))
        v1, f1, uv1 = simplify_mesh(V, F, UV, max(24, int(len(F) * r1)))
        lod1[set_id] = (v1, f1, uv1)
        lod2[set_id] = simplify_mesh(v1, f1, uv1, max(16, int(len(f1) * r2)))

    def compat(items: dict):
        res = []
        for set_id in sorted(items.keys()):
            V, F, UV = items[set_id]
            if len(F) > 0:
                res.append((V, F, UV, set_id))
        return res

    lod0_list, lod1_list, lod2_list = compat(lod0), compat(lod1), compat(lod2)
    gb = assetlib._GltfBuilder()
    lod_roots = []
    for lod_name, lod_meshes in (("LOD0", lod0_list), ("LOD1", lod1_list), ("LOD2", lod2_list)):
        children = []
        seen = {}
        for idx, (V, F, UV, set_id) in enumerate(lod_meshes):
            node_name = f"m_{set_id}"
            if node_name in seen:
                seen[node_name] += 1
                node_name = f"{node_name}_{seen[node_name]}"
            else:
                seen[node_name] = 0
            children.append(gb.add_mesh_node(node_name, V, F, UV, set_id))
        lod_roots.append(gb.add_node({"name": lod_name, "children": children}))
    data = gb.to_glb(asset_id, lod_roots)

    out_dir = ROOT / "godot" / "assets" / "library" / "assets" / cfg["category"]
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / f"{asset_id}.glb"
    out_path.write_bytes(data)

    tri_counts = {
        "lod0": int(sum(len(m[1]) for m in lod0.values())),
        "lod1": int(sum(len(m[1]) for m in lod1.values())),
        "lod2": int(sum(len(m[1]) for m in lod2.values())),
    }
    dims = [round(float(v), 4) for v in (hi - lo)]
    center = [round(float(v), 4) for v in ((hi + lo) * 0.5)]
    entry = {
        "id": asset_id,
        "category": cfg["category"],
        "path": f"res://assets/library/assets/{cfg['category']}/{asset_id}.glb",
        "dimensions_m": dims,
        "center_m": center,
        "pivot": cfg.get("pivot", "floor_center"),
        "pivot_offset_m": [0.0, 0.0, 0.0],
        "lod": {"lod1_begin": cfg.get("lod1_begin", 7.0), "lod2_begin": cfg.get("lod2_begin", 16.0)},
        "triangles": tri_counts,
        "materials": sorted(lod0.keys()),
        "collision_proxy": False,
        "collision_boxes": [],
        "sha256": _sha256(out_path),
        "bytes": out_path.stat().st_size,
        "license": "CC0-1.0 (Poly Haven; composite/decimation/UV remap by this script)",
        "generator": "scripts/gate9/import_polyhaven.py",
        "import_note": cfg.get("note", ""),
        "imported": False,
    }
    assetlib._upsert_manifest(entry)
    print(f"[ph] {asset_id:26s} dims={dims} lod0={tri_counts['lod0']:5d} lod1={tri_counts['lod1']:5d} lod2={tri_counts['lod2']:5d} mats={sorted(lod0.keys())} bytes={entry['bytes']}")
    return entry


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    only = [x for x in args.only.split(",") if x]
    for asset_id, cfg in ASSETS.items():
        if only and asset_id not in only:
            continue
        build_asset(asset_id, cfg)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
