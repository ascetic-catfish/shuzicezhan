"""Web→Godot 桥接 API 测试。

覆盖：
- ``GET /api/godot/status`` 的响应形状与真实场馆清单；
- 未发布展览导出 → 400；
- 已发布展览用临时 SQLite（``Base.metadata`` 建表 + seed）成功导出到临时 bundle 根目录；
- 展览包状态字段与 stale 判断（篡改 generated_at 后变 stale，重导后恢复）；
- 客户端 exe 不存在时 launch → 409（detail 含绝对路径与构建命令）；
- launch 的导出 + Popen 参数（用假 Popen，不真启动 exe，也不联网）。

测试不写 ``data/curation.db``，也不碰 8000 端口：数据库、uploads、bundle 根目录全部用
pytest 的 ``tmp_path`` 并通过 monkeypatch 覆盖 Settings。
"""

from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core.config import settings
from app.database import Base, SessionLocal
from app.models import Asset, Exhibit, Exhibition
from app.services import godot_bridge


FIXED_TIME = datetime(2026, 1, 2, 3, 4, 5)
IMAGE_BYTES = b"\xff\xd8\xff\xe0" + b"godot-bridge-test-image" * 16

EXHIBITION_STATUS_KEYS = {
    "exhibition_id",
    "published",
    "room_style",
    "updated_at",
    "venue",
    "bundle",
    "client_ready",
    "can_export",
    "can_launch",
}
BUNDLE_STATUS_KEYS = {
    "path",
    "exists",
    "exhibition_json",
    "generated_at",
    "schema_version",
    "exhibit_count",
    "placement_count",
    "media",
    "warnings_count",
    "missing_count",
    "stale",
}
LAUNCH_KEYS = {"launched", "pid", "executable", "bundle_path", "exported", "started_at"}


def _add_rows(
    session: Session,
    *,
    exhibition_id: str,
    exhibit_id: str,
    asset_id: str,
    status: str,
    room_style: str,
) -> None:
    """在给定 SQLAlchemy Session 中插入 1 条展览 / 1 件展品 / 1 个图片素材。"""
    exhibition = Exhibition(
        id=exhibition_id,
        title="Godot 桥接测试展览",
        mode="personal",
        theme="桥接主题",
        target_audience="公众",
        visual_style=room_style,
        room_style=room_style,
        status=status,
        summary="桥接摘要",
        curatorial_statement="桥接策展陈述",
        generation_notes={"flow_version": "staged_v2"},
        created_at=FIXED_TIME,
        updated_at=FIXED_TIME,
    )
    session.add(exhibition)
    session.flush()
    exhibit = Exhibit(
        id=exhibit_id,
        exhibition_id=exhibition_id,
        title="桥接测试展品",
        category="其他",
        introduction="概览文本：测试展品",
        detailed_description="介绍文本：来自测试素材。",
        verification_status="unverified",
        display_order=0,
        created_at=FIXED_TIME,
    )
    session.add(exhibit)
    session.flush()
    asset = Asset(
        id=asset_id,
        exhibition_id=exhibition_id,
        exhibit_id=exhibit_id,
        asset_type="image",
        original_name="bridge.jpg",
        stored_name="bridge.jpg",
        relative_path="uploads/bridge.jpg",
        mime_type="image/jpeg",
        size_bytes=len(IMAGE_BYTES),
        source_type="user_upload",
        sort_order=0,
        created_at=FIXED_TIME,
    )
    session.add(asset)
    session.flush()
    exhibit.cover_asset_id = asset_id
    session.commit()


def _delete_app_exhibition(exhibition_id: str) -> None:
    with SessionLocal() as session:
        exhibition = session.get(Exhibition, exhibition_id)
        if exhibition is not None:
            session.delete(exhibition)
            session.commit()


def _add_app_exhibition(exhibition_id: str, *, status: str, room_style: str) -> None:
    _delete_app_exhibition(exhibition_id)
    with SessionLocal() as session:
        _add_rows(
            session,
            exhibition_id=exhibition_id,
            exhibit_id=f"{exhibition_id}-exhibit",
            asset_id=f"{exhibition_id}-asset",
            status=status,
            room_style=room_style,
        )


def _create_godot_env(
    tmp_path, monkeypatch, *, exhibition_id: str, room_style: str
) -> dict:
    """已发布展览 + 独立导出用 SQLite + 临时 uploads / bundle 根目录。"""
    exhibit_id = f"{exhibition_id}-exhibit"
    asset_id = f"{exhibition_id}-asset"
    uploads = tmp_path / "uploads"
    uploads.mkdir()
    (uploads / "bridge.jpg").write_bytes(IMAGE_BYTES)

    db_path = tmp_path / "godot-export.db"
    export_engine = create_engine(
        f"sqlite:///{db_path.as_posix()}",
        connect_args={"check_same_thread": False},
    )
    # 导出脚本直接读取的临时库：真实生产库在导出时可能正被写入，测试不能碰它。
    Base.metadata.create_all(export_engine)
    with Session(export_engine) as session:
        _add_rows(
            session,
            exhibition_id=exhibition_id,
            exhibit_id=exhibit_id,
            asset_id=asset_id,
            status="published",
            room_style=room_style,
        )
    # API 路由仍从应用数据库读取展览，因此两边用同一组 ID 各 seed 一份。
    _add_app_exhibition(exhibition_id, status="published", room_style=room_style)

    monkeypatch.setattr(settings, "database_url", f"sqlite:///{db_path.as_posix()}")
    monkeypatch.setattr(settings, "upload_dir", str(uploads))
    monkeypatch.setattr(settings, "godot_bundle_root", str(tmp_path / "exports"))
    return {
        "exhibition_id": exhibition_id,
        "exhibit_id": exhibit_id,
        "asset_id": asset_id,
        "db_path": db_path,
        "uploads": uploads,
        "bundle_root": tmp_path / "exports",
        "room_style": room_style,
        "_engine": export_engine,
    }


def _dispose_godot_env(env: dict) -> None:
    env["_engine"].dispose()
    _delete_app_exhibition(env["exhibition_id"])


@pytest.fixture()
def godot_env(client, tmp_path, monkeypatch):
    env = _create_godot_env(
        tmp_path, monkeypatch, exhibition_id="godotbridge01", room_style="museum"
    )
    try:
        yield env
    finally:
        _dispose_godot_env(env)


@pytest.fixture()
def godot_minimal_env(client, tmp_path, monkeypatch):
    env = _create_godot_env(
        tmp_path, monkeypatch, exhibition_id="godotminimal02", room_style="minimal"
    )
    try:
        yield env
    finally:
        _dispose_godot_env(env)


def test_godot_client_status_endpoint_shape(client):
    response = client.get("/api/godot/status")
    assert response.status_code == 200, response.text
    data = response.json()
    assert set(data) == {"client", "templates_version", "project", "bundle_root", "venues"}

    client_info = data["client"]
    assert set(client_info) == {"executable", "exists", "size_bytes", "modified_at", "build_report"}
    assert Path(client_info["executable"]).name == "MuseumWalk.exe"
    assert isinstance(client_info["exists"], bool)
    if client_info["exists"]:
        assert client_info["size_bytes"] > 0
        assert isinstance(client_info["modified_at"], str) and client_info["modified_at"].endswith("Z")
    else:
        assert client_info["size_bytes"] is None
        assert client_info["modified_at"] is None
    assert client_info["build_report"] is None or isinstance(client_info["build_report"], dict)
    assert data["templates_version"] is None or isinstance(data["templates_version"], str)

    project = Path(data["project"])
    assert project.is_dir()
    assert project.name == "godot"
    assert Path(data["bundle_root"]).name == "exports"

    venues = data["venues"]
    assert isinstance(venues, list)
    styles = {item["room_style"] for item in venues}
    assert {"museum", "chinese", "modern", "tech", "gallery", "campus"} <= styles
    for item in venues:
        assert set(item) == {"room_style", "name", "anchor_count", "scene"}
        assert item["anchor_count"] >= 1
        assert item["scene"].startswith("res://")


def test_godot_status_returns_404_for_missing_exhibition(client):
    response = client.get("/api/exhibitions/definitely-not-an-exhibition/godot")
    assert response.status_code == 404
    assert response.json()["detail"] == "展览不存在"


def test_godot_export_rejects_unpublished_exhibition(client):
    exhibition_id = "godotdraft01"
    _add_app_exhibition(exhibition_id, status="draft", room_style="museum")
    try:
        response = client.post(f"/api/exhibitions/{exhibition_id}/godot/export")
        assert response.status_code == 400, response.text
        assert "已发布" in response.json()["detail"]
    finally:
        _delete_app_exhibition(exhibition_id)


def test_godot_export_rejects_room_style_without_venue(client):
    exhibition_id = "godotnoVenue01"
    # heritage 既没有 Godot 场馆目录，也不在 minimal→modern 别名表里。
    _add_app_exhibition(exhibition_id, status="published", room_style="heritage")
    try:
        response = client.post(f"/api/exhibitions/{exhibition_id}/godot/export")
        assert response.status_code == 409, response.text
        detail = response.json()["detail"]
        assert "场馆" in detail
        assert "museum" in detail
        assert not (Path(settings.godot_bundle_root) / exhibition_id).exists()
    finally:
        _delete_app_exhibition(exhibition_id)


def test_godot_export_published_exhibition_writes_bundle(client, godot_env):
    exhibition_id = godot_env["exhibition_id"]
    response = client.post(f"/api/exhibitions/{exhibition_id}/godot/export")
    assert response.status_code == 200, response.text
    data = response.json()

    assert set(data) == EXHIBITION_STATUS_KEYS | {"exported"}
    assert data["exported"] is True
    assert data["exhibition_id"] == exhibition_id
    assert data["published"] is True
    assert data["room_style"] == "museum"
    assert data["venue"] is not None
    assert data["venue"]["room_style"] == "museum"
    assert data["venue"]["anchor_count"] >= 1
    assert data["venue"]["name"]

    bundle = data["bundle"]
    assert set(bundle) == BUNDLE_STATUS_KEYS
    assert bundle["exists"] is True
    assert bundle["schema_version"] == "godot-bundle/2"
    assert bundle["exhibit_count"] == 1
    assert bundle["placement_count"] == 1
    assert bundle["media"] == {"image_count": 1, "model_count": 0, "audio_count": 0}
    assert bundle["warnings_count"] == 0
    assert bundle["missing_count"] == 0
    assert bundle["stale"] is False
    assert isinstance(bundle["generated_at"], str) and bundle["generated_at"].endswith("Z")

    bundle_dir = Path(bundle["path"])
    assert bundle_dir == godot_env["bundle_root"] / exhibition_id
    assert Path(bundle["exhibition_json"]) == bundle_dir / "exhibition.json"
    assert (bundle_dir / "exhibition.json").is_file()
    assert (bundle_dir / "venue.json").is_file()
    assert (bundle_dir / "images" / f"{godot_env['asset_id']}.jpg").is_file()
    assert data["can_export"] is True

    manifest = json.loads((bundle_dir / "exhibition.json").read_text(encoding="utf-8"))
    assert manifest["schema_version"] == "godot-bundle/2"
    assert len(manifest["exhibits"]) == 1
    assert manifest["exhibits"][0]["label"]["overview"] == "概览文本：测试展品"
    assert manifest["exhibits"][0]["label"]["introduction"].startswith("介绍文本")
    assert manifest["media"]["image_count"] == 1
    assert manifest["media"]["model_count"] == 0

    status = client.get(f"/api/exhibitions/{exhibition_id}/godot")
    assert status.status_code == 200, status.text
    status_data = status.json()
    assert set(status_data) == EXHIBITION_STATUS_KEYS
    assert status_data["bundle"]["exhibit_count"] == 1
    assert status_data["bundle"]["stale"] is False
    assert status_data["can_export"] is True
    assert status_data["can_launch"] == (
        status_data["can_export"] and status_data["client_ready"]
    )


def test_godot_export_maps_minimal_room_style_to_modern_venue(client, godot_minimal_env):
    """Web 侧 room_style=minimal 必须解析到 Godot 场馆 modern（否则真实展览误判 409）。"""
    exhibition_id = godot_minimal_env["exhibition_id"]
    response = client.post(f"/api/exhibitions/{exhibition_id}/godot/export")
    assert response.status_code == 200, response.text
    data = response.json()
    assert data["exported"] is True
    assert data["room_style"] == "minimal"  # Web 侧馆名保持不变
    assert data["venue"]["room_style"] == "modern"  # 实际导出使用 Godot 场馆
    assert data["can_export"] is True
    assert data["bundle"]["exists"] is True

    manifest = json.loads(
        Path(data["bundle"]["exhibition_json"]).read_text(encoding="utf-8")
    )
    assert manifest["exhibition"]["room_style"] == "modern"
    assert manifest["venue"]["id"] == "modern"
    assert manifest["venue"]["anchor_count"] >= 1

    status = client.get(f"/api/exhibitions/{exhibition_id}/godot")
    assert status.status_code == 200, status.text
    status_data = status.json()
    assert status_data["room_style"] == "minimal"
    assert status_data["venue"]["room_style"] == "modern"
    assert status_data["can_export"] is True
    assert status_data["bundle"]["stale"] is False


def test_godot_bundle_status_detects_stale_and_export_refreshes(client, godot_env):
    exhibition_id = godot_env["exhibition_id"]
    exported = client.post(f"/api/exhibitions/{exhibition_id}/godot/export")
    assert exported.status_code == 200, exported.text
    bundle = exported.json()["bundle"]
    assert bundle["stale"] is False

    # 篡改展览包生成时间，模拟“数据库里的展览比 bundle 新”。
    manifest_path = Path(bundle["exhibition_json"])
    payload = json.loads(manifest_path.read_text(encoding="utf-8"))
    payload["generated_at"] = "2020-01-01T00:00:00Z"
    manifest_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    stale = client.get(f"/api/exhibitions/{exhibition_id}/godot")
    assert stale.status_code == 200, stale.text
    assert stale.json()["bundle"]["exists"] is True
    assert stale.json()["bundle"]["stale"] is True

    refreshed = client.post(f"/api/exhibitions/{exhibition_id}/godot/export")
    assert refreshed.status_code == 200, refreshed.text
    assert refreshed.json()["bundle"]["stale"] is False


def test_godot_launch_requires_built_executable(client, godot_env, tmp_path, monkeypatch):
    missing = tmp_path / "missing-build" / "windows" / "MuseumWalk.exe"
    monkeypatch.setattr(settings, "godot_executable", str(missing))

    exhibition_id = godot_env["exhibition_id"]
    response = client.post(f"/api/exhibitions/{exhibition_id}/godot/launch")
    assert response.status_code == 409, response.text
    detail = response.json()["detail"]
    assert "MuseumWalk.exe" in detail
    assert str(missing) in detail
    assert ".\\scripts\\build_godot_windows.ps1" in detail
    # exe 缺失时不产生导出副作用。
    assert not (godot_env["bundle_root"] / exhibition_id).exists()


def test_godot_launch_exports_fresh_bundle_and_starts_client(
    client, godot_env, tmp_path, monkeypatch
):
    executable = tmp_path / "fake-build" / "windows" / "MuseumWalk.exe"
    executable.parent.mkdir(parents=True)
    executable.write_bytes(b"MZ fake windows executable")
    monkeypatch.setattr(settings, "godot_executable", str(executable))

    calls: list[dict] = []

    class FakeProcess:
        pid = 4321

    def fake_popen(args, **kwargs):
        calls.append({"args": list(args), "kwargs": dict(kwargs)})
        return FakeProcess()

    # 假 Popen：验证启动参数，不真正拉起任何进程。
    monkeypatch.setattr(godot_bridge.subprocess, "Popen", fake_popen)

    exhibition_id = godot_env["exhibition_id"]
    expected_executable = str(executable.resolve())
    expected_bundle = godot_env["bundle_root"] / exhibition_id

    response = client.post(f"/api/exhibitions/{exhibition_id}/godot/launch")
    assert response.status_code == 200, response.text
    data = response.json()
    assert set(data) == LAUNCH_KEYS
    assert data["launched"] is True
    assert data["pid"] == 4321
    assert data["executable"] == expected_executable
    assert data["bundle_path"] == str(expected_bundle)
    assert data["exported"] is True
    assert data["started_at"].endswith("Z")
    assert expected_bundle.is_dir()

    assert len(calls) == 1
    # 必须带 `--` 分隔符：Godot 的 OS.get_cmdline_user_args() 只返回 `--` 之后的
    # 用户参数（godot/scripts/main.gd 正是用它解析 --bundle=）；漏掉 `--` 时客户端
    # 会忽略展览包、回退到“未指定展览包”的无场馆启动页。
    assert calls[0]["args"] == [
        expected_executable,
        "--",
        f"--bundle={expected_bundle}",
        f"--api-base=http://127.0.0.1:{settings.port}",
    ]
    assert calls[0]["kwargs"]["cwd"] == str(executable.resolve().parent)
    assert calls[0]["kwargs"]["close_fds"] is True

    # 第二次启动时 bundle 已新鲜，不应重复导出。
    again = client.post(f"/api/exhibitions/{exhibition_id}/godot/launch")
    assert again.status_code == 200, again.text
    assert again.json()["exported"] is False
    assert len(calls) == 2
    assert calls[1]["args"] == [
        expected_executable,
        "--",
        f"--bundle={expected_bundle}",
        f"--api-base=http://127.0.0.1:{settings.port}",
    ]