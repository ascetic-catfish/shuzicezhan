from __future__ import annotations

import base64

import httpx

from ...core.config import settings
from .base import ImageAdapter, ProviderStatus


class ArkSeedreamAdapter(ImageAdapter):
    name = "ark_seedream"

    async def generate(self, prompt: str, size: str = "1024x1024") -> tuple[bytes, str]:
        if not settings.ark_api_key:
            raise RuntimeError("ARK_API_KEY 未配置")
        payload = {
            "model": settings.ark_image_model,
            "prompt": prompt,
            "size": size,
            "response_format": "b64_json",
            "watermark": False,
        }
        headers = {"Authorization": f"Bearer {settings.ark_api_key}", "Content-Type": "application/json"}
        async with httpx.AsyncClient(timeout=settings.request_timeout_seconds) as client:
            response = await client.post(
                settings.ark_base_url.rstrip("/") + "/images/generations", json=payload, headers=headers
            )
            response.raise_for_status()
            data = response.json()
        item = data.get("data", [{}])[0]
        if item.get("b64_json"):
            return base64.b64decode(item["b64_json"]), settings.ark_image_model
        if item.get("url"):
            async with httpx.AsyncClient(timeout=settings.request_timeout_seconds, follow_redirects=True) as client:
                image_response = await client.get(item["url"])
                image_response.raise_for_status()
                return image_response.content, settings.ark_image_model
        raise RuntimeError("图片生成接口未返回可下载内容")

    def status(self) -> ProviderStatus:
        return ProviderStatus(
            configured=bool(settings.ark_api_key),
            mode="live" if settings.image_live_ready else "mock",
            provider="火山方舟 Seedream",
            model=settings.ark_image_model,
            message="已配置，生成结果会立即下载到本地素材库" if settings.ark_api_key else "未配置 ARK_API_KEY，使用本地概念占位图，不冒充 AI 图片",
        )
