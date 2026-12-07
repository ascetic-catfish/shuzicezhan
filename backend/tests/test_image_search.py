from __future__ import annotations

import asyncio
import json
from html import escape

import httpx
import pytest

from app.services import image_search
from app.services.image_search import (
    _parse_bing_images,
    _parse_so_images,
    download_image_candidate,
    is_public_image_url,
)


def _bing_fixture(rows: list[dict]) -> str:
    anchors = []
    for row in rows:
        data = dict(row)
        href = data.pop("href", "#")
        payload = escape(json.dumps(data, ensure_ascii=False), quote=True)
        anchors.append(f'<a class="iusc" m="{payload}" href="{href}"></a>')
    return "<html><body>" + "".join(anchors) + "</body></html>"


def test_bing_image_parser_extracts_sources_and_rejects_private_urls():
    html = _bing_fixture(
        [
            {
                "murl": "https://cdn.example.com/miku.jpg",
                "purl": "https://example.com/miku",
                "turl": "https://th.bing.com/thumb.jpg",
                "desc": "初音未来 官方形象",
            },
            {
                "murl": "http://127.0.0.1/private.jpg",
                "purl": "http://localhost/private",
                "desc": "should not appear",
            },
            {
                "murl": "https://cdn.example.com/animated.gif",
                "purl": "https://example.com/gif",
                "desc": "gif should be skipped",
            },
            {
                "murl": "https://img.7788.com/watermarked.jpg",
                "purl": "https://www.7788.com/item/1",
                "desc": "watermark marketplace should be skipped",
            },
        ]
    )
    results = _parse_bing_images(html)
    assert len(results) == 1
    assert results[0]["image_url"] == "https://cdn.example.com/miku.jpg"
    assert results[0]["page_url"] == "https://example.com/miku"
    assert results[0]["provider"] == "bing"
    assert results[0]["title"] == "初音未来 官方形象"


def test_bing_image_parser_reads_expected_size_and_drops_tiny_images():
    html = _bing_fixture(
        [
            {
                "murl": "https://cdn.example.com/big.jpg",
                "purl": "https://example.com/big",
                "desc": "大图",
                "href": "/images/search?view=detailV2&expw=1600&exph=1200&q=miku",
            },
            {
                "murl": "https://cdn.example.com/tiny.jpg",
                "purl": "https://example.com/tiny",
                "desc": "缩略图，不该进入候选",
                "href": "/images/search?view=detailV2&expw=120&exph=90&q=miku",
            },
        ]
    )
    results = _parse_bing_images(html)
    assert [item["image_url"] for item in results] == ["https://cdn.example.com/big.jpg"]
    assert (results[0]["width"], results[0]["height"]) == (1600, 1200)


def test_so_image_parser_reads_json_list():
    results = _parse_so_images(
        {
            "list": [
                {
                    "img": "https://img.example.com/a.jpg",
                    "thumb": "https://img.example.com/a-thumb.jpg",
                    "link": "https://example.com/article",
                    "title": "示例图片",
                    "width": 1200,
                    "height": 800,
                },
                {"img": "file:///etc/passwd", "title": "bad"},
            ]
        }
    )
    assert len(results) == 1
    assert results[0]["provider"] == "so"
    assert results[0]["width"] == 1200


@pytest.mark.parametrize(
    ("url", "expected"),
    [
        ("https://example.com/a.jpg", True),
        ("http://127.0.0.1/a.jpg", False),
        ("http://localhost/a.jpg", False),
        ("http://192.168.1.20/a.jpg", False),
        ("http://10.0.0.1/a.jpg", False),
        ("http://[::1]/a.jpg", False),
        ("file:///C:/secret.jpg", False),
        ("https://user:pass@example.com/a.jpg", False),
        ("ftp://example.com/a.jpg", False),
        ("https://intranet.local/a.jpg", False),
    ],
)
def test_public_image_url_guard(url, expected):
    assert is_public_image_url(url) is expected


def test_search_web_images_disabled_returns_clear_unavailable(monkeypatch):
    monkeypatch.setattr(image_search.settings, "image_search_enabled", False)
    result = asyncio.run(image_search.search_web_images(["任何关键词"]))
    assert result["available"] is False
    assert "未启用" in result["errors"][0]


def test_download_rejects_private_target_before_network():
    with pytest.raises(ValueError, match="公网"):
        asyncio.run(
            download_image_candidate(
                {
                    "image_url": "http://127.0.0.1/secret.jpg",
                    "page_url": "http://127.0.0.1/",
                }
            )
        )


def test_image_search_status_reports_provider_names():
    status = image_search.image_search_status()
    assert "providers" in status
    assert "enabled" in status
    assert status["providers"]


def test_dedupe_caps_single_site_and_boosts_title_match():
    items = [
        {
            "image_url": f"https://same.example.com/{index}.jpg",
            "page_url": f"https://same.example.com/page/{index}",
            "thumbnail_url": "",
            "title": "蓝莓熊 正面" if index == 0 else "风景",
            "site": "same.example.com",
            "provider": "bing",
            "width": 800,
            "height": 600,
        }
        for index in range(5)
    ]
    result = image_search._dedupe(items, 9, ["蓝莓熊"])
    assert len(result) == 3
    assert result[0]["title"] == "蓝莓熊 正面"


def _fake_search(queries, limit=None, batch=0):
    return {
        "queries": list(queries),
        "batch": batch,
        "providers": ["bing"],
        "errors": [],
        "results": [
            {
                "image_url": f"https://img.example.com/{index}.jpg",
                "page_url": f"https://example.com/page/{index}",
                "thumbnail_url": f"https://img.example.com/thumb/{index}.jpg",
                "title": f"示例图片 {index}",
                "site": "example.com",
                "provider": "bing",
                "width": 800,
                "height": 600,
            }
            for index in range(3)
        ],
    }


def test_candidate_batch_hides_raw_urls_and_dedupes(monkeypatch):
    from app.services import image_search_candidates as candidates

    async def fake_search(queries, limit=None, batch=0):
        return _fake_search(queries, limit, batch)

    async def never_safe(_url):
        return False

    candidates._SESSIONS.clear()
    candidates._RECENT.clear()
    monkeypatch.setattr(candidates, "search_web_images", fake_search)
    monkeypatch.setattr(candidates, "is_safe_remote_image_url", never_safe)

    first = asyncio.run(
        candidates.create_candidate_batch(
            exhibition_id="ex-candidates",
            exhibit_id="exhibit-candidates",
            queries=["示例图片"],
            batch=0,
        )
    )
    assert len(first["candidates"]) == 3
    assert first["candidates"][0]["id"] == "C1"
    assert all("image_url" not in item for item in first["candidates"])
    assert all(item["thumb_url"].startswith("https://img.example.com/thumb/") for item in first["candidates"])

    candidate = candidates.get_candidate(first["session_id"], "exhibit-candidates", "C1")
    assert candidate["image_url"] == "https://img.example.com/0.jpg"
    candidates.mark_candidate_attached(first["session_id"], "exhibit-candidates", "C1", "asset-1")
    with pytest.raises(candidates.SearchSessionError):
        candidates.get_candidate(first["session_id"], "exhibit-candidates", "C1")

    second = asyncio.run(
        candidates.create_candidate_batch(
            exhibition_id="ex-candidates",
            exhibit_id="exhibit-candidates",
            queries=["示例图片"],
            batch=1,
        )
    )
    # The same URLs are not offered twice across batches.
    assert second["candidates"] == []
    assert second["available"] is False


def test_candidate_session_is_bound_to_one_exhibit(monkeypatch):
    from app.services import image_search_candidates as candidates

    async def fake_search(queries, limit=None, batch=0):
        return _fake_search(queries, limit, batch)

    async def never_safe(_url):
        return False

    candidates._SESSIONS.clear()
    candidates._RECENT.clear()
    monkeypatch.setattr(candidates, "search_web_images", fake_search)
    monkeypatch.setattr(candidates, "is_safe_remote_image_url", never_safe)
    result = asyncio.run(
        candidates.create_candidate_batch(
            exhibition_id="ex-bound",
            exhibit_id="exhibit-a",
            queries=["示例图片"],
        )
    )
    with pytest.raises(candidates.SearchSessionError, match="不属于当前展品"):
        candidates.get_candidate(result["session_id"], "exhibit-b", "C1")


def test_ascii_header_percent_encodes_chinese_page_url():
    header = image_search._ascii_header("https://v.qq.com/x/cover/奶龙大笑.html")
    assert header.isascii()
    assert "%E5%A5%B6%E9%BE%99" in header
    assert image_search._ascii_header("  ") == ""


def test_candidate_referers_falls_back_to_origin_then_none():
    referers = image_search._candidate_referers(
        {"page_url": "https://www.bilibili.com/video/奶龙"},
        "https://i1.hdslb.com/bfs/a.jpg",
    )
    assert referers[0].isascii()
    assert referers[1] == "https://i1.hdslb.com/"
    assert referers[-1] == ""


class _FakeResponse:
    def __init__(self, status_code, url="https://i1.hdslb.com/bfs/a.jpg"):
        self.status_code = status_code
        self.headers = {"content-type": "image/jpeg", "content-length": "8"}
        self.url = httpx.URL(url)

    def raise_for_status(self):
        if self.status_code >= 400:
            raise httpx.HTTPStatusError(
                f"HTTP {self.status_code}",
                request=httpx.Request("GET", self.url),
                response=self,
            )

    async def aiter_bytes(self, size=0):
        yield b"\xff\xd8\xff\xd9"


class _FakeStream:
    def __init__(self, response):
        self._response = response

    async def __aenter__(self):
        return self._response

    async def __aexit__(self, *exc):
        return False


class _FakeClient:
    def __init__(self, statuses, seen):
        self._statuses = list(statuses)
        self._seen = seen

    def stream(self, method, url, headers=None):
        self._seen.append((url, dict(headers or {})))
        return _FakeStream(_FakeResponse(self._statuses.pop(0)))


class _FakeClientCtx:
    def __init__(self, client):
        self._client = client

    async def __aenter__(self):
        return self._client

    async def __aexit__(self, *exc):
        return False


def test_download_retries_past_hotlink_and_reports_readable_error(monkeypatch):
    seen: list[tuple[str, dict]] = []

    async def always_safe(_url):
        return True

    monkeypatch.setattr(image_search, "is_safe_remote_image_url", always_safe)
    monkeypatch.setattr(
        image_search.httpx,
        "AsyncClient",
        lambda **_kwargs: _FakeClientCtx(_FakeClient([403, 403, 403], seen)),
    )
    with pytest.raises(ValueError, match="防盗链"):
        asyncio.run(
            image_search.download_image_candidate(
                {
                    "image_url": "https://i1.hdslb.com/bfs/a.jpg",
                    "page_url": "https://www.bilibili.com/video/奶龙",
                }
            )
        )
    assert len(seen) == 3
    assert all(url.isascii() for url, _ in seen)
    assert seen[0][1]["Referer"].isascii()
    assert seen[-1][1] == {}


def test_download_status_messages_are_chinese():
    assert "防盗链" in image_search._download_status_message(403)
    assert "失效" in image_search._download_status_message(404)
    assert "HTTP 429" in image_search._download_status_message(429)
