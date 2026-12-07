from __future__ import annotations

from pathlib import Path

from fastapi.testclient import TestClient

from app.services import storage


def _fake_legacy_doc() -> bytes:
    # OLE/Word 97-2003 signature plus inert bytes. The converter is monkeypatched
    # in this test, so the rest of the payload does not need to be valid Word.
    return storage.OLE_MAGIC + b"\x00" * 64


def _create_exhibition(client: TestClient) -> str:
    response = client.post(
        "/api/exhibitions",
        json={
            "title": "旧版文档测试",
            "mode": "personal",
            "theme": "旧版文档",
            "target_audience": "测试",
            "visual_style": "museum",
            "description": "",
        },
    )
    assert response.status_code == 201, response.text
    return response.json()["id"]


def test_legacy_doc_magic_bytes_use_word_converter(tmp_path, monkeypatch):
    path = tmp_path / "legacy.docx"
    path.write_bytes(_fake_legacy_doc())
    called: dict[str, str] = {}

    def fake_convert(source: Path) -> str:
        called["path"] = source.name
        return "知名卡通ip水豚噜噜\r\n第二段"

    monkeypatch.setattr(storage, "_extract_legacy_doc", fake_convert)
    text = storage.extract_document_text(path)
    assert called["path"] == "legacy.docx"
    assert text == "知名卡通ip水豚噜噜\n第二段"


def test_legacy_doc_upload_returns_extracted_text(client, monkeypatch):
    monkeypatch.setattr(storage, "_extract_legacy_doc", lambda _path: "知名卡通ip水豚噜噜")
    exhibition_id = ""
    try:
        exhibition_id = _create_exhibition(client)
        response = client.post(
            f"/api/exhibitions/{exhibition_id}/uploads",
            files=[("files", ("水豚噜噜.doc", _fake_legacy_doc(), "application/msword"))],
        )
        assert response.status_code == 200, response.text
        asset = response.json()["assets"][0]
        assert asset["asset_type"] == "document"
        assert asset["metadata"]["parse_status"] == "ok"
        assert asset["metadata"]["extracted_text"] == "知名卡通ip水豚噜噜"
    finally:
        if exhibition_id:
            cleanup = client.delete(f"/api/exhibitions/{exhibition_id}")
            assert cleanup.status_code == 200


def test_legacy_doc_failure_reports_specific_reason(tmp_path, monkeypatch):
    path = tmp_path / "broken.docx"
    path.write_bytes(_fake_legacy_doc())

    def fail(_path: Path) -> str:
        raise ValueError("检测到旧版 Word .doc 文件，但本机自动转换失败")

    monkeypatch.setattr(storage, "_extract_legacy_doc", fail)
    metadata = storage._inspect_asset(path, "document")
    assert metadata["parse_status"] == "error"
    assert "旧版 Word" in metadata["parse_error"]
