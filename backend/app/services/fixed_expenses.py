import calendar
import uuid
from datetime import date, datetime, timedelta
from decimal import ROUND_HALF_UP, Decimal
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.config import settings
from app.core.errors import AppError
from app.core.time import today_local
from app.services.achievements import grant_pending
from app.models import User
from app.models.finance import CategoryKind, ExpenseFrequency, FixedExpense, Transaction
from app.models.user import UserProfile
from app.schemas.finance import TransactionIn
from app.schemas.fixed_expenses import Attention, FixedExpenseIn, FixedExpenseItem, FixedExpenseList
from app.services.categories import visible_category

_CENT = Decimal("0.01")
_RATE = Decimal("0.0001")
_ZERO = Decimal("0.00")
_CATCH_UP_CAP = 400
_MONTHS = (
    "",
    "Ocak",
    "Şubat",
    "Mart",
    "Nisan",
    "Mayıs",
    "Haziran",
    "Temmuz",
    "Ağustos",
    "Eylül",
    "Ekim",
    "Kasım",
    "Aralık",
)


def clamped_due_date(year: int, month: int, due_day: int) -> date:
    """Day 31 (and other short months) lands on the last day of that month."""
    last = calendar.monthrange(year, month)[1]
    return date(year, month, min(due_day, last))


def _month_key(day: date) -> str:
    return f"{day.year:04d}-{day.month:02d}"


def _parse_period(value: str) -> tuple[int, int]:
    try:
        year_s, month_s = value.split("-", 1)
        year, month = int(year_s), int(month_s)
        if len(year_s) != 4 or not 1 <= month <= 12:
            raise ValueError
        return year, month
    except ValueError:
        raise AppError(422, "validation_error", "Dönem YYYY-AA biçiminde olmalı.") from None


def _local_day(moment: datetime) -> date:
    tz = ZoneInfo(settings.tz)
    if moment.tzinfo is None:
        moment = moment.replace(tzinfo=tz)
    return moment.astimezone(tz).date()


def period_key(frequency: ExpenseFrequency, day: date) -> str:
    if frequency == ExpenseFrequency.weekly:
        return day.isoformat()
    return _month_key(day)


def occurrences_between(item: FixedExpense, start: date, end: date) -> list[date]:
    """Due dates from start through end, both inclusive."""
    if start > end:
        return []
    if item.frequency == ExpenseFrequency.weekly:
        assert item.due_weekday is not None
        delta = (item.due_weekday - 1 - start.weekday()) % 7
        day = start + timedelta(days=delta)
        found: list[date] = []
        while day <= end:
            found.append(day)
            day += timedelta(days=7)
        return found
    if item.frequency == ExpenseFrequency.monthly:
        assert item.due_day is not None
        found = []
        year, month = start.year, start.month
        while (year, month) <= (end.year, end.month):
            due = clamped_due_date(year, month, item.due_day)
            if start <= due <= end:
                found.append(due)
            year, month = (year + 1, 1) if month == 12 else (year, month + 1)
        return found
    assert item.due_day is not None and item.due_month is not None
    found = []
    for year in range(start.year, end.year + 1):
        due = clamped_due_date(year, item.due_month, item.due_day)
        if start <= due <= end:
            found.append(due)
    return found


def _due_this_month(item: FixedExpense, today: date) -> bool:
    if item.frequency == ExpenseFrequency.weekly:
        return True
    if item.frequency == ExpenseFrequency.monthly:
        return True
    return item.due_month == today.month


def amount_due_this_month(item: FixedExpense, today: date) -> Decimal:
    """Planned amount falling in today's month. Weekly items count every occurrence."""
    if not item.is_active:
        return _ZERO
    if item.frequency == ExpenseFrequency.weekly:
        start = date(today.year, today.month, 1)
        end = date(today.year, today.month, calendar.monthrange(today.year, today.month)[1])
        return _money(item.amount * len(occurrences_between(item, start, end)))
    if _due_this_month(item, today):
        return item.amount
    return _ZERO


def _cycle_due(item: FixedExpense, today: date) -> date:
    """Due date of the cycle that contains today (this week, this month, or this year's due month)."""
    if item.frequency == ExpenseFrequency.weekly:
        assert item.due_weekday is not None
        monday = today - timedelta(days=today.weekday())
        return monday + timedelta(days=item.due_weekday - 1)
    assert item.due_day is not None
    if item.frequency == ExpenseFrequency.monthly:
        return clamped_due_date(today.year, today.month, item.due_day)
    assert item.due_month is not None
    return clamped_due_date(today.year, item.due_month, item.due_day)


def _next_due(item: FixedExpense, today: date) -> date:
    if item.frequency == ExpenseFrequency.weekly:
        assert item.due_weekday is not None
        delta = (item.due_weekday - 1 - today.weekday()) % 7
        return today + timedelta(days=delta)
    assert item.due_day is not None
    if item.frequency == ExpenseFrequency.monthly:
        this_month = clamped_due_date(today.year, today.month, item.due_day)
        if this_month >= today:
            return this_month
        if today.month == 12:
            return clamped_due_date(today.year + 1, 1, item.due_day)
        return clamped_due_date(today.year, today.month + 1, item.due_day)
    assert item.due_month is not None
    this_year = clamped_due_date(today.year, item.due_month, item.due_day)
    if this_year >= today:
        return this_year
    return clamped_due_date(today.year + 1, item.due_month, item.due_day)


def _current_key(item: FixedExpense, today: date) -> str:
    if item.frequency == ExpenseFrequency.weekly:
        return _cycle_due(item, today).isoformat()
    return _month_key(today)


def _attention(item: FixedExpense, today: date, paid: set[tuple[uuid.UUID, str]]) -> Attention | None:
    if not item.is_active:
        return None
    cycle = _cycle_due(item, today)
    cycle_key = period_key(item.frequency, cycle)
    if cycle < today and (item.id, cycle_key) not in paid:
        return Attention.overdue
    upcoming = cycle if cycle >= today else _next_due(item, today)
    upcoming_key = period_key(item.frequency, upcoming)
    if (item.id, upcoming_key) not in paid and 0 <= (upcoming - today).days <= 5:
        return Attention.upcoming
    return None


def _payable_period(item: FixedExpense, today: date, paid: set[tuple[uuid.UUID, str]]) -> str | None:
    if not item.is_active:
        return None
    if item.frequency == ExpenseFrequency.weekly:
        key = _cycle_due(item, today).isoformat()
        if (item.id, key) in paid:
            return None
        return key
    cycle = _cycle_due(item, today)
    cycle_key = _month_key(cycle)
    if cycle <= today and (item.id, cycle_key) not in paid and (cycle.year, cycle.month) <= (today.year, today.month):
        return cycle_key
    current = _month_key(today)
    if _due_this_month(item, today) and (item.id, current) not in paid:
        return current
    return None


def _money(value: Decimal) -> Decimal:
    return Decimal(value).quantize(_CENT, rounding=ROUND_HALF_UP)


def _item(row: FixedExpense, today: date, paid: set[tuple[uuid.UUID, str]]) -> FixedExpenseItem:
    due_this = row.is_active and _due_this_month(row, today)
    if row.frequency == ExpenseFrequency.weekly:
        due_on = _cycle_due(row, today)
    elif due_this:
        assert row.due_day is not None
        due_on = clamped_due_date(today.year, today.month, row.due_day)
    else:
        due_on = _next_due(row, today)
    return FixedExpenseItem(
        id=row.id,
        name=row.name,
        amount=row.amount,
        kind=row.kind,
        due_day=row.due_day,
        frequency=row.frequency,
        due_month=row.due_month,
        due_weekday=row.due_weekday,
        is_active=row.is_active,
        auto_record=row.auto_record,
        category=row.category,
        due_this_month=due_this,
        paid=(row.id, _current_key(row, today)) in paid,
        due_on=due_on,
        attention=_attention(row, today, paid),
        payable_period=_payable_period(row, today, paid),
    )


def _sort_key(item: FixedExpenseItem) -> tuple:
    rank = {Attention.overdue: 0, Attention.upcoming: 1, None: 2}
    return (0 if item.is_active else 1, rank[item.attention], item.due_day or item.due_weekday or 0, item.name.casefold())


async def _owned(db: AsyncSession, user: User, expense_id: uuid.UUID) -> FixedExpense:
    row = await db.scalar(
        select(FixedExpense)
        .where(FixedExpense.id == expense_id, FixedExpense.user_id == user.id)
        .options(selectinload(FixedExpense.category))
    )
    if row is None:
        raise AppError(404, "not_found", "Sabit gider bulunamadı.")
    return row


async def _apply(db: AsyncSession, user: User, row: FixedExpense, data: FixedExpenseIn) -> None:
    category = await visible_category(db, user, data.category_id)
    if category.kind != data.kind:
        raise AppError(422, "category_kind_mismatch", "Kategori, kalemin türüyle eşleşmiyor.")
    row.name = data.name
    row.amount = data.amount
    row.kind = data.kind
    row.category_id = category.id
    row.category = category
    row.due_day = data.due_day
    row.frequency = data.frequency
    row.due_month = data.due_month
    row.due_weekday = data.due_weekday
    row.is_active = data.is_active
    row.auto_record = data.auto_record


async def list_fixed_expenses(db: AsyncSession, user: User) -> FixedExpenseList:
    await record_due_occurrences(db, user)
    today = today_local()
    rows = list(
        await db.scalars(
            select(FixedExpense)
            .where(FixedExpense.user_id == user.id)
            .options(selectinload(FixedExpense.category))
        )
    )
    paid_rows = await db.execute(
        select(Transaction.fixed_expense_id, Transaction.period).where(
            Transaction.user_id == user.id,
            Transaction.fixed_expense_id.is_not(None),
        )
    )
    paid = {(expense_id, period) for expense_id, period in paid_rows if expense_id is not None and period}
    items = [_item(row, today, paid) for row in rows]
    items.sort(key=_sort_key)
    due_total = _ZERO
    for row in rows:
        if row.kind == CategoryKind.expense:
            due_total = _money(due_total + amount_due_this_month(row, today))
    income = await db.scalar(select(UserProfile.monthly_income).where(UserProfile.user_id == user.id))
    share = None
    if income is not None and income > 0:
        share = (due_total / income).quantize(_RATE, rounding=ROUND_HALF_UP)
    return FixedExpenseList(month=_month_key(today), due_total=due_total, income_share=share, items=items)


async def create_fixed_expense(db: AsyncSession, user: User, data: FixedExpenseIn) -> FixedExpenseItem:
    row = FixedExpense(user_id=user.id, name=data.name, amount=data.amount, category_id=data.category_id, due_day=data.due_day, frequency=data.frequency)
    await _apply(db, user, row, data)
    db.add(row)
    await grant_pending(db, user, today_local())
    await db.commit()
    saved = await _owned(db, user, row.id)
    return _item(saved, today_local(), set())


async def update_fixed_expense(db: AsyncSession, user: User, expense_id: uuid.UUID, data: FixedExpenseIn) -> FixedExpenseItem:
    row = await _owned(db, user, expense_id)
    await _apply(db, user, row, data)
    await db.commit()
    saved = await _owned(db, user, expense_id)
    paid_rows = await db.execute(
        select(Transaction.period).where(Transaction.fixed_expense_id == expense_id, Transaction.user_id == user.id)
    )
    paid = {(expense_id, period) for (period,) in paid_rows}
    return _item(saved, today_local(), paid)


async def delete_fixed_expense(db: AsyncSession, user: User, expense_id: uuid.UUID) -> None:
    row = await _owned(db, user, expense_id)
    await db.delete(row)
    await db.commit()


def _parse_week(value: str) -> date:
    try:
        return date.fromisoformat(value)
    except ValueError:
        raise AppError(422, "validation_error", "Haftalık dönem YYYY-AA-GG biçiminde olmalı.") from None


async def pay_fixed_expense(db: AsyncSession, user: User, expense_id: uuid.UUID, period: str | None) -> FixedExpenseItem:
    row = await _owned(db, user, expense_id)
    if not row.is_active:
        raise AppError(422, "inactive_expense", "Pasif kalem ödenemez.")
    today = today_local()
    if row.frequency == ExpenseFrequency.weekly:
        due = _cycle_due(row, today) if period is None else _parse_week(period)
        if due.isoweekday() != row.due_weekday:
            raise AppError(422, "wrong_due_weekday", "Bu kalem yalnızca seçilen günde ödenir.")
        if due > today and (due - today).days > 6:
            raise AppError(422, "future_period", "İleri bir dönem ödenemez.")
        occurred_on = today if due > today else due
        period_key_value = due.isoformat()
    else:
        year, month = _parse_period(period or _month_key(today))
        if (year, month) > (today.year, today.month):
            raise AppError(422, "future_period", "İleri bir dönem ödenemez.")
        if row.frequency == ExpenseFrequency.yearly and row.due_month != month:
            raise AppError(422, "wrong_due_month", f"Bu kalem yalnızca {_MONTHS[row.due_month or 0]} ayında ödenir.")
        assert row.due_day is not None
        due = clamped_due_date(year, month, row.due_day)
        occurred_on = today if due > today else due
        period_key_value = f"{year:04d}-{month:02d}"
    tx = Transaction(
        user_id=user.id,
        kind=row.kind,
        category_id=row.category_id,
        amount=row.amount,
        occurred_on=occurred_on,
        note=row.name,
        fixed_expense_id=row.id,
        period=period_key_value,
    )
    db.add(tx)
    try:
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise AppError(409, "already_paid", "Bu dönem için zaten ödendi.") from None
    saved = await _owned(db, user, expense_id)
    paid_rows = await db.execute(
        select(Transaction.period).where(Transaction.fixed_expense_id == expense_id, Transaction.user_id == user.id)
    )
    paid = {(expense_id, value) for (value,) in paid_rows}
    return _item(saved, today, paid)


async def attach_recurrence(db: AsyncSession, user: User, tx: Transaction, data: TransactionIn) -> None:
    """Create the auto-recorded item behind a new transaction and link the first occurrence."""
    recurrence = data.recurrence
    assert recurrence is not None
    name = (data.note or tx.category.name).strip()[:80] or tx.category.name[:80]
    row = FixedExpense(
        user_id=user.id,
        name=name,
        amount=data.amount,
        kind=data.kind,
        category_id=tx.category_id,
        due_day=recurrence.due_day,
        frequency=recurrence.frequency,
        due_month=recurrence.due_month,
        due_weekday=recurrence.due_weekday,
        is_active=True,
        auto_record=True,
        last_recorded_on=data.occurred_on,
    )
    db.add(row)
    await db.flush()
    tx.fixed_expense_id = row.id
    tx.period = period_key(recurrence.frequency, data.occurred_on)


async def _insert_occurrence(db: AsyncSession, row: FixedExpense, due: date) -> bool:
    tx = Transaction(
        user_id=row.user_id,
        kind=row.kind,
        category_id=row.category_id,
        amount=row.amount,
        occurred_on=due,
        note=row.name,
        fixed_expense_id=row.id,
        period=period_key(row.frequency, due),
    )
    try:
        async with db.begin_nested():
            db.add(tx)
            await db.flush()
    except IntegrityError:
        return False
    return True


async def record_due_occurrences(db: AsyncSession, user: User) -> int:
    """Write missed auto-recorded occurrences, from the day after last_recorded_on through today.

    A new item with no last_recorded_on starts at its creation day. One call records at most
    400 occurrences; the next read continues. The unique period index makes a second call a no-op.
    """
    today = today_local()
    rows = list(
        await db.scalars(
            select(FixedExpense).where(
                FixedExpense.user_id == user.id,
                FixedExpense.is_active.is_(True),
                FixedExpense.auto_record.is_(True),
            )
        )
    )
    created = 0
    changed = False
    for row in rows:
        start = row.last_recorded_on + timedelta(days=1) if row.last_recorded_on is not None else _local_day(row.created_at)
        advanced = row.last_recorded_on
        hit_cap = False
        for due in occurrences_between(row, start, today):
            if created >= _CATCH_UP_CAP:
                hit_cap = True
                break
            if await _insert_occurrence(db, row, due):
                created += 1
            advanced = due
        if advanced != row.last_recorded_on:
            row.last_recorded_on = advanced
            changed = True
        if hit_cap:
            break
    if changed or created:
        await grant_pending(db, user, today)
        await db.commit()
    return created
