#!/usr/bin/env python3
"""Export a real, Godot-facing exhibition bundle (``godot-bundle/2``).

Gate 2 scope
------------
This script reads the local SQLite curation database (read-only) and copies the
exhibition's real media files into a self-contained bundle directory:

    data/exports/{exhibition_id}/
        exhibition.json   # entry manifest read by the Godot loader
        venue.json        # verbatim copy of godot/venues/museum/venue.json
        images/           # real image copies (jpg/jpeg/png/webp)
        models/           # real GLB copies
        audio/            # real audio copies (ogg/mp3/wav)
        README.txt        # Chinese hand-off notes

Only the exhibition layer travels with the pack: labels, media metadata, anchor
placements and the verbatim venue manifest. The venue scene itself stays inside
the Godot app. Missing or unsupported media never aborts the export; it is
recorded in ``warnings`` / ``exhibits[].missing`` and the exhibit is still
exported (falling back to image or placeholder display).

Usage
-----
    python scripts/export_godot_bundle.py <exhibition_id>
    python scripts/export_godot_bundle.py --list
    python scripts/export_godot_bundle.py <id> --db path/to/backup.db
    python scripts/export_godot_bundle.py <id> --uploads path/to/uploads
    python scripts/export_godot_bundle.py <id> --out data/exports --force

The database is opened read-only; no production database is ever written.
Standard library only (Pillow is not required).

Exit codes: 0 success, 1 unexpected file error, 2 validation/usage error.
"""

from __future__ import annotations

import argparse
import json
import math
import mimetypes
import re
import shutil
import sqlite3
import sys
import traceback
import uuid
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath
from typing import Any

PROJECT_ROOT = Path(__file__).resolve().parents[1]
if str(PROJECT_ROOT / "scripts") not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT / "scripts"))
try:
    from venue_layout import VenueLayout
except Exception:  # pragma: no cover - layout engine is bundled with the repo
    VenueLayout = None  # type: ignore
DEFAULT_DB = PROJECT_ROOT / "data" / "curation.db"
DEFAULT_UPLOADS = PROJECT_ROOT / "data" / "uploads"
DEFAULT_OUT = PROJECT_ROOT / "data" / "exports"
VENUE_ROOT = PROJECT_ROOT / "godot" / "venues"
PROJECT_FILE = PROJECT_ROOT / "godot" / "project.godot"

BUNDLE_SCHEMA = "godot-bundle/2"
BUNDLE_VERSION = 2
GENERATOR = "scripts/export_godot_bundle.py"
MAX_PLACEMENTS = 70
PLACEMENT_KINDS = ("wall", "plinth", "vitrine", "floor")
# The web catalogue names the white-cube hall "minimal"; the Godot venue ships
# as "modern". The bundle talks the Godot venue language, so the alias is
# resolved here instead of renaming either side of the product.
ROOM_STYLE_VENUE_ALIASES = {"minimal": "modern"}
SAFE_ID = re.compile(r"^[A-Za-z0-9_-]{1,64}$")

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
MODEL_EXTS = {".glb"}
AUDIO_EXTS = {".ogg", ".mp3", ".wav"}
SUPPORTED_EXTS = {"image": IMAGE_EXTS, "model": MODEL_EXTS, "audio": AUDIO_EXTS}
MEDIA_DIRS = {"image": "images", "model": "models", "audio": "audio"}
MEDIA_FIELD_NAMES = {"image": "images", "model": "models", "audio": "audio"}
KIND_CN = {"image": "图片", "model": "模型", "audio": "音频"}
MODEL_ANCHOR_KINDS = ("plinth", "vitrine", "floor")
WALL_ANCHOR_KIND = "wall"
MIME_BY_EXT = {
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
    ".glb": "model/gltf-binary",
    ".ogg": "audio/ogg",
    ".mp3": "audio/mpeg",
    ".wav": "audio/wav",
}
REQUIRED_SCHEMA = {
    "exhibitions": (
        "id",
        "title",
        "theme",
        "summary",
        "curatorial_statement",
        "status",
        "room_style",
        "visual_style",
        "generation_notes",
        "created_at",
    ),
    "exhibits": (
        "id",
        "exhibition_id",
        "title",
        "category",
        "introduction",
        "detailed_description",
        "verification_status",
        "display_order",
        "cover_asset_id",
        "model_asset_id",
        "created_at",
    ),
    "assets": (
        "id",
        "exhibition_id",
        "exhibit_id",
        "asset_type",
        "original_name",
        "stored_name",
        "relative_path",
        "mime_type",
        "size_bytes",
        "source_type",
        "creator",
        "institution",
        "license",
        "attribution",
        "is_ai_generated",
        "is_ai_reconstruction",
        "sort_order",
        "created_at",
    ),
}
EXHIBIT_KEYS = (
    "id",
    "display_order",
    "title",
    "category",
    "verification_status",
    "anchor_id",
    "cover_asset_id",
    "model_asset_id",
    "label",
    "media",
    "missing",
)
MEDIA_ITEM_KEYS = (
    "asset_id",
    "file",
    "mime_type",
    "size_bytes",
    "original_name",
    "source_type",
    "creator",
    "institution",
    "license",
    "attribution",
    "is_ai_generated",
    "is_ai_reconstruction",
)
PLACEMENT_KEYS = ("exhibit_id", "display")


class ExportError(RuntimeError):
    """A user-facing validation or export failure (exit code 2)."""


# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------


def _configure_stdout() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8")
        except (AttributeError, OSError):
            pass


def utc_now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def _read_json(path: Path) -> dict[str, Any]:
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ExportError(f"无法读取 {path}: {exc}") from exc
    if not isinstance(payload, dict):
        raise ExportError(f"{path} 不是 JSON 对象")
    return payload


def _write_json_atomic(path: Path, payload: dict[str, Any]) -> None:
    temp = path.with_name(path.name + ".tmp")
    temp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)


def _is_within(path: Path, root: Path) -> bool:
    try:
        path.relative_to(root)
    except ValueError:
        return False
    return True


def _as_posix_rel(path: str) -> str:
    return path.replace("\\", "/")


# ---------------------------------------------------------------------------
# Venue registry (the Godot app owns the venues; the bundle only names one)
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class Venue:
    room_style: str
    venue_id: str
    name: str
    name_en: str
    scene: str
    manifest_path: Path
    anchors: tuple[dict[str, Any], ...]
    rooms: tuple[dict[str, Any], ...] = ()
    floor_obstacles: tuple[dict[str, Any], ...] = ()
    safe_bounds: tuple[float, float, float, float] | None = None

    @property
    def anchor_ids(self) -> list[str]:
        return [str(anchor["id"]) for anchor in self.anchors]


def load_venues() -> dict[str, Venue]:
    """Load the venue contract registry shipped inside the Godot app.

    The directory name (``godot/venues/<room_style>/``) is the bundle selector:
    ``exhibitions.room_style`` must match an existing venue directory.
    """
    if not PROJECT_FILE.is_file():
        raise ExportError(f"未找到 Godot 项目：{PROJECT_FILE}")
    venues: dict[str, Venue] = {}
    for path in sorted(VENUE_ROOT.glob("*/venue.json")):
        payload = _read_json(path)
        room_style = path.parent.name
        if payload.get("schema_version") != "venue/1":
            raise ExportError(f"{path} 的 schema_version 不是 venue/1")
        venue_id = str(payload.get("venue_id", "")).strip()
        if not venue_id:
            raise ExportError(f"{path} 缺少 venue_id")
        if venue_id != room_style:
            raise ExportError(f"{path} 的 venue_id={venue_id!r} 与目录名 {room_style!r} 不一致")
        scene = str(payload.get("scene", "")).strip()
        if not scene:
            raise ExportError(f"场馆 {venue_id} 缺少 scene")
        scene_file = PROJECT_ROOT / scene.replace("res://", "godot/", 1)
        if not scene_file.is_file():
            raise ExportError(f"场馆 {venue_id} 引用的场景不存在：{scene}")
        anchors_raw = payload.get("anchors")
        if not isinstance(anchors_raw, list) or not anchors_raw:
            raise ExportError(f"{path} 必须定义至少 1 个锚点")
        anchors: list[dict[str, Any]] = []
        seen: set[str] = set()
        for index, raw_anchor in enumerate(anchors_raw):
            if not isinstance(raw_anchor, dict):
                raise ExportError(f"{path} 的第 {index + 1} 个锚点不是对象")
            anchor_id = str(raw_anchor.get("id", "")).strip()
            kind = str(raw_anchor.get("kind", "")).strip()
            if not anchor_id or not kind:
                raise ExportError(f"{path} 的第 {index + 1} 个锚点缺少 id 或 kind")
            if anchor_id in seen:
                raise ExportError(f"{path} 的锚点 id 重复：{anchor_id}")
            seen.add(anchor_id)
            anchor = dict(raw_anchor)
            anchor["id"] = anchor_id
            anchor["kind"] = kind
            anchors.append(anchor)
        # Extra slots extend the authored anchors to the 30-slot layout budget.
        # They participate in placement assignment exactly like core anchors.
        extra_slots_raw = payload.get("extra_slots")
        if extra_slots_raw is not None:
            if not isinstance(extra_slots_raw, list):
                raise ExportError(f"{path} 的 extra_slots 不是数组")
            for index, raw_slot in enumerate(extra_slots_raw):
                if not isinstance(raw_slot, dict):
                    raise ExportError(f"{path} 的第 {index + 1} 个 extra slot 不是对象")
                slot_id = str(raw_slot.get("id", "")).strip()
                kind = str(raw_slot.get("kind", "")).strip()
                if not slot_id or not kind:
                    raise ExportError(f"{path} 的第 {index + 1} 个 extra slot 缺少 id 或 kind")
                if slot_id in seen:
                    raise ExportError(f"{path} 的槽位 id 重复：{slot_id}")
                seen.add(slot_id)
                slot = dict(raw_slot)
                slot["id"] = slot_id
                slot["kind"] = kind
                anchors.append(slot)
        if len(anchors) > MAX_PLACEMENTS:
            raise ExportError(
                f"{path} 的锚点+扩展槽位共 {len(anchors)} 个，超过 {MAX_PLACEMENTS} 上限"
            )
        venues[room_style] = Venue(
            room_style=room_style,
            venue_id=venue_id,
            name=str(payload.get("name", "")),
            name_en=str(payload.get("name_en", "")),
            scene=scene,
            manifest_path=path,
            anchors=tuple(anchors),
            rooms=tuple(raw for raw in payload.get("rooms", []) if isinstance(raw, dict)),
            floor_obstacles=tuple(
                raw for raw in payload.get("floor_obstacles", []) or [] if isinstance(raw, dict)
            ),
            safe_bounds=_parse_safe_bounds(payload.get("safe_bounds")),
        )
    if not venues:
        raise ExportError("godot/venues/ 下没有可用的 venue.json")
    return venues


def _venue_for_room_style(room_style: str, venues: dict[str, Venue]) -> Venue:
    venue = venues.get(room_style)
    if venue is None:
        alias = ROOM_STYLE_VENUE_ALIASES.get(room_style, "")
        if alias:
            venue = venues.get(alias)
    if venue is None:
        available = "、".join(sorted(venues)) or "(无)"
        raise ExportError(
            f"room_style={room_style!r} 还没有 Godot 场馆资产，无法导出。"
            f"当前可用场馆：{available}。"
        )
    return venue


# ---------------------------------------------------------------------------
# SQLite (read-only)
# ---------------------------------------------------------------------------


def _connect_readonly(path: Path) -> sqlite3.Connection:
    if not path.is_file():
        raise ExportError(f"数据库不存在：{path}")
    try:
        uri = path.resolve().as_uri() + "?mode=ro"
        connection = sqlite3.connect(uri, uri=True)
        connection.row_factory = sqlite3.Row
        connection.execute("PRAGMA query_only = ON")
        return connection
    except sqlite3.Error as exc:
        raise ExportError(f"无法以只读方式打开数据库 {path}: {exc}") from exc


def _require_schema(connection: sqlite3.Connection) -> None:
    for table, required_columns in REQUIRED_SCHEMA.items():
        try:
            rows = connection.execute(f"PRAGMA table_info({table})").fetchall()
        except sqlite3.Error as exc:
            raise ExportError(f"数据库结构检查失败（{table}）：{exc}") from exc
        columns = {str(row[1]) for row in rows}
        if not columns:
            raise ExportError(f"数据库缺少表：{table}")
        missing = [name for name in required_columns if name not in columns]
        if missing:
            raise ExportError(f"数据库表 {table} 缺少字段：{', '.join(missing)}")


def _row_dict(row: sqlite3.Row) -> dict[str, Any]:
    return {key: row[key] for key in row.keys()}


def list_exhibitions(db_path: Path) -> list[dict[str, Any]]:
    connection = _connect_readonly(db_path)
    try:
        _require_schema(connection)
        rows = connection.execute(
            "SELECT e.id, e.title, e.status, e.room_style, e.visual_style, e.created_at, "
            "(SELECT COUNT(*) FROM exhibits AS x WHERE x.exhibition_id = e.id) AS exhibit_count "
            "FROM exhibitions AS e ORDER BY e.created_at DESC"
        ).fetchall()
    except sqlite3.Error as exc:
        raise ExportError(f"读取 exhibitions 失败：{exc}") from exc
    finally:
        connection.close()
    return [_row_dict(row) for row in rows]


def _exhibition_notes(raw: Any) -> dict[str, Any]:
    if isinstance(raw, dict):
        return raw
    if isinstance(raw, bytes):
        raw = raw.decode("utf-8", "replace")
    if isinstance(raw, str) and raw.strip():
        try:
            parsed = json.loads(raw)
        except json.JSONDecodeError:
            return {}
        return parsed if isinstance(parsed, dict) else {}
    return {}


def _source_flow(notes: dict[str, Any]) -> str:
    return "staged_v2" if notes.get("flow_version") == "staged_v2" else "legacy"


# ---------------------------------------------------------------------------
# Upload path resolution (robust but traversal-safe)
# ---------------------------------------------------------------------------


def _split_relative(raw: str) -> tuple[list[str] | None, str | None]:
    text = str(raw or "").strip()
    if not text:
        return None, "路径为空"
    if "\x00" in text:
        return None, "路径包含非法字符"
    text = _as_posix_rel(text)
    if text.startswith("/") or re.match(r"^[A-Za-z]:", text):
        return None, "路径是绝对路径，已拒绝"
    parts = [part for part in text.split("/") if part not in ("", ".")]
    if not parts:
        return None, "路径为空"
    if any(part == ".." for part in parts):
        return None, "路径包含 ..，已拒绝越界访问"
    return parts, None


def _safe_existing_file(candidate: Path, root: Path) -> tuple[Path | None, str | None]:
    try:
        resolved = candidate.resolve()
    except OSError:
        return None, None
    if not _is_within(resolved, root):
        return None, f"解析后越出上传目录，已拒绝：{candidate}"
    if resolved.is_file():
        return resolved, None
    return None, None


def _plain_stored_name(stored_name: str) -> str:
    """Return a safe plain basename for ``stored_name`` fallback, or ""."""
    safe_name = str(stored_name or "").strip()
    if safe_name and not any(sep in safe_name for sep in ("/", "\\")) and safe_name not in (".", ".."):
        return safe_name
    return ""


def resolve_upload_file(
    relative_path: str,
    stored_name: str,
    uploads_root: Path,
) -> tuple[Path | None, str | None, str | None]:
    """Resolve a DB ``relative_path`` against the uploads root.

    ``assets.relative_path`` is usually ``uploads/<stored_name>``. When
    ``--uploads`` points at ``.../uploads`` the leading ``uploads/`` segment must
    be stripped instead of blindly joined (no ``uploads/uploads``).

    Returns ``(path, warning_note, error)``:
    * ``path`` is the resolved regular file inside ``uploads_root`` (or None);
    * ``warning_note`` is a non-fatal note when a fallback was needed;
    * ``error`` explains why no file could be resolved.
    """
    root = uploads_root.resolve()
    parts, relative_error = _split_relative(relative_path)
    escape_error: str | None = None
    if parts is not None:
        variants: list[list[str]] = []
        if parts[0].lower() == "uploads" and len(parts) > 1:
            variants.append(parts[1:])
        variants.append(parts)
        for variant in variants:
            found, escape = _safe_existing_file(root.joinpath(*variant), root)
            if found is not None:
                return found, None, None
            if escape is not None:
                escape_error = escape
    # Fallback: a plain ``stored_name`` basename inside the uploads root.
    safe_name = _plain_stored_name(stored_name)
    if safe_name:
        found, escape = _safe_existing_file(root / safe_name, root)
        if found is not None:
            note = "relative_path 未命中，已回退按 stored_name 解析"
            if relative_error:
                note += f"（relative_path 非法：{relative_error}）"
            return found, note, None
        if escape is not None and escape_error is None:
            escape_error = escape
    if escape_error is not None:
        return None, None, escape_error
    if relative_error is not None:
        return None, None, f"relative_path 非法：{relative_error}"
    return None, None, f"上传文件不存在：{relative_path or '(空)'}"


# ---------------------------------------------------------------------------
# Media planning / copying
# ---------------------------------------------------------------------------


@dataclass
class AssetPlan:
    asset_id: str
    original_name: str
    mime_type: str
    source_type: str
    creator: str
    institution: str
    license: str
    attribution: str
    is_ai_generated: bool
    is_ai_reconstruction: bool
    db_size_bytes: int = 0
    kind: str = ""  # image | model | audio | "" (unsupported)
    ext: str = ""
    source_path: Path | None = None
    problem: str = ""
    copied_rel: str = ""
    size_bytes: int = 0
    copy_attempted: bool = False
    context: str = ""

    @property
    def usable(self) -> bool:
        return bool(self.copied_rel) and not self.problem


@dataclass
class ExhibitPlan:
    row: dict[str, Any]
    context: str
    media: dict[str, list[AssetPlan]] = field(
        default_factory=lambda: {"image": [], "model": [], "audio": []}
    )
    plans: list[AssetPlan] = field(default_factory=list)
    missing: list[str] = field(default_factory=list)
    anchor_id: str = ""
    anchor_kind: str = ""
    display: str = "placeholder"
    cover_plan: AssetPlan | None = None
    model_plan: AssetPlan | None = None

    @property
    def title(self) -> str:
        return str(self.row.get("title") or "")

    @property
    def usable_media(self) -> dict[str, list[AssetPlan]]:
        return {
            kind: [plan for plan in self.media[kind] if plan.usable]
            for kind in ("image", "model", "audio")
        }


def _asset_name_ext(row: dict[str, Any]) -> tuple[str, str]:
    for key in ("relative_path", "stored_name", "original_name"):
        raw = _as_posix_rel(str(row.get(key) or "")).strip()
        if not raw:
            continue
        name = raw.rstrip("/").split("/")[-1]
        suffix = Path(name).suffix.lower()
        if suffix:
            return name, suffix
    return "", ""


def _classify_asset(row: dict[str, Any]) -> tuple[str, str]:
    asset_type = str(row.get("asset_type") or "").strip().lower()
    mime = str(row.get("mime_type") or "").strip().lower()
    _, ext = _asset_name_ext(row)
    if asset_type == "audio" or mime.startswith("audio/") or ext in AUDIO_EXTS:
        return "audio", ""
    if asset_type == "model" or mime.startswith("model/") or ext in {".glb", ".gltf"}:
        return "model", ""
    if asset_type == "image" or mime.startswith("image/"):
        return "image", ""
    return "", f"asset_type={asset_type or '(空)'}，mime_type={mime or '(空)'}，扩展名={ext or '(无)'}"


class MediaPlanner:
    """Resolve and copy exhibition media; failures become warnings, never crashes."""

    def __init__(self, uploads_root: Path, warnings: list[str]) -> None:
        self.uploads_root = uploads_root
        self.warnings = warnings
        self.cache: dict[str, AssetPlan] = {}
        self.staging_root: Path | None = None

    def _warn(self, message: str) -> None:
        self.warnings.append(message)

    def plan(self, row: dict[str, Any], context: str) -> AssetPlan:
        asset_id = str(row.get("id") or "").strip()
        if asset_id in self.cache:
            return self.cache[asset_id]
        plan = AssetPlan(
            asset_id=asset_id,
            original_name=str(row.get("original_name") or ""),
            mime_type=str(row.get("mime_type") or "").strip(),
            source_type=str(row.get("source_type") or ""),
            creator=str(row.get("creator") or ""),
            institution=str(row.get("institution") or ""),
            license=str(row.get("license") or ""),
            attribution=str(row.get("attribution") or ""),
            is_ai_generated=bool(row.get("is_ai_generated")),
            is_ai_reconstruction=bool(row.get("is_ai_reconstruction")),
            db_size_bytes=int(row.get("size_bytes") or 0),
            context=context,
        )
        self.cache[asset_id] = plan
        if not asset_id:
            plan.problem = "素材 ID 为空"
            self._warn(f"{context}：存在素材 ID 为空的记录，已跳过")
            return plan
        kind, unsupported_reason = _classify_asset(row)
        plan.kind = kind
        if not kind:
            plan.problem = f"不支持的素材类型（{unsupported_reason}）"
            self._warn(f"{context}：素材 {asset_id} {plan.problem}，已跳过")
            return plan
        supported = SUPPORTED_EXTS[kind]
        # Path-safety is checked before format support so unsafe DB paths are
        # always surfaced explicitly even when the extension is also unsupported.
        _, relative_error = _split_relative(str(row.get("relative_path") or ""))
        if relative_error is not None and not _plain_stored_name(str(row.get("stored_name") or "")):
            plan.problem = f"relative_path 非法：{relative_error}"
            self._warn(f"{context}：素材 {asset_id} {plan.problem}，已跳过")
            return plan
        _, name_ext = _asset_name_ext(row)
        if name_ext not in supported:
            allowed = "/".join(sorted(ext.lstrip(".") for ext in supported))
            plan.problem = f"不支持的{KIND_CN[kind]}格式：{name_ext or '(无扩展名)'}（仅支持 {allowed}）"
            self._warn(f"{context}：素材 {asset_id} {plan.problem}，已跳过")
            return plan
        if not self.uploads_root.is_dir():
            plan.problem = f"上传目录不存在：{self.uploads_root}"
            self._warn(f"{context}：素材 {asset_id} 无法复制（{plan.problem}），已跳过")
            return plan
        source, note, error = resolve_upload_file(
            str(row.get("relative_path") or ""),
            str(row.get("stored_name") or ""),
            self.uploads_root,
        )
        if source is None:
            plan.problem = error or "上传文件不存在"
            self._warn(f"{context}：素材 {asset_id} {plan.problem}，已跳过")
            return plan
        if note:
            self._warn(f"{context}：素材 {asset_id} {note}")
        actual_ext = source.suffix.lower()
        if actual_ext and actual_ext != name_ext:
            if actual_ext not in supported:
                plan.problem = f"源文件实际格式 {actual_ext} 不受支持"
                self._warn(f"{context}：素材 {asset_id} {plan.problem}，已跳过")
                return plan
            name_ext = actual_ext
        plan.source_path = source
        plan.ext = name_ext
        return plan

    def copy(self, plan: AssetPlan) -> None:
        if plan.copy_attempted or plan.problem or not plan.source_path:
            return
        if self.staging_root is None:
            raise RuntimeError("MediaPlanner.copy_all 尚未设置 staging_root")
        plan.copy_attempted = True
        destination_dir = self.staging_root / MEDIA_DIRS[plan.kind]
        destination_dir.mkdir(parents=True, exist_ok=True)
        destination = destination_dir / f"{plan.asset_id}{plan.ext}"
        try:
            shutil.copyfile(plan.source_path, destination)
            size = destination.stat().st_size
        except OSError as exc:
            plan.problem = f"复制失败：{exc}"
            self._warn(f"{plan.context}：素材 {plan.asset_id} {plan.problem}，已跳过")
            return
        if size <= 0:
            try:
                destination.unlink()
            except OSError:
                pass
            plan.problem = "文件为空（0 字节）"
            self._warn(f"{plan.context}：素材 {plan.asset_id} 是空文件，已跳过")
            return
        plan.copied_rel = f"{MEDIA_DIRS[plan.kind]}/{destination.name}"
        plan.size_bytes = size
        if plan.db_size_bytes and plan.db_size_bytes != size:
            self._warn(
                f"{plan.context}：素材 {plan.asset_id} 实际大小 {size} 与数据库记录 "
                f"{plan.db_size_bytes} 不一致"
            )

    def copy_all(self, staging_root: Path) -> None:
        self.staging_root = staging_root
        for plan in list(self.cache.values()):
            self.copy(plan)


def _media_item(plan: AssetPlan) -> dict[str, Any]:
    mime_type = plan.mime_type or MIME_BY_EXT.get(plan.ext) or (mimetypes.guess_type(plan.original_name)[0] or "")
    return {
        "asset_id": plan.asset_id,
        "file": plan.copied_rel,
        "mime_type": mime_type,
        "size_bytes": int(plan.size_bytes),
        "original_name": plan.original_name,
        "source_type": plan.source_type,
        "creator": plan.creator,
        "institution": plan.institution,
        "license": plan.license,
        "attribution": plan.attribution,
        "is_ai_generated": bool(plan.is_ai_generated),
        "is_ai_reconstruction": bool(plan.is_ai_reconstruction),
    }


def _dedupe_plans(plans: list[AssetPlan]) -> list[AssetPlan]:
    seen: set[str] = set()
    ordered: list[AssetPlan] = []
    for plan in plans:
        if plan.asset_id in seen:
            continue
        seen.add(plan.asset_id)
        ordered.append(plan)
    return ordered


def _select_media(
    exhibit: ExhibitPlan,
    kind: str,
    preferred_id: str,
    warnings: list[str],
    field_name: str,
) -> AssetPlan | None:
    usable = exhibit.usable_media[kind]
    if preferred_id:
        for plan in usable:
            if plan.asset_id == preferred_id:
                return plan
        known_ids = {plan.asset_id for plan in exhibit.media[kind]}
        if preferred_id in known_ids:
            reason = f"展品《{exhibit.title}》的 {field_name}={preferred_id} 不可用"
        else:
            reason = f"展品《{exhibit.title}》的 {field_name}={preferred_id} 不在该展品素材中"
        if usable:
            warnings.append(f"{reason}，已回退到其他可用素材。")
        else:
            warnings.append(f"{reason}，且没有其他可用素材。")
        return usable[0] if usable else None
    if usable:
        if field_name in ("cover_asset_id", "model_asset_id"):
            warnings.append(f"展品《{exhibit.title}》未设置 {field_name}，已使用首个可用素材。")
        return usable[0]
    return None


# ---------------------------------------------------------------------------
# Placement assignment
# ---------------------------------------------------------------------------

# A model display built on a wall anchor is a freestanding plinth (1.42 m
# footprint) whose group origin sits exactly on the wall inner surface. Without
# a standoff offset the plinth is half embedded in the wall. Push the display
# this far along the anchor's room-facing direction so the whole plinth stands
# clear of the wall with a readable gap behind it.
WALL_DISPLAY_STANDOFF = 0.95


def _parse_safe_bounds(raw: Any) -> tuple[float, float, float, float] | None:
    if not isinstance(raw, list) or len(raw) != 4:
        return None
    try:
        values = tuple(float(item) for item in raw)
    except (TypeError, ValueError):
        return None
    return values  # type: ignore[return-value]


def _anchor_position(anchor: dict[str, Any]) -> tuple[float, float, float] | None:
    position = anchor.get("position")
    if not isinstance(position, list) or len(position) != 3:
        return None
    try:
        return (float(position[0]), float(position[1]), float(position[2]))
    except (TypeError, ValueError):
        return None


def _anchor_yaw(anchor: dict[str, Any]) -> float:
    try:
        return float(anchor.get("rotation_y_deg", 0.0) or 0.0)
    except (TypeError, ValueError):
        return 0.0


def _yaw_forward_deg(yaw_deg: float) -> tuple[float, float]:
    """Unit forward (dx, dz) of a wall anchor: local -Z points into the room."""
    theta = math.radians(yaw_deg)
    return (-math.sin(theta), -math.cos(theta))


def _interior_yaw_deg(anchor: dict[str, Any], venue: Venue) -> float:
    """Anchor yaw corrected to face the building interior.

    Some authored extra wall slots point away from the room (e.g. modern's
    north_court_wall / south_terrace_wall). When the anchor's forward points
    away from the safe-bounds centroid, flip it by 180 degrees so both wall art
    and freestanding fallback displays face into the room.
    """
    yaw = _anchor_yaw(anchor)
    position = _anchor_position(anchor)
    if position is None or venue.safe_bounds is None:
        return yaw
    x0, z0, x1, z1 = venue.safe_bounds
    to_center = ((x0 + x1) * 0.5 - position[0], (z0 + z1) * 0.5 - position[2])
    forward = _yaw_forward_deg(yaw)
    if forward[0] * to_center[0] + forward[1] * to_center[1] < 0.0:
        yaw = (yaw + 180.0) % 360.0
    return yaw


def _ordered_anchors(anchors: list[dict[str, Any]], venue: Venue) -> list[dict[str, Any]]:
    """Sort anchors into a tidy default walking order.

    Rooms follow the authored ``rooms`` order (entry first, matching the tour),
    then floor level, then floor-kind slots before wall slots, then a monotonic
    coordinate along the wall so consecutive exhibits on one wall never zigzag.
    """
    room_order: dict[str, int] = {}
    for room in venue.rooms:
        room_id = str(room.get("id", ""))
        if room_id and room_id not in room_order:
            room_order[room_id] = len(room_order)
    fallback_order: dict[str, int] = {}
    for anchor in anchors:
        room = str(anchor.get("room", ""))
        if room and room not in room_order and room not in fallback_order:
            fallback_order[room] = len(room_order) + len(fallback_order)

    def sort_key(anchor: dict[str, Any]) -> tuple[Any, ...]:
        room = str(anchor.get("room", ""))
        position = _anchor_position(anchor)
        y = position[1] if position else 0.0
        yaw = _anchor_yaw(anchor)
        theta = math.radians(yaw)
        lateral = (
            position[0] * math.cos(theta) - position[2] * math.sin(theta)
            if position
            else 0.0
        )
        kind_rank = 0 if anchor["kind"] in MODEL_ANCHOR_KINDS else 1
        room_rank = room_order.get(room, fallback_order.get(room, 10_000))
        return (room_rank, kind_rank, y, lateral, str(anchor["id"]))

    return sorted(anchors, key=sort_key)


# ---------------------------------------------------------------------------
# Floor ring layout: every display is a freestanding stand
# ---------------------------------------------------------------------------
# 2026-11-29: image exhibits stopped hanging on walls — they are framed pictures
# standing on their own plinth, exactly like a model stand. The planner and this
# exporter therefore lay every exhibit out on the room's inner floor ring, so a
# room reads as one continuous ring of stands and the walls stay free for the
# chapter signage.

FLOOR_INSET = 1.35
LAYOUT_RADIUS = 0.82
FLOOR_SPACING = 2.2
FLOOR_DOOR_CLEAR = 1.8
# 台座落地后的真实占位半径：模型台 0.90 m 方台 + 展签，图片台 1.18×0.60 m，
# 取外接圆 0.78 m 做碰撞预算。移台座时既不压装饰，也不让两台座边缘相接。
PEDESTAL_RADIUS = 0.78
# 墙中心线到台座中心的最小距离：台座半径 + 墙半厚 + 10 cm 余量。
WALL_PAD = 1.15
# 广场/庭院/门廊这类 open 空间，边界常常只是台阶/矮栏而不是墙；留出
# 台座半径 + 15 cm 即可，按 1.15 m 收会把 4 m 进深的门廊挤到排不下两件。
WALL_PAD_OPEN = 0.85
MIN_PED_GAP = 0.15


def _room_rect(room: dict[str, Any]) -> tuple[float, float, float, float] | None:
    bounds = room.get("bounds")
    if not isinstance(bounds, list) or len(bounds) != 4:
        return None
    try:
        x1, z1, x2, z2 = (float(value) for value in bounds)
    except (TypeError, ValueError):
        return None
    return (min(x1, x2), min(z1, z2), max(x1, x2), max(z1, z2))


def _ring_points(
    rect: tuple[float, float, float, float], inset: float, spacing: float
) -> list[tuple[float, float]]:
    x1, z1, x2, z2 = rect
    x_low, x_high = x1 + inset, x2 - inset
    z_low, z_high = z1 + inset, z2 - inset
    if x_high <= x_low or z_high <= z_low:
        return []
    ring: list[tuple[float, float]] = []
    steps_x = max(1, int(round((x_high - x_low) / spacing)))
    steps_z = max(1, int(round((z_high - z_low) / spacing)))
    for index in range(steps_x + 1):
        ring.append((x_low + (x_high - x_low) * index / steps_x, z_high))
    for index in range(1, steps_z + 1):
        ring.append((x_high, z_high - (z_high - z_low) * index / steps_z))
    for index in range(1, steps_x + 1):
        ring.append((x_high - (x_high - x_low) * index / steps_x, z_low))
    for index in range(1, steps_z):
        ring.append((x_low, z_low + (z_high - z_low) * index / steps_z))
    return ring


def _wall_of_point(
    point: tuple[float, float], rect: tuple[float, float, float, float]
) -> tuple[str, float] | None:
    """房间边界附近的点落在哪面墙上，返回 (side, 沿墙坐标)。"""
    x_low, z_low, x_high, z_high = rect
    x, z = point
    best: tuple[str, float] | None = None
    best_distance = 0.9
    if x_low - 0.9 <= x <= x_high + 0.9:
        for side, value in (("south", z_high), ("north", z_low)):
            distance = abs(z - value)
            if distance < best_distance:
                best_distance, best = distance, (side, x)
    if z_low - 0.9 <= z <= z_high + 0.9:
        for side, value in (("east", x_high), ("west", x_low)):
            distance = abs(x - value)
            if distance < best_distance:
                best_distance, best = distance, (side, z)
    return best


def _room_doors(venue: Venue, room: dict[str, Any]) -> list[tuple[str, float]]:
    """门洞没有单独建模：每个房间的 entry 点落在哪面墙上，那面墙就有一个门。"""
    rect = _room_rect(room)
    if rect is None:
        return []
    doors: list[tuple[str, float]] = []
    for other in venue.rooms:
        entry = other.get("entry")
        if not isinstance(entry, dict):
            continue
        point = entry.get("point")
        if not isinstance(point, list) or len(point) != 3:
            continue
        try:
            hit = _wall_of_point((float(point[0]), float(point[2])), rect)
        except (TypeError, ValueError):
            continue
        if hit is not None:
            doors.append(hit)
    return doors


def _door_points(
    doors: list[tuple[str, float]], rect: tuple[float, float, float, float]
) -> list[tuple[float, float]]:
    x_low, z_low, x_high, z_high = rect
    points: list[tuple[float, float]] = []
    for side, along in doors:
        if side == "south":
            points.append((along, z_high))
        elif side == "north":
            points.append((along, z_low))
        elif side == "east":
            points.append((x_high, along))
        else:
            points.append((x_low, along))
    return points


def _ring_side(
    x: float, z: float, rect: tuple[float, float, float, float], inset: float
) -> str:
    """内圈点贴着哪面墙：比较到四条「内缩后的墙线」的距离。"""
    x_low, z_low, x_high, z_high = rect
    distances = {
        "south": abs(z - (z_high - inset)),
        "north": abs(z - (z_low + inset)),
        "east": abs(x - (x_high - inset)),
        "west": abs(x - (x_low + inset)),
    }
    return min(distances, key=distances.get)


def _even_pick_points(points: list[tuple[float, float, float, float]], count: int):
    if count <= 0 or not points:
        return []
    if len(points) <= count:
        return points
    step = len(points) / count
    return [points[min(len(points) - 1, int(round(index * step)))] for index in range(count)]


def _floor_obstacles_of(venue: Venue, room: dict[str, Any]):
    """房间地面上的家具/构筑物禁区，返回判定函数 (x, z, pad) -> 是否被占。

    与后端规划器 curation_plan._blocked_by_obstacle 共用 venue.json 的
    floor_obstacles 口径：circle 读 center/radius，rect 读 bounds。pad 是台座
    占位半径：判"台座中心"而不是"台座原点"，否则 0.78 m 的台面边缘会压进
    树池/长凳/花池里。
    """
    room_id = str(room.get("id") or "")

    def hit(x: float, z: float, pad: float = PEDESTAL_RADIUS) -> bool:
        for obstacle in venue.floor_obstacles:
            if str(obstacle.get("room") or "") != room_id:
                continue
            shape = str(obstacle.get("shape") or "")
            if shape == "circle":
                center = obstacle.get("center") or []
                if len(center) < 2:
                    continue
                try:
                    radius = float(obstacle.get("radius") or 0.0)
                    if math.hypot(x - float(center[0]), z - float(center[1])) < radius + pad:
                        return True
                except (TypeError, ValueError):
                    continue
            elif shape == "rect":
                bounds = obstacle.get("bounds") or []
                if len(bounds) != 4:
                    continue
                try:
                    x1, x2 = sorted((float(bounds[0]), float(bounds[2])))
                    z1, z2 = sorted((float(bounds[1]), float(bounds[3])))
                except (TypeError, ValueError):
                    continue
                if x1 - pad <= x <= x2 + pad and z1 - pad <= z <= z2 + pad:
                    return True
        return False

    return hit


def _signage_zones_of(room: dict[str, Any]) -> list[dict[str, float]]:
    """与后端 curation_plan._signage_zones 同口径：牌面固定挂点前的台座净空区。

    门厅前言墙读 signage_anchor（仅 role=foyer 生效，默认宽 2.9 m，可由
    anchor.width 覆盖），每厅章节牌读 chapter_anchor（默认宽 1.9 m，同可由
    anchor.width 覆盖）；净空区带挂点朝向，圆形厅弧墙同样适用。
    """
    zones: list[dict[str, float]] = []
    role = str(room.get("role") or "")
    bounds = room.get("bounds") or []
    area = 0.0
    min_side = 0.0
    if isinstance(bounds, list) and len(bounds) == 4:
        width = abs(float(bounds[2]) - float(bounds[0]))
        depth = abs(float(bounds[3]) - float(bounds[1]))
        area = width * depth
        min_side = min(width, depth)
    for key in ("signage_anchor", "chapter_anchor"):
        is_foyer = key == "signage_anchor"
        if is_foyer and role != "foyer":
            continue
        anchor = room.get(key)
        if not isinstance(anchor, dict) or "x" not in anchor or "z" not in anchor:
            continue
        try:
            yaw = math.radians(float(anchor.get("yaw") or 0.0))
            default_width = 2.9 if is_foyer else 1.9
            zone_width = max(0.5, float(anchor.get("width") or default_width))
            zones.append({
                "x": float(anchor.get("x") or 0.0),
                "z": float(anchor.get("z") or 0.0),
                "sin": math.sin(yaw),
                "cos": math.cos(yaw),
                "half_width": zone_width * 0.5,
                "depth": 2.0 if (area >= 60.0 and min_side >= 6.0) else 0.55,
            })
        except (TypeError, ValueError):
            continue
    return zones


def _in_signage_zone(room: dict[str, Any], x: float, z: float, radius: float) -> bool:
    pad = radius + 0.10
    for zone in _signage_zones_of(room):
        dx = x - zone["x"]
        dz = z - zone["z"]
        along = dx * zone["cos"] - dz * zone["sin"]
        front = dx * zone["sin"] + dz * zone["cos"]
        if abs(along) <= zone["half_width"] + pad and -zone["depth"] - pad <= front <= pad:
            return True
    return False


def _canonical_angle(angle: float) -> float:
    return angle % (2 * math.pi)


def _circle_arc_blocked(angle: float, arcs: list[tuple[float, float]]) -> bool:
    for low, high in arcs:
        if high - low <= 0:
            continue
        if (angle - low) % (2 * math.pi) <= high - low:
            return True
    return False


def _circle_floor_points(
    venue: "Venue", room: dict[str, Any], count: int, floor_y: float
) -> list[tuple[float, float, float, float]]:
    """环形房间（环形门厅、沉浸厅、环幕环廊）沿带宽中线走一圈。

    这些空间是圆形的，bounds 只是外接框；按矩形内圈排会直接穿到弧墙外面，
    所以走极坐标：r 取 (r_in+内缩) 与 (r_out-内缩) 的中线，周向按间距采样，
    跳过门洞弧与地面禁区，朝向圆心。
    """
    circle = room.get("circle") or {}
    cx = float(circle.get("center_x") or 0.0)
    cz = float(circle.get("center_z") or 0.0)
    r_in = float(circle.get("radius_in") or 0.0)
    r_out = float(circle.get("radius_out") or 0.0)
    inset, spacing = FLOOR_INSET, FLOOR_SPACING
    low = r_in + (inset if r_in > 0 else 0.0)
    high = r_out - inset
    if high - low < 1.6:
        low = max(r_in, high - 1.6)
    if high <= low:
        return []
    radius = (low + high) / 2.0
    arcs: list[tuple[float, float]] = []
    for arc in room.get("door_arcs", []) or []:
        if not isinstance(arc, dict):
            continue
        center = math.radians(float(arc.get("angle_deg") or 0.0))
        half = math.radians(float(arc.get("half_deg") or 10.0))
        arcs.append((center - half, center + half))
    stride = max(1, int(round(2 * math.pi * radius / spacing)))
    obstacle_hits = _floor_obstacles_of(venue, room)
    out: list[tuple[float, float, float, float]] = []
    for index in range(stride):
        angle = 2 * math.pi * index / stride
        if _circle_arc_blocked(angle, arcs):
            continue
        x = cx + math.cos(angle) * radius
        z = cz + math.sin(angle) * radius
        if obstacle_hits(x, z) or _in_signage_zone(room, x, z, PEDESTAL_RADIUS):
            continue
        yaw = math.degrees(math.atan2(-(cx - x), -(cz - z)))
        out.append((round(x, 3), round(floor_y, 3), round(z, 3), round(yaw, 2)))
    return out


def _room_floor_points(
    venue: Venue, room: dict[str, Any], count: int
) -> list[tuple[float, float, float, float]]:
    """沿房间内圈均匀摆台座：位置 (x, y, z) + 朝向房间中心的 yaw。

    先按 2.9 m 间距走一圈，跳过门洞；不够就加密到 1.45 m，再不够补一圈内环。
    """
    if count <= 0:
        return []
    try:
        floor_y = float(room.get("floor_y") or 0.0)
    except (TypeError, ValueError):
        floor_y = 0.0
    ctx = _layout_ctx_for(venue)
    if ctx is not None and (isinstance(room.get("layout"), dict) or isinstance(room.get("circle"), dict)):
        placed = ctx.place(str(room.get("id") or ""), count, radius=LAYOUT_RADIUS)
        if placed:
            return [
                (round(item["x"], 3), round(floor_y, 3), round(item["z"], 3), round(item["yaw"], 2))
                for item in placed
            ]
    if isinstance(room.get("circle"), dict):
        return _even_pick_points(_circle_floor_points(venue, room, count, floor_y), count)
    rect = _room_rect(room)
    if rect is None:
        return []
    x_low, z_low, x_high, z_high = rect
    center_x = (x_low + x_high) * 0.5
    center_z = (z_low + z_high) * 0.5
    doors = _room_doors(venue, room)
    door_points = _door_points(doors, rect)
    obstacle_hits = _floor_obstacles_of(venue, room)

    def collect(inset: float, spacing: float, wall_aware: bool) -> list[tuple[float, float, float, float]]:
        out: list[tuple[float, float, float, float]] = []
        for x, z in _ring_points(rect, inset, spacing):
            if wall_aware:
                side = _ring_side(x, z, rect, inset)
                along = x if side in ("south", "north") else z
                blocked = any(
                    other_side == side and abs(door_along - along) < FLOOR_DOOR_CLEAR
                    for other_side, door_along in doors
                )
            else:
                blocked = any(math.hypot(x - dx, z - dz) < FLOOR_DOOR_CLEAR * 0.8 for dx, dz in door_points)
            if blocked:
                continue
            if obstacle_hits(x, z) or _in_signage_zone(room, x, z, PEDESTAL_RADIUS):
                continue
            yaw = math.degrees(math.atan2(-(center_x - x), -(center_z - z)))
            out.append((round(x, 3), round(floor_y, 3), round(z, 3), round(yaw, 2)))
        return out

    points = collect(FLOOR_INSET, FLOOR_SPACING, True)
    if len(points) < count:
        points = collect(FLOOR_INSET, max(1.5, FLOOR_SPACING / 2.0), True)
    if len(points) < count:
        points = points + collect(FLOOR_INSET + 2.2, max(1.5, FLOOR_SPACING / 2.0), False)
    return _even_pick_points(points, count)


def _floor_point_usable(room: dict[str, Any], position: Any) -> bool:
    """方案坐标是否是合法的地面台座位：在房内，且明显离开了墙面。

    旧版方案把图片挂在墙上（离墙 0.12 m），那种坐标要重排；新方案的台座
    在距墙 FLOOR_INSET 的内圈上，直接沿用即可。
    """
    if not isinstance(position, list) or len(position) != 3:
        return False
    if not all(isinstance(value, (int, float)) for value in position):
        return False
    rect = _room_rect(room)
    if rect is None:
        return False
    x, z = float(position[0]), float(position[2])
    circle = room.get("circle")
    if isinstance(circle, dict):
        cx = float(circle.get("center_x") or 0.0)
        cz = float(circle.get("center_z") or 0.0)
        r_in = float(circle.get("radius_in") or 0.0)
        r_out = float(circle.get("radius_out") or 0.0)
        distance = math.hypot(x - cx, z - cz)
        return r_in + 0.4 <= distance <= r_out - 0.4
    x_low, z_low, x_high, z_high = rect
    margin = 0.8
    return x_low + margin <= x <= x_high - margin and z_low + margin <= z <= z_high - margin


def _pedestal_radius(placement: dict[str, Any]) -> float:
    """模型台（含玻璃柜）比图片台略大；都按外接圆预算。"""
    return 0.82 if str(placement.get("display") or "") == "model" else 0.70


def _room_circle(room: dict[str, Any]) -> tuple[float, float, float, float] | None:
    circle = room.get("circle")
    if not isinstance(circle, dict):
        return None
    try:
        return (
            float(circle.get("center_x") or 0.0),
            float(circle.get("center_z") or 0.0),
            float(circle.get("radius_in") or 0.0),
            float(circle.get("radius_out") or 0.0),
        )
    except (TypeError, ValueError):
        return None


def _wall_padding(room: dict[str, Any], radius: float) -> float:
    role = str(room.get("role") or "")
    return radius + (0.38 if role in ("gallery", "foyer") else 0.15)


def _spot_free(
    venue: Venue,
    room: dict[str, Any],
    x: float,
    z: float,
    radius: float,
    settled: list[tuple[float, float, float]],
) -> bool:
    """台座中心是否合法：在墙内、离家具一个台座半径、与已落台座不接触。"""
    pad = _wall_padding(room, radius)
    circle = _room_circle(room)
    if circle is not None:
        cx, cz, r_in, r_out = circle
        distance = math.hypot(x - cx, z - cz)
        if not (r_in + pad <= distance <= r_out - pad):
            return False
    else:
        rect = _room_rect(room)
        if rect is None:
            return False
        x_low, z_low, x_high, z_high = rect
        if not (x_low + pad <= x <= x_high - pad and z_low + pad <= z <= z_high - pad):
            return False
    if _floor_obstacles_of(venue, room)(x, z, radius):
        return False
    if _in_signage_zone(room, x, z, radius):
        return False
    for ox, oz, other in settled:
        if math.hypot(x - ox, z - oz) < radius + other + MIN_PED_GAP:
            return False
    return True


def _find_free_spot(
    venue: Venue,
    room: dict[str, Any],
    x: float,
    z: float,
    radius: float,
    settled: list[tuple[float, float, float]],
) -> tuple[float, float] | None:
    """从原位向外螺旋找最近的空位；环形房间先沿环向找，避免被挤到墙里。"""
    circle = _room_circle(room)
    if circle is not None:
        cx, cz, r_in, r_out = circle
        pad = _wall_padding(room, radius)
        low = r_in + (pad if r_in > 0.0 else 0.0)
        high = r_out - pad
        base_r = math.hypot(x - cx, z - cz)
        base_angle = math.atan2(z - cz, x - cx)
        for dr in (0.0, -0.2, -0.4, -0.6, 0.2, -0.9):
            probe_r = min(high, max(low, base_r + dr))
            if probe_r <= 0.0:
                continue
            for step in range(0, 37):
                for sign in ((1.0,) if step == 0 else (1.0, -1.0)):
                    angle = base_angle + sign * math.radians(4.0 * step)
                    nx = cx + math.cos(angle) * probe_r
                    nz = cz + math.sin(angle) * probe_r
                    if _spot_free(venue, room, nx, nz, radius, settled):
                        return (nx, nz)
    for ring in range(1, 41):
        distance = 0.15 * ring
        for step in range(24):
            angle = 2.0 * math.pi * step / 24.0
            nx = x + math.cos(angle) * distance
            nz = z + math.sin(angle) * distance
            if _spot_free(venue, room, nx, nz, radius, settled):
                return (nx, nz)
    if circle is not None:
        cx, cz, r_in, r_out = circle
        best: tuple[float, float] | None = None
        best_distance = float("inf")
        pad = _wall_padding(room, radius)
        radial = r_in + pad
        while radial <= r_out - pad:
            steps = max(8, int(2 * math.pi * radial / 0.35))
            for step in range(steps):
                angle = 2.0 * math.pi * step / steps
                nx = cx + math.cos(angle) * radial
                nz = cz + math.sin(angle) * radial
                if _spot_free(venue, room, nx, nz, radius, settled):
                    gap = math.hypot(nx - x, nz - z)
                    if gap < best_distance:
                        best_distance = gap
                        best = (nx, nz)
            radial += 0.35
        return best
    rect = _room_rect(room)
    if rect is None:
        return None
    x_low, z_low, x_high, z_high = rect
    pad = _wall_padding(room, radius)
    best = None
    best_distance = float("inf")
    gx = x_low + pad
    while gx <= x_high - pad:
        gz = z_low + pad
        while gz <= z_high - pad:
            if _spot_free(venue, room, gx, gz, radius, settled):
                gap = math.hypot(gx - x, gz - z)
                if gap < best_distance:
                    best_distance = gap
                    best = (gx, gz)
            gz += 0.25
        gx += 0.25
    return best


def _layout_ctx_for(venue: Venue):
    if VenueLayout is None:
        return None
    return VenueLayout({
        "rooms": list(venue.rooms),
        "floor_obstacles": list(venue.floor_obstacles),
    })


def _settle_room(
    venue: Venue, room: dict[str, Any], group: list[dict[str, Any]], warnings: list[str]
) -> None:
    """复核规划器给出的落位（墙体/装饰/门洞/厅牌净空/台座间距）。

    位置由共享排位引擎算好；这里只报告不挪动，避免把等距的一排打散。
    """
    ctx = _layout_ctx_for(venue)
    if ctx is None or not group:
        return
    room_id = str(room.get("id") or "")
    issues = ctx.validate(room_id, group, radius=LAYOUT_RADIUS)
    for issue in issues[:6]:
        warnings.append(f"「{room.get('name') or room_id}」{issue}")


def _plan_placements(
    exhibits: list[ExhibitPlan],
    venue: Venue,
    plan: dict[str, Any],
    warnings: list[str],
) -> tuple[list[dict[str, Any]], set[str]]:
    """按策展方案落位：位置由规划器算好，锚点只提供展具类型。"""
    entries: dict[str, dict[str, Any]] = {}
    for item in plan.get("placements") or []:
        if isinstance(item, dict) and item.get("exhibit_id"):
            entries[str(item["exhibit_id"])] = item
    anchor_ids = set(venue.anchor_ids)
    placements: list[dict[str, Any]] = []
    used: set[str] = set()
    for exhibit in sorted(
        exhibits,
        key=lambda item: (int(item.row.get("display_order") or 0), str(item.row.get("id") or "")),
    ):
        entry = entries.get(str(exhibit.row["id"]))
        if not entry:
            continue
        anchor_id = str(entry.get("anchor_id") or "")
        if anchor_id not in anchor_ids:
            warnings.append(
                f"策展方案里《{exhibit.title}》的锚点 {anchor_id!r} 不在场馆中，已改回默认分配。"
            )
            continue
        position = entry.get("position")
        if not (isinstance(position, list) and len(position) == 3):
            continue
        if not all(isinstance(value, (int, float)) for value in position):
            continue
        exhibit.anchor_id = anchor_id
        exhibit.anchor_kind = str(entry.get("anchor_kind") or "wall")
        placement: dict[str, Any] = {
            "anchor_id": anchor_id,
            "anchor_kind": exhibit.anchor_kind,
            "exhibit_id": str(exhibit.row["id"]),
            "display": exhibit.display,
            "position": [round(float(value), 3) for value in position],
            "rotation_y_deg": round(float(entry.get("rotation_y_deg") or 0.0), 2),
            "room_id": str(entry.get("room_id") or ""),
            "room_name": str(entry.get("room_name") or ""),
            "order": int(entry.get("order") or 0),
        }
        placements.append(placement)
        used.add(str(exhibit.row["id"]))
    # 方案坐标是唯一事实来源：前端预览、Godot 落位、展签编号必须指向同一点。
    # 规划器自 2026-11-29 起直接输出内圈台座位，所以这里只在坐标缺失、或者
    # 明显是旧版「贴墙挂画」坐标（离墙不足 0.8 m）时，才退回内圈重排。
    rooms_by_id = {str(room.get("id") or ""): room for room in venue.rooms}
    by_room: dict[str, list[dict[str, Any]]] = {}
    for placement in placements:
        by_room.setdefault(str(placement.get("room_id") or ""), []).append(placement)
    for room_id, group in by_room.items():
        room = rooms_by_id.get(room_id)
        if room is None:
            continue
        # 排位线房间（广场/庭院/礼堂/回廊/后园）的台座本来就贴墙成列，
        # 用"离墙不足 0.8 m 就是旧版挂画"的老判据会把整排判成失效、
        # 再按内圈重排，结果是展台互相叠在一起。这类房间以方案坐标为准。
        layout_block = room.get("layout") if isinstance(room.get("layout"), dict) else {}
        if not room.get("placement_lines") and not isinstance(layout_block.get("presets"), list):
            stale = [item for item in group if not _floor_point_usable(room, item.get("position"))]
            if stale:
                stale_ids = {id(item) for item in stale}
                points = _room_floor_points(venue, room, len(group))
                if len(points) < len(group):
                    warnings.append(
                        f"「{room.get('name') or room_id}」内圈只能排出 {len(points)} 个台座位，"
                        f"却有 {len(group)} 件展品，剩余展品沿用方案坐标。"
                    )
                # 只挪真正失效的那几件：旧写法按 zip 整组配对，会把本来没问题的
                # 展台也推到别人身上。
                pending = points[: len(stale)]
                for placement in stale:
                    if not pending:
                        break
                    point = pending.pop(0)
                    placement["position"] = [point[0], point[1], point[2]]
                    placement["rotation_y_deg"] = point[3]
        _settle_room(venue, room, group, warnings)
    return placements, used


def _assign_placements(
    exhibits: list[ExhibitPlan],
    venue: Venue,
    warnings: list[str],
    plan: dict[str, Any] | None = None,
) -> list[dict[str, Any]]:
    anchors = _ordered_anchors(list(venue.anchors[:MAX_PLACEMENTS]), venue)
    if len(venue.anchors) > MAX_PLACEMENTS:
        warnings.append(
            f"场馆 {venue.room_style} 共有 {len(venue.anchors)} 个锚点/槽位，"
            f"展览包 placements 最多只使用前 {MAX_PLACEMENTS} 个。"
        )
    used: set[str] = set()

    def take(preferred_kinds: tuple[str, ...] | None) -> dict[str, Any] | None:
        if preferred_kinds is not None:
            for anchor in anchors:
                if anchor["id"] in used:
                    continue
                if anchor["kind"] in preferred_kinds:
                    used.add(anchor["id"])
                    return anchor
        for anchor in anchors:
            if anchor["id"] not in used:
                used.add(anchor["id"])
                return anchor
        return None

    ordered = sorted(
        exhibits,
        key=lambda item: (int(item.row.get("display_order") or 0), str(item.row.get("id") or "")),
    )
    placements: list[dict[str, Any]] = []
    planned_ids: set[str] = set()
    if plan and plan.get("placements"):
        placements, planned_ids = _plan_placements(exhibits, venue, plan, warnings)
        # 方案里的锚点会被多件展品复用（位置由 position 覆盖），
        # 兜底分配必须避开它们，否则会出现“同锚点无位置覆盖”的冲突。
        used.update(str(item["anchor_id"]) for item in placements)
    phases: tuple[tuple[str, tuple[str, ...] | None], ...] = (
        ("model", MODEL_ANCHOR_KINDS),
        ("image", (WALL_ANCHOR_KIND,)),
        ("placeholder", None),
    )
    for phase_display, preferred in phases:
        for exhibit in ordered:
            if exhibit.display != phase_display:
                continue
            if str(exhibit.row["id"]) in planned_ids:
                continue
            anchor = take(preferred)
            if anchor is None:
                raise ExportError(
                    f"场馆 {venue.room_style} 锚点不足，展品《{exhibit.title}》无法分配唯一锚点。"
                )
            exhibit.anchor_id = str(anchor["id"])
            exhibit.anchor_kind = str(anchor["kind"])
            if phase_display == "model" and exhibit.anchor_kind not in MODEL_ANCHOR_KINDS:
                warnings.append(
                    f"模型展品《{exhibit.title}》未能分配到台座/展柜/地面锚点，"
                    f"已回退到 {exhibit.anchor_kind} 锚点 {exhibit.anchor_id}。"
                )
            placement: dict[str, Any] = {
                "anchor_id": exhibit.anchor_id,
                "anchor_kind": exhibit.anchor_kind,
                "exhibit_id": str(exhibit.row["id"]),
                "display": exhibit.display,
            }
            if phase_display == "model" and exhibit.anchor_kind == WALL_ANCHOR_KIND:
                # Freestanding plinth on a wall slot: stand it off the wall and
                # face the room so the display never beds into the wall mesh.
                yaw = _interior_yaw_deg(anchor, venue)
                forward = _yaw_forward_deg(yaw)
                position = _anchor_position(anchor)
                if position is not None:
                    placement["position"] = [
                        round(position[0] + forward[0] * WALL_DISPLAY_STANDOFF, 3),
                        round(position[1], 3),
                        round(position[2] + forward[1] * WALL_DISPLAY_STANDOFF, 3),
                    ]
                if abs(yaw - _anchor_yaw(anchor)) > 0.01:
                    placement["rotation_y_deg"] = round(yaw, 2)
            placements.append(placement)
    return placements


# ---------------------------------------------------------------------------
# Bundle construction
# ---------------------------------------------------------------------------


def _finalize_exhibit(exhibit: ExhibitPlan, warnings: list[str]) -> None:
    """Resolve per-exhibit display/cover/model from actually copied media."""
    row = exhibit.row
    for plan in exhibit.plans:
        if plan.usable:
            continue
        kind_cn = KIND_CN.get(plan.kind, "素材")
        exhibit.missing.append(f"{kind_cn}素材 {plan.asset_id}：{plan.problem or '不可用'}")
    exhibit.missing = list(dict.fromkeys(exhibit.missing))
    exhibit.cover_plan = _select_media(
        exhibit,
        "image",
        str(row.get("cover_asset_id") or ""),
        warnings,
        "cover_asset_id",
    )
    exhibit.model_plan = _select_media(
        exhibit,
        "model",
        str(row.get("model_asset_id") or ""),
        warnings,
        "model_asset_id",
    )
    if exhibit.model_plan is not None:
        exhibit.display = "model"
    elif exhibit.usable_media["image"]:
        exhibit.display = "image"
    else:
        exhibit.display = "placeholder"
        warnings.append(f"展品《{exhibit.title}》没有可用媒体素材，将使用占位展示。")


def _story_block(
    plan: dict[str, Any] | None,
    placements: list[dict[str, Any]],
    venue: Venue,
    fallback_title: str = "",
) -> dict[str, Any]:
    """把策展方案翻成观众能读的故事线：章节顺序、归属展厅、本章展品。

    客户端只认这一块，不需要知道规划器的打分过程。没有方案时返回空对象，
    旧展览包照旧能打开，只是没有章节导览。
    """
    if not isinstance(plan, dict):
        return {}
    themes = [item for item in plan.get("themes") or [] if isinstance(item, dict)]
    if not themes:
        return {}
    order_of: dict[str, int] = {}
    for placement in placements:
        order_of[str(placement.get("exhibit_id") or "")] = int(placement.get("order") or 0)
    rooms = {str(room.get("id") or ""): room for room in venue.rooms}
    chapters: list[dict[str, Any]] = []
    for index, theme in enumerate(sorted(themes, key=lambda item: int(item.get("order") or 0)), start=1):
        room_id = str(theme.get("room_id") or "")
        room = rooms.get(room_id) or {}
        exhibit_ids = [str(item) for item in theme.get("exhibit_ids") or []]
        exhibit_ids.sort(key=lambda exhibit_id: order_of.get(exhibit_id, 0))
        chapters.append(
            {
                "index": index,
                "name": str(theme.get("name") or ""),
                "thesis": str(theme.get("thesis") or ""),
                "room_id": room_id,
                "room_name": str(theme.get("room_name") or room.get("name") or ""),
                "room_name_en": str(room.get("name_en") or room.get("english") or ""),
                "entry": room.get("entry") or {},
                "exhibit_ids": exhibit_ids,
                "exhibit_count": len(exhibit_ids),
            }
        )
    for position, chapter in enumerate(chapters):
        following = chapters[position + 1] if position + 1 < len(chapters) else None
        chapter["next_room_id"] = following["room_id"] if following else ""
        chapter["next_room_name"] = following["room_name"] if following else ""
        chapter["next_name"] = following["name"] if following else ""
    return {
        "title": str(plan.get("title") or fallback_title),
        "thesis": str(plan.get("thesis") or ""),
        "chapters": chapters,
    }


def _exhibit_payload(
    exhibit: ExhibitPlan,
    chapter_by_exhibit: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    row = exhibit.row
    usable = exhibit.usable_media
    media = {
        MEDIA_FIELD_NAMES["image"]: [_media_item(plan) for plan in _dedupe_plans(usable["image"])],
        MEDIA_FIELD_NAMES["model"]: [_media_item(plan) for plan in _dedupe_plans(usable["model"])],
        MEDIA_FIELD_NAMES["audio"]: [_media_item(plan) for plan in _dedupe_plans(usable["audio"])],
    }
    return {
        "id": str(row["id"]),
        "display_order": int(row.get("display_order") or 0),
        "title": str(row.get("title") or ""),
        "category": str(row.get("category") or ""),
        "verification_status": str(row.get("verification_status") or ""),
        "anchor_id": exhibit.anchor_id,
        "cover_asset_id": exhibit.cover_plan.asset_id if exhibit.cover_plan else None,
        "model_asset_id": exhibit.model_plan.asset_id if exhibit.model_plan else None,
        "label": {
            # Public label contract: overview = DB introduction,
            # introduction = DB detailed_description. Never fall back to
            # user_description.
            "overview": str(row.get("introduction") or ""),
            "introduction": str(row.get("detailed_description") or ""),
        },
        "media": media,
        "missing": exhibit.missing,
        "chapter": (chapter_by_exhibit or {}).get(str(row["id"])) or {},
    }


def _render_readme(bundle: dict[str, Any]) -> str:
    exhibition = bundle["exhibition"]
    venue = bundle["venue"]
    media = bundle["media"]
    warnings = bundle["warnings"]
    missing_total = sum(len(item["missing"]) for item in bundle["exhibits"])
    lines = [
        "数字策展平台 · Godot 真实本地展览包（Gate 2）",
        "=============================================",
        "",
        f"展览：{exhibition['title']}",
        f"展览 ID：{exhibition['id']}",
        f"绑定场馆：{venue['name']}（{venue['id']}）",
        f"场馆场景：{venue['scene']}",
        f"清单版本：{bundle['schema_version']}（bundle_version={bundle['bundle_version']}）",
        f"生成时间：{bundle['generated_at']}",
        f"生成器：{bundle['generator']}",
        "",
        "这是什么",
        "--------",
        "这是 Gate 2 的“真实本地展览包”：展签文字、图片、GLB 模型与音频均从本地 SQLite",
        "策展数据库和上传目录复制而来，Godot 可按 exhibition.json 读取展品、展签与媒体。",
        "它不是线上发布物，也不是最终安装包或对外发布渠道产物；生成过程只读本地 SQLite 与",
        "上传目录，不调用联网搜索、大模型或 Tripo API，也不会写入生产数据库。",
        "场馆本身是 Godot 应用内置资产；本目录的 venue.json 是",
        "godot/venues/<room_style>/venue.json 的原样拷贝，场馆场景不随展览包分发。",
        "",
        "目录结构",
        "--------",
        "exhibition.json  入口清单（Godot loader 读取）",
        "venue.json       场馆锚点清单（原样拷贝）",
        "images/          展品图片（<asset_id>.<扩展名>）",
        "models/          展品 GLB 模型",
        "audio/           展品音频（ogg/mp3/wav）",
        "README.txt       本说明",
        "",
        "清单摘要",
        "--------",
        f"展品：{len(bundle['exhibits'])} 件；placements：{len(bundle['placements'])} 个",
        f"图片：{media['image_count']} 个；模型：{media['model_count']} 个；"
        f"音频：{media['audio_count']} 个",
        f"警告：{len(warnings)} 条；缺失素材记录：{missing_total} 条",
        "",
        "读取约定",
        "--------",
        "- 所有媒体路径均相对本目录，使用 / 分隔；文件已随包复制，可直接加载。",
        "- 每个展品唯一绑定一个场馆锚点（placements[].anchor_id）。",
        "- label.overview 对应展签“概览”，label.introduction 对应展签“介绍”。",
        "- 模型展品优先分配到 plinth/vitrine/floor 锚点，图片展品优先分配到 wall 锚点。",
    ]
    if warnings:
        lines.extend(["", "警告摘录", "--------"])
        for message in warnings[:20]:
            lines.append(f"- {message}")
        if len(warnings) > 20:
            lines.append(f"- ……另有 {len(warnings) - 20} 条，完整内容见 exhibition.json 的 warnings 字段。")
        lines.append("")
        lines.append("完整警告与逐件缺失素材见 exhibition.json 的 warnings 与 exhibits[].missing。")
    lines.append("")
    return "\n".join(lines)


def _build_in_staging(
    staging: Path,
    *,
    exhibition: dict[str, Any],
    exhibits: list[dict[str, Any]],
    assets: list[dict[str, Any]],
    venue: Venue,
    notes: dict[str, Any],
    uploads_root: Path,
    warnings: list[str],
) -> dict[str, Any]:
    for directory in MEDIA_DIRS.values():
        (staging / directory).mkdir(parents=True, exist_ok=True)

    planner = MediaPlanner(uploads_root, warnings)
    assets_by_id = {str(asset.get("id") or ""): asset for asset in assets}
    assets_by_exhibit: dict[str, list[dict[str, Any]]] = {}
    for asset in assets:
        exhibit_id = str(asset.get("exhibit_id") or "").strip()
        if exhibit_id:
            assets_by_exhibit.setdefault(exhibit_id, []).append(asset)

    exhibit_plans: list[ExhibitPlan] = []
    for row in exhibits:
        plan = ExhibitPlan(row=row, context=f"展品《{row.get('title') or ''}》")
        seen: set[str] = set()
        for asset in assets_by_exhibit.get(str(row["id"]), []):
            asset_plan = planner.plan(asset, plan.context)
            plan.plans.append(asset_plan)
            if asset_plan.kind:
                plan.media[asset_plan.kind].append(asset_plan)
            seen.add(asset_plan.asset_id)
        for field_name in ("cover_asset_id", "model_asset_id"):
            ref_id = str(row.get(field_name) or "").strip()
            if not ref_id or ref_id in seen:
                continue
            ref_row = assets_by_id.get(ref_id)
            if ref_row is None:
                warnings.append(f"{plan.context}：{field_name}={ref_id} 在数据库素材中不存在，已忽略。")
                continue
            asset_plan = planner.plan(ref_row, plan.context)
            plan.plans.append(asset_plan)
            if asset_plan.kind:
                plan.media[asset_plan.kind].append(asset_plan)
            seen.add(asset_plan.asset_id)
        exhibit_plans.append(plan)

    planner.copy_all(staging)

    for exhibit in exhibit_plans:
        _finalize_exhibit(exhibit, warnings)
    plan = notes.get("curation_plan")
    if isinstance(plan, dict):
        plan_style = str(plan.get("venue") or "").strip()
        plan_style = ROOM_STYLE_VENUE_ALIASES.get(plan_style, plan_style)
        if plan_style and plan_style != venue.venue_id:
            raise ExportError(
                f"策展方案对应场馆 {plan_style!r}，但当前展览展厅是 {venue.venue_id!r}；"
                "请先在策展规划步骤重新生成方案，避免把旧场馆坐标套进新场馆。"
            )
        current_ids = {str(row["id"]) for row in exhibits}
        plan_ids = {
            str(item.get("exhibit_id") or "")
            for item in plan.get("placements") or []
            if isinstance(item, dict)
        }
        if plan_ids != current_ids:
            warnings.append("策展方案与当前展品清单不一致（展品有增减），本次按默认规则落位；建议重新规划。")
            plan = None
    placements = _assign_placements(
        exhibit_plans,
        venue,
        warnings,
        plan if isinstance(plan, dict) else None,
    )
    story = _story_block(
        plan if isinstance(plan, dict) else None,
        placements,
        venue,
        str(exhibition.get("title") or ""),
    )
    chapter_by_exhibit: dict[str, dict[str, Any]] = {}
    for chapter in story.get("chapters") or []:
        for position, exhibit_id in enumerate(chapter.get("exhibit_ids") or [], start=1):
            chapter_by_exhibit[str(exhibit_id)] = {
                "index": int(chapter["index"]),
                "name": str(chapter["name"]),
                "order": position,
            }
    payloads = [_exhibit_payload(exhibit, chapter_by_exhibit) for exhibit in exhibit_plans]

    # Count unique copied files per kind.
    copied_files: dict[str, set[str]] = {"image": set(), "model": set(), "audio": set()}
    for asset_plan in planner.cache.values():
        if asset_plan.usable:
            copied_files[asset_plan.kind].add(asset_plan.copied_rel)

    warnings = list(dict.fromkeys(warnings))
    bundle = {
        "schema_version": BUNDLE_SCHEMA,
        "bundle_version": BUNDLE_VERSION,
        "bundle_id": str(exhibition["id"]),
        "generated_at": utc_now(),
        "generator": GENERATOR,
        "venue": {
            "id": venue.venue_id,
            "name": venue.name,
            "name_en": venue.name_en,
            "scene": venue.scene,
            "manifest": "venue.json",
            "anchor_count": len(venue.anchors),
            "anchor_ids": venue.anchor_ids,
        },
        "exhibition": {
            "id": str(exhibition["id"]),
            # 展览标题也是策展产物：规划器给过名字就用它，原始标题留在 source_title。
            "title": str(story.get("title") or exhibition.get("title") or ""),
            "source_title": str(exhibition.get("title") or ""),
            "theme": str(exhibition.get("theme") or ""),
            "summary": str(exhibition.get("summary") or ""),
            "curatorial_statement": str(exhibition.get("curatorial_statement") or ""),
            "room_style": venue.room_style,
            "status": str(exhibition.get("status") or ""),
            "source_flow": _source_flow(notes),
        },
        "placements": placements,
        "story": story,
        "exhibits": payloads,
        "warnings": warnings,
        "media": {
            "included": True,
            "image_count": len(copied_files["image"]),
            "model_count": len(copied_files["model"]),
            "audio_count": len(copied_files["audio"]),
        },
    }

    shutil.copyfile(venue.manifest_path, staging / "venue.json")
    _write_json_atomic(staging / "exhibition.json", bundle)
    (staging / "README.txt").write_text(_render_readme(bundle), encoding="utf-8")
    return bundle


# ---------------------------------------------------------------------------
# Verification of the written bundle
# ---------------------------------------------------------------------------


def _check_media_item(
    bundle_dir: Path,
    item: Any,
    kind: str,
    context: str,
    referenced: dict[str, set[str]],
) -> str | None:
    problems: list[str] = []
    if not isinstance(item, dict):
        return f"{context} 不是 JSON 对象"
    for key in MEDIA_ITEM_KEYS:
        if key not in item:
            problems.append(f"{context} 缺少字段 {key}")
    file_value = item.get("file")
    if not isinstance(file_value, str) or not file_value.strip():
        problems.append(f"{context}.file 为空或不是字符串")
        return "；".join(problems)
    relative = PurePosixPath(file_value)
    expected_dir = MEDIA_DIRS[kind]
    if relative.is_absolute() or ".." in relative.parts:
        problems.append(f"{context}.file 不是安全的相对路径：{file_value}")
    elif len(relative.parts) < 2 or relative.parts[0] != expected_dir:
        problems.append(f"{context}.file 必须以 {expected_dir}/ 开头：{file_value}")
    target = bundle_dir.joinpath(*relative.parts)
    if not target.is_file():
        problems.append(f"{context}.file 指向的文件不存在：{file_value}")
    else:
        size = target.stat().st_size
        declared = item.get("size_bytes")
        if not isinstance(declared, int) or declared != size:
            problems.append(f"{context}.size_bytes 与实际文件大小不一致（{declared} != {size}）")
        if size <= 0:
            problems.append(f"{context}.file 是空文件：{file_value}")
        referenced[expected_dir].add(relative.name)
    asset_id = item.get("asset_id")
    if not isinstance(asset_id, str) or not asset_id:
        problems.append(f"{context}.asset_id 为空或不是字符串")
    for field_name in ("is_ai_generated", "is_ai_reconstruction"):
        if not isinstance(item.get(field_name), bool):
            problems.append(f"{context}.{field_name} 不是布尔值")
    for field_name in (
        "mime_type",
        "original_name",
        "source_type",
        "creator",
        "institution",
        "license",
        "attribution",
    ):
        if not isinstance(item.get(field_name), str):
            problems.append(f"{context}.{field_name} 不是字符串")
    return "；".join(problems) if problems else None


def _has_position(placement: dict[str, Any]) -> bool:
    """placement 自带 position 时，锚点只是展具类型，可被多件展品复用。"""
    value = placement.get("position")
    if not isinstance(value, list) or len(value) != 3:
        return False
    return all(isinstance(item, (int, float)) for item in value)


def verify_bundle(bundle_dir: Path, venue_source: Path) -> list[str]:
    """Self-check the written bundle; returns a list of problems (empty = OK)."""
    problems: list[str] = []
    manifest_path = bundle_dir / "exhibition.json"
    if not manifest_path.is_file():
        return [f"缺少清单：{manifest_path}"]
    try:
        bundle = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return [f"exhibition.json 无法解析：{exc}"]
    if not isinstance(bundle, dict):
        return ["exhibition.json 不是 JSON 对象"]

    for key, expected in (("schema_version", BUNDLE_SCHEMA), ("bundle_version", BUNDLE_VERSION)):
        if bundle.get(key) != expected:
            problems.append(f"exhibition.json 的 {key}={bundle.get(key)!r}，应为 {expected!r}")
    bundle_id = bundle.get("bundle_id")
    if not isinstance(bundle_id, str) or not SAFE_ID.match(bundle_id):
        problems.append("bundle_id 不安全或缺失")
    if not isinstance(bundle.get("generated_at"), str) or not bundle["generated_at"]:
        problems.append("generated_at 缺失")
    if not isinstance(bundle.get("generator"), str) or not bundle["generator"]:
        problems.append("generator 缺失")
    if not isinstance(bundle.get("warnings"), list):
        problems.append("warnings 不是数组")

    # venue.json must be a byte-identical copy of the Godot venue manifest.
    venue_file = bundle_dir / "venue.json"
    anchor_kinds: dict[str, str] = {}
    anchor_ids: list[str] = []
    if not venue_file.is_file():
        problems.append("缺少 venue.json")
    else:
        try:
            if venue_file.read_bytes() != venue_source.read_bytes():
                problems.append("venue.json 与 godot/venues 下的场馆清单不是原样拷贝")
            venue_manifest = json.loads(venue_file.read_text(encoding="utf-8"))
            raw_anchors = venue_manifest.get("anchors") if isinstance(venue_manifest, dict) else None
            if not isinstance(raw_anchors, list) or not raw_anchors:
                problems.append("venue.json 没有 anchors")
            else:
                for index, anchor in enumerate(raw_anchors):
                    if not isinstance(anchor, dict):
                        problems.append(f"venue.json 第 {index + 1} 个锚点不是对象")
                        continue
                    anchor_id = str(anchor.get("id") or "")
                    kind = str(anchor.get("kind") or "")
                    if not anchor_id or not kind:
                        problems.append(f"venue.json 第 {index + 1} 个锚点缺少 id/kind")
                        continue
                    if anchor_id in anchor_kinds:
                        problems.append(f"venue.json 锚点 id 重复：{anchor_id}")
                    anchor_ids.append(anchor_id)
                    anchor_kinds[anchor_id] = kind
            # Extra slots are part of the placement budget and must line up with
            # the manifest venue block too.
            raw_extra = venue_manifest.get("extra_slots") if isinstance(venue_manifest, dict) else None
            if raw_extra is not None:
                if not isinstance(raw_extra, list):
                    problems.append("venue.json 的 extra_slots 不是数组")
                else:
                    for index, slot in enumerate(raw_extra):
                        if not isinstance(slot, dict):
                            problems.append(f"venue.json 第 {index + 1} 个 extra slot 不是对象")
                            continue
                        slot_id = str(slot.get("id") or "")
                        kind = str(slot.get("kind") or "")
                        if not slot_id or not kind:
                            problems.append(f"venue.json 第 {index + 1} 个 extra slot 缺少 id/kind")
                            continue
                        if slot_id in anchor_kinds:
                            problems.append(f"venue.json 槽位 id 重复：{slot_id}")
                        anchor_ids.append(slot_id)
                        anchor_kinds[slot_id] = kind
        except (OSError, json.JSONDecodeError) as exc:
            problems.append(f"venue.json 无法解析：{exc}")

    venue_block = bundle.get("venue")
    if not isinstance(venue_block, dict):
        problems.append("venue 块缺失或不是对象")
    else:
        if venue_block.get("manifest") != "venue.json":
            problems.append("venue.manifest 必须为 venue.json")
        if anchor_ids and venue_block.get("anchor_ids") != anchor_ids:
            problems.append("venue.anchor_ids 与 venue.json 的锚点不一致")
        if anchor_ids and venue_block.get("anchor_count") != len(anchor_ids):
            problems.append("venue.anchor_count 与 venue.json 的锚点数量不一致")
        for key in ("id", "name", "name_en", "scene"):
            if not isinstance(venue_block.get(key), str):
                problems.append(f"venue.{key} 不是字符串")

    exhibition = bundle.get("exhibition")
    if not isinstance(exhibition, dict):
        problems.append("exhibition 块缺失或不是对象")
    else:
        for key in (
            "id",
            "title",
            "theme",
            "summary",
            "curatorial_statement",
            "room_style",
            "status",
            "source_flow",
        ):
            if not isinstance(exhibition.get(key), str):
                problems.append(f"exhibition.{key} 不是字符串")
        if exhibition.get("status") != "published":
            problems.append("exhibition.status 不是 published")
        if exhibition.get("source_flow") not in {"staged_v2", "legacy"}:
            problems.append("exhibition.source_flow 取值不合法")

    exhibits = bundle.get("exhibits")
    placements = bundle.get("placements")
    referenced: dict[str, set[str]] = {"images": set(), "models": set(), "audio": set()}
    if not isinstance(exhibits, list) or not exhibits:
        problems.append("exhibits 为空或不是数组")
        exhibits = []
    if not isinstance(placements, list):
        problems.append("placements 不是数组")
        placements = []
    if placements and len(placements) > MAX_PLACEMENTS:
        problems.append(f"placements 超过 {MAX_PLACEMENTS} 个上限（{len(placements)}）")

    placement_by_exhibit: dict[str, dict[str, Any]] = {}
    placement_anchors: list[str] = []
    for index, placement in enumerate(placements):
        if not isinstance(placement, dict):
            problems.append(f"placements[{index}] 不是对象")
            continue
        for key in PLACEMENT_KEYS:
            if key not in placement:
                problems.append(f"placements[{index}] 缺少字段 {key}")
        anchor_id = str(placement.get("anchor_id") or "")
        exhibit_id = str(placement.get("exhibit_id") or "")
        display = placement.get("display")
        if display not in {"model", "image", "placeholder"}:
            problems.append(f"placements[{index}].display 取值不合法：{display!r}")
        if anchor_kinds and anchor_id not in anchor_kinds:
            problems.append(f"placements[{index}] 的锚点不在 venue.json 中：{anchor_id!r}")
        elif not _has_position(placement):
            placement_anchors.append(anchor_id)
        if anchor_kinds and placement.get("anchor_kind") != anchor_kinds.get(anchor_id):
            problems.append(
                f"placements[{index}].anchor_kind 与 venue.json 不一致："
                f"{placement.get('anchor_kind')!r}"
            )
        if exhibit_id in placement_by_exhibit:
            problems.append(f"展品 {exhibit_id} 有重复 placement")
        placement_by_exhibit[exhibit_id] = placement
    if len(set(placement_anchors)) != len(placement_anchors):
        problems.append("placements 中存在重复锚点（每个展品必须唯一绑定锚点）")
    if len(exhibits) != len(placements):
        problems.append(f"placements 数量（{len(placements)}）与展品数量（{len(exhibits)}）不一致")

    exhibit_ids: list[str] = []
    exhibit_anchors: list[str] = []
    for index, exhibit in enumerate(exhibits):
        if not isinstance(exhibit, dict):
            problems.append(f"exhibits[{index}] 不是对象")
            continue
        context = f"exhibits[{index}]({exhibit.get('id', '?')})"
        for key in EXHIBIT_KEYS:
            if key not in exhibit:
                problems.append(f"{context} 缺少字段 {key}")
        exhibit_id = str(exhibit.get("id") or "")
        if not exhibit_id:
            problems.append(f"{context}.id 为空")
        exhibit_ids.append(exhibit_id)
        if not isinstance(exhibit.get("display_order"), int):
            problems.append(f"{context}.display_order 不是整数")
        for key in ("title", "category", "verification_status"):
            if not isinstance(exhibit.get(key), str):
                problems.append(f"{context}.{key} 不是字符串")
        anchor_id = str(exhibit.get("anchor_id") or "")
        exhibit_anchors.append(anchor_id)
        if anchor_id not in anchor_kinds:
            problems.append(f"{context}.anchor_id 不在 venue.json 中：{anchor_id!r}")
        placement = placement_by_exhibit.get(exhibit_id)
        if placement is None:
            problems.append(f"{context} 没有对应 placement")
        else:
            if placement.get("anchor_id") != anchor_id:
                problems.append(f"{context}.anchor_id 与 placement 不一致")
            if placement.get("display") != _display_of(exhibit):
                problems.append(f"{context} 的展示方式与 media 不一致")
        label = exhibit.get("label")
        if not isinstance(label, dict):
            problems.append(f"{context}.label 不是对象")
        else:
            if "user_description" in label:
                problems.append(f"{context}.label 不得包含 user_description")
            for key in ("overview", "introduction"):
                if not isinstance(label.get(key), str):
                    problems.append(f"{context}.label.{key} 不是字符串")
        media = exhibit.get("media")
        if not isinstance(media, dict):
            problems.append(f"{context}.media 不是对象")
            media = {}
        usable_counts: dict[str, int] = {}
        for kind, field_name in MEDIA_FIELD_NAMES.items():
            items = media.get(field_name)
            if not isinstance(items, list):
                problems.append(f"{context}.media.{field_name} 不是数组")
                items = []
            usable_counts[kind] = len(items)
            for item_index, item in enumerate(items):
                item_problem = _check_media_item(
                    bundle_dir,
                    item,
                    kind,
                    f"{context}.media.{field_name}[{item_index}]",
                    referenced,
                )
                if item_problem:
                    problems.append(item_problem)
        if not isinstance(exhibit.get("missing"), list):
            problems.append(f"{context}.missing 不是数组")
        display = _display_of(exhibit)
        if display == "model":
            model_id = exhibit.get("model_asset_id")
            model_ids = {
                item.get("asset_id")
                for item in media.get("models", [])
                if isinstance(item, dict)
            }
            if not isinstance(model_id, str) or model_id not in model_ids:
                problems.append(f"{context}.display=model 但 model_asset_id 不指向可用模型")
        elif display == "image":
            image_ids = {
                item.get("asset_id")
                for item in media.get("images", [])
                if isinstance(item, dict)
            }
            if not image_ids:
                problems.append(f"{context}.display=image 但没有图片素材")
            if exhibit.get("cover_asset_id") not in image_ids:
                problems.append(f"{context}.cover_asset_id 不指向可用图片")
        else:
            if usable_counts.get("model") or usable_counts.get("image"):
                problems.append(f"{context}.display=placeholder 但存在可用媒体")

    if len(set(exhibit_ids)) != len(exhibit_ids):
        problems.append("exhibits 中存在重复展品 id")
    shared = [
        str(item.get("anchor_id") or "")
        for item in exhibits
        if isinstance(item, dict)
        and not _has_position(placement_by_exhibit.get(str(item.get("id") or "")) or {})
    ]
    if len(set(shared)) != len(shared):
        problems.append("多个展品绑定了同一个锚点（且没有各自的位置）")

    media_block = bundle.get("media")
    if not isinstance(media_block, dict):
        problems.append("media 块缺失或不是对象")
    else:
        if media_block.get("included") is not True:
            problems.append("media.included 必须为 true")
        for kind, field_name in MEDIA_FIELD_NAMES.items():
            if not isinstance(media_block.get(f"{kind}_count"), int):
                problems.append(f"media.{kind}_count 不是整数")
        expected_counts = {
            "image": len(referenced["images"]),
            "model": len(referenced["models"]),
            "audio": len(referenced["audio"]),
        }
        for kind, count in expected_counts.items():
            if media_block.get(f"{kind}_count") != count:
                problems.append(
                    f"media.{kind}_count={media_block.get(f'{kind}_count')!r} 与实际文件数 {count} 不一致"
                )

    # No stale files may survive inside the bundle (--force cleanup contract).
    for directory in MEDIA_DIRS.values():
        folder = bundle_dir / directory
        if not folder.is_dir():
            problems.append(f"缺少媒体目录：{directory}/")
            continue
        for child in sorted(folder.iterdir()):
            if child.is_dir():
                problems.append(f"媒体目录内出现意外子目录：{directory}/{child.name}")
            elif child.name not in referenced[directory]:
                problems.append(f"存在未被 exhibition.json 引用的残留文件：{directory}/{child.name}")
    expected_root = {"exhibition.json", "venue.json", "README.txt", *MEDIA_DIRS.values()}
    for child in sorted(bundle_dir.iterdir()):
        if child.name not in expected_root:
            problems.append(f"bundle 根目录存在意外文件：{child.name}")
    if not (bundle_dir / "README.txt").is_file():
        problems.append("缺少 README.txt")
    return problems


def _display_of(exhibit: dict[str, Any]) -> str:
    media = exhibit.get("media")
    if not isinstance(media, dict):
        return "placeholder"
    if isinstance(media.get("models"), list) and media["models"]:
        return "model"
    if isinstance(media.get("images"), list) and media["images"]:
        return "image"
    return "placeholder"


# ---------------------------------------------------------------------------
# Output directory handling and export entry point
# ---------------------------------------------------------------------------


def _prepare_output_root(output_root: Path) -> Path:
    try:
        output_root = output_root.expanduser()
        output_root.mkdir(parents=True, exist_ok=True)
        resolved = output_root.resolve()
    except OSError as exc:
        raise ExportError(f"无法创建输出目录 {output_root}: {exc}") from exc
    if not resolved.is_dir():
        raise ExportError(f"输出路径不是目录：{resolved}")
    return resolved


def _safe_bundle_target(output_root: Path, exhibition_id: str) -> Path:
    if not SAFE_ID.match(exhibition_id):
        raise ExportError("exhibition_id 只能包含字母、数字、下划线和短横线（最长 64）")
    target = (output_root / exhibition_id).resolve()
    if target.parent != output_root:
        raise ExportError(f"输出路径越出导出根目录，已拒绝：{target}")
    return target


def _validate_existing_target(target: Path) -> None:
    if target.is_symlink() or target.is_junction():
        raise ExportError(f"目标路径是符号链接/联接，拒绝清理：{target}")
    if target.exists() and not target.is_dir():
        raise ExportError(f"目标路径已存在但不是普通目录，拒绝清理：{target}")


def _remove_existing_target(target: Path, output_root: Path) -> None:
    _validate_existing_target(target)
    if target.parent != output_root:
        raise ExportError(f"拒绝清理导出根目录之外的路径：{target}")
    shutil.rmtree(target)


def _swap_staging_into_place(staging: Path, target: Path, output_root: Path, force: bool) -> None:
    if target.exists() or target.is_symlink():
        if not force:
            raise ExportError(f"目标目录已存在：{target}（使用 --force 清理后重建）")
        _remove_existing_target(target, output_root)
    try:
        staging.rename(target)
    except OSError as exc:
        raise ExportError(f"无法把临时目录移动到目标位置：{exc}") from exc


def export_bundle(
    *,
    db_path: Path,
    exhibition_id: str,
    uploads_root: Path,
    output_root: Path,
    force: bool,
) -> dict[str, Any]:
    if not SAFE_ID.match(exhibition_id):
        raise ExportError("exhibition_id 只能包含字母、数字、下划线和短横线（最长 64）")
    venues = load_venues()

    connection = _connect_readonly(db_path)
    try:
        _require_schema(connection)
        exhibition_row = connection.execute(
            "SELECT * FROM exhibitions WHERE id = ?", (exhibition_id,)
        ).fetchone()
        if exhibition_row is None:
            raise ExportError(f"没有找到展览：{exhibition_id}")
        exhibition = _row_dict(exhibition_row)
        if str(exhibition.get("status") or "").strip() != "published":
            raise ExportError(
                f"展览状态为 {exhibition.get('status')!r}，只有已发布（published）的展览可以导出。"
            )
        room_style = str(exhibition.get("room_style") or exhibition.get("visual_style") or "").strip()
        venue = _venue_for_room_style(room_style, venues)
        exhibits = [
            _row_dict(row)
            for row in connection.execute(
                "SELECT * FROM exhibits WHERE exhibition_id = ? "
                "ORDER BY display_order, created_at, id",
                (exhibition_id,),
            ).fetchall()
        ]
        assets = [
            _row_dict(row)
            for row in connection.execute(
                "SELECT * FROM assets WHERE exhibition_id = ? ORDER BY sort_order, created_at, id",
                (exhibition_id,),
            ).fetchall()
        ]
    except sqlite3.Error as exc:
        raise ExportError(f"读取展览数据失败：{exc}") from exc
    finally:
        connection.close()

    if not exhibits:
        raise ExportError(f"展览 {exhibition_id} 没有展品，无法生成 bundle。")
    anchor_budget = min(MAX_PLACEMENTS, len(venue.anchors))
    if len(exhibits) > anchor_budget:
        raise ExportError(
            f"场馆槽位不足：展览有 {len(exhibits)} 件展品，"
            f"场馆 {venue.room_style} 最多可用 {anchor_budget} 个锚点/槽位。"
        )

    warnings: list[str] = []
    uploads_root = uploads_root.expanduser()
    if not uploads_root.is_dir():
        warnings.append(f"上传目录不存在：{uploads_root}；所有素材都会被记为缺失。")
    notes = _exhibition_notes(exhibition.get("generation_notes"))

    output_root_resolved = _prepare_output_root(output_root)
    target = _safe_bundle_target(output_root_resolved, exhibition_id)
    if target.exists() or target.is_symlink():
        if not force:
            raise ExportError(f"目标目录已存在：{target}（使用 --force 清理后重建）")
        _validate_existing_target(target)

    staging = output_root_resolved / f".export-tmp-{exhibition_id}-{uuid.uuid4().hex[:8]}"
    try:
        staging.mkdir(parents=False)
        bundle = _build_in_staging(
            staging,
            exhibition=exhibition,
            exhibits=exhibits,
            assets=assets,
            venue=venue,
            notes=notes,
            uploads_root=uploads_root,
            warnings=warnings,
        )
        problems = verify_bundle(staging, venue.manifest_path)
        if problems:
            raise ExportError("bundle 自校验失败：\n  - " + "\n  - ".join(problems))
        _swap_staging_into_place(staging, target, output_root_resolved, force)
    finally:
        if staging.exists():
            shutil.rmtree(staging, ignore_errors=True)

    media = bundle["media"]
    missing_total = sum(len(item["missing"]) for item in bundle["exhibits"])
    return {
        "target": target,
        "exhibition_id": exhibition_id,
        "title": bundle["exhibition"]["title"],
        "venue_id": bundle["venue"]["id"],
        "venue_name": bundle["venue"]["name"],
        "anchor_total": bundle["venue"]["anchor_count"],
        "exhibit_count": len(bundle["exhibits"]),
        "placement_count": len(bundle["placements"]),
        "image_count": media["image_count"],
        "model_count": media["model_count"],
        "audio_count": media["audio_count"],
        "warnings": bundle["warnings"],
        "missing_count": missing_total,
    }


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------


def _print_report(report: dict[str, Any]) -> None:
    print(f"已生成 Godot 真实展览包（{BUNDLE_SCHEMA}）：{report['target']}")
    print(f"展览：{report['title']}（{report['exhibition_id']}）")
    print(
        f"场馆：{report['venue_name']}（{report['venue_id']}）；"
        f"场馆锚点 {report['anchor_total']} 个，placements {report['placement_count']} 个"
    )
    total_files = report["image_count"] + report["model_count"] + report["audio_count"]
    print(
        f"展品：{report['exhibit_count']} 件；媒体文件：图片 {report['image_count']} · "
        f"模型 {report['model_count']} · 音频 {report['audio_count']}（共 {total_files} 个）"
    )
    print(f"警告：{len(report['warnings'])} 条；缺失素材记录：{report['missing_count']} 条")
    for message in report["warnings"][:5]:
        print(f"  - {message}")
    if len(report["warnings"]) > 5:
        print(f"  - ……另有 {len(report['warnings']) - 5} 条，见 exhibition.json 的 warnings")
    target = report["target"]
    print(f"清单：{target / 'exhibition.json'}；场馆：{target / 'venue.json'}；说明：{target / 'README.txt'}")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="导出 data/exports/{exhibition_id}/ 的真实 Godot 展览包（godot-bundle/2）。"
    )
    parser.add_argument("exhibition_id", nargs="?", help="展览 ID（SQLite exhibitions.id）")
    parser.add_argument("--list", action="store_true", help="列出数据库中的展览后退出")
    parser.add_argument(
        "--db",
        type=Path,
        default=DEFAULT_DB,
        help=f"SQLite 数据库路径（默认 {DEFAULT_DB}）",
    )
    parser.add_argument(
        "--uploads",
        type=Path,
        default=DEFAULT_UPLOADS,
        help=f"上传文件根目录（默认 {DEFAULT_UPLOADS}）",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=DEFAULT_OUT,
        help=f"导出根目录（默认 {DEFAULT_OUT}）",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="安全清理已存在的目标 bundle 目录后重建",
    )
    return parser.parse_args(argv)


def _optimize_bundle_images(bundle_dir: Path, max_side: int = 2048, quality: int = 88) -> dict:
    """Cap exhibit images before they reach the venue.

    A phone photo or a museum scan is routinely 4000-6000 px wide; the hall only
    ever shows it on a 2 m label or a card, so 2048 px is generous. Files are
    rewritten in place under the same name so `exhibition.json` stays valid.
    """
    try:
        from PIL import Image
    except ImportError:
        return {"skipped": "Pillow missing"}
    images = bundle_dir / "images"
    if not images.is_dir():
        return {"files": 0}
    resized = 0
    saved = 0
    for path in sorted(images.iterdir()):
        if path.suffix.lower() not in {".jpg", ".jpeg", ".png", ".webp"}:
            continue
        try:
            before = path.stat().st_size
            with Image.open(path) as image:
                if max(image.size) <= max_side:
                    continue
                fmt = "PNG" if path.suffix.lower() == ".png" else "JPEG"
                scale = max_side / float(max(image.size))
                target = (max(1, round(image.size[0] * scale)), max(1, round(image.size[1] * scale)))
                mode = "RGBA" if fmt == "PNG" else "RGB"
                converted = image.convert(mode).resize(target, Image.LANCZOS)
                if fmt == "PNG":
                    converted.save(path, format="PNG", optimize=True)
                else:
                    converted.save(path, format="JPEG", quality=quality, optimize=True, progressive=True)
            resized += 1
            saved += max(0, before - path.stat().st_size)
        except Exception:  # noqa: BLE001
            continue
    return {"files": resized, "saved_mb": round(saved / 1e6, 1)}


def _optimize_exported_bundle(bundle_dir: Path) -> None:
    """Web asset pipeline: decimate models and cap their textures.

    Every export goes through this, so a newly uploaded 300k-triangle scan with
    4K maps lands in the bundle at ~20% of the triangles and 1536 px textures
    without anyone remembering to run a second command. Failures are reported
    but never abort the export: a heavy bundle still works, just slowly.
    """
    models = bundle_dir / "models"
    if not models.is_dir() or not any(models.glob("*.glb")):
        image_summary = _optimize_bundle_images(bundle_dir)
        if image_summary.get("files"):
            print(f"[资产管线] 图片 {image_summary['files']} 张已压制，节省 {image_summary['saved_mb']} MB")
        return
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import repack_bundle_models as repack
    except Exception as exc:  # noqa: BLE001
        print(f"[资产管线] 跳过（{exc}）")
        return
    print("[资产管线] 减面 + 贴图压缩…")
    try:
        summary = repack.run(bundle_dir, ratio=0.2, max_side=1536, quality=90, verbose=False)
    except Exception as exc:  # noqa: BLE001
        print(f"[资产管线] 失败，保留原始模型：{exc}")
        return
    print(
        "[资产管线] 模型 %d 件，%.1f MB → %.1f MB（减面比 %.1f，贴图上限 %d）"
        % (
            summary["files"],
            summary["src_mb"],
            summary["dst_mb"],
            summary["ratio"],
            summary["max_side"],
        )
    )
    if summary["failed"]:
        print(f"[资产管线] {summary['failed']} 件失败，已保留原始文件")
    image_summary = _optimize_bundle_images(bundle_dir)
    if image_summary.get("files"):
        print(f"[资产管线] 图片 {image_summary['files']} 张已压制，节省 {image_summary['saved_mb']} MB")


def main(argv: list[str] | None = None) -> int:
    _configure_stdout()
    args = parse_args(argv)
    try:
        if args.list:
            rows = list_exhibitions(args.db)
            if not rows:
                print(f"数据库中还没有展览：{args.db}")
                return 0
            print(f"{'ID':34}  {'状态':10}  {'场馆':8}  {'展品':4}  标题")
            for row in rows:
                print(
                    f"{str(row['id']):34}  {str(row['status']):10}  "
                    f"{str(row['room_style']):8}  {int(row['exhibit_count']):4}  {row['title']}"
                )
            return 0
        if not args.exhibition_id:
            raise ExportError("请提供 exhibition_id，或使用 --list 查看可用展览")
        report = export_bundle(
            db_path=args.db,
            exhibition_id=args.exhibition_id,
            uploads_root=args.uploads,
            output_root=args.out,
            force=args.force,
        )
        _print_report(report)
        _optimize_exported_bundle(Path(args.out) / args.exhibition_id)
        return 0
    except ExportError as exc:
        print(f"[导出失败] {exc}", file=sys.stderr)
        return 2
    except OSError as exc:
        print(f"[文件错误] {exc}", file=sys.stderr)
        return 1
    except Exception:
        print("[未预期错误]", file=sys.stderr)
        traceback.print_exc()
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
