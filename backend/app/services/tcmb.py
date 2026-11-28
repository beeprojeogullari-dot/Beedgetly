import asyncio
from datetime import date, datetime, timedelta, timezone
from decimal import ROUND_HALF_UP, Decimal

import httpx

from app.core.config import settings
from app.core.errors import AppError
from app.core.time import today_local
from app.schemas.reports import TcmbIndicators

_BASE = "https://evds3.tcmb.gov.tr/igmevdsms-dis/series="
_USD = "TP.DK.USD.S.YTL"
_EUR = "TP.DK.EUR.S.YTL"
_INFLATION = "TP.TUKFIY2025.GENEL"
_RATE = "TP.APIFON4"
_CACHE_TTL = timedelta(hours=6)
_MONTH = timedelta(days=30)
_DAILY_WINDOW = timedelta(days=75)
_UNAVAILABLE = "TCMB verisi şu an alınamadı."

_cache_value: TcmbIndicators | None = None
_cache_at: datetime | None = None
_cache_day: date | None = None
_lock = asyncio.Lock()


def clear_cache() -> None:
    global _cache_value, _cache_at, _cache_day
    _cache_value = None
    _cache_at = None
    _cache_day = None


def _series_key(code: str) -> str:
    return code.replace(".", "_")


def _parse_tarih(value: object) -> date:
    text = str(value).strip()
    parts = text.split("-")
    if len(parts) == 3 and len(parts[0]) == 2:
        day, month, year = (int(part) for part in parts)
        return date(year, month, day)
    if len(parts) == 3 and len(parts[0]) == 4:
        year, month, day = (int(part) for part in parts)
        return date(year, month, day)
    if len(parts) == 2 and len(parts[0]) == 4:
        year, month = (int(part) for part in parts)
        return date(year, month, 1)
    raise ValueError(text)


def _decimal(raw: object) -> Decimal | None:
    if raw is None:
        return None
    text = str(raw).strip().replace(",", ".")
    if text == "" or text.lower() == "null":
        return None
    return Decimal(text)


def _points(payload: dict, code: str) -> list[tuple[date, Decimal]]:
    key = _series_key(code)
    points: list[tuple[date, Decimal]] = []
    for item in payload.get("items") or []:
        if not isinstance(item, dict):
            continue
        value = _decimal(item.get(key, item.get(code)))
        if value is None:
            continue
        points.append((_parse_tarih(item.get("Tarih") or item.get("tarih")), value))
    points.sort(key=lambda pair: pair[0])
    return points


def _latest(points: list[tuple[date, Decimal]]) -> tuple[date, Decimal]:
    if not points:
        raise ValueError("empty series")
    return points[-1]


def _closes_before_today(
    points: list[tuple[date, Decimal]],
    today: date,
) -> list[tuple[date, Decimal]]:
    """Daily closes up to the previous day. Today's print is not a close yet."""
    earlier = [(day, value) for day, value in points if day < today]
    return earlier or list(points)


def _shift_month(day: date, delta: int) -> date:
    index = day.year * 12 + day.month - 1 + delta
    year, month = divmod(index, 12)
    return date(year, month + 1, 1)


def _months_ago(today: date, months: int) -> date:
    return _shift_month(date(today.year, today.month, 1), -months)


def _percent(value: Decimal, base: Decimal) -> Decimal:
    return ((value - base) / base * Decimal(100)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def _month_change(points: list[tuple[date, Decimal]]) -> Decimal | None:
    """Percent change of the latest point against the latest one at least 30 days older."""
    if not points:
        return None
    latest_day, latest = points[-1]
    earlier = [value for day, value in points if day <= latest_day - _MONTH]
    if not earlier or earlier[-1] == 0:
        return None
    return _percent(latest, earlier[-1])


def _inflation(points: list[tuple[date, Decimal]], today: date) -> tuple[Decimal, date, Decimal | None]:
    by_month = {date(day.year, day.month, 1): value for day, value in points}
    current = date(today.year, today.month, 1)
    months = sorted(month for month in by_month if month < current)
    if len(months) < 2:
        raise ValueError("inflation")
    previous = _shift_month(current, -1)
    before = _shift_month(previous, -1)
    if previous in by_month and before in by_month and by_month[before] != 0:
        target = previous
    else:
        target = months[-1]
    prior = _shift_month(target, -1)
    if prior not in by_month:
        prior = months[months.index(target) - 1]
    if by_month[prior] == 0:
        raise ValueError("inflation")
    change = _percent(by_month[target], by_month[prior])
    older = _shift_month(prior, -1)
    if older in by_month and by_month[older] != 0:
        return change, target, change - _percent(by_month[prior], by_month[older])
    return change, target, None


def _released_rate(
    points: list[tuple[date, Decimal]],
    today: date,
) -> tuple[date, Decimal, Decimal | None]:
    """Policy rate stays on the previous month until a different rate is published."""
    usable = [(day, value) for day, value in points if day <= today]
    if not usable:
        raise ValueError("empty series")
    month_start = date(today.year, today.month, 1)
    prior = [(day, value) for day, value in usable if day < month_start]
    current = [(day, value) for day, value in usable if day >= month_start]
    if prior and (not current or current[-1][1] == prior[-1][1]):
        chosen_day, chosen = prior[-1]
    else:
        chosen_day, chosen = usable[-1]
    as_of = [(day, value) for day, value in usable if day <= chosen_day]
    return chosen_day, chosen, _month_change(as_of)


def build_indicators(
    fx_payload: dict,
    inflation_payload: dict,
    rate_payload: dict,
    today: date,
) -> TcmbIndicators:
    try:
        usd_points = _closes_before_today(_points(fx_payload, _USD), today)
        eur_points = _closes_before_today(_points(fx_payload, _EUR), today)
        usd_day, usd = _latest(usd_points)
        eur_day, eur = _latest(eur_points)
        fx_day = min(usd_day, eur_day)
        usd_day, usd = _latest([(day, value) for day, value in usd_points if day <= fx_day])
        eur_day, eur = _latest([(day, value) for day, value in eur_points if day <= fx_day])
        inflation, inflation_month, inflation_change = _inflation(
            _points(inflation_payload, _INFLATION), today
        )
        rate_day, rate, rate_change = _released_rate(_points(rate_payload, _RATE), today)
    except (ArithmeticError, ValueError, KeyError) as exc:
        raise AppError(502, "tcmb_unavailable", _UNAVAILABLE) from exc
    return TcmbIndicators(
        usd_change=_month_change([(day, value) for day, value in usd_points if day <= fx_day]),
        eur_change=_month_change([(day, value) for day, value in eur_points if day <= fx_day]),
        rate_change=rate_change,
        inflation_change=inflation_change,
        usd=usd.quantize(Decimal("0.0001"), rounding=ROUND_HALF_UP),
        eur=eur.quantize(Decimal("0.0001"), rounding=ROUND_HALF_UP),
        fx_date=fx_day,
        inflation_percent=inflation,
        inflation_month=inflation_month,
        policy_rate=rate.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP),
        rate_date=rate_day,
    )


async def _get(client: httpx.AsyncClient, key: str, series: str, start: date, end: date, frequency: int | None = None) -> dict:
    parts = [
        f"startDate={start.strftime('%d-%m-%Y')}",
        f"endDate={end.strftime('%d-%m-%Y')}",
        "type=json",
    ]
    if frequency is not None:
        parts.append(f"frequency={frequency}")
    # EVDS reads these fields from the path. A normal query string is ignored.
    url = f"{_BASE}{series}&{'&'.join(parts)}"
    response = await client.get(url, headers={"key": key}, timeout=20)
    if response.status_code != 200:
        raise AppError(502, "tcmb_unavailable", _UNAVAILABLE)
    payload = response.json()
    if not isinstance(payload, dict):
        raise AppError(502, "tcmb_unavailable", _UNAVAILABLE)
    return payload


async def current_indicators() -> TcmbIndicators:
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
        try:
            async with httpx.AsyncClient() as client:
                fx, inflation, rate = await asyncio.gather(
                    _get(client, key, f"{_USD}-{_EUR}", today - _DAILY_WINDOW, today),
                    _get(client, key, _INFLATION, _months_ago(today, 14), today, frequency=5),
                    _get(client, key, _RATE, today - _DAILY_WINDOW, today),
                )
        except (httpx.HTTPError, ValueError) as exc:
            raise AppError(502, "tcmb_unavailable", _UNAVAILABLE) from exc
        snapshot = build_indicators(fx, inflation, rate, today)
        _cache_value = snapshot
        _cache_at = now
        _cache_day = today
        return snapshot
