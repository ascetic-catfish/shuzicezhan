from __future__ import annotations

import uuid
from pathlib import Path

from sqlalchemy.orm import Session

from ..core.config import UPLOAD_DIR, settings
from ..models import Asset, Exhibition, Exhibit, GenerationRecord
from .ai.registry import get_image_adapter
from .image_prompts import build_exhibit_image_prompt
from .image_search import download_image_candidate
from .image_search_candidates import (
    create_candidate_batch,
    get_candidate,
    mark_candidate_attached,
)
from .media_rules import is_displayable_image
from .staged_curation import _image_queries


def _next_sort_order(exhibit: Exhibit) -> int:
    return max([asset.sort_order for asset in exhibit.assets] or [0]) + 1


def _attach_cover(db: Session, exhibit: Exhibit, asset: Asset) -> None:
    current = db.get(Asset, exhibit.cover_asset_id) if exhibit.cover_asset_id else None
    if current is None or not is_displayable_image(current):
        exhibit.cover_asset_id = asset.id


def _image_queries_for(exhibit: Exhibit, exhibition: Exhibition) -> list[str]:
    metadata = dict(exhibit.original_metadata or {})
    spec = {
        "title": exhibit.title,
        "identity": metadata.get("identity") or {},
        "user_text": exhibit.user_description,
        "brief": exhibit.introduction,
        "vision": metadata.get("vision") or {},
        "source_excerpt": exhibit.introduction,
    }
    queries = _image_queries(spec, exhibition.theme or exhibition.title)
    if not queries:
        queries = [f"{exhibit.title} {exhibition.theme or ''}".strip()]
    return queries


def _existing_image_urls(exhibit: Exhibit) -> set[str]:
    urls: set[str] = set()
    for asset in exhibit.assets:
        if asset.asset_type != "image":
            continue
        if asset.source_url:
            urls.add(asset.source_url)
        metadata = asset.metadata_json or {}
        for key in ("image_origin_url", "image_page_url"):
            value = str(metadata.get(key) or "")
            if value:
                urls.add(value)
    return urls


async def generate_exhibit_image(
    db: Session,
    exhibition: Exhibition,
    exhibit: Exhibit,
) -> tuple[Asset, str]:
    """Append one AI image to an exhibit.

    There is no local poster fallback: if generation is unavailable the caller
    gets an error, the exhibit keeps no image, and the UI shows a white
    "缺少图片" placeholder instead of a fake material.
    """
    if not settings.image_live_ready:
        raise ValueError("未配置可用的 AI 图片服务，无法生成图片；请上传图片或联网搜索。")
    prompt = build_exhibit_image_prompt(
        theme=exhibition.theme or exhibition.title,
        title=exhibit.title,
        category=exhibit.category,
        description=exhibit.user_description or exhibit.detailed_description or exhibit.introduction,
        audience=exhibition.target_audience,
        visual_style=exhibition.visual_style,
        regenerate=bool(exhibit.assets),
    )
    try:
        content, model = await get_image_adapter().generate(prompt)
    except Exception as exc:  # noqa: BLE001
        raise ValueError(
            f"AI 图片生成失败（{type(exc).__name__}），未生成素材；可稍后重试或改用联网搜索。"
        ) from exc
    filename = f"seedream_{uuid.uuid4().hex}.jpg"
    path = UPLOAD_DIR / filename
    path.write_bytes(content)
    asset = Asset(
        exhibition_id=exhibition.id,
        exhibit_id=exhibit.id,
        asset_type="image",
        original_name=filename,
        stored_name=filename,
        relative_path=f"uploads/{filename}",
        mime_type="image/jpeg",
        size_bytes=len(content),
        source_type="ai_generated",
        license="AI 生成，仅作概念展示",
        attribution="火山方舟 Seedream 生成（非实物照片）",
        is_ai_generated=True,
        generation_model=model,
        metadata_json={"prompt": prompt, "generated_from_review": True},
        sort_order=_next_sort_order(exhibit),
    )
    db.add(asset)
    db.flush()
    _attach_cover(db, exhibit, asset)
    db.add(
        GenerationRecord(
            exhibition_id=exhibition.id,
            exhibit_id=exhibit.id,
            kind="exhibit_image",
            provider="ark_seedream",
            model=model,
            prompt=prompt[:4000],
            result_json={"asset_id": asset.id},
            status="succeeded",
        )
    )
    return asset, ""


async def search_exhibit_images(
    exhibition: Exhibition,
    exhibit: Exhibit,
    *,
    batch: int = 0,
    batch_size: int = 9,
) -> dict:
    """Return a batch of candidate images without attaching anything.

    The user explicitly picks which candidates enter the asset store, so an
    unrelated search hit can no longer be silently attached to an exhibit.
    """
    if not settings.image_search_ready:
        raise ValueError("联网图片检索未启用")
    queries = _image_queries_for(exhibit, exhibition)
    return await create_candidate_batch(
        exhibition_id=exhibition.id,
        exhibit_id=exhibit.id,
        queries=queries,
        batch=max(0, int(batch)),
        batch_size=batch_size,
        exclude_urls=_existing_image_urls(exhibit),
    )


async def attach_search_image(
    db: Session,
    exhibition: Exhibition,
    exhibit: Exhibit,
    session_id: str,
    candidate_id: str,
) -> Asset:
    """Download and attach exactly one user-picked search candidate."""
    candidate = get_candidate(session_id, exhibit.id, candidate_id)
    filename, path, image_metadata = await download_image_candidate(candidate)
    asset = Asset(
        exhibition_id=exhibition.id,
        exhibit_id=exhibit.id,
        asset_type="image",
        original_name=Path(filename).name,
        stored_name=filename,
        relative_path=f"uploads/{filename}",
        mime_type="image/jpeg",
        size_bytes=path.stat().st_size,
        source_type="web_image_search",
        source_url=str(candidate.get("page_url") or "")[:900],
        institution=str(candidate.get("site") or "")[:180],
        license="网页公开图片，版权归原作者或发布者；仅作策展参考，不视为馆藏授权",
        attribution=(
            "网络检索配图（非实物照片） · "
            + (str(candidate.get("title") or "") or str(candidate.get("query") or "联网检索"))
        )[:300],
        metadata_json={
            "web_reference": True,
            "search_query": candidate.get("query", ""),
            **image_metadata,
        },
        sort_order=_next_sort_order(exhibit),
    )
    db.add(asset)
    db.flush()
    _attach_cover(db, exhibit, asset)
    mark_candidate_attached(session_id, exhibit.id, candidate_id, asset.id)
    return asset
