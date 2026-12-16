from datetime import date

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import User
from app.models.market import MarketItem
from app.models.progress import Achievement, Milestone, UserAchievement, UserMilestone
from app.services.achievements import grant_pending
from app.services.advice.engine import Advice, render
from app.services.advice.templates import CATALOG
from app.services.advice.snapshot import build_snapshot


async def list_achievements(db: AsyncSession, user: User, today: date) -> tuple[int, list[tuple[Achievement, bool, str | None]]]:
    from app.services.fixed_expenses import record_due_occurrences

    await record_due_occurrences(db, user)
    await grant_pending(db, user, today)
    await db.commit()
    fresh = await db.get(User, user.id)
    unlocked = set(
        await db.scalars(select(UserAchievement.achievement_id).where(UserAchievement.user_id == user.id))
    )
    rows = list(await db.scalars(select(Achievement).order_by(Achievement.sort_order, Achievement.name)))
    badge_ids = [row.badge_item_id for row in rows if row.badge_item_id is not None]
    badges = {}
    if badge_ids:
        badges = {
            item.id: item.asset_key
            for item in await db.scalars(select(MarketItem).where(MarketItem.id.in_(badge_ids)))
        }
    items = [
        (row, row.id in unlocked, badges.get(row.badge_item_id) if row.badge_item_id else None) for row in rows
    ]
    return (fresh.coins if fresh is not None else user.coins), items


# Coin locks stay in the engine. This flag shows every note without a price.
ADVICES_FREE = True


async def list_advice(db: AsyncSession, user: User, today: date) -> tuple[str, list[Advice]]:
    from app.services.advice.engine import disclaimer
    from app.services.fixed_expenses import record_due_occurrences

    await record_due_occurrences(db, user)
    rows = list(await db.scalars(select(Milestone).order_by(Milestone.order_index)))
    unlocked = set(await db.scalars(select(UserMilestone.milestone_id).where(UserMilestone.user_id == user.id)))
    open_level = 0
    locked: list[tuple[int, str]] = []
    for row in rows:
        if row.id in unlocked:
            open_level = max(open_level, row.order_index)
        else:
            locked.append((row.order_index, row.name))
    if ADVICES_FREE:
        # Personal notes stay in the engine. The open list is the ten general notes.
        return disclaimer(), [
            Advice(code, 0, "info", title, body, False) for code, title, body in CATALOG
        ]
    snapshot = await build_snapshot(db, user, today)
    return disclaimer(), render(snapshot, open_level, locked, today)
