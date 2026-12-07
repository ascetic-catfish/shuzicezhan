from __future__ import annotations

from pathlib import Path

from ..core.config import settings
from ..models import Asset, Exhibit

# Only these sources count as a real, displayable image. Concept posters and any
# future "missing" placeholder are deliberately excluded: a placeholder must
# never satisfy the "one displayable material per exhibit" gate.
DISPLAYABLE_IMAGE_SOURCES = frozenset(
    {"user_upload", "ai_generated", "web_image_search", "museum_api"}
)
PLACEHOLDER_SOURCES = frozenset({"concept_placeholder", "missing_placeholder"})


def asset_file_path(asset: Asset) -> Path:
    return Path(settings.upload_dir) / Path(asset.relative_path).name


def asset_file_available(asset: Asset) -> bool:
    try:
        return asset_file_path(asset).is_file()
    except OSError:
        return False


def is_displayable_image(asset: Asset) -> bool:
    return (
        asset.asset_type == "image"
        and asset.source_type in DISPLAYABLE_IMAGE_SOURCES
        and asset_file_available(asset)
    )


def is_displayable_model(asset: Asset) -> bool:
    # The Godot bundle only accepts GLB models; glTF/OBJ uploads are converted
    # to GLB before they enter the asset store, so anything else cannot be
    # displayed and must not satisfy the gate.
    metadata = getattr(asset, "metadata_json", None) or {}
    return (
        asset.asset_type == "model"
        and asset_file_available(asset)
        and Path(asset.relative_path).suffix.lower() == ".glb"
        and metadata.get("valid") is not False
    )


def displayable_images(exhibit: Exhibit) -> list[Asset]:
    images = [asset for asset in exhibit.assets if is_displayable_image(asset)]
    return sorted(images, key=lambda item: (item.sort_order, item.created_at))


def displayable_model(exhibit: Exhibit) -> Asset | None:
    if not exhibit.model_asset_id:
        return None
    for asset in exhibit.assets:
        if asset.id == exhibit.model_asset_id and is_displayable_model(asset):
            return asset
    return None


def displayable_summary(exhibit: Exhibit) -> dict:
    images = displayable_images(exhibit)
    model = displayable_model(exhibit)
    return {
        "ok": bool(images) or model is not None,
        "image_count": len(images),
        "has_model": model is not None,
        "missing": not images and model is None,
    }


def ensure_displayable_cover(exhibit: Exhibit, preferred_id: str | None = None) -> None:
    """Point the cover at a real image, never at a concept placeholder."""
    images = displayable_images(exhibit)
    available = {asset.id for asset in images}
    if preferred_id and preferred_id in available:
        exhibit.cover_asset_id = preferred_id
        return
    if exhibit.cover_asset_id in available:
        return
    exhibit.cover_asset_id = images[0].id if images else None
