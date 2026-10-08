from dataclasses import dataclass
from typing import Annotated

from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select

from app.core import firebase
from app.core.db import DbSession
from app.core.errors import AppError
from app.models import User

bearer = HTTPBearer(auto_error=False)


@dataclass(frozen=True)
class FirebaseIdentity:
    uid: str
    email: str | None


async def get_firebase_identity(
    creds: HTTPAuthorizationCredentials | None = Depends(bearer),
) -> FirebaseIdentity:
    if creds is None or not creds.credentials:
        raise AppError(401, "unauthorized", "Oturum gerekli.")
    payload = firebase.verify_id_token(creds.credentials)
    if payload is None or not payload.get("uid"):
        raise AppError(401, "unauthorized", "Geçersiz veya süresi dolmuş oturum.")
    return FirebaseIdentity(uid=payload["uid"], email=payload.get("email"))


CurrentIdentity = Annotated[FirebaseIdentity, Depends(get_firebase_identity)]


async def get_current_user(identity: CurrentIdentity, db: DbSession) -> User:
    user = await db.scalar(select(User).where(User.firebase_uid == identity.uid))
    if user is None:
        raise AppError(404, "user_not_registered", "Kullanıcı kaydı bulunamadı.")
    return user


CurrentUser = Annotated[User, Depends(get_current_user)]
