from fastapi import APIRouter, Query

from app.core.db import DbSession
from app.core.security import CurrentUser
from app.schemas.streak import LedgerPage
from app.services import streak

router = APIRouter(prefix="/coins", tags=["coins"])


@router.get("/ledger", response_model=LedgerPage)
async def ledger(
    user: CurrentUser,
    db: DbSession,
    limit: int = Query(default=50, ge=1, le=100),
    cursor: str | None = None,
) -> LedgerPage:
    return await streak.ledger(db, user, limit=limit, cursor=cursor)
