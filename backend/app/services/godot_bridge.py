"""Web→Godot 闭环桥接服务。

本模块只做三件事：

1. 读取本机 Godot 客户端构建产物与场馆模板状态（``godot_client_status``）；
2. 读取 / 导出 ``godot-bundle/2`` 展览包（``bundle_status`` / ``export_godot_bundle``），
   导出逻辑完全复用根目录 ``scripts/export_godot_bundle.py``，不在此处重写；
3. 用最新展览包启动本机 Godot Windows 客户端（``launch_godot_client``）。

错误统一抛 :class:`GodotBridgeError`（携带建议的 HTTP 状态码），由 API 层转成中文
``detail``。本模块不联网、不启动 uvicorn，也不会写入策展数据库：导出脚本始终以
SQLite 只读模式读取数据库。
"""

from __future__ import annotations

import importlib.util
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from types import ModuleType
from typing import Any

from ..core.config import ROOT_DIR, settings
from ..models import Exhibition


GODOT_EXPORT_SCRIPT = ROOT_DIR / "scripts" / "export_godot_bundle.py"
GODOT_BUILD_COMMAND = ".\\scripts\\build_godot_windows.ps1"
BUILD_REPORT_RELATIVE = Path("build") / "windows" / "build_report.json"

# Web 馆名与 Godot 场馆目录名不完全一致：白盒展厅在 Web 侧叫 minimal，Godot 侧
# 场馆资产叫 modern。导出脚本已有同名别名表（导出时 bundle 统一写 Godot 侧馆名），
# 桥接的状态 / 导出前置检查必须使用同一映射，否则真实 minimal 展览会被误判 409。
ROOM_STYLE_VENUE_ALIASES = {"minimal": "modern"}

# 导出脚本中以“场馆 / 锚点 / 自校验”为主的失败属于当前资源状态冲突（409）；
# 其余用户可修正的校验失败按 400 返回。未被列出的错误交给调用方兜底。
EXPORT_CONFLICT_HINTS = ("场馆", "锚点", "自校验", "目标目录", "符号链接", "联接")

_exporter_module: ModuleType | None = None
_exporter_mtime: float = -1.0


class GodotBridgeError(RuntimeError):
    """面向用户的 Godot 桥接错误；``status_code`` 为建议的 HTTP 状态码。"""

    def __init__(self, message: str, status_code: int = 409) -> None:
        super().__init__(message)
        self.status_code = status_code


# ---------------------------------------------------------------------------
# 导出脚本加载（只加载一次）
# ---------------------------------------------------------------------------


def _load_exporter() -> ModuleType:
    """用 importlib 从项目根 ``scripts/`` 加载导出脚本并按 mtime 缓存。

    导出脚本是纯标准库实现，不修改 ``sys.path``；返回的模块只用来调用
    ``export_bundle``，避免把导出逻辑复制进后端。脚本文件被修改后（开发期
    迭代导出逻辑）下一次调用会自动重新加载，无需重启后端。
    """
    global _exporter_module, _exporter_mtime
    if GODOT_EXPORT_SCRIPT.is_file():
        try:
            mtime = GODOT_EXPORT_SCRIPT.stat().st_mtime
        except OSError:
            mtime = -1.0
    else:
        mtime = -1.0
    if _exporter_module is not None and _exporter_mtime == mtime:
        return _exporter_module
    if not GODOT_EXPORT_SCRIPT.is_file():
        raise GodotBridgeError(f"未找到 Godot 导出脚本：{GODOT_EXPORT_SCRIPT}", 500)
    spec = importlib.util.spec_from_file_location("dcp_godot_export_bundle", GODOT_EXPORT_SCRIPT)
    if spec is None or spec.loader is None:
        raise GodotBridgeError(f"无法加载 Godot 导出脚本：{GODOT_EXPORT_SCRIPT}", 500)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    try:
        spec.loader.exec_module(module)
    except Exception as exc:  # noqa: BLE001 - 脚本加载失败时没有可恢复路径
        sys.modules.pop(spec.name, None)
        raise GodotBridgeError(f"Godot 导出脚本加载失败：{exc}", 500) from exc
    _exporter_module = module
    _exporter_mtime = mtime
    return module


def _align_exporter_project(exporter: ModuleType) -> None:
    """让导出脚本的场馆根目录跟随 ``settings.godot_project_dir``。

    导出脚本默认用自身位置推导 ``godot/``（默认即仓库内目录）；只有显式覆盖了
    ``GODOT_PROJECT_DIR`` 时才同步，避免状态接口与实际导出读到两套场馆清单。
    """
    project_dir = _project_dir()
    if project_dir == (ROOT_DIR / "godot").resolve():
        return
    exporter.PROJECT_ROOT = project_dir
    exporter.VENUE_ROOT = project_dir / "venues"
    exporter.PROJECT_FILE = project_dir / "project.godot"


# ---------------------------------------------------------------------------
# 路径 / 时间小工具
# ---------------------------------------------------------------------------


def _project_dir() -> Path:
    return Path(settings.godot_project_dir).expanduser().resolve()


def _executable_path() -> Path:
    return Path(settings.godot_executable).expanduser().resolve()


def _bundle_root() -> Path:
    return Path(settings.godot_bundle_root).expanduser().resolve()


def _uploads_root() -> Path:
    return Path(settings.upload_dir).expanduser().resolve()


def _bundle_dir(exhibition: Exhibition) -> Path:
    return _bundle_root() / str(exhibition.id)


def _database_path() -> Path:
    """从 ``settings.database_url`` 取出导出脚本所需的 SQLite 文件路径。"""
    url = str(settings.database_url or "")
    prefix = "sqlite:///"
    if not url.startswith(prefix):
        raise GodotBridgeError("Godot 导出目前只支持本地 SQLite 数据库。", 500)
    raw = url[len(prefix) :].split("?", 1)[0]
    if not raw:
        raise GodotBridgeError("数据库连接串缺少 SQLite 文件路径。", 500)
    return Path(raw).expanduser().resolve()


def _room_style(exhibition: Exhibition) -> str:
    return str(exhibition.room_style or exhibition.visual_style or "").strip()


def _utc_now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def _iso(value: Any) -> str | None:
    """把 ``datetime`` 转成与 serializers.iso 一致的字符串（数据库存 UTC 朴素时间）。"""
    if value is None:
        return None
    if getattr(value, "tzinfo", None) is not None:
        return (
            value.astimezone(timezone.utc)
            .replace(microsecond=0)
            .isoformat()
            .replace("+00:00", "Z")
        )
    return value.isoformat() + "Z"


def _read_json(path: Path) -> dict[str, Any] | None:
    """读取 JSON 对象；文件缺失或内容非法时返回 None（状态接口不应因此 500）。"""
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError, UnicodeDecodeError):
        return None
    return payload if isinstance(payload, dict) else None


def _jsonable(value: Any) -> Any:
    """把导出报告里的 ``Path`` 递归转成字符串，保证可 JSON 序列化。"""
    if isinstance(value, Path):
        return str(value)
    if isinstance(value, dict):
        return {str(key): _jsonable(item) for key, item in value.items()}
    if isinstance(value, (list, tuple, set)):
        return [_jsonable(item) for item in value]
    return value


def _is_stale(generated_at: str | None, updated_at: datetime | None) -> bool:
    """展览包比数据库中的展览更新时间旧，或时间无法解析时视为过期。"""
    if not generated_at or updated_at is None:
        return True
    try:
        generated = datetime.fromisoformat(generated_at.replace("Z", "+00:00"))
    except ValueError:
        return True
    if generated.tzinfo is None:
        generated = generated.replace(tzinfo=timezone.utc)
    updated = updated_at
    if updated.tzinfo is None:
        updated = updated.replace(tzinfo=timezone.utc)
    # 导出脚本的 generated_at 精确到秒，数据库 updated_at 带微秒；先对齐到秒再比较，
    # 否则同一秒内的更新时间会被误判为“比展览包新”。
    return updated.replace(microsecond=0) > generated


# ---------------------------------------------------------------------------
# 本机客户端 / 场馆模板状态
# ---------------------------------------------------------------------------


def _client_info() -> dict[str, Any]:
    executable = _executable_path()
    info: dict[str, Any] = {
        "executable": str(executable),
        "exists": False,
        "size_bytes": None,
        "modified_at": None,
        "build_report": None,
    }
    try:
        if executable.is_file():
            stat = executable.stat()
            info["exists"] = True
            info["size_bytes"] = int(stat.st_size)
            info["modified_at"] = _iso(datetime.fromtimestamp(stat.st_mtime, tz=timezone.utc))
    except OSError:
        # 无权限或文件被锁时按“未就绪”上报，不让状态接口报错。
        pass
    build_report_path = _project_dir() / BUILD_REPORT_RELATIVE
    if build_report_path.is_file():
        payload = _read_json(build_report_path)
        info["build_report"] = (
            payload
            if payload is not None
            else {"error": f"build_report.json 无法解析：{build_report_path}"}
        )
    return info


def _venue_manifest(room_style: str) -> dict[str, Any] | None:
    if not room_style:
        return None
    return _read_json(_project_dir() / "venues" / room_style / "venue.json")


def _venue_summary(room_style: str, payload: dict[str, Any]) -> dict[str, Any]:
    anchors = payload.get("anchors")
    return {
        "room_style": room_style,
        "name": str(payload.get("name") or ""),
        "anchor_count": len(anchors) if isinstance(anchors, list) else 0,
        "scene": str(payload.get("scene") or ""),
    }


def _venue_entries() -> list[dict[str, Any]]:
    """列出 ``godot/venues/*/venue.json`` 定义的场馆（坏文件跳过，不使状态接口失败）。"""
    venues_dir = _project_dir() / "venues"
    try:
        paths = sorted(venues_dir.glob("*/venue.json"))
    except OSError:
        return []
    entries: list[dict[str, Any]] = []
    for path in paths:
        payload = _read_json(path)
        if payload is None:
            continue
        entries.append(_venue_summary(path.parent.name, payload))
    return entries


def _venue_style_candidates(room_style: str) -> list[str]:
    """Web room_style → 候选 Godot 场馆目录名（原名优先，其次别名）。"""
    style = str(room_style or "").strip()
    if not style:
        return []
    candidates = [style]
    alias = ROOM_STYLE_VENUE_ALIASES.get(style, "")
    if alias and alias not in candidates:
        candidates.append(alias)
    return candidates


def _venue_entry(room_style: str) -> dict[str, Any] | None:
    """返回展览包所在的场馆摘要（契约只暴露 room_style/name/anchor_count）。

    先按 ``godot/venues/<room_style>/venue.json`` 查找；找不到再按别名（如
    minimal→modern）查找，与导出脚本的行为保持一致。返回的 ``room_style`` 是
    Godot 侧真实场馆目录名。
    """
    entries = _venue_entries()
    for candidate in _venue_style_candidates(room_style):
        for entry in entries:
            if entry["room_style"] == candidate:
                return {
                    "room_style": entry["room_style"],
                    "name": entry["name"],
                    "anchor_count": entry["anchor_count"],
                }
    return None


def _templates_version(client: dict[str, Any]) -> str | None:
    """Godot 导出模板版本：优先取构建报告；否则回退到场馆契约版本（如 venue/1）。"""
    build_report = client.get("build_report")
    if isinstance(build_report, dict):
        for key in ("template_version", "templates_version", "export_templates_version", "export_templates"):
            value = build_report.get(key)
            if isinstance(value, str) and value.strip():
                return value.strip()
    versions: set[str] = set()
    try:
        paths = sorted((_project_dir() / "venues").glob("*/venue.json"))
    except OSError:
        paths = []
    for path in paths:
        payload = _read_json(path)
        if payload is None:
            continue
        version = payload.get("schema_version")
        if isinstance(version, str) and version.strip():
            versions.add(version.strip())
    return versions.pop() if len(versions) == 1 else None


def godot_client_status() -> dict[str, Any]:
    """本机客户端 / 导出根目录 / 场馆模板状态（只读，不启动客户端）。"""
    client = _client_info()
    return {
        "client": client,
        "templates_version": _templates_version(client),
        "project": str(_project_dir()),
        "bundle_root": str(_bundle_root()),
        "venues": _venue_entries(),
    }


# ---------------------------------------------------------------------------
# 展览包状态
# ---------------------------------------------------------------------------


def bundle_status(exhibition: Exhibition) -> dict[str, Any]:
    """读取 ``<bundle_root>/<exhibition_id>/exhibition.json`` 摘要并判断是否过期。"""
    bundle_dir = _bundle_dir(exhibition)
    manifest = bundle_dir / "exhibition.json"
    status: dict[str, Any] = {
        "path": str(bundle_dir),
        "exists": bundle_dir.is_dir(),
        "exhibition_json": str(manifest),
        "generated_at": None,
        "schema_version": None,
        "exhibit_count": None,
        "placement_count": None,
        "media": None,
        "warnings_count": None,
        "missing_count": None,
        "stale": True,
    }
    if not manifest.is_file():
        return status
    payload = _read_json(manifest)
    if payload is None:
        # 清单损坏时保留 exists=true 但视为过期，launch 会强制重导。
        return status

    exhibits = payload.get("exhibits")
    placements = payload.get("placements")
    warnings = payload.get("warnings")
    media_raw = payload.get("media")
    media = None
    if isinstance(media_raw, dict):
        media = {
            key: int(media_raw.get(key) or 0)
            for key in ("image_count", "model_count", "audio_count")
        }
    missing_count = 0
    if isinstance(exhibits, list):
        for item in exhibits:
            if isinstance(item, dict) and isinstance(item.get("missing"), list):
                missing_count += len(item["missing"])
    generated_at = payload.get("generated_at")
    schema_version = payload.get("schema_version")
    status.update(
        exists=True,
        generated_at=generated_at if isinstance(generated_at, str) and generated_at else None,
        schema_version=schema_version if isinstance(schema_version, str) else None,
        exhibit_count=len(exhibits) if isinstance(exhibits, list) else None,
        placement_count=len(placements) if isinstance(placements, list) else None,
        media=media,
        warnings_count=len(warnings) if isinstance(warnings, list) else None,
        missing_count=missing_count,
        stale=_is_stale(
            generated_at if isinstance(generated_at, str) else None,
            exhibition.updated_at,
        ),
    )
    return status


def exhibition_godot_status(exhibition: Exhibition) -> dict[str, Any]:
    """单个展览的 Godot 交接状态（GET 与 POST export 的公共响应形状）。"""
    client = _client_info()
    room_style = _room_style(exhibition)
    venue = _venue_entry(room_style)
    published = str(exhibition.status or "").strip() == "published"
    can_export = bool(published and venue is not None)
    return {
        "exhibition_id": str(exhibition.id),
        "published": published,
        "room_style": room_style,
        "updated_at": _iso(exhibition.updated_at),
        "venue": venue,
        "bundle": bundle_status(exhibition),
        "client_ready": bool(client["exists"]),
        "can_export": can_export,
        "can_launch": bool(can_export and client["exists"]),
    }


# ---------------------------------------------------------------------------
# 导出 / 启动
# ---------------------------------------------------------------------------


def _export_error_status(message: str) -> int:
    return 409 if any(hint in message for hint in EXPORT_CONFLICT_HINTS) else 400


def export_godot_bundle(exhibition: Exhibition) -> dict[str, Any]:
    """把已发布展览导出为 ``godot-bundle/2`` 展览包，返回导出脚本报告。

    - 未发布 → 400；
    - 场馆缺失 / 锚点不足 / 自校验失败 → 409；
    - 导出脚本报告的 Path 已转成字符串，可直接作为 JSON 响应。
    """
    if str(exhibition.status or "").strip() != "published":
        raise GodotBridgeError("只有已发布（published）的展览可以导出 Godot 展览包。", 400)
    room_style = _room_style(exhibition)
    venue = _venue_entry(room_style)
    if venue is None:
        available = "、".join(item["room_style"] for item in _venue_entries()) or "（无）"
        raise GodotBridgeError(
            f"room_style={room_style!r} 还没有 Godot 场馆资产，无法导出。"
            f"当前可用场馆：{available}。",
            409,
        )

    exporter = _load_exporter()
    _align_exporter_project(exporter)
    try:
        report = exporter.export_bundle(
            db_path=_database_path(),
            exhibition_id=str(exhibition.id),
            uploads_root=_uploads_root(),
            output_root=_bundle_root(),
            force=True,
        )
    except exporter.ExportError as exc:
        message = str(exc)
        raise GodotBridgeError(
            f"Godot 导出失败：{message}", _export_error_status(message)
        ) from exc
    except OSError as exc:
        raise GodotBridgeError(f"Godot 导出文件操作失败：{exc}", 500) from exc

    result = _jsonable(report)
    if not isinstance(result, dict):  # 防御：导出脚本约定返回 dict
        raise GodotBridgeError("Godot 导出脚本返回了非法结果。", 500)
    return result


def launch_godot_client(exhibition: Exhibition) -> dict[str, Any]:
    """确保展览包存在且最新，然后用它启动本机 Godot Windows 客户端。

    真实启动使用 ``subprocess.Popen([exe, "--", f"--bundle={bundle_dir}"],
    cwd=exe 目录, close_fds=True)``；不会等待客户端退出。

    注意 ``--`` 分隔符不能省：Godot 的 ``OS.get_cmdline_user_args()`` 只返回 ``--``
    之后的参数，``godot/scripts/main.gd`` 正是用它解析 ``--bundle=``。漏掉 ``--``
    时客户端会忽略 bundle 参数、回退到无展览包场馆。
    """
    executable = _executable_path()
    if not executable.is_file():
        raise GodotBridgeError(
            f"未找到已构建的 Godot 客户端：{executable}。"
            f"请先运行 {GODOT_BUILD_COMMAND} 完成 Windows 客户端构建。",
            409,
        )

    exported = False
    bundle = bundle_status(exhibition)
    if not bundle["exists"] or bundle["stale"]:
        export_godot_bundle(exhibition)
        exported = True
        bundle = bundle_status(exhibition)
        if not bundle["exists"]:
            raise GodotBridgeError("Godot 展览包导出后仍然不存在，已中止启动。", 500)

    bundle_dir = Path(str(bundle["path"]))
    try:
        # Godot 只把 `--` 之后的参数交给 OS.get_cmdline_user_args()；
        # main.gd 用它读取 --bundle=，缺 `--` 客户端会显示“未指定展览包”。
        # --api-base 指向本次启动客户端的后端，讲解员据此发起对话请求。
        process = subprocess.Popen(
            [
                str(executable),
                "--",
                f"--bundle={bundle_dir}",
                f"--api-base=http://127.0.0.1:{settings.port}",
            ],
            cwd=str(executable.parent),
            close_fds=True,
        )
    except OSError as exc:
        raise GodotBridgeError(f"启动 Godot 客户端失败：{exc}", 409) from exc
    return {
        "launched": True,
        "pid": int(process.pid),
        "executable": str(executable),
        "bundle_path": str(bundle_dir),
        "exported": exported,
        "started_at": _utc_now(),
    }