import calendar
import uuid
from datetime import date, timedelta
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.errors import AppError
from app.core.time import today_local
from app.models import User
from app.services.achievements import grant_pending
from app.models.finance import HabitLog, HabitType
from app.models.user import UserProfile
from app.schemas.habits import (
    HabitBucket,
    HabitChartPeriod,
    HabitLogIn,
    HabitLogOut,
    HabitLogPage,
    HabitSlice,
    HabitSummary,
    HabitTypeIn,
    HabitTypeOut,
)
from app.services.transactions import _decode_cursor, _encode_cursor

_CENT = Decimal("0.01")
_QTY = Decimal("0.01")
_RATE = Decimal("0.0001")
_ZERO = Decimal("0.00")
_ZERO_QTY = Decimal("0.00")
_MONTHS = ("Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara")


def _money(value: Decimal) -> Decimal:
    return Decimal(value).quantize(_CENT, rounding=ROUND_HALF_UP)


def _qty(value: Decimal) -> Decimal:
    return Decimal(value).quantize(_QTY, rounding=ROUND_HALF_UP)


def total_cost(quantity: Decimal, unit_cost: Decimal) -> Decimal:
    return _money(quantity * unit_cost)


def _month_bounds(anchor: date) -> tuple[date, date]:
    start = anchor.replace(day=1)
    last = calendar.monthrange(start.year, start.month)[1]
    return start, date(start.year, start.month, last)


def _buckets(period: HabitChartPeriod, anchor: date) -> tuple[date, date, list[tuple[date, date, str]]]:
    if period == HabitChartPeriod.month:
        start = date(anchor.year, 1, 1)
        end = date(anchor.year, 12, 31)
        months: list[tuple[date, date, str]] = []
        for month in range(1, 13):
            month_start = date(anchor.year, month, 1)
            last = calendar.monthrange(anchor.year, month)[1]
            months.append((month_start, date(anchor.year, month, last), _MONTHS[month - 1]))
        return start, end, months

    start, end = _month_bounds(anchor)
    if period == HabitChartPeriod.day:
        days: list[tuple[date, date, str]] = []
        cursor = start
        while cursor <= end:
            days.append((cursor, cursor, str(cursor.day)))
            cursor += timedelta(days=1)
        return start, end, days

    weeks: list[tuple[date, date, str]] = []
    cursor = start
    while cursor <= end:
        week_end = cursor + timedelta(days=6 - cursor.weekday())
        if week_end > end:
            week_end = end
        weeks.append((cursor, week_end, f"{cursor.day}–{week_end.day}"))
        cursor = week_end + timedelta(days=1)
    return start, end, weeks


def _bucket_index(buckets: list[tuple[date, date, str]], day: date) -> int | None:
    for index, (start, end, _) in enumerate(buckets):
        if start <= day <= end:
            return index
    return None


async def _visible_type(db: AsyncSession, user: User, type_id: uuid.UUID) -> HabitType:
    row = await db.get(HabitType, type_id)
    if row is None or (row.user_id is not None and row.user_id != user.id):
        raise AppError(404, "not_found", "Alışkanlık bulunamadı.")
    return row


async def list_types(db: AsyncSession, user: User) -> list[HabitType]:
    rows = list(
        await db.scalars(select(HabitType).where((HabitType.user_id.is_(None)) | (HabitType.user_id == user.id)))
    )
    rows.sort(key=lambda row: (0 if row.is_system else 1, row.name.casefold()))
    return rows


async def create_type(db: AsyncSession, user: User, data: HabitTypeIn) -> HabitType:
    clash = await db.scalar(
        select(HabitType.id).where(
            func.lower(HabitType.name) == data.name.casefold(),
            (HabitType.user_id.is_(None)) | (HabitType.user_id == user.id),
        )
    )
    if clash is not None:
        raise AppError(409, "habit_exists", "Bu alışkanlık zaten var.")
    row = HabitType(
        user_id=user.id,
        name=data.name,
        icon=data.icon,
        unit_label=data.unit_label,
        default_unit_cost=data.default_unit_cost,
        is_system=False,
    )
    db.add(row)
    try:
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise AppError(409, "habit_exists", "Bu alışkanlık zaten var.") from None
    await db.refresh(row)
    return row


def _log_out(row: HabitLog) -> HabitLogOut:
    return HabitLogOut.model_validate(row)


async def _owned_log(db: AsyncSession, user: User, log_id: uuid.UUID) -> HabitLog:
    row = await db.scalar(
        select(HabitLog)
        .where(HabitLog.id == log_id, HabitLog.user_id == user.id)
        .options(selectinload(HabitLog.habit_type))
    )
    if row is None:
        raise AppError(404, "not_found", "Kayıt bulunamadı.")
    return row


async def list_logs(
    db: AsyncSession,
    user: User,
    *,
    from_date: date | None,
    to_date: date | None,
    habit_type_id: uuid.UUID | None,
    limit: int,
    cursor: str | None,
) -> HabitLogPage:
    if from_date is not None and to_date is not None and from_date > to_date:
        raise AppError(422, "validation_error", "Başlangıç tarihi bitişten sonra olamaz.")
    stmt = (
        select(HabitLog)
        .where(HabitLog.user_id == user.id)
        .options(selectinload(HabitLog.habit_type))
        .order_by(HabitLog.occurred_on.desc(), HabitLog.id.desc())
    )
    if from_date is not None:
        stmt = stmt.where(HabitLog.occurred_on >= from_date)
    if to_date is not None:
        stmt = stmt.where(HabitLog.occurred_on <= to_date)
    if habit_type_id is not None:
        await _visible_type(db, user, habit_type_id)
        stmt = stmt.where(HabitLog.habit_type_id == habit_type_id)
    if cursor:
        day, log_id = _decode_cursor(cursor)
        stmt = stmt.where((HabitLog.occurred_on < day) | ((HabitLog.occurred_on == day) & (HabitLog.id < log_id)))
    rows = list(await db.scalars(stmt.limit(limit + 1)))
    has_more = len(rows) > limit
    page = rows[:limit]
    next_cursor = _encode_cursor(page[-1].occurred_on, page[-1].id) if has_more and page else None
    return HabitLogPage(items=[_log_out(row) for row in page], next_cursor=next_cursor)


async def _fill(db: AsyncSession, user: User, row: HabitLog, data: HabitLogIn) -> None:
    habit = await _visible_type(db, user, data.habit_type_id)
    row.habit_type_id = habit.id
    row.habit_type = habit
    row.occurred_on = data.occurred_on
    row.quantity = data.quantity
    row.unit_cost = data.unit_cost
    row.total_cost = total_cost(data.quantity, data.unit_cost)


async def create_log(db: AsyncSession, user: User, data: HabitLogIn) -> HabitLog:
    row = HabitLog(
        user_id=user.id,
        habit_type_id=data.habit_type_id,
        occurred_on=data.occurred_on,
        quantity=data.quantity,
        unit_cost=data.unit_cost,
        total_cost=_ZERO,
    )
    await _fill(db, user, row, data)
    db.add(row)
    await grant_pending(db, user, today_local())
    await db.commit()
    return await _owned_log(db, user, row.id)


async def update_log(db: AsyncSession, user: User, log_id: uuid.UUID, data: HabitLogIn) -> HabitLog:
    row = await _owned_log(db, user, log_id)
    await _fill(db, user, row, data)
    await db.commit()
    return await _owned_log(db, user, log_id)


async def delete_log(db: AsyncSession, user: User, log_id: uuid.UUID) -> None:
    row = await _owned_log(db, user, log_id)
    await db.delete(row)
    await db.commit()


async def summary(db: AsyncSession, user: User, period: HabitChartPeriod, anchor: date) -> HabitSummary:
    start, end, buckets = _buckets(period, anchor)
    costs = [_ZERO] * len(buckets)
    quantities = [_ZERO_QTY] * len(buckets)
    by_type: dict[uuid.UUID, dict] = {}
    rows = await db.execute(
        select(
            HabitLog.occurred_on,
            HabitType.id,
            HabitType.name,
            HabitType.icon,
            func.sum(HabitLog.total_cost),
            func.sum(HabitLog.quantity),
        )
        .join(HabitType, HabitType.id == HabitLog.habit_type_id)
        .where(HabitLog.user_id == user.id, HabitLog.occurred_on >= start, HabitLog.occurred_on <= end)
        .group_by(HabitLog.occurred_on, HabitType.id, HabitType.name, HabitType.icon)
    )
    for occurred_on, type_id, name, icon, cost, quantity in rows:
        amount = _money(Decimal(cost))
        qty = _qty(Decimal(quantity))
        index = _bucket_index(buckets, occurred_on)
        if index is None:
            continue
        costs[index] = _money(costs[index] + amount)
        quantities[index] = _qty(quantities[index] + qty)
        slot = by_type.setdefault(type_id, {"id": type_id, "name": name, "icon": icon, "cost": _ZERO, "quantity": _ZERO_QTY})
        slot["cost"] = _money(slot["cost"] + amount)
        slot["quantity"] = _qty(slot["quantity"] + qty)

    total = _ZERO
    series: list[HabitBucket] = []
    for index, (bucket_start, bucket_end, label) in enumerate(buckets):
        total = _money(total + costs[index])
        series.append(
            HabitBucket(
                label=label,
                start=bucket_start,
                end=bucket_end,
                cost=costs[index],
                quantity=quantities[index],
            )
        )

    ordered = sorted(by_type.values(), key=lambda row: (-row["cost"], row["name"]))
    slices = [
        HabitSlice(
            habit_type_id=row["id"],
            name=row["name"],
            icon=row["icon"],
            cost=row["cost"],
            quantity=row["quantity"],
            share=(row["cost"] / total).quantize(_RATE, rounding=ROUND_HALF_UP) if total > 0 else _ZERO,
        )
        for row in ordered
        if row["cost"] > 0
    ]
    income = await db.scalar(select(UserProfile.monthly_income).where(UserProfile.user_id == user.id))
    if period == HabitChartPeriod.month:
        annualized = total
        denominator = None if income is None else _money(income * 12)
    else:
        annualized = _money(total * 12)
        denominator = None if income is None else _money(income)
    share = None
    if denominator is not None and denominator > 0:
        share = (total / denominator).quantize(_RATE, rounding=ROUND_HALF_UP)
    return HabitSummary(
        period=period,
        anchor=anchor,
        start=start,
        end=end,
        total_cost=total,
        income_share=share,
        annualized_cost=annualized,
        series=series,
        by_type=slices,
    )


def type_out(row: HabitType) -> HabitTypeOut:
    return HabitTypeOut.model_validate(row)
