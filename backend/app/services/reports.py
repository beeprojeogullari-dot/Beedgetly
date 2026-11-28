import uuid
from datetime import date, timedelta
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import User
from app.models.finance import Category, CategoryKind, Transaction
from app.schemas.reports import CategorySlice, ReportBucket, ReportPeriod, ReportSummary

_CENT = Decimal("0.01")
_RATE = Decimal("0.0001")
_ZERO = Decimal("0.00")

# Monday-first, matching date.weekday() and the mobile period helper.
_WEEKDAYS = ("Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz")
_MONTHS = ("Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara")


def _money(value: Decimal) -> Decimal:
    return Decimal(value).quantize(_CENT, rounding=ROUND_HALF_UP)


def _add(left: Decimal, right: Decimal) -> Decimal:
    return _money(left + right)


def period_bounds(period: ReportPeriod, anchor: date) -> tuple[date, date]:
    """Inclusive range. Weeks start on Monday."""
    if period == ReportPeriod.week:
        start = anchor - timedelta(days=anchor.weekday())
        return start, start + timedelta(days=6)
    if period == ReportPeriod.month:
        start = anchor.replace(day=1)
        if start.month == 12:
            next_month = date(start.year + 1, 1, 1)
        else:
            next_month = date(start.year, start.month + 1, 1)
        return start, next_month - timedelta(days=1)
    start = date(anchor.year, 1, 1)
    return start, date(anchor.year, 12, 31)


def _buckets(period: ReportPeriod, start: date, end: date) -> list[tuple[date, date, str]]:
    if period == ReportPeriod.week:
        return [
            (start + timedelta(days=index), start + timedelta(days=index), _WEEKDAYS[index])
            for index in range(7)
        ]
    if period == ReportPeriod.month:
        days: list[tuple[date, date, str]] = []
        day = start
        while day <= end:
            days.append((day, day, str(day.day)))
            day += timedelta(days=1)
        return days
    year = start.year
    months: list[tuple[date, date, str]] = []
    for month in range(1, 13):
        month_start = date(year, month, 1)
        if month == 12:
            month_end = date(year, 12, 31)
        else:
            month_end = date(year, month + 1, 1) - timedelta(days=1)
        months.append((month_start, month_end, _MONTHS[month - 1]))
    return months


def _bucket_index(period: ReportPeriod, start: date, day: date) -> int:
    if period == ReportPeriod.year:
        return day.month - 1
    return (day - start).days


def _slices(
    rows: dict[uuid.UUID, dict],
    total: Decimal,
) -> list[CategorySlice]:
    if total <= 0:
        return []
    ordered = sorted(rows.values(), key=lambda row: (-row["amount"], row["name"]))
    return [
        CategorySlice(
            category_id=row["id"],
            name=row["name"],
            color=row["color"],
            amount=row["amount"],
            share=(row["amount"] / total).quantize(_RATE, rounding=ROUND_HALF_UP),
        )
        for row in ordered
        if row["amount"] > 0
    ]


async def summary(db: AsyncSession, user: User, period: ReportPeriod, anchor: date) -> ReportSummary:
    from app.services.fixed_expenses import record_due_occurrences

    await record_due_occurrences(db, user)
    start, end = period_bounds(period, anchor)
    buckets = _buckets(period, start, end)
    income_buckets = [_ZERO] * len(buckets)
    expense_buckets = [_ZERO] * len(buckets)
    by_category: dict[CategoryKind, dict[uuid.UUID, dict]] = {
        CategoryKind.income: {},
        CategoryKind.expense: {},
    }

    rows = await db.execute(
        select(
            Transaction.occurred_on,
            Transaction.kind,
            Category.id,
            Category.name,
            Category.color,
            func.sum(Transaction.amount),
        )
        .join(Category, Category.id == Transaction.category_id)
        .where(
            Transaction.user_id == user.id,
            Transaction.occurred_on >= start,
            Transaction.occurred_on <= end,
        )
        .group_by(
            Transaction.occurred_on,
            Transaction.kind,
            Category.id,
            Category.name,
            Category.color,
        )
    )

    for occurred_on, kind_value, category_id, name, color, total in rows:
        kind = CategoryKind(kind_value)
        amount = _money(Decimal(total))
        index = _bucket_index(period, start, occurred_on)
        if not 0 <= index < len(buckets):
            continue
        if kind == CategoryKind.income:
            income_buckets[index] = _add(income_buckets[index], amount)
        else:
            expense_buckets[index] = _add(expense_buckets[index], amount)
        slot = by_category[kind].setdefault(
            category_id,
            {"id": category_id, "name": name, "color": color, "amount": _ZERO},
        )
        slot["amount"] = _add(slot["amount"], amount)

    income = _ZERO
    expense = _ZERO
    series: list[ReportBucket] = []
    net_series: list[Decimal] = []
    running = _ZERO
    for index, (bucket_start, bucket_end, label) in enumerate(buckets):
        bucket_income = income_buckets[index]
        bucket_expense = expense_buckets[index]
        income = _add(income, bucket_income)
        expense = _add(expense, bucket_expense)
        running = _add(running, bucket_income - bucket_expense)
        series.append(
            ReportBucket(
                label=label,
                start=bucket_start,
                end=bucket_end,
                income=bucket_income,
                expense=bucket_expense,
            )
        )
        net_series.append(running)

    savings_rate = None if income == 0 else ((income - expense) / income).quantize(_RATE, rounding=ROUND_HALF_UP)
    return ReportSummary(
        period=period,
        anchor=anchor,
        start=start,
        end=end,
        income=income,
        expense=expense,
        net=_money(income - expense),
        savings_rate=savings_rate,
        series=series,
        net_series=net_series,
        expense_categories=_slices(by_category[CategoryKind.expense], expense),
        income_categories=_slices(by_category[CategoryKind.income], income),
    )
