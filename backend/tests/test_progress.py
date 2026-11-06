from datetime import date
from decimal import Decimal

import httpx

from app.core.time import today_local
from app.services.advice.engine import Snapshot, render
from app.services.advice.guardrails import find_forbidden
from app.services.advice.templates import scanned_texts
from tests.conftest import auth
from tests.test_market import _credit
from tests.test_transactions import category_id, register, tx_body


def _snapshot(**overrides: object) -> Snapshot:
    base = dict(
        recorded_income=Decimal("1000.00"),
        expense=Decimal("1500.00"),
        savings_rate=None,
        top_category="Yemek",
        top_share=Decimal("0.80"),
        fixed_ratio=None,
        habit_share=None,
        habit_yearly=Decimal("0.00"),
        emergency_target=Decimal("0.00"),
        emergency_saved=Decimal("0.00"),
        trend_category=None,
        trend_change=None,
    )
    base.update(overrides)
    return Snapshot(**base)


def test_advice_copy_has_no_forbidden_terms() -> None:
    for text in scanned_texts():
        assert find_forbidden(text) == [], text


def test_locked_levels_are_previews_without_amounts() -> None:
    items = render(_snapshot(), 0, [(1, "Bütçe Temeli"), (2, "Acil Durum Fonu")], date(2026, 10, 9))
    assert items[0].id == "daily-tip"
    assert items[0].locked is False
    locked = [item for item in items if item.locked]
    assert [item.milestone_level for item in locked] == [1, 2]
    assert all(item.body == "" for item in locked)
    assert all("1500" not in item.title for item in locked)


def test_open_level_fills_personal_numbers() -> None:
    items = render(_snapshot(), 1, [(2, "Acil Durum Fonu")], date(2026, 10, 9))
    overspend = next(item for item in items if item.id == "overspend")
    assert overspend.locked is False
    assert "500,00" in overspend.body
    assert "Yemek" in overspend.body
    locked = next(item for item in items if item.locked)
    assert locked.body == ""
    assert locked.milestone_level == 2


async def test_first_transaction_unlocks_once(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-ach", "basari")
    food = await category_id(client, headers, "expense", "Yemek")
    created = await client.post(
        "/transactions",
        json=tx_body(food, "25.00", date(2026, 10, 1)),
        headers=headers,
    )
    assert created.status_code == 201, created.text

    listed = await client.get("/achievements", headers=headers)
    assert listed.status_code == 200, listed.text
    body = listed.json()
    assert body["coins"] == 10
    first = next(item for item in body["items"] if item["code"] == "first_transaction")
    assert first["unlocked"] is True
    assert first["reward_coins"] == 10
    ten = next(item for item in body["items"] if item["code"] == "ten_transactions")
    assert ten["unlocked"] is False

    again = await client.get("/achievements", headers=headers)
    assert again.json()["coins"] == 10


async def test_milestone_order_coins_and_locked_advice(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-ms", "yol")
    food = await category_id(client, headers, "expense", "Yemek")
    salary = await category_id(client, headers, "income", "Maaş")
    # An open month keeps the "positive month" achievement out of the coin math.
    today = today_local()
    assert (await client.post("/transactions", json=tx_body(salary, "1000.00", today, kind="income"), headers=headers)).status_code == 201
    assert (await client.post("/transactions", json=tx_body(food, "1500.00", today), headers=headers)).status_code == 201

    before = await client.get("/advice", headers=headers)
    assert before.status_code == 200, before.text
    advice = before.json()
    assert "yatırım tavsiyesi değildir" in advice["disclaimer"]
    locked = [item for item in advice["items"] if item["locked"]]
    assert locked
    assert all(item["body"] == "" for item in locked)
    assert all(item["id"] != "overspend" for item in advice["items"])

    listing = await client.get("/milestones", headers=headers)
    rows = listing.json()["items"]
    assert rows[0]["available"] is True
    assert rows[1]["available"] is False
    skipped = await client.post(f"/milestones/{rows[1]['id']}/unlock", headers=headers)
    assert skipped.status_code == 409
    assert skipped.json()["code"] == "milestone_locked"

    poor = await client.post(f"/milestones/{rows[0]['id']}/unlock", headers=headers)
    assert poor.status_code == 409
    assert poor.json()["code"] == "insufficient_coins"

    await _credit("yol", 100)
    opened = await client.post(f"/milestones/{rows[0]['id']}/unlock", headers=headers)
    assert opened.status_code == 200, opened.text
    # 20 from the two records, 100 credit, 100 price, 20 milestone reward.
    assert opened.json()["coins"] == 40
    assert opened.json()["item"]["unlocked"] is True

    repeat = await client.post(f"/milestones/{rows[0]['id']}/unlock", headers=headers)
    assert repeat.status_code == 409
    assert repeat.json()["code"] == "already_unlocked"

    after = (await client.get("/advice", headers=headers)).json()
    overspend = next(item for item in after["items"] if item["id"] == "overspend")
    assert overspend["locked"] is False
    assert "500,00" in overspend["body"]
    still_locked = [item for item in after["items"] if item["locked"]]
    assert still_locked
    assert all(item["body"] == "" for item in still_locked)
    assert "1.500,00" not in " ".join(item["body"] for item in still_locked)

    stranger = await client.get("/milestones", headers=auth("uid-yok"))
    assert stranger.status_code == 404
