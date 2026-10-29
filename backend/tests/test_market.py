import asyncio
import uuid

import httpx
from sqlalchemy import func, select

from app.core.db import SessionLocal
from app.core.errors import AppError
from app.models import CoinLedger, User
from app.models.rewards import CoinReason
from app.services import market
from app.services.coins import apply_delta
from tests.conftest import auth
from tests.test_auth_profile import register


async def _credit(username: str, amount: int) -> uuid.UUID:
    async with SessionLocal() as db:
        user = await db.scalar(select(User).where(User.username == username))
        assert user is not None
        await apply_delta(db, user.id, amount, CoinReason.admin)
        await db.commit()
        return user.id


async def _item(client: httpx.AsyncClient, uid: str, code: str) -> dict:
    response = await client.get("/market/items", headers=auth(uid))
    assert response.status_code == 200
    return next(row for row in response.json() if row["code"] == code)


async def test_register_equips_free_defaults(client: httpx.AsyncClient) -> None:
    await register(client, "uid-m", "pazarci")
    inventory = await client.get("/inventory", headers=auth("uid-m"))
    assert inventory.status_code == 200
    body = inventory.json()
    assert body["theme"]["code"] == "theme_dark_gold"
    assert body["theme"]["equipped"] is True
    assert body["streak_icon"]["code"] == "streak_flame"
    assert body["coins"] == 0
    assert {row["code"] for row in body["items"]} >= {"theme_dark_gold", "streak_flame"}


async def test_unlimited_coins_are_not_spent(client: httpx.AsyncClient) -> None:
    await register(client, "uid-admin", "yonetici")
    async with SessionLocal() as db:
        user = await db.scalar(select(User).where(User.username == "yonetici"))
        assert user is not None
        user.unlimited_coins = True
        user.coins = 999_999_999
        await db.commit()
    item = await _item(client, "uid-admin", "frame_silver")
    bought = await client.post(f"/market/items/{item['id']}/purchase", headers=auth("uid-admin"))
    assert bought.status_code == 201
    assert bought.json()["coins"] == 999_999_999
    assert bought.json()["item"]["owned"] is True


async def test_purchase_rejects_insufficient_coins_and_records_the_ledger(client: httpx.AsyncClient) -> None:
    await register(client, "uid-m", "pazarci")
    item = await _item(client, "uid-m", "frame_silver")
    denied = await client.post(f"/market/items/{item['id']}/purchase", headers=auth("uid-m"))
    assert denied.status_code == 409
    assert denied.json()["code"] == "insufficient_coins"

    await _credit("pazarci", 80)
    bought = await client.post(f"/market/items/{item['id']}/purchase", headers=auth("uid-m"))
    assert bought.status_code == 201
    assert bought.json()["coins"] == 15
    assert bought.json()["item"]["owned"] is True

    again = await client.post(f"/market/items/{item['id']}/purchase", headers=auth("uid-m"))
    assert again.status_code == 409
    assert again.json()["code"] == "already_owned"

    other = await client.get("/market/items?type=frame", headers=auth("uid-other"))
    assert other.status_code == 404
    await register(client, "uid-other", "digeri")
    listing = await client.get("/market/items?type=frame", headers=auth("uid-other"))
    silver = next(row for row in listing.json() if row["code"] == "frame_silver")
    assert silver["owned"] is False

    async with SessionLocal() as db:
        user = await db.scalar(select(User).where(User.username == "pazarci"))
        assert user is not None
        total = await db.scalar(select(func.coalesce(func.sum(CoinLedger.delta), 0)).where(CoinLedger.user_id == user.id))
        assert user.coins == total == 15


async def test_equip_applies_one_slot_and_limits_badges(client: httpx.AsyncClient) -> None:
    await register(client, "uid-m", "pazarci")
    await _credit("pazarci", 600)
    frame = await _item(client, "uid-m", "frame_gold")
    avatar = await _item(client, "uid-m", "avatar_sun")
    await client.post(f"/market/items/{frame['id']}/purchase", headers=auth("uid-m"))
    await client.post(f"/market/items/{avatar['id']}/purchase", headers=auth("uid-m"))

    mismatch = await client.put(
        "/inventory/equip",
        json={"slot": "theme", "item_id": avatar["id"]},
        headers=auth("uid-m"),
    )
    assert mismatch.status_code == 422
    assert mismatch.json()["code"] == "slot_mismatch"

    equipped = await client.put(
        "/inventory/equip",
        json={"slot": "frame", "item_id": frame["id"]},
        headers=auth("uid-m"),
    )
    assert equipped.status_code == 200
    assert equipped.json()["frame"]["code"] == "frame_gold"

    codes = ["badge_spark", "badge_compass", "badge_shield", "badge_crownlet"]
    badges = [await _item(client, "uid-m", code) for code in codes]
    for badge in badges:
        bought = await client.post(f"/market/items/{badge['id']}/purchase", headers=auth("uid-m"))
        assert bought.status_code == 201

    worn = (await client.get("/inventory", headers=auth("uid-m"))).json()["badges"]
    for badge in worn:
        cleared = await client.put(
            "/inventory/equip",
            json={"slot": "badge", "item_id": badge["id"]},
            headers=auth("uid-m"),
        )
        assert cleared.status_code == 200

    for badge in badges[:3]:
        response = await client.put(
            "/inventory/equip",
            json={"slot": "badge", "item_id": badge["id"]},
            headers=auth("uid-m"),
        )
        assert response.status_code == 200
    limited = await client.put(
        "/inventory/equip",
        json={"slot": "badge", "item_id": badges[3]["id"]},
        headers=auth("uid-m"),
    )
    assert limited.status_code == 409
    assert limited.json()["code"] == "badge_limit"

    removed = await client.put(
        "/inventory/equip",
        json={"slot": "badge", "item_id": badges[0]["id"]},
        headers=auth("uid-m"),
    )
    assert removed.status_code == 200
    assert badges[0]["code"] not in {row["code"] for row in removed.json()["badges"]}


async def test_concurrent_purchases_cannot_overdraw() -> None:
    from app.main import app

    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test/api/v1") as client:
        await register(client, "uid-race", "yarisci")
        user_id = await _credit("yarisci", 200)
        blue = await _item(client, "uid-race", "theme_midnight_blue")
        green = await _item(client, "uid-race", "theme_emerald")

    async def buy(item_id: str) -> str:
        async with SessionLocal() as db:
            user = await db.get(User, user_id)
            assert user is not None
            try:
                await market.purchase(db, user, uuid.UUID(item_id))
                return "ok"
            except AppError as error:
                await db.rollback()
                detail = error.detail
                return detail["code"] if isinstance(detail, dict) else "error"

    results = await asyncio.gather(buy(blue["id"]), buy(green["id"]))
    assert sorted(results) == ["insufficient_coins", "ok"]
    async with SessionLocal() as db:
        user = await db.get(User, user_id)
        assert user is not None
        assert user.coins == 65
        total = await db.scalar(select(func.coalesce(func.sum(CoinLedger.delta), 0)).where(CoinLedger.user_id == user.id))
        assert total == 65
