"""TripoSR GLB up-axis normalisation.

TripoSR's canonical triplane frame is Z-up with the photographed side toward
+X (camera frame: right=+Y, up=+Z, looking along -X). glTF is Y-up with the
asset front toward +Z, so exporting the trimesh straight to GLB leaves every
generated model tipped 90 degrees (and turned sideways) in every Y-up viewer
(three.js preview, Godot hall). The Godot loader used to guess a fix from the
bounding-box aspect ratio, which only worked for tall objects and left flat
vessels standing on their rim.

We instead bake the canonical conversion into the file at generation time:
wrap the scene root nodes in one node rotated by Ry(-90) * Rx(-90), which maps
old +X (photo front) -> +Z, old +Y (right) -> +X, old +Z (up) -> +Y, and stamp
``asset.extras.up_axis_fixed`` so Godot's loader skips its aspect heuristic.
Idempotent: files already carrying the current marker are returned unchanged;
files carrying the earlier Rx-only wrapper are upgraded in place.
"""
from __future__ import annotations

import json
import struct
from pathlib import Path

_GLB_MAGIC = b"glTF"
_JSON_CHUNK = 0x4E4F534A
MARKER = "y-up + front +Z (TripoSR z-up: baked Ry-90 x Rx-90)"
# Ry(-90) * Rx(-90): old +X -> +Z, old +Y -> +X, old +Z -> +Y.
_TARGET_ROTATION = [-0.5, -0.5, -0.5, 0.5]
_WRAPPER_NAME = "TripoSR_YUp"


def _read_chunks(data: bytes) -> list[tuple[int, bytes]]:
    if len(data) < 12 or data[:4] != _GLB_MAGIC:
        raise ValueError("not a GLB file")
    version, total = struct.unpack("<II", data[4:12])
    if version != 2:
        raise ValueError(f"unsupported GLB version {version}")
    chunks: list[tuple[int, bytes]] = []
    offset = 12
    end = min(total, len(data))
    while offset + 8 <= end:
        length, chunk_type = struct.unpack("<II", data[offset : offset + 8])
        offset += 8
        chunk_data = data[offset : offset + length]
        offset += length
        chunks.append((chunk_type, chunk_data))
    return chunks


def _write_chunks(chunks: list[tuple[int, bytes]]) -> bytes:
    body = bytearray()
    for chunk_type, chunk_data in chunks:
        pad = (4 - len(chunk_data) % 4) % 4
        padded = chunk_data + (b" " if chunk_type == _JSON_CHUNK else b"\x00") * pad
        body.extend(struct.pack("<II", len(padded), chunk_type))
        body.extend(padded)
    return _GLB_MAGIC + struct.pack("<II", 2, 12 + len(body)) + bytes(body)


def _encode(doc: dict, chunks: list[tuple[int, bytes]], json_index: int) -> bytes:
    raw = json.dumps(doc, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    chunks = list(chunks)
    chunks[json_index] = (_JSON_CHUNK, raw)
    return _write_chunks(chunks)


def normalize_triposr_glb_bytes(data: bytes) -> bytes:
    """Bake Z-up/front+X -> Y-up/front+Z into a TripoSR GLB and stamp the marker."""
    chunks = _read_chunks(data)
    json_index = -1
    doc = None
    for index, (chunk_type, chunk_data) in enumerate(chunks):
        if chunk_type == _JSON_CHUNK:
            json_index = index
            doc = json.loads(chunk_data.decode("utf-8"))
            break
    if json_index < 0 or not isinstance(doc, dict):
        raise ValueError("GLB has no JSON chunk")
    asset = doc.setdefault("asset", {})
    extras = asset.get("extras")
    if isinstance(extras, dict) and extras.get("up_axis_fixed"):
        if extras.get("up_axis_fixed") == MARKER:
            return data
        # Upgrade our own earlier Rx-only wrapper; leave other producers' files
        # (mview2glb scans etc.) untouched.
        wrapper = next(
            (
                node
                for node in doc.get("nodes", [])
                if isinstance(node, dict) and node.get("name") == _WRAPPER_NAME
            ),
            None,
        )
        if wrapper is None:
            return data
        wrapper["rotation"] = list(_TARGET_ROTATION)
        extras["up_axis_fixed"] = MARKER
        return _encode(doc, chunks, json_index)

    scenes = doc.get("scenes") or [{}]
    scene = scenes[0] if isinstance(scenes[0], dict) else {}
    roots = list(scene.get("nodes") or [])
    if roots:
        nodes = doc.setdefault("nodes", [])
        wrapper_index = len(nodes)
        nodes.append(
            {
                "name": _WRAPPER_NAME,
                "rotation": list(_TARGET_ROTATION),
                "children": roots,
            }
        )
        scene["nodes"] = [wrapper_index]
        if not doc.get("scenes"):
            doc["scenes"] = [scene]
    if not isinstance(extras, dict):
        extras = {}
        asset["extras"] = extras
    extras["up_axis_fixed"] = MARKER
    if "scene" not in doc and doc.get("scenes"):
        doc["scene"] = 0
    return _encode(doc, chunks, json_index)


def normalize_triposr_glb_file(path: Path | str) -> bool:
    """Normalise one GLB in place. Returns True when the file was rewritten."""
    target = Path(path)
    original = target.read_bytes()
    updated = normalize_triposr_glb_bytes(original)
    if updated == original:
        return False
    target.write_bytes(updated)
    return True
