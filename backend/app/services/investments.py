import asyncio
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal

import httpx

from app.core.config import settings
from app.core.errors import AppError
from app.core.time import today_local
from app.schemas.reports import InvestmentReturn, InvestmentReturns, PricePoint
from app.services.tcmb import _decimal, _get, _percent, _points

_USD = "TP.DK.USD.S.YTL"
_EUR = "TP.DK.EUR.S.YTL"
_BIST = "TP.MK.F.BILESIK"
# Borsa İstanbul closing prices, published by EVDS in TRY per kilogram.
_GOLD = "TP.ALTINPIYASA.KAP02"
_SILVER = "TP.GUMUSPIYASA.KAP02"
_GRAMS_PER_KILO = Decimal(1000)
# Bitcoin is the only series taken from Binance.
_BTC_SYMBOL = "BTCTRY"
_KLINES_URL = "https://api.binance.com/api/v3/klines"
_CACHE_TTL = timedelta(hours=6)
_WINDOW = timedelta(days=800)

_cache_value: InvestmentReturns | None = None
_cache_at: datetime | None = None
_cache_day: date | None = None
_lock = asyncio.Lock()


def clear_cache() -> None:
    global _cache_value, _cache_at, _cache_day
    _cache_value = None
    _cache_at = None
    _cache_day = None


def _shift_year(day: date) -> date:
    try:
        return day.replace(year=day.year - 1)
    except ValueError:
        return day.replace(year=day.year - 1, day=28)


def year_change(
    points: list[tuple[date, Decimal]],
    today: date,
) -> tuple[Decimal | None, date | None, date | None]:
    """Percent change of the latest point against the closest one on or before a year earlier.

    A missing business day, such as a weekend, uses the latest earlier point.
    """
    eligible = [(day, value) for day, value in points if day <= today]
    if not eligible:
        return None, None, None
    end_day, end_value = eligible[-1]
    earlier = [(day, value) for day, value in eligible if day <= _shift_year(end_day) and value != 0]
    if not earlier:
        return None, None, None
    start_day, start_value = earlier[-1]
    return _percent(end_value, start_value), start_day, end_day


def _safe_points(payload: dict | None, code: str) -> list[tuple[date, Decimal]] | None:
    if payload is None:
        return None
    try:
        return _points(payload, code)
    except (KeyError, TypeError, ValueError):
        return None


def month_end_closes(
    points: list[tuple[date, Decimal]],
    today: date,
    count: int = 12,
) -> list[tuple[date, Decimal]]:
    """Last close of each of the last `count` completed months.

    The open month is left out. Its close is added when the next month begins.
    """
    year, month = today.year, today.month - 1
    if month == 0:
        year -= 1
        month = 12
    months: list[tuple[int, int]] = []
    for _ in range(count):
        months.append((year, month))
        month -= 1
        if month == 0:
            year -= 1
            month = 12
    months.reverse()
    by_month: dict[tuple[int, int], tuple[date, Decimal]] = {}
    for day, value in points:
        current = by_month.get((day.year, day.month))
        if current is None or day >= current[0]:
            by_month[(day.year, day.month)] = (day, value)
    return [by_month[key] for key in months if key in by_month]


def per_gram(points: list[tuple[date, Decimal]] | None) -> list[tuple[date, Decimal]] | None:
    """EVDS precious-metal closes are TRY per kilogram. The chart shows TRY per gram."""
    if points is None:
        return None
    return [(day, (value / _GRAMS_PER_KILO).quantize(Decimal("0.01"))) for day, value in points]


def _history(points: list[tuple[date, Decimal]] | None, today: date) -> list[PricePoint]:
    if not points:
        return []
    return [PricePoint(date=day, value=value) for day, value in month_end_closes(points, today)]


def _item(
    code: str,
    name: str,
    points: list[tuple[date, Decimal]] | None,
    today: date,
) -> InvestmentReturn:
    if points is None:
        return InvestmentReturn(code=code, name=name, change=None, start_date=None, end_date=None, history=[])
    change, start, end = year_change(points, today)
    return InvestmentReturn(
        code=code,
        name=name,
        change=change,
        start_date=start,
        end_date=end,
        history=_history(points, today),
    )


def build_returns(
    fx_payload: dict | None,
    gold_points: list[tuple[date, Decimal]] | None,
    bist_payload: dict | None,
    btc_points: list[tuple[date, Decimal]] | None,
    today: date,
    silver_points: list[tuple[date, Decimal]] | None = None,
) -> InvestmentReturns:
    fx_usd = _safe_points(fx_payload, _USD)
    fx_eur = _safe_points(fx_payload, _EUR)
    return InvestmentReturns(
        items=[
            _item("usd", "Dolar", fx_usd, today),
            _item("eur", "Euro", fx_eur, today),
            _item("gold", "Altın", gold_points, today),
            _item("silver", "Gümüş", silver_points, today),
            _item("btc", "Bitcoin", btc_points, today),
            _item("bist", "BIST 100", _safe_points(bist_payload, _BIST), today),
        ]
    )


def _btc_points(payload: object) -> list[tuple[date, Decimal]] | None:
    if not isinstance(payload, list):
        return None
    points: list[tuple[date, Decimal]] = []
    for row in payload:
        if not isinstance(row, list) or len(row) < 5:
            continue
        close = _decimal(row[4])
        if close is None:
            continue
        try:
            day = datetime.fromtimestamp(int(row[0]) / 1000, timezone.utc).date()
        except (TypeError, ValueError, OSError):
            continue
        points.append((day, close))
    points.sort(key=lambda pair: pair[0])
    return points


async def _klines(
    client: httpx.AsyncClient,
    symbol: str,
    start: date,
    end: date,
) -> list[tuple[date, Decimal]] | None:
    start_ms = int(datetime(start.year, start.month, start.day, tzinfo=timezone.utc).timestamp() * 1000)
    end_ms = int(datetime(end.year, end.month, end.day, 23, 59, tzinfo=timezone.utc).timestamp() * 1000)
    try:
        response = await client.get(
            _KLINES_URL,
            params={"symbol": symbol, "interval": "1d", "startTime": start_ms, "endTime": end_ms, "limit": 1000},
            timeout=20,
        )
    except httpx.HTTPError:
        return None
    if response.status_code != 200:
        return None
    try:
        return _btc_points(response.json())
    except ValueError:
        return None


async def _optional_series(
    client: httpx.AsyncClient,
    key: str,
    series: str,
    start: date,
    end: date,
    frequency: int | None = None,
) -> dict | None:
    try:
        return await _get(client, key, series, start, end, frequency)
    except (AppError, httpx.HTTPError, ValueError):
        return None


async def current_returns() -> InvestmentReturns:
    global _cache_value, _cache_at, _cache_day
    async with _lock:
        now = datetime.now(timezone.utc)
        today = today_local()
        if (
            _cache_value is not None
            and _cache_at is not None
            and _cache_day == today
            and now - _cache_at < _CACHE_TTL
        ):
            return _cache_value
        key = settings.tcmb_evds_key.strip()
        if not key:
            raise AppError(503, "tcmb_unconfigured", "TCMB anahtarı tanımlı değil.")
        start = today - _WINDOW
        async with httpx.AsyncClient() as client:
            fx, metals, bist, btc = await asyncio.gather(
                _optional_series(client, key, f"{_USD}-{_EUR}", start, today),
                _optional_series(client, key, f"{_GOLD}-{_SILVER}", start, today),
                _optional_series(client, key, _BIST, start, today),
                _klines(client, _BTC_SYMBOL, start, today),
            )
        snapshot = build_returns(
            fx,
            per_gram(_safe_points(metals, _GOLD)),
            bist,
            btc,
            today,
            per_gram(_safe_points(metals, _SILVER)),
        )
        _cache_value = snapshot
        _cache_at = now
        _cache_day = today
        return snapshot
