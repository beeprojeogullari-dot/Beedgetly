import base64
import uuid
from datetime import date
from decimal import Decimal

from sqlalchemy import func, literal, select, tuple_
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.errors import AppError
from app.core.time import today_local
from app.models import User
from app.models.finance import CategoryKind, Transaction
from app.services.achievements import grant_pending
from app.schemas.finance import TransactionIn, TransactionPage, TransactionTotals
from app.services.categories import visible_category

_ZERO = Decimal("0.00")


def _encode_cursor(occurred_on: date, tx_id: uuid.UUID) -> str:
    raw = f"{occurred_on.isoformat()}|{tx_id}"
    return base64.urlsafe_b64encode(raw.encode()).decode().rstrip("=")


def _decode_cursor(value: str) -> tuple[date, uuid.UUID]:
    try:
        padded = value + "=" * (-len(value) % 4)
        day_s, id_s = base64.urlsafe_b64decode(padded.encode()).decode().split("|", 1)
        return date.fromisoformat(day_s), uuid.UUID(id_s)
    except (ValueError, UnicodeDecodeError):
        raise AppError(422, "validation_error", "Geçersiz sayfa imi.") from None


def _filters(user: User, *, from_date: date | None, to_date: date | None, kind: CategoryKind | None, category_id):
    clauses = [Transaction.user_id == user.id]
    if from_date is not None:
        clauses.append(Transaction.occurred_on >= from_date)
    if to_date is not None:
        clauses.append(Transaction.occurred_on <= to_date)
    if kind is not None:
        clauses.append(Transaction.kind == kind)
    if category_id is not None:
        clauses.append(Transaction.category_id == category_id)
    return clauses


async def list_transactions(
    db: AsyncSession,
    user: User,
    *,
    from_date: date | None,
    to_date: date | None,
    kind: CategoryKind | None,
    category_id,
    limit: int,
    cursor: str | None,
) -> TransactionPage:
    if from_date is not None and to_date is not None and from_date > to_date:
        raise AppError(422, "validation_error", "Başlangıç tarihi bitişten sonra olamaz.")
    from app.services.fixed_expenses import record_due_occurrences

    await record_due_occurrences(db, user)
    if category_id is not None:
        await visible_category(db, user, category_id)

    clauses = _filters(user, from_date=from_date, to_date=to_date, kind=kind, category_id=category_id)
    totals_rows = await db.execute(
        select(Transaction.kind, func.coalesce(func.sum(Transaction.amount), 0))
        .where(*clauses)
        .group_by(Transaction.kind)
    )
    income = _ZERO
    expense = _ZERO
    for row_kind, total in totals_rows:
        amount = Decimal(total).quantize(Decimal("0.01"))
        if CategoryKind(row_kind) == CategoryKind.income:
            income = amount
        else:
            expense = amount

    stmt = (
        select(Transaction)
        .where(*clauses)
        .options(selectinload(Transaction.category))
        .order_by(Transaction.occurred_on.desc(), Transaction.id.desc())
    )
    if cursor:
        day, tx_id = _decode_cursor(cursor)
        stmt = stmt.where(tuple_(Transaction.occurred_on, Transaction.id) < tuple_(literal(day), literal(tx_id)))
    stmt = stmt.limit(limit + 1)

    rows = list(await db.scalars(stmt))
    has_more = len(rows) > limit
    page = rows[:limit]
    next_cursor = _encode_cursor(page[-1].occurred_on, page[-1].id) if has_more and page else None
    return TransactionPage(
        items=page,
        next_cursor=next_cursor,
        totals=TransactionTotals(income=income, expense=expense),
    )


async def _load(db: AsyncSession, user: User, tx_id: uuid.UUID) -> Transaction:
    tx = await db.scalar(
        select(Transaction)
        .where(Transaction.id == tx_id, Transaction.user_id == user.id)
        .options(selectinload(Transaction.category))
    )
    if tx is None:
        raise AppError(404, "not_found", "İşlem bulunamadı.")
    return tx


async def _apply(db: AsyncSession, user: User, tx: Transaction, data: TransactionIn) -> Transaction:
    category = await visible_category(db, user, data.category_id)
    if category.kind != data.kind:
        raise AppError(422, "category_kind_mismatch", "Kategori, işlem türüyle eşleşmiyor.")
    tx.kind = data.kind
    tx.category_id = category.id
    tx.category = category
    tx.amount = data.amount
    tx.occurred_on = data.occurred_on
    tx.note = data.note
    return tx


async def create_transaction(db: AsyncSession, user: User, data: TransactionIn) -> Transaction:
    from app.services.fixed_expenses import attach_recurrence

    tx = Transaction(user_id=user.id, kind=data.kind, category_id=data.category_id, amount=data.amount, occurred_on=data.occurred_on)
    await _apply(db, user, tx, data)
    db.add(tx)
    if data.recurrence is not None:
        await attach_recurrence(db, user, tx, data)
    await grant_pending(db, user, today_local())
    await db.commit()
    return await _load(db, user, tx.id)


async def update_transaction(db: AsyncSession, user: User, tx_id: uuid.UUID, data: TransactionIn) -> Transaction:
    if data.recurrence is not None:
        raise AppError(422, "validation_error", "Düzenli işlem yalnızca yeni kayıtta seçilir.")
    tx = await _load(db, user, tx_id)
    await _apply(db, user, tx, data)
    await db.commit()
    return await _load(db, user, tx.id)


async def delete_transaction(db: AsyncSession, user: User, tx_id: uuid.UUID) -> None:
    tx = await _load(db, user, tx_id)
    await db.delete(tx)
    await db.commit()
