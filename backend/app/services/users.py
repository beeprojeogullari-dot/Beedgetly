from datetime import UTC, datetime

from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import firebase
from app.core.errors import AppError
from app.core.security import FirebaseIdentity
from app.models import Streak, User, UserProfile
from app.services.market import grant_starter_items
from app.schemas.user import ProfileIn


async def username_taken(db: AsyncSession, username: str) -> bool:
    return await db.scalar(select(User.id).where(User.username == username)) is not None


async def register(
    db: AsyncSession, identity: FirebaseIdentity, username: str, *, commercial_messages: bool
) -> User:
    existing = await db.scalar(select(User).where(User.firebase_uid == identity.uid))
    if existing is not None:
        if existing.username.lower() == username:
            return existing
        raise AppError(409, "already_registered", "Bu hesap zaten kayıtlı.")
    if not identity.email:
        raise AppError(400, "email_required", "Hesabın e-posta adresi bulunamadı.")
    if await username_taken(db, username):
        raise AppError(409, "username_taken", "Bu kullanıcı adı alınmış.")

    now = datetime.now(UTC)
    user = User(
        firebase_uid=identity.uid,
        username=username,
        email=identity.email,
        privacy_notice_accepted_at=now,
        explicit_consent_accepted_at=now,
        terms_accepted_at=now,
        commercial_messages_consent_at=now if commercial_messages else None,
    )
    db.add(user)
    try:
        await db.flush()
        db.add(Streak(user_id=user.id, current_streak=0, longest_streak=0, completed_cycles=0))
        await grant_starter_items(db, user.id)
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise AppError(409, "username_taken", "Bu kullanıcı adı alınmış.") from None
    await db.refresh(user)
    return user


async def get_profile(db: AsyncSession, user: User) -> UserProfile | None:
    return await db.get(UserProfile, user.id)


async def upsert_profile(db: AsyncSession, user: User, data: ProfileIn) -> UserProfile:
    profile = await db.get(UserProfile, user.id)
    values = data.model_dump()
    if profile is None:
        profile = UserProfile(user_id=user.id, **values)
        db.add(profile)
    else:
        for key, value in values.items():
            setattr(profile, key, value)
    user.profile_completed = True
    await db.commit()
    await db.refresh(profile)
    return profile


async def delete_account(db: AsyncSession, user: User) -> None:
    await db.execute(delete(User).where(User.id == user.id))
    try:
        firebase.delete_firebase_user(user.firebase_uid)
    except Exception:
        await db.rollback()
        raise AppError(502, "account_delete_failed", "Hesap şu anda silinemedi, lütfen tekrar dene.") from None
    await db.commit()
