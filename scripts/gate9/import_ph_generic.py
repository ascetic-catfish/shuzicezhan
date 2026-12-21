"""Batch-import CC0 models into the Gate 9 asset library.

Sources:
  * Poly Haven 1K glTF folders under ``tmp/ph_assets/<id>/`` (downloaded by
    ``tmp/ph_assets/download.py``). Poly Haven tree scans already ship LOD0/1/2
    node groups inside the glTF; those LOD buckets are reused instead of
    decimating from scratch (only LOD0 is decimated down to the target budget,
    LOD1/LOD2 are trimmed to ratio targets).
  * External CC0 single-file GLBs (grab3d.com, mint.gg, ...) placed at
    ``tmp/ph_assets/<id>/<id>.glb``; they are unpacked into glTF + textures and
    processed by the same pipeline.

For every asset the script:
  * buckets geometry per material and per source LOD,
  * decimates to ``faces: [lod0, lod1, lod2]`` targets via fast_simplification
    with nearest-vertex UV transfer (scipy cKDTree),
  * extracts albedo / normal / roughness (+ AO from ARM) into
    ``godot/assets/library/materials/<set_id>/`` and registers them in the
    materials manifest; PNG albedo with a real alpha channel (or ``luma_alpha``
    card materials) is stored as ``albedo.png`` with ``alpha_scissor: true``,
  * writes the LOD0/LOD1/LOD2 GLB into the assets library and upserts the
    assets manifest.

Run:  .venv/Scripts/python.exe scripts/gate9/import_ph_generic.py --only id,id
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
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

SPECIAL = {
    "special_glass_clear",
    "special_glass_frosted",
    "special_diffuser_warm",
    "special_blackout",
    "special_foliage_green",
    "special_screen_lit",
    "special_ring_glow",
}


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def _slug(name: str) -> str:
    s = re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")
    return s[:28] or "mat"


# ---------------------------------------------------------------------------
# GLB unpacking (external single-file sources)
# ---------------------------------------------------------------------------
def ensure_gltf(model: str) -> Path:
    folder = PH_ROOT / model
    gltf_path = folder / f"{model}.gltf"
    if gltf_path.exists():
        return gltf_path
    glb_path = folder / f"{model}.glb"
    if not glb_path.exists():
        raise FileNotFoundError(f"no {model}.gltf or {model}.glb under {folder}")
    data = glb_path.read_bytes()
    magic, version, total = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2
    offset = 12
    json_data = None
    bin_data = b""
    while offset < total:
        length, ctype = struct.unpack_from("<I4s", data, offset)
        chunk = data[offset + 8: offset + 8 + length]
        if ctype == b"JSON":
            json_data = json.loads(chunk.decode("utf-8"))
        elif ctype == b"BIN\x00":
            bin_data = chunk
        offset += 8 + length
        offset = (offset + 3) & ~3
    if json_data is None:
        raise RuntimeError(f"{model}.glb has no JSON chunk")
    (folder / "textures").mkdir(exist_ok=True)
    bin_path = folder / f"{model}.bin"
    bin_path.write_bytes(bin_data)
    buffers = json_data.get("buffers", [])
    for buffer in buffers:
        if "uri" not in buffer:
            buffer["uri"] = bin_path.name
    images = json_data.get("images", [])
    for index, image in enumerate(images):
        if "uri" in image:
            continue
        bv = json_data["bufferViews"][image["bufferView"]]
        blob = bin_data[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
        ext = {"image/png": "png", "image/jpeg": "jpg"}.get(image.get("mimeType", "image/png"), "png")
        rel = f"textures/image_{index}.{ext}"
        (folder / rel).write_bytes(blob)
        image["uri"] = rel
        image.pop("bufferView", None)
    gltf_path.write_text(json.dumps(json_data), encoding="utf-8")
    print(f"  [unpack] {model}: {len(images)} embedded textures -> {folder}")
    return gltf_path


# ---------------------------------------------------------------------------
# Source loading with Poly Haven LOD grouping
# ---------------------------------------------------------------------------
def load_buckets(model: str) -> dict:
    """Return {(lod_index, material_name): {v,f,uv,n}} in world coordinates."""
    import trimesh

    gltf_path = ensure_gltf(model)
    scene = trimesh.load(gltf_path, process=False)
    buckets: dict = {}

    def push(key, V, F, UV):
        b = buckets.setdefault(key, {"v": [], "f": [], "uv": [], "n": 0})
        b["v"].append(V)
        b["f"].append(F + b["n"])
        b["uv"].append(UV)
        b["n"] += len(V)

    mats = [m.get("name") or f"mat_{i}" for i, m in enumerate(
        json.loads(gltf_path.read_text(encoding="utf-8")).get("materials", []))]

    if isinstance(scene, trimesh.Trimesh):
        nodes = [("__single__", np.eye(4), scene)]
    else:
        nodes = []
        for node in scene.graph.nodes_geometry:
            T, gname = scene.graph[node]
            nodes.append((node, np.asarray(T, dtype=float), scene.geometry[gname]))

    used = set()
    for node_name, T, geom in nodes:
        mat = getattr(geom.visual, "material", None)
        mat_name = getattr(mat, "name", None) if mat is not None else None
        if mat_name is None and len(mats) == 1:
            mat_name = mats[0]
        if mat_name is None:
            raise RuntimeError(f"{model}: unnamed material on node {node_name}")
        used.add(mat_name)
        lod = 0
        up = node_name.upper()
        if "LOD2" in up:
            lod = 2
        elif "LOD1" in up:
            lod = 1
        elif "LOD0" in up:
            lod = 0
        V = trimesh.transform_points(np.asarray(geom.vertices, dtype=np.float64), T)
        F = np.asarray(geom.faces, dtype=np.int64)
        uv = getattr(geom.visual, "uv", None)
        UV = np.asarray(uv, dtype=np.float64) if uv is not None else np.zeros((len(V), 2))
        push((lod, mat_name), V, F, UV)
    return buckets, sorted(used)


def _compact(V, F, UV):
    V = np.asarray(V, dtype=np.float64)
    F = np.asarray(F, dtype=np.int64)
    UV = np.asarray(UV, dtype=np.float64)
    if len(F) == 0:
        return V[:0], F[:0], UV[:0]
    used, inv = np.unique(F.reshape(-1), return_inverse=True)
    return V[used], inv.reshape(-1, 3).astype(np.int64), UV[used]


def _nearest_uv_kd(new_v: np.ndarray, old_v: np.ndarray, old_uv: np.ndarray) -> np.ndarray:
    from scipy.spatial import cKDTree

    tree = cKDTree(old_v.astype(np.float32))
    _, idx = tree.query(new_v.astype(np.float32), workers=-1)
    return old_uv[idx]


def simplify_mesh(V, F, UV, target_faces: int, preserve_border: bool = True):
    """Quadric decimate first; when it stalls (isolated-triangle foliage
    cannot collapse below ~5% of source), fall back to grid-weld clustering
    so the LOD budget is actually met. UVs are always re-transferred from the
    untouched source mesh by nearest-vertex lookup."""
    import fast_simplification

    V, F, UV = _compact(V, F, UV)
    if target_faces <= 0 or len(F) <= int(target_faces * 1.06):
        return V, F, UV
    ratio = min(max(1.0 - float(target_faces) / float(len(F)), 0.05), 0.995)
    v2 = V
    f2 = F
    try:
        v2, f2 = fast_simplification.simplify(
            np.ascontiguousarray(V, dtype=np.float64),
            np.ascontiguousarray(F, dtype=np.int32),
            target_reduction=ratio,
            agg=7.0,
            preserve_border=preserve_border,
        )
    except Exception as exc:
        print(f"  [warn] simplify failed ({exc}); keeping source mesh", flush=True)
    v2 = np.asarray(v2, dtype=np.float64)
    f2 = np.asarray(f2, dtype=np.int64)
    if len(f2) == 0:
        return V, F, UV
    if len(f2) > int(target_faces * 1.35):
        # Quadric stalled: weld vertices on an adaptive grid (handles clouds
        # of disconnected leaf triangles), then re-transfer UVs.
        mesh = assetlib.Mesh(v2, f2.reshape(-1, 3))
        mesh = assetlib.cluster_decimate(mesh, target_faces)
        v2 = np.asarray(mesh.vertices, dtype=np.float64)
        f2 = np.asarray(mesh.faces, dtype=np.int64).reshape(-1, 3)
        if len(f2) == 0:
            return V, F, UV
    v2, f2, _ = _compact(v2, f2, np.zeros((len(v2), 2)))
    uv2 = _nearest_uv_kd(v2, V, UV)
    return v2, f2, uv2


# ---------------------------------------------------------------------------
# Material sets
# ---------------------------------------------------------------------------
def _gltf_material_meta(model: str) -> dict:
    """{mat_name: {base, mr, normal, alpha_mode, double_sided}}"""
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
    for mat_index, mat in enumerate(gltf.get("materials", [])):
        pbr = mat.get("pbrMetallicRoughness", {})
        mat_name = mat.get("name") or f"mat_{mat_index}"
        out[mat_name] = {
            "base": image_uri((pbr.get("baseColorTexture") or {}).get("index")),
            "mr": image_uri((pbr.get("metallicRoughnessTexture") or {}).get("index")),
            "normal": image_uri((mat.get("normalTexture") or {}).get("index")),
            "alpha_mode": mat.get("alphaMode", "OPAQUE"),
            "double_sided": bool(mat.get("doubleSided", False)),
        }
    return out


def build_material_set(set_id: str, model: str, mat_name: str, cfg: dict) -> None:
    if set_id in SPECIAL:
        return
    folder = PH_ROOT / model
    meta = _gltf_material_meta(model)[mat_name]
    out_dir = MAT_ROOT / set_id
    out_dir.mkdir(parents=True, exist_ok=True)
    maps = {}
    alpha_scissor = False

    def register(key: str, filename: str, data: bytes):
        (out_dir / filename).write_bytes(data)
        maps[key] = {
            "file": filename,
            "path": f"res://assets/library/materials/{set_id}/{filename}",
            "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
        }

    if not meta.get("base"):
        # Solid-colour material (no texture): register a colour-only set the
        # runtime material builder applies via albedo_color.
        import io as _io
        manifest = json.loads(MAT_MANIFEST.read_text(encoding="utf-8"))
        gltf = json.loads((folder / f"{model}.gltf").read_text(encoding="utf-8"))
        factor = [0.72, 0.70, 0.66]
        for mat in gltf.get("materials", []):
            if mat.get("name") == mat_name:
                factor = list(mat.get("pbrMetallicRoughness", {}).get("baseColorFactor", factor))[:3]
                break
        entry = {
            "set_id": set_id,
            "status": "ok",
            "resolution": "1K",
            "world_repeat_m": 1.0,
            "metallic": 0.0,
            "roughness": 0.75,
            "cull_disabled": True,
            "normal_scale": 1.0,
            "albedo_color": [round(float(c), 4) for c in factor],
            "maps": {},
            "source": cfg.get("license", "Poly Haven (CC0-1.0)"),
            "source_model": model,
            "source_material": mat_name,
            "source_url": cfg.get("source_url", f"https://polyhaven.com/a/{model}"),
            "generator": "scripts/gate9/import_ph_generic.py",
        }
        sets = manifest.get("sets", [])
        for i, existing in enumerate(sets):
            if existing.get("set_id") == set_id:
                sets[i] = entry
                break
        else:
            sets.append(entry)
        manifest["sets"] = sets
        MAT_MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        return
    base_raw = (folder / meta["base"]).read_bytes()
    base_img = Image.open(folder / meta["base"])
    alpha_mode = meta.get("alpha_mode", "OPAQUE")
    needs_alpha = alpha_mode in ("MASK", "BLEND")

    if needs_alpha and base_img.mode in ("RGBA", "LA", "PA"):
        import io as _io
        rgba = base_img.convert("RGBA")
        buf = _io.BytesIO()
        rgba.save(buf, format="PNG", optimize=True)
        register("albedo", "albedo.png", buf.getvalue())
        alpha_scissor = True
    elif needs_alpha and cfg.get("luma_alpha", False):
        import io as _io
        lum = np.asarray(base_img.convert("L"), dtype=np.float32) / 255.0
        # Smoothstep on luminance: PH card textures sit on a pure black page.
        alpha = np.clip((lum - 0.22) / 0.28, 0.0, 1.0)
        rgba = np.dstack([np.asarray(base_img.convert("RGB")), (alpha * 255).astype(np.uint8)])
        buf = _io.BytesIO()
        Image.fromarray(rgba, "RGBA").save(buf, format="PNG", optimize=True)
        register("albedo", "albedo.png", buf.getvalue())
        alpha_scissor = True
    else:
        register("albedo", "albedo.jpg", base_raw)

    metallic = 0.0
    if meta.get("normal"):
        register("normal", "normal.jpg", (folder / meta["normal"]).read_bytes())
    if meta.get("mr"):
        img = Image.open(folder / meta["mr"]).convert("RGB")
        r, g, b = img.split()
        import io as _io
        buf = _io.BytesIO()
        g.save(buf, format="JPEG", quality=92)
        register("roughness", "roughness.jpg", buf.getvalue())
        mr_name = meta["mr"]
        if "_arm_" in mr_name.lower() or mr_name.lower().endswith("arm_1k.jpg") or mr_name.lower().endswith("arm_2k.jpg"):
            buf = _io.BytesIO()
            r.save(buf, format="JPEG", quality=90)
            register("ao", "ao.jpg", buf.getvalue())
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
        "source": cfg.get("license", "Poly Haven (CC0-1.0)"),
        "source_model": model,
        "source_material": mat_name,
        "source_url": cfg.get("source_url", f"https://polyhaven.com/a/{model}"),
        "generator": "scripts/gate9/import_ph_generic.py",
    }
    if alpha_scissor:
        entry["alpha_scissor"] = True
        entry["alpha_scissor_threshold"] = 0.45
    sets = manifest.get("sets", [])
    for i, existing in enumerate(sets):
        if existing.get("set_id") == set_id:
            sets[i] = entry
            break
    else:
        sets.append(entry)
    manifest["sets"] = sets
    MAT_MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


# ---------------------------------------------------------------------------
# Asset build
# ---------------------------------------------------------------------------
def transform_matrix(cfg: dict) -> tuple:
    """(scale, yaw_deg, translate) from cfg."""
    return (
        cfg.get("scale", [1.0, 1.0, 1.0]),
        float(cfg.get("yaw", 0.0)),
        cfg.get("translate", [0.0, 0.0, 0.0]),
    )


def apply_transform(V, F, UV, cfg: dict):
    scale, yaw, translate = transform_matrix(cfg)
    V = np.asarray(V, dtype=np.float64) * np.asarray(scale, dtype=np.float64)
    if abs(yaw) > 1e-9:
        a = np.radians(yaw)
        c, s = np.cos(a), np.sin(a)
        V = V @ np.array([[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]], dtype=np.float64).T
    V = V + np.asarray(translate, dtype=np.float64)
    return V, F, UV


def build_asset(asset_id: str, cfg: dict) -> dict:
    model = cfg["source"]
    mats_cfg = cfg.get("mats", {})  # gltf material name -> set id override

    buckets, used_mats = load_buckets(model)
    lods_present = sorted({k[0] for k in buckets})
    faces = cfg.get("faces", [4000])
    if len(faces) == 1:
        targets = [faces[0], max(200, int(faces[0] * 0.35)), max(80, int(faces[0] * 0.12))]
    else:
        targets = list(faces) + [max(80, int(faces[-1] * 0.4))] * (3 - len(faces))

    # Map every source material to a library set id.
    set_of = {}
    for mat_name in used_mats:
        if mat_name in mats_cfg:
            set_of[mat_name] = mats_cfg[mat_name]
        elif len(used_mats) == 1:
            set_of[mat_name] = cfg.get("set_prefix", "ph_") + model
        else:
            set_of[mat_name] = f"{cfg.get('set_prefix', 'ph_')}{model}_{_slug(mat_name)}"

    # Build material sets (textures) first.
    for mat_name in used_mats:
        build_material_set(set_of[mat_name], model, mat_name, cfg)

    # Per-LOD merged meshes per set id, in asset-local space.
    lod_meshes: dict = {}
    pivot = cfg.get("pivot", "floor_center")
    keep_border = bool(cfg.get("preserve_border", True))
    all_lo = None
    all_hi = None
    for (lod, mat_name), b in sorted(buckets.items()):
        V, F, UV = _compact(np.vstack(b["v"]), np.vstack(b["f"]), np.vstack(b["uv"]))
        V, F, UV = apply_transform(V, F, UV, cfg)
        lo = V.min(axis=0)
        hi = V.max(axis=0)
        all_lo = lo if all_lo is None else np.minimum(all_lo, lo)
        all_hi = hi if all_hi is None else np.maximum(all_hi, hi)
        key = (lod, set_of[mat_name])
        slot = lod_meshes.setdefault(key, {"v": [], "f": [], "uv": [], "n": 0})
        slot["v"].append(V)
        slot["f"].append(F + slot["n"])
        slot["uv"].append(UV)
        slot["n"] += len(V)

    if pivot == "floor_center":
        offset = np.array([(all_lo[0] + all_hi[0]) * 0.5, all_lo[1], (all_lo[2] + all_hi[2]) * 0.5])
    elif pivot == "ceiling_hang":
        offset = np.array([(all_lo[0] + all_hi[0]) * 0.5, all_hi[1], (all_lo[2] + all_hi[2]) * 0.5])
    elif pivot == "none":
        offset = np.zeros(3)
    else:
        raise ValueError(pivot)

    # Build the three output LOD levels.
    out_lods = {0: {}, 1: {}, 2: {}}
    for (lod, set_id), b in sorted(lod_meshes.items()):
        V, F, UV = _compact(np.vstack(b["v"]), np.vstack(b["f"]), np.vstack(b["uv"]))
        V = V - offset
        target = targets[min(lod, 2)]
        if lod == 0 and len(lods_present) > 1:
            # Poly Haven LOD0 is the full scan: decimate hard to budget.
            V, F, UV = simplify_mesh(V, F, UV, targets[0], keep_border)
            out_lods[0][set_id] = (V, F, UV)
        else:
            V, F, UV = simplify_mesh(V, F, UV, target, keep_border)
            out_lods[min(lod, 2)][set_id] = (V, F, UV)
    # Fill gaps: if a source LOD level is missing, derive it by decimating
    # the previous level again (single-LOD models keep the LOD budget).
    for level in (1, 2):
        if not out_lods[level]:
            for set_id, (V, F, UV) in list(out_lods[level - 1].items()):
                out_lods[level][set_id] = simplify_mesh(V, F, UV, targets[level], keep_border)

    gb = assetlib._GltfBuilder()
    lod_roots = []
    for lod_name, level in (("LOD0", 0), ("LOD1", 1), ("LOD2", 2)):
        children = []
        seen = {}
        for set_id in sorted(out_lods[level].keys()):
            V, F, UV = out_lods[level][set_id]
            if len(F) == 0:
                continue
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
        f"lod{level}": int(sum(len(m[1]) for m in out_lods[level].values()))
        for level in (0, 1, 2)
    }
    dims = [round(float(v), 4) for v in (all_hi - all_lo)]
    entry = {
        "id": asset_id,
        "category": cfg["category"],
        "path": f"res://assets/library/assets/{cfg['category']}/{asset_id}.glb",
        "dimensions_m": dims,
        "center_m": [round(float(v), 4) for v in ((all_hi + all_lo) * 0.5)],
        "pivot": pivot,
        "pivot_offset_m": [0.0, 0.0, 0.0],
        "lod": {
            "lod1_begin": cfg.get("lod1_begin", 7.0),
            "lod2_begin": cfg.get("lod2_begin", 16.0),
        },
        "triangles": tri_counts,
        "materials": sorted({set_of[m] for m in used_mats if set_of[m] not in SPECIAL}),
        "collision_proxy": False,
        "collision_boxes": [],
        "sha256": _sha256(out_path),
        "bytes": out_path.stat().st_size,
        "license": cfg.get("license", "CC0-1.0 (Poly Haven)"),
        "generator": "scripts/gate9/import_ph_generic.py",
        "import_note": cfg.get("note", ""),
        "imported": False,
    }
    assetlib._upsert_manifest(entry)
    print(
        f"[phg] {asset_id:30s} dims={dims} lod0={tri_counts['lod0']:6d} "
        f"lod1={tri_counts['lod1']:6d} lod2={tri_counts['lod2']:6d} "
        f"mats={entry['materials']} bytes={entry['bytes']}",
        flush=True,
    )
    return entry


# ---------------------------------------------------------------------------
# Registry
# ---------------------------------------------------------------------------
ASSETS: dict = {}

#: Organic scans (foliage, rocks, grass tufts) are clouds of isolated
#: triangles; preserving open borders blocks every collapse, so they must
#: decimate with borders collapsible.
ORGANIC_SOURCES = (
    "tree_", "shrub_", "grass_", "fern_", "potted_", "planter_",
    "rock", "sand_", "bamboo", "island_tree", "jacaranda", "fir_tree",
    "pine_tree", "searsia", "pachira", "anthurium", "calathea",
)


def register(asset_id: str, **cfg) -> None:
    if "preserve_border" not in cfg:
        source = cfg.get("source", "")
        cfg["preserve_border"] = not source.startswith(ORGANIC_SOURCES)
    ASSETS[asset_id] = cfg


PH = "CC0-1.0 (Poly Haven)"
GRAB3D = "CC0-1.0 (grab3d.com)"
MINT = "CC0-1.0 (mint.gg)"

# --- Trees (hero scans; Poly Haven ships LOD0/1/2 which we reuse) -----------
register("tree_jacaranda_01", source="jacaranda_tree", category="nature",
         faces=[150000, 30000, 6000], lod1_begin=9.0, lod2_begin=24.0, license=PH)
register("tree_island_01", source="island_tree_01", category="nature",
         faces=[120000, 25000, 5000], lod1_begin=9.0, lod2_begin=24.0, license=PH)
register("tree_island_02", source="island_tree_02", category="nature",
         faces=[120000, 25000, 5000], lod1_begin=9.0, lod2_begin=24.0, license=PH)
register("tree_island_03", source="island_tree_03", category="nature",
         faces=[120000, 25000, 5000], lod1_begin=9.0, lod2_begin=24.0, license=PH)
register("tree_fir_01", source="fir_tree_01", category="nature",
         faces=[100000, 22000, 4600], lod1_begin=9.0, lod2_begin=24.0, license=PH)
register("tree_pine_01", source="pine_tree_01", category="nature",
         faces=[110000, 24000, 5000], lod1_begin=9.0, lod2_begin=24.0, license=PH)
register("tree_small_02", source="tree_small_02", category="nature",
         faces=[30000, 7000, 2000], lod1_begin=7.0, lod2_begin=18.0, license=PH)

# --- Shrubs / grass / ground cover ------------------------------------------
register("shrub_a_01", source="shrub_01", category="nature", faces=[9000, 2400, 700], license=PH)
register("shrub_b_01", source="shrub_02", category="nature", faces=[9000, 2400, 700], license=PH)
register("shrub_c_01", source="shrub_03", category="nature", faces=[9000, 2400, 700], license=PH)
register("shrub_d_01", source="shrub_04", category="nature", faces=[9000, 2400, 700], license=PH)
register("grass_tuft_01", source="grass_medium_01", category="nature", faces=[5000, 1400, 450], license=PH)
register("grass_tuft_02", source="grass_medium_02", category="nature", faces=[5000, 1400, 450], license=PH)
register("fern_01", source="fern_02", category="nature", faces=[10000, 2800, 800], license=PH)

# --- Potted plants / planters ------------------------------------------------
register("potted_plant_a_01", source="potted_plant_01", category="plants", faces=[14000, 3800, 1100], license=PH)
register("potted_plant_b_01", source="potted_plant_02", category="plants", faces=[14000, 3800, 1100], license=PH)
register("potted_plant_c_01", source="potted_plant_04", category="plants", faces=[12000, 3400, 1000], license=PH)
register("potted_anthurium_01", source="anthurium_botany_01", category="plants", faces=[14000, 3800, 1100], license=PH)
register("potted_calathea_01", source="calathea_orbifolia_01", category="plants", faces=[14000, 3800, 1100], license=PH)
register("potted_pachira_01", source="pachira_aquatica_01", category="plants", faces=[18000, 5000, 1500], license=PH)
register("planter_box_a_01", source="planter_box_01", category="plants", faces=[12000, 3400, 1000], license=PH)
register("planter_box_b_01", source="planter_box_02", category="plants", faces=[12000, 3400, 1000], license=PH)
register("planter_box_c_01", source="planter_box_03", category="plants", faces=[12000, 3400, 1000], license=PH)
register("planter_pot_clay_01", source="planter_pot_clay", category="plants", faces=[6000, 1800, 600], license=PH)

# --- Furniture ---------------------------------------------------------------
register("bench_painted_wood_01", source="painted_wooden_bench", category="furniture",
         faces=[4200, 1450, 520], license=PH)
register("bench_street_modular_01", source="modular_street_seating", category="furniture",
         faces=[4800, 1600, 580], license=PH)
register("ottoman_upholstered_01", source="Ottoman_01", category="furniture",
         faces=[3600, 1250, 460], license=PH)
register("sofa_leather_01", source="sofa_02", category="furniture", faces=[6200, 2100, 740], license=PH)
register("lounge_chair_midcentury_01", source="mid_century_lounge_chair", category="furniture",
         faces=[5200, 1750, 620], license=PH)
register("arm_chair_modern_01", source="modern_arm_chair_01", category="furniture",
         faces=[4200, 1450, 520], license=PH)
register("coffee_table_wood_01", source="CoffeeTable_01", category="furniture",
         faces=[3000, 1050, 380], license=PH)
register("coffee_table_modern_01", source="modern_coffee_table_01", category="furniture",
         faces=[3000, 1050, 380], license=PH)
register("side_table_01", source="side_table_01", category="furniture", faces=[10000, 2800, 850], license=PH)
register("side_table_tall_01", source="side_table_tall_01", category="furniture", faces=[10000, 2800, 850], license=PH)
register("console_classic_01", source="ClassicConsole_01", category="furniture",
         faces=[4200, 1450, 520], license=PH)
register("stool_metal_a_01", source="metal_stool_01", category="furniture", faces=[10000, 2800, 850], license=PH)
register("stool_metal_b_01", source="metal_stool_02", category="furniture", faces=[10000, 2800, 850], license=PH)
register("stool_metal_c_01", source="metal_stool_03", category="furniture", faces=[10000, 2800, 850], license=PH)
register("table_wood_01", source="WoodenTable_01", category="furniture", faces=[3200, 1100, 400], license=PH)
register("table_round_wood_01", source="round_wooden_table_01", category="furniture",
         faces=[3000, 1050, 380], license=PH)
register("shelf_steel_frame_01", source="steel_frame_shelves_01", category="furniture",
         faces=[3600, 1250, 460], license=PH)
register("shelf_display_wood_01", source="wooden_display_shelves_01", category="furniture",
         faces=[3600, 1250, 460], license=PH)
register("daybed_vintage_01", source="vintage_day_bed", category="furniture", faces=[6200, 2100, 740], license=PH)
register("basket_wicker_01", source="wicker_basket_01", category="furniture", faces=[9000, 2500, 750], license=PH)

# --- Campus ------------------------------------------------------------------
register("picnic_table_wood_01", source="wooden_picnic_table", category="campus",
         faces=[4200, 1450, 520], license=PH)
register("chalkboard_standing_01", source="standing_chalkboard_01", category="campus",
         faces=[2200, 800, 300], license=PH)

# --- Chinese -----------------------------------------------------------------
register("chinese_sofa_01", source="chinese_sofa", category="chinese", faces=[6600, 2200, 800], license=PH)
register("chinese_commode_01", source="chinese_commode", category="chinese", faces=[4600, 1550, 560], license=PH)
register("chinese_screen_01", source="chinese_screen_panels", category="chinese", faces=[5200, 1750, 620], license=PH)
register("lantern_wood_01", source="wooden_lantern_01", category="chinese", faces=[2200, 800, 300], license=PH)
register("bamboo_grove_01", source="bamboo_grove_grab3d", category="chinese",
         faces=[26000, 7000, 2200], lod1_begin=8.0, lod2_begin=20.0, license=GRAB3D,
         source_url="https://grab3d.com/models/nature/bamboo-grove-cluster")
register("bamboo_clump_01", source="bamboo_clump_mint", category="chinese",
         faces=[16000, 4500, 1400], lod1_begin=7.0, lod2_begin=18.0, license=MINT,
         source_url="https://mint.gg/free-3d-models/bamboo-grove-cluster")
register("bamboo_stalk_01", source="bamboo_stalk_grab3d", category="chinese",
         faces=[15000, 4200, 1300], lod1_begin=7.0, lod2_begin=18.0, license=GRAB3D,
         source_url="https://grab3d.com/models/nature/bamboo-stalk/")

# --- Rocks -------------------------------------------------------------------
register("rock_moss_a_01", source="rock_moss_set_01", category="nature", faces=[12000, 3400, 1000], license=PH)
register("rock_moss_b_01", source="rock_moss_set_02", category="nature", faces=[12000, 3400, 1000], license=PH)
register("rocks_sand_small_01", source="sand_rocks_small_01", category="nature", faces=[9000, 2500, 750], license=PH)
register("rock_07_01", source="rock_07", category="nature", faces=[10000, 2800, 850], license=PH)

# --- Tech ----------------------------------------------------------------------
register("security_cam_a_01", source="security_camera_01", category="tech", faces=[12000, 3400, 1000], license=PH)
register("security_cam_b_01", source="security_camera_02", category="tech", faces=[12000, 3400, 1000], license=PH)
register("microscope_vintage_01", source="vintage_microscope", category="tech", faces=[4200, 1450, 520], license=PH)
register("video_cam_vintage_01", source="vintage_video_camera", category="tech", faces=[3600, 1250, 460], license=PH)
register("tv_vintage_01", source="television_02", category="tech", faces=[4200, 1450, 520], license=PH)
register("multimeter_retro_01", source="retro_multimeter", category="tech", faces=[12000, 3400, 1000], license=PH)
register("coffee_cart_01", source="CoffeeCart_01", category="tech", faces=[7200, 2450, 860], license=PH)

# --- Museum ------------------------------------------------------------------
register("clock_grandfather_01", source="vintage_grandfather_clock_01", category="display",
         faces=[5200, 1750, 620], license=PH)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", default="")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()
    if args.list:
        for key in ASSETS:
            print(key)
        return 0
    only = [x for x in args.only.split(",") if x]
    for asset_id, cfg in ASSETS.items():
        if only and asset_id not in only:
            continue
        try:
            build_asset(asset_id, cfg)
        except Exception as exc:
            print(f"[FAIL] {asset_id}: {exc!r}", flush=True)
            import traceback

            traceback.print_exc()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
