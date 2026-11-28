import calendar
from datetime import date
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import User
from app.models.finance import Category, CategoryKind, FixedExpense, HabitLog, Transaction
from app.models.user import UserProfile
from app.services.advice.engine import Snapshot
from app.services.fixed_expenses import amount_due_this_month

_ZERO = Decimal("0.00")
_CENT = Decimal("0.01")


def _money(value: Decimal | None) -> Decimal:
    if value is None:
        return _ZERO
    return Decimal(value).quantize(_CENT, rounding=ROUND_HALF_UP)


def _shift_month(day: date, delta: int) -> date:
    month_index = day.month - 1 + delta
    year = day.year + month_index // 12
    month = month_index % 12 + 1
    return date(year, month, 1)


def _month_end(day: date) -> date:
    return date(day.year, day.month, calendar.monthrange(day.year, day.month)[1])


async def _sum_kind(db: AsyncSession, user_id, kind: CategoryKind, start: date, end: date) -> Decimal:
    total = await db.scalar(
        select(func.coalesce(func.sum(Transaction.amount), 0)).where(
            Transaction.user_id == user_id,
            Transaction.kind == kind,
            Transaction.occurred_on >= start,
            Transaction.occurred_on <= end,
        )
    )
    return _money(total)


async def build_snapshot(db: AsyncSession, user: User, today: date) -> Snapshot:
    start = today.replace(day=1)
    end = _month_end(today)
    income = await _sum_kind(db, user.id, CategoryKind.income, start, end)
    expense = await _sum_kind(db, user.id, CategoryKind.expense, start, end)
    savings_rate = ((income - expense) / income) if income > 0 else None

    shares = list(
        await db.execute(
            select(Category.name, func.sum(Transaction.amount))
            .join(Category, Category.id == Transaction.category_id)
            .where(
                Transaction.user_id == user.id,
                Transaction.kind == CategoryKind.expense,
                Transaction.occurred_on >= start,
                Transaction.occurred_on <= end,
            )
            .group_by(Category.name)
        )
    )
    top_category = None
    top_share = None
    if expense > 0 and shares:
        name, amount = max(shares, key=lambda row: row[1])
        top_category = name
        top_share = _money(amount) / expense

    declared = await db.scalar(select(UserProfile.monthly_income).where(UserProfile.user_id == user.id))
    declared = _money(declared)
    fixed_rows = list(
        await db.scalars(select(FixedExpense).where(FixedExpense.user_id == user.id, FixedExpense.is_active.is_(True)))
    )
    due = _money(
        sum((amount_due_this_month(row, today) for row in fixed_rows if row.kind == CategoryKind.expense), _ZERO)
    )
    income_base = declared if declared > 0 else income
    fixed_ratio = (due / income_base) if income_base > 0 else None

    habit = await db.scalar(
        select(func.coalesce(func.sum(HabitLog.total_cost), 0)).where(
            HabitLog.user_id == user.id,
            HabitLog.occurred_on >= start,
            HabitLog.occurred_on <= end,
        )
    )
    habit = _money(habit)
    habit_share = (habit / income_base) if income_base > 0 else None

    window = _ZERO
    for offset in range(3):
        month = _shift_month(start, -offset)
        window += await _sum_kind(db, user.id, CategoryKind.expense, month, _month_end(month))
    average = _money(window / 3)
    target = _money(average * 3)

    all_income = await _sum_kind(db, user.id, CategoryKind.income, date(2000, 1, 1), today)
    all_expense = await _sum_kind(db, user.id, CategoryKind.expense, date(2000, 1, 1), today)
    saved = all_income - all_expense
    if saved < 0:
        saved = _ZERO

    previous = _shift_month(start, -1)
    previous_end = _month_end(previous)
    previous_shares = {
        name: _money(amount)
        for name, amount in await db.execute(
            select(Category.name, func.sum(Transaction.amount))
            .join(Category, Category.id == Transaction.category_id)
            .where(
                Transaction.user_id == user.id,
                Transaction.kind == CategoryKind.expense,
                Transaction.occurred_on >= previous,
                Transaction.occurred_on <= previous_end,
            )
            .group_by(Category.name)
        )
    }
    current_shares = {name: _money(amount) for name, amount in shares}
    trend_category = None
    trend_change = None
    for name, amount in current_shares.items():
        before = previous_shares.get(name, _ZERO)
        if before <= 0 or amount <= before:
            continue
        change = (amount - before) / before
        if trend_change is None or change > trend_change:
            trend_category = name
            trend_change = change

    return Snapshot(
        recorded_income=income,
        expense=expense,
        savings_rate=savings_rate,
        top_category=top_category,
        top_share=top_share,
        fixed_ratio=fixed_ratio,
        habit_share=habit_share,
        habit_yearly=_money(habit * 12),
        emergency_target=target,
        emergency_saved=saved,
        trend_category=trend_category,
        trend_change=trend_change,
    )
