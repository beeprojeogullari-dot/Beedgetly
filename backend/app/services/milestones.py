import uuid
from datetime import date

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import User
from app.models.progress import Milestone, UserMilestone
from app.models.rewards import CoinReason
from app.services.achievements import grant_pending
from app.services.coins import apply_delta


async def list_milestones(db: AsyncSession, user: User) -> tuple[int, list[tuple[Milestone, bool, bool]]]:
    rows = list(await db.scalars(select(Milestone).order_by(Milestone.order_index)))
    unlocked = set(await db.scalars(select(UserMilestone.milestone_id).where(UserMilestone.user_id == user.id)))
    fresh = await db.get(User, user.id)
    coins = fresh.coins if fresh is not None else user.coins
    items: list[tuple[Milestone, bool, bool]] = []
    for row in rows:
        is_open = row.id in unlocked
        previous_ok = row.order_index == 1 or any(
            other.order_index == row.order_index - 1 and other.id in unlocked for other in rows
        )
        items.append((row, is_open, (not is_open) and previous_ok))
    return coins, items


async def unlock(db: AsyncSession, user: User, milestone_id: uuid.UUID, today: date) -> tuple[Milestone, int]:
    locked = await db.scalar(
        select(User).where(User.id == user.id).with_for_update().execution_options(populate_existing=True)
    )
    if locked is None:
        raise AppError(404, "user_not_registered", "Kullanıcı kaydı bulunamadı.")
    row = await db.get(Milestone, milestone_id)
    if row is None:
        raise AppError(404, "not_found", "Milestone bulunamadı.")
    if await db.get(UserMilestone, (locked.id, row.id)) is not None:
        raise AppError(409, "already_unlocked", "Bu adım zaten açık.")
    if row.order_index > 1:
        previous = await db.scalar(select(Milestone).where(Milestone.order_index == row.order_index - 1))
        if previous is None or await db.get(UserMilestone, (locked.id, previous.id)) is None:
            raise AppError(409, "milestone_locked", "Önce bir önceki adımı açmalısın.")
    balance = locked.coins
    if row.price_coins > 0:
        balance = await apply_delta(
            db,
            locked.id,
            -row.price_coins,
            CoinReason.milestone_unlock,
            ref_type="milestone",
            ref_id=row.id,
        )
    db.add(UserMilestone(user_id=locked.id, milestone_id=row.id))
    await db.flush()
    await grant_pending(db, locked, today)
    await db.commit()
    fresh = await db.get(User, locked.id)
    return row, fresh.coins if fresh is not None else balance
