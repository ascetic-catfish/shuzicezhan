"""展馆内讲解员 API 与边界校验测试。

覆盖：
- mock 模式下必须返回可用的口语回答，并带上“模拟”标记；
- 未识别的问题只能复述展签，不引入展签外信息；
- 展品不属于该展览时返回 404，最后一轮不是观众提问时返回 400；
- ``sanitize_reply`` 只拦截“以这件东西为主语的具体事实”，世界常识句不受影响。

不联网、不写 ``data/curation.db``：数据库由 conftest 的临时目录提供。
"""

from __future__ import annotations

from app.services.narrator import _humanize, sanitize_reply


def _create_exhibition(client) -> str:
    response = client.post(
        "/api/exhibitions",
        json={
            "title": "布偶与记忆",
            "mode": "personal",
            "theme": "小时候的玩具",
            "description": "测试讲解员上下文",
        },
    )
    assert response.status_code == 201, response.text
    return response.json()["id"]


def _create_exhibit(client, exhibition_id: str, **overrides) -> dict:
    payload = {
        "title": "喜羊羊布偶",
        "category": "布偶",
        "introduction": "一只蓝色羊毛质感的喜羊羊布偶，圆头、大眼睛，穿着小背心。",
        "detailed_description": "布偶高约二十厘米，缝线整齐，背面有洗标。",
    }
    payload.update(overrides)
    response = client.post(f"/api/exhibitions/{exhibition_id}/exhibits", json=payload)
    assert response.status_code == 201, response.text
    return response.json()


def _chat(client, exhibition_id: str, question: str, exhibit_id: str | None = None) -> dict:
    response = client.post(
        f"/api/exhibitions/{exhibition_id}/narrator/chat",
        json={
            "exhibit_id": exhibit_id,
            "messages": [{"role": "user", "content": question}],
        },
    )
    return {"status": response.status_code, "body": response.json() if response.content else {}}


def test_narrator_answers_with_mock_marking(client):
    exhibition_id = _create_exhibition(client)
    exhibit = _create_exhibit(client, exhibition_id)

    result = _chat(client, exhibition_id, "这是什么？", exhibit["id"])

    assert result["status"] == 200, result
    body = result["body"]
    assert body["mode"] == "mock"
    assert "模拟" in body["note"]
    assert body["exhibit_id"] == exhibit["id"]
    assert "喜羊羊布偶" in body["reply"]


def test_narrator_declines_off_topic_question(client):
    exhibition_id = _create_exhibition(client)
    exhibit = _create_exhibit(client, exhibition_id)

    result = _chat(client, exhibition_id, "你知道古罗马吗？", exhibit["id"])

    assert result["status"] == 200, result
    assert "不熟" in result["body"]["reply"] or "讲解员" in result["body"]["reply"]


def test_narrator_works_for_whole_exhibition(client):
    exhibition_id = _create_exhibition(client)
    _create_exhibit(client, exhibition_id)

    result = _chat(client, exhibition_id, "这场展览讲了什么？")

    assert result["status"] == 200, result
    assert result["body"]["exhibit_id"] is None
    assert "布偶与记忆" in result["body"]["reply"]


def test_narrator_rejects_foreign_exhibit(client):
    first = _create_exhibition(client)
    second = _create_exhibition(client)
    foreign = _create_exhibit(client, second)

    result = _chat(client, first, "这是什么？", foreign["id"])

    assert result["status"] == 404


def test_narrator_rejects_assistant_last_turn(client):
    exhibition_id = _create_exhibition(client)
    exhibit = _create_exhibit(client, exhibition_id)

    response = client.post(
        f"/api/exhibitions/{exhibition_id}/narrator/chat",
        json={
            "exhibit_id": exhibit["id"],
            "messages": [{"role": "assistant", "content": "我在。"}],
        },
    )

    assert response.status_code == 400


def test_guard_drops_unsupported_object_fact():
    label = "喜羊羊布偶\n布偶\n一只蓝色布偶。\n高约二十厘米。"
    text, guarded = sanitize_reply("这件是 2005 年生产的，很稀有。", label)

    assert guarded is True
    assert "2005" not in text
    assert text.strip()


def test_guard_keeps_world_knowledge():
    label = "喜羊羊布偶\n布偶\n一只蓝色布偶。"
    text, guarded = sanitize_reply("喜羊羊是 2005 年开始播的动画角色。", label)

    assert guarded is False
    assert "2005" in text


def test_guard_keeps_numbers_that_exist_in_label():
    label = "纪念徽章\n徽章\n1998 年发行。"
    text, guarded = sanitize_reply("这件是 1998 年发行的。", label)

    assert guarded is False
    assert "1998" in text


def test_humanize_removes_meta_source_words():
    text = _humanize("这个我说不准，展签上没写来源和授权。")

    assert "展签" not in text
    assert "这上面没写" in text


def test_humanize_replaces_research_phrasing():
    text = _humanize("根据资料，它是 2005 年的角色。")

    assert "资料" not in text
    assert text.startswith("据我所知")


def test_guard_drops_chinese_measurement_not_in_label():
    label = "喜羊羊布偶\n布偶\n一只蓝色布偶。"
    text, guarded = sanitize_reply("它高约二十厘米，缝线很整齐。", label)

    assert guarded is True
    assert "二十厘米" not in text


def test_guard_keeps_chinese_measurement_from_label():
    label = "喜羊羊布偶\n布偶\n一只蓝色布偶，高约二十厘米。"
    text, guarded = sanitize_reply("它高约二十厘米。", label)

    assert guarded is False


def test_context_carries_visual_identity_from_curation():
    from app.models import Exhibit, Exhibition
    from app.services.narrator import build_context

    exhibition = Exhibition(id="ex1", title="布偶与记忆", theme="", summary="", curatorial_statement="")
    item = Exhibit(
        id="item1",
        exhibition_id="ex1",
        title="蓝色布偶",
        category="布偶",
        introduction="一只蓝色布偶。",
        detailed_description="",
        original_metadata={
            "vision": {
                "identified_subject": "喜羊羊",
                "confidence": 0.82,
                "visible_description": "蓝色羊毛质感的布偶，圆头大眼睛。",
            },
            "identity": {"identified": False},
        },
    )
    context = build_context(exhibition, [item], item)

    assert context["exhibit"]["identity"]["name"] == "喜羊羊"
    assert context["exhibit"]["identity"]["verified"] is False
    assert context["exhibit"]["visual_reading"] == "蓝色羊毛质感的布偶，圆头大眼睛。"
