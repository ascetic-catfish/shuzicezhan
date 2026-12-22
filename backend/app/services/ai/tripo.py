from __future__ import annotations

import asyncio
import io
import time
import uuid
from pathlib import Path
from typing import Any

import httpx
from PIL import Image

from ...core.config import UPLOAD_DIR, settings
from ..storage import inspect_model

# Tripo OpenAPI limits: images are capped at 20 MB and must be PNG / JPEG for the
# upload endpoint. Larger or WebP sources are re-encoded locally before upload.
MAX_UPLOAD_BYTES = 19 * 1024 * 1024
DIRECT_SUFFIXES = {".png", ".jpg", ".jpeg"}
TERMINAL_STATUSES = {"success", "failed", "cancelled", "banned", "expired", "unknown"}


class TripoError(RuntimeError):
    """Base error for the Tripo OpenAPI adapter."""


class TripoUnavailableError(TripoError):
    """The API key is missing, rejected, or the service cannot be reached."""


class TripoGenerationError(TripoError):
    """The API answered but did not produce a usable model."""


class TripoClient:
    """Adapter for the official Tripo OpenAPI (image-to-model, v3)."""

    def __init__(
        self,
        api_key: str,
        *,
        base_url: str = "https://openapi.tripo3d.ai/v3",
        model_version: str = "v3.1-20260211",
        timeout_seconds: float = 300.0,
        poll_interval_seconds: float = 3.0,
        texture: bool = True,
        pbr: bool = True,
        texture_quality: str = "standard",
        image_autofix: bool = False,
        face_limit: int = 0,
        probe_timeout_seconds: float = 8.0,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        self.api_key = (api_key or "").strip()
        self.base_url = (base_url or "").rstrip("/")
        self.model_version = (model_version or "").strip()
        self.timeout_seconds = timeout_seconds
        self.poll_interval_seconds = max(1.0, poll_interval_seconds)
        self.texture = texture
        self.pbr = pbr
        self.texture_quality = (texture_quality or "standard").strip()
        self.image_autofix = image_autofix
        self.face_limit = max(0, int(face_limit or 0))
        self.probe_timeout_seconds = probe_timeout_seconds
        self.transport = transport

    @classmethod
    def from_settings(cls, *, transport: httpx.AsyncBaseTransport | None = None) -> "TripoClient":
        return cls(
            settings.tripo_api_key,
            base_url=settings.tripo_base_url,
            model_version=settings.tripo_model_version,
            timeout_seconds=settings.tripo_timeout_seconds,
            poll_interval_seconds=settings.tripo_poll_interval_seconds,
            texture=settings.tripo_texture,
            pbr=settings.tripo_pbr,
            texture_quality=settings.tripo_texture_quality,
            image_autofix=settings.tripo_image_autofix,
            face_limit=settings.tripo_face_limit,
            transport=transport,
        )

    # ------------------------------------------------------------------ http

    def _client(self, timeout: float) -> httpx.AsyncClient:
        return httpx.AsyncClient(
            base_url=self.base_url,
            timeout=timeout,
            follow_redirects=True,
            transport=self.transport,
            headers={"Authorization": f"Bearer {self.api_key}"},
        )

    async def _call(
        self,
        client: httpx.AsyncClient,
        method: str,
        path: str,
        **kwargs: Any,
    ) -> dict[str, Any]:
        try:
            response = await client.request(method, path, **kwargs)
        except httpx.HTTPError as exc:
            raise TripoUnavailableError("无法连接 Tripo API，请检查网络或代理设置") from exc
        if response.status_code in {401, 403}:
            raise TripoUnavailableError("Tripo API Key 无效、过期或没有该接口权限（HTTP 401/403）")
        if response.status_code >= 400:
            detail = ""
            try:
                payload = response.json()
                detail = str(payload.get("message") or payload.get("suggestion") or "")
            except ValueError:
                detail = ""
            suffix = f"：{detail}" if detail else ""
            raise TripoGenerationError(f"Tripo API 请求失败（HTTP {response.status_code}）{suffix}")
        try:
            payload = response.json()
        except ValueError as exc:
            raise TripoGenerationError("Tripo API 返回了无法解析的响应") from exc
        if not isinstance(payload, dict):
            raise TripoGenerationError("Tripo API 响应格式不正确")
        code = payload.get("code")
        if code not in (None, 0, "0"):
            message = str(payload.get("message") or payload.get("suggestion") or "未知错误")
            raise TripoGenerationError(f"Tripo API 返回错误 {code}：{message}")
        data = payload.get("data")
        return data if isinstance(data, dict) else {}

    async def probe(self) -> dict[str, Any]:
        """Cheap connectivity + credential check used by the settings page."""
        if not self.api_key:
            raise TripoUnavailableError("未配置 Tripo API Key")
        async with self._client(self.probe_timeout_seconds) as client:
            try:
                data = await self._call(client, "GET", "/account/balance")
            except TripoGenerationError:
                # Endpoint quirks (e.g. a 404 on older plans) must not hide a
                # working key; the real generation call will surface problems.
                return {"online": True, "balance": None}
        balance = data.get("balance")
        return {"online": True, "balance": balance, "frozen": data.get("frozen")}

    # ------------------------------------------------------------- generation

    @staticmethod
    def _prepare_image(image_path: Path) -> tuple[bytes, str, str]:
        """Return upload bytes, filename and mime type within Tripo's limits."""
        content = image_path.read_bytes()
        if not content:
            raise TripoGenerationError("源图片为空")
        suffix = image_path.suffix.lower()
        if suffix in DIRECT_SUFFIXES and len(content) <= MAX_UPLOAD_BYTES:
            mime = "image/png" if suffix == ".png" else "image/jpeg"
            return content, f"source{suffix}", mime

        # WebP sources and oversized files are normalised locally: Tripo only
        # accepts PNG / JPEG under 20 MB.
        try:
            with Image.open(image_path) as image:
                if image.mode in {"RGBA", "LA", "P"}:
                    rgba = image.convert("RGBA")
                    flattened = Image.new("RGB", rgba.size, (255, 255, 255))
                    flattened.paste(rgba, mask=rgba.split()[-1])
                    converted = flattened
                else:
                    converted = image.convert("RGB")
                converted.thumbnail((2048, 2048))
                for quality in (92, 84, 74, 62):
                    buffer = io.BytesIO()
                    converted.save(buffer, format="JPEG", quality=quality, optimize=True)
                    if len(buffer.getvalue()) <= MAX_UPLOAD_BYTES:
                        return buffer.getvalue(), "source.jpg", "image/jpeg"
        except Exception as exc:  # noqa: BLE001 - any decode failure is fatal here
            raise TripoGenerationError("源图片无法读取或压缩到 20MB 以内") from exc
        raise TripoGenerationError("源图片过大，压缩后仍超过 Tripo 的 20MB 上限")

    async def generate(
        self,
        image_path: Path,
        *,
        source_asset_id: str,
        source_original_name: str,
        exhibit_title: str,
    ) -> tuple[str, Path, dict[str, Any]]:
        if not self.api_key:
            raise TripoUnavailableError("未配置 Tripo API Key；图生 3D 功能保持关闭")
        if not image_path.is_file():
            raise TripoGenerationError("源图片不存在")

        content, filename, mime = self._prepare_image(image_path)

        try:
            async with self._client(self.timeout_seconds) as client:
                upload = await self._call(client, "POST", "/files", files={"file": (filename, content, mime)})
                file_token = str(upload.get("file_token") or "").strip()
                if not file_token:
                    raise TripoGenerationError("Tripo 文件上传没有返回 file_token")

                body: dict[str, Any] = {
                    "input": file_token,
                    "model": self.model_version,
                    "texture": self.texture,
                    "pbr": self.pbr,
                    "texture_quality": self.texture_quality,
                    "enable_image_autofix": self.image_autofix,
                }
                if self.face_limit:
                    body["face_limit"] = self.face_limit
                created = await self._call(client, "POST", "/generation/image-to-model", json=body)
                task_id = str(created.get("task_id") or "").strip()
                if not task_id:
                    raise TripoGenerationError("Tripo 没有返回 task_id")

                output = await self._poll(client, task_id)
                model_url = self._pick_model_url(output)
                # The CDN link is public; download it without auth headers so a
                # strict CDN cannot reject the Bearer token it does not expect.
                async with httpx.AsyncClient(timeout=self.timeout_seconds, follow_redirects=True, transport=self.transport) as download_client:
                    download = await download_client.get(model_url)
                    download.raise_for_status()
                    model_bytes = download.content
        except TripoError:
            raise
        except httpx.HTTPError as exc:
            raise TripoUnavailableError("Tripo 模型下载连接中断") from exc

        if len(model_bytes) < 20 or not model_bytes.startswith(b"glTF"):
            raise TripoGenerationError("Tripo 未返回有效 GLB 文件")

        stored_name = f"tripo_{uuid.uuid4().hex}.glb"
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
                "service": "tripo-openapi",
                "model_id": self.model_version,
                "tripo_task_id": task_id,
                "texture": self.texture,
                "pbr": self.pbr,
                "texture_quality": self.texture_quality,
                "image_autofix": self.image_autofix,
                "inferred": True,
                "license": "生成物使用权以 Tripo 平台服务条款为准；发布与再分发前请复核",
                "attribution": "Tripo 官方 API 单图推断生成；非实物扫描，比例和不可见结构可能存在误差",
            }
        )
        original_name = f"{exhibit_title[:72] or '展品'}_Tripo.glb"
        return stored_name, target, {
            **metadata,
            "original_name": original_name,
            "size_bytes": target.stat().st_size,
        }

    async def _poll(self, client: httpx.AsyncClient, task_id: str) -> dict[str, Any]:
        deadline = time.monotonic() + self.timeout_seconds
        while True:
            data = await self._call(client, "GET", f"/tasks/{task_id}")
            status = str(data.get("status") or "").lower()
            if status == "success":
                output = data.get("output")
                return output if isinstance(output, dict) else {}
            if status in TERMINAL_STATUSES:
                reason = str(data.get("message") or data.get("error") or status)
                raise TripoGenerationError(f"Tripo 生成任务失败（{reason}）")
            if time.monotonic() >= deadline:
                raise TripoGenerationError(
                    f"Tripo 生成超时（超过 {int(self.timeout_seconds)} 秒），任务 {task_id} 可能仍在服务端排队"
                )
            await asyncio.sleep(self.poll_interval_seconds)

    @staticmethod
    def _pick_model_url(output: dict[str, Any]) -> str:
        direct = output.get("model_url") or output.get("pbr_model_url")
        if isinstance(direct, str) and direct.startswith(("http://", "https://")):
            return direct
        for key in ("pbr_model", "model", "base_model", "glb"):
            value = output.get(key)
            if isinstance(value, str) and value.startswith(("http://", "https://")):
                return value
            if isinstance(value, dict):
                url = value.get("url")
                if isinstance(url, str) and url.startswith(("http://", "https://")):
                    return url
        raise TripoGenerationError("Tripo 任务成功但没有返回 GLB 下载地址")
