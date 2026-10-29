import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import User
from app.models.rewards import CoinLedger, CoinReason


async def apply_delta(
    db: AsyncSession,
    user_id: uuid.UUID,
    delta: int,
    reason: CoinReason,
    *,
    ref_type: str | None = None,
    ref_id: uuid.UUID | None = None,
) -> int:
    """Lock the user row, move the balance, and append a ledger line.

    Callers commit. A negative result is rejected before anything is written.
    """
    if delta == 0:
        raise AppError(422, "validation_error", "Coin değişimi sıfır olamaz.")

    user = await db.scalar(
        select(User)
        .where(User.id == user_id)
        .with_for_update()
        .execution_options(populate_existing=True)
    )
    if user is None:
        raise AppError(404, "user_not_registered", "Kullanıcı kaydı bulunamadı.")

    if delta < 0 and user.unlimited_coins:
        return user.coins

    balance = user.coins + delta
    if balance < 0:
        raise AppError(409, "insufficient_coins", "Yeterli coin yok.")

    user.coins = balance
    db.add(
        CoinLedger(
            user_id=user_id,
            delta=delta,
            reason=reason,
            ref_type=ref_type,
            ref_id=ref_id,
            balance_after=balance,
        )
    )
    await db.flush()
    return balance
