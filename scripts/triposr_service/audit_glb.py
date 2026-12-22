"""审计 TripoSR 生成的 GLB：NORMAL 属性 + 绕序方向。用法: python audit_glb.py <path>"""
import io
import json
import struct
import sys

import trimesh

path = sys.argv[1] if len(sys.argv) > 1 else "/tmp/smoke.glb"
with open(path, "rb") as f:
    data = f.read()

# Parse the FIRST chunk (JSON) per glTF spec: 12-byte header, then chunk header.
magic, _ver, _total = struct.unpack("<4sII", data[:12])
assert magic == b"glTF", "not a GLB"
chunk_len, chunk_type = struct.unpack("<I4s", data[12:20])
assert chunk_type == b"JSON", "first chunk is not JSON"
j = json.loads(data[20 : 20 + chunk_len])
attrs = [p["attributes"] for m in j["meshes"] for p in m["primitives"]]
print("glTF attributes:", attrs)

loaded = trimesh.load(io.BytesIO(data), file_type="glb")
geoms = list(loaded.geometry.values()) if hasattr(loaded, "geometry") else [loaded]
for g in geoms:
    print(
        f"volume={g.volume:.4f} (>0 = winding outward) watertight={g.is_watertight} "
        f"verts={len(g.vertices)} faces={len(g.faces)}"
    )
