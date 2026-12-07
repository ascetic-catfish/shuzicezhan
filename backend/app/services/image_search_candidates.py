from __future__ import annotations

import asyncio
import io
import shutil
import time
import uuid
from pathlib import Path

import httpx
from PIL import Image

from ..core.config import DATA_DIR
from .image_search import (
    REQUEST_HEADERS,
    _ascii_header,
    is_safe_remote_image_url,
    search_web_images,
)

SEARCH_THUMB_DIR = DATA_DIR / "image-search-thumbs"
SEARCH_THUMB_DIR.mkdir(parents=True, exist_ok=True)
SESSION_TTL_SECONDS = 45 * 60
RECENT_TTL_SECONDS = 30 * 60
MAX_THUMB_BYTES = 4 * 1024 * 1024

_SESSIONS: dict[str, dict] = {}
_RECENT: dict[str, tuple[float, set[str]]] = {}


class SearchSessionError(ValueError):
    """The picker session expired or does not belong to this exhibit."""


def _prune() -> None:
    now = time.monotonic()
    for session_id, session in list(_SESSIONS.items()):
        if now - session["created"] > SESSION_TTL_SECONDS:
            _SESSIONS.pop(session_id, None)
            shutil.rmtree(SEARCH_THUMB_DIR / session_id, ignore_errors=True)
    for exhibit_id, (expires, _) in list(_RECENT.items()):
        if expires <= now:
            _RECENT.pop(exhibit_id, None)
    # Orphan folders can survive a backend restart; clean by wall-clock mtime.
    try:
        wall_now = time.time()
        for folder in SEARCH_THUMB_DIR.iterdir():
            if not folder.is_dir():
                continue
            if wall_now - folder.stat().st_mtime > SESSION_TTL_SECONDS * 2:
                shutil.rmtree(folder, ignore_errors=True)
    except OSError:
        pass


def _recent_urls(exhibit_id: str) -> set[str]:
    entry = _RECENT.get(exhibit_id)
    if not entry:
        return set()
    expires, urls = entry
    if expires <= time.monotonic():
        _RECENT.pop(exhibit_id, None)
        return set()
    return set(urls)


def _remember_urls(exhibit_id: str, urls: set[str]) -> None:
    if not urls:
        return
    expires, existing = _RECENT.get(exhibit_id, (0.0, set()))
    merged = set(existing) if expires > time.monotonic() else set()
    merged.update(urls)
    _RECENT[exhibit_id] = (time.monotonic() + RECENT_TTL_SECONDS, merged)


async def _cache_thumbnail(
    client: httpx.AsyncClient,
    candidate: dict,
    target: Path,
    semaphore: asyncio.Semaphore,
) -> bool:
    url = str(candidate.get("thumbnail_url") or candidate.get("image_url") or "")
    if not url or not await is_safe_remote_image_url(url):
        return False
    headers = {**REQUEST_HEADERS, "Accept": "image/avif,image/webp,image/*,*/*;q=0.8"}
    referer = _ascii_header(str(candidate.get("page_url") or ""))
    if referer:
        headers["Referer"] = referer
    async with semaphore:
        try:
            response = await client.get(url, headers=headers)
            response.raise_for_status()
            if not await is_safe_remote_image_url(str(response.url)):
                return False
            content = response.content
            if not content or len(content) > MAX_THUMB_BYTES:
                return False
            with Image.open(io.BytesIO(content)) as image:
                image = image.convert("RGB")
                image.thumbnail((640, 640))
                image.save(target, "JPEG", quality=82, optimize=True)
            return target.is_file()
        except Exception:  # noqa: BLE001 - a broken thumbnail must not fail the batch
            return False


async def create_candidate_batch(
    *,
    exhibition_id: str,
    exhibit_id: str,
    queries: list[str],
    batch: int = 0,
    batch_size: int = 9,
    exclude_urls: set[str] | None = None,
) -> dict:
    """Search nine candidates and cache local thumbnails for the picker.

    Nothing is written to the asset store here. The client only receives
    opaque candidate ids, so it cannot ask the backend to download an arbitrary
    URL.
    """
    _prune()
    summary = await search_web_images(queries, limit=max(batch_size, 9), batch=batch)
    errors = list(dict.fromkeys(summary.get("errors") or []))
    excluded = set(exclude_urls or set()) | _recent_urls(exhibit_id)

    def pick(payload: dict) -> list[dict]:
        return [
            item
            for item in payload.get("results") or []
            if item.get("image_url") and item["image_url"] not in excluded
        ][:batch_size]

    selected = pick(summary)
    if not selected and len(queries) > 1:
        # The first query may only repeat images the user already saw; try the
        # secondary name/description query before telling the user to try again.
        alt = await search_web_images(queries[1:], limit=max(batch_size, 9), batch=batch)
        alt_selected = pick(alt)
        if alt_selected:
            summary = alt
            selected = alt_selected
        errors.extend(alt.get("errors") or [])
        errors = list(dict.fromkeys(errors))

    session_id = uuid.uuid4().hex[:12]
    folder = SEARCH_THUMB_DIR / session_id
    folder.mkdir(parents=True, exist_ok=True)
    candidates: list[dict] = []
    semaphore = asyncio.Semaphore(3)
    timeout = httpx.Timeout(12.0, connect=5.0)
    async with httpx.AsyncClient(timeout=timeout, follow_redirects=True) as client:
        checks = await asyncio.gather(
            *(
                _cache_thumbnail(client, item, folder / f"C{index}.jpg", semaphore)
                for index, item in enumerate(selected, start=1)
            )
        )
    for index, (item, thumb_ok) in enumerate(zip(selected, checks), start=1):
        candidate_id = f"C{index}"
        candidates.append(
            {
                "id": candidate_id,
                "title": str(item.get("title") or ""),
                "site": str(item.get("site") or ""),
                "width": int(item.get("width") or 0),
                "height": int(item.get("height") or 0),
                "page_url": str(item.get("page_url") or ""),
                "thumb_url": (
                    f"/search-thumbs/{session_id}/{candidate_id}.jpg"
                    if thumb_ok
                    else str(item.get("thumbnail_url") or "")
                ),
                "attached": False,
            }
        )
        item["query"] = str((summary.get("queries") or [""])[0])
        item["id"] = candidate_id
        item["attached_asset_id"] = None
    if not candidates:
        errors.append("本批没有新的可用图片，可再换一批。")
    _remember_urls(exhibit_id, {item["image_url"] for item in selected})
    _SESSIONS[session_id] = {
        "id": session_id,
        "exhibition_id": exhibition_id,
        "exhibit_id": exhibit_id,
        "queries": list(summary.get("queries") or []),
        "batch": int(batch),
        "created": time.monotonic(),
        "candidates": {item["id"]: item for item in selected},
    }
    return {
        "session_id": session_id,
        "batch": int(batch),
        "queries": list(summary.get("queries") or []),
        "candidates": candidates,
        "errors": errors,
        "available": bool(candidates),
    }


def _session(session_id: str) -> dict:
    session = _SESSIONS.get(session_id)
    if not session:
        raise SearchSessionError("搜索结果已过期，请重新搜索。")
    if time.monotonic() - session["created"] > SESSION_TTL_SECONDS:
        _SESSIONS.pop(session_id, None)
        shutil.rmtree(SEARCH_THUMB_DIR / session_id, ignore_errors=True)
        raise SearchSessionError("搜索结果已过期，请重新搜索。")
    return session


def get_candidate(session_id: str, exhibit_id: str, candidate_id: str) -> dict:
    session = _session(session_id)
    if session["exhibit_id"] != exhibit_id:
        raise SearchSessionError("这批搜索结果不属于当前展品，请重新搜索。")
    candidate = session["candidates"].get(candidate_id)
    if not candidate:
        raise SearchSessionError("图片候选不存在，请重新搜索。")
    if candidate.get("attached_asset_id"):
        raise SearchSessionError("这张图片已经加入素材集。")
    return candidate


def mark_candidate_attached(session_id: str, exhibit_id: str, candidate_id: str, asset_id: str) -> None:
    session = _SESSIONS.get(session_id)
    if not session or session["exhibit_id"] != exhibit_id:
        return
    candidate = session["candidates"].get(candidate_id)
    if candidate:
        candidate["attached_asset_id"] = asset_id
