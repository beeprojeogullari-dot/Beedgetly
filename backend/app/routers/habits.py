from datetime import date
from uuid import UUID

from fastapi import APIRouter, Query, Response, status

from app.core.db import DbSession
from app.core.errors import AppError
from app.core.security import CurrentUser
from app.core.time import today_local
from app.schemas.habits import (
    HabitChartPeriod,
    HabitLogIn,
    HabitLogOut,
    HabitLogPage,
    HabitSummary,
    HabitTypeIn,
    HabitTypeOut,
)
from app.services import habits

router = APIRouter(prefix="/habits", tags=["habits"])


def _uuid(value: str, message: str) -> UUID:
    try:
        return UUID(value)
    except ValueError:
        raise AppError(404, "not_found", message) from None


@router.get("/types", response_model=list[HabitTypeOut])
async def list_types(user: CurrentUser, db: DbSession) -> list[HabitTypeOut]:
    return [habits.type_out(row) for row in await habits.list_types(db, user)]


@router.post("/types", response_model=HabitTypeOut, status_code=status.HTTP_201_CREATED)
async def create_type(body: HabitTypeIn, user: CurrentUser, db: DbSession) -> HabitTypeOut:
    return habits.type_out(await habits.create_type(db, user, body))


@router.get("/logs", response_model=HabitLogPage)
async def list_logs(
    user: CurrentUser,
    db: DbSession,
    from_date: date | None = Query(default=None, alias="from"),
    to_date: date | None = Query(default=None, alias="to"),
    habit_type_id: UUID | None = None,
    limit: int = Query(default=50, ge=1, le=100),
    cursor: str | None = None,
) -> HabitLogPage:
    return await habits.list_logs(
        db,
        user,
        from_date=from_date,
        to_date=to_date,
        habit_type_id=habit_type_id,
        limit=limit,
        cursor=cursor,
    )


@router.post("/logs", response_model=HabitLogOut, status_code=status.HTTP_201_CREATED)
async def create_log(body: HabitLogIn, user: CurrentUser, db: DbSession) -> HabitLogOut:
    return HabitLogOut.model_validate(await habits.create_log(db, user, body))


@router.put("/logs/{log_id}", response_model=HabitLogOut)
async def update_log(log_id: str, body: HabitLogIn, user: CurrentUser, db: DbSession) -> HabitLogOut:
    return HabitLogOut.model_validate(await habits.update_log(db, user, _uuid(log_id, "Kayıt bulunamadı."), body))


@router.delete("/logs/{log_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_log(log_id: str, user: CurrentUser, db: DbSession) -> Response:
    await habits.delete_log(db, user, _uuid(log_id, "Kayıt bulunamadı."))
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/summary", response_model=HabitSummary)
async def habit_summary(
    user: CurrentUser,
    db: DbSession,
    period: HabitChartPeriod = Query(description="day, week veya month"),
    anchor: date | None = None,
) -> HabitSummary:
    return await habits.summary(db, user, period, anchor or today_local())
