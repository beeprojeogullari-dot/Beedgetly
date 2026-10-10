import uuid
from collections import defaultdict
from datetime import date
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import User
from app.models.finance import CategoryKind, FixedExpense, HabitLog, Transaction
from app.models.market import UserBadge, UserItem
from app.models.progress import Achievement, UserAchievement, UserMilestone
from app.models.rewards import CoinLedger, CoinReason, Streak, StreakCheckin
from app.services.coins import apply_delta

_MAX_BADGES = 3


async def grant_pending(db: AsyncSession, user: User, today: date) -> list[Achievement]:
    """Unlock newly satisfied achievements. Caller commits."""
    catalog = list(await db.scalars(select(Achievement).order_by(Achievement.sort_order, Achievement.code)))
    owned = set(
        await db.scalars(select(UserAchievement.achievement_id).where(UserAchievement.user_id == user.id))
    )
    facts = await _facts(db, user.id, today)
    granted: list[Achievement] = []
    for achievement in catalog:
        if achievement.id in owned:
            continue
        if not _matches(achievement.rule, facts):
            continue
        db.add(UserAchievement(user_id=user.id, achievement_id=achievement.id))
        if achievement.reward_coins > 0:
            await apply_delta(
                db,
                user.id,
                achievement.reward_coins,
                CoinReason.achievement,
                ref_type="achievement",
                ref_id=achievement.id,
            )
        await _grant_badge(db, user.id, achievement.badge_item_id)
        granted.append(achievement)
    if granted:
        await db.flush()
    return granted


async def _grant_badge(db: AsyncSession, user_id: uuid.UUID, item_id: uuid.UUID | None) -> None:
    if item_id is None:
        return
    if await db.get(UserItem, (user_id, item_id)) is None:
        db.add(UserItem(user_id=user_id, item_id=item_id))
    if await db.get(UserBadge, (user_id, item_id)) is not None:
        return
    worn = list(await db.scalars(select(UserBadge.item_id).where(UserBadge.user_id == user_id)))
    if len(worn) < _MAX_BADGES:
        db.add(UserBadge(user_id=user_id, item_id=item_id))


def _matches(rule: dict, facts: dict) -> bool:
    kind = rule.get("kind")
    minimum = int(rule.get("min", 1))
    if kind == "transaction_count":
        return facts["transactions"] >= minimum
    if kind == "income_count":
        return facts["incomes"] >= minimum
    if kind == "fixed_expense_count":
        return facts["fixed_expenses"] >= minimum
    if kind == "habit_log_count":
        return facts["habit_logs"] >= minimum
    if kind == "streak_day":
        return facts["streak_day"] >= minimum
    if kind == "streak_cycle":
        return facts["streak_cycles"] >= minimum
    if kind == "purchase_count":
        return facts["purchases"] >= minimum
    if kind == "milestone_count":
        return facts["milestones"] >= minimum
    if kind == "active_days":
        return facts["active_days"] >= minimum
    if kind == "positive_month":
        return facts["positive_month"]
    return False


async def _facts(db: AsyncSession, user_id: uuid.UUID, today: date) -> dict:
    transactions = await db.scalar(
        select(func.count()).select_from(Transaction).where(Transaction.user_id == user_id)
    )
    incomes = await db.scalar(
        select(func.count())
        .select_from(Transaction)
        .where(Transaction.user_id == user_id, Transaction.kind == CategoryKind.income)
    )
    fixed_expenses = await db.scalar(
        select(func.count()).select_from(FixedExpense).where(FixedExpense.user_id == user_id)
    )
    habit_logs = await db.scalar(select(func.count()).select_from(HabitLog).where(HabitLog.user_id == user_id))
    streak = await db.scalar(select(Streak).where(Streak.user_id == user_id))
    peak_day = await db.scalar(
        select(func.max(StreakCheckin.day_in_cycle)).where(StreakCheckin.user_id == user_id)
    )
    streak_day = max(
        streak.current_streak if streak else 0,
        streak.longest_streak if streak else 0,
        peak_day or 0,
    )
    cycles = streak.completed_cycles if streak else 0
    if streak_day >= 21:
        cycles = max(cycles, 1)
    purchases = await db.scalar(
        select(func.count())
        .select_from(CoinLedger)
        .where(CoinLedger.user_id == user_id, CoinLedger.reason == CoinReason.market_purchase)
    )
    milestones = await db.scalar(
        select(func.count()).select_from(UserMilestone).where(UserMilestone.user_id == user_id)
    )

    dated = list(
        await db.execute(
            select(Transaction.occurred_on, Transaction.kind, func.sum(Transaction.amount))
            .where(Transaction.user_id == user_id)
            .group_by(Transaction.occurred_on, Transaction.kind)
        )
    )
    days: dict[tuple[int, int], set[date]] = defaultdict(set)
    totals: dict[tuple[int, int], dict[str, Decimal]] = defaultdict(
        lambda: {"income": Decimal("0"), "expense": Decimal("0")}
    )
    for occurred_on, kind, amount in dated:
        key = (occurred_on.year, occurred_on.month)
        days[key].add(occurred_on)
        bucket = totals[key]
        bucket[kind.value] = bucket[kind.value] + amount
    active_days = max((len(value) for value in days.values()), default=0)
    positive = False
    for (year, month), bucket in totals.items():
        if month == 12:
            month_end = date(year, 12, 31)
        else:
            month_end = date(year, month + 1, 1).toordinal() - 1
            month_end = date.fromordinal(month_end)
        if month_end >= today:
            continue
        if bucket["income"] > bucket["expense"]:
            positive = True
            break

    return {
        "transactions": transactions or 0,
        "incomes": incomes or 0,
        "fixed_expenses": fixed_expenses or 0,
        "habit_logs": habit_logs or 0,
        "streak_day": streak_day,
        "streak_cycles": cycles,
        "purchases": purchases or 0,
        "milestones": milestones or 0,
        "active_days": active_days,
        "positive_month": positive,
    }
