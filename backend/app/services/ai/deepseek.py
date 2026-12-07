from __future__ import annotations

import base64
import io
import json
import logging
from pathlib import Path

import httpx
from PIL import Image, ImageOps

from ...core.config import settings
from .base import LLMAdapter, ProviderStatus


logger = logging.getLogger(__name__)


def _loads_json(raw: object) -> dict:
    if isinstance(raw, list):
        raw = "".join(
            str(part.get("text", "")) if isinstance(part, dict) else str(part) for part in raw
        )
    text = str(raw or "").strip()
    if text.startswith("```"):
        text = text.strip("`")
        if text.lower().startswith("json"):
            text = text[4:]
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        start = text.find("{")
        end = text.rfind("}")
        if start >= 0 and end > start:
            return json.loads(text[start : end + 1])
        raise


def _image_data_uri(path: Path, max_side: int = 1600) -> str | None:
    """Downscale large uploads before sending them to the vision model."""
    try:
        with Image.open(path) as image:
            image = ImageOps.exif_transpose(image)
            if image.mode in {"RGBA", "LA", "P"}:
                rgba = image.convert("RGBA")
                background = Image.new("RGB", rgba.size, (255, 255, 255))
                background.paste(rgba, mask=rgba.split()[-1])
                image = background
            else:
                image = image.convert("RGB")
            if max(image.width, image.height) > max_side:
                ratio = max_side / float(max(image.width, image.height))
                image = image.resize(
                    (max(1, round(image.width * ratio)), max(1, round(image.height * ratio))),
                    Image.Resampling.LANCZOS,
                )
            buffer = io.BytesIO()
            image.save(buffer, format="JPEG", quality=86, optimize=True)
            encoded = base64.b64encode(buffer.getvalue()).decode("ascii")
            return f"data:image/jpeg;base64,{encoded}"
    except Exception as exc:  # noqa: BLE001
        logger.warning("Could not prepare vision image %s: %s", path.name, exc)
        return None


class DeepSeekAdapter(LLMAdapter):
    name = "deepseek"

    async def chat_json(self, system: str, user: str, images: list[str] | None = None) -> dict:
        if not settings.deepseek_api_key:
            raise RuntimeError("DEEPSEEK_API_KEY 未配置")
        content: list[dict] = [{"type": "text", "text": user}]
        for image_path in images or []:
            path = Path(image_path)
            if not path.exists():
                continue
            data_uri = _image_data_uri(path)
            if not data_uri:
                continue
            content.append({"type": "image_url", "image_url": {"url": data_uri}})
        model = settings.deepseek_vision_model if images else settings.deepseek_text_model
        effort = settings.deepseek_vision_effort if images else settings.deepseek_text_effort
        payload: dict = {
            "model": model,
            "messages": [
                {"role": "system", "content": system},
                {"role": "user", "content": content if images else user},
            ],
            "temperature": 0.2 if images else 0.35,
            "response_format": {"type": "json_object"},
        }
        if effort in {"low", "high", "max"}:
            payload["reasoning_effort"] = effort
        headers = {"Authorization": f"Bearer {settings.deepseek_api_key}", "Content-Type": "application/json"}
        async with httpx.AsyncClient(timeout=settings.request_timeout_seconds) as client:
            response = await client.post(
                settings.deepseek_base_url.rstrip("/") + "/chat/completions", json=payload, headers=headers
            )
            if response.status_code >= 400:
                detail = response.text[:300]
                raise RuntimeError(f"DeepSeek API {response.status_code}: {detail}")
            data = response.json()
        raw = data["choices"][0]["message"]["content"]
        result = _loads_json(raw)
        if not isinstance(result, dict):
            raise RuntimeError("DeepSeek 返回的不是 JSON 对象")
        return result

    async def chat_messages(
        self,
        system: str,
        messages: list[dict],
        *,
        temperature: float = 0.7,
        max_tokens: int = 360,
    ) -> str:
        """多轮自由文本对话。讲解员需要口语和上下文，不能走 JSON 模式。"""
        if not settings.deepseek_api_key:
            raise RuntimeError("DEEPSEEK_API_KEY 未配置")
        transcript = [
            {"role": "system", "content": system},
        ]
        for item in messages:
            role = str(item.get("role") or "").strip()
            content = str(item.get("content") or "").strip()
            if role not in {"user", "assistant"} or not content:
                continue
            transcript.append({"role": role, "content": content})
        payload = {
            "model": settings.deepseek_text_model,
            "messages": transcript,
            "temperature": temperature,
            "max_tokens": max_tokens,
        }
        headers = {"Authorization": f"Bearer {settings.deepseek_api_key}", "Content-Type": "application/json"}
        async with httpx.AsyncClient(timeout=settings.request_timeout_seconds) as client:
            response = await client.post(
                settings.deepseek_base_url.rstrip("/") + "/chat/completions", json=payload, headers=headers
            )
            if response.status_code >= 400:
                detail = response.text[:300]
                raise RuntimeError(f"DeepSeek API {response.status_code}: {detail}")
            data = response.json()
        try:
            raw = data["choices"][0]["message"]["content"]
        except (KeyError, IndexError, TypeError) as exc:
            raise RuntimeError("DeepSeek 返回结构缺少 choices[0].message.content") from exc
        if isinstance(raw, list):
            raw = "".join(str(part.get("text", "")) if isinstance(part, dict) else str(part) for part in raw)
        text = str(raw or "").strip()
        if not text:
            raise RuntimeError("DeepSeek 返回了空回答")
        return text

    def status(self) -> ProviderStatus:
        return ProviderStatus(
            configured=bool(settings.deepseek_api_key),
            mode="live" if settings.llm_live_ready else "mock",
            provider="DeepSeek",
            model=f"{settings.deepseek_text_model} / 视觉 {settings.deepseek_vision_model}",
            message="已配置，真实调用前请确认账户额度与模型名称" if settings.deepseek_api_key else "未配置 DEEPSEEK_API_KEY，使用明确标注的本地模拟策展",
        )
