from __future__ import annotations

import re
from dataclasses import dataclass

from ..core.config import settings
from ..models import Exhibit, Exhibition
from .ai.mock import MOCK_NOTE
from .ai.prompts import build_narrator_system_prompt
from .ai.registry import get_llm


# 素材来源在讲解里用观众能听懂的说法，不直接暴露内部枚举。
SOURCE_LABELS = {
    "user_upload": "观众自己上传的图片",
    "web_image_search": "联网找到的配图（不是实物照片）",
    "ai_generated": "AI 生成的示意图",
    "concept_placeholder": "概念占位图",
    "sample_asset": "示例素材",
}

# 以“这件东西”为主语的句子，才受展签事实约束。
_OBJECT_SUBJECTS = ("这件", "这个", "这只", "这幅", "此件", "该件", "本品", "它")
# 具体事实：年份、价格、尺寸。中文数字暂不覆盖，靠系统提示约束。
_SPECIFIC_FACT = re.compile(
    r"(?:公元前|公元)?\s*\d{1,4}\s*年"
    r"|\d+(?:\.\d+)?\s*(?:元|万元|万|美元|块钱|厘米|毫米|千克|公斤|克)"
    r"|[一二三四五六七八九十百千两]{1,6}\s*(?:元|万元|厘米|毫米|千克|公斤|克)"
)
_SENTENCE_END = re.compile(r"(?<=[。！？!?；;\n])")
_MARKDOWN_NOISE = re.compile(r"^\s*(?:[-*•]|\d+[.、])\s*", re.M)
_GUARD_FALLBACK = "这个我可不敢乱讲。"
_GUARD_TAIL = "别的我不敢乱说。"
# 观众不该听见“系统在描述自己的数据源”。这些词一旦出现就换成人的说法。
_META_REWRITES = (
    ("展签上没写", "这上面没写"),
    ("展签上没有", "这上面没有"),
    ("展签里没写", "这上面没写"),
    ("展签上写着", "这上面写着"),
    ("展签上说", "据我所知"),
    ("根据资料", "据我所知"),
    ("资料显示", "据我所知"),
    ("展签", "这上面"),
    ("数据库", "我记的"),
    ("知识库", "我记的"),
)


@dataclass
class NarratorResult:
    reply: str
    mode: str
    exhibit_id: str | None
    note: str
    guarded: bool
    model: str


def _media_labels(exhibit: Exhibit) -> list[str]:
    labels: list[str] = []
    for asset in sorted(exhibit.assets, key=lambda item: (item.sort_order, item.created_at)):
        if asset.asset_type not in {"image", "model"}:
            continue
        if asset.asset_type == "model":
            label = "AI 推断重建的 3D 模型" if asset.is_ai_reconstruction else "上传的 3D 模型"
        else:
            label = SOURCE_LABELS.get(str(asset.source_type or ""), "图片")
        if label not in labels:
            labels.append(label)
    return labels[:4]


def build_context(
    exhibition: Exhibition,
    exhibits: list[Exhibit],
    current: Exhibit | None,
) -> dict:
    """讲解员能看到的全部信息：只读展签与展览元数据。"""
    context: dict = {
        "exhibition": {
            "title": exhibition.title,
            "theme": exhibition.theme,
            "summary": exhibition.summary,
            "curatorial_statement": exhibition.curatorial_statement,
        },
        "scope": "exhibit" if current is not None else "exhibition",
    }
    if current is not None:
        metadata = current.original_metadata or {}
        vision = metadata.get("vision") or {}
        identity = metadata.get("identity") or {}
        context["exhibit"] = {
            "id": current.id,
            "title": current.title,
            "category": current.category,
            "verification_status": current.verification_status,
            "overview": current.introduction,
            "introduction": current.detailed_description,
            "media": _media_labels(current),
        }
        # 策展阶段已经看过图：把“看着像什么”带进讲解上下文，
        # 讲解员才能回答“这是什么”，而不是只会念展签。
        subject = str(identity.get("name_zh") or vision.get("identified_subject") or "").strip()
        if subject:
            context["exhibit"]["identity"] = {
                "name": subject,
                "type": str(identity.get("entity_type") or vision.get("subject_type") or ""),
                "franchise": str(identity.get("franchise") or ""),
                "aliases": (identity.get("aliases") or [])[:3],
                "confidence": float(identity.get("confidence") or vision.get("confidence") or 0),
                "verified": bool(identity.get("identified")),
            }
        if vision.get("visible_description"):
            context["exhibit"]["visual_reading"] = str(vision["visible_description"])
    others = [
        {"title": item.title, "category": item.category}
        for item in exhibits
        if current is None or item.id != current.id
    ]
    context["other_exhibits"] = others[:40]
    context["exhibit_total"] = len(exhibits)
    return context


def _flatten(text: str) -> str:
    """模型偶尔仍会输出列表或加粗，这里统一压成口语段落。"""
    cleaned = re.sub(r"[*#`>]+", "", str(text or ""))
    cleaned = _MARKDOWN_NOISE.sub("", cleaned)
    cleaned = re.sub(r"\s*\n+\s*", " ", cleaned)
    return re.sub(r"[ \t]{2,}", " ", cleaned).strip().strip("“”\"")


def _humanize(text: str) -> str:
    cleaned = text
    for old, new in _META_REWRITES:
        cleaned = cleaned.replace(old, new)
    cleaned = re.sub(r"[，、]\s*([。！？])", r"\1", cleaned)
    return re.sub(r"[ \t]{2,}", " ", cleaned).strip()


def _limit(text: str, limit: int = 320) -> str:
    if len(text) <= limit:
        return text
    window = text[:limit]
    cut = max(window.rfind(mark) for mark in "。！？!?")
    if cut >= limit // 2:
        return window[: cut + 1]
    return window.rstrip("，、；; ") + "。"


def _numbers(text: str) -> set[str]:
    return set(re.findall(r"\d+", text))


def _has_object_subject(sentence: str) -> bool:
    return any(word in sentence for word in _OBJECT_SUBJECTS)


def _is_supported(sentence: str, label_numbers: set[str], label_text: str) -> bool:
    found = _numbers(sentence)
    if found and not found.issubset(label_numbers):
        return False
    # 中文数字没有 digit 可对，只能看这个词是否原样出现在展签里。
    for token in _SPECIFIC_FACT.findall(sentence):
        if not any(char.isdigit() for char in token):
            if token.replace(" ", "") not in label_text.replace(" ", ""):
                return False
    return True


def sanitize_reply(reply: str, label_text: str) -> tuple[str, bool]:
    """删掉“以这件东西为主语、却不被展签支持”的具体事实句。

    世界常识句（主语是喜羊羊、缂丝、古罗马）不受影响；只有把具体年份、
    价格、尺寸安到展品头上时才会被拦下。
    """
    label_numbers = _numbers(label_text)
    kept: list[str] = []
    dropped = False
    for sentence in _SENTENCE_END.split(reply):
        if not sentence.strip():
            continue
        if _has_object_subject(sentence) and _SPECIFIC_FACT.search(sentence) and not _is_supported(
            sentence, label_numbers, label_text
        ):
            dropped = True
            continue
        kept.append(sentence)
    text = "".join(kept).strip()
    if not text:
        return _GUARD_FALLBACK, True
    if dropped and not text.endswith(_GUARD_TAIL):
        text = text.rstrip(" ") + _GUARD_TAIL
    return text, dropped


async def narrator_reply(
    exhibition: Exhibition,
    exhibits: list[Exhibit],
    current: Exhibit | None,
    messages: list[dict],
) -> NarratorResult:
    context = build_context(exhibition, exhibits, current)
    system = build_narrator_system_prompt(context)

    history = [
        {"role": str(item.get("role") or ""), "content": str(item.get("content") or "").strip()}
        for item in messages
        if str(item.get("role") or "") in {"user", "assistant"} and str(item.get("content") or "").strip()
    ]
    history = history[-max(2, settings.narrator_max_turns * 2) :]
    if not history or history[-1]["role"] != "user":
        raise ValueError("最后一轮必须是观众的提问")

    adapter = get_llm()
    raw = await adapter.chat_messages(
        system,
        history,
        temperature=settings.narrator_temperature,
        max_tokens=settings.narrator_max_tokens,
    )

    label_text = ""
    if current is not None:
        label_text = f"{current.title}\n{current.category}\n{current.introduction}\n{current.detailed_description}"
    text, guarded = sanitize_reply(_limit(_humanize(_flatten(raw))), label_text)
    live = adapter.name != "mock"
    return NarratorResult(
        reply=text,
        mode="live" if live else "mock",
        exhibit_id=current.id if current is not None else None,
        note="" if live else MOCK_NOTE,
        guarded=guarded,
        model=adapter.status().model,
    )
