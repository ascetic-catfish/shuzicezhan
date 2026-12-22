from __future__ import annotations

import asyncio
import io
import json
import uuid
from pathlib import Path

import httpx
import pytest
import trimesh
from PIL import Image

from app.core.config import settings
from app.models import Asset
from app.services import model_generation as model_generation_service
from app.services import regenerate as regenerate_service
from app.services.ai.tripo import TripoClient, TripoUnavailableError
from conftest import wait_for_task


def image_bytes(color: tuple[int, int, int] = (170, 104, 72)) -> bytes:
    buffer = io.BytesIO()
    Image.new("RGB", (96, 96), color).save(buffer, format="PNG")
    return buffer.getvalue()


def make_image(path: Path) -> bytes:
    content = image_bytes()
    path.write_bytes(content)
    return content


def make_glb() -> bytes:
    return trimesh.creation.box(extents=(1.0, 1.4, 0.8)).export(file_type="glb")


def make_client(handler, **overrides) -> TripoClient:
    return TripoClient(
        "test-key",
        base_url="https://api.tripo.test/v3",
        model_version=overrides.pop("model_version", settings.tripo_model_version),
        timeout_seconds=30,
        poll_interval_seconds=1,
        transport=httpx.MockTransport(handler),
        **overrides,
    )


def test_tripo_adapter_uploads_creates_task_and_downloads_glb(tmp_path):
    image_path = tmp_path / "source.png"
    make_image(image_path)
    glb = make_glb()
    seen: list[tuple[str, str]] = []

    async def handler(request: httpx.Request) -> httpx.Response:
        seen.append((request.method, request.url.path))
        if request.method == "GET" and request.url.path.endswith("/account/balance"):
            return httpx.Response(200, json={"code": 0, "data": {"balance": 42}})
        if request.method == "POST" and request.url.path.endswith("/files"):
            assert request.headers["Authorization"] == "Bearer test-key"
            return httpx.Response(200, json={"code": 0, "data": {"file_token": "file_abc123"}})
        if request.method == "POST" and request.url.path.endswith("/generation/image-to-model"):
            payload = json.loads(request.content)
            assert payload["input"] == "file_abc123"
            assert payload["model"] == settings.tripo_model_version
            assert payload["texture"] is True and payload["pbr"] is True
            return httpx.Response(200, json={"code": 0, "data": {"task_id": "task-1"}})
        if request.method == "GET" and request.url.path.endswith("/tasks/task-1"):
            return httpx.Response(
                200,
                json={"code": 0, "data": {"status": "success", "progress": 100, "output": {"model_url": "https://cdn.tripo.test/out/model.glb"}}},
            )
        if request.url.host == "cdn.tripo.test":
            return httpx.Response(200, content=glb)
        return httpx.Response(404)

    service = make_client(handler)

    probe = asyncio.run(service.probe())
    stored_name, path, metadata = asyncio.run(
        service.generate(
            image_path,
            source_asset_id="source-1",
            source_original_name="source.png",
            exhibit_title="测试展品",
        )
    )
    try:
        assert probe["online"] is True and probe["balance"] == 42
        assert stored_name.startswith("tripo_") and stored_name.endswith(".glb")
        assert path.read_bytes().startswith(b"glTF")
        assert metadata["valid"] is True
        assert metadata["source_asset_id"] == "source-1"
        assert metadata["service"] == "tripo-openapi"
        assert metadata["tripo_task_id"] == "task-1"
        assert any(method == "POST" and path.endswith("/files") for method, path in seen)
        assert any(method == "POST" and path.endswith("/generation/image-to-model") for method, path in seen)
    finally:
        path.unlink(missing_ok=True)


def test_tripo_adapter_reports_failed_task(tmp_path):
    image_path = tmp_path / "source.png"
    make_image(image_path)

    async def handler(request: httpx.Request) -> httpx.Response:
        if request.method == "POST" and request.url.path.endswith("/files"):
            return httpx.Response(200, json={"code": 0, "data": {"file_token": "file_abc123"}})
        if request.method == "POST" and request.url.path.endswith("/generation/image-to-model"):
            return httpx.Response(200, json={"code": 0, "data": {"task_id": "task-x"}})
        if request.method == "GET" and request.url.path.endswith("/tasks/task-x"):
            return httpx.Response(
                200,
                json={"code": 0, "data": {"status": "failed", "message": "image quality too low"}},
            )
        return httpx.Response(404)

    service = make_client(handler)
    with pytest.raises(Exception) as excinfo:
        asyncio.run(
            service.generate(
                image_path,
                source_asset_id="source-1",
                source_original_name="source.png",
                exhibit_title="测试展品",
            )
        )
    assert "image quality too low" in str(excinfo.value)


def test_tripo_adapter_requires_api_key(tmp_path):
    image_path = tmp_path / "source.png"
    make_image(image_path)
    service = TripoClient("", transport=httpx.MockTransport(lambda _request: httpx.Response(500)))
    with pytest.raises(TripoUnavailableError):
        asyncio.run(
            service.generate(
                image_path,
                source_asset_id="source-1",
                source_original_name="source.png",
                exhibit_title="测试展品",
            )
        )


def test_tripo_adapter_rejects_invalid_key(tmp_path):
    image_path = tmp_path / "source.png"
    make_image(image_path)

    async def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(401, json={"code": 1001, "message": "invalid api key"})

    service = make_client(handler)
    with pytest.raises(TripoUnavailableError):
        asyncio.run(service.probe())


def test_staged_exhibit_model_generation_is_explicit_and_reusable(client, monkeypatch):
    from app.api import routes as api_routes

    glb = make_glb()
    generated_calls = {"count": 0}

    class FakeClient:
        async def probe(self):
            return {"online": True, "balance": 10}

    async def fake_generate_model(db, exhibit, source_asset, **_kwargs):
        generated_calls["count"] += 1
        stored_name = f"fake_tripo_{uuid.uuid4().hex}.glb"
        path = model_generation_service.UPLOAD_DIR / stored_name
        path.write_bytes(glb)
        asset = Asset(
            exhibition_id=exhibit.exhibition_id,
            exhibit_id=exhibit.id,
            asset_type="model",
            original_name="测试展品_Tripo.glb",
            stored_name=stored_name,
            relative_path=f"uploads/{stored_name}",
            mime_type="model/gltf-binary",
            size_bytes=len(glb),
            source_type="ai_reconstruction",
            license="Tripo",
            attribution="Tripo API 推断模型",
            is_ai_reconstruction=True,
            generation_model=settings.tripo_model_version,
            metadata_json={"source_asset_id": source_asset.id, "valid": True},
        )
        db.add(asset)
        db.flush()
        exhibit.model_asset_id = asset.id
        db.flush()
        return asset

    monkeypatch.setattr(model_generation_service.settings, "tripo_api_key", "test-key")
    # The developer's .env may switch the provider to the self-hosted TripoSR;
    # this test exercises the Tripo API path, so pin the provider explicitly.
    monkeypatch.setattr(model_generation_service.settings, "image_to_3d_provider", "tripo")
    monkeypatch.setattr(
        api_routes.TripoClient,
        "from_settings",
        staticmethod(lambda **_kwargs: FakeClient()),
    )
    monkeypatch.setattr(api_routes, "generate_model_for_exhibit", fake_generate_model)
    monkeypatch.setattr(regenerate_service, "generate_model_for_exhibit", fake_generate_model)

    response = client.post(
        "/api/exhibitions",
        json={
            "title": "Tripo 分步测试",
            "theme": "图生 3D",
            "visual_style": "museum",
        },
    )
    assert response.status_code == 201, response.text
    exhibition_id = response.json()["id"]
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("器物.png", image_bytes(), "image/png"))],
    )
    assert upload.status_code == 200, upload.text

    task = client.post(f"/api/exhibitions/{exhibition_id}/analyze").json()
    task = wait_for_task(client, task["id"], timeout=10)
    assert task["status"] == "succeeded", task
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    exhibit = detail["exhibits"][0]
    assert exhibit["model"] is None

    generated = client.post(
        f"/api/exhibits/{exhibit['id']}/model/generate",
        json={"asset_id": exhibit["cover_asset_id"]},
    )
    assert generated.status_code == 200, generated.text
    assert generated.json()["asset"]["source_type"] == "ai_reconstruction"
    assert generated_calls["count"] == 1

    repeated_analysis = client.post(f"/api/exhibitions/{exhibition_id}/analyze")
    assert repeated_analysis.status_code == 409
    current = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert current["exhibits"][0]["model"]["source_type"] == "ai_reconstruction"
