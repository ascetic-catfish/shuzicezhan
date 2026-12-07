from __future__ import annotations

import uuid


def _headers(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}


def _unique_nickname(prefix: str) -> str:
    return f"{prefix}_{uuid.uuid4().hex[:8]}"


def test_register_login_me_flow(client):
    nickname = _unique_nickname("策展人")
    register = client.post(
        "/api/auth/register",
        json={"nickname": nickname, "password": "hunter22"},
    )
    assert register.status_code == 201, register.text
    body = register.json()
    assert body["access_token"]
    assert body["user"]["nickname"] == nickname

    login = client.post(
        "/api/auth/login",
        json={"nickname": nickname, "password": "hunter22"},
    )
    assert login.status_code == 200, login.text
    token = login.json()["access_token"]

    me = client.get("/api/auth/me", headers=_headers(token))
    assert me.status_code == 200
    assert me.json()["nickname"] == nickname

    wrong = client.post(
        "/api/auth/login",
        json={"nickname": nickname, "password": "wrong-password"},
    )
    assert wrong.status_code == 401

    no_token = client.get("/api/auth/me")
    assert no_token.status_code == 401


def test_register_rejects_duplicate_nickname(client):
    nickname = _unique_nickname("独占昵称")
    first = client.post(
        "/api/auth/register",
        json={"nickname": nickname, "password": "hunter22"},
    )
    assert first.status_code == 201

    duplicate = client.post(
        "/api/auth/register",
        json={"nickname": nickname.upper(), "password": "hunter23"},
    )
    assert duplicate.status_code == 409

    short = client.post(
        "/api/auth/register",
        json={"nickname": _unique_nickname("短密码"), "password": "123"},
    )
    assert short.status_code in (400, 422)


def test_create_exhibition_records_owner(client):
    nickname = _unique_nickname("馆主")
    token = client.post(
        "/api/auth/register",
        json={"nickname": nickname, "password": "hunter22"},
    ).json()["access_token"]

    created = client.post(
        "/api/exhibitions",
        json={"title": "广场验收展览", "target_exhibit_count": 4},
        headers=_headers(token),
    )
    assert created.status_code == 201, created.text
    exhibition = created.json()
    assert exhibition["owner_id"]
    assert exhibition["is_public"] is False

    me = client.get("/api/auth/me", headers=_headers(token))
    assert exhibition["owner_id"] == me.json()["id"]

    legacy = client.post(
        "/api/exhibitions",
        json={"title": "未登录也允许创建", "target_exhibit_count": 4},
    )
    assert legacy.status_code == 201
    assert legacy.json()["owner_id"] is None


def test_visibility_and_plaza_listing(client):
    owner_token = client.post(
        "/api/auth/register",
        json={"nickname": _unique_nickname("广场馆主"), "password": "hunter22"},
    ).json()["access_token"]
    stranger_token = client.post(
        "/api/auth/register",
        json={"nickname": _unique_nickname("路过的观众"), "password": "hunter22"},
    ).json()["access_token"]

    title = f"公开测试展览_{uuid.uuid4().hex[:6]}"
    exhibition = client.post(
        "/api/exhibitions",
        json={"title": title, "target_exhibit_count": 4},
        headers=_headers(owner_token),
    ).json()
    exhibition_id = exhibition["id"]

    assert (
        client.post(
            f"/api/exhibitions/{exhibition_id}/visibility",
            json={"is_public": True},
            headers=_headers(stranger_token),
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"/api/exhibitions/{exhibition_id}/visibility",
            json={"is_public": True},
        ).status_code
        == 401
    )

    published = client.post(
        f"/api/exhibitions/{exhibition_id}/visibility",
        json={"is_public": True},
        headers=_headers(owner_token),
    )
    assert published.status_code == 200
    assert published.json()["is_public"] is True

    plaza = client.get("/api/plaza")
    assert plaza.status_code == 200
    listed = [item for item in plaza.json()["items"] if item["id"] == exhibition_id]
    assert len(listed) == 1
    assert listed[0]["is_public"] is True
    assert listed[0]["owner"]  # 昵称已带出
    assert listed[0]["title"] == title

    unlisted = client.get("/api/exhibitions")
    assert all(item["is_public"] is False or item["id"] == exhibition_id for item in unlisted.json())

    hidden = client.post(
        f"/api/exhibitions/{exhibition_id}/visibility",
        json={"is_public": False},
        headers=_headers(owner_token),
    )
    assert hidden.status_code == 200
    plaza_after = client.get("/api/plaza").json()
    assert all(item["id"] != exhibition_id for item in plaza_after["items"])
