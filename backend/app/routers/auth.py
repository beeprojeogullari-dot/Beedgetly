from fastapi import APIRouter, Query, status

from app.core.db import DbSession
from app.core.security import CurrentIdentity
from app.schemas.user import MeOut, RegisterIn, UsernameAvailability, is_valid_username, normalize_username
from app.services import users

router = APIRouter(prefix="/auth", tags=["auth"])


@router.get("/username-available", response_model=UsernameAvailability)
async def username_available(db: DbSession, u: str = Query(max_length=64)) -> UsernameAvailability:
    username = normalize_username(u)
    valid = is_valid_username(username)
    available = valid and not await users.username_taken(db, username)
    return UsernameAvailability(username=username, valid=valid, available=available)


@router.post("/register", response_model=MeOut, status_code=status.HTTP_201_CREATED)
async def register(body: RegisterIn, identity: CurrentIdentity, db: DbSession) -> MeOut:
    user = await users.register(
        db, identity, body.username, commercial_messages=body.commercial_messages
    )
    return MeOut.model_validate(user)
