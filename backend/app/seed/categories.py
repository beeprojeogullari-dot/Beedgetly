"""Idempotent system categories. Safe to run more than once."""

from sqlalchemy import func, literal, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.finance import Category, CategoryKind

# kind, name, icon, color. Colors are stored data, not theme tokens.
SYSTEM_CATEGORIES: tuple[tuple[CategoryKind, str, str, str], ...] = (
    (CategoryKind.expense, "Alışveriş", "shopping_bag", "#E08A5B"),
    (CategoryKind.expense, "Yemek", "restaurant", "#E5645A"),
    (CategoryKind.expense, "Ulaşım", "directions_bus", "#6EA8FE"),
    (CategoryKind.expense, "Eğlence", "movie", "#B388FF"),
    (CategoryKind.expense, "Konut", "home", "#D7B46A"),
    (CategoryKind.expense, "Sağlık", "medical_services", "#5CC8A1"),
    (CategoryKind.expense, "Faturalar", "receipt_long", "#F0B429"),
    (CategoryKind.expense, "Diğer", "more_horiz", "#A8A294"),
    (CategoryKind.income, "Maaş", "payments", "#5CC8A1"),
    (CategoryKind.income, "Serbest Gelir", "work", "#6EA8FE"),
    (CategoryKind.income, "Yatırım", "trending_up", "#D7B46A"),
    (CategoryKind.income, "Diğer", "more_horiz", "#A8A294"),
)


async def seed_categories(session: AsyncSession) -> None:
    for kind, name, icon, color in SYSTEM_CATEGORIES:
        existing = await session.scalar(
            select(Category.id).where(
                Category.user_id.is_(None),
                Category.kind == kind,
                func.lower(Category.name) == func.lower(literal(name)),
            )
        )
        if existing is not None:
            continue
        session.add(
            Category(user_id=None, kind=kind, name=name, icon=icon, color=color, is_system=True)
        )
    await session.commit()
