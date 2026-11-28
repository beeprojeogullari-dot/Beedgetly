import httpx
import pytest
from sqlalchemy import select

from app.core.db import SessionLocal
from app.models import User
from tests.conftest import CONSENTS, auth

PROFILE = {
    "monthly_income": "45000.00",
    "occupation": "Yazılım Geliştirici",
    "gender": "female",
    "education": "bachelor",
    "title": None,
    "age": 29,
    "city": "İzmir",
}


async def register(client: httpx.AsyncClient, uid: str, username: str, **extra: object) -> httpx.Response:
    body = {"username": username, **CONSENTS, **extra}
    return await client.post("/auth/register", json=body, headers=auth(uid))


async def stored_user(username: str) -> User:
    async with SessionLocal() as db:
        user = await db.scalar(select(User).where(User.username == username))
        assert user is not None
        return user


@pytest.mark.parametrize("missing", sorted(CONSENTS))
async def test_register_requires_every_mandatory_consent(client: httpx.AsyncClient, missing: str) -> None:
    response = await register(client, "uid-1", "onaysiz", **{missing: False})
    assert response.status_code == 422
    assert response.json()["code"] == "validation_error"

    body = {"username": "onaysiz", **{k: v for k, v in CONSENTS.items() if k != missing}}
    response = await client.post("/auth/register", json=body, headers=auth("uid-1"))
    assert response.status_code == 422


async def test_register_records_consent_timestamps(client: httpx.AsyncClient) -> None:
    assert (await register(client, "uid-1", "izinli", commercial_messages=True)).status_code == 201
    assert (await register(client, "uid-2", "izinsiz")).status_code == 201

    granted = await stored_user("izinli")
    assert granted.privacy_notice_accepted_at is not None
    assert granted.explicit_consent_accepted_at is not None
    assert granted.terms_accepted_at is not None
    assert granted.commercial_messages_consent_at is not None

    declined = await stored_user("izinsiz")
    assert declined.terms_accepted_at is not None
    assert declined.commercial_messages_consent_at is None


async def test_requests_without_token_are_unauthorized(client: httpx.AsyncClient) -> None:
    for method, path in [("GET", "/me"), ("DELETE", "/me"), ("GET", "/me/profile"), ("POST", "/auth/register")]:
        response = await client.request(method, path, json={"username": "abc"})
        assert response.status_code == 401, path
        assert response.json()["code"] == "unauthorized"

    response = await client.get("/me", headers={"Authorization": "Bearer garbage"})
    assert response.status_code == 401


async def test_register_creates_user_without_name_fields(client: httpx.AsyncClient) -> None:
    response = await register(client, "uid-1", "Ayse.K")
    assert response.status_code == 201
    body = response.json()
    assert body["username"] == "ayse.k"
    assert body["email"] == "uid-1@example.com"
    assert body["profile_completed"] is False
    assert body["coins"] == 0
    assert not {"first_name", "last_name", "name", "surname"} & body.keys()

    me = await client.get("/me", headers=auth("uid-1"))
    assert me.status_code == 200
    assert me.json() == body


async def test_register_is_idempotent_for_same_user(client: httpx.AsyncClient) -> None:
    first = await register(client, "uid-1", "mehmet")
    again = await register(client, "uid-1", "mehmet")
    assert again.status_code == 201
    assert again.json()["id"] == first.json()["id"]

    other = await register(client, "uid-1", "baska")
    assert other.status_code == 409
    assert other.json()["code"] == "already_registered"


async def test_username_is_unique_case_insensitive(client: httpx.AsyncClient) -> None:
    assert (await register(client, "uid-1", "zeynep")).status_code == 201
    response = await register(client, "uid-2", "ZEYNEP")
    assert response.status_code == 409
    assert response.json()["code"] == "username_taken"


@pytest.mark.parametrize(
    ("raw", "stored"),
    [("çiğdem", "çiğdem"), ("@Çiğdem.42", "çiğdem.42"), ("ışık_ÖZ", "ışık_öz"), ("İLKER", "ilker")],
)
async def test_turkish_usernames_are_accepted(client: httpx.AsyncClient, raw: str, stored: str) -> None:
    response = await register(client, "uid-1", raw)
    assert response.status_code == 201, response.text
    assert response.json()["username"] == stored


@pytest.mark.parametrize("username", ["ab", "a" * 21, "has space", "@@abc", "dash-name", "emoji😀", "ñandu"])
async def test_invalid_usernames_are_rejected(client: httpx.AsyncClient, username: str) -> None:
    response = await register(client, "uid-1", username)
    assert response.status_code == 422
    assert response.json()["code"] == "validation_error"


async def test_username_availability(client: httpx.AsyncClient) -> None:
    await register(client, "uid-1", "ali_42")

    taken = (await client.get("/auth/username-available", params={"u": "ALI_42"})).json()
    assert taken == {"username": "ali_42", "valid": True, "available": False}

    free = (await client.get("/auth/username-available", params={"u": "veli.7"})).json()
    assert free == {"username": "veli.7", "valid": True, "available": True}

    bad = (await client.get("/auth/username-available", params={"u": "x"})).json()
    assert bad["valid"] is False and bad["available"] is False


async def test_me_before_register_returns_not_registered(client: httpx.AsyncClient) -> None:
    response = await client.get("/me", headers=auth("ghost"))
    assert response.status_code == 404
    assert response.json()["code"] == "user_not_registered"


async def test_profile_completion_and_edit(client: httpx.AsyncClient) -> None:
    await register(client, "uid-1", "selin")
    headers = auth("uid-1")

    missing = await client.get("/me/profile", headers=headers)
    assert missing.status_code == 404

    saved = await client.put("/me/profile", json=PROFILE, headers=headers)
    assert saved.status_code == 200
    assert saved.json()["city"] == "İzmir"
    assert (await client.get("/me", headers=headers)).json()["profile_completed"] is True

    edited = await client.put(
        "/me/profile", json={**PROFILE, "title": "  Kıdemli  ", "monthly_income": "52000.5"}, headers=headers
    )
    assert edited.status_code == 200
    assert edited.json()["title"] == "Kıdemli"
    assert edited.json()["monthly_income"] == "52000.50"

    fetched = (await client.get("/me/profile", headers=headers)).json()
    assert fetched == edited.json()


@pytest.mark.parametrize(
    "override",
    [{"age": 12}, {"age": 101}, {"city": "Atlantis"}, {"gender": "other"}, {"gender": "prefer_not"}, {"education": "phd"}, {"monthly_income": "-1"}],
)
async def test_profile_validation(client: httpx.AsyncClient, override: dict) -> None:
    await register(client, "uid-1", "kaan")
    response = await client.put("/me/profile", json={**PROFILE, **override}, headers=auth("uid-1"))
    assert response.status_code == 422
    assert response.json()["code"] == "validation_error"


async def test_users_only_see_their_own_profile(client: httpx.AsyncClient) -> None:
    await register(client, "uid-1", "birinci")
    await register(client, "uid-2", "ikinci")
    await client.put("/me/profile", json=PROFILE, headers=auth("uid-1"))

    other = await client.get("/me/profile", headers=auth("uid-2"))
    assert other.status_code == 404
    assert (await client.get("/me", headers=auth("uid-2"))).json()["username"] == "ikinci"


async def test_delete_account_removes_db_rows_and_firebase_user(
    client: httpx.AsyncClient, fake_firebase: list[str]
) -> None:
    await register(client, "uid-1", "silinecek")
    await client.put("/me/profile", json=PROFILE, headers=auth("uid-1"))

    response = await client.delete("/me", headers=auth("uid-1"))
    assert response.status_code == 204
    assert fake_firebase == ["uid-1"]

    assert (await client.get("/me", headers=auth("uid-1"))).status_code == 404
    available = (await client.get("/auth/username-available", params={"u": "silinecek"})).json()
    assert available["available"] is True
