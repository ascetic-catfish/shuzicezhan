from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass


@dataclass
class ProviderStatus:
    configured: bool
    mode: str
    provider: str
    model: str
    message: str


class LLMAdapter(ABC):
    name: str

    @abstractmethod
    async def chat_json(self, system: str, user: str, images: list[str] | None = None) -> dict:
        raise NotImplementedError

    async def chat_messages(
        self,
        system: str,
        messages: list[dict],
        *,
        temperature: float = 0.7,
        max_tokens: int = 360,
    ) -> str:
        """多轮自由文本对话（讲解员用）。

        与 ``chat_json`` 的区别：不强制 JSON、保留多轮角色、允许口语化输出。
        默认实现直接报错，避免调用方误用一个不支持对话的适配器。
        """
        raise NotImplementedError(f"{self.name} 适配器不支持多轮文本对话")

    @abstractmethod
    def status(self) -> ProviderStatus:
        raise NotImplementedError


class ImageAdapter(ABC):
    name: str

    @abstractmethod
    async def generate(self, prompt: str, size: str = "1024x1024") -> tuple[bytes, str]:
        raise NotImplementedError

    @abstractmethod
    def status(self) -> ProviderStatus:
        raise NotImplementedError
