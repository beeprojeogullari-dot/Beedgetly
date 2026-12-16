from datetime import date
from decimal import Decimal

import httpx

from app.services.investments import build_returns, month_end_closes, per_gram, year_change
from app.services import investments
from tests.test_transactions import register


def test_month_end_closes_skip_the_open_month() -> None:
    closes = month_end_closes(
        [
            (date(2026, 9, 30), Decimal("9")),
            (date(2026, 10, 10), Decimal("10")),
            (date(2026, 10, 31), Decimal("12")),
            (date(2026, 11, 28), Decimal("15")),
        ],
        date(2026, 11, 28),
        count=2,
    )
    assert closes == [(date(2026, 9, 30), Decimal("9")), (date(2026, 10, 31), Decimal("12"))]
    assert per_gram([(date(2026, 10, 31), Decimal("74000"))]) == [(date(2026, 10, 31), Decimal("74.00"))]


def test_year_change_uses_the_earlier_business_day_and_rounds() -> None:
    # 23 Nov 2025 was a Sunday, so the comparison uses the Friday before it.
    points = [
        (date(2025, 11, 21), Decimal("100")),
        (date(2026, 11, 23), Decimal("110.126")),
    ]
    change, start, end = year_change(points, date(2026, 11, 28))
    assert start == date(2025, 11, 21)
    assert end == date(2026, 11, 23)
    assert change == Decimal("10.13")


def test_gold_uses_todays_close_not_an_older_month() -> None:
    gold = [
        (date(2025, 11, 28), Decimal("100")),
        (date(2026, 5, 1), Decimal("150")),
        (date(2026, 11, 28), Decimal("160")),
    ]
    item = next(row for row in build_returns(None, gold, None, None, date(2026, 11, 28)).items if row.code == "gold")
    assert item.start_date == date(2025, 11, 28)
    assert item.end_date == date(2026, 11, 28)
    assert item.change == Decimal("60.00")


def test_a_failed_source_leaves_the_other_assets() -> None:
    fx = {
        "items": [
            {"Tarih": "21-11-2025", "TP_DK_USD_S_YTL": "40", "TP_DK_EUR_S_YTL": "44"},
            {"Tarih": "27-11-2026", "TP_DK_USD_S_YTL": "50", "TP_DK_EUR_S_YTL": "55"},
        ]
    }
    bist = {
        "items": [
            {"Tarih": "21-11-2025", "TP_MK_F_BILESIK": "10000"},
            {"Tarih": "26-11-2026", "TP_MK_F_BILESIK": "11000"},
        ]
    }
    btc = [
        (date(2025, 11, 21), Decimal("4000000")),
        (date(2026, 11, 27), Decimal("3000000")),
    ]
    result = build_returns(fx, None, bist, btc, date(2026, 11, 28))
    by_code = {item.code: item for item in result.items}
    assert [item.code for item in result.items] == ["usd", "eur", "gold", "silver", "btc", "bist"]
    assert by_code["gold"].change is None
    assert by_code["silver"].change is None
    assert by_code["gold"].start_date is None
    assert by_code["usd"].change == Decimal("25.00")
    assert by_code["eur"].change == Decimal("25.00")
    assert by_code["bist"].change == Decimal("10.00")
    assert by_code["btc"].change == Decimal("-25.00")
    assert by_code["btc"].start_date == date(2025, 11, 21)


async def test_investments_require_auth(client: httpx.AsyncClient) -> None:
    response = await client.get("/reports/investments")
    assert response.status_code == 401


async def test_investments_route_returns_the_snapshot(client: httpx.AsyncClient, monkeypatch) -> None:
    headers = await register(client, "uid-invest", "yatirim")
    fx = {
        "items": [
            {"Tarih": "21-11-2025", "TP_DK_USD_S_YTL": "40", "TP_DK_EUR_S_YTL": "48"},
            {"Tarih": "27-11-2026", "TP_DK_USD_S_YTL": "42", "TP_DK_EUR_S_YTL": "48"},
        ]
    }
    snapshot = build_returns(fx, None, None, None, date(2026, 11, 28))

    async def fake():
        return snapshot

    monkeypatch.setattr(investments, "current_returns", fake)
    response = await client.get("/reports/investments", headers=headers)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["items"][0]["code"] == "usd"
    assert body["items"][0]["change"] == "5.00"
    assert body["items"][0]["start_date"] == "2025-11-21"
    assert body["items"][2]["change"] is None
