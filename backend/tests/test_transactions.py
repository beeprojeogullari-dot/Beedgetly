from datetime import timedelta
from decimal import Decimal

import httpx

from app.core.time import today_local
from tests.conftest import CONSENTS, auth


def money(value: object) -> str:
    return f"{Decimal(str(value)):.2f}"


async def register(client: httpx.AsyncClient, uid: str, username: str) -> dict[str, str]:
    response = await client.post(
        "/auth/register", json={"username": username, **CONSENTS}, headers=auth(uid)
    )
    assert response.status_code == 201, response.text
    return auth(uid)


async def category_id(client: httpx.AsyncClient, headers: dict[str, str], kind: str, name: str) -> str:
    response = await client.get("/categories", params={"kind": kind}, headers=headers)
    assert response.status_code == 200, response.text
    for item in response.json():
        if item["name"] == name:
            return item["id"]
    raise AssertionError(f"{kind}/{name} missing")


def tx_body(category: str, amount: str, day, kind: str = "expense", note: str | None = None) -> dict:
    body = {
        "kind": kind,
        "category_id": category,
        "amount": amount,
        "occurred_on": day.isoformat(),
    }
    if note is not None:
        body["note"] = note
    return body


async def test_category_and_transaction_endpoints_require_auth(client: httpx.AsyncClient) -> None:
    for method, path in [
        ("GET", "/categories"),
        ("POST", "/categories"),
        ("GET", "/transactions"),
        ("POST", "/transactions"),
    ]:
        response = await client.request(method, path, json={})
        assert response.status_code == 401, path


async def test_system_categories_are_seeded_and_locked(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "ali")
    expense = (await client.get("/categories", params={"kind": "expense"}, headers=headers)).json()
    income = (await client.get("/categories", params={"kind": "income"}, headers=headers)).json()
    assert [item["name"] for item in expense] == [
        "Alışveriş",
        "Yemek",
        "Ulaşım",
        "Eğlence",
        "Konut",
        "Sağlık",
        "Faturalar",
        "Diğer",
    ]
    assert [item["name"] for item in income][:3] == ["Maaş", "Serbest Gelir", "Yatırım"]
    assert all(item["is_system"] for item in expense)

    yemek = expense[1]["id"]
    removed = await client.delete(f"/categories/{yemek}", headers=headers)
    assert removed.status_code == 403
    assert removed.json()["code"] == "system_category"

    renamed = await client.put(
        f"/categories/{yemek}",
        json={"name": "Sofralar", "icon": "restaurant", "color": "#E5645A"},
        headers=headers,
    )
    assert renamed.status_code == 403


async def test_custom_category_is_private_and_moves_transactions_on_delete(client: httpx.AsyncClient) -> None:
    owner = await register(client, "uid-1", "ayse")
    other = await register(client, "uid-2", "veli")
    created = await client.post(
        "/categories",
        json={"kind": "expense", "name": "Kahve", "icon": "local_cafe", "color": "#D7B46A"},
        headers=owner,
    )
    assert created.status_code == 201
    custom_id = created.json()["id"]
    assert created.json()["is_system"] is False

    visible = (await client.get("/categories", params={"kind": "expense"}, headers=other)).json()
    assert "Kahve" not in [item["name"] for item in visible]

    hidden = await client.put(
        f"/categories/{custom_id}",
        json={"name": "Çay", "icon": "local_cafe", "color": "#D7B46A"},
        headers=other,
    )
    assert hidden.status_code == 404

    clash = await client.post(
        "/categories",
        json={"kind": "expense", "name": "yemek", "icon": "restaurant", "color": "#112233"},
        headers=owner,
    )
    assert clash.status_code == 409
    assert clash.json()["code"] == "category_exists"

    today = today_local()
    saved = await client.post(
        "/transactions",
        json=tx_body(custom_id, "42.50", today, note="  latte  "),
        headers=owner,
    )
    assert saved.status_code == 201
    assert saved.json()["note"] == "latte"
    assert money(saved.json()["amount"]) == "42.50"

    deleted = await client.delete(f"/categories/{custom_id}", headers=owner)
    assert deleted.status_code == 204
    listed = (await client.get("/transactions", headers=owner)).json()
    assert listed["items"][0]["category"]["name"] == "Diğer"
    assert listed["items"][0]["category"]["is_system"] is True
    assert money(listed["totals"]["expense"]) == "42.50"


async def test_transactions_filter_by_range_and_hide_other_users(client: httpx.AsyncClient) -> None:
    owner = await register(client, "uid-1", "selin")
    other = await register(client, "uid-2", "can")
    today = today_local()
    earlier = today - timedelta(days=40)
    food = await category_id(client, owner, "expense", "Yemek")
    salary = await category_id(client, owner, "income", "Maaş")

    assert (await client.post("/transactions", json=tx_body(food, "80.00", today), headers=owner)).status_code == 201
    assert (
        await client.post("/transactions", json=tx_body(food, "20.00", earlier), headers=owner)
    ).status_code == 201
    income = await client.post(
        "/transactions", json=tx_body(salary, "1000.00", today, kind="income"), headers=owner
    )
    assert income.status_code == 201
    income_id = income.json()["id"]

    future = await client.post(
        "/transactions",
        json=tx_body(food, "5.00", today + timedelta(days=1)),
        headers=owner,
    )
    assert future.status_code == 422

    zero = await client.post("/transactions", json=tx_body(food, "0", today), headers=owner)
    assert zero.status_code == 422

    window = await client.get(
        "/transactions",
        params={"from": today.isoformat(), "to": today.isoformat()},
        headers=owner,
    )
    body = window.json()
    assert window.status_code == 200
    assert len(body["items"]) == 2
    assert money(body["totals"]["expense"]) == "80.00"
    assert money(body["totals"]["income"]) == "1000.00"

    only_expense = await client.get("/transactions", params={"kind": "expense"}, headers=owner)
    assert only_expense.status_code == 200
    assert all(item["kind"] == "expense" for item in only_expense.json()["items"])
    assert money(only_expense.json()["totals"]["income"]) == "0.00"

    stolen = await client.get("/transactions", headers=other)
    assert stolen.json()["items"] == []
    assert money(stolen.json()["totals"]["expense"]) == "0.00"

    missing = await client.delete(f"/transactions/{income_id}", headers=other)
    assert missing.status_code == 404

    edited = await client.put(
        f"/transactions/{income_id}",
        json=tx_body(salary, "1200.00", today, kind="income", note="maaş"),
        headers=owner,
    )
    assert edited.status_code == 200
    assert money(edited.json()["amount"]) == "1200.00"
    assert edited.json()["note"] == "maaş"

    removed = await client.delete(f"/transactions/{income_id}", headers=owner)
    assert removed.status_code == 204
    left = (await client.get("/transactions", params={"kind": "income"}, headers=owner)).json()
    assert left["items"] == []


async def test_transaction_pages_do_not_overlap_and_totals_cover_the_range(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "deniz")
    food = await category_id(client, headers, "expense", "Yemek")
    today = today_local()
    for _ in range(3):
        response = await client.post("/transactions", json=tx_body(food, "5.00", today), headers=headers)
        assert response.status_code == 201

    first = await client.get("/transactions", params={"limit": 2}, headers=headers)
    page = first.json()
    assert first.status_code == 200
    assert len(page["items"]) == 2
    assert page["next_cursor"]
    assert money(page["totals"]["expense"]) == "15.00"

    second = await client.get(
        "/transactions", params={"limit": 2, "cursor": page["next_cursor"]}, headers=headers
    )
    rest = second.json()
    assert len(rest["items"]) == 1
    assert rest["next_cursor"] is None
    assert money(rest["totals"]["expense"]) == "15.00"
    ids = {item["id"] for item in page["items"]} | {item["id"] for item in rest["items"]}
    assert len(ids) == 3


async def test_foreign_category_cannot_be_used(client: httpx.AsyncClient) -> None:
    owner = await register(client, "uid-1", "ece")
    other = await register(client, "uid-2", "mert")
    created = await client.post(
        "/categories",
        json={"kind": "expense", "name": "Hobi", "icon": "category", "color": "#AABBCC"},
        headers=owner,
    )
    assert created.status_code == 201
    response = await client.post(
        "/transactions",
        json=tx_body(created.json()["id"], "10.00", today_local()),
        headers=other,
    )
    assert response.status_code == 404
