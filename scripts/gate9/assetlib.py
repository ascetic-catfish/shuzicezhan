"""Gate 9 asset library toolkit (numpy-only, no scipy/trimesh dependency).

Every hero asset of the six venues is authored by a generator script that
composes low-poly parts with this toolkit and writes a GLB with:

  root node (asset_id)
    LOD0 -> m_<material_set_id> meshes
    LOD1 -> m_<material_set_id> meshes
    LOD2 -> m_<material_set_id> meshes
    -col -> collision proxy mesh (Godot importer turns it into StaticBody3D)

Conventions:
  * metres, Y up, asset pivot at the functional base point (floor centre for
    furniture, hinge/threshold centre for doors, wall-plane centre for wall
    art, ceiling mount centre for lamps).
  * UVs are box-projected in metres; the runtime material sets
    `uv1_scale = 1 / world_repeat` so texel density stays 512-1024 px/m.
  * Materials are placeholders only (name = material set id); the real PBR
    StandardMaterial3D is applied at runtime from
    `godot/assets/library/materials/manifest.json`.
  * LOD1/LOD2 are cluster-decimated copies; small detail parts can be dropped
    at LOD2. LOD switching distances live in `assets/manifest.json`.

CLI (for asset-family generators):
    from assetlib import AssetBuilder, box, cylinder, lathe, extrude_profile, tube
    builder = AssetBuilder("bench_walnut_01", "furniture", generator=__file__)
    builder.add(box((1.8, 0.06, 0.12), (0, 0.45, 0)), "wood_walnut_veneer")
    builder.finalize()
"""

from __future__ import annotations

import hashlib
import json
import math
import os

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ASSET_ROOT = os.path.join(ROOT, "godot", "assets", "library", "assets")
MATERIAL_MANIFEST = os.path.join(ROOT, "godot", "assets", "library", "materials", "manifest.json")
ASSET_MANIFEST = os.path.join(ASSET_ROOT, "manifest.json")
GENERATOR_LICENSE = "project-authored (procedural geometry, CC0-dedicated)"

#: The 26 shared PBR material sets every asset may reference (see
#: godot/assets/library/materials/manifest.json). Generators must only use
#: these ids so the runtime material library can resolve them.
MATERIAL_SET_IDS = [
    "wall_plaster_warm",
    "wall_plaster_cool",
    "wall_limestone_ashlar",
    "wall_brick_red",
    "wall_brick_gray",
    "wall_concrete_board",
    "wall_terrazzo_white",
    "floor_marble_warm",
    "floor_marble_gray",
    "floor_granite_dark",
    "floor_parquet_walnut",
    "floor_oak_herringbone",
    "floor_terrazzo_speckle",
    "floor_stone_paving",
    "roof_clay_tile",
    "roof_slate_tile",
    "wood_walnut_veneer",
    "wood_oak_plank",
    "wood_teak_slat",
    "metal_brass_brushed",
    "metal_steel_blackened",
    "metal_cast_iron",
    "fabric_velvet_red",
    "fabric_wool_herringbone",
    "fabric_leather_brown",
    "stone_sandstone_carved",
]

#: Runtime-only helper materials (not part of the 26 downloaded PBR sets):
#: clear/frosted glass, warm diffuser emission, and a blackout backing used
#: behind screens and under furniture. AssetLibrary builds them procedurally.
SPECIAL_MATERIAL_IDS = [
    "special_glass_clear",
    "special_glass_frosted",
    "special_diffuser_warm",
    "special_blackout",
    "special_foliage_green",
    "special_screen_lit",
    "special_ring_glow",
]


# ---------------------------------------------------------------------------
# Small math helpers
# ---------------------------------------------------------------------------


def rot_x(degrees: float) -> np.ndarray:
    angle = math.radians(degrees)
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=float)


def rot_y(degrees: float) -> np.ndarray:
    angle = math.radians(degrees)
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=float)


def rot_z(degrees: float) -> np.ndarray:
    angle = math.radians(degrees)
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=float)


def rotation_matrix(rotation) -> np.ndarray:
    if rotation is None:
        return np.eye(3)
    matrix = np.eye(3)
    for axis in rotation:
        matrix = matrix @ axis
    return matrix


def rotation_between(from_vector: np.ndarray, to_vector: np.ndarray) -> np.ndarray:
    """Rodrigues rotation that maps unit `from_vector` onto unit `to_vector`."""
    a = np.asarray(from_vector, dtype=float)
    b = np.asarray(to_vector, dtype=float)
    a = a / np.linalg.norm(a)
    b = b / np.linalg.norm(b)
    cross = np.cross(a, b)
    dot = float(np.clip(np.dot(a, b), -1.0, 1.0))
    if dot > 0.999999:
        return np.eye(3)
    if dot < -0.999999:
        # 180 degrees: pick any perpendicular axis
        axis = np.cross(a, np.array([1.0, 0.0, 0.0]))
        if np.linalg.norm(axis) < 1e-6:
            axis = np.cross(a, np.array([0.0, 1.0, 0.0]))
        axis /= np.linalg.norm(axis)
        return 2.0 * np.outer(axis, axis) - np.eye(3)
    skew = np.array([[0, -cross[2], cross[1]], [cross[2], 0, -cross[0]], [-cross[1], cross[0], 0]])
    return np.eye(3) + skew + skew @ skew * ((1.0 - dot) / (np.dot(cross, cross)))


# ---------------------------------------------------------------------------
# Mesh container
# ---------------------------------------------------------------------------


class Mesh:
    """Indexed triangle mesh (float32 vertices, uint32 faces, optional uv)."""

    __slots__ = ("vertices", "faces", "uvs")

    def __init__(self, vertices, faces, uvs=None):
        self.vertices = np.asarray(vertices, dtype=np.float64).reshape(-1, 3)
        self.faces = np.asarray(faces, dtype=np.int64).reshape(-1, 3)
        if uvs is None:
            self.uvs = None
        else:
            self.uvs = np.asarray(uvs, dtype=np.float64).reshape(-1, 2)

    def copy(self) -> "Mesh":
        return Mesh(self.vertices.copy(), self.faces.copy(), None if self.uvs is None else self.uvs.copy())

    def transform(self, matrix: np.ndarray, translation=None) -> "Mesh":
        self.vertices = self.vertices @ np.asarray(matrix, dtype=float).T
        if translation is not None:
            self.vertices = self.vertices + np.asarray(translation, dtype=float)
        self.uvs = None  # transformed meshes get box-projected UVs later
        return self

    def translated(self, offset) -> "Mesh":
        return self.transform(np.eye(3), offset)

    def rotated(self, degrees=(0.0, 0.0, 0.0), pivot=(0.0, 0.0, 0.0), translate=(0.0, 0.0, 0.0)) -> "Mesh":
        pivot = np.asarray(pivot, dtype=float)
        self.vertices -= pivot
        self.transform(rot_z(degrees[2]) @ rot_y(degrees[1]) @ rot_x(degrees[0]))
        self.vertices += pivot
        self.vertices += np.asarray(translate, dtype=float)
        self.uvs = None
        return self

    def tri_count(self) -> int:
        return int(len(self.faces))

    def bounds(self) -> tuple[np.ndarray, np.ndarray]:
        return self.vertices.min(axis=0), self.vertices.max(axis=0)

    def volume(self) -> float:
        if len(self.faces) == 0:
            return 0.0
        a = self.vertices[self.faces[:, 0]]
        b = self.vertices[self.faces[:, 1]]
        c = self.vertices[self.faces[:, 2]]
        return float(abs(np.sum(np.einsum("ij,ij->i", a, np.cross(b, c))) / 6.0))


def merge(meshes: list[Mesh]) -> Mesh:
    meshes = [mesh for mesh in meshes if mesh is not None and len(mesh.faces) > 0]
    if not meshes:
        return Mesh(np.zeros((0, 3)), np.zeros((0, 3)))
    vertices = []
    faces = []
    offset = 0
    for mesh in meshes:
        vertices.append(mesh.vertices)
        faces.append(mesh.faces + offset)
        offset += len(mesh.vertices)
    return Mesh(np.vstack(vertices), np.vstack(faces))


def fix_orientation(mesh: Mesh) -> Mesh:
    """Flip all faces if the closed mesh has negative signed volume."""
    if len(mesh.faces) == 0:
        return mesh
    a = mesh.vertices[mesh.faces[:, 0]]
    b = mesh.vertices[mesh.faces[:, 1]]
    c = mesh.vertices[mesh.faces[:, 2]]
    signed = float(np.sum(np.einsum("ij,ij->i", a, np.cross(b, c))) / 6.0)
    if signed < 0:
        mesh.faces = mesh.faces[:, [0, 2, 1]]
    return mesh


def vertex_normals(mesh: Mesh) -> np.ndarray:
    if len(mesh.faces) == 0:
        return np.zeros((len(mesh.vertices), 3))
    a = mesh.vertices[mesh.faces[:, 0]]
    b = mesh.vertices[mesh.faces[:, 1]]
    c = mesh.vertices[mesh.faces[:, 2]]
    face_normals = np.cross(b - a, c - a)
    # area weighting is implicit in the un-normalised cross product
    normals = np.zeros_like(mesh.vertices)
    for corner in range(3):
        np.add.at(normals, mesh.faces[:, corner], face_normals)
    lengths = np.linalg.norm(normals, axis=1, keepdims=True)
    lengths[lengths < 1e-12] = 1.0
    return normals / lengths


def box_project_uv(mesh: Mesh, normals: np.ndarray, scale: float = 1.0) -> np.ndarray:
    """Project world-space positions onto the dominant normal plane (metres)."""
    normal = normals.copy()
    normal[np.abs(normal) < 1e-9] = 0.0
    abs_normals = np.abs(normal)
    dominant = np.argmax(abs_normals, axis=1)
    uvs = np.zeros((len(mesh.vertices), 2))
    x = mesh.vertices[:, 0] * scale
    y = mesh.vertices[:, 1] * scale
    z = mesh.vertices[:, 2] * scale
    mask = dominant == 0
    uvs[mask] = np.stack([z[mask], y[mask]], axis=1)
    mask = dominant == 1
    uvs[mask] = np.stack([x[mask], z[mask]], axis=1)
    mask = dominant == 2
    uvs[mask] = np.stack([x[mask], y[mask]], axis=1)
    return uvs


# ---------------------------------------------------------------------------
# Primitives (metres, Y up, base at y=0 unless documented)
# ---------------------------------------------------------------------------


def _rounded_rect_outline(width: float, depth: float, radius: float, segments: int = 3):
    radius = max(0.0, min(radius, min(width, depth) * 0.49))
    points = []
    # corner order: (+x,+z), (+x,-z), (-x,-z), (-x,+z) custom; build CCW in x-z
    corners = [
        (width * 0.5 - radius, depth * 0.5 - radius, 0.0),
        (-width * 0.5 + radius, depth * 0.5 - radius, 90.0),
        (-width * 0.5 + radius, -depth * 0.5 + radius, 180.0),
        (width * 0.5 - radius, -depth * 0.5 + radius, 270.0),
    ]
    for cx, cz, start in corners:
        for step in range(segments + 1):
            angle = math.radians(start + 90.0 * step / segments)
            points.append((cx + math.cos(angle) * radius, cz + math.sin(angle) * radius))
    return points  # CCW seen from +Y


def box(size, position=(0.0, 0.0, 0.0), bevel: float = 0.0, segments: int = 3) -> Mesh:
    """Box with optional rounded vertical edges; base sits at position[1]."""
    width, height, depth = (float(size[0]), float(size[1]), float(size[2]))
    outline = _rounded_rect_outline(width, depth, bevel, segments)
    count = len(outline)
    bottom = np.array([[x, 0.0, z] for x, z in outline])
    top = np.array([[x, height, z] for x, z in outline])
    vertices = np.vstack([bottom, top])
    faces = []
    for index in range(count):
        nxt = (index + 1) % count
        faces.append([index, nxt, nxt + count])
        faces.append([index, nxt + count, index + count])
    # caps (fan from centroid; outline is convex)
    bottom_center = len(vertices)
    vertices = np.vstack([vertices, [0.0, 0.0, 0.0]])
    top_center = len(vertices)
    vertices = np.vstack([vertices, [0.0, height, 0.0]])
    for index in range(count):
        nxt = (index + 1) % count
        faces.append([bottom_center, nxt, index])
        faces.append([top_center, index + count, nxt + count])
    mesh = fix_orientation(Mesh(vertices, faces))
    mesh.translated(position)
    return mesh


def cylinder(radius: float, height: float, position=(0.0, 0.0, 0.0), segments: int = 16, radius_top=None) -> Mesh:
    radius_top = radius if radius_top is None else radius_top
    outline = []
    for index in range(segments):
        angle = math.tau * index / segments
        outline.append((math.cos(angle), math.sin(angle)))
    bottom = np.array([[x * radius, 0.0, z * radius] for x, z in outline])
    top = np.array([[x * radius_top, height, z * radius_top] for x, z in outline])
    vertices = np.vstack([bottom, top, [[0.0, 0.0, 0.0]], [[0.0, height, 0.0]]])
    bottom_center = 2 * segments
    top_center = 2 * segments + 1
    faces = []
    for index in range(segments):
        nxt = (index + 1) % segments
        faces.append([index, nxt, nxt + segments])
        faces.append([index, nxt + segments, index + segments])
        faces.append([bottom_center, nxt, index])
        faces.append([top_center, index + segments, nxt + segments])
    mesh = fix_orientation(Mesh(vertices, faces))
    mesh.translated(position)
    return mesh


def lathe(profile: list[tuple[float, float]], position=(0.0, 0.0, 0.0), segments: int = 20) -> Mesh:
    """Revolve a (radius, y) polyline around the Y axis."""
    rings = []
    for radius, y in profile:
        ring = []
        for index in range(segments):
            angle = math.tau * index / segments
            ring.append([radius * math.cos(angle), y, radius * math.sin(angle)])
        rings.append(np.array(ring))
    vertices = np.vstack(rings)
    faces = []
    for ring_index in range(len(rings) - 1):
        base = ring_index * segments
        nxt_base = (ring_index + 1) * segments
        for index in range(segments):
            nxt = (index + 1) % segments
            a = base + index
            b = base + nxt
            c = nxt_base + nxt
            d = nxt_base + index
            if profile[ring_index][0] < 1e-9 and profile[ring_index + 1][0] < 1e-9:
                continue
            faces.append([a, b, c])
            faces.append([a, c, d])
    # caps when the ending ring has radius > 0
    if profile[0][0] > 1e-9:
        center = len(vertices)
        vertices = np.vstack([vertices, [0.0, profile[0][1], 0.0]])
        for index in range(segments):
            nxt = (index + 1) % segments
            faces.append([center, nxt, index])
    if profile[-1][0] > 1e-9:
        base = (len(rings) - 1) * segments
        center = len(vertices)
        vertices = np.vstack([vertices, [0.0, profile[-1][1], 0.0]])
        for index in range(segments):
            nxt = (index + 1) % segments
            faces.append([center, base + index, base + nxt])
    mesh = fix_orientation(Mesh(vertices, faces))
    mesh.translated(position)
    return mesh


def extrude_profile(profile_xy: list[tuple[float, float]], depth: float, position=(0.0, 0.0, 0.0), closed: bool = True) -> Mesh:
    """Extrude a convex (x,y) profile along Z from 0..depth."""
    profile = np.asarray(profile_xy, dtype=float)
    count = len(profile)
    front = np.column_stack([profile[:, 0], profile[:, 1], np.zeros(count)])
    back = np.column_stack([profile[:, 0], profile[:, 1], np.full(count, depth)])
    vertices = np.vstack([front, back])
    faces = []
    for index in range(count if closed else count - 1):
        nxt = (index + 1) % count
        faces.append([index, nxt, nxt + count])
        faces.append([index, nxt + count, index + count])
    center_front = len(vertices)
    vertices = np.vstack([vertices, [profile[:, 0].mean(), profile[:, 1].mean(), 0.0]])
    center_back = len(vertices)
    vertices = np.vstack([vertices, [profile[:, 0].mean(), profile[:, 1].mean(), depth]])
    for index in range(count):
        nxt = (index + 1) % count
        faces.append([center_front, nxt, index])
        faces.append([center_back, index + count, nxt + count])
    mesh = fix_orientation(Mesh(vertices, faces))
    mesh.translated(position)
    return mesh


def tube_between(start, end, radius: float, segments: int = 12) -> Mesh:
    start = np.asarray(start, dtype=float)
    end = np.asarray(end, dtype=float)
    direction = end - start
    length = float(np.linalg.norm(direction))
    if length < 1e-9:
        return Mesh(np.zeros((0, 3)), np.zeros((0, 3)))
    mesh = cylinder(radius, length, (0.0, 0.0, 0.0), segments)
    rotation = rotation_between(np.array([0.0, 1.0, 0.0]), direction / length)
    mesh.transform(rotation)
    mesh.translated(start)
    return mesh


def torus(major_radius: float, minor_radius: float, y: float = 0.0, major_segments: int = 24, minor_segments: int = 10) -> Mesh:
    profile = []
    for index in range(minor_segments + 1):
        angle = math.tau * index / minor_segments
        profile.append((major_radius + minor_radius * math.cos(angle), minor_radius * math.sin(angle)))
    mesh = lathe(profile, (0.0, y, 0.0), major_segments)
    return mesh


def arc_tube(center, radius: float, start_deg: float, end_deg: float, tube_radius: float, y: float, segments: int = 12) -> Mesh:
    """Approximated polyline tube along a horizontal circular arc."""
    center = np.asarray(center, dtype=float)
    points = []
    for index in range(segments + 1):
        angle = math.radians(start_deg + (end_deg - start_deg) * index / segments)
        points.append(center + np.array([math.cos(angle) * radius, 0.0, math.sin(angle) * radius]))
    meshes = []
    for index in range(segments):
        start = points[index].copy()
        end = points[index + 1].copy()
        start[1] = y
        end[1] = y
        meshes.append(tube_between(start, end, tube_radius, 8))
    return merge(meshes)


# ---------------------------------------------------------------------------
# LOD decimation (numpy vertex clustering)
# ---------------------------------------------------------------------------


def cluster_decimate(mesh: Mesh, target_faces: int, min_grid: float = 0.004) -> Mesh:
    """Cheap vertex-clustering decimation that preserves the silhouette budget."""
    faces = int(len(mesh.faces))
    if faces <= target_faces:
        return mesh.copy()
    low, high = mesh.bounds()
    extent = np.max(high - low)
    grid = max(min_grid, extent / 64.0)
    best = None
    for _ in range(8):
        result = _cluster_once(mesh, grid)
        if best is None or abs(result.tri_count() - target_faces) < abs(best.tri_count() - target_faces):
            best = result
        if result.tri_count() <= target_faces:
            if best is None or result.tri_count() > best.tri_count():
                best = result
            if result.tri_count() >= target_faces * 0.55:
                break
        grid *= 1.35
    return best if best is not None and best.tri_count() > 0 else mesh.copy()


def _cluster_once(mesh: Mesh, grid: float) -> Mesh:
    if len(mesh.faces) == 0:
        return mesh.copy()
    quantised = np.round(mesh.vertices / grid).astype(np.int64)
    unique, inverse = np.unique(quantised, axis=0, return_inverse=True)
    remapped_faces = inverse[mesh.faces]
    keep = (
        (remapped_faces[:, 0] != remapped_faces[:, 1])
        & (remapped_faces[:, 1] != remapped_faces[:, 2])
        & (remapped_faces[:, 0] != remapped_faces[:, 2])
    )
    remapped_faces = remapped_faces[keep]
    if len(remapped_faces) == 0:
        return mesh.copy()
    # collapse duplicate faces
    sorted_faces = np.sort(remapped_faces, axis=1)
    _unique, unique_index = np.unique(sorted_faces, axis=0, return_index=True)
    remapped_faces = remapped_faces[np.sort(unique_index)]
    vertices = unique.astype(np.float64) * grid
    return clean_mesh(Mesh(vertices, remapped_faces))


def clean_mesh(mesh: Mesh) -> Mesh:
    """Remove unreferenced vertices, degenerate faces and duplicate faces.

    The vertex-clustering decimator can leave stray vertices (zero normals in
    Godot) or zero-area triangles; both are removed here so every LOD has clean
    geometry and correct normals.
    """
    if len(mesh.faces) == 0 or len(mesh.vertices) == 0:
        return mesh
    a = mesh.vertices[mesh.faces[:, 0]]
    b = mesh.vertices[mesh.faces[:, 1]]
    c = mesh.vertices[mesh.faces[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * 0.5
    faces = mesh.faces[area > 1e-8]
    if len(faces) == 0:
        return mesh
    sorted_faces = np.sort(faces, axis=1)
    _unique, unique_index = np.unique(sorted_faces, axis=0, return_index=True)
    faces = faces[np.sort(unique_index)]
    used = np.unique(faces)
    remap = np.full(len(mesh.vertices), -1, dtype=np.int64)
    remap[used] = np.arange(len(used))
    return Mesh(mesh.vertices[used], remap[faces])


# ---------------------------------------------------------------------------
# Asset builder
# ---------------------------------------------------------------------------


class AssetBuilder:
    def __init__(self, asset_id: str, category: str, generator: str | None = None):
        self.asset_id = asset_id
        self.category = category
        self.generator = os.path.basename(generator) if generator else ""
        self.parts: list[tuple[Mesh, str]] = []
        self.collision_boxes: list[tuple[tuple[float, float, float], tuple[float, float, float]]] = []
        self.metadata: dict = {}

    # -- composition -------------------------------------------------------
    def add(self, mesh: Mesh, material_set: str, detail: bool = False) -> Mesh:
        if mesh is None or len(mesh.faces) == 0:
            return mesh
        if mesh.uvs is None:
            mesh.uvs = box_project_uv(mesh, vertex_normals(mesh))
        self.parts.append((mesh, material_set))
        if detail:
            self.metadata.setdefault("detail_parts", 0)
            self.metadata["detail_parts"] += 1
        return mesh

    def add_collision_box(self, size, position=(0.0, 0.0, 0.0)) -> None:
        """Add an axis-aligned collision proxy box.

        `position` is the box CENTER in asset local space (Y up). Floor objects
        therefore pass y = height/2; ceiling mounts pass the mount height.
        """
        self.collision_boxes.append((tuple(float(v) for v in size), tuple(float(v) for v in position)))

    # -- output ------------------------------------------------------------
    def _lod_meshes(self, target_ratio: float, drop_detail: bool) -> list[tuple[np.ndarray, np.ndarray, np.ndarray, str]]:
        by_material: dict[str, list[Mesh]] = {}
        for mesh, material_set in self.parts:
            by_material.setdefault(material_set, []).append(mesh)
        output = []
        for material_set, meshes in by_material.items():
            merged = merge(meshes)
            target = max(12, int(merged.tri_count() * target_ratio))
            decimated = cluster_decimate(merged, target) if target_ratio < 0.999 else merged.copy()
            if decimated.tri_count() == 0:
                continue
            decimated = clean_mesh(decimated)
            normals = vertex_normals(decimated)
            if decimated.uvs is None or len(decimated.uvs) != len(decimated.vertices):
                decimated.uvs = box_project_uv(decimated, normals)
            output.append((decimated.vertices, decimated.faces, decimated.uvs, material_set))
        return output

    def finalize(
        self,
        lod1_begin: float = 7.0,
        lod2_begin: float = 16.0,
        lod1_ratio: float = 0.35,
        lod2_ratio: float = 0.10,
        pivot: str = "floor_center",
        import_note: str = "",
        extra: dict | None = None,
        material_sets: list[str] | None = None,
    ) -> dict:
        if not self.parts:
            raise RuntimeError(f"{self.asset_id}: no parts to export")
        lod0 = self._lod_meshes(1.0, False)
        lod1 = self._lod_meshes(lod1_ratio, False)
        lod2 = self._lod_meshes(lod2_ratio, True)
        materials = sorted({material_set for _v, _f, _uv, material_set in lod0})
        if material_sets:
            materials = sorted(set(materials) | set(material_sets))

        collision_meshes = [
            # `position` is the box centre; box() takes the base point, so shift
            # down by half the height to keep the proxy where the caller asked.
            box(size, position=(pos[0], pos[1] - size[1] * 0.5, pos[2]), bevel=0.0, segments=1)
            for size, pos in self.collision_boxes
        ]
        collision = merge(collision_meshes) if collision_meshes else None

        low = np.vstack([vertices for vertices, _faces, _uvs, _m in lod0])
        high = low  # placeholder
        mesh_bounds_low = low.min(axis=0)
        mesh_bounds_high = np.vstack([vertices for vertices, _faces, _uvs, _m in lod0]).max(axis=0)
        half = (mesh_bounds_high - mesh_bounds_low) * 0.5
        center = (mesh_bounds_high + mesh_bounds_low) * 0.5
        pivot_offset = self.metadata.get("pivot_offset", [0.0, 0.0, 0.0])

        relative_dir = os.path.join(self.category)
        filename = f"{self.asset_id}.glb"
        out_dir = os.path.join(ASSET_ROOT, relative_dir)
        os.makedirs(out_dir, exist_ok=True)
        out_path = os.path.join(out_dir, filename)
        write_glb(out_path, self.asset_id, lod0, lod1, lod2, materials, collision)

        tri_counts = {
            "lod0": int(sum(len(faces) for _v, faces, _uv, _m in lod0)),
            "lod1": int(sum(len(faces) for _v, faces, _uv, _m in lod1)),
            "lod2": int(sum(len(faces) for _v, faces, _uv, _m in lod2)),
        }
        entry = {
            "id": self.asset_id,
            "category": self.category,
            "path": f"res://assets/library/assets/{relative_dir}/{filename}",
            "dimensions_m": [round(float(v), 4) for v in (mesh_bounds_high - mesh_bounds_low)],
            "center_m": [round(float(v), 4) for v in center],
            "pivot": pivot,
            "pivot_offset_m": [round(float(v), 4) for v in pivot_offset],
            "lod": {"lod1_begin": lod1_begin, "lod2_begin": lod2_begin},
            "triangles": tri_counts,
            "materials": materials,
            "collision_proxy": bool(collision is not None),
            "collision_boxes": [
                {"size": [round(v, 4) for v in size], "position": [round(v, 4) for v in pos]}
                for size, pos in self.collision_boxes
            ],
            "sha256": _sha256(out_path),
            "bytes": os.path.getsize(out_path),
            "license": GENERATOR_LICENSE,
            "generator": self.generator,
            "import_note": import_note,
            "imported": False,
        }
        if extra:
            entry.update(extra)
        _upsert_manifest(entry)
        print(
            f"[asset] {self.asset_id:28s} lod0={tri_counts['lod0']:6d} "
            f"lod1={tri_counts['lod1']:6d} lod2={tri_counts['lod2']:6d} "
            f"mats={len(materials)} col={bool(collision)} -> {out_path}"
        )
        return entry


# ---------------------------------------------------------------------------
# GLB writer
# ---------------------------------------------------------------------------

_COMPONENT_FLOAT = 5126
_COMPONENT_UINT = 5125
_TARGET_ARRAY = 34962
_TARGET_ELEMENT = 34963
_MODE_TRIANGLES = 4


class _GltfBuilder:
    def __init__(self):
        self.binary = bytearray()
        self.buffer_views: list[dict] = []
        self.accessors: list[dict] = []
        self.meshes: list[dict] = []
        self.materials: list[dict] = []
        self.nodes: list[dict] = []
        self._material_index: dict[str, int] = {}

    def _append(self, data: bytes, target: int, *, align: int = 4) -> int:
        while len(self.binary) % align:
            self.binary.append(0)
        offset = len(self.binary)
        self.binary.extend(data)
        self.buffer_views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(data), "target": target})
        return len(self.buffer_views) - 1

    def add_accessor(self, array: np.ndarray, accessor_type: str, component_type: int, target: int, minmax: bool = False) -> int:
        array = np.ascontiguousarray(array)
        view = self._append(array.tobytes(), target)
        count = int(array.shape[0]) if array.ndim > 1 else int(array.size)
        accessor = {
            "bufferView": view,
            "componentType": component_type,
            "count": count,
            "type": accessor_type,
        }
        if minmax and array.ndim == 2:
            accessor["min"] = [float(v) for v in array.min(axis=0)]
            accessor["max"] = [float(v) for v in array.max(axis=0)]
        self.accessors.append(accessor)
        return len(self.accessors) - 1

    def material_index(self, material_name: str) -> int:
        if material_name not in self._material_index:
            self._material_index[material_name] = len(self.materials)
            self.materials.append(
                {
                    "name": material_name,
                    "pbrMetallicRoughness": {
                        "baseColorFactor": [0.72, 0.70, 0.66, 1.0],
                        "metallicFactor": 0.0,
                        "roughnessFactor": 0.7,
                    },
                }
            )
        return self._material_index[material_name]

    def add_node(self, node: dict) -> int:
        self.nodes.append(node)
        return len(self.nodes) - 1

    def add_mesh_node(self, name: str, vertices, faces, uvs, material_name: str) -> int:
        vertices = np.asarray(vertices, dtype=np.float32)
        faces = np.asarray(faces, dtype=np.uint32).reshape(-1)
        uvs = np.asarray(uvs, dtype=np.float32)
        normals = np.asarray(vertex_normals(Mesh(vertices, faces.reshape(-1, 3))), dtype=np.float32)
        attributes = {
            "POSITION": self.add_accessor(vertices, "VEC3", _COMPONENT_FLOAT, _TARGET_ARRAY, True),
            "NORMAL": self.add_accessor(normals, "VEC3", _COMPONENT_FLOAT, _TARGET_ARRAY),
            "TEXCOORD_0": self.add_accessor(uvs, "VEC2", _COMPONENT_FLOAT, _TARGET_ARRAY),
        }
        indices = self.add_accessor(faces, "SCALAR", _COMPONENT_UINT, _TARGET_ELEMENT)
        self.meshes.append(
            {
                "name": f"{name}_mesh",
                "primitives": [
                    {
                        "attributes": attributes,
                        "indices": indices,
                        "material": self.material_index(material_name),
                        "mode": _MODE_TRIANGLES,
                    }
                ],
            }
        )
        return self.add_node({"name": name, "mesh": len(self.meshes) - 1})

    def to_glb(self, root_name: str, root_children: list[int]) -> bytes:
        root = self.add_node({"name": root_name, "children": root_children})
        gltf = {
            "asset": {"version": "2.0", "generator": "szcz-gate9-assetlib"},
            "scene": 0,
            "scenes": [{"nodes": [root], "name": root_name}],
            "nodes": self.nodes,
            "meshes": self.meshes,
            "materials": self.materials,
            "accessors": self.accessors,
            "bufferViews": self.buffer_views,
            "buffers": [{"byteLength": len(self.binary)}],
        }
        json_bytes = json.dumps(gltf, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        while len(json_bytes) % 4:
            json_bytes += b" "
        binary = bytes(self.binary)
        while len(binary) % 4:
            binary += b"\x00"
        total = 12 + 8 + len(json_bytes) + 8 + len(binary)
        output = bytearray()
        output += b"glTF" + (2).to_bytes(4, "little") + total.to_bytes(4, "little")
        output += len(json_bytes).to_bytes(4, "little") + b"JSON" + json_bytes
        output += len(binary).to_bytes(4, "little") + b"BIN\x00" + binary
        return bytes(output)


def write_glb(
    path: str,
    asset_id: str,
    lod0: list[tuple[np.ndarray, np.ndarray, np.ndarray, str]],
    lod1: list[tuple[np.ndarray, np.ndarray, np.ndarray, str]],
    lod2: list[tuple[np.ndarray, np.ndarray, np.ndarray, str]],
    materials: list[str],
    collision: Mesh | None,
) -> None:
    builder = _GltfBuilder()
    lod_roots = []
    for lod_name, lod_meshes in (("LOD0", lod0), ("LOD1", lod1), ("LOD2", lod2)):
        children = []
        for index, (vertices, faces, uvs, material_set) in enumerate(lod_meshes):
            node_name = f"m_{material_set}" if index == 0 else f"m_{material_set}_{index}"
            children.append(builder.add_mesh_node(node_name, vertices, faces, uvs, material_set))
        lod_roots.append(builder.add_node({"name": lod_name, "children": children}))
    if collision is not None:
        normals = vertex_normals(collision)
        uvs = box_project_uv(collision, normals)
        lod_roots.append(builder.add_mesh_node("-col", collision.vertices, collision.faces, uvs, "collision_proxy"))
    data = builder.to_glb(asset_id, lod_roots)
    with open(path, "wb") as handle:
        handle.write(data)


# ---------------------------------------------------------------------------
# Manifest helpers
# ---------------------------------------------------------------------------


def _sha256(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest().upper()


def _upsert_manifest(entry: dict) -> None:
    manifest = {"version": "gate9-assets/1", "assets": {}}
    if os.path.exists(ASSET_MANIFEST):
        try:
            with open(ASSET_MANIFEST, encoding="utf-8") as handle:
                loaded = json.load(handle)
            if isinstance(loaded, dict) and isinstance(loaded.get("assets"), dict):
                manifest = loaded
            elif isinstance(loaded, dict):
                manifest["assets"] = loaded
        except (json.JSONDecodeError, OSError):
            manifest = {"version": "gate9-assets/1", "assets": {}}
    manifest.setdefault("assets", {})
    manifest["assets"][entry["id"]] = entry
    manifest["assets"] = dict(sorted(manifest["assets"].items()))
    os.makedirs(os.path.dirname(ASSET_MANIFEST), exist_ok=True)
    with open(ASSET_MANIFEST, "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, ensure_ascii=False, indent=2)


def load_material_manifest() -> dict:
    with open(MATERIAL_MANIFEST, encoding="utf-8") as handle:
        return json.load(handle)


def material_set_ids() -> list[str]:
    try:
        manifest = load_material_manifest()
    except (OSError, json.JSONDecodeError):
        return []
    sets = manifest.get("sets", manifest)
    return sorted(sets.keys()) if isinstance(sets, dict) else []


def asset_dir(category: str) -> str:
    path = os.path.join(ASSET_ROOT, category)
    os.makedirs(path, exist_ok=True)
    return path