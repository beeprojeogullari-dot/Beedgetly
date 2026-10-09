from datetime import date
from uuid import UUID

from fastapi import APIRouter, Query, Response, status

from app.core.db import DbSession
from app.core.errors import AppError
from app.core.security import CurrentUser
from app.models.finance import CategoryKind
from app.schemas.finance import TransactionIn, TransactionOut, TransactionPage
from app.services import transactions

router = APIRouter(prefix="/transactions", tags=["transactions"])


def _uuid(value: str) -> UUID:
    try:
        return UUID(value)
    except ValueError:
        raise AppError(404, "not_found", "İşlem bulunamadı.") from None


@router.get("", response_model=TransactionPage)
async def list_transactions(
    user: CurrentUser,
    db: DbSession,
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    kind: CategoryKind | None = None,
    category_id: UUID | None = None,
    limit: int = Query(default=20, ge=1, le=100),
    cursor: str | None = None,
) -> TransactionPage:
    return await transactions.list_transactions(
        db,
        user,
        from_date=from_date,
        to_date=to_date,
        kind=kind,
        category_id=category_id,
        limit=limit,
        cursor=cursor,
    )


@router.post("", response_model=TransactionOut, status_code=status.HTTP_201_CREATED)
async def create_transaction(body: TransactionIn, user: CurrentUser, db: DbSession) -> TransactionOut:
    tx = await transactions.create_transaction(db, user, body)
    return TransactionOut.model_validate(tx)


@router.put("/{transaction_id}", response_model=TransactionOut)
async def update_transaction(
    transaction_id: str, body: TransactionIn, user: CurrentUser, db: DbSession
) -> TransactionOut:
    tx = await transactions.update_transaction(db, user, _uuid(transaction_id), body)
    return TransactionOut.model_validate(tx)


@router.delete("/{transaction_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_transaction(transaction_id: str, user: CurrentUser, db: DbSession) -> Response:
    await transactions.delete_transaction(db, user, _uuid(transaction_id))
    return Response(status_code=status.HTTP_204_NO_CONTENT)
