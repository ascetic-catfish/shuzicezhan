from __future__ import annotations

from pathlib import Path

from .core.config import settings
from .models import Asset, Exhibition, Exhibit, ExhibitionSection, Source, Task, User
from .services.media_rules import displayable_summary


def iso(value) -> str | None:
    return value.isoformat() + "Z" if value else None


def asset_dict(asset: Asset) -> dict:
    file_path = Path(settings.upload_dir) / Path(asset.relative_path).name
    return {
        "id": asset.id,
        "exhibition_id": asset.exhibition_id,
        "exhibit_id": asset.exhibit_id,
        "asset_type": asset.asset_type,
        "original_name": asset.original_name,
        "file_url": "/uploads/" + asset.relative_path.replace("\\", "/").removeprefix("uploads/"),
        "file_available": file_path.is_file(),
        "mime_type": asset.mime_type,
        "size_bytes": asset.size_bytes,
        "source_type": asset.source_type,
        "source_url": asset.source_url,
        "creator": asset.creator,
        "institution": asset.institution,
        "license": asset.license,
        "attribution": asset.attribution,
        "is_ai_generated": asset.is_ai_generated,
        "is_ai_reconstruction": asset.is_ai_reconstruction,
        "generation_model": asset.generation_model,
        "metadata": asset.metadata_json or {},
        "sort_order": asset.sort_order,
        "created_at": iso(asset.created_at),
    }


def exhibit_dict(exhibit: Exhibit, include_assets: bool = True) -> dict:
    assets = [asset_dict(a) for a in sorted(exhibit.assets, key=lambda x: (x.sort_order, x.created_at))]
    cover = next((a for a in assets if a["id"] == exhibit.cover_asset_id), None)
    model = next((a for a in assets if a["id"] == exhibit.model_asset_id), None)
    metadata = exhibit.original_metadata or {}
    data = {
        "id": exhibit.id,
        "exhibition_id": exhibit.exhibition_id,
        "title": exhibit.title,
        "category": exhibit.category,
        "user_description": exhibit.user_description,
        "original_metadata": metadata,
        "verified_metadata": exhibit.verified_metadata or {},
        "material_map": metadata.get("material_map") or {},
        "detail_source": str(metadata.get("detail_source") or ""),
        "has_user_text": bool(metadata.get("has_user_text", bool(exhibit.user_description.strip()))),
        "introduction": exhibit.introduction,
        "detailed_description": exhibit.detailed_description,
        "historical_background": exhibit.historical_background,
        "display_order": exhibit.display_order,
        "cover_asset_id": exhibit.cover_asset_id,
        "model_asset_id": exhibit.model_asset_id,
        "status": exhibit.status,
        "cover": cover,
        "model": model,
        # Single source of truth for the "at least one displayable material"
        # gate. The frontend must not re-derive this from file_available.
        "displayable": displayable_summary(exhibit),
        "created_at": iso(exhibit.created_at),
        "updated_at": iso(exhibit.updated_at),
    }
    if include_assets:
        data["assets"] = assets
        data["images"] = [a for a in assets if a["asset_type"] == "image"]
        data["models"] = [a for a in assets if a["asset_type"] == "model"]
        data["documents"] = [a for a in assets if a["asset_type"] == "document"]
    return data


def source_dict(source: Source) -> dict:
    return {
        "id": source.id,
        "exhibit_id": source.exhibit_id,
        "title": source.title,
        "url": source.url,
        "institution": source.institution,
        "source_type": source.source_type,
        "excerpt": source.excerpt,
        "reliability": source.reliability,
        "accessed_at": iso(source.accessed_at),
    }


def task_dict(task: Task) -> dict:
    return {
        "id": task.id,
        "exhibition_id": task.exhibition_id,
        "task_type": task.task_type,
        "status": task.status,
        "progress": task.progress,
        "stage": task.stage,
        "message": task.message,
        "error": task.error,
        "result": task.result_json or {},
        "created_at": iso(task.created_at),
        "started_at": iso(task.started_at),
        "finished_at": iso(task.finished_at),
    }


def section_dict(section: ExhibitionSection) -> dict:
    return {
        "id": section.id,
        "title": section.title,
        "description": section.description,
        "display_order": section.display_order,
        "color": section.color,
    }


def room_template_dict(template) -> dict:
    return {
        "id": template.id,
        "name": template.name,
        "description": template.description,
        "config": template.config_json or {},
        "preview_color": template.preview_color,
        "is_builtin": template.is_builtin,
    }


def exhibition_summary(ex: Exhibition) -> dict:
    notes = ex.generation_notes or {}
    return {
        "id": ex.id,
        "title": ex.title,
        "mode": "personal",
        "theme": ex.theme,
        "target_audience": ex.target_audience,
        "visual_style": ex.visual_style,
        "room_style": ex.room_style,
        "target_exhibit_count": ex.target_exhibit_count,
        "status": ex.status,
        "ai_mode": ex.ai_mode,
        "is_public": bool(getattr(ex, "is_public", False)),
        "owner_id": getattr(ex, "owner_id", None),
        "flow_version": str(notes.get("flow_version") or "staged_v2"),
        "flow_stage": str(notes.get("flow_stage") or ("published" if ex.status == "published" else "draft")),
        "summary": ex.summary,
        "exhibit_count": len(ex.exhibits),
        "asset_count": len(ex.assets),
        "cover": next((asset_dict(a) for a in ex.assets if a.id == ex.cover_asset_id), None),
        "created_at": iso(ex.created_at),
        "updated_at": iso(ex.updated_at),
    }


def user_dict(user: User) -> dict:
    return {
        "id": user.id,
        "nickname": user.nickname,
        "created_at": iso(user.created_at),
    }


def plaza_item(ex: Exhibition, owner_nickname: str | None) -> dict:
    data = exhibition_summary(ex)
    data["owner"] = owner_nickname
    return data


def exhibition_detail(ex: Exhibition) -> dict:
    data = exhibition_summary(ex)
    data.update(
        {
            "description": ex.description,
            "curatorial_statement": ex.curatorial_statement,
            "cover_asset_id": ex.cover_asset_id,
            "generation_notes": ex.generation_notes or {},
            "exhibits": [exhibit_dict(item) for item in ex.exhibits],
            "sections": [section_dict(item) for item in ex.sections],
            "assets": [asset_dict(item) for item in ex.assets],
            "sources": [source_dict(item) for item in ex.sources],
            "tasks": [task_dict(item) for item in sorted(ex.tasks, key=lambda t: t.created_at, reverse=True)],
        }
    )
    return data
