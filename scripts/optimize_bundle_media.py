"""Rebuild a GLB with its embedded textures re-encoded at a bounded resolution.

The 25 museum scans ship 4096x4096 JPEGs (178 MB total) inside the GLB files.
Decoding those in a browser costs 67 MB of VRAM per texture, which is what made
the Web build stutter and drop models. This keeps geometry, materials, samplers
and node structure byte-for-byte, and only rewrites the image payloads:

    python scripts/optimize_bundle_media.py IN.glb OUT.glb --max 2048 --quality 88

Output images are JPEG when the source has no alpha, PNG otherwise. Any image
already at or below `--max` is copied unchanged.
"""

from __future__ import annotations

import argparse
import io
import json
import struct
from pathlib import Path

from PIL import Image

GLB_MAGIC = 0x46546C67
CHUNK_JSON = 0x4E4F534A
CHUNK_BIN = 0x004E4942


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    magic, _version, length = struct.unpack("<III", data[:12])
    if magic != GLB_MAGIC:
        raise SystemExit(f"not a GLB: {path}")
    offset = 12
    doc: dict | None = None
    binary = b""
    while offset + 8 <= length:
        chunk_len, chunk_type = struct.unpack("<II", data[offset : offset + 8])
        payload = data[offset + 8 : offset + 8 + chunk_len]
        if chunk_type == CHUNK_JSON:
            doc = json.loads(payload.decode("utf-8"))
        elif chunk_type == CHUNK_BIN:
            binary = payload
        offset += 8 + chunk_len
    if doc is None:
        raise SystemExit(f"GLB has no JSON chunk: {path}")
    return doc, binary


def write_glb(path: Path, doc: dict, binary: bytes) -> None:
    json_bytes = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * (-len(json_bytes) % 4)
    binary += b"\x00" * (-len(binary) % 4)
    total = 12 + 8 + len(json_bytes) + (8 + len(binary) if binary else 0)
    out = bytearray()
    out += struct.pack("<III", GLB_MAGIC, 2, total)
    out += struct.pack("<II", len(json_bytes), CHUNK_JSON)
    out += json_bytes
    if binary:
        out += struct.pack("<II", len(binary), CHUNK_BIN)
        out += binary
    path.write_bytes(bytes(out))


def downscale_image(payload: bytes, max_side: int, quality: int) -> tuple[bytes, bool, tuple[int, int]]:
    with Image.open(io.BytesIO(payload)) as image:
        width, height = image.size
        if max(width, height) <= max_side:
            return payload, False, (width, height)
        scale = max_side / float(max(width, height))
        target = (max(1, round(width * scale)), max(1, round(height * scale)))
        resized = image.convert("RGBA" if image.mode in ("RGBA", "LA", "P") else "RGB").resize(
            target, Image.LANCZOS
        )
        buffer = io.BytesIO()
        if resized.mode == "RGBA":
            resized.save(buffer, format="PNG", optimize=True)
        else:
            resized.save(buffer, format="JPEG", quality=quality, optimize=True, progressive=True)
        return buffer.getvalue(), True, target


def rebuild(src: Path, dst: Path, max_side: int, quality: int) -> dict:
    doc, binary = read_glb(src)
    views: list[dict] = doc.get("bufferViews", [])
    images: list[dict] = doc.get("images", [])

    segments: list[bytes] = []
    for view in views:
        start = int(view.get("byteOffset", 0))
        length = int(view["byteLength"])
        segments.append(binary[start : start + length])

    changed = 0
    sizes: list[tuple[int, int]] = []
    for image in images:
        view_index = image.get("bufferView")
        if view_index is None:
            continue
        payload = segments[view_index]
        new_payload, did_change, size = downscale_image(payload, max_side, quality)
        sizes.append(size)
        if did_change:
            segments[view_index] = new_payload
            image["mimeType"] = (
                "image/png" if new_payload[:8] == b"\x89PNG\r\n\x1a\n" else "image/jpeg"
            )
            changed += 1

    blob = bytearray()
    for view, segment in zip(views, segments):
        view["byteOffset"] = len(blob)
        view["byteLength"] = len(segment)
        blob += segment
        blob += b"\x00" * (-len(blob) % 4)

    if doc.get("buffers"):
        doc["buffers"][0]["byteLength"] = len(blob)
    else:
        doc["buffers"] = [{"byteLength": len(blob)}]

    write_glb(dst, doc, bytes(blob))
    return {
        "images": len(images),
        "reencoded": changed,
        "largest_texture": max(sizes) if sizes else None,
        "src_mb": round(src.stat().st_size / 1e6, 2),
        "dst_mb": round(dst.stat().st_size / 1e6, 2),
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("src", type=Path)
    parser.add_argument("dst", type=Path)
    parser.add_argument("--max", type=int, default=2048)
    parser.add_argument("--quality", type=int, default=88)
    args = parser.parse_args()
    report = rebuild(args.src, args.dst, args.max, args.quality)
    print(json.dumps(report, ensure_ascii=False))


if __name__ == "__main__":
    main()