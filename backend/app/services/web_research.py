from __future__ import annotations

import asyncio
import copy
import hashlib
import ipaddress
import json
import re
import time
from datetime import datetime, timezone
from urllib.parse import parse_qs, urlparse, urlunparse

import httpx
from lxml import html as lxml_html

try:  # Trafilatura is optional at import time so the app still boots without it.
    import trafilatura
except Exception:  # noqa: BLE001
    trafilatura = None  # type: ignore[assignment]

from ..core.config import settings


USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)
REQUEST_HEADERS = {
    "User-Agent": USER_AGENT,
    "Accept-Language": "zh-CN,zh;q=0.9,en;q=0.7",
    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
}

_CJK_RE = re.compile(r"[\u3400-\u9fff\u3040-\u30ff\uac00-\ud7af]")
_WHITESPACE_RE = re.compile(r"[ \t\u00a0\u3000]+")
_BLANK_LINES_RE = re.compile(r"\n{3,}")
_BAD_TITLE_MARKERS = (
    "邪恶漫画",
    "成人漫画",
    "色情",
    "私服",
    "破解版下载",
    "破解下载",
    "外挂",
)
_TRACKING_PARAMS = {
    "utm_source",
    "utm_medium",
    "utm_campaign",
    "utm_term",
    "utm_content",
    "spm",
    "from",
    "refer",
    "ref",
    "source",
    "share",
    "fr",
    "seid",
}
_PREFERRED_DOMAINS = (
    ("baike.so.com", 9.0),
    ("baike.baidu.com", 9.0),
    ("wikipedia.org", 9.0),
    ("piapro.net", 9.5),
    ("vocaloid.fandom.com", 8.0),
    ("crypton.co.jp", 9.0),
    ("music.163.com", 7.0),
    ("bilibili.com", 6.0),
    ("zhihu.com", 5.5),
    ("moegirl.org.cn", 6.5),
    ("gov.cn", 8.0),
    ("edu.cn", 7.0),
    ("qq.com", 5.5),
    ("sohu.com", 4.5),
    ("163.com", 5.0),
    ("sina.com.cn", 4.5),
)

_CACHE: dict[str, tuple[float, dict]] = {}
_CACHE_LOCK = asyncio.Lock()


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _normalize_text(value: str) -> str:
    value = (value or "").replace("\r\n", "\n").replace("\r", "\n")
    value = value.replace("\u200b", "").replace("\ufeff", "")
    value = _WHITESPACE_RE.sub(" ", value)
    lines = [line.strip() for line in value.splitlines()]
    return _BLANK_LINES_RE.sub("\n\n", "\n".join(line for line in lines if line)).strip()


def _site_name(url: str) -> str:
    try:
        host = urlparse(url).hostname or ""
    except ValueError:
        return ""
    return host[4:] if host.startswith("www.") else host


def _clean_url(raw: str) -> str:
    value = (raw or "").strip()
    if not value:
        return ""
    if value.startswith("//"):
        value = "https:" + value
    elif value.startswith("/"):
        value = "https://www.sogou.com" + value
    try:
        parsed = urlparse(value)
    except ValueError:
        return ""
    if parsed.scheme not in {"http", "https"} or not parsed.netloc:
        return ""
    # Bing sometimes wraps the target in an "/ck/a" redirect. Decode the common
    # base64 form so citations point at the original publisher.
    if parsed.netloc.endswith("bing.com") and parsed.path.startswith("/ck/a"):
        encoded = parse_qs(parsed.query).get("u", [""])[0]
        if encoded.startswith("a1"):
            import base64

            payload = encoded[2:]
            payload += "=" * (-len(payload) % 4)
            try:
                decoded = base64.urlsafe_b64decode(payload).decode("utf-8", "ignore")
                if decoded.startswith("http"):
                    return _clean_url(decoded)
            except Exception:  # noqa: BLE001
                pass
    query = parse_qs(parsed.query, keep_blank_values=True)
    kept = [(key, values) for key, values in query.items() if key.lower() not in _TRACKING_PARAMS]
    cleaned = parsed._replace(fragment="", query="&".join(f"{key}={value}" for key, values in kept for value in values))
    return urlunparse(cleaned)


def _is_public_url(url: str) -> bool:
    """Reject localhost/private targets so search results cannot reach the host LAN."""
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
    try:
        address = ipaddress.ip_address(host)
    except ValueError:
        return True
    return not (
        address.is_private
        or address.is_loopback
        or address.is_link_local
        or address.is_reserved
        or address.is_multicast
        or address.is_unspecified
    )


def _title_key(title: str) -> str:
    return re.sub(r"[\s\W_]+", "", title or "").lower()[:80]


def _looks_low_quality(title: str) -> bool:
    lowered = (title or "").lower()
    return any(marker in lowered for marker in _BAD_TITLE_MARKERS)


def _domain_score(url: str) -> float:
    host = _site_name(url)
    for domain, score in _PREFERRED_DOMAINS:
        if host == domain or host.endswith("." + domain):
            return score
    return 0.0


def _parse_bing(text: str) -> list[dict]:
    doc = lxml_html.fromstring(text)
    results: list[dict] = []
    for node in doc.xpath(
        '//li[contains(concat(" ", normalize-space(@class), " "), " b_algo ")]'
    ):
        anchors = node.xpath(".//h2//a")
        if not anchors:
            continue
        anchor = anchors[0]
        title = _normalize_text("".join(anchor.itertext()))
        url = _clean_url(anchor.get("href") or "")
        snippets = node.xpath('.//div[contains(@class,"b_caption")]//p') or node.xpath(".//p")
        snippet = _normalize_text("".join(snippets[0].itertext())) if snippets else ""
        if title and url:
            results.append({"title": title, "url": url, "snippet": snippet, "provider": "bing"})
    return results


def _parse_sogou(text: str) -> list[dict]:
    doc = lxml_html.fromstring(text)
    results: list[dict] = []
    for node in doc.xpath(
        '//div[contains(@class,"vrwrap") or contains(@class,"rb") or contains(@class,"result")]'
    ):
        anchors = node.xpath(".//h3//a")
        if not anchors:
            continue
        anchor = anchors[0]
        title = _normalize_text("".join(anchor.itertext()))
        url = _clean_url(anchor.get("href") or "")
        snippets = (
            node.xpath('.//div[contains(@class,"str-text-info")]')
            or node.xpath(".//p")
            or node.xpath('.//div[contains(@class,"text-layout")]')
        )
        snippet = _normalize_text("".join(snippets[0].itertext())) if snippets else ""
        if title and url:
            results.append({"title": title, "url": url, "snippet": snippet, "provider": "sogou"})
    return results


def _parse_so(text: str) -> list[dict]:
    doc = lxml_html.fromstring(text)
    results: list[dict] = []
    for node in doc.xpath(
        '//li[contains(@class,"res-list") or contains(@class,"result")]'
    ):
        anchors = node.xpath(".//h3//a")
        if not anchors:
            continue
        anchor = anchors[0]
        title = _normalize_text("".join(anchor.itertext()))
        url = _clean_url(anchor.get("href") or "")
        snippets = (
            node.xpath('.//p[contains(@class,"res-desc")]')
            or node.xpath(".//p")
            or node.xpath('.//div[contains(@class,"res-desc")]')
        )
        snippet = _normalize_text("".join(snippets[0].itertext())) if snippets else ""
        if title and url:
            results.append({"title": title, "url": url, "snippet": snippet, "provider": "so"})
    return results


async def _search_provider(client: httpx.AsyncClient, provider: str, query: str) -> tuple[list[dict], str]:
    try:
        if provider == "bing":
            response = await client.get(
                "https://www.bing.com/search",
                params={"q": query, "mkt": "zh-CN", "setlang": "zh-CN", "cc": "CN", "count": 10},
            )
            parser = _parse_bing
        elif provider == "sogou":
            response = await client.get("https://www.sogou.com/web", params={"query": query})
            parser = _parse_sogou
        elif provider == "so":
            response = await client.get("https://www.so.com/s", params={"q": query})
            parser = _parse_so
        else:
            return [], f"未知搜索提供方：{provider}"
        response.raise_for_status()
        results = parser(response.text)
        if not results:
            return [], f"{provider} 未返回可解析结果"
        return results, ""
    except Exception as exc:  # noqa: BLE001
        return [], f"{provider} 检索失败（{type(exc).__name__}）"


def _provider_order(query: str) -> list[str]:
    configured = settings.web_search_provider_list
    if _CJK_RE.search(query or ""):
        order = ["so", "sogou", "bing"]
    else:
        order = ["bing", "so", "sogou"]
    return [provider for provider in order if provider in configured]


def _merge_results(results: list[dict], limit: int, focus_terms: list[str] | None = None) -> list[dict]:
    merged: list[dict] = []
    by_url: dict[str, dict] = {}
    by_title: dict[str, dict] = {}
    for item in results:
        if not item.get("title") or not item.get("url"):
            continue
        if not _is_public_url(item["url"]) or _looks_low_quality(item["title"]):
            continue
        url_key = item["url"].split("#", 1)[0].rstrip("/")
        title_key = _title_key(item["title"])
        existing = by_url.get(url_key) or (by_title.get(title_key) if len(title_key) >= 6 else None)
        if existing:
            if len(item.get("snippet", "")) > len(existing.get("snippet", "")):
                existing["snippet"] = item["snippet"]
            providers = existing.setdefault("providers", [existing.get("provider", "")])
            if item.get("provider") and item["provider"] not in providers:
                providers.append(item["provider"])
            continue
        merged.append(item)
        by_url[url_key] = item
        if len(title_key) >= 6:
            by_title[title_key] = item

    focus = [term.lower() for term in (focus_terms or []) if len(term.strip()) >= 2]
    if focus:
        hits = 0
        for item in merged:
            haystack = f"{item.get('title', '')} {item.get('snippet', '')}".lower()
            item["focus_hit"] = any(term in haystack for term in focus)
            hits += 1 if item["focus_hit"] else 0
        # One incidental hit is not enough evidence to erase every other
        # result; with two or more corroborating hits, drop clear dictionary
        # / homonym noise.
        if hits >= 2:
            merged = [item for item in merged if item["focus_hit"]]

    for rank, item in enumerate(merged):
        item["rank"] = rank
        item["score"] = (
            _domain_score(item["url"])
            + min(len(item.get("snippet", "")), 400) / 100.0
            + (0.8 if len(item.get("providers", [item.get("provider")])) > 1 else 0.0)
            + (1.2 if item.get("focus_hit") else 0.0)
        )
    merged.sort(key=lambda item: (-item["score"], item.get("rank", 0)))
    return merged[:limit]


def _fallback_extract(content: bytes) -> str:
    try:
        doc = lxml_html.fromstring(content)
    except Exception:  # noqa: BLE001
        return ""
    for node in doc.xpath("//script|//style|//nav|//header|//footer|//aside|//form|//noscript"):
        node.getparent().remove(node)
    candidates = doc.xpath("//article|//main") or doc.xpath("//body") or [doc]
    paragraphs = candidates[0].xpath(".//p|.//h1|.//h2|.//h3|.//li")
    text = "\n".join(_normalize_text("".join(node.itertext())) for node in paragraphs)
    return _normalize_text(text)


def _extract_page(content: bytes, url: str) -> str:
    text = ""
    if trafilatura is not None:
        try:
            text = trafilatura.extract(
                content,
                url=url,
                include_comments=False,
                include_tables=False,
                favor_recall=True,
            ) or ""
        except Exception:  # noqa: BLE001
            text = ""
    if not text.strip():
        text = _fallback_extract(content)
    return _normalize_text(text)


async def _fetch_page(
    client: httpx.AsyncClient,
    item: dict,
    semaphore: asyncio.Semaphore,
) -> dict:
    url = item["url"]
    if not _is_public_url(url):
        return {"id": item["id"], "url": url, "title": item["title"], "text": "", "status": 0, "error": "目标地址不是公网可访问页面"}
    async with semaphore:
        try:
            response = await client.get(url)
            if response.status_code >= 400:
                return {"id": item["id"], "url": url, "title": item["title"], "text": "", "status": response.status_code, "error": f"HTTP {response.status_code}"}
            content_type = response.headers.get("content-type", "").lower()
            if content_type and not any(token in content_type for token in ("html", "text/plain", "xml")):
                return {"id": item["id"], "url": url, "title": item["title"], "text": "", "status": response.status_code, "error": f"非文本页面：{content_type}"}
            if len(response.content) > int(settings.web_research_page_max_mb) * 1024 * 1024:
                return {"id": item["id"], "url": url, "title": item["title"], "text": "", "status": response.status_code, "error": "页面超过大小限制"}
            text = _extract_page(response.content, str(response.url))
            if len(text) < 80:
                return {"id": item["id"], "url": url, "title": item["title"], "text": "", "status": response.status_code, "error": "页面没有可提取的正文"}
            return {
                "id": item["id"],
                "url": str(response.url),
                "title": item["title"],
                "text": text[: settings.web_research_page_char_limit],
                "status": response.status_code,
                "error": "",
            }
        except Exception as exc:  # noqa: BLE001
            return {"id": item["id"], "url": url, "title": item["title"], "text": "", "status": 0, "error": f"{type(exc).__name__}"}


def _cache_key(queries: list[str], max_results: int, fetch_pages: int, focus_terms: list[str] | None = None) -> str:
    raw = json.dumps([queries, max_results, fetch_pages, focus_terms or []], ensure_ascii=False)
    return hashlib.sha1(raw.encode("utf-8")).hexdigest()


async def search_web(
    queries: list[str],
    *,
    max_results: int | None = None,
    fetch_pages: int | None = None,
    focus_terms: list[str] | None = None,
) -> dict:
    """Search public web providers, extract accessible page text, and cache it.

    The returned payload is intentionally plain JSON so it can be stored in the
    exhibition notes and embedded in a later LLM prompt.
    """
    cleaned_queries: list[str] = []
    for query in queries:
        value = _normalize_text(query)[:180]
        if value and value not in cleaned_queries:
            cleaned_queries.append(value)
    cleaned_queries = cleaned_queries[: max(1, int(settings.web_research_max_queries))]

    if not settings.web_search_ready or not cleaned_queries:
        return {
            "available": False,
            "queries": cleaned_queries,
            "results": [],
            "pages": [],
            "errors": ["联网检索未启用或未配置搜索提供方"],
            "providers": settings.web_search_provider_list,
            "searched_at": now_iso(),
        }

    limit = max(3, min(20, int(max_results or settings.web_search_max_results)))
    page_count = max(0, min(6, int(fetch_pages if fetch_pages is not None else settings.web_research_fetch_pages)))
    cleaned_focus = []
    for term in focus_terms or []:
        value = _normalize_text(str(term))[:80]
        if value and value not in cleaned_focus:
            cleaned_focus.append(value)
    key = _cache_key(cleaned_queries, limit, page_count, cleaned_focus)
    async with _CACHE_LOCK:
        cached = _CACHE.get(key)
        if cached and cached[0] > time.monotonic():
            return copy.deepcopy(cached[1])

    timeout = httpx.Timeout(
        settings.web_search_timeout_seconds,
        connect=settings.web_search_connect_timeout_seconds,
    )
    errors: list[str] = []
    all_results: list[dict] = []
    semaphore = asyncio.Semaphore(max(1, settings.ai_workers))
    # Search engines throttle aggressively when several queries hit the same
    # provider at once (Sogou in particular). Keep one in-flight request per
    # provider while still allowing different providers/queries to overlap.
    provider_locks = {
        provider: asyncio.Semaphore(1)
        for provider in settings.web_search_provider_list
    }
    async with httpx.AsyncClient(
        timeout=timeout,
        follow_redirects=True,
        headers=REQUEST_HEADERS,
    ) as client:
        async def run_query(query: str) -> None:
            providers = _provider_order(query)
            if not providers:
                errors.append("没有可用的搜索提供方")
                return
            async def run_provider(provider: str) -> None:
                async with semaphore:
                    async with provider_locks[provider]:
                        results, error = await _search_provider(client, provider, query)
                if error:
                    errors.append(f"{query} · {error}")
                for item in results:
                    item["query"] = query
                    all_results.append(item)
            await asyncio.gather(*(run_provider(provider) for provider in providers))

        await asyncio.gather(*(run_query(query) for query in cleaned_queries))
        merged = _merge_results(all_results, limit, cleaned_focus)
        selected = merged[:limit]
        for index, item in enumerate(selected, start=1):
            item["id"] = f"S{index}"
            item["site"] = _site_name(item["url"])
            item["providers"] = item.get("providers") or [item.get("provider", "")]
        pages: list[dict] = []
        if page_count and selected:
            fetch_targets = [
                item
                for item in selected
                if "pdf" not in item["url"].lower()
                and not re.search(r"\.(pdf|zip|rar|mp4|mp3|jpg|jpeg|png|webp)(\?|$)", item["url"], re.I)
            ][:page_count]
            pages = list(
                await asyncio.gather(
                    *(_fetch_page(client, item, semaphore) for item in fetch_targets)
                )
            )
            pages = [page for page in pages if page.get("text")]

    payload = {
        "available": bool(selected),
        "queries": cleaned_queries,
        "results": [
            {
                "id": item["id"],
                "title": item["title"],
                "url": item["url"],
                "site": item["site"],
                "snippet": item.get("snippet", "")[: settings.web_research_snippet_char_limit],
                "provider": item.get("provider", ""),
                "providers": item.get("providers", []),
                "query": item.get("query", ""),
            }
            for item in selected
        ],
        "pages": pages,
        "errors": errors[:12],
        "providers": settings.web_search_provider_list,
        "searched_at": now_iso(),
    }
    async with _CACHE_LOCK:
        _CACHE[key] = (time.monotonic() + max(60, int(settings.web_research_cache_ttl_seconds)), copy.deepcopy(payload))
        if len(_CACHE) > 128:
            oldest = sorted(_CACHE.items(), key=lambda item: item[1][0])[:32]
            for cache_key, _ in oldest:
                _CACHE.pop(cache_key, None)
    return payload


def web_search_status() -> dict:
    providers = settings.web_search_provider_list
    return {
        "enabled": bool(settings.web_search_enabled),
        "ready": settings.web_search_ready,
        "providers": providers,
        "message": (
            "已启用公开网页检索（Bing / 搜狗 / 360），检索结果会标注为网络参考资料。"
            if settings.web_search_ready
            else "未启用联网检索；展品识别只使用图像观察与模型知识。"
        ),
    }
