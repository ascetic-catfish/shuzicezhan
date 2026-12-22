from __future__ import annotations

import asyncio
from pathlib import Path

from sqlalchemy.orm import Session

from ..core.config import UPLOAD_DIR, settings
from ..models import Asset, Exhibit
from .ai.tripo import TripoClient
from .ai.triposr import TripoSRClient


GENERATABLE_IMAGE_SOURCES = {"user_upload", "museum_api", "ai_generated", "web_image_search"}
_inference_lock = asyncio.Lock()


def usable_model_source(asset: Asset | None) -> bool:
    if not asset or asset.asset_type != "image":
        return False
    if asset.source_type not in GENERATABLE_IMAGE_SOURCES:
        return False
    metadata = asset.metadata_json or {}
    if metadata.get("concept_placeholder"):
        return False
    path = (UPLOAD_DIR / Path(asset.relative_path).name).resolve()
    return path.parent == UPLOAD_DIR.resolve() and path.is_file()


def reusable_generated_model(db: Session, exhibition_id: str, source_asset_id: str) -> Asset | None:
    candidates = (
        db.query(Asset)
        .filter(
            Asset.exhibition_id == exhibition_id,
            Asset.asset_type == "model",
            Asset.source_type == "ai_reconstruction",
        )
        .order_by(Asset.created_at.desc())
        .all()
    )
    for asset in candidates:
        metadata = asset.metadata_json or {}
        path = (UPLOAD_DIR / Path(asset.relative_path).name).resolve()
        if (
            metadata.get("source_asset_id") == source_asset_id
            and path.parent == UPLOAD_DIR.resolve()
            and path.is_file()
        ):
            return asset
    return None


async def generate_model_for_exhibit(
    db: Session,
    exhibit: Exhibit,
    source_asset: Asset,
    *,
    client: TripoClient | None = None,
    sort_order: int = 0,
) -> Asset:
    if not usable_model_source(source_asset):
        raise ValueError("封面图片不适合进行 3D 推断")
    source_path = (UPLOAD_DIR / Path(source_asset.relative_path).name).resolve()
    service = client or TripoClient.from_settings()
    async with _inference_lock:
        stored_name, path, metadata = await service.generate(
            source_path,
            source_asset_id=source_asset.id,
            source_original_name=source_asset.original_name,
            exhibit_title=exhibit.title,
        )
    asset = Asset(
        exhibition_id=exhibit.exhibition_id,
        exhibit_id=exhibit.id,
        asset_type="model",
        original_name=metadata["original_name"],
        stored_name=stored_name,
        relative_path=f"uploads/{stored_name}",
        mime_type="model/gltf-binary",
        size_bytes=int(metadata["size_bytes"]),
        source_type="ai_reconstruction",
        license=metadata.get("license") or "生成物使用权以生成服务条款为准；发布与再分发前请复核",
        attribution=metadata.get("attribution") or "AI 单图推断生成；非实物扫描，比例和不可见结构可能存在误差",
        is_ai_generated=False,
        is_ai_reconstruction=True,
        generation_model=metadata.get("model_id") or settings.tripo_model_version,
        metadata_json=metadata,
        sort_order=sort_order,
    )
    db.add(asset)
    db.flush()
    exhibit.model_asset_id = asset.id
    db.flush()
    return asset


async def image_to_3d_status() -> dict:
    """Provider-aware status block for /api/providers/status.

    The frontend enables the "生成 3D 模型" button when `configured` is true
    and shows liveness via `online`, so both shapes stay identical across
    the Tripo API and the self-hosted TripoSR service.
    """
    if settings.image_to_3d_provider_normalized == "triposr":
        if not settings.triposr_endpoint:
            return {
                "configured": False,
                "online": False,
                "provider": "TripoSR 自部署服务",
                "model": "TripoSR",
                "version": "",
                "message": "尚未配置 TRIPOSR_ENDPOINT；图生 3D 按钮保持禁用，展品继续使用图片或上传模型展示。",
            }
        try:
            probe = await TripoSRClient.from_settings().probe()
        except Exception as exc:  # noqa: BLE001
            return {
                "configured": True,
                "online": False,
                "provider": "TripoSR 自部署服务",
                "model": "TripoSR",
                "version": "",
                "message": (
                    f"TripoSR 服务已配置但当前不可达（{type(exc).__name__}）；"
                    "请在本机运行 scripts/triposr_service/start.bat 后再试。"
                ),
            }
        if not probe.get("ready"):
            return {
                "configured": True,
                "online": True,
                "provider": "TripoSR 自部署服务",
                "model": "TripoSR",
                "version": "",
                "message": "TripoSR 服务已连通，模型正在加载；加载完成后即可从展品封面图生成 GLB。",
            }
        device = probe.get("device") or "cpu"
        return {
            "configured": True,
            "online": True,
            "provider": "TripoSR 自部署服务",
            "model": "TripoSR",
            "version": "",
            "message": (
                f"TripoSR 本地服务已接入（{device}）；可从展品封面图生成顶点色 GLB，"
                "展品详情页的图生 3D 按钮已可用。"
            ),
        }

    if not settings.tripo_ready:
        return {
            "configured": False,
            "online": False,
            "provider": "Tripo 官方 API",
            "model": settings.tripo_model_version,
            "version": "",
            "message": "尚未在 .env 填入 TRIPO_API_KEY；图生 3D 按钮保持禁用，展品继续使用图片或上传模型展示。",
        }
    try:
        probe = await TripoClient.from_settings().probe()
        balance = probe.get("balance")
        balance_text = f"，剩余额度 {balance}" if balance is not None else ""
        return {
            "configured": True,
            "online": True,
            "provider": "Tripo 官方 API",
            "model": settings.tripo_model_version,
            "version": "",
            "balance": balance,
            "message": (
                f"Tripo API 已接入{balance_text}；可从展品封面图生成带贴图的 GLB，"
                f"模型版本 {settings.tripo_model_version}。"
            ),
        }
    except Exception as exc:  # noqa: BLE001
        return {
            "configured": True,
            "online": False,
            "provider": "Tripo 官方 API",
            "model": settings.tripo_model_version,
            "version": "",
            "message": f"已配置 TRIPO_API_KEY，但 API 当前不可用（{type(exc).__name__}）；展览仍会回退到图片展示。",
        }


# Backwards-compatible alias used by older call sites.
async def tripo_status() -> dict:
    return await image_to_3d_status()
