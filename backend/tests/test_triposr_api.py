from __future__ import annotations

import asyncio
import io
from pathlib import Path

import httpx
import pytest
import trimesh
from PIL import Image

from app.core.config import settings
from app.services import model_generation as model_generation_service
from app.services.ai.triposr import TripoSRClient, TripoGenerationError, TripoUnavailableError


def image_bytes(color: tuple[int, int, int] = (120, 90, 60)) -> bytes:
    buffer = io.BytesIO()
    Image.new("RGB", (96, 96), color).save(buffer, format="PNG")
    return buffer.getvalue()


def make_glb() -> bytes:
    return trimesh.creation.box(extents=(1.0, 1.2, 0.9)).export(file_type="glb")


def make_client(handler, **overrides) -> TripoSRClient:
    return TripoSRClient(
        overrides.pop("endpoint", "http://triposr.test"),
        overrides.pop("auth_token", "token-1"),
        timeout_seconds=30,
        transport=httpx.MockTransport(handler),
        **overrides,
    )


def test_triposr_probe_reports_ready(tmp_path):
    async def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/health"
        assert request.headers["X-Auth-Token"] == "token-1"
        return httpx.Response(200, json={"ok": True, "ready": True, "device": "cuda"})

    probe = asyncio.run(make_client(handler).probe())
    assert probe["online"] is True
    assert probe["ready"] is True
    assert probe["device"] == "cuda"


def test_triposr_generate_downloads_glb(tmp_path):
    image_path = tmp_path / "source.png"
    image_path.write_bytes(image_bytes())
    glb = make_glb()

    async def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/generate"
        assert request.headers["X-Auth-Token"] == "token-1"
        assert "multipart/form-data" in request.headers["content-type"]
        return httpx.Response(200, content=glb)

    stored_name, path, metadata = asyncio.run(
        make_client(handler).generate(
            image_path,
            source_asset_id="source-1",
            source_original_name="source.png",
            exhibit_title="测试展品",
        )
    )
    try:
        assert stored_name.startswith("triposr_") and stored_name.endswith(".glb")
        assert path.read_bytes().startswith(b"glTF")
        assert metadata["valid"] is True
        assert metadata["service"] == "triposr-local"
        assert metadata["model_id"] == "TripoSR"
        assert metadata["source_asset_id"] == "source-1"
        assert "MIT" in metadata["license"]
        assert metadata["original_name"].startswith("测试展品")
    finally:
        path.unlink(missing_ok=True)


def test_triposr_rejects_bad_token(tmp_path):
    image_path = tmp_path / "source.png"
    image_path.write_bytes(image_bytes())

    async def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(401, json={"detail": "invalid auth token"})

    with pytest.raises(TripoUnavailableError):
        asyncio.run(
            make_client(handler).generate(
                image_path,
                source_asset_id="source-1",
                source_original_name="source.png",
                exhibit_title="测试展品",
            )
        )


def test_triposr_model_loading_returns_503(tmp_path):
    image_path = tmp_path / "source.png"
    image_path.write_bytes(image_bytes())

    async def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(503, json={"detail": "model still loading"})

    with pytest.raises(TripoGenerationError):
        asyncio.run(
            make_client(handler).generate(
                image_path,
                source_asset_id="source-1",
                source_original_name="source.png",
                exhibit_title="测试展品",
            )
        )


def test_triposr_unreachable_probe_raises():
    async def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("refused")

    with pytest.raises(TripoUnavailableError):
        asyncio.run(make_client(handler).probe())


def test_image_to_3d_status_switches_provider(client, monkeypatch):
    class FakeTripoSRClient:
        def __init__(self, **_kwargs):
            pass

        async def probe(self):
            return {"online": True, "ready": True, "device": "cuda"}

    monkeypatch.setattr(model_generation_service.settings, "image_to_3d_provider", "triposr")
    monkeypatch.setattr(model_generation_service.settings, "triposr_endpoint", "http://127.0.0.1:7861")
    monkeypatch.setattr(
        model_generation_service.TripoSRClient,
        "from_settings",
        classmethod(lambda cls, **_kwargs: FakeTripoSRClient()),
    )

    status = asyncio.run(model_generation_service.image_to_3d_status())
    assert status["configured"] is True
    assert status["online"] is True
    assert status["provider"] == "TripoSR 自部署服务"
    assert "cuda" in status["message"]
