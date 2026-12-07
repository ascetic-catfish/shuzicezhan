from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

from ..storage import split_document_sections
from .base import ImageAdapter, LLMAdapter, ProviderStatus


def _seed(text: str) -> int:
    return int(hashlib.sha1(text.encode("utf-8")).hexdigest()[:8], 16)


MOCK_NOTE = "本内容由本地确定性模拟策展引擎生成，未调用外部大模型。"

_NARRATOR_OFF_TOPIC = (
    "古罗马",
    "罗马帝国",
    "天气",
    "吃什么",
    "午饭",
    "晚饭",
    "股票",
    "基金",
    "写代码",
    "编程",
    "python",
    "游戏推荐",
    "世界杯",
)
_NARRATOR_OBJECT_FACTS = (
    "真的",
    "假的",
    "真假",
    "值钱",
    "多少钱",
    "价格",
    "年代",
    "哪个朝代",
    "谁做的",
    "作者",
    "材质",
    "什么做的",
    "正版",
    "真品",
)
_NARRATOR_WHAT = ("这是什么", "这是啥", "什么东西", "干什么用", "是干嘛", "介绍一下", "讲讲", "说说")


def _first_sentence(text: str, limit: int = 70) -> str:
    cleaned = " ".join(str(text or "").split())
    if not cleaned:
        return ""
    for mark in ("。", "！", "？", "；"):
        index = cleaned.find(mark)
        if 0 <= index < limit:
            return cleaned[: index + 1]
    return cleaned[:limit]

_META_TITLE_RE = re.compile(r"^(展览主题|展览说明|图录|目录|前言|序言|导言|本册|版权|主题词)")


def _extract_json(user: str, tag: str) -> dict:
    match = re.search(rf"<{tag}>(.*?)</{tag}>", user, re.S)
    if not match:
        return {}
    try:
        data = json.loads(match.group(1))
    except json.JSONDecodeError:
        return {}
    return data if isinstance(data, dict) else {}


def _sections(document_text: str) -> list[dict]:
    sections: list[dict] = []
    for chunk in re.split(r"===== 文档：.*? =====", document_text or ""):
        if not chunk.strip():
            continue
        for section in split_document_sections(chunk):
            if section.get("role") == "document_metadata":
                continue
            title = str(section.get("title") or "").strip()
            body = str(section.get("body") or "").strip()
            text = str(section.get("text") or "").strip()
            if not title and not body:
                continue
            if _META_TITLE_RE.match(title):
                continue
            sections.append({"title": title or body[:40], "source_text": body or text})
    return sections


class MockLLMAdapter(LLMAdapter):
    name = "mock"

    async def chat_json(self, system: str, user: str, images: list[str] | None = None) -> dict:
        if "正在通读用户交来的一批材料" in system:
            materials = _extract_json(user, "materials")
            batch = materials.get("batch_images") or []
            models = materials.get("uploaded_models") or []
            sections = _sections(str(materials.get("document_text") or ""))

            numbered = [
                (int(item.get("number") or index + 1), Path(str(item.get("filename") or "")).stem)
                for index, item in enumerate(batch)
            ]
            used: set[int] = set()
            exhibits: list[dict] = []
            for section in sections:
                haystack = section["title"] + " " + section["source_text"]
                numbers = [
                    number
                    for number, stem in numbered
                    if number not in used and stem and stem in haystack
                ]
                used.update(numbers)
                exhibits.append(
                    {
                        "title": section["title"],
                        "image_numbers": numbers,
                        "identified_name": section["title"],
                        "category": "模拟素材",
                        "source_text": section["source_text"],
                        "brief": "本地模拟策展引擎生成的占位条目。",
                        "confidence": 0.2,
                        "search_queries": [],
                    }
                )

            # A cover or an unmatched photo belongs to the first exhibit.
            leftovers = [number for number, _ in numbered if number not in used]
            if exhibits and leftovers:
                exhibits[0]["image_numbers"] = sorted(set(exhibits[0]["image_numbers"]) | set(leftovers))
                used.update(leftovers)
            elif not exhibits:
                for number, stem in numbered:
                    exhibits.append(
                        {
                            "title": stem or f"模拟展品 {number:02d}",
                            "image_numbers": [number],
                            "identified_name": stem or "模拟展品",
                            "category": "模拟素材",
                            "source_text": "",
                            "brief": "本地模拟策展引擎生成的占位条目。",
                            "confidence": 0.2,
                            "search_queries": [],
                        }
                    )

            if not exhibits and models:
                for index, item in enumerate(models[:1]):
                    stem = Path(str(item.get("filename") or "")).stem or f"模拟模型 {index + 1}"
                    exhibits.append(
                        {
                            "title": stem,
                            "image_numbers": [],
                            "identified_name": stem,
                            "category": "模拟素材",
                            "source_text": "",
                            "brief": "本地模拟策展引擎生成的模型条目。",
                            "confidence": 0.2,
                            "search_queries": [],
                        }
                    )

            return {
                "mock": True,
                "exhibits": exhibits,
                "ignored": [],
                "notes": [MOCK_NOTE],
            }

        if "你会收到已经分好组的展品" in system:
            data = _extract_json(user, "exhibit_data")
            items = data.get("exhibits") or []
            return {
                "mock": True,
                "exhibits": [
                    {
                        "key": item.get("key"),
                        "detail": str(item.get("source_text") or ""),
                    }
                    for item in items
                    if isinstance(item, dict)
                ],
            }

        if "全部展品清单" in system:
            data = _extract_json(user, "overview_data")
            total = len(data.get("exhibits") or [])
            return {
                "mock": True,
                "exhibition_title": "模拟展览",
                "summary": f"本地模拟策展引擎通读了 {total} 件展品后生成的简介。" + MOCK_NOTE,
                "foreword": MOCK_NOTE,
            }

        theme_match = re.search(r"主题[:：]\s*(.+)", user)
        theme = theme_match.group(1).strip() if theme_match else "个人收藏"
        return {
            "mock": True,
            "theme": theme,
            "note": MOCK_NOTE,
        }

    async def chat_messages(
        self,
        system: str,
        messages: list[dict],
        *,
        temperature: float = 0.7,
        max_tokens: int = 360,
    ) -> str:
        """确定性的讲解员模拟：只复述展签事实，不引入任何展签外的具体信息。"""
        data = _extract_json(system, "exhibition_data")
        exhibit = data.get("exhibit") or {}
        exhibition = data.get("exhibition") or {}
        question = ""
        for item in reversed(messages or []):
            if str(item.get("role") or "") == "user":
                question = str(item.get("content") or "").strip()
                break
        title = str(exhibit.get("title") or "")
        category = str(exhibit.get("category") or "")
        overview = _first_sentence(str(exhibit.get("overview") or ""))
        introduction = _first_sentence(str(exhibit.get("introduction") or ""))

        lowered = question.lower()
        if any(word in question or word in lowered for word in _NARRATOR_OFF_TOPIC):
            return "这个我真不熟，我是这个厅的讲解员。眼前这件我倒是能说说。"
        if any(word in question for word in _NARRATOR_OBJECT_FACTS):
            return "这个我可看不出来，得看实物和来源。"
        if not exhibit:
            exhibition_title = str(exhibition.get("title") or "这场展览")
            summary = _first_sentence(str(exhibition.get("summary") or ""))
            total = int(data.get("exhibit_total") or 0)
            head = f"这是《{exhibition_title}》这场展览" + (f"，一共 {total} 件展品。" if total else "。")
            return head + summary
        if any(word in question for word in _NARRATOR_WHAT):
            head = f"这是《{title}》" + (f"，归在{category}" if category else "") + "。"
            return head + (overview if overview and overview not in head else "我这儿就记了这些。")
        if overview or introduction:
            return overview or introduction
        return "这件我了解得不多，我这儿就记了这些。"

    def status(self) -> ProviderStatus:
        return ProviderStatus(
            configured=False,
            mode="mock",
            provider="本地模拟策展引擎",
            model="deterministic-mock",
            message="未配置 DEEPSEEK_API_KEY；所有模拟内容均带明确标识，不会冒充真实 AI 或馆藏结果。",
        )


class MockImageAdapter(ImageAdapter):
    name = "concept_renderer"

    async def generate(self, prompt: str, size: str = "1024x1024") -> tuple[bytes, str]:
        raise RuntimeError("Mock 图片适配器不生成 AI 图片，请使用本地概念占位图")

    def status(self) -> ProviderStatus:
        return ProviderStatus(
            configured=False,
            mode="mock",
            provider="本地概念占位图",
            model="pillow-concept-renderer",
            message="未配置 ARK_API_KEY；缺失图片将以明确标注的概念占位图呈现。",
        )
