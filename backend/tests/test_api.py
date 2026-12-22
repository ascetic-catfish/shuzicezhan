from __future__ import annotations

import asyncio
import io
import math
from pathlib import Path

from PIL import Image

from conftest import wait_for_task
from app.services import staged_curation as staged_service
from app.core.config import settings
from app.services.storage import safe_unlink
from app.seed import seed


def make_image(color=(180, 120, 90)) -> bytes:
    buffer = io.BytesIO()
    Image.new("RGB", (320, 400), color).save(buffer, format="JPEG")
    return buffer.getvalue()


def make_docx(text: str) -> bytes:
    from docx import Document

    buffer = io.BytesIO()
    document = Document()
    document.add_heading("馆藏资料", level=1)
    document.add_paragraph(text)
    document.save(buffer)
    return buffer.getvalue()


def make_docx_sections(sections: list[tuple[str, str]]) -> bytes:
    from docx import Document

    buffer = io.BytesIO()
    document = Document()
    for title, body in sections:
        document.add_heading(title, level=1)
        document.add_paragraph(body)
    document.save(buffer)
    return buffer.getvalue()


def make_docx_paragraphs(paragraphs: list[str]) -> bytes:
    from docx import Document

    buffer = io.BytesIO()
    document = Document()
    for text in paragraphs:
        document.add_paragraph(text)
    document.save(buffer)
    return buffer.getvalue()


def make_pdf_pages(texts: list[str]) -> bytes:
    font_number = 3 + len(texts) * 2
    page_numbers = [3 + index * 2 for index in range(len(texts))]
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        (
            f"<< /Type /Pages /Kids [{' '.join(f'{number} 0 R' for number in page_numbers)}] "
            f"/Count {len(texts)} >>"
        ).encode("ascii"),
    ]
    for index, text in enumerate(texts):
        page_number = page_numbers[index]
        content_number = page_number + 1
        objects.append(
            (
                f"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
                f"/Resources << /Font << /F1 {font_number} 0 R >> >> /Contents {content_number} 0 R >>"
            ).encode("ascii")
        )
        stream = f"BT /F1 14 Tf 72 720 Td ({text}) Tj ET".encode("latin-1")
        objects.append(
            b"<< /Length " + str(len(stream)).encode("ascii") + b" >>\nstream\n" + stream + b"\nendstream"
        )
    objects.append(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")

    output = bytearray(b"%PDF-1.4\n")
    offsets = [0]
    for number, body in enumerate(objects, start=1):
        offsets.append(len(output))
        output.extend(f"{number} 0 obj\n".encode("ascii"))
        output.extend(body)
        output.extend(b"\nendobj\n")
    xref = len(output)
    output.extend(f"xref\n0 {len(objects) + 1}\n0000000000 65535 f \n".encode("ascii"))
    for offset in offsets[1:]:
        output.extend(f"{offset:010d} 00000 n \n".encode("ascii"))
    output.extend(
        f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode("ascii")
    )
    return bytes(output)


def make_pdf(text: str) -> bytes:
    return make_pdf_pages([text])


def create_exhibition(client, **overrides) -> dict:
    payload = {
        "title": "测试展览",
        "mode": "personal",
        "theme": "接口测试收藏",
        "target_audience": "测试观众",
        "visual_style": "museum",
        "target_exhibit_count": 2,
        "description": "用于自动化测试",
    }
    payload.update({key: value for key, value in overrides.items() if value is not None})
    for key, value in overrides.items():
        if value is None:
            payload.pop(key, None)
    response = client.post("/api/exhibitions", json=payload)
    assert response.status_code == 201, response.text
    return response.json()


def curate(client, exhibition_id: str, *, publish: bool = True) -> dict:
    current = client.get(f"/api/exhibitions/{exhibition_id}").json()
    if current["status"] == "published":
        return {"status": "succeeded", "result": {"exhibit_count": len(current["exhibits"])}}
    if current["status"] == "review_ready":
        task = client.get(f"/api/exhibitions/{exhibition_id}/tasks").json()[0]
    else:
        response = client.post(f"/api/exhibitions/{exhibition_id}/analyze")
        assert response.status_code == 202, response.text
        task = wait_for_task(client, response.json()["id"])
        assert task["status"] == "succeeded", task
    if publish:
        published = client.post(f"/api/exhibitions/{exhibition_id}/publish", json={"room_style": "museum"})
        assert published.status_code == 200, published.text
    return task


def test_health_and_provider_status_without_keys(client, monkeypatch):
    # The developer's .env may point the provider at the self-hosted TripoSR
    # service; this test asserts the "nothing configured" degradation, so pin
    # an unconfigured Tripo-API provider explicitly.
    monkeypatch.setattr(settings, "image_to_3d_provider", "tripo")
    monkeypatch.setattr(settings, "tripo_api_key", "")

    health = client.get("/api/health")
    assert health.status_code == 200
    assert health.json()["status"] == "ok"
    assert health.json()["database"] == "ok"
    assert health.json()["ai_mode"] == "mock"

    providers = client.get("/api/providers/status").json()
    assert providers["effective_mode"] == "mock"
    assert providers["llm"]["configured"] is False
    assert providers["image"]["configured"] is False
    assert "heritage" not in providers
    assert providers["image_to_3d"]["configured"] is False
    assert providers["image_to_3d"]["online"] is False


def test_personal_upload_curation_and_recuration_preserves_source(client):
    exhibition = create_exhibition(client, title="上传与重新策展", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("蓝莓熊.jpg", make_image(), "image/jpeg"))],
    )
    assert upload.status_code == 200, upload.text
    uploaded = upload.json()
    assert uploaded["count"] == 1
    assert uploaded["assets"][0]["source_type"] == "user_upload"

    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert detail["status"] == "published"
    assert len(detail["exhibits"]) == 1
    exhibit = detail["exhibits"][0]
    assert exhibit["title"] == "蓝莓熊"
    assert exhibit["cover"]["source_type"] == "user_upload"
    assert exhibit["original_metadata"]["material_map"]["images"] == [uploaded["assets"][0]["id"]]
    assert len(detail["sources"]) == 1
    assert detail["sources"][0]["title"] == "蓝莓熊.jpg"
    assert detail["sources"][0]["exhibit_id"] == exhibit["id"]
    assert "evidence" not in exhibit

    curate(client, exhibition_id)
    again = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert len(again["exhibits"]) == 1
    assert again["exhibits"][0]["cover"]["source_type"] == "user_upload"
    assert len(again["assets"]) == 1
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_obj_upload_is_converted_to_glb_and_assigned(client):
    exhibition = create_exhibition(client, title="OBJ 模型导入", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    obj = b"""v 0 0 0\nv 1 0 0\nv 0 1 0\nv 0 0 1\nf 1 2 3\nf 1 3 4\nf 1 2 4\nf 2 3 4\n"""
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("tetra.obj", obj, "text/plain"))],
    )
    assert upload.status_code == 200, upload.text
    result = upload.json()
    assert result["count"] == 1
    model = result["assets"][0]
    assert model["asset_type"] == "model"
    assert model["file_url"].endswith(".glb")
    assert model["metadata"]["converted_to_glb"] is True
    assert model["metadata"]["source_format"] == ".obj"

    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert detail["exhibits"][0]["model"]["id"] == model["id"]
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_model_pool_upload_is_capped_by_exhibit_count_and_manually_assignable(client):
    exhibition = create_exhibition(client, title="模型库手动关联", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("蓝莓熊.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert len(detail["exhibits"]) == 1
    exhibit = detail["exhibits"][0]

    obj = b"v 0 0 0\nv 1 0 0\nv 0 1 0\nv 0 0 1\nf 1 2 3\nf 1 3 4\nf 1 2 4\nf 2 3 4\n"

    # 模型库模式：模型总数不得多于展品总数（1 件展品拒绝 2 个模型）
    denied = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            ("files", ("one.obj", obj, "text/plain")),
            ("files", ("two.obj", obj, "text/plain")),
        ],
        data={"model_pool": "true"},
    )
    assert denied.status_code == 400, denied.text
    assert "不得多于展品总数" in denied.json()["detail"]

    # 数量合法时上传成功，但不自动关联到任何展品
    ok = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("single.obj", obj, "text/plain"))],
        data={"model_pool": "true"},
    )
    assert ok.status_code == 200, ok.text
    model = ok.json()["assets"][0]
    assert model["asset_type"] == "model"
    assert model["file_url"].endswith(".glb")
    assert model["exhibit_id"] is None

    # 模型库模式只收模型与配套文件
    mixed = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("notes.txt", "hello".encode("utf-8"), "text/plain"))],
        data={"model_pool": "true"},
    )
    assert mixed.status_code == 200, mixed.text
    assert mixed.json()["count"] == 0
    assert "只接受 3D 模型文件" in mixed.json()["errors"][0]["error"]

    # 手动勾选关联：PATCH 展品
    assigned = client.patch(
        f"/api/exhibits/{exhibit['id']}", json={"model_asset_id": model["id"]}
    )
    assert assigned.status_code == 200, assigned.text
    assert assigned.json()["model"]["id"] == model["id"]

    # 解除关联：模型保留在素材库，可再次关联
    unassigned = client.delete(f"/api/exhibits/{exhibit['id']}/model")
    assert unassigned.status_code == 200, unassigned.text
    assert unassigned.json()["model_asset_id"] is None
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert any(item["id"] == model["id"] for item in detail["assets"])
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_model_pool_auto_assign_matches_by_name(client):
    """AI 一键关联：文件名与展品标题对应的模型自动配对，把握不足的留空。"""
    exhibition = create_exhibition(client, title="模型库一键关联", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("蓝莓熊.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    added = client.post(
        f"/api/exhibitions/{exhibition_id}/exhibits",
        json={"title": "青花缠枝莲纹瓶"},
    )
    assert added.status_code == 201, added.text

    obj = b"v 0 0 0\nv 1 0 0\nv 0 1 0\nv 0 0 1\nf 1 2 3\nf 1 3 4\nf 1 2 4\nf 2 3 4\n"
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            ("files", ("青花缠枝莲纹瓶.obj", obj, "text/plain")),
            ("files", ("mystery_thing.obj", obj, "text/plain")),
        ],
        data={"model_pool": "true"},
    )
    assert upload.status_code == 200, upload.text
    names = {item["original_name"]: item for item in upload.json()["assets"]}
    assert len(names) == 2

    result = client.post(f"/api/exhibitions/{exhibition_id}/models/auto-assign")
    assert result.status_code == 200, result.text
    data = result.json()
    matched = [item for item in data["assigned"] if item["exhibit_title"] == "青花缠枝莲纹瓶"]
    assert len(matched) == 1
    assert matched[0]["model_name"] == "青花缠枝莲纹瓶.obj"
    # 名字对不上的模型不强行配对
    assert any("mystery" in item for item in data["unmatched_models"])

    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    refreshed = next(
        item for item in detail["exhibits"] if item["title"] == "青花缠枝莲纹瓶"
    )
    assert refreshed["model_asset_id"] == matched[0]["model_id"]
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_inactive_model_in_exhibit_set_can_be_reassociated(client):
    """展品素材集里的非当前模型（历史遗留 exhibit_id）应视为未关联，可被其他展品关联。

    复现路径：同一展品先后上传/生成多个模型，旧模型保留 asset.exhibit_id
    但已不是 exhibit.model_asset_id；此时不得把它当作"已属于其他展品"拒绝。
    """
    exhibition = create_exhibition(client, title="非活跃模型可重关联", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("蓝莓熊.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    first = detail["exhibits"][0]
    second = client.post(
        f"/api/exhibitions/{exhibition_id}/exhibits",
        json={"title": "手动新增展品"},
    )
    assert second.status_code == 201, second.text
    second = second.json()

    obj = b"v 0 0 0\nv 1 0 0\nv 0 1 0\nv 0 0 1\nf 1 2 3\nf 1 3 4\nf 1 2 4\nf 2 3 4\n"
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            ("files", ("old_model.obj", obj, "text/plain")),
            ("files", ("new_model.obj", obj, "text/plain")),
        ],
        data={"exhibit_id": first["id"]},
    )
    assert upload.status_code == 200, upload.text
    old_model, new_model = upload.json()["assets"][0], upload.json()["assets"][1]
    # 展品抽屉上传路径：最新模型成为当前模型，旧模型退居素材集
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    refreshed_first = next(item for item in detail["exhibits"] if item["id"] == first["id"])
    assert refreshed_first["model_asset_id"] == new_model["id"]
    assert old_model["exhibit_id"] == first["id"]

    # 旧模型不再是任何展品的当前模型：另一件展品可以直接关联（修复归属）
    rebind = client.patch(
        f"/api/exhibits/{second['id']}", json={"model_asset_id": old_model["id"]}
    )
    assert rebind.status_code == 200, rebind.text
    assert rebind.json()["model_asset_id"] == old_model["id"]

    # 当前模型（正被第一件展品展出）仍然拒绝抢占
    conflict = client.patch(
        f"/api/exhibits/{second['id']}", json={"model_asset_id": new_model["id"]}
    )
    assert conflict.status_code == 400, conflict.text
    assert "正被展品" in conflict.json()["detail"]

    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    refreshed_first = next(item for item in detail["exhibits"] if item["id"] == first["id"])
    refreshed_second = next(item for item in detail["exhibits"] if item["id"] == second["id"])
    assert refreshed_first["model_asset_id"] == new_model["id"]
    assert refreshed_second["model_asset_id"] == old_model["id"]
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_export_then_import_restores_files_and_exhibits(client, data_dir):
    exhibition = create_exhibition(client, title="导出导入测试", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("档案照片.jpg", make_image((90, 140, 170)), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    exhibit_id = detail["exhibits"][0]["id"]
    exported = client.get(f"/api/exhibitions/{exhibition_id}/export?include_files=true").json()
    assert exported["format"] == "digital-curation-platform/v1"
    assert any(item.get("content_base64") for item in exported["assets_with_content"])

    imported = client.post("/api/exhibitions/import", json=exported)
    assert imported.status_code == 201, imported.text
    copy = imported.json()
    assert copy["id"] != exhibition_id
    assert len(copy["exhibits"]) == 1
    assert len(copy["assets"]) == 1
    assert copy["exhibits"][0]["cover"] is not None

    file_url = copy["assets"][0]["file_url"]
    served = client.get(file_url)
    assert served.status_code == 200
    assert len(served.content) > 100
    assert (data_dir / "uploads").exists()

    client.delete(f"/api/exhibitions/{exhibition_id}")
    client.delete(f"/api/exhibitions/{copy['id']}")


def test_single_exhibit_regeneration_keeps_other_exhibits(client):
    exhibition = create_exhibition(client, title="单件重生成测试", target_exhibit_count=2)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            ("files", ("甲.jpg", make_image((190, 100, 90)), "image/jpeg")),
            ("files", ("乙.jpg", make_image((90, 160, 120)), "image/jpeg")),
        ],
    )
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    first, second = detail["exhibits"]
    response = client.post(f"/api/exhibits/{first['id']}/regenerate", json={"scope": "text"})
    assert response.status_code == 200, response.text
    assert "text" in response.json()["result"]["changed"]

    after = client.get(f"/api/exhibitions/{exhibition_id}").json()
    first_after = next(item for item in after["exhibits"] if item["id"] == first["id"])
    second_after = next(item for item in after["exhibits"] if item["id"] == second["id"])
    assert first_after["introduction"] != first["introduction"]
    assert second_after["introduction"] == second["introduction"]
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_style_switch_and_generation_records(client):
    exhibition = create_exhibition(client, title="风格切换测试", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("展品.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    response = client.post(f"/api/exhibitions/{exhibition_id}/style", json={"room_style": "tech"})
    assert response.status_code == 200
    assert response.json()["room_style"] == "tech"
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert detail["room_style"] == "tech"
    records = client.get(f"/api/exhibitions/{exhibition_id}/generation-records").json()
    assert records and records[0]["status"].startswith("succeeded")
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_all_six_room_styles_persist(client):
    exhibition = create_exhibition(client, title="六种展厅风格测试", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("展品.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    for style in ("minimal", "chinese", "tech", "gallery", "campus", "museum"):
        response = client.post(f"/api/exhibitions/{exhibition_id}/style", json={"room_style": style})
        assert response.status_code == 200, response.text
        assert response.json()["room_style"] == style
        detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
        assert detail["room_style"] == style
        assert detail["visual_style"] == style
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_document_upload_parses_txt_docx_and_pdf(client):
    exhibition = create_exhibition(client, title="文档解析验收", target_exhibit_count=4)
    exhibition_id = exhibition["id"]
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            ("files", ("说明.txt", "这是一段用于测试的展览说明文字。\n\n第二段介绍了一件纪念物。".encode("utf-8"), "text/plain")),
            ("files", ("藏品说明.docx", make_docx("青瓷杯来自地方博物馆的公开教育资料。"), "application/vnd.openxmlformats-officedocument.wordprocessingml.document")),
            ("files", ("馆藏档案.pdf", make_pdf("Museum archive record for a bronze vessel"), "application/pdf")),
        ],
    )
    assert upload.status_code == 200, upload.text
    uploaded = upload.json()
    assert uploaded["count"] == 3
    assert not uploaded["errors"]
    extracted = {item["original_name"]: item["metadata"].get("extracted_text", "") for item in uploaded["assets"]}
    assert "测试的展览说明文字" in extracted["说明.txt"]
    assert "青瓷杯" in extracted["藏品说明.docx"]
    assert "Museum archive record" in extracted["馆藏档案.pdf"]

    curate(client, exhibition_id, publish=False)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    source_titles = {item["title"] for item in detail["sources"]}
    assert all(any(title.startswith(source_title) for title in source_titles) for source_title in {"说明.txt", "藏品说明.docx", "馆藏档案.pdf"})
    assert len(detail["exhibits"]) == 4
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_single_line_txt_docx_and_pdf_keep_item_boundaries(client):
    formats = [
        (
            "单换行文本",
            "展品一：蓝莓熊\n这是一只陪伴多年的毛绒熊。\n"
            "展品二：青瓷杯\n杯身保留着地方博物馆教育资料中的纹样描述。\n"
            "展品三：木刻版画\n版画记录了校园社团的日常活动。",
            "说明.txt",
            "text/plain",
        ),
        (
            "分段Word",
            make_docx_sections(
                [
                    ("展品一：蓝莓熊", "这是一只陪伴多年的毛绒熊。"),
                    ("展品二：青瓷杯", "杯身保留着地方博物馆教育资料中的纹样描述。"),
                    ("展品三：木刻版画", "版画记录了校园社团的日常活动。"),
                ]
            ),
            "藏品资料.docx",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        ),
        (
            "多页PDF",
            make_pdf_pages(
                [
                    "Exhibit 1: Blueberry Bear. A companion plush toy.",
                    "Exhibit 2: Celadon Cup. A museum education reference.",
                    "Exhibit 3: Woodcut Print. A campus life record.",
                ]
            ),
            "archive.pdf",
            "application/pdf",
        ),
    ]
    for label, content, filename, mime_type in formats:
        exhibition = create_exhibition(client, title=label, target_exhibit_count=3)
        exhibition_id = exhibition["id"]
        upload = client.post(
            f"/api/exhibitions/{exhibition_id}/uploads",
            files=[("files", (filename, content.encode("utf-8") if isinstance(content, str) else content, mime_type))],
        )
        assert upload.status_code == 200, upload.text
        curate(client, exhibition_id, publish=False)
        detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
        assert len(detail["exhibits"]) == 3, (label, detail["generation_notes"])
        assert len(detail["sources"]) == 3
        assert all(source["exhibit_id"] for source in detail["sources"])
        if label != "多页PDF":
            assert {exhibit["title"] for exhibit in detail["exhibits"]} == {
                "展品一：蓝莓熊",
                "展品二：青瓷杯",
                "展品三：木刻版画",
            }
        client.delete(f"/api/exhibitions/{exhibition_id}")


def test_document_metadata_does_not_consume_exhibit_slots(client):
    exhibition = create_exhibition(client, title="校园青铜器", target_exhibit_count=None)
    exhibition_id = exhibition["id"]
    document = make_docx_paragraphs(
        [
            "展览主题：校园里的青铜器",
            "",
            "展品1：铜镜",
            "已知资料：铜镜是古人整理仪容时使用的器物。部分铜镜背面带有纹饰。具体年代和出土地点待补充。",
            "",
            "展品2：铜鼎",
            "已知资料：鼎是古代常见的器物之一，可以用于烹饪、祭祀等场合。不同历史时期的鼎在形制和用途上有差异。当前资料未提供本件铜鼎的具体年代。",
            "",
            "展品3：铜铃",
            "已知资料：铃是可以发声的器物。当前资料未提供本件铜铃的年代、用途和出土地点。",
            "",
        ]
    )
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            (
                "files",
                (
                    "qingtongqi.docx",
                    document,
                    "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                ),
            )
        ],
    )
    assert upload.status_code == 200, upload.text
    curate(client, exhibition_id, publish=False)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    titles = [item["title"] for item in detail["exhibits"]]
    assert titles == ["展品1：铜镜", "展品2：铜鼎", "展品3：铜铃"]
    assert all("展览主题" not in title for title in titles)
    assert detail["target_exhibit_count"] == 3
    assert detail["generation_notes"]["target_mode"] == "auto"
    assert detail["generation_notes"]["partial"] is False
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_auto_mode_without_materials_fails_explicitly(client):
    exhibition = create_exhibition(client, title="无素材自动识别", target_exhibit_count=None)
    exhibition_id = exhibition["id"]
    response = client.post(f"/api/exhibitions/{exhibition_id}/analyze")
    assert response.status_code == 202, response.text
    task = wait_for_task(client, response.json()["id"])
    assert task["status"] == "failed"
    assert "没有可用于策展" in task["error"]
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert detail["status"] == "failed"
    assert detail["exhibits"] == []
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_image_and_document_are_both_used_and_sources_are_bound(client):
    exhibition = create_exhibition(client, title="混合素材", target_exhibit_count=3)
    exhibition_id = exhibition["id"]
    document = (
        "展品一：蓝莓熊\n这是一只陪伴多年的毛绒熊。\n"
        "展品二：青瓷杯\n杯身保留了地方博物馆资料。\n"
        "展品三：木刻版画\n版画记录了校园活动。"
    )
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            ("files", ("封面.jpg", make_image(), "image/jpeg")),
            ("files", ("展览资料.txt", document.encode("utf-8"), "text/plain")),
        ],
    )
    assert upload.status_code == 200, upload.text
    curate(client, exhibition_id, publish=False)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert len(detail["exhibits"]) == 3
    assert detail["exhibits"][0]["cover"]["original_name"] == "封面.jpg"
    assert any(source["title"].startswith("展览资料.txt") for source in detail["sources"])
    assert all(source["exhibit_id"] for source in detail["sources"])
    assert len(detail["assets"]) == 2
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_corrupt_document_is_filtered_without_leaking_paths(client):
    exhibition = create_exhibition(client, title="损坏文档", target_exhibit_count=2)
    exhibition_id = exhibition["id"]
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[
            (
                "files",
                (
                    "损坏.docx",
                    b"not-a-valid-docx",
                    "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                ),
            )
        ],
    )
    assert upload.status_code == 200, upload.text
    assert upload.json()["assets"][0]["metadata"]["parse_status"] == "error"
    response = client.post(f"/api/exhibitions/{exhibition_id}/analyze")
    assert response.status_code == 202, response.text
    task = wait_for_task(client, response.json()["id"])
    assert task["status"] == "failed"
    assert "损坏.docx" in task["error"] and "解析失败" in task["error"]
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert detail["exhibits"] == []
    serialized = str(detail)
    assert "D:\\" not in serialized and "/home/" not in serialized
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_blank_document_reports_empty_text_not_missing_upload(client):
    exhibition = create_exhibition(client, title="空白文档", target_exhibit_count=2)
    exhibition_id = exhibition["id"]
    upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("空白.txt", b" \n\t\r\n", "text/plain"))],
    )
    assert upload.status_code == 200, upload.text
    assert upload.json()["assets"][0]["metadata"]["parse_status"] == "empty"
    response = client.post(f"/api/exhibitions/{exhibition_id}/analyze")
    assert response.status_code == 202, response.text
    task = wait_for_task(client, response.json()["id"])
    assert task["status"] == "failed"
    assert "空白.txt" in task["error"] and "没有可用文本" in task["error"]
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert detail["exhibits"] == []
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_reorder_requires_complete_unique_list(client):
    exhibition = create_exhibition(client, title="布展位置测试", target_exhibit_count=3)
    exhibition_id = exhibition["id"]
    client.post(f"/api/exhibitions/{exhibition_id}/uploads", files=[
        ("files", (f"展品{i}.jpg", make_image((140 + i * 10, 120, 90)), "image/jpeg"))
        for i in range(3)
    ])
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    original_ids = [item["id"] for item in detail["exhibits"]]

    invalid = client.post(
        f"/api/exhibitions/{exhibition_id}/reorder",
        json={"exhibit_ids": original_ids[:2]},
    )
    assert invalid.status_code == 400

    reversed_ids = list(reversed(original_ids))
    reordered = client.post(
        f"/api/exhibitions/{exhibition_id}/reorder",
        json={"exhibit_ids": reversed_ids},
    )
    assert reordered.status_code == 200, reordered.text
    after_reorder = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert [item["id"] for item in after_reorder["exhibits"]] == reversed_ids
    assert [item["display_order"] for item in after_reorder["exhibits"]] == [0, 1, 2]
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_seed_repairs_missing_demo_files(client, data_dir):
    exhibition_id = asyncio.run(seed())
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    image = next(item for item in detail["assets"] if item["asset_type"] == "image")
    path = data_dir / "uploads" / image["file_url"].rsplit("/", 1)[-1]
    assert path.exists()
    assert image["file_available"] is True

    path.unlink()
    asyncio.run(seed())
    assert path.exists()
    served = client.get(image["file_url"])
    assert served.status_code == 200
    assert len(served.content) > 100
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_safe_unlink_retries_transient_windows_lock(tmp_path, monkeypatch):
    target = tmp_path / "locked.jpg"
    target.write_bytes(b"x")
    original = Path.unlink
    calls = {"count": 0}

    def flaky(self, *args, **kwargs):
        if self == target and calls["count"] == 0:
            calls["count"] += 1
            raise PermissionError(32, "locked", str(self))
        return original(self, *args, **kwargs)

    monkeypatch.setattr(Path, "unlink", flaky)
    assert safe_unlink(target, attempts=2, delay_seconds=0)
    assert not target.exists()


def test_upload_errors_are_persisted_and_visible_after_curation(client):
    exhibition = create_exhibition(client, title="上传错误提示", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    failed = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("无法识别.exe", b"not-supported", "application/octet-stream"))],
    )
    assert failed.status_code == 200, failed.text
    assert failed.json()["errors"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("可用图片.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert detail["generation_notes"]["upload_errors"][0]["file"] == "无法识别.exe"
    assert any("上传失败" in warning for warning in detail["generation_notes"]["warnings"])
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_image_api_failure_leaves_white_placeholder_state(client, monkeypatch):
    class FailingImageAdapter:
        async def generate(self, *_args, **_kwargs):
            raise RuntimeError("simulated image failure")

    monkeypatch.setattr(staged_service, "get_image_adapter", lambda: FailingImageAdapter())
    monkeypatch.setattr(staged_service.settings, "ark_api_key", "test-invalid-key")
    monkeypatch.setattr(staged_service.settings, "ai_mode", "auto")
    exhibition = create_exhibition(client, title="图片失败回退", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("无图说明.txt", "一件没有图片的展品说明。".encode("utf-8"), "text/plain"))],
    )
    curate(client, exhibition_id, publish=False)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    exhibit = detail["exhibits"][0]
    assert exhibit["cover"] is None
    assert exhibit["images"] == []
    assert exhibit["displayable"]["ok"] is False
    assert any("图片生成失败" in warning for warning in detail["generation_notes"]["warnings"])
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_single_image_regeneration_without_ai_keeps_existing_material(client):
    exhibition = create_exhibition(client, title="单件封面替换", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("展品.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    before = client.get(f"/api/exhibitions/{exhibition_id}").json()
    old_asset_id = before["exhibits"][0]["cover_asset_id"]
    response = client.post(
        f"/api/exhibits/{before['exhibits'][0]['id']}/regenerate",
        json={"scope": "image"},
    )
    assert response.status_code == 200, response.text
    after = client.get(f"/api/exhibitions/{exhibition_id}").json()
    # Without an AI image service there is no fake poster fallback: the existing
    # user material stays untouched and the response explains why.
    assert len(after["assets"]) == 1
    assert after["exhibits"][0]["cover_asset_id"] == old_asset_id
    assert any("未配置可用的 AI 图片服务" in message for message in response.json()["result"]["messages"])
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_reorder_and_delete_update_display_order(client):
    exhibition = create_exhibition(client, title="保留手动位置", target_exhibit_count=3)
    exhibition_id = exhibition["id"]
    client.post(f"/api/exhibitions/{exhibition_id}/uploads", files=[
        ("files", (f"展品{i}.jpg", make_image((140 + i * 10, 120, 90)), "image/jpeg"))
        for i in range(3)
    ])
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    ids = [item["id"] for item in detail["exhibits"]]
    reordered = client.post(
        f"/api/exhibitions/{exhibition_id}/reorder",
        json={"exhibit_ids": list(reversed(ids))},
    )
    assert reordered.status_code == 200, reordered.text
    after_reorder = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert [item["id"] for item in after_reorder["exhibits"]] == list(reversed(ids))

    deleted = client.delete(f"/api/exhibits/{ids[1]}")
    assert deleted.status_code == 200, deleted.text
    after_delete = client.get(f"/api/exhibitions/{exhibition_id}").json()
    assert len(after_delete["exhibits"]) == 2
    assert [item["display_order"] for item in after_delete["exhibits"]] == [0, 1]
    client.delete(f"/api/exhibitions/{exhibition_id}")


def test_batch_upload_size_limit_is_enforced(client, monkeypatch):
    monkeypatch.setattr(settings, "max_batch_upload_mb", 1)
    exhibition = create_exhibition(client, title="批量上限", target_exhibit_count=1)
    response = client.post(
        f"/api/exhibitions/{exhibition['id']}/uploads",
        files=[("files", ("过大资料.txt", b"x" * 1_200_000, "text/plain"))],
    )
    assert response.status_code == 413
    client.delete(f"/api/exhibitions/{exhibition['id']}")

def test_config_reports_large_upload_limits(client):
    response = client.get("/api/config")
    assert response.status_code == 200
    data = response.json()
    assert data["max_upload_mb"] >= 512
    assert data["max_batch_upload_mb"] >= 2048
    assert data["max_files_per_upload"] >= 100
    assert ".glb" in data["allowed_extensions"]
    assert ".txt" in data["allowed_extensions"]
    assert data["web_search"]["enabled"] in {True, False}


def test_upload_over_40mb_is_accepted(client):
    # The former hard limit was 40MB. A 41MB text file is small enough for a
    # regression test but proves the larger streaming path works end to end.
    payload = b"x" * (41 * 1024 * 1024)
    exhibition = create_exhibition(client, title="大文件上传", target_exhibit_count=1)
    try:
        response = client.post(
            f"/api/exhibitions/{exhibition['id']}/uploads",
            files=[("files", ("超40MB资料.txt", payload, "text/plain"))],
        )
        assert response.status_code == 200, response.text
        data = response.json()
        assert data["count"] == 1, data
        asset = data["assets"][0]
        assert asset["size_bytes"] > 40 * 1024 * 1024
        assert asset["metadata"]["text_truncated"] is True
        assert asset["metadata"]["text_length"] > 40 * 1024 * 1024
        assert asset["metadata"]["stored_text_length"] <= settings.document_text_limit
        assert asset["file_available"] is True
    finally:
        client.delete(f"/api/exhibitions/{exhibition['id']}")


def test_unhandled_error_handler_keeps_cors_headers():
    from starlette.requests import Request

    from app.main import unhandled_exception_handler

    scope = {
        "type": "http",
        "http_version": "1.1",
        "method": "POST",
        "path": "/api/exhibits/x/images/search/s/attach",
        "raw_path": b"/api/exhibits/x/images/search/s/attach",
        "query_string": b"",
        "scheme": "http",
        "server": ("127.0.0.1", 8000),
        "client": ("127.0.0.1", 50000),
        "headers": [(b"origin", b"http://127.0.0.1:3000")],
    }
    response = asyncio.run(unhandled_exception_handler(Request(scope), RuntimeError("boom")))
    assert response.status_code == 500
    # 没有这两个头，浏览器会把 500 当成网络失败，只显示 "Failed to fetch"
    assert response.headers["access-control-allow-origin"] == "http://127.0.0.1:3000"
    assert response.headers["access-control-allow-credentials"] == "true"
    assert "失败" in response.body.decode("utf-8") or "出错" in response.body.decode("utf-8")


def test_exhibit_upload_and_generation_share_model_quota(client):
    exhibition = create_exhibition(client, title="模型总数配额", target_exhibit_count=1)
    exhibition_id = exhibition["id"]
    client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("蓝莓熊.jpg", make_image(), "image/jpeg"))],
    )
    curate(client, exhibition_id)
    detail = client.get(f"/api/exhibitions/{exhibition_id}").json()
    exhibit = detail["exhibits"][0]
    obj = b"v 0 0 0\nv 1 0 0\nv 0 1 0\nv 0 0 1\nf 1 2 3\nf 1 3 4\nf 1 2 4\nf 2 3 4\n"

    first = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("single.obj", obj, "text/plain"))],
        data={"exhibit_id": exhibit["id"]},
    )
    assert first.status_code == 200, first.text
    assert first.json()["count"] == 1

    # 展品抽屉单件上传同样受模型总数上限约束。
    denied_upload = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", ("extra.obj", obj, "text/plain"))],
        data={"exhibit_id": exhibit["id"]},
    )
    assert denied_upload.status_code == 400, denied_upload.text
    assert "删除多余模型" in denied_upload.json()["detail"]

    # 满额时生成新模型（当前不是 AI 推断模型，会净增 1 个）同样被拦截。
    denied_generate = client.post(
        f"/api/exhibits/{exhibit['id']}/model/generate",
        json={"asset_id": exhibit["cover"]["id"]},
    )
    assert denied_generate.status_code == 400, denied_generate.text
    assert "删除多余模型" in denied_generate.json()["detail"]
    client.delete(f"/api/exhibitions/{exhibition_id}")
