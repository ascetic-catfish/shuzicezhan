from __future__ import annotations

import asyncio
import re
import uuid
from difflib import SequenceMatcher
from pathlib import Path

from sqlalchemy.orm import Session

from ..core.config import UPLOAD_DIR, settings
from ..models import Asset, Exhibition
from .ai.prompts import (
    HOLISTIC_READ_SYSTEM_PROMPT,
    LABEL_WRITE_SYSTEM_PROMPT,
    OVERVIEW_WRITE_SYSTEM_PROMPT,
    build_holistic_read_user_prompt,
    build_label_write_user_prompt,
    build_overview_write_user_prompt,
)
from .ai.registry import get_llm
from .curation_shared import _add_warning, palette_words, ProgressCallback
from .research import research_observation


class CurationError(RuntimeError):
    """Raised when the model cannot produce a trustworthy curation result."""


_GENERIC_NAMES = {"", "未知", "无法判断", "unknown", "unidentified", "未知展品"}


def _clean_text(value: object, limit: int = 4000) -> str:
    text = str(value or "").replace("\r\n", "\n").replace("\r", "\n").strip()
    text = re.sub(r"[ \t]+", " ", text)
    return text[:limit]


def _norm_title(value: object) -> str:
    text = re.sub(r"[\s\W_]+", "", str(value or "").lower())
    return text[:120]


def _norm_space(value: str) -> str:
    return re.sub(r"\s+", "", value or "")


def _meaningful_name(value: object) -> str:
    text = _clean_text(value, 120)
    return "" if text.lower() in _GENERIC_NAMES else text


def _document_text(documents: list[Asset], warnings: list[str]) -> tuple[str, list[str]]:
    parts: list[str] = []
    failed: list[str] = []
    for document in documents:
        metadata = document.metadata_json or {}
        text = _clean_text(metadata.get("extracted_text"), 200_000)
        if not text or text.startswith("[文档解析失败"):
            failed.append(document.original_name)
            _add_warning(
                warnings,
                f"文档「{document.original_name}」没有可用文本，未参与本次策展；请检查格式后重新上传。",
            )
            continue
        parts.append(f"===== 文档：{document.original_name} =====\n{text}")
    return "\n\n".join(parts), failed


def _image_path(asset: Asset) -> Path:
    return UPLOAD_DIR / Path(asset.relative_path).name


def _batch_size() -> int:
    return max(1, int(getattr(settings, "holistic_image_batch", 12)))


def _write_batch_size() -> int:
    return max(1, int(getattr(settings, "holistic_write_batch", 3)))


async def _chat_json(system: str, user: str, images: list[str], label: str) -> dict:
    last_error: Exception | None = None
    for attempt in range(2):
        try:
            result = await get_llm().chat_json(system, user, images=images or None)
            if isinstance(result, dict):
                if result.get("mock") and settings.llm_live_ready:
                    last_error = CurationError("真实模型返回了模拟结果")
                else:
                    return result
        except Exception as exc:  # noqa: BLE001
            last_error = exc
        if attempt == 0:
            await asyncio.sleep(1.5)
    raise CurationError(f"{label}失败：{type(last_error).__name__}: {last_error}")


def _align_source_text(raw: object, document_text: str, warnings: list[str], title: str) -> str:
    text = _clean_text(raw, 4000)
    if not text or not document_text:
        return ""
    if _norm_space(text) in _norm_space(document_text):
        return text
    best = ""
    best_ratio = 0.0
    for block in re.split(r"\n\s*\n+", document_text):
        block = block.strip()
        if len(block) < 8:
            continue
        ratio = SequenceMatcher(None, _norm_space(text), _norm_space(block)).ratio()
        if ratio > best_ratio:
            best_ratio = ratio
            best = block
    if best and best_ratio >= 0.72:
        _add_warning(warnings, f"「{title}」的原文引用已按文档段落对齐（相似度 {best_ratio:.0%}）。")
        return best
    _add_warning(warnings, f"「{title}」引用的原文没有在文档中找到，已清空该件的介绍素材，避免写入编造内容。")
    return ""


def _merge_entries(entries: list[dict], batch_numbers: set[int], batch_label: str) -> dict[str, dict]:
    merged: dict[str, dict] = {}
    used_numbers: dict[int, str] = {}
    for entry in entries:
        if not isinstance(entry, dict):
            continue
        title = _clean_text(entry.get("title"), 120) or _meaningful_name(entry.get("identified_name"))
        if not title:
            continue
        key = _norm_title(title)
        if not key:
            continue
        numbers: list[int] = []
        for value in entry.get("image_numbers") or []:
            try:
                number = int(value)
            except (TypeError, ValueError):
                continue
            if number not in batch_numbers:
                raise CurationError(f"{batch_label}返回了不属于本批的图片编号 {number}")
            if numbers.count(number):
                continue
            if number in used_numbers and used_numbers[number] != key:
                raise CurationError(f"图片 {number} 同时被归入两件展品：{used_numbers[number]} / {key}")
            used_numbers[number] = key
            numbers.append(number)
        existing = merged.get(key)
        if existing:
            existing["image_numbers"] = sorted(set(existing["image_numbers"]) | set(numbers))
            if not existing.get("source_text") and entry.get("source_text"):
                existing["source_text"] = entry.get("source_text")
            continue
        merged[key] = {
            "title": title,
            "identified_name": _meaningful_name(entry.get("identified_name")) or title,
            "category": _clean_text(entry.get("category"), 100),
            "source_text": _clean_text(entry.get("source_text"), 4000),
            "brief": _clean_text(entry.get("brief"), 500),
            "confidence": entry.get("confidence", 0),
            "search_queries": [
                _clean_text(item, 160)
                for item in (entry.get("search_queries") or [])
                if _clean_text(item, 160)
            ][:4],
            "image_numbers": numbers,
        }
    return merged


async def read_materials(
    exhibition: Exhibition,
    images: list[Asset],
    documents: list[Asset],
    models: list[Asset],
    progress: ProgressCallback,
    warnings: list[str],
) -> tuple[list[dict], dict, list[str]]:
    """Read every upload in one multimodal pass per image batch, then split exhibits."""
    document_text, failed_documents = _document_text(documents, warnings)
    if not images and not document_text and not models:
        detail = f"（{'、'.join(failed_documents)} 解析失败或没有可用文本）" if failed_documents else ""
        raise CurationError(f"没有可用于策展的图片、文档或 3D 模型{detail}，请先上传材料。")

    number_to_asset = {index + 1: asset for index, asset in enumerate(images)}
    batches: list[list[Asset]] = [
        images[index : index + _batch_size()] for index in range(0, len(images), _batch_size())
    ] or [[]]
    total = len(batches)
    merged: dict[str, dict] = {}
    notes: list[str] = []
    ignored: list[dict] = []

    for batch_index, batch in enumerate(batches, start=1):
        batch_numbers = {images.index(asset) + 1 for asset in batch}
        batch_payload = [
            {"number": images.index(asset) + 1, "filename": asset.original_name} for asset in batch
        ]
        user = build_holistic_read_user_prompt(
            document_text=document_text,
            batch_images=batch_payload,
            total_images=len(images),
            batch_index=batch_index,
            batch_count=total,
            theme=exhibition.theme or exhibition.title,
            allow_document_only=batch_index == 1,
            uploaded_models=[
                {"filename": asset.original_name} for asset in models[:12]
            ],
        )
        batch_label = f"第 {batch_index}/{total} 批材料通读"
        data = await _chat_json(
            HOLISTIC_READ_SYSTEM_PROMPT,
            user,
            [str(_image_path(asset)) for asset in batch if _image_path(asset).is_file()],
            batch_label,
        )
        entries = data.get("exhibits")
        if not isinstance(entries, list) or not entries:
            raise CurationError(f"{batch_label}没有返回任何展品")
        batch_merged = _merge_entries(entries, batch_numbers, batch_label)
        for key, entry in batch_merged.items():
            current = merged.get(key)
            if current:
                current["image_numbers"] = sorted(
                    set(current["image_numbers"]) | set(entry["image_numbers"])
                )
                if not current.get("source_text") and entry.get("source_text"):
                    current["source_text"] = entry["source_text"]
            else:
                merged[key] = entry
        for item in data.get("ignored") or []:
            if isinstance(item, dict):
                ignored.append(
                    {
                        "kind": _clean_text(item.get("kind"), 60),
                        "text": _clean_text(item.get("text"), 200),
                    }
                )
        for item in data.get("notes") or []:
            text = _clean_text(item, 300)
            if text and text not in notes:
                notes.append(text)
        await progress(
            10 + int(24 * batch_index / max(1, total)),
            "通读材料与划分展品",
            f"已读 {batch_index}/{total} 批 · 当前 {len(merged)} 件",
        )

    covered = {number for entry in merged.values() for number in entry["image_numbers"]}
    missing = sorted(set(number_to_asset) - covered)
    if missing:
        raise CurationError(f"有 {len(missing)} 张图片没有被分到任何展品：{missing}")

    specs: list[dict] = []
    for entry in merged.values():
        source_text = _align_source_text(
            entry.get("source_text"), document_text, warnings, entry["title"]
        )
        image_ids = [number_to_asset[number].id for number in sorted(entry["image_numbers"])]
        first_image = number_to_asset[entry["image_numbers"][0]] if entry["image_numbers"] else None
        document_refs = []
        for document in documents:
            doc_text = _clean_text((document.metadata_json or {}).get("extracted_text"), 200_000)
            if source_text and _norm_space(source_text) in _norm_space(doc_text):
                document_refs.append(
                    {
                        "asset_id": document.id,
                        "section_index": 0,
                        "title": "",
                        "body": source_text,
                    }
                )
                break
        specs.append(
            {
                "key": f"h-{uuid.uuid4().hex[:8]}",
                "title": entry["title"][:120],
                "identified_name": entry["identified_name"][:120],
                "category": entry["category"] or "其他",
                "image_asset_ids": image_ids,
                "document_refs": document_refs,
                "source_excerpt": (source_text or entry["brief"])[:1200],
                "user_text": source_text,
                "vision": {
                    "title": entry["title"][:120],
                    "identified_subject": entry["identified_name"][:120],
                    "subject_type": entry["category"] or "未知",
                    "category": entry["category"],
                    "confidence": entry["confidence"],
                    "visible_description": entry["brief"],
                    "text_in_image": "",
                    "candidates": [],
                    "search_queries": entry["search_queries"],
                },
                "identity": {},
                "research": {},
                "palette": palette_words(
                    (first_image.metadata_json or {}).get("dominant_rgb") if first_image else None
                ),
                "confidence": entry["confidence"],
                "brief": entry["brief"],
                "title_source": "holistic",
                "image_source_asset_id": image_ids[0] if image_ids else None,
            }
        )

    if not specs:
        raise CurationError("材料中没有识别出任何展品")
    read_summary = {
        "status": "live",
        "model": settings.deepseek_vision_model,
        "images": len(images),
        "documents": len(documents),
        "batches": total,
        "exhibit_count": len(specs),
        "ignored": ignored[:20],
        "notes": notes[:12],
    }
    return specs, read_summary, notes


async def research_specs(
    specs: list[dict],
    exhibition: Exhibition,
    progress: ProgressCallback,
    warnings: list[str],
) -> dict:
    """Search the web for every identified exhibit, then keep the evidence."""
    summary = {
        "enabled": bool(settings.web_search_ready),
        "attempted": 0,
        "researched": 0,
        "identified": 0,
        "sources": 0,
        "queries": [],
        "providers": settings.web_search_provider_list,
        "errors": [],
        "exhibits": [],
        "status": "skipped" if not settings.web_search_ready else "live",
        "model": settings.deepseek_text_model,
    }
    if not settings.web_search_ready:
        _add_warning(warnings, "联网检索未启用；本次展品身份仅依据图片与文档。")
        return summary

    semaphore = asyncio.Semaphore(settings.ai_workers)
    completed = 0

    async def run(spec: dict) -> None:
        nonlocal completed
        observation = dict(spec.get("vision") or {})
        observation["search_queries"] = list(observation.get("search_queries") or [])
        async with semaphore:
            try:
                result = await research_observation(
                    observation,
                    fallback_title=spec.get("title", ""),
                    theme=exhibition.theme or exhibition.title,
                    mode="personal",
                    allow_search=True,
                )
            except Exception as exc:  # noqa: BLE001
                summary["errors"].append(f"「{spec['title']}」联网失败（{type(exc).__name__}）")
                completed += 1
                return
        identity = result.get("identity") or {}
        research = result.get("research") or {}
        spec["identity"] = identity
        spec["research"] = research
        summary["attempted"] += 1
        if research.get("available"):
            summary["researched"] += 1
        summary["sources"] += len(research.get("results") or [])
        for query in research.get("queries") or []:
            if query not in summary["queries"]:
                summary["queries"].append(query)
        if result.get("error"):
            summary["errors"].append(f"「{spec['title']}」{result['error']}")
        if identity.get("identified"):
            summary["identified"] += 1
            summary["exhibits"].append(
                {
                    "title": spec["title"],
                    "name": identity.get("name_zh") or identity.get("name_en") or "",
                    "confidence": identity.get("confidence", 0),
                    "sources": len(research.get("results") or []),
                }
            )
        completed += 1
        await progress(
            35 + int(22 * completed / max(1, len(specs))),
            "联网查询展品背景",
            f"已查询 {completed}/{len(specs)} 件 · 识别出 {summary['identified']} 件",
        )

    await asyncio.gather(*(run(spec) for spec in specs))
    if summary["errors"]:
        for message in list(dict.fromkeys(summary["errors"]))[:6]:
            _add_warning(warnings, message)
    if not summary["researched"]:
        _add_warning(warnings, "联网检索没有返回可用资料；本次展签只使用图片与文档内容。")
    return summary


def _sanitize_citations(text: str, allowed: set[str]) -> tuple[str, list[str]]:
    cited: list[str] = []

    def replace(match: re.Match[str]) -> str:
        source_id = match.group(1).upper()
        if source_id in allowed:
            if source_id not in cited:
                cited.append(source_id)
            return f"[{source_id}]"
        return ""

    cleaned = re.sub(r"\[(S\d+)\]", replace, text or "")
    return cleaned.strip(), cited


async def write_overview(exhibition: Exhibition, specs: list[dict]) -> dict:
    """Write the exhibition-level title/summary/foreword in one chat-style call.

    Runs right after the full exhibit list exists, so the model sees every
    exhibit instead of only the first write batch.
    """
    overview = {
        "llm_used": False,
        "exhibition_title": "",
        "summary": "",
        "foreword": "",
    }
    payload = [
        {
            "title": spec.get("title", ""),
            "category": spec.get("category", ""),
            "brief": str(spec.get("brief") or "")[:200],
        }
        for spec in specs
    ]
    try:
        user = build_overview_write_user_prompt(
            theme=exhibition.theme or exhibition.title, exhibits=payload
        )
        data = await _chat_json(OVERVIEW_WRITE_SYSTEM_PROMPT, user, [], "展览简介撰写")
        overview["llm_used"] = True
        overview["exhibition_title"] = _clean_text(data.get("exhibition_title"), 180)
        overview["summary"] = _clean_text(data.get("summary"), 1200)
        overview["foreword"] = _clean_text(data.get("foreword"), 2400)
    except Exception as exc:  # noqa: BLE001
        overview["fallback"] = f"{type(exc).__name__}: {exc}"
    if not overview["exhibition_title"]:
        overview["exhibition_title"] = (
            exhibition.theme or exhibition.title or "未命名展览"
        ).strip()[:180]
    if not overview["summary"]:
        briefs = [item["brief"].strip() for item in payload if item["brief"].strip()]
        if briefs:
            overview["summary"] = _clean_text(
                f"本展览共 {len(specs)} 件展品：" + "；".join(briefs[:8]), 1200
            )
    return overview


async def write_labels(
    exhibition: Exhibition,
    specs: list[dict],
    progress: ProgressCallback,
    warnings: list[str],
) -> dict:
    """Polish per-exhibit detail text from the user's own words.

    The exhibition-level copy is written separately by ``write_overview``.
    When no exhibit carries user text there is nothing to polish, so no
    LLM call is made at all.
    """
    detail_summary = {"llm_used": False, "blank": 0, "user_text": 0}
    if not any(str(spec.get("user_text") or "").strip() for spec in specs):
        detail_summary["blank"] = len(specs)
        return detail_summary

    batches = [
        specs[index : index + _write_batch_size()]
        for index in range(0, len(specs), _write_batch_size())
    ]
    for batch_index, batch in enumerate(batches, start=1):
        if not any(str(spec.get("user_text") or "").strip() for spec in batch):
            detail_summary["blank"] += len(batch)
            continue
        payload = []
        for spec in batch:
            identity = spec.get("identity") or {}
            payload.append(
                {
                    "key": spec["key"],
                    "title": spec.get("title", ""),
                    "category": spec.get("category", ""),
                    "source_text": str(spec.get("user_text") or "")[:3000],
                    "identity": {
                        "identified": identity.get("identified", False),
                        "name": identity.get("name_zh")
                        or identity.get("name_en")
                        or identity.get("name_original")
                        or "",
                        "entity_type": identity.get("entity_type", ""),
                        "franchise": identity.get("franchise", ""),
                    },
                }
            )
        user = build_label_write_user_prompt(
            theme=exhibition.theme or exhibition.title,
            mode="personal",
            exhibits=payload,
        )
        label = f"第 {batch_index}/{len(batches)} 批文案撰写"
        data = await _chat_json(LABEL_WRITE_SYSTEM_PROMPT, user, [], label)
        items = {
            str(item.get("key")): item
            for item in (data.get("exhibits") or [])
            if isinstance(item, dict) and item.get("key")
        }
        for spec in batch:
            item = items.get(spec["key"]) or {}
            if not str(spec.get("user_text") or "").strip():
                spec["detail"] = ""
                spec["detail_source"] = "blank"
                detail_summary["blank"] += 1
            else:
                detail = _clean_text(item.get("detail"), 8000)
                spec["detail"] = detail
                spec["detail_source"] = "llm_user_text" if detail else "user_text"
                detail_summary["user_text"] += 1
            detail_summary["llm_used"] = True
        await progress(
            78 + int(14 * batch_index / max(1, len(batches))),
            "整理展品介绍",
            f"已完成 {batch_index}/{len(batches)} 批",
        )

    return detail_summary
