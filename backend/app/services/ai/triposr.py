from __future__ import annotations

import uuid
from pathlib import Path
from typing import Any

import httpx

from ...core.config import UPLOAD_DIR, settings
from ..storage import inspect_model
from .tripo import TripoError, TripoGenerationError, TripoUnavailableError
from .triposr_glb import normalize_triposr_glb_bytes


class TripoSRClient:
    """Adapter for a self-hosted TripoSR HTTP service (scripts/triposr_service).

    Protocol: GET /health -> {"ok", "ready", "device", "error"};
              POST /generate (multipart "file", header X-Auth-Token) -> GLB bytes.
    The service runs TripoSR locally (laptop GPU / CPU) and is reached either
    directly (127.0.0.1) or through an SSH reverse tunnel from the server.
    """

    def __init__(
        self,
        endpoint: str,
        auth_token: str = "",
        *,
        timeout_seconds: float = 600.0,
        probe_timeout_seconds: float = 8.0,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        self.endpoint = (endpoint or "").rstrip("/")
        self.auth_token = (auth_token or "").strip()
        self.timeout_seconds = timeout_seconds
        self.probe_timeout_seconds = probe_timeout_seconds
        self.transport = transport

    @classmethod
    def from_settings(cls, *, transport: httpx.AsyncBaseTransport | None = None) -> "TripoSRClient":
        return cls(
            settings.triposr_endpoint,
            settings.triposr_auth_token,
            timeout_seconds=settings.triposr_timeout_seconds,
            transport=transport,
        )

    def _headers(self) -> dict[str, str]:
        headers: dict[str, str] = {}
        if self.auth_token:
            headers["X-Auth-Token"] = self.auth_token
        return headers

    # ------------------------------------------------------------------ http

    async def probe(self) -> dict[str, Any]:
        """Cheap reachability + readiness check used by the settings page."""
        if not self.endpoint:
            raise TripoUnavailableError("未配置 TripoSR 服务端点（TRIPOSR_ENDPOINT）")
        try:
            async with httpx.AsyncClient(
                timeout=self.probe_timeout_seconds,
                follow_redirects=True,
                transport=self.transport,
            ) as client:
                response = await client.get(f"{self.endpoint}/health", headers=self._headers())
        except httpx.HTTPError as exc:
            raise TripoUnavailableError("无法连接 TripoSR 服务；请在本机运行 scripts/triposr_service/start.bat") from exc
        if response.status_code in {401, 403}:
            raise TripoUnavailableError("TripoSR 服务鉴权失败：TRIPOSR_AUTH_TOKEN 与服务端不一致")
        if response.status_code >= 400:
            raise TripoGenerationError(f"TripoSR 服务返回异常状态（HTTP {response.status_code}）")
        try:
            payload = response.json()
        except ValueError as exc:
            raise TripoGenerationError("TripoSR 服务返回了无法解析的响应") from exc
        if not isinstance(payload, dict) or not payload.get("ok"):
            raise TripoGenerationError("TripoSR 服务健康检查未通过")
        return {
            "online": True,
            "ready": bool(payload.get("ready")),
            "device": str(payload.get("device") or ""),
            "error": payload.get("error"),
        }

    # ------------------------------------------------------------- generation

    async def generate(
        self,
        image_path: Path,
        *,
        source_asset_id: str,
        source_original_name: str,
        exhibit_title: str,
    ) -> tuple[str, Path, dict[str, Any]]:
        if not self.endpoint:
            raise TripoUnavailableError("未配置 TripoSR 服务端点（TRIPOSR_ENDPOINT）")
        if not image_path.is_file():
            raise TripoGenerationError("源图片不存在")
        content = image_path.read_bytes()
        if not content:
            raise TripoGenerationError("源图片为空")

        try:
            async with httpx.AsyncClient(
                timeout=self.timeout_seconds,
                follow_redirects=True,
                transport=self.transport,
            ) as client:
                response = await client.post(
                    f"{self.endpoint}/generate",
                    files={"file": (image_path.name, content, "application/octet-stream")},
                    headers=self._headers(),
                )
        except httpx.HTTPError as exc:
            raise TripoUnavailableError("TripoSR 服务连接中断（生成中途不可达）") from exc

        if response.status_code == 503:
            raise TripoGenerationError("TripoSR 模型尚未加载完成，请稍等片刻后重试")
        if response.status_code == 401:
            raise TripoUnavailableError("TripoSR 服务鉴权失败：TRIPOSR_AUTH_TOKEN 与服务端不一致")
        if response.status_code >= 400:
            detail = ""
            try:
                payload = response.json()
                detail = str(payload.get("detail") or "")
            except ValueError:
                detail = ""
            suffix = f"：{detail}" if detail else ""
            raise TripoGenerationError(f"TripoSR 生成请求失败（HTTP {response.status_code}）{suffix}")

        model_bytes = response.content
        if len(model_bytes) < 20 or not model_bytes.startswith(b"glTF"):
            raise TripoGenerationError("TripoSR 未返回有效 GLB 文件")
        try:
            # TripoSR outputs Z-up triplane meshes; glTF (and every viewer we
            # use) is Y-up. Bake the conversion once here so the web preview
            # and the Godot hall agree, and stamp up_axis_fixed for the loader.
            model_bytes = normalize_triposr_glb_bytes(model_bytes)
        except ValueError as exc:
            raise TripoGenerationError(f"TripoSR 返回的 GLB 无法解析：{exc}") from exc

        stored_name = f"triposr_{uuid.uuid4().hex}.glb"
        target = UPLOAD_DIR / stored_name
        target.write_bytes(model_bytes)
        metadata = inspect_model(target)
        if not metadata.get("valid"):
            target.unlink(missing_ok=True)
            raise TripoGenerationError("GLB 文件校验失败")
        metadata.update(
            {
                "source_asset_id": source_asset_id,
                "source_original_name": source_original_name,
                "source_format": "image-to-3d",
                "service": "triposr-local",
                "model_id": "TripoSR",
                "texture": True,  # vertex colours, no PBR maps
                "pbr": False,
                "texture_quality": "vertex-color",
                "inferred": True,
                "orientation_normalized": "z-up -> y-up (-90deg X)",
                "license": "MIT 开源模型本地生成，生成物可自由使用",
                "attribution": "TripoSR 单图推断生成（顶点色，无贴图）；非实物扫描，比例和不可见结构可能存在误差",
            }
        )
        original_name = f"{exhibit_title[:72] or '展品'}_TripoSR.glb"
        return stored_name, target, {
            **metadata,
            "original_name": original_name,
            "size_bytes": target.stat().st_size,
        }


# Re-exported so callers can catch a single exception family.
__all__ = ["TripoError", "TripoGenerationError", "TripoSRClient", "TripoUnavailableError"]
