from datetime import date
from decimal import Decimal

import httpx

from app.core.config import settings
from app.core.errors import AppError
from app.services import tcmb
from app.services.tcmb import build_indicators
from tests.test_transactions import register


def _payloads() -> tuple[dict, dict, dict]:
    fx = {
        "items": [
            {"Tarih": "20-09-2026", "TP_DK_USD_S_YTL": "40.0000", "TP_DK_EUR_S_YTL": "48.0000"},
            {"Tarih": "22-10-2026", "TP_DK_USD_S_YTL": "41.1000", "TP_DK_EUR_S_YTL": "47.2000"},
            {"Tarih": "23-10-2026", "TP_DK_USD_S_YTL": None, "TP_DK_EUR_S_YTL": "null"},
            {"Tarih": "24-10-2026", "TP_DK_USD_S_YTL": "41.2500", "TP_DK_EUR_S_YTL": "47.8000"},
        ]
    }
    inflation = {
        "items": [
            {"Tarih": "2026-7", "TP_TUKFIY2025_GENEL": "108.00"},
            {"Tarih": "2026-8", "TP_TUKFIY2025_GENEL": "110.00"},
            {"Tarih": "2026-9", "TP_TUKFIY2025_GENEL": "112.75"},
            {"Tarih": "2026-10", "TP_TUKFIY2025_GENEL": "999"},
        ]
    }
    rate = {
        "items": [
            {"Tarih": "15-09-2026", "TP_APIFON4": "40"},
            {"Tarih": "22-10-2026", "TP_APIFON4": "37.5"},
            {"Tarih": "23-10-2026", "TP_APIFON4": "36"},
        ]
    }
    return fx, inflation, rate


def test_indicators_use_previous_close_previous_month_inflation_and_released_rate() -> None:
    fx, inflation, rate = _payloads()
    snapshot = build_indicators(fx, inflation, rate, date(2026, 10, 24))
    # 24 October is today, and the 23rd has no price, so the close is 22 October.
    assert snapshot.usd == Decimal("41.1000")
    assert snapshot.eur == Decimal("47.2000")
    assert snapshot.fx_date == date(2026, 10, 22)
    assert snapshot.inflation_percent == Decimal("2.50")
    assert snapshot.inflation_month == date(2026, 9, 1)
    assert snapshot.policy_rate == Decimal("36.00")
    assert snapshot.rate_date == date(2026, 10, 23)


def test_indicators_report_monthly_changes() -> None:
    fx, inflation, rate = _payloads()
    snapshot = build_indicators(fx, inflation, rate, date(2026, 10, 24))
    assert snapshot.usd_change == Decimal("2.75")
    assert snapshot.eur_change == Decimal("-1.67")
    assert snapshot.rate_change == Decimal("-10.00")
    # September 2.50 against August 1.85.
    assert snapshot.inflation_change == Decimal("0.65")


def test_unchanged_rate_stays_on_the_previous_month() -> None:
    fx, inflation, _rate = _payloads()
    rate = {
        "items": [
            {"Tarih": "15-08-2026", "TP_APIFON4": "36"},
            {"Tarih": "15-09-2026", "TP_APIFON4": "36"},
            {"Tarih": "23-10-2026", "TP_APIFON4": "36"},
        ]
    }
    snapshot = build_indicators(fx, inflation, rate, date(2026, 10, 24))
    assert snapshot.policy_rate == Decimal("36.00")
    assert snapshot.rate_date == date(2026, 9, 15)
    assert snapshot.rate_change == Decimal("0.00")


def test_changes_are_empty_without_a_month_of_history() -> None:
    fx = {"items": [{"Tarih": "24-10-2026", "TP_DK_USD_S_YTL": "41.25", "TP_DK_EUR_S_YTL": "47.8"}]}
    rate = {"items": [{"Tarih": "10-10-2026", "TP_APIFON4": "36"}, {"Tarih": "23-10-2026", "TP_APIFON4": "36"}]}
    inflation = {
        "items": [
            {"Tarih": "2026-8", "TP_TUKFIY2025_GENEL": "110"},
            {"Tarih": "2026-9", "TP_TUKFIY2025_GENEL": "112.75"},
        ]
    }
    snapshot = build_indicators(fx, inflation, rate, date(2026, 10, 24))
    assert snapshot.usd_change is None
    assert snapshot.eur_change is None
    assert snapshot.rate_change is None
    assert snapshot.inflation_change is None


def test_inflation_falls_back_to_the_latest_published_month() -> None:
    fx, _, rate = _payloads()
    inflation = {
        "items": [
            {"Tarih": "2026-7", "TP_TUKFIY2025_GENEL": "100"},
            {"Tarih": "2026-8", "TP_TUKFIY2025_GENEL": "101"},
        ]
    }
    snapshot = build_indicators(fx, inflation, rate, date(2026, 10, 24))
    assert snapshot.inflation_month == date(2026, 8, 1)
    assert snapshot.inflation_percent == Decimal("1.00")


def test_missing_series_is_an_unavailable_error() -> None:
    try:
        build_indicators({"items": []}, {"items": []}, {"items": []}, date(2026, 10, 24))
    except AppError as exc:
        assert exc.status_code == 502
        assert exc.detail["message"] == "TCMB verisi şu an alınamadı."
    else:
        raise AssertionError("expected AppError")


async def test_indicators_require_auth(client: httpx.AsyncClient) -> None:
    response = await client.get("/reports/indicators")
    assert response.status_code == 401


async def test_indicators_without_key(client: httpx.AsyncClient, monkeypatch) -> None:
    headers = await register(client, "uid-tcmb", "kurlar")
    tcmb.clear_cache()
    monkeypatch.setattr(settings, "tcmb_evds_key", "")
    response = await client.get("/reports/indicators", headers=headers)
    assert response.status_code == 503
    assert response.json()["message"] == "TCMB anahtarı tanımlı değil."


async def test_indicators_route_returns_the_snapshot(client: httpx.AsyncClient, monkeypatch) -> None:
    headers = await register(client, "uid-tcmb-2", "kurlar2")
    fx, inflation, rate = _payloads()

    async def fake() -> object:
        return build_indicators(fx, inflation, rate, date(2026, 10, 24))

    monkeypatch.setattr(tcmb, "current_indicators", fake)
    response = await client.get("/reports/indicators", headers=headers)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["usd"] == "41.1000"
    assert body["eur"] == "47.2000"
    assert body["fx_date"] == "2026-10-22"
    assert body["inflation_percent"] == "2.50"
    assert body["inflation_month"] == "2026-09-01"
    assert body["policy_rate"] == "36.00"
    assert body["rate_date"] == "2026-10-23"
    assert body["usd_change"] == "2.75"
    assert body["rate_change"] == "-10.00"
    assert body["inflation_change"] == "0.65"
