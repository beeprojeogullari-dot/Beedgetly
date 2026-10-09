"""Idempotent system habits. Prices live here so they are easy to change."""

from decimal import Decimal

from sqlalchemy import func, literal, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.finance import HabitType

# name, icon, unit label, suggested unit price in TRY.
SYSTEM_HABITS: tuple[tuple[str, str, str, Decimal], ...] = (
    ("Sigara", "smoking_rooms", "paket", Decimal("60.00")),
    ("Alkol", "local_bar", "kadeh", Decimal("80.00")),
    ("Bahis/Kumar", "casino", "adet", Decimal("100.00")),
    ("Enerji İçeceği", "bolt", "kutu", Decimal("40.00")),
    ("Fast Food", "lunch_dining", "öğün", Decimal("180.00")),
)


async def seed_habits(session: AsyncSession) -> None:
    for name, icon, unit_label, cost in SYSTEM_HABITS:
        existing = await session.scalar(
            select(HabitType.id).where(
                HabitType.user_id.is_(None),
                func.lower(HabitType.name) == func.lower(literal(name)),
            )
        )
        if existing is not None:
            continue
        session.add(
            HabitType(
                user_id=None,
                name=name,
                icon=icon,
                unit_label=unit_label,
                default_unit_cost=cost,
                is_system=True,
            )
        )
    await session.commit()
