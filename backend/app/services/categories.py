from sqlalchemy import func, literal, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import User
from app.models.finance import Category, CategoryKind, FixedExpense, Transaction
from app.schemas.finance import CategoryIn, CategoryUpdate

OTHER_CATEGORY_NAME = "Diğer"

_SYSTEM_ORDER = {
    (CategoryKind.expense, "Alışveriş"): 0,
    (CategoryKind.expense, "Yemek"): 1,
    (CategoryKind.expense, "Ulaşım"): 2,
    (CategoryKind.expense, "Eğlence"): 3,
    (CategoryKind.expense, "Konut"): 4,
    (CategoryKind.expense, "Sağlık"): 5,
    (CategoryKind.expense, "Faturalar"): 6,
    (CategoryKind.expense, "Diğer"): 7,
    (CategoryKind.income, "Maaş"): 0,
    (CategoryKind.income, "Serbest Gelir"): 1,
    (CategoryKind.income, "Yatırım"): 2,
    (CategoryKind.income, "Diğer"): 3,
}


def _sort_key(category: Category) -> tuple:
    if category.is_system:
        return (0, _SYSTEM_ORDER.get((category.kind, category.name), 99), category.name.casefold())
    return (1, 0, category.name.casefold())


async def list_categories(db: AsyncSession, user: User, kind: CategoryKind | None) -> list[Category]:
    stmt = select(Category).where((Category.user_id.is_(None)) | (Category.user_id == user.id))
    if kind is not None:
        stmt = stmt.where(Category.kind == kind)
    rows = list(await db.scalars(stmt))
    rows.sort(key=_sort_key)
    return rows


async def _name_taken(db: AsyncSession, user: User, kind: CategoryKind, name: str, ignore_id=None) -> str | None:
    lowered = func.lower(literal(name))
    system = await db.scalar(
        select(Category.id).where(
            Category.user_id.is_(None),
            Category.kind == kind,
            func.lower(Category.name) == lowered,
        )
    )
    if system is not None:
        return "Bu ad bir sistem kategorisinde kullanılıyor."
    stmt = select(Category.id).where(
        Category.user_id == user.id,
        Category.kind == kind,
        func.lower(Category.name) == lowered,
    )
    if ignore_id is not None:
        stmt = stmt.where(Category.id != ignore_id)
    if await db.scalar(stmt) is not None:
        return "Bu kategoriden zaten var."
    return None


async def create_category(db: AsyncSession, user: User, data: CategoryIn) -> Category:
    clash = await _name_taken(db, user, data.kind, data.name)
    if clash:
        raise AppError(409, "category_exists", clash)
    category = Category(
        user_id=user.id,
        kind=data.kind,
        name=data.name,
        icon=data.icon,
        color=data.color,
        is_system=False,
    )
    db.add(category)
    try:
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise AppError(409, "category_exists", "Bu kategoriden zaten var.") from None
    await db.refresh(category)
    return category


async def _owned_custom(db: AsyncSession, user: User, category_id) -> Category:
    category = await db.get(Category, category_id)
    if category is None or (category.user_id is not None and category.user_id != user.id):
        raise AppError(404, "not_found", "Kategori bulunamadı.")
    if category.is_system:
        raise AppError(403, "system_category", "Sistem kategorileri değiştirilemez.")
    return category


async def update_category(db: AsyncSession, user: User, category_id, data: CategoryUpdate) -> Category:
    category = await _owned_custom(db, user, category_id)
    clash = await _name_taken(db, user, category.kind, data.name, ignore_id=category.id)
    if clash:
        raise AppError(409, "category_exists", clash)
    category.name = data.name
    category.icon = data.icon
    category.color = data.color
    try:
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise AppError(409, "category_exists", "Bu kategoriden zaten var.") from None
    await db.refresh(category)
    return category


async def delete_category(db: AsyncSession, user: User, category_id) -> None:
    category = await _owned_custom(db, user, category_id)
    fallback = await db.scalar(
        select(Category).where(
            Category.user_id.is_(None),
            Category.is_system.is_(True),
            Category.kind == category.kind,
            Category.name == OTHER_CATEGORY_NAME,
        )
    )
    if fallback is None:
        raise AppError(500, "other_category_missing", "Sistem kategorisi Diğer bulunamadı.")
    await db.execute(
        update(Transaction)
        .where(Transaction.category_id == category.id)
        .values(category_id=fallback.id)
        .execution_options(synchronize_session=False)
    )
    await db.execute(
        update(FixedExpense)
        .where(FixedExpense.category_id == category.id)
        .values(category_id=fallback.id)
        .execution_options(synchronize_session=False)
    )
    await db.delete(category)
    await db.commit()


async def visible_category(db: AsyncSession, user: User, category_id) -> Category:
    category = await db.get(Category, category_id)
    if category is None or (category.user_id is not None and category.user_id != user.id):
        raise AppError(404, "not_found", "Kategori bulunamadı.")
    return category
