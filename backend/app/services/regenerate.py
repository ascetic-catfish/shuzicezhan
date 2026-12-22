from __future__ import annotations

import uuid
from datetime import datetime
from pathlib import Path

from sqlalchemy.orm import Session
from sqlalchemy.orm.attributes import set_committed_value

from ..core.config import UPLOAD_DIR, settings
from ..models import Asset, Exhibit, GenerationRecord, Source
from .ai.prompts import REWRITE_SYSTEM_PROMPT, build_rewrite_user_prompt
from .ai.registry import get_image_adapter, get_llm
from .ai.tripo import TripoClient, TripoUnavailableError
from .ai.triposr import TripoSRClient
from .curation_shared import (
    _attach_research_sources,
    _mock_text,
    _research_for_storage,
    compose_overview,
)
from .image_prompts import build_exhibit_image_prompt
from .model_generation import generate_model_for_exhibit, usable_model_source
from .research import identity_title, research_observation
from .storage import safe_unlink


async def regenerate_exhibit(db: Session, exhibit: Exhibit, scope: str) -> dict:
    exhibition = exhibit.exhibition
    messages: list[str] = []
    changed: list[str] = []
    text_status = "mock"

    if scope in {"text", "research", "all"}:
        metadata = dict(exhibit.original_metadata or {})
        vision = dict(metadata.get("vision") or {})
        identity = dict(metadata.get("identity") or {})
        research = dict(metadata.get("research") or {})
        need_research = (
            scope in {"research", "all"}
            or not identity
            or (scope == "text" and settings.web_search_ready and not research.get("available"))
        )
        if need_research and settings.llm_live_ready:
            try:
                observation = vision or {
                    "title": exhibit.title,
                    "identified_subject": exhibit.title,
                    "category": exhibit.category,
                    "visible_description": exhibit.user_description or exhibit.introduction,
                    "confidence": 0.35,
                    "search_queries": [],
                }
                research_result = await research_observation(
                    observation,
                    fallback_title=exhibit.title,
                    theme=exhibition.theme or exhibition.title,
                    mode="personal",
                    allow_search=settings.web_search_ready,
                )
                identity = research_result.get("identity") or {}
                research = research_result.get("research") or {}
                metadata["vision"] = observation
                metadata["identity"] = identity
                metadata["research"] = _research_for_storage(research)
                exhibit.original_metadata = metadata
                if identity.get("identified"):
                    exhibit.title = identity_title(identity, exhibit.title)[:180]
                    if identity.get("entity_type") and exhibit.category in {
                        "",
                        "其他",
                        "插画",
                        "角色插画",
                        "个人收藏",
                        "待核验",
                    }:
                        exhibit.category = str(identity["entity_type"])[:100]
                db.query(Source).filter(Source.exhibit_id == exhibit.id, Source.source_type == "web_search").delete(
                    synchronize_session=False
                )
                db.flush()
                spec = {
                    "identity": identity,
                    "research": research,
                    "vision": observation,
                    "title": exhibit.title,
                    "brief": str(metadata.get("brief") or ""),
                }
                _attach_research_sources(db, exhibition, exhibit, spec)
                identity_name = (
                    identity.get("name_zh")
                    or identity.get("name_en")
                    or identity.get("name_original")
                    or ""
                )
                exhibit.introduction = compose_overview(identity, spec)
                messages.append(
                    f"已联网检索 {len(research.get('results') or [])} 个来源，识别为"
                    f"「{identity_name or '未能确认'}」。"
                )
                changed.append("research")
            except Exception as exc:  # noqa: BLE001
                messages.append(f"联网调研失败（{type(exc).__name__}），沿用已有识别与资料。")

        text = None
        if settings.llm_live_ready:
            try:
                result = await get_llm().chat_json(
                    REWRITE_SYSTEM_PROMPT,
                    build_rewrite_user_prompt(
                        mode="personal",
                        theme=exhibition.theme or exhibition.title,
                        title=exhibit.title,
                        category=exhibit.category,
                        user_description=exhibit.user_description,
                        vision=vision,
                        identity=identity,
                        research=research,
                    ),
                )
                if isinstance(result, dict) and result.get("introduction"):
                    candidate_title = str(result.get("title") or "").strip()
                    if candidate_title and candidate_title not in {"未命名展品", "未知"}:
                        exhibit.title = candidate_title[:180]
                    exhibit.category = str(result.get("category") or exhibit.category)[:100]
                    exhibit.introduction = str(result["introduction"])
                    # The introduction may use reliable identity context, while the
                    # detailed field is always constrained to uploaded user text.
                    exhibit.detailed_description = str(exhibit.user_description or "").strip()
                    exhibit.historical_background = ""
                    text = "live"
                    text_status = "live"
            except Exception as exc:  # noqa: BLE001
                messages.append(f"大模型重写失败（{type(exc).__name__}），已使用本地模板。")
        if text is None:
            variant = _mock_text(
                exhibit.title,
                exhibit.category,
                exhibit.display_order + int(datetime.now().timestamp()) % 7 + 1,
                exhibition.theme,
                "重新编排的",
            )
            exhibit.introduction = variant["introduction"]
            # Introduction text is generated from the user supplied text only.
            exhibit.detailed_description = str(exhibit.user_description or "").strip()
            exhibit.historical_background = ""
            messages.append("展签已由本地策展模板重写。")
            text_status = "fallback" if settings.llm_live_ready else "mock"
        changed.append("text")

    cleanup_paths: list[Path] = []
    if scope in {"image", "all"}:
        previous = next((a for a in exhibit.assets if a.id == exhibit.cover_asset_id), None)
        if settings.image_live_ready:
            try:
                content, model = await get_image_adapter().generate(
                    build_exhibit_image_prompt(
                        theme=exhibition.theme or exhibition.title,
                        title=exhibit.title,
                        category=exhibit.category,
                        description=exhibit.user_description,
                        audience=exhibition.target_audience,
                        visual_style=exhibition.visual_style,
                        regenerate=True,
                    )
                )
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
                    attribution="火山方舟 Seedream 生成",
                    is_ai_generated=True,
                    generation_model=model,
                )
                db.add(asset)
                db.flush()
                exhibit.cover_asset_id = asset.id
                changed.append("image")
                if previous and previous.source_type in {"concept_placeholder", "ai_generated"}:
                    cleanup_paths.append(UPLOAD_DIR / Path(previous.relative_path).name)
                    db.delete(previous)
            except Exception as exc:  # noqa: BLE001
                messages.append(f"图片生成失败（{type(exc).__name__}），未生成素材；可稍后重试或改用联网搜索。")
        else:
            messages.append("未配置可用的 AI 图片服务，未生成图片；可上传图片或联网选择。")
        if "image" not in changed:
            messages.append("这次没有新增图片素材；展品继续使用已有素材，没有素材时显示「缺少图片」占位。")

    if scope in {"model", "all"}:
        source = db.get(Asset, exhibit.cover_asset_id) if exhibit.cover_asset_id else None
        is_triposr = settings.image_to_3d_provider_normalized == "triposr"
        if not settings.image_to_3d_ready:
            messages.append("尚未接入图生 3D 服务；展品继续以图片模式展示，不会伪造 3D 扫描结果。")
        elif not usable_model_source(source):
            messages.append("当前封面不是可推断的实物或馆藏图片，未调用图生 3D 服务；可先替换为有效图片。")
        else:
            previous_model = next((asset for asset in exhibit.assets if asset.id == exhibit.model_asset_id), None)
            try:
                if is_triposr:
                    client = TripoSRClient.from_settings()
                else:
                    client = TripoClient.from_settings()
                generated = await generate_model_for_exhibit(
                    db,
                    exhibit,
                    source,
                    client=client,
                    sort_order=len(exhibit.assets),
                )
                if previous_model and previous_model.id != generated.id and previous_model.source_type == "ai_reconstruction":
                    cleanup_paths.append(UPLOAD_DIR / Path(previous_model.relative_path).name)
                    db.delete(previous_model)
                changed.append("model")
                if is_triposr:
                    messages.append("已用当前封面图通过本机 TripoSR 完成推断，并关联新的 GLB 模型。")
                else:
                    messages.append("已用当前封面图通过 Tripo API 完成推断，并关联新的 GLB 模型。")
            except TripoUnavailableError as exc:
                messages.append(f"图生 3D 服务不可用（{exc}），展品继续使用图片展示。")
            except Exception as exc:  # noqa: BLE001
                messages.append(f"3D 重建失败（{type(exc).__name__}），展品继续使用图片展示。")

    provider = "local_mock"
    model_name = "deterministic-mock"
    if "model" in changed:
        if settings.image_to_3d_provider_normalized == "triposr":
            provider = "triposr_local"
            model_name = "TripoSR"
        else:
            provider = "tripo_api"
            model_name = settings.tripo_model_version
    elif text_status == "live":
        provider = "live"
        model_name = settings.deepseek_text_model
    elif "research" in changed:
        provider = "web_research"
        model_name = settings.deepseek_text_model
    elif text_status == "fallback":
        provider = "live_fallback"
    record = GenerationRecord(
        exhibition_id=exhibition.id,
        exhibit_id=exhibit.id,
        kind=f"regenerate_{scope}",
        provider=provider,
        model=model_name,
        prompt=exhibit.title,
        result_json={
            "changed": changed,
            "messages": messages,
            "text_status": text_status,
            "identity": (exhibit.original_metadata or {}).get("identity", {}),
            "research": _research_for_storage((exhibit.original_metadata or {}).get("research", {})),
        },
        status="succeeded_with_fallback" if text_status == "fallback" or (scope in {"model", "all"} and "model" not in changed) else "succeeded",
    )
    db.add(record)
    db.commit()
    cleanup_failed = [path.name for path in cleanup_paths if path.exists() and not safe_unlink(path)]
    if cleanup_failed:
        messages.append("部分旧生成文件暂被占用，未能清理；新的展品素材已保存。")
        record.result_json = {"changed": changed, "messages": messages, "text_status": text_status}
        db.commit()
    fresh_assets = (
        db.query(Asset)
        .filter(Asset.exhibit_id == exhibit.id)
        .order_by(Asset.sort_order, Asset.created_at)
        .all()
    )
    set_committed_value(exhibit, "assets", fresh_assets)
    return {"changed": changed, "messages": messages}
