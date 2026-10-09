import calendar
from datetime import timedelta
from decimal import Decimal

import httpx

from app.core.time import today_local
from tests.test_transactions import category_id, money, register


def profile_body(income: str = "10000.00") -> dict:
    return {
        "monthly_income": income,
        "occupation": "Mühendis",
        "gender": "prefer_not",
        "education": "bachelor",
        "age": 30,
        "city": "İstanbul",
    }


async def _expense_category(client: httpx.AsyncClient, headers: dict[str, str]) -> str:
    return await category_id(client, headers, "expense", "Faturalar")


def fixed_body(category: str, **overrides) -> dict:
    body = {
        "name": "Kira",
        "amount": "1200.00",
        "category_id": category,
        "due_day": 5,
        "frequency": "monthly",
        "is_active": True,
    }
    body.update(overrides)
    return body


async def test_fixed_expenses_require_auth(client: httpx.AsyncClient) -> None:
    response = await client.get("/fixed-expenses")
    assert response.status_code == 401
    paid = await client.post("/fixed-expenses/00000000-0000-0000-0000-000000000000/pay")
    assert paid.status_code == 401


async def test_fixed_expense_is_private_and_rejects_income_category(client: httpx.AsyncClient) -> None:
    owner = await register(client, "uid-1", "kira")
    other = await register(client, "uid-2", "baska")
    bills = await _expense_category(client, owner)
    created = await client.post("/fixed-expenses", json=fixed_body(bills), headers=owner)
    assert created.status_code == 201, created.text
    expense_id = created.json()["id"]

    hidden = await client.put(f"/fixed-expenses/{expense_id}", json=fixed_body(bills, name="Gizli"), headers=other)
    assert hidden.status_code == 404

    salary = await category_id(client, owner, "income", "Maaş")
    rejected = await client.post("/fixed-expenses", json=fixed_body(salary, name="Maaş"), headers=owner)
    assert rejected.status_code == 422
    assert rejected.json()["code"] == "category_kind_mismatch"

    listed = (await client.get("/fixed-expenses", headers=other)).json()
    assert listed["items"] == []


async def test_same_period_cannot_be_paid_twice_and_shifts_day_31(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "fatura")
    await client.put("/me/profile", json=profile_body(), headers=headers)
    bills = await _expense_category(client, headers)
    today = today_local()
    created = await client.post(
        "/fixed-expenses",
        json=fixed_body(bills, name="Elektrik", amount="400.00", due_day=min(today.day, 28)),
        headers=headers,
    )
    assert created.status_code == 201, created.text
    expense_id = created.json()["id"]
    period = f"{today.year:04d}-{today.month:02d}"

    first = await client.post(f"/fixed-expenses/{expense_id}/pay", params={"period": period}, headers=headers)
    assert first.status_code == 200, first.text
    assert first.json()["paid"] is True

    second = await client.post(f"/fixed-expenses/{expense_id}/pay", params={"period": period}, headers=headers)
    assert second.status_code == 409
    assert second.json()["code"] == "already_paid"

    txs = (await client.get("/transactions", headers=headers)).json()
    assert len(txs["items"]) == 1
    assert txs["items"][0]["note"] == "Elektrik"
    assert txs["items"][0]["kind"] == "expense"
    assert money(txs["items"][0]["amount"]) == "400.00"
    assert money(txs["totals"]["expense"]) == "400.00"

    summary = (await client.get("/fixed-expenses", headers=headers)).json()
    assert money(summary["due_total"]) == "400.00"
    assert Decimal(str(summary["income_share"])) == Decimal("0.04")

    year = today.year if today.month > 2 else today.year - 1
    rent = await client.post(
        "/fixed-expenses",
        json=fixed_body(bills, name="Şubat kirası", amount="100.00", due_day=31),
        headers=headers,
    )
    february = f"{year}-02"
    paid = await client.post(
        f"/fixed-expenses/{rent.json()['id']}/pay",
        params={"period": february},
        headers=headers,
    )
    assert paid.status_code == 200, paid.text
    last = calendar.monthrange(year, 2)[1]
    february_tx = (await client.get("/transactions", params={"from": f"{year}-02-01", "to": f"{year}-02-{last}"}, headers=headers)).json()
    assert february_tx["items"][0]["occurred_on"] == f"{year}-02-{last:02d}"


async def test_inactive_future_and_wrong_yearly_month_are_rejected(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "yillik")
    bills = await _expense_category(client, headers)
    today = today_local()
    other_month = 1 if today.month != 1 else 2
    created = await client.post(
        "/fixed-expenses",
        json=fixed_body(
            bills,
            name="Sigorta",
            amount="900.00",
            frequency="yearly",
            due_month=other_month,
            due_day=10,
        ),
        headers=headers,
    )
    assert created.status_code == 201, created.text
    expense_id = created.json()["id"]
    current = f"{today.year:04d}-{today.month:02d}"
    wrong = await client.post(f"/fixed-expenses/{expense_id}/pay", params={"period": current}, headers=headers)
    assert wrong.status_code == 422
    assert wrong.json()["code"] == "wrong_due_month"

    listed = (await client.get("/fixed-expenses", headers=headers)).json()
    assert money(listed["due_total"]) == "0.00"

    paused = await client.put(
        f"/fixed-expenses/{expense_id}",
        json=fixed_body(bills, name="Sigorta", frequency="yearly", due_month=today.month, is_active=False),
        headers=headers,
    )
    assert paused.status_code == 200
    inactive = await client.post(
        f"/fixed-expenses/{expense_id}/pay",
        params={"period": current},
        headers=headers,
    )
    assert inactive.status_code == 422
    assert inactive.json()["code"] == "inactive_expense"

    future_month = today.replace(day=1) + timedelta(days=32)
    future = f"{future_month.year:04d}-{future_month.month:02d}"
    active = await client.put(
        f"/fixed-expenses/{expense_id}",
        json=fixed_body(bills, name="Sigorta", frequency="yearly", due_month=future_month.month, is_active=True),
        headers=headers,
    )
    assert active.status_code == 200
    rejected = await client.post(f"/fixed-expenses/{expense_id}/pay", params={"period": future}, headers=headers)
    assert rejected.status_code == 422
    assert rejected.json()["code"] == "future_period"


async def test_overdue_item_exposes_its_payable_period(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "geciken")
    bills = await _expense_category(client, headers)
    today = today_local()
    if today.day == 1:
        due_day = 1
        expect = "upcoming"
    else:
        due_day = 1
        expect = "overdue"
    created = await client.post("/fixed-expenses", json=fixed_body(bills, due_day=due_day, name="Su"), headers=headers)
    assert created.status_code == 201
    body = created.json()
    if today.day == 1:
        assert body["attention"] == expect
    else:
        assert body["attention"] == "overdue"
        assert body["payable_period"] == f"{today.year:04d}-{today.month:02d}"
