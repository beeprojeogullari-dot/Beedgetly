from datetime import date, timedelta
from decimal import Decimal

import httpx

from app.core.time import today_local
from tests.conftest import auth
from tests.test_transactions import category_id, money, register, tx_body


def _past_monday(today: date) -> date:
    anchor = today - timedelta(days=21)
    return anchor - timedelta(days=anchor.weekday())


def _previous_month(today: date) -> tuple[date, date]:
    first_this = today.replace(day=1)
    last_prev = first_this - timedelta(days=1)
    return last_prev.replace(day=1), last_prev


async def _post(client: httpx.AsyncClient, headers: dict[str, str], body: dict) -> None:
    response = await client.post("/transactions", json=body, headers=headers)
    assert response.status_code == 201, response.text


async def test_report_requires_auth(client: httpx.AsyncClient) -> None:
    response = await client.get("/reports/summary", params={"period": "week", "anchor": "2026-10-05"})
    assert response.status_code == 401


async def test_report_rejects_unknown_period(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "rapor")
    response = await client.get(
        "/reports/summary",
        params={"period": "day", "anchor": "2026-10-05"},
        headers=headers,
    )
    assert response.status_code == 422


async def test_week_report_buckets_totals_and_shares(client: httpx.AsyncClient) -> None:
    owner = await register(client, "uid-1", "hafta")
    other = await register(client, "uid-2", "baska")
    monday = _past_monday(today_local())
    food = await category_id(client, owner, "expense", "Yemek")
    transport = await category_id(client, owner, "expense", "Ulaşım")
    salary = await category_id(client, owner, "income", "Maaş")
    other_food = await category_id(client, other, "expense", "Yemek")

    await _post(client, owner, tx_body(food, "100.00", monday))
    await _post(client, owner, tx_body(food, "50.00", monday + timedelta(days=1)))
    await _post(client, owner, tx_body(transport, "50.00", monday + timedelta(days=2)))
    await _post(client, owner, tx_body(salary, "400.00", monday + timedelta(days=4), kind="income"))
    await _post(client, owner, tx_body(food, "999.00", monday - timedelta(days=1)))
    await _post(client, owner, tx_body(food, "888.00", monday + timedelta(days=7)))
    await _post(client, other, tx_body(other_food, "70.00", monday))

    response = await client.get(
        "/reports/summary",
        params={"period": "week", "anchor": (monday + timedelta(days=3)).isoformat()},
        headers=owner,
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["start"] == monday.isoformat()
    assert body["end"] == (monday + timedelta(days=6)).isoformat()
    assert [item["label"] for item in body["series"]] == ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]
    assert money(body["income"]) == "400.00"
    assert money(body["expense"]) == "200.00"
    assert money(body["net"]) == "200.00"
    assert Decimal(str(body["savings_rate"])) == Decimal("0.5")
    assert [money(item["expense"]) for item in body["series"]] == [
        "100.00",
        "50.00",
        "50.00",
        "0.00",
        "0.00",
        "0.00",
        "0.00",
    ]
    assert money(body["series"][4]["income"]) == "400.00"
    assert [money(value) for value in body["net_series"]] == [
        "-100.00",
        "-150.00",
        "-200.00",
        "-200.00",
        "200.00",
        "200.00",
        "200.00",
    ]
    assert [item["name"] for item in body["expense_categories"]] == ["Yemek", "Ulaşım"]
    assert Decimal(str(body["expense_categories"][0]["share"])) == Decimal("0.75")
    assert Decimal(str(body["expense_categories"][1]["share"])) == Decimal("0.25")
    assert body["expense_categories"][0]["color"] == "#E5645A"
    assert [item["name"] for item in body["income_categories"]] == ["Maaş"]
    assert Decimal(str(body["income_categories"][0]["share"])) == Decimal("1")

    hidden = await client.get(
        "/reports/summary",
        params={"period": "week", "anchor": monday.isoformat()},
        headers=other,
    )
    assert hidden.status_code == 200
    assert money(hidden.json()["expense"]) == "70.00"
    assert money(hidden.json()["income"]) == "0.00"


async def test_month_report_uses_calendar_days_and_savings_rate(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "aylik")
    start, end = _previous_month(today_local())
    food = await category_id(client, headers, "expense", "Yemek")
    salary = await category_id(client, headers, "income", "Maaş")
    await _post(client, headers, tx_body(salary, "1000.00", start, kind="income"))
    await _post(client, headers, tx_body(food, "250.00", end))
    await _post(client, headers, tx_body(food, "500.00", end + timedelta(days=1)))

    response = await client.get(
        "/reports/summary",
        params={"period": "month", "anchor": start.isoformat()},
        headers=headers,
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["start"] == start.isoformat()
    assert body["end"] == end.isoformat()
    assert len(body["series"]) == (end - start).days + 1
    assert body["series"][0]["label"] == "1"
    assert body["series"][-1]["label"] == str(end.day)
    assert money(body["series"][0]["income"]) == "1000.00"
    assert money(body["series"][-1]["expense"]) == "250.00"
    assert money(body["series"][1]["income"]) == "0.00"
    assert money(body["income"]) == "1000.00"
    assert money(body["expense"]) == "250.00"
    assert money(body["net"]) == "750.00"
    assert Decimal(str(body["savings_rate"])) == Decimal("0.75")
    assert money(body["net_series"][0]) == "1000.00"
    assert money(body["net_series"][-1]) == "750.00"
    assert all(money(value) == "1000.00" for value in body["net_series"][:-1])


async def test_year_report_has_twelve_months(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "yillik")
    year = today_local().year - 1
    food = await category_id(client, headers, "expense", "Yemek")
    salary = await category_id(client, headers, "income", "Maaş")
    await _post(client, headers, tx_body(salary, "500.00", date(year, 1, 10), kind="income"))
    await _post(client, headers, tx_body(food, "200.00", date(year, 12, 10)))
    await _post(client, headers, tx_body(food, "50.00", date(year + 1, 1, 1)))

    response = await client.get(
        "/reports/summary",
        params={"period": "year", "anchor": f"{year}-06-15"},
        headers=headers,
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert len(body["series"]) == 12
    assert body["series"][0]["label"] == "Oca"
    assert body["series"][11]["label"] == "Ara"
    assert money(body["series"][0]["income"]) == "500.00"
    assert money(body["series"][11]["expense"]) == "200.00"
    assert money(body["series"][5]["income"]) == "0.00"
    assert money(body["net"]) == "300.00"
    assert money(body["net_series"][0]) == "500.00"
    assert money(body["net_series"][10]) == "500.00"
    assert money(body["net_series"][11]) == "300.00"


async def test_empty_period_has_zero_buckets_and_no_savings_rate(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "bos")
    monday = _past_monday(today_local()) - timedelta(days=14)
    response = await client.get(
        "/reports/summary",
        params={"period": "week", "anchor": monday.isoformat()},
        headers=headers,
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["savings_rate"] is None
    assert money(body["income"]) == "0.00"
    assert money(body["expense"]) == "0.00"
    assert money(body["net"]) == "0.00"
    assert body["expense_categories"] == []
    assert body["income_categories"] == []
    assert len(body["series"]) == 7
    assert all(money(item["income"]) == "0.00" and money(item["expense"]) == "0.00" for item in body["series"])
    assert [money(value) for value in body["net_series"]] == ["0.00"] * 7


async def test_savings_rate_is_negative_when_spending_exceeds_income(client: httpx.AsyncClient) -> None:
    headers = await register(client, "uid-1", "acik")
    day = today_local()
    food = await category_id(client, headers, "expense", "Yemek")
    salary = await category_id(client, headers, "income", "Maaş")
    await _post(client, headers, tx_body(salary, "100.00", day, kind="income"))
    await _post(client, headers, tx_body(food, "250.00", day))

    response = await client.get(
        "/reports/summary",
        params={"period": "month", "anchor": day.isoformat()},
        headers=headers,
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert money(body["net"]) == "-150.00"
    assert Decimal(str(body["savings_rate"])) == Decimal("-1.5")
