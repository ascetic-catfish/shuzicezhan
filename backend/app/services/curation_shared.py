from __future__ import annotations

import re
from pathlib import Path
from typing import Awaitable, Callable

from sqlalchemy.orm import Session

from ..models import Exhibition, Exhibit, Source

ProgressCallback = Callable[[int, str, str], Awaitable[None]]

CATEGORY_KEYWORDS = {
    "玩偶": ["玩偶", "公仔", "娃娃", "毛绒", "doll", "plush", "toy"],
    "陶瓷": ["陶", "瓷", "ceramic", "porcelain", "vase"],
    "书画": ["书", "画", "卷", "paint", "scroll", "art"],
    "金属器": ["青铜", "铜", "金", "银", "bronze", "metal"],
    "影像": ["照片", "影像", "photo", "image", "film"],
    "文字档案": ["档案", "手稿", "笔记", "document", "letter"],
}

def infer_category(text: str) -> str:
    lowered = (text or "").lower()
    for category, words in CATEGORY_KEYWORDS.items():
        if any(word in lowered for word in words):
            return category
    return "个人收藏"


def compose_overview(identity: dict, spec: dict) -> str:
    """Build the public overview from the identity summary and the visual reading.

    The overview used to be rewritten by a third model pass, which produced a
    second and often conflicting answer to "what is this". It now reuses the two
    halves that identity research already wrote, so the label the visitor reads
    has exactly one source.
    """
    identity = identity or {}
    summary = re.sub(r"\s+", " ", str(identity.get("summary") or "")).strip()
    visual = re.sub(r"\s+", " ", str(identity.get("visual_reading") or "")).strip()
    if not summary:
        summary = re.sub(r"\s+", " ", str(spec.get("brief") or "")).strip()
        visual = ""
    if summary and visual and summary[:12] == visual[:12]:
        visual = ""
    return " ".join(part for part in (summary, visual) if part)[:2400]

def palette_words(rgb: list[int] | None) -> str:
    if not rgb or len(rgb) != 3:
        return "柔和而克制"
    r, g, b = rgb
    if r > g + 18 and r > b + 18:
        return "温暖偏红"
    if b > r + 15 and b > g + 5:
        return "冷静偏蓝"
    if g > r + 12:
        return "自然偏绿"
    if abs(r - g) < 12 and abs(g - b) < 12:
        return "中性灰调"
    return "层次丰富"

def _mock_text(title: str, category: str, index: int, theme: str, palette: str) -> dict:
    """Local deterministic label fallback; public detail stays blank without user text."""
    return {
        "introduction": f"{title}呈现出{palette}的视觉印象。可以从它的轮廓、颜色与画面细节开始观看。",
        "detailed_description": "",
        "historical_background": "",
    }

def _add_warning(warnings: list[str], message: str) -> None:
    if message and message not in warnings:
        warnings.append(message)

def _research_for_storage(research: dict) -> dict:
    if not research:
        return {}
    pages = []
    for page in (research.get("pages") or [])[:3]:
        if not isinstance(page, dict):
            continue
        pages.append(
            {
                "id": page.get("id"),
                "url": page.get("url"),
                "title": page.get("title"),
                "text": str(page.get("text") or "")[:1200],
                "status": page.get("status"),
                "error": page.get("error", ""),
            }
        )
    return {
        "available": bool(research.get("available")),
        "queries": list(research.get("queries") or [])[:5],
        "results": [item for item in (research.get("results") or [])[:6] if isinstance(item, dict)],
        "pages": pages,
        "errors": list(research.get("errors") or [])[:6],
        "providers": list(research.get("providers") or []),
        "searched_at": research.get("searched_at", ""),
    }

def _attach_research_sources(
    db: Session,
    exhibition: Exhibition,
    exhibit: Exhibit,
    spec: dict,
) -> tuple[Source | None, int]:
    research = spec.get("research") or {}
    results = [item for item in (research.get("results") or []) if isinstance(item, dict)]
    pages_by_id = {
        page.get("id"): page
        for page in (research.get("pages") or [])
        if isinstance(page, dict) and page.get("text")
    }
    sources_by_id: dict[str, Source] = {}
    seen_urls: set[str] = set()
    for item in results[:6]:
        url = str(item.get("url") or "")
        if not url or url in seen_urls:
            continue
        seen_urls.add(url)
        page = pages_by_id.get(item.get("id")) or {}
        excerpt = str(page.get("text") or item.get("snippet") or "")[:1600]
        source = Source(
            exhibition_id=exhibition.id,
            exhibit_id=exhibit.id,
            title=str(item.get("title") or "")[:255],
            url=url,
            institution=str(item.get("site") or "")[:180],
            source_type="web_search",
            excerpt=excerpt,
            reliability="web_reference",
        )
        db.add(source)
        db.flush()
        sources_by_id[str(item.get("id") or "")] = source
    primary = next(iter(sources_by_id.values()), None)
    if not primary:
        return None, 0
    return primary, len(sources_by_id)
