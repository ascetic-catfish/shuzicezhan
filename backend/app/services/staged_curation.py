from __future__ import annotations

import asyncio
import re
import uuid
from pathlib import Path
from typing import Awaitable, Callable

from sqlalchemy.orm import Session

from ..core.config import UPLOAD_DIR, settings
from ..database import utcnow
from ..models import (
    Asset,
    # Evidence is legacy-only: the table is no longer written, but old rows must
    # still be purged when an exhibition is re-analysed.
    Evidence,
    Exhibition,
    ExhibitionSection,
    Exhibit,
    GenerationRecord,
    Source,
    Task,
)
from .ai.registry import get_image_adapter
from .curation_shared import (
    _add_warning,
    _attach_research_sources,
    _research_for_storage,
    compose_overview,
    palette_words,
)
from .holistic_curation import read_materials, research_specs, write_labels, write_overview
from .image_prompts import build_exhibit_image_prompt
from .media_rules import displayable_summary, ensure_displayable_cover
from .research import identity_title


ProgressCallback = Callable[[int, str, str], Awaitable[None]]


_GENERIC_NAMES = {
    "",
    "未知",
    "无法判断",
    "一个人",
    "一个人物",
    "人物",
    "角色",
    "插画",
    "图片",
    "物品",
    "展品",
    "作品",
    "unknown",
    "unidentified",
    "n/a",
}

_GENERIC_CATEGORIES = {
    "",
    "其他",
    "插画",
    "角色插画",
    "图片",
    "个人收藏",
    "待核验",
    "未分类",
    "角色",
    "虚拟角色",
    "动漫角色",
    "二次元角色",
    "人物",
}

_PLACEHOLDER_TITLE_RE = re.compile(r"^(?:待补充展品|展品|条目|收藏)\s*[·_\-]?\s*\d*$")


def _meaningful_name(value: object) -> str:
    text = re.sub(r"\s+", " ", str(value or "")).strip()
    if text.lower() in _GENERIC_NAMES or len(text) < 2:
        return ""
    return text


def _clamp(value: object, default: float = 0.0) -> float:
    try:
        number = float(value)
    except (TypeError, ValueError):
        return default
    return round(max(0.0, min(1.0, number)), 3)


def _apply_identity(spec: dict) -> None:
    identity = spec.get("identity") or {}
    if not identity.get("identified"):
        return
    if spec.get("title_source") in {"filename", "vision", "unknown", ""}:
        spec["title"] = identity_title(identity, spec.get("title", ""))[:120]
        spec["title_source"] = "web_identity"
    if identity.get("entity_type") and str(spec.get("category") or "") in _GENERIC_CATEGORIES:
        spec["category"] = str(identity["entity_type"])[:100]


def _image_queries(spec: dict, theme: str) -> list[str]:
    identity = spec.get("identity") or {}
    queries: list[str] = []
    names = [
        _meaningful_name(identity.get("name_zh")),
        _meaningful_name(identity.get("name_en")),
        _meaningful_name(identity.get("name_original")),
    ]
    name = next((item for item in names if item), "")
    franchise = _meaningful_name(identity.get("franchise"))
    entity = _meaningful_name(identity.get("entity_type"))
    if name:
        contexts = [franchise, entity]
        suffix = next((item for item in contexts if item and item not in name), "")
        queries.append(f"{name} {suffix}".strip())
        queries.append(f"{name} {'官方 形象' if '角色' in entity or '虚拟' in entity or 'ip' in entity.lower() else '实物 照片'}".strip())
    else:
        title = _meaningful_name(spec.get("title"))
        if title and not _PLACEHOLDER_TITLE_RE.match(title) and title not in {"未命名展品"}:
            description = " ".join(
                str(value or "")
                for value in (spec.get("user_text"), spec.get("source_excerpt"), spec.get("brief"))
            )
            color = next(
                (item for item in ("银色", "黑色", "白色", "红色", "蓝色", "绿色", "金色", "木色", "青铜色", "灰色", "粉色") if item in description),
                "",
            )
            category = str(spec.get("category") or "").strip()
            category_hint = "" if category in _GENERIC_CATEGORIES else category
            queries.append(" ".join(part for part in (title, color, category_hint, "实物") if part).strip())
            queries.append(f"{title} 照片".strip())
    unique: list[str] = []
    for query in queries:
        value = " ".join(query.split())[:120]
        if value and value not in unique:
            unique.append(value)
    return unique[:2]


def _image_description(spec: dict) -> str:
    identity = spec.get("identity") or {}
    for value in (
        identity.get("visual_reading"),
        spec.get("brief"),
        (spec.get("vision") or {}).get("visible_description"),
        spec.get("user_text"),
        spec.get("source_excerpt"),
    ):
        text = str(value or "").strip()
        if text:
            return text[:1200]
    return "资料未提供更多外观细节；仅依据展品名称表现其典型、可信的独立形态"


async def _ensure_images(
    db: Session,
    exhibition: Exhibition,
    specs: list[dict],
    warnings: list[str],
    progress: ProgressCallback,
) -> dict:
    summary = {
        "user": 0,
        "ai": 0,
        "missing": 0,
        # Legacy keys kept so older generation_notes stay readable.
        "web": 0,
        "placeholder": 0,
        "search_attempted": 0,
        "search_failed": 0,
        "errors": [],
    }
    budget = [0]
    budget_lock = asyncio.Lock()
    needs_enrichment = [spec for spec in specs if not spec.get("image_asset_ids")]
    summary["user"] = len(specs) - len(needs_enrichment)
    if not needs_enrichment:
        return summary

    semaphore = asyncio.Semaphore(max(1, min(3, settings.ai_workers)))
    completed = 0

    async def enrich(spec: dict) -> None:
        nonlocal completed
        async with semaphore:
            spec["enriched_asset_id"] = None

            async with budget_lock:
                can_generate = (
                    settings.image_live_ready
                    and budget[0] < max(1, int(settings.staged_image_limit))
                )
                if can_generate:
                    budget[0] += 1
            if can_generate:
                prompt = build_exhibit_image_prompt(
                    theme=exhibition.theme or exhibition.title,
                    title=spec.get("title", ""),
                    category=spec.get("category", ""),
                    description=_image_description(spec),
                    audience=exhibition.target_audience,
                    visual_style=exhibition.visual_style,
                )
                try:
                    content, model = await get_image_adapter().generate(prompt)
                    filename = f"seedream_{uuid.uuid4().hex}.jpg"
                    path = UPLOAD_DIR / filename
                    path.write_bytes(content)
                    asset = Asset(
                        exhibition_id=exhibition.id,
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
                        metadata_json={"flow_version": "staged_v2", "prompt": prompt},
                    )
                    db.add(asset)
                    db.flush()
                    spec["enriched_asset_id"] = asset.id
                    spec["image_asset_ids"] = [asset.id]
                    summary["ai"] += 1
                    return
                except Exception as exc:  # noqa: BLE001
                    summary["errors"].append(f"「{spec['title']}」AI 图片生成失败（{type(exc).__name__}）")
            elif not settings.image_live_ready:
                summary["errors"].append(
                    f"「{spec['title']}」未配置可用的 AI 图片服务，暂不生成图片。"
                )

            # No image is attached on purpose. The review page renders a pure
            # white "缺少图片" placeholder, and the publish gate keeps the hall
            # closed until a real image or a 3D model is added.
            summary["missing"] += 1
            summary["placeholder"] += 1

        completed += 1
        await progress(
            60 + int(14 * completed / max(1, len(needs_enrichment))),
            "为展品补齐图片",
            f"已处理 {completed}/{len(needs_enrichment)} 件缺少图片的展品",
        )

    await asyncio.gather(*(enrich(spec) for spec in needs_enrichment))
    if summary["errors"]:
        for message in list(dict.fromkeys(summary["errors"]))[:5]:
            _add_warning(warnings, message)
    if summary["missing"]:
        _add_warning(
            warnings,
            f"有 {summary['missing']} 件展品暂时没有可展示素材，已先显示「缺少图片」占位；"
            "请在校对页上传图片、让 AI 生成、联网选择图片，或补充 3D 模型。",
        )
    return summary


def _cleanup_previous_analysis(db: Session, exhibition: Exhibition) -> int:
    old_exhibits = db.query(Exhibit).filter(Exhibit.exhibition_id == exhibition.id).all()
    old_ids = [item.id for item in old_exhibits]
    # Only generated files produced by this staged pipeline are removed. User
    # user uploads and historical assets are kept.
    generated = db.query(Asset).filter(
        Asset.exhibition_id == exhibition.id,
        Asset.source_type.in_(["web_image_search", "ai_generated", "concept_placeholder"]),
    ).all()
    removed = 0
    for asset in generated:
        metadata = asset.metadata_json or {}
        if metadata.get("flow_version") == "staged_v2":
            path = UPLOAD_DIR / Path(asset.relative_path).name
            try:
                path.unlink(missing_ok=True)
            except OSError:
                pass
            db.delete(asset)
            removed += 1
    db.query(ExhibitionSection).filter(ExhibitionSection.exhibition_id == exhibition.id).delete(synchronize_session=False)
    db.query(Source).filter(Source.exhibition_id == exhibition.id).delete(synchronize_session=False)
    if old_ids:
        db.query(Evidence).filter(Evidence.exhibit_id.in_(old_ids)).delete(synchronize_session=False)
        db.query(Exhibit).filter(Exhibit.id.in_(old_ids)).delete(synchronize_session=False)
    db.flush()
    for asset in db.query(Asset).filter(Asset.exhibition_id == exhibition.id).all():
        asset.exhibit_id = None
    db.flush()
    return removed


def _attach_user_material_sources(
    db: Session,
    exhibition: Exhibition,
    exhibit: Exhibit,
    spec: dict,
    images: list[Asset],
    documents: list[Asset],
) -> Source | None:
    primary: Source | None = None
    for asset in documents:
        source = Source(
            exhibition_id=exhibition.id,
            exhibit_id=exhibit.id,
            title=f"{asset.original_name} · {spec['title']}"[:255],
            url="",
            institution="用户上传文字资料",
            source_type="user_upload",
            excerpt=str(spec.get("user_text") or "")[:1600],
            reliability="unverified",
        )
        db.add(source)
        db.flush()
        if primary is None:
            primary = source
    if images:
        asset = images[0]
        source = Source(
            exhibition_id=exhibition.id,
            exhibit_id=exhibit.id,
            title=asset.original_name[:255],
            url="",
            institution="用户上传图片",
            source_type="user_upload",
            excerpt=str((spec.get("vision") or {}).get("visible_description") or spec.get("source_excerpt") or "")[:1600],
            reliability="unverified",
        )
        db.add(source)
        db.flush()
        if primary is None:
            primary = source
    return primary


def _assign_models(
    db: Session,
    exhibition: Exhibition,
    exhibits: list[Exhibit],
    warnings: list[str],
) -> None:
    models = (
        db.query(Asset)
        .filter(Asset.exhibition_id == exhibition.id, Asset.asset_type == "model")
        .order_by(Asset.sort_order, Asset.created_at)
        .all()
    )
    uploaded = [asset for asset in models if asset.source_type != "ai_reconstruction"]
    used = 0
    for exhibit in exhibits:
        if exhibit.model_asset_id:
            continue
        if used >= len(uploaded):
            break
        asset = uploaded[used]
        asset.exhibit_id = exhibit.id
        exhibit.model_asset_id = asset.id
        used += 1
    if uploaded and used < len(uploaded):
        _add_warning(
            warnings,
            f"有 {len(uploaded) - used} 个 3D 模型没有对应展品，仍保留在素材库中。",
        )


async def analyze_exhibition(db: Session, exhibition_id: str, task: Task | None, progress: ProgressCallback) -> dict:
    exhibition = db.get(Exhibition, exhibition_id)
    if not exhibition:
        raise ValueError("展览不存在")

    await progress(5, "读取素材", "正在整理上传的图片与文字资料")
    assets = db.query(Asset).filter(Asset.exhibition_id == exhibition_id).all()
    images = [a for a in assets if a.asset_type == "image" and a.source_type == "user_upload"]
    documents = [a for a in assets if a.asset_type == "document"]
    models = [a for a in assets if a.asset_type == "model"]
    notes = dict(exhibition.generation_notes or {})
    warnings: list[str] = [
        f"上传失败：「{item.get('file', '未知文件')}」{item.get('error', '未知错误')}；该文件未参与策展。"
        for item in (notes.get("upload_errors") or [])
        if isinstance(item, dict)
    ]
    if not images and not documents:
        _add_warning(warnings, "没有成功入库的图片或文字资料，无法开始策展。")

    await progress(10, "通读材料", f"正在通读 {len(images)} 张图片与 {len(documents)} 份文档")
    specs, read_summary, read_notes = await read_materials(
        exhibition, images, documents, models, progress, warnings
    )
    for note in read_notes:
        if any(keyword in note for keyword in ("缺失", "未核实", "不确定", "无法", "失败", "建议")):
            _add_warning(warnings, f"展品识别提示：{note}")
    await progress(35, "展品划分完成", f"共识别出 {len(specs)} 件展品，开始撰写展览简介")
    overview_summary = await write_overview(exhibition, specs)

    await progress(38, "展品划分完成", f"共识别出 {len(specs)} 件展品，开始联网查询背景")

    research_summary = await research_specs(specs, exhibition, progress, warnings)
    for spec in specs:
        _apply_identity(spec)

    await progress(58, "整理旧草稿", "正在清理上一次未完成的识别结果")
    _cleanup_previous_analysis(db, exhibition)

    await progress(60, "检查展品图片", "缺少图片的展品将先显示「缺少图片」占位")
    image_summary = await _ensure_images(db, exhibition, specs, warnings, progress)

    await progress(78, "整理展品介绍", "正在整理每件展品的介绍文字")
    detail_summary = await write_labels(exhibition, specs, progress, warnings)

    await progress(94, "保存展品与素材", "正在关联图片、文字与来源")

    document_usage: dict[str, int] = {}
    for spec in specs:
        for ref in spec.get("document_refs") or []:
            document_usage[ref["asset_id"]] = document_usage.get(ref["asset_id"], 0) + 1

    created: list[Exhibit] = []
    for index, spec in enumerate(specs):
        identity = spec.get("identity") or {}
        research = spec.get("research") or {}
        image_ids = list(dict.fromkeys(spec.get("image_asset_ids") or []))
        document_refs = spec.get("document_refs") or []
        overview = compose_overview(identity, spec)
        metadata = {
            "flow_version": "staged_v2",
            "material_map": {
                "images": image_ids,
                "documents": [
                    {
                        "asset_id": ref["asset_id"],
                        "section_index": ref["section_index"],
                        "title": ref.get("title", ""),
                    }
                    for ref in document_refs
                ],
            },
            "has_user_text": bool(str(spec.get("user_text") or "").strip()),
            "detail_source": spec.get("detail_source", "blank"),
            "overview_source": "identity" if identity.get("summary") else "visual",
            "vision": spec.get("vision") or {},
            "identity": identity,
            "research": _research_for_storage(research),
            "brief": str(spec.get("brief") or "")[:1000],
        }
        exhibit = Exhibit(
            exhibition_id=exhibition.id,
            title=str(spec.get("title") or "未命名展品")[:180],
            category=str(spec.get("category") or "其他")[:100],
            user_description=str(spec.get("user_text") or "")[:8000],
            original_metadata=metadata,
            verified_metadata={},
            introduction=overview,
            detailed_description=str(spec.get("detail") or ""),
            historical_background="",
            display_order=index,
            status="ready",
        )
        db.add(exhibit)
        db.flush()
        created.append(exhibit)

        # Attach user and generated images. The first image is the cover
        # cover; the 3D hall always prefers a model when one exists.
        attached_images: list[Asset] = []
        for position, asset_id in enumerate(image_ids):
            asset = db.get(Asset, asset_id)
            if not asset or asset.exhibition_id != exhibition.id:
                continue
            asset.exhibit_id = exhibit.id
            asset.sort_order = position
            attached_images.append(asset)
        if attached_images:
            exhibit.cover_asset_id = attached_images[0].id
        else:
            # Defensive fallback: if enrichment failed entirely, use any image
            # already created for this exhibit.
            fallback = (
                db.query(Asset)
                .filter(Asset.exhibition_id == exhibition.id, Asset.exhibit_id == exhibit.id, Asset.asset_type == "image")
                .order_by(Asset.sort_order)
                .first()
            )
            if fallback:
                exhibit.cover_asset_id = fallback.id

        referenced_documents: list[Asset] = []
        for ref in document_refs:
            document = db.get(Asset, ref["asset_id"])
            if not document or document.exhibition_id != exhibition.id or document.asset_type != "document":
                continue
            if document not in referenced_documents:
                referenced_documents.append(document)
            if document_usage.get(ref["asset_id"], 0) != 1:
                continue
            document.exhibit_id = exhibit.id
        _attach_user_material_sources(
            db,
            exhibition,
            exhibit,
            spec,
            [asset for asset in attached_images if asset.source_type == "user_upload"],
            referenced_documents,
        )
        # Only identified subjects get a web-source block. For an unidentified
        # personal object, search results are unrelated pages and must not be
        # stored as that exhibit's sources. Sources stay in the database for
        # provenance and the "部分背景来自公开网页资料" footnote; no evidence
        # table is written any more.
        if identity.get("identified") or identity.get("key_facts"):
            _attach_research_sources(db, exhibition, exhibit, spec)

    _assign_models(db, exhibition, created, warnings)

    title = str(overview_summary.get("exhibition_title") or "").strip()
    requested_title = (exhibition.title or "").strip()
    if requested_title not in {"", "未命名展览"}:
        title = requested_title
    if not title:
        title = (exhibition.theme or "未命名展览").strip()
    summary = str(overview_summary.get("summary") or "").strip()
    foreword = str(overview_summary.get("foreword") or "").strip()
    first_cover = next((item.cover_asset_id for item in created if item.cover_asset_id), None)
    text_status = "live"
    image_count = db.query(Asset).filter(Asset.exhibition_id == exhibition.id, Asset.asset_type == "image").count()

    exhibition.title = title[:180]
    exhibition.summary = summary[:1600]
    exhibition.curatorial_statement = foreword[:3000]
    exhibition.cover_asset_id = first_cover
    exhibition.status = "review_ready"
    exhibition.target_exhibit_count = len(created)
    exhibition.ai_mode = "live"
    exhibition.generation_notes = {
        "flow_version": "staged_v2",
        "flow_stage": "review",
        "warnings": warnings,
        "target_mode": "auto",
        "target_exhibit_count": len(created),
        "generated_exhibit_count": len(created),
        "partial": False,
        "missing_material_count": 0,
        "upload_errors": list(notes.get("upload_errors") or []),
        "analysis": {
            "status": "succeeded",
            "inventory": "holistic",
            "exhibit_count": len(created),
            "image_count": image_count,
            "detail_blank": detail_summary.get("blank", 0),
            "detail_from_user_text": detail_summary.get("user_text", 0),
            "finished_at": utcnow().isoformat() + "Z",
        },
        "text_status": text_status,
        "overview": overview_summary,
        "detail": detail_summary,
        "vision": read_summary,
        "research": {
            **research_summary,
            "status": "live" if research_summary.get("researched") else "failed",
            "model": settings.deepseek_text_model,
        },
        "image_enrichment": {
            **image_summary,
            "status": "live" if (image_summary.get("web") or image_summary.get("ai")) else "none",
            "search_enabled": settings.image_search_ready,
        },
        "ai": {
            "llm": settings.deepseek_text_model if settings.llm_live_ready else "local-mock",
            "image": settings.ark_image_model if settings.image_live_ready else "concept-placeholder",
            "tripo": settings.tripo_model_version if settings.tripo_ready else "",
        },
    }
    exhibition.updated_at = utcnow()
    db.add(
        GenerationRecord(
            exhibition_id=exhibition.id,
            kind="staged_analysis",
            provider="deepseek",
            model=settings.deepseek_text_model,
            prompt=f"theme={exhibition.theme}; images={len(images)}; documents={len(documents)}",
            result_json={
                "exhibit_count": len(created),
                "inventory": "holistic",
                "image_enrichment": image_summary,
                "overview": overview_summary,
                "detail": detail_summary,
                "warnings": warnings,
            },
            status="succeeded",
        )
    )
    db.commit()
    await progress(96, "整理展品列表", "已保存展品、图片、文字和来源")

    return {
        "flow_stage": "review",
        "exhibit_count": len(created),
        "image_count": image_count,
        "inventory": "holistic",
        "text_status": text_status,
        "image_enrichment": image_summary,
        "detail_blank": detail_summary.get("blank", 0),
        "warnings": warnings,
    }


def publish_exhibition(db: Session, exhibition: Exhibition, room_style: str) -> dict:
    exhibits = (
        db.query(Exhibit)
        .filter(Exhibit.exhibition_id == exhibition.id)
        .order_by(Exhibit.display_order)
        .all()
    )
    if not exhibits:
        raise ValueError("展览还没有展品，无法生成")
    missing = []
    for exhibit in exhibits:
        if not displayable_summary(exhibit)["ok"]:
            missing.append(exhibit.title)
            continue
        ensure_displayable_cover(exhibit)
    if missing:
        raise ValueError(
            f"以下展品还没有可展示素材：{'、'.join(missing[:5])}。"
            "每件展品至少一项可展示素材（图片或可读取的 3D 模型）。"
        )

    notes = dict(exhibition.generation_notes or {})
    plan = notes.get("curation_plan")
    if isinstance(plan, dict) and str(plan.get("venue") or "").strip():
        aliases = {"minimal": "modern"}
        plan_venue = aliases.get(str(plan["venue"]).strip(), str(plan["venue"]).strip())
        target_venue = aliases.get(str(room_style).strip(), str(room_style).strip())
        if plan_venue != target_venue:
            raise ValueError(
                f"策展方案对应场馆「{plan_venue}」，与当前选择的「{target_venue}」不一致；"
                "请先回到选馆步骤重新生成策展方案，避免套用旧场馆坐标。"
            )
    notes["flow_version"] = "staged_v2"
    notes["flow_stage"] = "published"
    notes["published_at"] = utcnow().isoformat() + "Z"
    notes["hall"] = room_style
    exhibition.generation_notes = notes
    exhibition.room_style = room_style
    exhibition.visual_style = room_style
    exhibition.status = "published"
    exhibition.cover_asset_id = next((item.cover_asset_id for item in exhibits if item.cover_asset_id), exhibition.cover_asset_id)
    exhibition.updated_at = utcnow()
    db.add(
        GenerationRecord(
            exhibition_id=exhibition.id,
            kind="staged_publish",
            provider="local_layout",
            model="deterministic-layout",
            prompt=f"hall={room_style}; exhibits={len(exhibits)}",
            result_json={"room_style": room_style, "exhibit_count": len(exhibits)},
            status="succeeded",
        )
    )
    db.commit()
    return {"exhibit_count": len(exhibits), "room_style": room_style}
