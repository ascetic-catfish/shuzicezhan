from __future__ import annotations

from ...core.config import settings
from .ark import ArkSeedreamAdapter
from .base import ImageAdapter, LLMAdapter
from .deepseek import DeepSeekAdapter
from .mock import MockImageAdapter, MockLLMAdapter
from ..model_generation import image_to_3d_status
from ..image_search import image_search_status
from ..web_research import web_search_status


def get_llm() -> LLMAdapter:
    if settings.llm_live_ready:
        return DeepSeekAdapter()
    return MockLLMAdapter()


def get_image_adapter() -> ImageAdapter:
    if settings.image_live_ready:
        return ArkSeedreamAdapter()
    return MockImageAdapter()


async def provider_status() -> dict:
    llm = get_llm().status()
    image = get_image_adapter().status()
    image_to_3d = await image_to_3d_status()
    return {
        "ai_mode": settings.ai_mode,
        "effective_mode": settings.effective_mode,
        "llm": {
            "configured": llm.configured,
            "mode": llm.mode,
            "provider": llm.provider,
            "model": llm.model,
            "message": llm.message,
        },
        "image": {
            "configured": image.configured,
            "mode": image.mode,
            "provider": image.provider,
            "model": image.model,
            "message": image.message,
        },
        "web_search": web_search_status(),
        "image_search": image_search_status(),
        "image_to_3d": image_to_3d,
    }
