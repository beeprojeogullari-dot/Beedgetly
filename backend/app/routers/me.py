from fastapi import APIRouter, Response, status

from app.core.db import DbSession
from app.core.errors import AppError
from app.core.security import CurrentUser
from app.schemas.user import MeOut, ProfileIn, ProfileOut
from app.services import users

router = APIRouter(prefix="/me", tags=["me"])


@router.get("", response_model=MeOut)
async def get_me(user: CurrentUser) -> MeOut:
    return MeOut.model_validate(user)


@router.delete("", status_code=status.HTTP_204_NO_CONTENT)
async def delete_me(user: CurrentUser, db: DbSession) -> Response:
    await users.delete_account(db, user)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/profile", response_model=ProfileOut)
async def get_profile(user: CurrentUser, db: DbSession) -> ProfileOut:
    profile = await users.get_profile(db, user)
    if profile is None:
        raise AppError(404, "profile_not_found", "Profil henüz tamamlanmadı.")
    return ProfileOut.model_validate(profile)


@router.put("/profile", response_model=ProfileOut)
async def put_profile(body: ProfileIn, user: CurrentUser, db: DbSession) -> ProfileOut:
    profile = await users.upsert_profile(db, user, body)
    return ProfileOut.model_validate(profile)
