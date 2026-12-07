from __future__ import annotations

import json
from typing import Any

from ..core.config import settings
from .ai.prompts import (
    IDENTITY_SYSTEM_PROMPT,
    build_identity_user_prompt,
)
from .ai.registry import get_llm
from .web_research import search_web


_GENERIC_SUBJECTS = {
    "",
    "未知",
    "无法判断",
    "人物",
    "少女",
    "女孩",
    "男孩",
    "插画",
    "角色",
    "一个人",
    "一个女孩",
    "一个男孩",
    "unidentified",
    "unknown",
}


def _clean_list(value: Any, limit: int = 12) -> list:
    if isinstance(value, str):
        value = [value]
    if not isinstance(value, list):
        return []
    return [item for item in value if item is not None][:limit]


def _clamp(value: Any, default: float = 0.0) -> float:
    try:
        number = float(value)
    except (TypeError, ValueError):
        return default
    return round(max(0.0, min(1.0, number)), 3)


def _is_meaningful_subject(value: str) -> bool:
    text = (value or "").strip().lower()
    return text not in _GENERIC_SUBJECTS and len(text) >= 2


def build_search_queries(
    observation: dict,
    *,
    fallback_title: str = "",
    theme: str = "",
) -> list[str]:
    """Derive 1–3 verification queries from the vision observation.

    The vision model is asked for queries directly. We also add the identified
    name and candidates so a bad query list still has a useful fallback.
    """
    queries: list[str] = []
    raw_queries = _clean_list(observation.get("search_queries"), 6)
    for item in raw_queries:
        if isinstance(item, str) and item.strip():
            queries.append(item.strip())

    subject = str(observation.get("identified_subject") or "").strip()
    names: list[str] = []
    if _is_meaningful_subject(subject):
        names.append(subject)
    for candidate in _clean_list(observation.get("candidates"), 4):
        if isinstance(candidate, dict):
            name = str(candidate.get("name") or "").strip()
            if _is_meaningful_subject(name):
                names.append(name)
    text_in_image = str(observation.get("text_in_image") or "").strip()
    if 2 <= len(text_in_image) <= 80 and any(ch.isalnum() for ch in text_in_image):
        names.append(text_in_image)

    for name in names[:2]:
        queries.append(f"{name} 介绍 作品 角色")
        if not any("\u4e00" <= ch <= "\u9fff" for ch in name):
            queries.append(f"{name} official wiki")

    if not queries and _is_meaningful_subject(fallback_title):
        queries.append(f"{fallback_title} 介绍")
    if not queries and theme:
        category = str(observation.get("category") or "").strip()
        if category:
            queries.append(f"{category} {theme} 介绍")

    deduped: list[str] = []
    for query in queries:
        normalized = " ".join(query.split())[:160]
        if normalized and normalized not in deduped:
            deduped.append(normalized)
    return deduped[: max(1, int(settings.web_research_max_queries))]


def _valid_source_ids(value: Any, available: set[str]) -> list[str]:
    if isinstance(value, str):
        value = [value]
    if not isinstance(value, list):
        return []
    found: list[str] = []
    for item in value:
        text = str(item or "").strip().upper()
        if text in available and text not in found:
            found.append(text)
    return found


def _normalize_identity(result: dict | None, observation: dict, research: dict) -> dict:
    sources = research.get("results") or []
    available = {str(item.get("id")) for item in sources if isinstance(item, dict) and item.get("id")}
    data = result if isinstance(result, dict) else {}
    name_zh = str(data.get("name_zh") or "").strip()
    name_en = str(data.get("name_en") or "").strip()
    name_original = str(data.get("name_original") or "").strip()
    fallback_name = str(observation.get("identified_subject") or "").strip()
    if not (name_zh or name_en or name_original) and _is_meaningful_subject(fallback_name):
        name_zh = fallback_name
    identified = bool(data.get("identified")) and any(
        _is_meaningful_subject(value) for value in (name_zh, name_en, name_original)
    )
    if not data and _is_meaningful_subject(fallback_name):
        identified = True

    key_facts: list[dict] = []
    for item in _clean_list(data.get("key_facts"), 8):
        if not isinstance(item, dict):
            continue
        fact = str(item.get("fact") or "").strip()
        if not fact:
            continue
        source_ids = _valid_source_ids(item.get("sources"), available)
        if not source_ids:
            continue
        key_facts.append({"fact": fact[:500], "sources": source_ids})

    uncertainties = [str(item).strip() for item in _clean_list(data.get("uncertainties"), 8) if str(item).strip()]
    conflicts = [str(item).strip() for item in _clean_list(data.get("conflicts"), 6) if str(item).strip()]
    summary = str(data.get("summary") or "").strip()
    visual_reading = str(data.get("visual_reading") or "").strip()
    if not visual_reading:
        visual_reading = str(observation.get("visible_description") or "").strip()
    if summary and visual_reading and summary == visual_reading:
        visual_reading = ""

    confidence = _clamp(data.get("confidence"), _clamp(observation.get("confidence"), 0.0))
    if identified and not research.get("available"):
        confidence = min(confidence, 0.55)
    if identified and not key_facts:
        uncertainties.append("联网检索未提供可引用的关键事实，身份判断主要来自图像特征与模型知识。")

    return {
        "identified": identified,
        "name_zh": name_zh[:120],
        "name_en": name_en[:160],
        "name_original": name_original[:160],
        "aliases": [str(item).strip()[:80] for item in _clean_list(data.get("aliases"), 8) if str(item).strip()],
        "entity_type": str(data.get("entity_type") or observation.get("subject_type") or "").strip()[:120],
        "franchise": str(data.get("franchise") or "").strip()[:200],
        "creator_or_owner": str(data.get("creator_or_owner") or "").strip()[:200],
        "debut_or_origin": str(data.get("debut_or_origin") or "").strip()[:200],
        "confidence": confidence,
        "summary": summary[:900],
        "key_facts": key_facts,
        "visual_reading": visual_reading[:1200],
        "uncertainties": uncertainties[:8],
        "conflicts": conflicts[:6],
        "search_queries": [str(item).strip()[:160] for item in _clean_list(data.get("search_queries"), 4) if str(item).strip()],
        "llm_used": bool(result),
    }


def fallback_identity(observation: dict, research: dict | None = None) -> dict:
    research = research or {}
    return _normalize_identity(None, observation, research)


def _display_name(identity: dict) -> str:
    for key in ("name_zh", "name_en", "name_original"):
        value = str(identity.get(key) or "").strip()
        if _is_meaningful_subject(value):
            return value
    return ""


def _focus_terms(observation: dict) -> list[str]:
    terms: list[str] = []

    def add(value: str) -> None:
        value = " ".join((value or "").replace("（", "(").replace("）", ")").split())
        if len(value) < 2:
            return
        if value not in terms:
            terms.append(value)
        for part in value.replace("/", "|").replace("(", "|").replace(")", "|").split("|"):
            part = part.strip(" -·:：")
            if len(part) >= 2 and part not in terms:
                terms.append(part)
        if any("\u4e00" <= ch <= "\u9fff" for ch in value):
            chinese = "".join(ch for ch in value if "\u4e00" <= ch <= "\u9fff")
            if len(chinese) >= 2 and chinese not in terms:
                terms.append(chinese)
        else:
            for part in value.replace("-", " ").split():
                if len(part) >= 3 and part not in terms:
                    terms.append(part)

    add(str(observation.get("identified_subject") or ""))
    for candidate in _clean_list(observation.get("candidates"), 3):
        if isinstance(candidate, dict):
            add(str(candidate.get("name") or ""))
    text_in_image = str(observation.get("text_in_image") or "")
    if 2 <= len(text_in_image) <= 80:
        add(text_in_image)
    return terms[:10]


async def research_observation(
    observation: dict,
    *,
    fallback_title: str = "",
    theme: str = "",
    mode: str = "personal",
    allow_search: bool = True,
) -> dict:
    """Search the web for an observed subject and resolve its identity with the LLM.

    Returns a dict with ``identity``, ``research``, ``llm_used`` and ``error``.
    Search and LLM failures degrade to a clearly marked visual-only identity.
    """
    queries = build_search_queries(observation, fallback_title=fallback_title, theme=theme)
    research: dict = {
        "available": False,
        "queries": queries,
        "results": [],
        "pages": [],
        "errors": [],
        "providers": settings.web_search_provider_list,
        "searched_at": "",
    }
    error = ""
    if allow_search and settings.web_search_ready and queries:
        try:
            research = await search_web(
                queries,
                max_results=settings.web_search_max_results,
                fetch_pages=settings.web_research_fetch_pages,
                focus_terms=_focus_terms(observation),
            )
        except Exception as exc:  # noqa: BLE001
            error = f"联网检索失败（{type(exc).__name__}）"
            research["errors"] = [error]

    identity = fallback_identity(observation, research)
    if settings.llm_live_ready:
        try:
            result = await get_llm().chat_json(
                IDENTITY_SYSTEM_PROMPT,
                build_identity_user_prompt(observation, research, mode=mode),
            )
            if isinstance(result, dict) and not result.get("mock"):
                identity = _normalize_identity(result, observation, research)
                if not identity.get("summary") and observation.get("visible_description"):
                    identity["summary"] = str(observation.get("visible_description"))[:900]
                return {
                    "identity": identity,
                    "research": research,
                    "llm_used": True,
                    "error": error,
                }
        except Exception as exc:  # noqa: BLE001
            error = f"资料整理模型调用失败（{type(exc).__name__}）"
            identity["uncertainties"] = list(identity.get("uncertainties") or []) + [error]

    return {
        "identity": identity,
        "research": research,
        "llm_used": False,
        "error": error,
    }


def identity_title(identity: dict, fallback: str) -> str:
    name = _display_name(identity)
    if not name:
        return fallback
    subtitle = str(identity.get("entity_type") or "").strip()
    confidence = float(identity.get("confidence") or 0)
    if subtitle and confidence >= 0.6 and subtitle not in name and len(name) <= 30:
        return f"{name} · {subtitle}"[:120]
    return name[:120]


def identity_to_json(identity: dict) -> str:
    return json.dumps(identity, ensure_ascii=False)[:4000]
