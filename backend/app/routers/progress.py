from uuid import UUID

from fastapi import APIRouter, status

from app.core.db import DbSession
from app.core.errors import AppError
from app.core.security import CurrentUser
from app.core.time import today_local
from app.schemas.progress import AchievementList, AchievementOut, AdviceList, AdviceOut, MilestoneList, MilestoneOut, UnlockOut
from app.services import milestones, progress

router = APIRouter(tags=["progress"])


def _uuid(value: str) -> UUID:
    try:
        return UUID(value)
    except ValueError:
        raise AppError(404, "not_found", "Milestone bulunamadı.") from None


@router.get("/achievements", response_model=AchievementList)
async def achievements(user: CurrentUser, db: DbSession) -> AchievementList:
    coins, rows = await progress.list_achievements(db, user, today_local())
    return AchievementList(
        coins=coins,
        items=[
            AchievementOut(
                id=row.id,
                code=row.code,
                name=row.name,
                description=row.description,
                reward_coins=row.reward_coins,
                unlocked=unlocked,
                badge_asset_key=asset,
            )
            for row, unlocked, asset in rows
        ],
    )


@router.get("/milestones", response_model=MilestoneList)
async def milestone_list(user: CurrentUser, db: DbSession) -> MilestoneList:
    coins, rows = await milestones.list_milestones(db, user)
    return MilestoneList(
        coins=coins,
        items=[_milestone(row, unlocked, available) for row, unlocked, available in rows],
    )


@router.post("/milestones/{milestone_id}/unlock", response_model=UnlockOut, status_code=status.HTTP_200_OK)
async def unlock(milestone_id: str, user: CurrentUser, db: DbSession) -> UnlockOut:
    row, coins = await milestones.unlock(db, user, _uuid(milestone_id), today_local())
    return UnlockOut(coins=coins, item=_milestone(row, True, False))


@router.get("/advice", response_model=AdviceList)
async def advice(user: CurrentUser, db: DbSession) -> AdviceList:
    disclaimer, items = await progress.list_advice(db, user, today_local())
    return AdviceList(
        disclaimer=disclaimer,
        items=[
            AdviceOut(
                id=item.id,
                milestone_level=item.milestone_level,
                severity=item.severity,
                title=item.title,
                body=item.body,
                locked=item.locked,
            )
            for item in items
        ],
    )


def _milestone(row, unlocked: bool, available: bool) -> MilestoneOut:
    return MilestoneOut(
        id=row.id,
        code=row.code,
        order_index=row.order_index,
        name=row.name,
        description=row.description,
        price_coins=row.price_coins,
        unlocked=unlocked,
        available=available,
    )
