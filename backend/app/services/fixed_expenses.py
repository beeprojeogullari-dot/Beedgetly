import calendar
import uuid
from datetime import date
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.errors import AppError
from app.core.time import today_local
from app.services.achievements import grant_pending
from app.models import User
from app.models.finance import CategoryKind, ExpenseFrequency, FixedExpense, Transaction
from app.models.user import UserProfile
from app.schemas.fixed_expenses import Attention, FixedExpenseIn, FixedExpenseItem, FixedExpenseList
from app.services.categories import visible_category

_CENT = Decimal("0.01")
_RATE = Decimal("0.0001")
_ZERO = Decimal("0.00")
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


def _due_this_month(item: FixedExpense, today: date) -> bool:
    if item.frequency == ExpenseFrequency.monthly:
        return True
    return item.due_month == today.month


def _cycle_due(item: FixedExpense, today: date) -> date:
    """Due date of the cycle that contains today (this month, or this year's due month)."""
    if item.frequency == ExpenseFrequency.monthly:
        return clamped_due_date(today.year, today.month, item.due_day)
    assert item.due_month is not None
    return clamped_due_date(today.year, item.due_month, item.due_day)


def _next_due(item: FixedExpense, today: date) -> date:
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


def _attention(item: FixedExpense, today: date, paid: set[tuple[uuid.UUID, str]]) -> Attention | None:
    if not item.is_active:
        return None
    cycle = _cycle_due(item, today)
    if cycle < today and (item.id, _month_key(cycle)) not in paid:
        return Attention.overdue
    upcoming = cycle if cycle >= today else _next_due(item, today)
    if (item.id, _month_key(upcoming)) not in paid and 0 <= (upcoming - today).days <= 5:
        return Attention.upcoming
    return None


def _payable_period(item: FixedExpense, today: date, paid: set[tuple[uuid.UUID, str]]) -> str | None:
    if not item.is_active:
        return None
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
    period = _month_key(today)
    return FixedExpenseItem(
        id=row.id,
        name=row.name,
        amount=row.amount,
        due_day=row.due_day,
        frequency=row.frequency,
        due_month=row.due_month,
        is_active=row.is_active,
        category=row.category,
        due_this_month=due_this,
        paid=(row.id, period) in paid,
        due_on=clamped_due_date(today.year, today.month, row.due_day) if due_this else _next_due(row, today),
        attention=_attention(row, today, paid),
        payable_period=_payable_period(row, today, paid),
    )


def _sort_key(item: FixedExpenseItem) -> tuple:
    rank = {Attention.overdue: 0, Attention.upcoming: 1, None: 2}
    return (0 if item.is_active else 1, rank[item.attention], item.due_day, item.name.casefold())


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
    if category.kind != CategoryKind.expense:
        raise AppError(422, "category_kind_mismatch", "Sabit gider yalnızca gider kategorisi kullanır.")
    row.name = data.name
    row.amount = data.amount
    row.category_id = category.id
    row.category = category
    row.due_day = data.due_day
    row.frequency = data.frequency
    row.due_month = data.due_month
    row.is_active = data.is_active


async def list_fixed_expenses(db: AsyncSession, user: User) -> FixedExpenseList:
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
    for item in items:
        if item.due_this_month:
            due_total = _money(due_total + item.amount)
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


async def pay_fixed_expense(db: AsyncSession, user: User, expense_id: uuid.UUID, period: str | None) -> FixedExpenseItem:
    row = await _owned(db, user, expense_id)
    if not row.is_active:
        raise AppError(422, "inactive_expense", "Pasif kalem ödenemez.")
    today = today_local()
    year, month = _parse_period(period or _month_key(today))
    if (year, month) > (today.year, today.month):
        raise AppError(422, "future_period", "İleri bir dönem ödenemez.")
    if row.frequency == ExpenseFrequency.yearly and row.due_month != month:
        raise AppError(422, "wrong_due_month", f"Bu kalem yalnızca {_MONTHS[row.due_month or 0]} ayında ödenir.")
    due = clamped_due_date(year, month, row.due_day)
    occurred_on = today if due > today else due
    period_key = f"{year:04d}-{month:02d}"
    tx = Transaction(
        user_id=user.id,
        kind=CategoryKind.expense,
        category_id=row.category_id,
        amount=row.amount,
        occurred_on=occurred_on,
        note=row.name,
        fixed_expense_id=row.id,
        period=period_key,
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
