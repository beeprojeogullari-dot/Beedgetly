from uuid import UUID

from fastapi import APIRouter, Query, Response, status

from app.core.db import DbSession
from app.core.errors import AppError
from app.core.security import CurrentUser
from app.schemas.fixed_expenses import FixedExpenseIn, FixedExpenseItem, FixedExpenseList
from app.services import fixed_expenses

router = APIRouter(prefix="/fixed-expenses", tags=["fixed-expenses"])


def _uuid(value: str) -> UUID:
    try:
        return UUID(value)
    except ValueError:
        raise AppError(404, "not_found", "Sabit gider bulunamadı.") from None


@router.get("", response_model=FixedExpenseList)
async def list_fixed_expenses(user: CurrentUser, db: DbSession) -> FixedExpenseList:
    return await fixed_expenses.list_fixed_expenses(db, user)


@router.post("", response_model=FixedExpenseItem, status_code=status.HTTP_201_CREATED)
async def create_fixed_expense(body: FixedExpenseIn, user: CurrentUser, db: DbSession) -> FixedExpenseItem:
    return await fixed_expenses.create_fixed_expense(db, user, body)


@router.put("/{expense_id}", response_model=FixedExpenseItem)
async def update_fixed_expense(
    expense_id: str, body: FixedExpenseIn, user: CurrentUser, db: DbSession
) -> FixedExpenseItem:
    return await fixed_expenses.update_fixed_expense(db, user, _uuid(expense_id), body)


@router.delete("/{expense_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_fixed_expense(expense_id: str, user: CurrentUser, db: DbSession) -> Response:
    await fixed_expenses.delete_fixed_expense(db, user, _uuid(expense_id))
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{expense_id}/pay", response_model=FixedExpenseItem)
async def pay_fixed_expense(
    expense_id: str,
    user: CurrentUser,
    db: DbSession,
    period: str | None = Query(default=None, pattern=r"^\d{4}-\d{2}(-\d{2})?$"),
) -> FixedExpenseItem:
    return await fixed_expenses.pay_fixed_expense(db, user, _uuid(expense_id), period)
