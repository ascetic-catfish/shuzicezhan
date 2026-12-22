from __future__ import annotations

import io

from PIL import Image

from conftest import wait_for_task
from app.core.config import settings
from app.services.storage import upload_limit_bytes


def make_image(color=(180, 120, 90)) -> bytes:
    buffer = io.BytesIO()
    Image.new("RGB", (320, 400), color).save(buffer, format="JPEG")
    return buffer.getvalue()


def make_glb() -> bytes:
    import trimesh

    scene = trimesh.Scene(trimesh.creation.box(extents=(0.4, 0.4, 0.6)))
    return scene.export(file_type="glb")


def make_exhibition(client, theme: str, *, mode: str = "personal", style: str = "museum") -> dict:
    response = client.post(
        "/api/exhibitions",
        json={
            "title": "未命名展览",
            "mode": mode,
            "theme": theme,
            "target_audience": "对个人收藏与生活叙事感兴趣的公众",
            "visual_style": style,
            "description": "",
            "flow": "staged",
        },
    )
    assert response.status_code == 201, response.text
    return response.json()


def upload(client, exhibition_id: str, files: list[tuple[str, bytes, str]]) -> dict:
    response = client.post(
        f"/api/exhibitions/{exhibition_id}/uploads",
        files=[("files", (name, content, mime)) for name, content, mime in files],
    )
    assert response.status_code == 200, response.text
    return response.json()


def analyze(client, exhibition_id: str) -> dict:
    response = client.post(f"/api/exhibitions/{exhibition_id}/analyze")
    assert response.status_code == 202, response.text
    task = wait_for_task(client, response.json()["id"], timeout=40.0)
    assert task["status"] == "succeeded", task
    return task


def detail(client, exhibition_id: str) -> dict:
    response = client.get(f"/api/exhibitions/{exhibition_id}")
    assert response.status_code == 200, response.text
    return response.json()


def test_staged_flow_classifies_documents_and_images(client):
    exhibition = make_exhibition(client, "两只小熊的旅行记忆")
    document = (
        "甲熊的旅行\n"
        "甲熊是我二〇〇八年从海边旅行带回来的棕色毛绒熊。它的左耳有一小块补过的痕迹，"
        "那是搬家时被纸箱刮破后亲手缝好的。\n\n"
        "乙熊的礼物\n"
        "乙熊是朋友在毕业那年送的白色毛绒熊，脖子上围着一条浅蓝色围巾。"
        "我一直把它放在书桌旁边，提醒自己那段一起熬夜做作品的日子。\n"
    ).encode("utf-8")
    result = upload(
        client,
        exhibition["id"],
        [
            ("甲熊.png", make_image((160, 110, 80)), "image/png"),
            ("乙熊.png", make_image((210, 205, 190)), "image/png"),
            ("收藏档案.txt", document, "text/plain"),
        ],
    )
    assert result["count"] == 3

    task = analyze(client, exhibition["id"])
    assert task["result"]["flow_stage"] == "review"
    data = detail(client, exhibition["id"])
    assert data["status"] == "review_ready"
    assert data["flow_version"] == "staged_v2"
    assert data["flow_stage"] == "review"
    assert data["generation_notes"]["analysis"]["inventory"] == "holistic"
    assert len(data["exhibits"]) == 2
    assert data["target_exhibit_count"] == 2
    assert data["exhibits"][0]["cover_asset_id"]
    assert data["exhibits"][1]["cover_asset_id"]
    assert all(item["images"] for item in data["exhibits"])
    # The overview is composed from the identity summary, so the mock fallback
    # keeps its 模拟 marker instead of a rewritten label.
    assert "模拟" in data["exhibits"][0]["introduction"]
    internal_states = ("待核验", "尚待核实", "身份待补充", "背景待核验", "细节待核验", "未联网核实", "模型无法判断")
    for exhibit in data["exhibits"]:
        for public_text in (exhibit["introduction"], exhibit["detailed_description"]):
            assert not any(state in public_text for state in internal_states)
        # The verification surface is gone: no evidence rows, no status badge,
        # no exhibit category taxonomy in the API payload.
        assert "evidence" not in exhibit
        assert "verification_status" not in exhibit
        assert "exhibit_kind" not in exhibit
        assert "kind_label" not in exhibit
        assert "kind_reason" not in exhibit
    # Step 4: the detail is taken from the user's document, not invented.
    assert "二〇〇八年" in data["exhibits"][0]["detailed_description"]
    assert "毕业那年" in data["exhibits"][1]["detailed_description"]
    assert data["exhibits"][0]["original_metadata"]["detail_source"] in {"llm_user_text", "user_text"}
    assert data["exhibits"][0]["original_metadata"]["has_user_text"] is True
    user_sources = [item for item in data["sources"] if item["source_type"] == "user_upload"]
    assert len(user_sources) >= 2
    assert data["generation_notes"]["image_enrichment"]["user"] == 2


def test_staged_flow_without_text_leaves_detail_blank(client):
    exhibition = make_exhibition(client, "一张没有配文的私人照片")
    upload(
        client,
        exhibition["id"],
        [("only-photo.png", make_image((120, 140, 160)), "image/png")],
    )
    analyze(client, exhibition["id"])
    data = detail(client, exhibition["id"])
    assert len(data["exhibits"]) == 1
    exhibit = data["exhibits"][0]
    assert exhibit["detailed_description"] == ""
    assert exhibit["original_metadata"]["detail_source"] == "blank"
    assert exhibit["original_metadata"]["has_user_text"] is False
    assert exhibit["introduction"]
    assert exhibit["images"]


def test_staged_flow_leaves_missing_images_for_white_placeholder(client, monkeypatch):
    monkeypatch.setattr(settings, "image_search_enabled", False)
    exhibition = make_exhibition(client, "只有文字没有照片的收藏")
    document = "旧木盒\n这是一个没有照片的旧木盒，盖子上有一道很深的划痕。\n".encode("utf-8")
    upload(client, exhibition["id"], [("木盒.txt", document, "text/plain")])
    analyze(client, exhibition["id"])
    data = detail(client, exhibition["id"])
    assert len(data["exhibits"]) == 1
    exhibit = data["exhibits"][0]
    # No fake material is created: the UI renders a white "缺少图片" placeholder
    # and the publish gate keeps this exhibit out of the hall.
    assert exhibit["cover_asset_id"] is None
    assert exhibit["cover"] is None
    assert exhibit["images"] == []
    assert exhibit["displayable"] == {"ok": False, "image_count": 0, "has_model": False, "missing": True}
    notes = " ".join(data["generation_notes"]["warnings"])
    assert "缺少图片" in notes
    assert data["generation_notes"]["image_enrichment"]["missing"] == 1
    assert data["generation_notes"]["image_enrichment"]["placeholder"] == 1
    # The user text still drives the detail even when there is no image.
    assert "划痕" in exhibit["detailed_description"]


def test_staged_publish_requires_images_for_every_exhibit(client):
    exhibition = make_exhibition(client, "可以被生成的展览")
    upload(
        client,
        exhibition["id"],
        [("展品照片.png", make_image((90, 120, 100)), "image/png")],
    )
    analyze(client, exhibition["id"])
    response = client.post(
        f"/api/exhibitions/{exhibition['id']}/publish",
        json={"room_style": "minimal"},
    )
    assert response.status_code == 200, response.text
    data = response.json()
    assert data["status"] == "published"
    assert data["room_style"] == "minimal"
    assert data["flow_stage"] == "published"

    extra = client.post(
        f"/api/exhibitions/{exhibition['id']}/exhibits",
        json={"title": "没有图片的补充展品", "category": "其他"},
    )
    assert extra.status_code == 201, extra.text
    blocked = client.post(
        f"/api/exhibitions/{exhibition['id']}/publish",
        json={"room_style": "museum"},
    )
    assert blocked.status_code == 400
    assert "还没有可展示素材" in blocked.json()["detail"]
    assert "每件展品至少一项可展示素材" in blocked.json()["detail"]


def test_staged_media_endpoints_degrade_honestly(client):
    exhibition = make_exhibition(client, "媒体接口测试")
    upload(
        client,
        exhibition["id"],
        [("媒体测试.png", make_image((100, 90, 140)), "image/png")],
    )
    analyze(client, exhibition["id"])
    exhibit = detail(client, exhibition["id"])["exhibits"][0]

    generated = client.post(f"/api/exhibits/{exhibit['id']}/images/generate")
    assert generated.status_code == 503, generated.text
    assert "AI 图片服务" in generated.json()["detail"]

    blocked = client.post(f"/api/exhibits/{exhibit['id']}/model/generate", json={})
    assert blocked.status_code == 503
    assert "图生 3D 服务" in blocked.json()["detail"] or "Tripo API" in blocked.json()["detail"]


def test_staged_model_upload_auto_assigns_to_exhibit(client):
    exhibition = make_exhibition(client, "单件模型上传测试")
    upload(
        client,
        exhibition["id"],
        [("模型展品.png", make_image((88, 110, 130)), "image/png")],
    )
    analyze(client, exhibition["id"])
    exhibit = detail(client, exhibition["id"])["exhibits"][0]
    assert exhibit["model"] is None

    glb = make_glb()
    response = client.post(
        f"/api/exhibitions/{exhibition['id']}/uploads",
        data={"exhibit_id": exhibit["id"]},
        files=[("files", ("展品模型.glb", glb, "model/gltf-binary"))],
    )
    assert response.status_code == 200, response.text
    payload = response.json()
    assert payload["count"] == 1
    assert payload["assets"][0]["asset_type"] == "model"
    refreshed = detail(client, exhibition["id"])
    updated = refreshed["exhibits"][0]
    assert updated["model_asset_id"] == payload["assets"][0]["id"]
    assert updated["model"]["file_available"] is True


def test_staged_publish_accepts_model_only_exhibit(client):
    exhibition = make_exhibition(client, "只有模型的展品")
    document = "旧木盒\n这是一个没有照片的旧木盒，盖子上有一道很深的划痕。\n".encode("utf-8")
    upload(client, exhibition["id"], [("木盒.txt", document, "text/plain")])
    analyze(client, exhibition["id"])
    exhibit = detail(client, exhibition["id"])["exhibits"][0]
    assert exhibit["displayable"] == {
        "ok": False,
        "image_count": 0,
        "has_model": False,
        "missing": True,
    }

    glb = make_glb()
    response = client.post(
        f"/api/exhibitions/{exhibition['id']}/uploads",
        data={"exhibit_id": exhibit["id"]},
        files=[("files", ("木盒.glb", glb, "model/gltf-binary"))],
    )
    assert response.status_code == 200, response.text
    refreshed = detail(client, exhibition["id"])["exhibits"][0]
    assert refreshed["displayable"] == {
        "ok": True,
        "image_count": 0,
        "has_model": True,
        "missing": False,
    }
    assert refreshed["cover"] is None

    published = client.post(
        f"/api/exhibitions/{exhibition['id']}/publish",
        json={"room_style": "museum"},
    )
    assert published.status_code == 200, published.text
    assert published.json()["status"] == "published"


def test_staged_model_delete_clears_link_and_blocks_publish(client):
    exhibition = make_exhibition(client, "模型删除测试")
    document = "旧相机\n一台没有照片的旧相机。\n".encode("utf-8")
    upload(client, exhibition["id"], [("相机.txt", document, "text/plain")])
    analyze(client, exhibition["id"])
    exhibit = detail(client, exhibition["id"])["exhibits"][0]
    response = client.post(
        f"/api/exhibitions/{exhibition['id']}/uploads",
        data={"exhibit_id": exhibit["id"]},
        files=[("files", ("相机.glb", make_glb(), "model/gltf-binary"))],
    )
    assert response.status_code == 200, response.text
    model_asset_id = response.json()["assets"][0]["id"]

    deleted = client.delete(f"/api/assets/{model_asset_id}")
    assert deleted.status_code == 200, deleted.text
    refreshed = detail(client, exhibition["id"])["exhibits"][0]
    assert refreshed["model_asset_id"] is None
    assert refreshed["displayable"]["ok"] is False

    blocked = client.post(
        f"/api/exhibitions/{exhibition['id']}/publish",
        json={"room_style": "museum"},
    )
    assert blocked.status_code == 400
    assert "每件展品至少一项可展示素材" in blocked.json()["detail"]


def test_image_search_picker_returns_candidates_and_attaches_one(client, monkeypatch):
    from app.services import exhibit_media, image_search_candidates

    async def fake_search(queries, limit=None, batch=0):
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
                    "title": f"候选 {index}",
                    "site": "example.com",
                    "provider": "bing",
                    "width": 900,
                    "height": 700,
                }
                for index in range(9)
            ],
        }

    async def never_safe(_url):
        return False

    async def fake_download(candidate):
        from app.core.config import UPLOAD_DIR

        filename = f"picked_{candidate['image_url'].rsplit('/', 1)[-1]}"
        path = UPLOAD_DIR / filename
        path.write_bytes(make_image())
        return filename, path, {"width": 320, "height": 400, "format": "JPEG"}

    image_search_candidates._SESSIONS.clear()
    image_search_candidates._RECENT.clear()
    monkeypatch.setattr(settings, "image_search_enabled", True)
    monkeypatch.setattr(image_search_candidates, "search_web_images", fake_search)
    monkeypatch.setattr(image_search_candidates, "is_safe_remote_image_url", never_safe)
    monkeypatch.setattr(exhibit_media, "download_image_candidate", fake_download)

    exhibition = make_exhibition(client, "联网选图测试")
    upload(client, exhibition["id"], [("展品.png", make_image(), "image/png")])
    analyze(client, exhibition["id"])
    exhibit = detail(client, exhibition["id"])["exhibits"][0]

    searched = client.post(f"/api/exhibits/{exhibit['id']}/images/search", json={"batch": 0})
    assert searched.status_code == 200, searched.text
    batch = searched.json()
    assert len(batch["candidates"]) == 9
    assert batch["session_id"]
    assert all("image_url" not in item for item in batch["candidates"])
    assert all(item["thumb_url"] for item in batch["candidates"])

    attached = client.post(
        f"/api/exhibits/{exhibit['id']}/images/search/{batch['session_id']}/attach",
        json={"candidate_id": "C1"},
    )
    assert attached.status_code == 200, attached.text
    asset = attached.json()["asset"]
    assert asset["source_type"] == "web_image_search"
    refreshed = detail(client, exhibition["id"])["exhibits"][0]
    assert refreshed["displayable"]["image_count"] == 2
    assert any(item["id"] == asset["id"] for item in refreshed["images"])

    again = client.post(
        f"/api/exhibits/{exhibit['id']}/images/search/{batch['session_id']}/attach",
        json={"candidate_id": "C1"},
    )
    assert again.status_code == 409
    assert "已经加入" in again.json()["detail"]


def test_staged_analysis_rejects_classic_curate_and_reports_config(client):
    exhibition = make_exhibition(client, "流程守卫测试")
    response = client.post(f"/api/exhibitions/{exhibition['id']}/curate")
    assert response.status_code == 410
    assert "/analyze" in response.json()["detail"]

    config = client.get("/api/config").json()
    assert "heritage" not in config
    assert config["max_model_upload_mb"] == 600
    assert ".glb" in config["model_extensions"]
    assert "image_search" in config
    providers = client.get("/api/providers/status").json()
    assert "image_search" in providers


def test_upload_limits():
    assert upload_limit_bytes("模型.glb") == 600 * 1024 * 1024
    assert upload_limit_bytes("照片.jpg") == 512 * 1024 * 1024


def test_creation_defaults_to_staged_and_rejects_legacy_classic(client):
    response = client.post("/api/exhibitions", json={"theme": "默认流程", "title": "默认流程"})
    assert response.status_code == 201, response.text
    exhibition = response.json()
    assert exhibition["flow_version"] == "staged_v2"
    assert exhibition["mode"] == "personal"

    old_create = client.post(
        "/api/exhibitions",
        json={"title": "旧流程", "theme": "旧流程", "flow": "classic"},
    )
    assert old_create.status_code == 410
    assert "staged" in old_create.json()["detail"]
    old_professional = client.post(
        "/api/exhibitions",
        json={"title": "旧专业模式", "theme": "旧专业模式", "mode": "professional"},
    )
    assert old_professional.status_code == 410
    old_curate = client.post(f"/api/exhibitions/{exhibition['id']}/curate")
    assert old_curate.status_code == 410
    assert "弃用" in old_curate.json()["detail"]
    client.delete(f"/api/exhibitions/{exhibition['id']}")


def test_attach_search_image_reports_unexpected_download_failure_as_502(client, monkeypatch):
    from app.services import exhibit_media, image_search_candidates

    async def fake_search(queries, limit=None, batch=0):
        return {
            "queries": list(queries),
            "batch": batch,
            "providers": ["bing"],
            "errors": [],
            "results": [
                {
                    "image_url": "https://img.example.com/0.jpg",
                    "page_url": "https://example.com/page/0",
                    "thumbnail_url": "",
                    "title": "候选 0",
                    "site": "example.com",
                    "provider": "bing",
                    "width": 900,
                    "height": 700,
                }
            ],
        }

    async def never_safe(_url):
        return False

    async def boom(_candidate):
        raise RuntimeError("sudden crash")

    image_search_candidates._SESSIONS.clear()
    image_search_candidates._RECENT.clear()
    monkeypatch.setattr(settings, "image_search_enabled", True)
    monkeypatch.setattr(image_search_candidates, "search_web_images", fake_search)
    monkeypatch.setattr(image_search_candidates, "is_safe_remote_image_url", never_safe)
    monkeypatch.setattr(exhibit_media, "download_image_candidate", boom)

    exhibition = make_exhibition(client, "下载异常测试")
    upload(client, exhibition["id"], [("展品.png", make_image(), "image/png")])
    analyze(client, exhibition["id"])
    exhibit = detail(client, exhibition["id"])["exhibits"][0]
    batch = client.post(
        f"/api/exhibits/{exhibit['id']}/images/search", json={"batch": 0}
    ).json()

    attached = client.post(
        f"/api/exhibits/{exhibit['id']}/images/search/{batch['session_id']}/attach",
        json={"candidate_id": "C1"},
    )
    assert attached.status_code == 502, attached.text
    assert "换一张试试" in attached.json()["detail"]
