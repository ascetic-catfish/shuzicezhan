from __future__ import annotations

import asyncio
import copy
import hashlib
import html as html_lib
import ipaddress
import json
import re
import socket
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import parse_qs, quote, urljoin, urlparse

import httpx
from lxml import html as lxml_html

from ..core.config import settings
from .storage import save_web_image_bytes


USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)
REQUEST_HEADERS = {
    "User-Agent": USER_AGENT,
    "Accept-Language": "zh-CN,zh;q=0.9,en;q=0.7",
    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,image/*;q=0.8,*/*;q=0.7",
}
_BAD_HOST_MARKERS = (
    "doubleclick",
    "googlesyndication",
    "adservice",
    "analytics",
    "tiktokcdn",
)
# Product-listing / stock sites that usually return watermarked or unrelated
# catalogue images. They are poor material for an exhibition cover.
_WATERMARK_HOSTS = (
    "7788.com",
    "shutterstock.com",
    "gettyimages.com",
    "dreamstime.com",
    "alamy.com",
    "123rf.com",
    "depositphotos.com",
    "istockphoto.com",
)
_SKIP_IMAGE_SUFFIXES = (".gif", ".svg", ".ico", ".webm", ".mp4")
_CACHE: dict[str, tuple[float, dict]] = {}
_CACHE_LOCK = asyncio.Lock()


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _normalize(value: object, limit: int = 200) -> str:
    text = re.sub(r"\s+", " ", str(value or "")).strip()
    # Some public image indexes return partially corrupted titles. A title full
    # of replacement characters is less useful than no title at all.
    if text.count("\ufffd") >= max(2, len(text) // 4):
        return ""
    return text.replace("\ufffd", "")[:limit]


def _safe_public_ip(value: str) -> bool:
    try:
        address = ipaddress.ip_address(value)
    except ValueError:
        return False
    return not (
        address.is_private
        or address.is_loopback
        or address.is_link_local
        or address.is_reserved
        or address.is_multicast
        or address.is_unspecified
    )


def is_public_image_url(url: str) -> bool:
    """Structural SSRF guard used by parser tests and the fetch path."""
    try:
        parsed = urlparse(url)
    except ValueError:
        return False
    if parsed.scheme not in {"http", "https"}:
        return False
    if parsed.username or parsed.password:
        return False
    host = (parsed.hostname or "").strip().lower()
    if not host or host in {"localhost", "localhost.localdomain"}:
        return False
    if host.endswith((".local", ".internal", ".lan", ".home", ".corp")):
        return False
    if parsed.port is not None and parsed.port not in {80, 443, 8080, 8443}:
        return False
    try:
        ipaddress.ip_address(host)
    except ValueError:
        return True
    return _safe_public_ip(host)


def _resolve_public(host: str) -> bool:
    try:
        infos = socket.getaddrinfo(host, None, proto=socket.IPPROTO_TCP)
    except OSError:
        return False
    addresses = {item[4][0] for item in infos if item[4]}
    return bool(addresses) and all(_safe_public_ip(address) for address in addresses)


async def is_safe_remote_image_url(url: str) -> bool:
    """Reject private hosts, including hostnames that resolve to LAN addresses."""
    if not is_public_image_url(url):
        return False
    host = (urlparse(url).hostname or "").strip()
    try:
        ipaddress.ip_address(host)
        return True
    except ValueError:
        return await asyncio.to_thread(_resolve_public, host)


def _site_name(url: str) -> str:
    try:
        host = (urlparse(url).hostname or "").lower()
    except ValueError:
        return ""
    return host[4:] if host.startswith("www.") else host


def _clean_candidate(raw: dict, provider: str) -> dict | None:
    image_url = _normalize(raw.get("image_url"), 900)
    if not image_url or not is_public_image_url(image_url):
        return None
    lowered = image_url.lower().split("?", 1)[0]
    if lowered.endswith(_SKIP_IMAGE_SUFFIXES):
        return None
    page_url = _normalize(raw.get("page_url"), 900)
    if page_url and not is_public_image_url(page_url):
        page_url = ""
    host = _site_name(image_url) or _site_name(page_url)
    if any(marker in host for marker in _BAD_HOST_MARKERS):
        return None
    if any(host == blocked or host.endswith("." + blocked) for blocked in _WATERMARK_HOSTS):
        return None
    width = int(raw.get("width") or 0) if str(raw.get("width") or "").isdigit() else 0
    height = int(raw.get("height") or 0) if str(raw.get("height") or "").isdigit() else 0
    # Tiny thumbnails are useless as exhibition material; keep unknown sizes.
    if (width and width < 240) or (height and height < 240):
        return None
    return {
        "image_url": image_url,
        "page_url": page_url,
        "thumbnail_url": _normalize(raw.get("thumbnail_url"), 900),
        "title": _normalize(raw.get("title"), 180),
        "site": host,
        "provider": provider,
        "width": width,
        "height": height,
    }


def _bing_expected_size(href: str) -> tuple[int, int]:
    """Bing puts the original size in ``expw``/``exph`` on the result link."""
    try:
        query = parse_qs(urlparse(href).query)
    except ValueError:
        return 0, 0

    def _int(name: str) -> int:
        raw = (query.get(name) or [""])[0]
        return int(raw) if str(raw).isdigit() else 0

    return _int("expw"), _int("exph")


def _parse_bing_images(text: str) -> list[dict]:
    doc = lxml_html.fromstring(text)
    results: list[dict] = []
    seen: set[str] = set()
    for anchor in doc.xpath('//a[contains(concat(" ", normalize-space(@class), " "), " iusc ")]'):
        raw = anchor.get("m") or ""
        if not raw:
            continue
        try:
            data = json.loads(html_lib.unescape(raw))
        except (ValueError, TypeError):
            continue
        width, height = _bing_expected_size(anchor.get("href") or "")
        candidate = _clean_candidate(
            {
                "image_url": data.get("murl"),
                "page_url": data.get("purl"),
                "thumbnail_url": data.get("turl"),
                "title": data.get("desc") or data.get("t"),
                "width": width,
                "height": height,
            },
            "bing",
        )
        if candidate and candidate["image_url"] not in seen:
            seen.add(candidate["image_url"])
            results.append(candidate)
    return results


def _parse_so_images(payload: dict) -> list[dict]:
    items = payload.get("list") or (payload.get("data") or {}).get("list") or []
    results: list[dict] = []
    seen: set[str] = set()
    for item in items:
        if not isinstance(item, dict):
            continue
        candidate = _clean_candidate(
            {
                "image_url": item.get("img") or item.get("imgurl") or item.get("picUrl"),
                "page_url": item.get("link") or item.get("pageUrl"),
                "thumbnail_url": item.get("thumb") or item.get("thumbUrl"),
                "title": item.get("title"),
                "width": item.get("width"),
                "height": item.get("height"),
            },
            "so",
        )
        if candidate and candidate["image_url"] not in seen:
            seen.add(candidate["image_url"])
            results.append(candidate)
    return results


async def _search_bing(client: httpx.AsyncClient, query: str, first: int = 1) -> list[dict]:
    response = await client.get(
        "https://www.bing.com/images/search",
        params={"q": query, "form": "HDRSC2", "first": max(1, first), "mkt": "zh-CN"},
    )
    response.raise_for_status()
    return _parse_bing_images(response.text)


async def _search_so(client: httpx.AsyncClient, query: str, batch: int = 0) -> list[dict]:
    response = await client.get(
        "https://image.so.com/j",
        params={"q": query, "src": "srp", "sn": max(0, batch) * 24, "pn": 24},
        headers={"Referer": "https://image.so.com/"},
    )
    response.raise_for_status()
    payload = response.json()
    if not isinstance(payload, dict):
        return []
    return _parse_so_images(payload)


def _provider_plan() -> list[tuple[str, object]]:
    plan: list[tuple[str, object]] = []
    if "bing" in settings.web_search_provider_list:
        plan.append(("bing", _search_bing))
    if "so" in settings.web_search_provider_list:
        plan.append(("so", _search_so))
    if not plan:
        plan = [("bing", _search_bing), ("so", _search_so)]
    return plan


def _dedupe(candidates: list[dict], limit: int, keywords: list[str] | None = None) -> list[dict]:
    merged: list[dict] = []
    seen_urls: set[str] = set()
    seen_pages: set[str] = set()
    site_counts: dict[str, int] = {}
    tokens: list[str] = []
    for query in keywords or []:
        for token in str(query or "").split():
            token = token.strip()
            if len(token) >= 2 and token not in tokens:
                tokens.append(token)
    for item in candidates:
        image_key = item["image_url"].split("#", 1)[0]
        page_key = (item.get("page_url") or "").split("#", 1)[0].rstrip("/")
        if image_key in seen_urls:
            continue
        if page_key and page_key in seen_pages:
            continue
        site = str(item.get("site") or "")
        if site and site_counts.get(site, 0) >= 3:
            # Keep the grid diverse instead of showing nine photos from one page.
            continue
        seen_urls.add(image_key)
        if page_key:
            seen_pages.add(page_key)
        if site:
            site_counts[site] = site_counts.get(site, 0) + 1
        title = str(item.get("title") or "")
        relevance = 2.5 if any(token in title for token in tokens) else 0.0
        score = (
            relevance
            + (2.0 if item["image_url"].startswith("https://") else 0.0)
            + min(item.get("width", 0), 2000) / 1000.0
            + min(item.get("height", 0), 2000) / 1000.0
            + (0.5 if title else 0.0)
        )
        merged.append({**item, "score": round(score, 3)})
    merged.sort(key=lambda item: -item["score"])
    return merged[:limit]


def _cache_key(queries: list[str], limit: int, batch: int) -> str:
    raw = json.dumps([queries, limit, batch], ensure_ascii=False)
    return hashlib.sha1(raw.encode("utf-8")).hexdigest()


async def search_web_images(
    queries: list[str],
    *,
    limit: int | None = None,
    batch: int = 0,
) -> dict:
    """Search public image indexes (Bing Images / 360 Images) for an exhibit.

    Results are only candidates: the caller must download and validate a file
    before attaching it to an exhibit. Every candidate keeps its source page so
    the UI can label it as a web reference instead of an official photo.
    ``batch`` pages through the providers so "换一批" can return new images.
    """
    cleaned_queries: list[str] = []
    for query in queries:
        value = _normalize(query, 160)
        if value and value not in cleaned_queries:
            cleaned_queries.append(value)
    cleaned_queries = cleaned_queries[:2]
    batch = max(0, int(batch))
    limit = max(1, min(12, int(limit or settings.image_search_max_candidates)))
    summary = {
        "available": False,
        "enabled": settings.image_search_ready,
        "queries": cleaned_queries,
        "batch": batch,
        "results": [],
        "providers": [name for name, _ in _provider_plan()],
        "errors": [],
        "searched_at": now_iso(),
    }
    if not settings.image_search_ready or not cleaned_queries:
        summary["errors"].append("联网图片检索未启用或没有检索词")
        return summary

    key = _cache_key(cleaned_queries, limit, batch)
    async with _CACHE_LOCK:
        cached = _CACHE.get(key)
        if cached and cached[0] > time.monotonic():
            return copy.deepcopy(cached[1])

    timeout = httpx.Timeout(
        max(5.0, float(settings.image_search_timeout_seconds)),
        connect=min(8.0, max(3.0, float(settings.image_search_timeout_seconds) / 2)),
    )
    semaphore = asyncio.Semaphore(max(1, settings.ai_workers))
    all_results: list[dict] = []

    async with httpx.AsyncClient(
        timeout=timeout,
        follow_redirects=True,
        headers=REQUEST_HEADERS,
    ) as client:
        async def run(provider: str, searcher, query: str, index: int) -> None:
            async with semaphore:
                try:
                    if provider == "bing":
                        results = await searcher(client, query, 1 + index * 35)
                    elif provider == "so":
                        results = await searcher(client, query, index)
                    else:
                        results = await searcher(client, query)
                except Exception as exc:  # noqa: BLE001
                    summary["errors"].append(f"{provider} 图片检索失败（{type(exc).__name__}）")
                    return
            if not results:
                summary["errors"].append(f"{provider} 未返回可用图片")
            all_results.extend(results)

        await asyncio.gather(
            *(run(name, searcher, cleaned_queries[0], batch) for name, searcher in _provider_plan())
        )
        if len(cleaned_queries) > 1 and len(all_results) < 3:
            # A second query is only a fallback when the first one was thin.
            await asyncio.gather(
                *(
                    run(name, searcher, cleaned_queries[1], batch)
                    for name, searcher in _provider_plan()
                )
            )

    selected = _dedupe(all_results, limit, cleaned_queries)
    for index, item in enumerate(selected, start=1):
        item["id"] = f"W{index}"
    summary["results"] = selected
    summary["available"] = bool(selected)
    async with _CACHE_LOCK:
        _CACHE[key] = (
            time.monotonic() + max(60, int(settings.web_research_cache_ttl_seconds)),
            copy.deepcopy(summary),
        )
        if len(_CACHE) > 96:
            for old_key, _ in sorted(_CACHE.items(), key=lambda item: item[1][0])[:24]:
                _CACHE.pop(old_key, None)
    return summary


class HotlinkBlockedError(Exception):
    """Remote CDN refused the download because of referer protection."""

    def __init__(self, status: int) -> None:
        super().__init__(f"HTTP {status}")
        self.status = status


def _ascii_header(value: str, limit: int = 900) -> str:
    """Percent-encode a URL so it is safe as an HTTP header value.

    ``http.client`` encodes header values as ASCII, so a page URL containing
    Chinese characters would otherwise raise UnicodeEncodeError before the
    request is even sent.
    """
    text = "".join(char for char in str(value or "") if char >= " " and char != "\x7f").strip()
    if not text:
        return ""
    try:
        text.encode("ascii")
    except UnicodeEncodeError:
        text = quote(text, safe=":/?#[]@!$&'()*+,;=%~-._")
        try:
            text.encode("ascii")
        except UnicodeEncodeError:
            return ""
    return text[:limit]


def _candidate_referers(candidate: dict, image_url: str) -> list[str]:
    """Referers to try, most specific first. ``""`` means "send none".

    Some CDNs (bilibili / Tencent) reject a foreign Referer but accept their
    own page, so the image origin is tried before falling back to no Referer.
    """
    referers: list[str] = []
    page = _ascii_header(str(candidate.get("page_url") or ""))
    if page:
        referers.append(page)
    parsed = urlparse(image_url)
    if parsed.scheme and parsed.netloc:
        origin = _ascii_header(f"{parsed.scheme}://{parsed.netloc}/")
        if origin and origin not in referers:
            referers.append(origin)
    if "" not in referers:
        referers.append("")
    return referers


def _download_status_message(status: int) -> str:
    if status in {401, 403}:
        return "图片来源站点拒绝下载（防盗链限制），换一张试试"
    if status == 404:
        return "图片在原站点已失效（404），换一张试试"
    if status >= 500:
        return "图片来源站点暂时出错，换一张试试"
    return f"图片下载被拒绝（HTTP {status}），换一张试试"


async def _read_image_response(client: httpx.AsyncClient, start_url: str, referer: str) -> tuple[bytes, str]:
    headers = {"Referer": referer} if referer else {}
    current_url = start_url
    # Follow redirects manually so every hop is checked for private targets.
    for _ in range(4):
        if not await is_safe_remote_image_url(current_url):
            raise ValueError("图片下载跳转到了非公网地址")
        async with client.stream("GET", current_url, headers=headers) as response:
            if response.status_code in {301, 302, 303, 307, 308}:
                location = response.headers.get("location")
                if not location:
                    raise ValueError("图片下载返回了无目标的重定向")
                current_url = urljoin(str(response.url), location)
                continue
            if response.status_code in {401, 403}:
                raise HotlinkBlockedError(response.status_code)
            response.raise_for_status()
            content_type = response.headers.get("content-type", "").split(";")[0].lower()
            if content_type and not content_type.startswith("image/"):
                raise ValueError(f"远程资源不是图片：{content_type}")
            declared_raw = response.headers.get("content-length") or "0"
            try:
                declared = int(declared_raw)
            except ValueError:
                declared = 0
            if declared and declared > settings.image_search_bytes:
                raise ValueError(f"远程图片超过 {settings.image_search_max_mb}MB 上限")
            chunks: list[bytes] = []
            received = 0
            async for chunk in response.aiter_bytes(256 * 1024):
                received += len(chunk)
                if received > settings.image_search_bytes:
                    raise ValueError(f"远程图片超过 {settings.image_search_max_mb}MB 上限")
                chunks.append(chunk)
            return b"".join(chunks), str(response.url)
    raise ValueError("图片下载重定向次数过多")


async def download_image_candidate(candidate: dict) -> tuple[str, Path, dict]:
    url = str(candidate.get("image_url") or "")
    if not url:
        raise ValueError("图片地址为空")
    if not await is_safe_remote_image_url(url):
        raise ValueError("图片地址不是公网可访问资源")
    timeout = httpx.Timeout(max(8.0, float(settings.image_search_timeout_seconds)))
    headers = {**REQUEST_HEADERS, "Accept": "image/avif,image/webp,image/apng,image/*,*/*;q=0.8"}
    content = b""
    final_url = url
    blocked_status = 0
    async with httpx.AsyncClient(timeout=timeout, follow_redirects=False, headers=headers) as client:
        for referer in _candidate_referers(candidate, url):
            try:
                content, final_url = await _read_image_response(client, url, referer)
            except HotlinkBlockedError as blocked:
                blocked_status = blocked.status
                continue
            except httpx.HTTPStatusError as exc:
                raise ValueError(_download_status_message(exc.response.status_code)) from exc
            except httpx.RequestError as exc:
                raise ValueError("图片下载失败（网络连接中断），换一张试试") from exc
            except UnicodeError as exc:
                raise ValueError("图片地址包含无法处理的字符，换一张试试") from exc
            break
        else:
            raise ValueError(_download_status_message(blocked_status or 403))
    return save_web_image_bytes(
        content,
        prefix="web_search",
        source_url=str(candidate.get("page_url") or final_url),
        extra_metadata={
            "image_search_provider": candidate.get("provider", ""),
            "image_search_query": candidate.get("query", ""),
            "image_search_title": candidate.get("title", ""),
            "image_origin_url": candidate.get("image_url", ""),
            "image_page_url": candidate.get("page_url", ""),
            "image_site": candidate.get("site", ""),
            "web_reference": True,
        },
    )


def image_search_status() -> dict:
    return {
        "enabled": bool(settings.image_search_enabled),
        "ready": settings.image_search_ready,
        "providers": [name for name, _ in _provider_plan()],
        "message": (
            "已启用联网图片搜索（Bing 图片 / 360 图片）；结果由用户挑选后才加入素材。"
            if settings.image_search_ready
            else "联网图片搜索已关闭；缺图展品会显示「缺少图片」占位，或由 AI 生成。"
        ),
    }
