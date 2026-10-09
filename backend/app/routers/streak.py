from fastapi import APIRouter, Query

from app.core.db import DbSession
from app.core.security import CurrentUser
from app.core.time import today_local
from app.schemas.streak import CheckInOut, StreakCalendar, StreakState
from app.services import streak

router = APIRouter(prefix="/streak", tags=["streak"])


@router.post("/check-in", response_model=CheckInOut)
async def check_in(user: CurrentUser, db: DbSession) -> CheckInOut:
    return await streak.check_in(db, user, today_local())


@router.get("", response_model=StreakState)
async def get_streak(user: CurrentUser, db: DbSession) -> StreakState:
    return await streak.get_streak(db, user, today_local())


@router.get("/calendar", response_model=StreakCalendar)
async def calendar(
    user: CurrentUser,
    db: DbSession,
    month: str = Query(pattern=r"^\d{4}-\d{2}$"),
) -> StreakCalendar:
    return await streak.calendar(db, user, month)
