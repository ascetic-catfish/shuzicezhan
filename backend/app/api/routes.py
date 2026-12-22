from __future__ import annotations

import base64
import json
import logging
import shutil
import uuid
from datetime import datetime
from pathlib import Path

from fastapi import APIRouter, Body, Depends, File, Form, HTTPException, UploadFile
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import func
from sqlalchemy.orm import Session
from sqlalchemy.orm.attributes import flag_modified

from ..core.config import BACKUP_DIR, settings
from ..core.security import (
    create_access_token,
    decode_access_token,
    hash_password,
    password_ok,
    verify_password,
)
from ..database import get_db, utcnow
from ..models import (
    Asset,
    Exhibition,
    ExhibitionSection,
    Exhibit,
    GenerationRecord,
    RoomTemplate,
    Source,
    Task,
    User,
)
from ..schemas import (
    ExhibitCreate,
    ExhibitUpdate,
    ExhibitionCreate,
    ExhibitionUpdate,
    ImageAttachRequest,
    ImageSearchRequest,
    ImportPayload,
    LoginIn,
    ModelGenerateRequest,
    NarratorChatRequest,
    PublishRequest,
    RegenerateRequest,
    RegisterIn,
    ReorderPayload,
    StyleUpdate,
    TokenOut,
    VisibilityRequest,
)
from ..serializers import (
    asset_dict,
    exhibition_detail,
    exhibition_summary,
    exhibit_dict,
    iso,
    plaza_item,
    room_template_dict,
    task_dict,
    user_dict,
)
from ..services.ai.registry import provider_status
from ..services.ai.tripo import TripoClient, TripoUnavailableError
from ..services.ai.triposr import TripoSRClient
from ..services.curation_plan import plan_summary
from ..services.curation_shared import infer_category
from ..services.exhibit_media import (
    attach_search_image,
    generate_exhibit_image,
    search_exhibit_images,
)
from ..services.image_search_candidates import SearchSessionError
from ..services.media_rules import displayable_images
from ..services.godot_bridge import (
    GodotBridgeError,
    export_godot_bundle,
    exhibition_godot_status,
)
from ..services.model_generation import generate_model_for_exhibit, usable_model_source
from ..services.model_auto_assign import auto_assign_models
from ..services.narrator import narrator_reply
from ..services.regenerate import regenerate_exhibit
from ..services.staged_curation import _image_queries, publish_exhibition
from ..services.storage import (
    ALLOWED_EXTENSIONS,
    MODEL_EXTENSIONS,
    SUPPORT_EXTENSIONS,
    clean_filename,
    convert_model_to_glb,
    finalize_staged_upload,
    safe_extension,
    safe_unlink,
    upload_limit_bytes,
    upload_limit_mb,
)
from ..services.tasks import create_task, launch_task, reset_and_launch


router = APIRouter()

logger = logging.getLogger(__name__)


def _get_exhibition(db: Session, exhibition_id: str) -> Exhibition:
    exhibition = db.get(Exhibition, exhibition_id)
    if not exhibition:
        raise HTTPException(status_code=404, detail="展览不存在")
    return exhibition


def _model_quota_state(db: Session, exhibition: Exhibition) -> tuple[int, int]:
    """Return (existing model assets, exhibit total) for one exhibition.

    Counts every model asset regardless of whether it is bound to an exhibit
    (uploaded in the pool, uploaded in the exhibit drawer, or AI-generated).
    """
    exhibit_total = (
        db.query(Exhibit).filter(Exhibit.exhibition_id == exhibition.id).count()
    )
    if exhibit_total <= 0:
        # 创建第一步尚未策展生成展品，用目标展品数作为上限，避免把上传拦死。
        exhibit_total = max(0, int(getattr(exhibition, "target_exhibit_count", 0) or 0))
    model_total = (
        db.query(Asset)
        .filter(Asset.exhibition_id == exhibition.id, Asset.asset_type == "model")
        .count()
    )
    return model_total, exhibit_total


def _check_model_upload_quota(
    db: Session, exhibition: Exhibition, incoming_models: int
) -> None:
    if incoming_models <= 0:
        return
    current, total = _model_quota_state(db, exhibition)
    if total <= 0:
        raise HTTPException(
            status_code=400,
            detail="展览还没有展品，无法上传模型；请先创建展品。",
        )
    if current > total:
        need = current - total + incoming_models
        raise HTTPException(
            status_code=400,
            detail=(
                f"上传模型总数不得多于展品总数：当前模型总数已超过展品总数"
                f"（{current}/{total}），请先到「模型库」删除至少 {need} 个多余模型后再上传。"
            ),
        )
    if current + incoming_models > total:
        remaining = max(0, total - current)
        if remaining <= 0:
            raise HTTPException(
                status_code=400,
                detail=(
                    f"上传模型总数不得多于展品总数：模型总数已达展品总数（{current}/{total}），"
                    "请先到「模型库」删除多余模型后再上传新的模型。"
                ),
            )
        raise HTTPException(
            status_code=400,
            detail=(
                f"上传模型总数不得多于展品总数：展览共 {total} 件展品，当前已有 "
                f"{current} 个模型，本次上传 {incoming_models} 个将超出上限"
                f"（最多还能上传 {remaining} 个）。请先到「模型库」删除多余模型后再上传。"
            ),
        )


def _check_model_generate_quota(
    db: Session, exhibition: Exhibition, replaces_ai_model: bool
) -> None:
    current, total = _model_quota_state(db, exhibition)
    if total <= 0:
        raise HTTPException(
            status_code=400,
            detail="展览还没有展品，无法生成 3D 模型；请先创建展品。",
        )
    if current > total:
        need = current - total + (0 if replaces_ai_model else 1)
        raise HTTPException(
            status_code=400,
            detail=(
                f"模型总数已超过展品总数（当前 {current}/{total}），请先到「模型库」"
                f"删除至少 {max(1, need)} 个多余模型后再生成新的 3D 模型。"
            ),
        )
    if current >= total and not replaces_ai_model:
        raise HTTPException(
            status_code=400,
            detail=(
                f"模型总数已达展品总数（{current}/{total}），请先到「模型库」"
                "删除多余模型后再生成新的 3D 模型。"
            ),
        )


def _get_exhibit(db: Session, exhibit_id: str) -> Exhibit:
    exhibit = db.get(Exhibit, exhibit_id)
    if not exhibit:
        raise HTTPException(status_code=404, detail="展品不存在")
    return exhibit


# ---------------------------------------------------------------------------
# 用户账号与广场
# ---------------------------------------------------------------------------

_bearer = HTTPBearer(auto_error=False)


def _user_from_credentials(
    credentials: HTTPAuthorizationCredentials | None, db: Session
) -> User | None:
    if credentials is None or not credentials.credentials:
        return None
    try:
        payload = decode_access_token(credentials.credentials)
    except ValueError:
        return None
    user = db.get(User, payload.get("sub") or "")
    return user


def current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: Session = Depends(get_db),
) -> User:
    user = _user_from_credentials(credentials, db)
    if user is None:
        raise HTTPException(status_code=401, detail="请先登录")
    return user


def optional_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: Session = Depends(get_db),
) -> User | None:
    """登录了就拿到用户，没登录或 token 失效就返回 None（兼容旧前端）。"""
    return _user_from_credentials(credentials, db)


@router.post("/auth/register", status_code=201, response_model=TokenOut)
def register(payload: RegisterIn, db: Session = Depends(get_db)):
    nickname = payload.nickname.strip()
    if not nickname:
        raise HTTPException(status_code=400, detail="昵称不能为空")
    if not password_ok(payload.password):
        raise HTTPException(status_code=400, detail="密码至少需要 6 位")
    taken = (
        db.query(User)
        .filter(func.lower(User.nickname) == nickname.lower())
        .first()
    )
    if taken:
        raise HTTPException(status_code=409, detail="这个昵称已经被注册了")
    user = User(nickname=nickname, password_hash=hash_password(payload.password))
    db.add(user)
    db.commit()
    db.refresh(user)
    return TokenOut(
        access_token=create_access_token(user.id, user.nickname),
        user=user_dict(user),
    )


@router.post("/auth/login", response_model=TokenOut)
def login(payload: LoginIn, db: Session = Depends(get_db)):
    user = (
        db.query(User)
        .filter(func.lower(User.nickname) == payload.nickname.strip().lower())
        .first()
    )
    if not user or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=401, detail="昵称或密码不正确")
    return TokenOut(
        access_token=create_access_token(user.id, user.nickname),
        user=user_dict(user),
    )


@router.get("/auth/me")
def who_am_i(user: User = Depends(current_user)):
    return user_dict(user)


@router.get("/plaza")
def plaza(limit: int = 50, offset: int = 0, db: Session = Depends(get_db)):
    """广场：列出所有公开展览（任何人可看，无需登录）。"""
    limit = max(1, min(100, limit))
    offset = max(0, offset)
    query = (
        db.query(Exhibition)
        .filter(Exhibition.is_public.is_(True))
        .order_by(Exhibition.updated_at.desc())
    )
    total = query.count()
    items = query.offset(offset).limit(limit).all()
    owner_ids = {item.owner_id for item in items if item.owner_id}
    owners: dict[str, str] = {}
    if owner_ids:
        owners = {
            user.id: user.nickname
            for user in db.query(User).filter(User.id.in_(owner_ids)).all()
        }
    return {
        "total": total,
        "items": [plaza_item(item, owners.get(item.owner_id)) for item in items],
    }


@router.post("/exhibitions/{exhibition_id}/visibility")
def set_visibility(
    exhibition_id: str,
    payload: VisibilityRequest,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """公开 / 取消公开一个展览（只有所有者可以操作）。"""
    exhibition = _get_exhibition(db, exhibition_id)
    if exhibition.owner_id != user.id:
        raise HTTPException(status_code=403, detail="只有展览的主人才能修改公开状态")
    exhibition.is_public = payload.is_public
    exhibition.updated_at = utcnow()
    db.commit()
    return {"id": exhibition.id, "is_public": exhibition.is_public}


@router.get("/health")
def health(db: Session = Depends(get_db)):
    try:
        db.query(Exhibition).limit(1).all()
        db_ok = True
    except Exception:  # noqa: BLE001
        db_ok = False
    storage_ok = Path(settings.upload_dir).exists() and Path(settings.upload_dir).is_dir()
    return {
        "status": "ok" if db_ok and storage_ok else "degraded",
        "database": "ok" if db_ok else "error",
        "storage": "ok" if storage_ok else "error",
        "ai_mode": settings.effective_mode,
        "version": "1.1.0",
        "time": iso(utcnow()),
    }


@router.get("/config")
def app_config():
    """Public, non-secret runtime limits used by the browser uploader."""
    return {
        "max_upload_mb": settings.max_upload_mb,
        "max_model_upload_mb": settings.max_model_upload_mb,
        "max_batch_upload_mb": settings.max_batch_upload_mb,
        "max_files_per_upload": settings.max_files,
        "allowed_extensions": sorted(ALLOWED_EXTENSIONS),
        "model_extensions": sorted(MODEL_EXTENSIONS | SUPPORT_EXTENSIONS),
        "model_inspect_max_mb": settings.model_inspect_max_mb,
        "document_text_max_chars": settings.document_text_limit,
        "ai": {
            "mode": settings.effective_mode,
            "text_model": settings.deepseek_text_model,
            "vision_model": settings.deepseek_vision_model,
            "vision_max_images": settings.holistic_image_limit,
        },
        "web_search": {
            "enabled": settings.web_search_ready,
            "providers": settings.web_search_provider_list,
            "max_exhibits": settings.web_research_exhibit_limit,
            "max_results": max(1, min(20, int(settings.web_search_max_results))),
        },
        "image_search": {
            "enabled": settings.image_search_ready,
            "providers": ["bing", "so"],
            "max_candidates": max(1, min(12, int(settings.image_search_max_candidates))),
            "generation_limit": settings.staged_image_limit,
        },
        "models": {
            "tripo_ready": settings.image_to_3d_ready,
            "image_to_3d_provider": settings.image_to_3d_provider_normalized,
            "max_model_upload_mb": settings.max_model_upload_mb,
        },
    }


@router.get("/providers/status")
async def providers_status():
    return await provider_status()


@router.get("/stats")
def stats(db: Session = Depends(get_db)):
    return {
        "exhibitions": db.query(Exhibition).count(),
        "published": db.query(Exhibition).filter(Exhibition.status == "published").count(),
        "exhibits": db.query(Exhibit).count(),
        "assets": db.query(Asset).count(),
        "tasks_running": db.query(Task).filter(Task.status.in_(["queued", "running"])).count(),
    }


@router.get("/room-templates")
def room_templates(db: Session = Depends(get_db)):
    return [room_template_dict(item) for item in db.query(RoomTemplate).order_by(RoomTemplate.name).all()]


@router.get("/exhibitions")
def list_exhibitions(status: str | None = None, db: Session = Depends(get_db)):
    query = db.query(Exhibition)
    if status:
        query = query.filter(Exhibition.status == status)
    items = query.order_by(Exhibition.updated_at.desc()).all()
    return [exhibition_summary(item) for item in items]


@router.post("/exhibitions", status_code=201)
def create_exhibition(
    payload: ExhibitionCreate,
    db: Session = Depends(get_db),
    user: User | None = Depends(optional_user),
):
    if payload.flow == "classic" or payload.mode == "professional":
        raise HTTPException(
            status_code=410,
            detail="旧版创建选项已弃用；请使用个人策展的 staged 分步创建流程。",
        )
    room_style = payload.visual_style if payload.visual_style in {"museum", "minimal", "chinese", "tech", "gallery", "campus"} else "museum"
    exhibition = Exhibition(
        title=payload.title,
        mode=payload.mode,
        theme=payload.theme,
        target_audience=payload.target_audience,
        visual_style=room_style,
        room_style=room_style,
        target_exhibit_count=payload.target_exhibit_count or 0,
        description=payload.description,
        status="draft",
        ai_mode="mock",
        owner_id=user.id if user else None,
        generation_notes={
            "target_mode": "manual" if payload.target_exhibit_count is not None else "auto",
            "flow_version": "staged_v2",
            "flow_stage": "draft",
        },
    )
    db.add(exhibition)
    db.commit()
    db.refresh(exhibition)
    return exhibition_detail(exhibition)


@router.get("/exhibitions/{exhibition_id}")
def get_exhibition(exhibition_id: str, db: Session = Depends(get_db)):
    return exhibition_detail(_get_exhibition(db, exhibition_id))


@router.patch("/exhibitions/{exhibition_id}")
def update_exhibition(exhibition_id: str, payload: ExhibitionUpdate, db: Session = Depends(get_db)):
    exhibition = _get_exhibition(db, exhibition_id)
    for key, value in payload.model_dump(exclude_none=True).items():
        setattr(exhibition, key, value)
    if payload.target_exhibit_count is not None:
        notes = dict(exhibition.generation_notes or {})
        notes["target_mode"] = "manual"
        exhibition.generation_notes = notes
        flag_modified(exhibition, "generation_notes")
    if payload.room_style:
        exhibition.visual_style = payload.room_style
    exhibition.updated_at = utcnow()
    db.commit()
    return exhibition_detail(exhibition)


@router.delete("/exhibitions/{exhibition_id}")
def delete_exhibition(exhibition_id: str, db: Session = Depends(get_db)):
    exhibition = _get_exhibition(db, exhibition_id)
    candidates: list[Path] = []
    for asset in exhibition.assets:
        candidate = Path(settings.upload_dir) / Path(asset.relative_path).name
        if candidate.parent == Path(settings.upload_dir).resolve():
            candidates.append(candidate)
    db.delete(exhibition)
    db.commit()
    cleanup_errors = [path.name for path in candidates if not safe_unlink(path)]
    return {"deleted": exhibition_id, "file_cleanup_errors": cleanup_errors}


@router.post("/exhibitions/{exhibition_id}/uploads")
async def upload_assets(
    exhibition_id: str,
    files: list[UploadFile] = File(...),
    exhibit_id: str | None = Form(default=None),
    model_pool: bool = Form(default=False),
    db: Session = Depends(get_db),
):
    exhibition = _get_exhibition(db, exhibition_id)
    target_exhibit: Exhibit | None = None
    if exhibit_id:
        if model_pool:
            raise HTTPException(
                status_code=400,
                detail="模型库批量上传不指定展品；请在校对页模型库上传后手动关联，或在展品抽屉内单独上传。",
            )
        target_exhibit = _get_exhibit(db, exhibit_id)
        if target_exhibit.exhibition_id != exhibition.id:
            raise HTTPException(status_code=400, detail="展品不属于当前展览")
    if len(files) > settings.max_files:
        raise HTTPException(
            status_code=413,
            detail=f"一次最多上传 {settings.max_files} 个文件，请分批上传",
        )

    created: list[Asset] = []
    errors: list[dict] = []
    pending: list[dict] = []
    total_bytes = 0
    batch_limit = settings.max_batch_upload_bytes

    declared_total = sum(
        int(file.size) for file in files if getattr(file, "size", None) is not None
    )
    if declared_total > batch_limit:
        raise HTTPException(
            status_code=413,
            detail=(
                f"本批上传总大小超过 {settings.max_batch_upload_mb}MB，"
                "请分批上传；前端会自动拆分批次。"
            ),
        )

    # 上传模型总数（模型库批量 + 展品抽屉单件）都不得超过展品总数。
    incoming_models = sum(
        1
        for file in files
        if safe_extension(clean_filename(file.filename or "")) in MODEL_EXTENSIONS
    )
    _check_model_upload_quota(db, exhibition, incoming_models)

    staging_dir = Path(settings.upload_dir) / f".upload_{uuid.uuid4().hex}"
    staging_dir.mkdir(parents=True, exist_ok=False)
    try:
        for index, file in enumerate(files):
            filename = clean_filename(file.filename or f"upload-{index}")
            ext = safe_extension(filename)
            declared_size = getattr(file, "size", None)
            file_limit = upload_limit_bytes(filename)
            file_limit_mb = upload_limit_mb(filename)
            if ext not in ALLOWED_EXTENSIONS:
                errors.append({"file": filename, "error": f"不支持的文件格式：{ext or '未知'}"})
                continue
            if model_pool and ext not in MODEL_EXTENSIONS | SUPPORT_EXTENSIONS:
                errors.append(
                    {"file": filename, "error": "模型库只接受 3D 模型文件（.glb/.gltf/.obj 及配套 .bin/.mtl）"}
                )
                continue
            if declared_size is not None and declared_size > file_limit:
                errors.append(
                    {"file": filename, "error": f"文件超过 {file_limit_mb}MB 上限"}
                )
                continue

            staged_path = staging_dir / f"{index:04d}_{filename}"
            written = 0
            too_large = False
            batch_overflow = False
            with staged_path.open("wb") as handle:
                while True:
                    chunk = await file.read(1024 * 1024)
                    if not chunk:
                        break
                    written += len(chunk)
                    if written > file_limit:
                        too_large = True
                        continue
                    if total_bytes + written > batch_limit:
                        batch_overflow = True
                        continue
                    handle.write(chunk)
            if too_large:
                staged_path.unlink(missing_ok=True)
                errors.append(
                    {"file": filename, "error": f"文件超过 {file_limit_mb}MB 上限"}
                )
                continue
            if batch_overflow:
                raise HTTPException(
                    status_code=413,
                    detail=(
                        f"本批上传总大小超过 {settings.max_batch_upload_mb}MB，"
                        "请分批上传；前端会自动拆分批次。"
                    ),
                )
            if written <= 0:
                staged_path.unlink(missing_ok=True)
                errors.append({"file": filename, "error": "文件为空"})
                continue
            total_bytes += written
            pending.append(
                {
                    "index": index,
                    "filename": filename,
                    "staged_path": staged_path,
                    "mime_type": file.content_type,
                    "size": written,
                    "ext": ext,
                }
            )

        converted_models: dict[int, tuple[str, Path, dict]] = {}
        conversion_errors: dict[int, str] = {}
        bundled_indices = [
            position
            for position, item in enumerate(pending)
            if item["ext"] in {".gltf", ".obj"}
        ]
        if bundled_indices:
            bundle_dir = staging_dir / "model_bundle"
            bundle_dir.mkdir(parents=True, exist_ok=True)
            bundle_paths: dict[int, Path] = {}
            used_names: set[str] = set()
            for position, item in enumerate(pending):
                name = item["filename"]
                stem, suffix = Path(name).stem, Path(name).suffix
                counter = 2
                while name.lower() in used_names:
                    name = f"{stem}_{counter}{suffix}"
                    counter += 1
                used_names.add(name.lower())
                bundle_path = bundle_dir / name
                shutil.move(str(item["staged_path"]), str(bundle_path))
                bundle_paths[position] = bundle_path
            for position in bundled_indices:
                try:
                    converted_models[position] = convert_model_to_glb(
                        bundle_paths[position], Path(settings.upload_dir)
                    )
                except Exception as exc:  # noqa: BLE001
                    conversion_errors[position] = (
                        f"3D 模型转换失败：{exc}。请把 .gltf/.obj 与同批 .bin、.mtl、贴图一起上传。"
                    )

        for position, item in enumerate(pending):
            filename = item["filename"]
            ext = item["ext"]
            try:
                if position in converted_models:
                    stored_name, path, metadata = converted_models[position]
                    metadata = {
                        "asset_type": "model",
                        "mime_type": "model/gltf-binary",
                        "metadata": metadata,
                        "size_bytes": path.stat().st_size,
                    }
                elif ext in {".gltf", ".obj"}:
                    raise ValueError(conversion_errors.get(position, "模型转换失败"))
                elif ext in SUPPORT_EXTENSIONS:
                    if bundled_indices:
                        continue
                    raise ValueError("关联文件需与 .gltf/.obj 放在同一批上传")
                else:
                    stored_name, path, metadata = finalize_staged_upload(
                        item["staged_path"],
                        filename,
                        item["mime_type"],
                        size_bytes=item["size"],
                    )
                asset = Asset(
                    exhibition_id=exhibition.id,
                    exhibit_id=exhibit_id,
                    asset_type=metadata["asset_type"],
                    original_name=filename[:255],
                    stored_name=stored_name,
                    relative_path=f"uploads/{stored_name}",
                    mime_type=metadata["mime_type"],
                    size_bytes=metadata["size_bytes"],
                    source_type="user_upload",
                    license="用户上传，权利归上传者",
                    attribution=filename,
                    metadata_json=metadata["metadata"],
                    sort_order=item["index"],
                )
                db.add(asset)
                db.flush()
                if target_exhibit is not None:
                    # Attaching a model or the first supplementary image from
                    # the review page should take effect immediately instead of
                    # requiring a second PATCH round-trip.
                    if asset.asset_type == "image" and not target_exhibit.cover_asset_id:
                        target_exhibit.cover_asset_id = asset.id
                    elif asset.asset_type == "model":
                        # A new upload becomes the active model, so users can
                        # replace a mistaken or low-quality model.
                        target_exhibit.model_asset_id = asset.id
                    target_exhibit.updated_at = utcnow()
                if not exhibition.cover_asset_id and asset.asset_type == "image" and not exhibit_id:
                    exhibition.cover_asset_id = asset.id
                created.append(asset)
            except ValueError as exc:
                errors.append({"file": filename, "error": str(exc)})
            except Exception as exc:  # noqa: BLE001
                errors.append({"file": filename, "error": f"保存失败：{exc}"})
    finally:
        shutil.rmtree(staging_dir, ignore_errors=True)

    exhibition.updated_at = utcnow()
    if errors:
        notes = dict(exhibition.generation_notes or {})
        previous_errors = [
            item for item in (notes.get("upload_errors") or []) if isinstance(item, dict)
        ]
        known = {(item.get("file"), item.get("error")) for item in previous_errors}
        for item in errors:
            key = (item.get("file"), item.get("error"))
            if key not in known:
                previous_errors.append(item)
                known.add(key)
        notes["upload_errors"] = previous_errors
        exhibition.generation_notes = notes
        flag_modified(exhibition, "generation_notes")
    db.commit()
    return {"assets": [asset_dict(item) for item in created], "errors": errors, "count": len(created)}



@router.post("/exhibitions/{exhibition_id}/curate")
async def start_curation(exhibition_id: str):
    """Retired classic API. Kept as an explicit migration response for old clients."""
    raise HTTPException(
        status_code=410,
        detail="/curate 旧版策展接口已弃用。请使用 /analyze、校对页面和 /publish 完成分步策展。",
    )


@router.post("/exhibitions/{exhibition_id}/analyze", status_code=202)
async def start_staged_analysis(exhibition_id: str, db: Session = Depends(get_db)):
    """Step 1–4: identify exhibits, classify materials, ensure covers, write text."""
    exhibition = _get_exhibition(db, exhibition_id)
    if exhibition.status == "published":
        raise HTTPException(
            status_code=409,
            detail="本次展览已经生成。如需重新识别，请新建一场展览，避免覆盖已发布的展览。",
        )
    if exhibition.status == "review_ready" and exhibition.exhibits:
        raise HTTPException(
            status_code=409,
            detail="本次展览已有识别与校对结果。如需重新识别，请新建一场展览，避免覆盖已编辑的文字和素材。",
        )
    running = (
        db.query(Task)
        .filter(Task.exhibition_id == exhibition_id, Task.status.in_(["queued", "running"]))
        .first()
    )
    if running:
        return task_dict(running)
    notes = dict(exhibition.generation_notes or {})
    notes["flow_version"] = "staged_v2"
    notes["flow_stage"] = "analyzing"
    notes.pop("analysis", None)
    notes.pop("published_at", None)
    exhibition.generation_notes = notes
    flag_modified(exhibition, "generation_notes")
    exhibition.status = "analyzing"
    exhibition.updated_at = utcnow()
    db.commit()
    task = create_task(db, exhibition_id, task_type="staged_analysis")
    launch_task(task.id)
    return task_dict(task)


@router.get("/exhibitions/{exhibition_id}/plan")
def get_curation_plan(exhibition_id: str, db: Session = Depends(get_db)):
    """返回已生成的策展方案；尚未规划时返回 plan=None。"""
    exhibition = _get_exhibition(db, exhibition_id)
    notes = exhibition.generation_notes or {}
    plan = notes.get("curation_plan")
    return {
        "plan": plan if isinstance(plan, dict) else None,
        "summary": plan_summary(plan) if isinstance(plan, dict) else None,
    }


@router.post("/exhibitions/{exhibition_id}/plan", status_code=202)
async def start_curation_plan(exhibition_id: str, db: Session = Depends(get_db)):
    """识别与校对之后的新步骤：划分主题、梳理故事线、决定展厅与陈列方式。"""
    exhibition = _get_exhibition(db, exhibition_id)
    if exhibition.status == "analyzing":
        raise HTTPException(status_code=409, detail="展品识别还没有结束，无法开始策展规划。")
    if not exhibition.exhibits:
        raise HTTPException(status_code=409, detail="展览还没有展品，先完成识别与校对。")
    running = (
        db.query(Task)
        .filter(
            Task.exhibition_id == exhibition_id,
            Task.task_type == "curation_plan",
            Task.status.in_(["queued", "running"]),
        )
        .first()
    )
    if running:
        return task_dict(running)
    notes = dict(exhibition.generation_notes or {})
    notes["flow_stage"] = "planning"
    exhibition.generation_notes = notes
    flag_modified(exhibition, "generation_notes")
    exhibition.updated_at = utcnow()
    db.commit()
    task = create_task(db, exhibition_id, task_type="curation_plan")
    launch_task(task.id)
    return task_dict(task)


@router.post("/exhibitions/{exhibition_id}/publish")
def publish_staged_exhibition(
    exhibition_id: str,
    payload: PublishRequest,
    db: Session = Depends(get_db),
):
    """Step 7: choose a hall and publish the exhibition."""
    exhibition = _get_exhibition(db, exhibition_id)
    if exhibition.status == "analyzing":
        raise HTTPException(status_code=409, detail="展品识别仍在进行，请等待完成后再生成展厅。")
    try:
        result = publish_exhibition(db, exhibition, payload.room_style)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    db.refresh(exhibition)
    data = exhibition_detail(exhibition)
    data["publish_result"] = result
    return data


@router.get("/exhibitions/{exhibition_id}/tasks")
def list_tasks(exhibition_id: str, db: Session = Depends(get_db)):
    _get_exhibition(db, exhibition_id)
    tasks = db.query(Task).filter(Task.exhibition_id == exhibition_id).order_by(Task.created_at.desc()).all()
    return [task_dict(item) for item in tasks]


@router.get("/tasks/{task_id}")
def get_task(task_id: str, db: Session = Depends(get_db)):
    task = db.get(Task, task_id)
    if not task:
        raise HTTPException(status_code=404, detail="任务不存在")
    return task_dict(task)


@router.post("/tasks/{task_id}/retry", status_code=202)
async def retry_task(task_id: str, db: Session = Depends(get_db)):
    task = db.get(Task, task_id)
    if not task:
        raise HTTPException(status_code=404, detail="任务不存在")
    if task.status in {"queued", "running"}:
        return task_dict(task)
    reset_and_launch(db, task)
    return task_dict(task)


@router.get("/exhibits/{exhibit_id}")
def get_exhibit(exhibit_id: str, db: Session = Depends(get_db)):
    return exhibit_dict(_get_exhibit(db, exhibit_id))


@router.patch("/exhibits/{exhibit_id}")
def update_exhibit(exhibit_id: str, payload: ExhibitUpdate, db: Session = Depends(get_db)):
    exhibit = _get_exhibit(db, exhibit_id)
    if payload.cover_asset_id:
        asset = db.get(Asset, payload.cover_asset_id)
        if not asset or asset.exhibition_id != exhibit.exhibition_id or asset.asset_type != "image":
            raise HTTPException(status_code=400, detail="封面素材必须是当前展览中的图片")
        if asset.exhibit_id and asset.exhibit_id != exhibit.id:
            raise HTTPException(status_code=400, detail="该图片已属于其他展品，不能直接关联；请为这件展品补充自己的素材")
        asset.exhibit_id = exhibit.id
    if payload.model_asset_id:
        asset = db.get(Asset, payload.model_asset_id)
        if not asset or asset.exhibition_id != exhibit.exhibition_id or asset.asset_type != "model":
            raise HTTPException(status_code=400, detail="3D 模型不属于当前展览")
        # 绑定关系的唯一事实来源是 exhibit.model_asset_id（当前展出的模型）。
        # asset.exhibit_id 只表示素材集归属：展品重复上传或重新生成模型后，
        # 旧模型会保留 exhibit_id 但已不是任何展品的当前模型，视为可关联并在此修复归属。
        holder = (
            db.query(Exhibit)
            .filter(
                Exhibit.exhibition_id == exhibit.exhibition_id,
                Exhibit.id != exhibit.id,
                Exhibit.model_asset_id == asset.id,
            )
            .first()
        )
        if holder:
            raise HTTPException(
                status_code=400,
                detail=f"该模型正被展品「{holder.title}」使用；请先在那个展品里取消关联，再关联到这里。",
            )
        asset.exhibit_id = exhibit.id
    for key, value in payload.model_dump(exclude_none=True).items():
        setattr(exhibit, key, value)
    exhibit.updated_at = utcnow()
    exhibit.exhibition.updated_at = utcnow()
    db.commit()
    return exhibit_dict(exhibit)


@router.delete("/exhibits/{exhibit_id}/model")
def unassign_exhibit_model(exhibit_id: str, db: Session = Depends(get_db)):
    """解除展品与 3D 模型的关联；模型文件保留在素材库中，可再次关联。"""
    exhibit = _get_exhibit(db, exhibit_id)
    asset = db.get(Asset, exhibit.model_asset_id) if exhibit.model_asset_id else None
    exhibit.model_asset_id = None
    if asset and asset.exhibit_id == exhibit.id:
        asset.exhibit_id = None
    exhibit.updated_at = utcnow()
    exhibit.exhibition.updated_at = utcnow()
    db.commit()
    return exhibit_dict(exhibit)


@router.post("/exhibitions/{exhibition_id}/models/auto-assign")
async def auto_assign_exhibition_models(exhibition_id: str, db: Session = Depends(get_db)):
    """模型库 AI 一键关联：把未关联的 3D 模型与缺模型的展品按名字/简介/封面图配对。

    只动「未关联模型 × 无模型展品」，一对一；把握不足的留给用户手动处理。
    """
    exhibition = _get_exhibition(db, exhibition_id)
    return await auto_assign_models(db, exhibition)


@router.post("/exhibitions/{exhibition_id}/exhibits", status_code=201)
def create_exhibit(exhibition_id: str, payload: ExhibitCreate, db: Session = Depends(get_db)):
    exhibition = _get_exhibition(db, exhibition_id)
    order = int(db.query(func.max(Exhibit.display_order)).filter(Exhibit.exhibition_id == exhibition_id).scalar() or 0) + 1
    exhibit = Exhibit(
        exhibition_id=exhibition.id,
        title=payload.title,
        category=payload.category or infer_category(payload.title + payload.user_description),
        user_description=payload.user_description,
        introduction=payload.introduction,
        detailed_description=payload.detailed_description,
        historical_background=payload.historical_background,
        display_order=order,
    )
    db.add(exhibit)
    db.flush()
    exhibition.updated_at = utcnow()
    db.commit()
    return exhibit_dict(exhibit)


@router.delete("/exhibits/{exhibit_id}")
def delete_exhibit(exhibit_id: str, db: Session = Depends(get_db)):
    exhibit = _get_exhibit(db, exhibit_id)
    exhibition = exhibit.exhibition
    db.delete(exhibit)
    db.flush()
    remaining = db.query(Exhibit).filter(Exhibit.exhibition_id == exhibition.id).order_by(Exhibit.display_order).all()
    for index, item in enumerate(remaining):
        item.display_order = index
    exhibition.updated_at = utcnow()
    db.commit()
    return {"deleted": exhibit_id}


@router.post("/exhibitions/{exhibition_id}/reorder")
def reorder_exhibits(exhibition_id: str, payload: ReorderPayload, db: Session = Depends(get_db)):
    exhibition = _get_exhibition(db, exhibition_id)
    items = db.query(Exhibit).filter(Exhibit.exhibition_id == exhibition_id).all()
    mapping = {item.id: item for item in items}
    if len(payload.exhibit_ids) != len(items) or set(payload.exhibit_ids) != set(mapping):
        raise HTTPException(status_code=400, detail="排序列表必须完整包含当前展览的每件展品，且不能重复")
    ordered = [mapping[item_id] for item_id in payload.exhibit_ids]
    for index, item in enumerate(ordered):
        item.display_order = index
    exhibition.updated_at = utcnow()
    db.commit()
    return {"count": len(ordered)}


@router.post("/exhibits/{exhibit_id}/regenerate")
async def regenerate(exhibit_id: str, payload: RegenerateRequest, db: Session = Depends(get_db)):
    exhibit = _get_exhibit(db, exhibit_id)
    result = await regenerate_exhibit(db, exhibit, payload.scope)
    db.expunge(exhibit)
    exhibit = _get_exhibit(db, exhibit_id)
    return {"exhibit": exhibit_dict(exhibit), "result": result}


@router.post("/exhibits/{exhibit_id}/images/generate")
async def generate_exhibit_image_route(exhibit_id: str, db: Session = Depends(get_db)):
    exhibit = _get_exhibit(db, exhibit_id)
    exhibition = exhibit.exhibition
    try:
        asset, warning = await generate_exhibit_image(db, exhibition, exhibit)
    except ValueError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    exhibit.updated_at = utcnow()
    exhibition.updated_at = utcnow()
    db.commit()
    db.refresh(exhibit)
    return {"asset": asset_dict(asset), "exhibit": exhibit_dict(exhibit), "warning": warning}


@router.post("/exhibits/{exhibit_id}/images/search")
async def search_exhibit_images_route(
    exhibit_id: str,
    payload: ImageSearchRequest,
    db: Session = Depends(get_db),
):
    exhibit = _get_exhibit(db, exhibit_id)
    exhibition = exhibit.exhibition
    try:
        result = await search_exhibit_images(exhibition, exhibit, batch=payload.batch)
    except ValueError as exc:
        raise HTTPException(status_code=502, detail=str(exc)) from exc
    return result


@router.post("/exhibits/{exhibit_id}/images/search/{session_id}/attach")
async def attach_search_image_route(
    exhibit_id: str,
    session_id: str,
    payload: ImageAttachRequest,
    db: Session = Depends(get_db),
):
    exhibit = _get_exhibit(db, exhibit_id)
    exhibition = exhibit.exhibition
    try:
        asset = await attach_search_image(
            db, exhibition, exhibit, session_id, payload.candidate_id
        )
    except SearchSessionError as exc:
        raise HTTPException(status_code=409, detail=str(exc)) from exc
    except ValueError as exc:
        raise HTTPException(status_code=502, detail=str(exc)) from exc
    except Exception as exc:  # noqa: BLE001 - never let a download crash the request
        logger.exception(
            "attach search image failed: exhibit=%s candidate=%s",
            exhibit_id,
            payload.candidate_id,
        )
        raise HTTPException(
            status_code=502, detail="这张图片没能下载下来，换一张试试。"
        ) from exc
    exhibit.updated_at = utcnow()
    exhibition.updated_at = utcnow()
    db.commit()
    db.refresh(exhibit)
    return {"asset": asset_dict(asset), "exhibit": exhibit_dict(exhibit)}


@router.post("/exhibits/{exhibit_id}/model/generate")
async def generate_exhibit_model_route(
    exhibit_id: str,
    payload: ModelGenerateRequest,
    db: Session = Depends(get_db),
):
    exhibit = _get_exhibit(db, exhibit_id)
    exhibition = exhibit.exhibition
    source = db.get(Asset, payload.asset_id) if payload.asset_id else None
    if source is None and exhibit.cover_asset_id:
        source = db.get(Asset, exhibit.cover_asset_id)
    if not source or source.exhibition_id != exhibition.id or source.exhibit_id not in {None, exhibit.id}:
        raise HTTPException(status_code=400, detail="请选择当前展品图片集中的一张图片")
    previous = db.get(Asset, exhibit.model_asset_id) if exhibit.model_asset_id else None
    # 生成新模型同样占用模型总数配额；仅当替换同一展品已有的 AI 推断模型
    # （生成成功后旧模型会删除，净增为 0）时允许在恰好满额时重新生成。
    replaces_ai = bool(previous and previous.source_type == "ai_reconstruction")
    _check_model_generate_quota(db, exhibition, replaces_ai)
    if not usable_model_source(source):
        raise HTTPException(
            status_code=400,
            detail="这张图片不适合进行 3D 推断；请选择用户上传或 AI 生成的实物图片，而不是概念占位图。",
        )
    if not settings.image_to_3d_ready:
        raise HTTPException(
            status_code=503,
            detail="尚未接入图生 3D 服务（.env 配置 IMAGE_TO_3D_PROVIDER 与 TRIPO_API_KEY / TRIPOSR_ENDPOINT）；按钮保持禁用，展品继续使用图片展示。",
        )
    is_triposr = settings.image_to_3d_provider_normalized == "triposr"
    if is_triposr:
        client = TripoSRClient.from_settings()
    else:
        client = TripoClient.from_settings()
    try:
        probe = await client.probe()
        if is_triposr and not probe.get("ready"):
            raise HTTPException(
                status_code=503,
                detail="TripoSR 服务已连通但模型尚未加载完成，请稍候半分钟再试。",
            )
    except HTTPException:
        raise
    except TripoUnavailableError as exc:
        raise HTTPException(
            status_code=503,
            detail=f"图生 3D 服务当前不可用（{exc}），请稍后重试或继续使用图片展示。",
        ) from exc
    except Exception as exc:  # noqa: BLE001
        raise HTTPException(
            status_code=503,
            detail=f"图生 3D 服务当前不可用（{type(exc).__name__}），请稍后重试或继续使用图片展示。",
        ) from exc
    try:
        asset = await generate_model_for_exhibit(
            db,
            exhibit,
            source,
            client=client,
            sort_order=len(exhibit.assets),
        )
    except TripoUnavailableError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    except Exception as exc:  # noqa: BLE001
        raise HTTPException(
            status_code=502,
            detail=f"3D 推断失败（{type(exc).__name__}）：{exc}",
        ) from exc
    old_path: Path | None = None
    if previous and previous.id != asset.id and previous.source_type == "ai_reconstruction":
        old_path = Path(settings.upload_dir) / Path(previous.relative_path).name
        db.delete(previous)
    db.add(
        GenerationRecord(
            exhibition_id=exhibition.id,
            exhibit_id=exhibit.id,
            kind="model_reconstruction",
            provider="triposr_local" if is_triposr else "tripo_api",
            model="TripoSR" if is_triposr else settings.tripo_model_version,
            prompt=f"source={source.original_name}",
            result_json={
                "asset_id": asset.id,
                "source_asset_id": source.id,
                "inferred": True,
            },
            status="succeeded",
        )
    )
    exhibit.updated_at = utcnow()
    exhibition.updated_at = utcnow()
    db.commit()
    cleanup_error = ""
    if old_path is not None and not safe_unlink(old_path):
        cleanup_error = "旧推断模型文件暂被占用，未删除。"
    db.expire(exhibit, ["assets"])
    db.refresh(exhibit)
    return {
        "asset": asset_dict(asset),
        "exhibit": exhibit_dict(exhibit),
        "cleanup_warning": cleanup_error,
    }


@router.post("/exhibitions/{exhibition_id}/style")
def change_style(exhibition_id: str, payload: StyleUpdate, db: Session = Depends(get_db)):
    exhibition = _get_exhibition(db, exhibition_id)
    aliases = {"minimal": "modern"}
    notes = exhibition.generation_notes or {}
    plan = notes.get("curation_plan") if isinstance(notes, dict) else None
    if isinstance(plan, dict) and str(plan.get("venue") or "").strip():
        plan_venue = aliases.get(str(plan["venue"]).strip(), str(plan["venue"]).strip())
        target_venue = aliases.get(str(payload.room_style).strip(), str(payload.room_style).strip())
        if plan_venue != target_venue:
            raise HTTPException(
                status_code=409,
                detail="当前策展方案是按另一座场馆生成的；切换展厅后请先在选馆步骤重新生成策展方案。",
            )
    exhibition.room_style = payload.room_style
    exhibition.visual_style = payload.room_style
    exhibition.updated_at = utcnow()
    db.commit()
    return {"room_style": exhibition.room_style}

@router.get("/exhibitions/{exhibition_id}/export")
def export_exhibition(exhibition_id: str, include_files: bool = True, db: Session = Depends(get_db)):
    exhibition = _get_exhibition(db, exhibition_id)
    assets = []
    for asset in exhibition.assets:
        item = asset_dict(asset)
        if include_files and asset.asset_type in {"image", "model", "document"}:
            path = Path(settings.upload_dir) / Path(asset.relative_path).name
            if path.exists() and path.stat().st_size <= settings.import_embed_max_mb * 1024 * 1024:
                item["content_base64"] = base64.b64encode(path.read_bytes()).decode("ascii")
        assets.append(item)
    return {
        "format": "digital-curation-platform/v1",
        "exported_at": iso(utcnow()),
        "exhibition": exhibition_detail(exhibition),
        "assets_with_content": assets,
    }


# ---------------------------------------------------------------------------
# 展馆内讲解员：只读展签的多轮对话，不写库、不检索网页
# ---------------------------------------------------------------------------


@router.post("/exhibitions/{exhibition_id}/narrator/chat")
async def narrator_chat(
    exhibition_id: str,
    payload: NarratorChatRequest,
    db: Session = Depends(get_db),
):
    """Godot 客户端的讲解员对话入口。

    上下文只来自这场展览的展签与展览元数据；``exhibit_id`` 为空时按“整场”
    回答。模型不可用时返回 503，客户端据此提示“没接上”，不伪造回答。
    """
    exhibition = _get_exhibition(db, exhibition_id)
    current: Exhibit | None = None
    if payload.exhibit_id:
        candidate = db.get(Exhibit, payload.exhibit_id)
        if candidate is None or candidate.exhibition_id != exhibition_id:
            raise HTTPException(status_code=404, detail="展品不属于这场展览")
        current = candidate
    try:
        result = await narrator_reply(
            exhibition,
            list(exhibition.exhibits),
            current,
            [message.model_dump() for message in payload.messages],
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=f"讲解员暂时接不上：{exc}") from exc
    return {
        "reply": result.reply,
        "mode": result.mode,
        "exhibit_id": result.exhibit_id,
        "note": result.note,
        "guarded": result.guarded,
        "model": result.model,
    }


# ---------------------------------------------------------------------------
# Web→Godot 闭环：展览包状态与导出（浏览器端 Web 构建通过 /bundles/<id> 读取）
# ---------------------------------------------------------------------------


@router.get("/exhibitions/{exhibition_id}/godot")
def get_exhibition_godot(exhibition_id: str, db: Session = Depends(get_db)):
    exhibition = _get_exhibition(db, exhibition_id)
    return exhibition_godot_status(exhibition)


_GODOT_VENUE_ALIASES = {"minimal": "modern"}


@router.post("/exhibitions/{exhibition_id}/godot/export")
def export_exhibition_godot(exhibition_id: str, db: Session = Depends(get_db)):
    """强制重建该展览的 ``godot-bundle/2`` 展览包，响应形状与 GET 相同。"""
    exhibition = _get_exhibition(db, exhibition_id)
    try:
        export_godot_bundle(exhibition)
    except GodotBridgeError as exc:
        raise HTTPException(status_code=exc.status_code, detail=str(exc)) from exc
    payload = exhibition_godot_status(exhibition)
    payload["exported"] = True
    return payload


@router.post("/exhibitions/import", status_code=201)
def import_exhibition(payload: dict = Body(...), db: Session = Depends(get_db)):
    if payload.get("format") not in {None, "digital-curation-platform/v1"}:
        raise HTTPException(status_code=400, detail="不支持的展览导出格式")
    source_ex = payload.get("exhibition", payload)
    if not source_ex or not isinstance(source_ex, dict):
        raise HTTPException(status_code=400, detail="导入文件格式不正确")
    mode = "personal"
    room_style = source_ex.get("room_style") if source_ex.get("room_style") in {"museum", "minimal", "chinese", "tech", "gallery", "campus"} else "museum"
    exhibition = Exhibition(
        title=(source_ex.get("title") or "导入展览")[:180],
        mode=mode,
        theme=source_ex.get("theme", ""),
        target_audience=source_ex.get("target_audience", "公众"),
        visual_style=room_style,
        room_style=room_style,
        target_exhibit_count=max(1, min(60, int(source_ex.get("target_exhibit_count", 10) or 10))),
        description=source_ex.get("description", ""),
        curatorial_statement=source_ex.get("curatorial_statement", ""),
        summary=source_ex.get("summary", ""),
        status="published",
        ai_mode=source_ex.get("ai_mode", "mock"),
        generation_notes=source_ex.get("generation_notes", {}),
    )
    db.add(exhibition)
    db.flush()

    asset_map: dict[str, Asset] = {}
    asset_pairs: list[tuple[dict, Asset]] = []
    source_assets = payload.get("assets_with_content") or source_ex.get("assets") or []
    for item in source_assets:
        content = item.get("content_base64")
        if content:
            try:
                raw = base64.b64decode(content, validate=True)
            except Exception as exc:  # noqa: BLE001
                raise HTTPException(status_code=400, detail=f"素材 {item.get('original_name', '')} 的编码内容无效") from exc
            if len(raw) > settings.max_upload_bytes:
                raise HTTPException(status_code=400, detail=f"素材 {item.get('original_name', '')} 超过大小限制")
            ext = safe_extension(item.get("original_name", "")) or ".bin"
            stored_name = f"import_{uuid.uuid4().hex}{ext}"
            path = Path(settings.upload_dir) / stored_name
            path.write_bytes(raw)
            relative_path = f"uploads/{stored_name}"
        else:
            stored_name = item.get("stored_name", "")
            relative_path = item.get("relative_path", "")
        asset = Asset(
            exhibition_id=exhibition.id,
            asset_type=item.get("asset_type", "other"),
            original_name=item.get("original_name", ""),
            stored_name=stored_name,
            relative_path=relative_path,
            mime_type=item.get("mime_type", "application/octet-stream"),
            size_bytes=item.get("size_bytes", 0),
            source_type=item.get("source_type", "user_upload"),
            source_url=item.get("source_url", ""),
            creator=item.get("creator", ""),
            institution=item.get("institution", ""),
            license=item.get("license", ""),
            attribution=item.get("attribution", ""),
            is_ai_generated=item.get("is_ai_generated", False),
            is_ai_reconstruction=item.get("is_ai_reconstruction", False),
            generation_model=item.get("generation_model", ""),
            metadata_json=item.get("metadata", {}),
            sort_order=item.get("sort_order", 0),
        )
        db.add(asset)
        db.flush()
        asset_map[item.get("id", "")] = asset
        asset_pairs.append((item, asset))

    exhibit_map: dict[str, Exhibit] = {}
    for item in source_ex.get("exhibits", []):
        exhibit = Exhibit(
            exhibition_id=exhibition.id,
            title=item.get("title", "未命名展品"),
            category=item.get("category", "其他"),
            user_description=item.get("user_description", ""),
            original_metadata=item.get("original_metadata", {}),
            verified_metadata=item.get("verified_metadata", {}),
            introduction=item.get("introduction", ""),
            detailed_description=item.get("detailed_description", ""),
            historical_background=item.get("historical_background", ""),
            display_order=item.get("display_order", 0),
            cover_asset_id=asset_map.get(item.get("cover_asset_id"), None).id if asset_map.get(item.get("cover_asset_id")) else None,
            model_asset_id=asset_map.get(item.get("model_asset_id"), None).id if asset_map.get(item.get("model_asset_id")) else None,
            status="ready",
        )
        db.add(exhibit)
        db.flush()
        exhibit_map[item.get("id", "")] = exhibit
    for item, asset in asset_pairs:
        old_exhibit = exhibit_map.get(item.get("exhibit_id", ""))
        if old_exhibit:
            asset.exhibit_id = old_exhibit.id

    for item in source_ex.get("sections", []):
        db.add(
            ExhibitionSection(
                exhibition_id=exhibition.id,
                title=item.get("title", "展区"),
                description=item.get("description", ""),
                display_order=item.get("display_order", 0),
                color=item.get("color", "#b9713f"),
            )
        )
    for item in source_ex.get("sources", []):
        source = Source(
            exhibition_id=exhibition.id,
            exhibit_id=exhibit_map.get(item.get("exhibit_id"), None).id if exhibit_map.get(item.get("exhibit_id")) else None,
            title=item.get("title", ""),
            url=item.get("url", ""),
            institution=item.get("institution", ""),
            source_type=item.get("source_type", "user_material"),
            excerpt=item.get("excerpt", ""),
            reliability=item.get("reliability", "unverified"),
        )
        db.add(source)
        db.flush()

    first_cover = next((item.cover_asset_id for item in exhibit_map.values() if item.cover_asset_id), None)
    exhibition.cover_asset_id = first_cover
    db.commit()
    return exhibition_detail(exhibition)


@router.delete("/assets/{asset_id}")
def delete_asset(asset_id: str, db: Session = Depends(get_db)):
    asset = db.get(Asset, asset_id)
    if not asset:
        raise HTTPException(status_code=404, detail="素材不存在")
    path = Path(settings.upload_dir) / Path(asset.relative_path).name
    exhibition = asset.exhibition
    for item in exhibition.exhibits:
        if item.cover_asset_id == asset.id:
            item.cover_asset_id = next(
                (a.id for a in displayable_images(item) if a.id != asset.id),
                None,
            )
        if item.model_asset_id == asset.id:
            item.model_asset_id = None
    if exhibition.cover_asset_id == asset.id:
        exhibition.cover_asset_id = next(
            (
                a.id
                for item in exhibition.exhibits
                for a in displayable_images(item)
                if a.id != asset.id
            ),
            None,
        )
    db.delete(asset)
    db.commit()
    removed = safe_unlink(path)
    return {"deleted": asset_id, "file_removed": removed}


@router.get("/exhibitions/{exhibition_id}/generation-records")
def generation_records(exhibition_id: str, db: Session = Depends(get_db)):
    records = (
        db.query(GenerationRecord)
        .filter(GenerationRecord.exhibition_id == exhibition_id)
        .order_by(GenerationRecord.created_at.desc())
        .limit(100)
        .all()
    )
    return [
        {
            "id": item.id,
            "exhibit_id": item.exhibit_id,
            "kind": item.kind,
            "provider": item.provider,
            "model": item.model,
            "result": item.result_json or {},
            "status": item.status,
            "created_at": iso(item.created_at),
        }
        for item in records
    ]
