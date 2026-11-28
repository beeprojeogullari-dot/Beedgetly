import calendar
from datetime import date, timedelta
from decimal import Decimal
from types import SimpleNamespace

import httpx

from app.core.time import today_local
from app.models.finance import ExpenseFrequency
from app.services.fixed_expenses import occurrences_between
from tests.test_transactions import category_id, money, register, tx_body


def profile_body(income: str = "10000.00") -> dict:
    return {
        "monthly_income": income,
        "occupation": "Mühendis",
        "gender": "male",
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


def test_occurrences_clamp_short_months_and_count_weekdays() -> None:
    monthly = SimpleNamespace(frequency=ExpenseFrequency.monthly, due_day=31, due_month=None, due_weekday=None)
    assert occurrences_between(monthly, date(2026, 1, 31), date(2026, 4, 30)) == [
        date(2026, 1, 31),
        date(2026, 2, 28),
        date(2026, 3, 31),
        date(2026, 4, 30),
    ]
    weekly = SimpleNamespace(frequency=ExpenseFrequency.weekly, due_day=None, due_month=None, due_weekday=1)
    assert occurrences_between(weekly, date(2026, 11, 1), date(2026, 11, 28)) == [
        date(2026, 11, 2),
        date(2026, 11, 9),
        date(2026, 11, 16),
        date(2026, 11, 23),
    ]


async def test_weekly_schedule_rejects_a_month_day(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "hafta")
    bills = await _expense_category(client, headers)
    missing = await client.post(
        "/fixed-expenses",
        json=fixed_body(bills, frequency="weekly", due_day=None, name="Spor"),
        headers=headers,
    )
    assert missing.status_code == 422
    both = await client.post(
        "/fixed-expenses",
        json=fixed_body(bills, frequency="weekly", due_weekday=1, name="Spor"),
        headers=headers,
    )
    assert both.status_code == 422
    monthly = await client.post(
        "/fixed-expenses",
        json=fixed_body(bills, due_weekday=1),
        headers=headers,
    )
    assert monthly.status_code == 422


async def test_manual_item_is_not_recorded_on_its_own(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "elle")
    bills = await _expense_category(client, headers)
    created = await client.post("/fixed-expenses", json=fixed_body(bills, name="Aidat"), headers=headers)
    assert created.status_code == 201, created.text
    assert created.json()["auto_record"] is False
    txs = (await client.get("/transactions", headers=headers)).json()
    assert txs["items"] == []


async def test_income_recurrence_stays_out_of_the_expense_total(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "maas")
    bills = await _expense_category(client, headers)
    salary = await category_id(client, headers, "income", "Maaş")
    today = today_local()
    due_day = min(today.day, 28)
    expense = tx_body(bills, "100.00", today, note="Net")
    expense["recurrence"] = {"frequency": "monthly", "due_day": due_day}
    income = tx_body(salary, "5000.00", today, kind="income", note="Maaş")
    income["recurrence"] = {"frequency": "monthly", "due_day": due_day}
    assert (await client.post("/transactions", json=expense, headers=headers)).status_code == 201
    assert (await client.post("/transactions", json=income, headers=headers)).status_code == 201

    listed = (await client.get("/fixed-expenses", headers=headers)).json()
    assert money(listed["due_total"]) == "100.00"
    kinds = {item["name"]: item["kind"] for item in listed["items"]}
    assert kinds == {"Net": "expense", "Maaş": "income"}


async def test_catch_up_records_each_missed_date_once(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "gecmis")
    bills = await _expense_category(client, headers)
    today = today_local()
    start = today - timedelta(days=21)
    weekly = tx_body(bills, "50.00", start, note="Spor")
    weekly["recurrence"] = {"frequency": "weekly", "due_weekday": start.isoweekday()}
    created = await client.post("/transactions", json=weekly, headers=headers)
    assert created.status_code == 201, created.text

    first = (await client.get("/transactions", headers=headers)).json()
    expected = [(start + timedelta(days=7 * step)).isoformat() for step in range(4)]
    assert sorted(item["occurred_on"] for item in first["items"]) == expected
    second = (await client.get("/transactions", headers=headers)).json()
    assert sorted(item["occurred_on"] for item in second["items"]) == expected

    anchor = date(today.year, 1, 31)
    if anchor > today:
        anchor = date(today.year - 1, 1, 31)
    rent = tx_body(bills, "31.00", anchor, note="Kira")
    rent["recurrence"] = {"frequency": "monthly", "due_day": 31}
    assert (await client.post("/transactions", json=rent, headers=headers)).status_code == 201
    txs = (await client.get("/transactions", headers=headers)).json()
    days = {item["occurred_on"] for item in txs["items"]}
    february_day = date(anchor.year, 2, calendar.monthrange(anchor.year, 2)[1])
    april_day = date(anchor.year, 4, 30)
    if anchor < february_day <= today:
        assert february_day.isoformat() in days
    if anchor < april_day <= today:
        assert april_day.isoformat() in days

    yearly_day = date(today.year - 1, today.month, 1)
    yearly = tx_body(bills, "10.00", yearly_day, note="Sigorta")
    yearly["recurrence"] = {"frequency": "yearly", "due_month": today.month, "due_day": 1}
    assert (await client.post("/transactions", json=yearly, headers=headers)).status_code == 201
    after = (await client.get("/transactions", headers=headers)).json()
    yearly_days = {item["occurred_on"] for item in after["items"] if item["note"] == "Sigorta"}
    assert yearly_days == {yearly_day.isoformat(), date(today.year, today.month, 1).isoformat()}


async def test_recurrence_cannot_be_added_while_editing(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "duzenle")
    bills = await _expense_category(client, headers)
    today = today_local()
    created = await client.post("/transactions", json=tx_body(bills, "20.00", today), headers=headers)
    assert created.status_code == 201, created.text
    body = tx_body(bills, "20.00", today)
    body["recurrence"] = {"frequency": "weekly", "due_weekday": 1}
    edited = await client.put(f"/transactions/{created.json()['id']}", json=body, headers=headers)
    assert edited.status_code == 422
