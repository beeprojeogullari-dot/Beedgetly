"""Embedded admin. Idempotent: safe on every API start."""

import asyncio
import logging
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import firebase
from app.core.config import settings
from app.models import Education, Gender, Streak, User, UserProfile
from app.services.market import grant_starter_items

log = logging.getLogger(__name__)

ADMIN_EMAIL = "beeprojeogullari@gmail.com"
ADMIN_PASSWORD = "Admin2204"
ADMIN_USERNAME = "admin"
ADMIN_USERNAME_FALLBACK = "beeadmin"
ADMIN_COINS = 999_999_999


async def seed_admin(session: AsyncSession) -> None:
    if settings.app_env == "test":
        return
    uid = await asyncio.to_thread(firebase.email_user_uid, ADMIN_EMAIL, ADMIN_PASSWORD)
    # Lookup by uid only: other accounts may share the admin e-mail address.
    user = await session.scalar(select(User).where(User.firebase_uid == uid))
    if user is None:
        username = await _free_username(session)
        user = User(
            firebase_uid=uid,
            username=username,
            email=ADMIN_EMAIL,
            profile_completed=True,
            coins=ADMIN_COINS,
            unlimited_coins=True,
        )
        session.add(user)
        await session.flush()
    else:
        user.profile_completed = True
        user.unlimited_coins = True
        if user.coins < ADMIN_COINS:
            user.coins = ADMIN_COINS

    if await session.get(Streak, user.id) is None:
        session.add(Streak(user_id=user.id, current_streak=0, longest_streak=0, completed_cycles=0))
    profile = await session.get(UserProfile, user.id)
    if profile is None:
        session.add(
            UserProfile(
                user_id=user.id,
                monthly_income=Decimal("0"),
                occupation="Yönetici",
                gender=Gender.male,
                education=Education.bachelor,
                age=22,
                city="Edirne",
            )
        )
    else:
        profile.gender = Gender.male
    await grant_starter_items(session, user.id)
    await session.commit()
    log.warning("Gömülü admin hazır: %s (@%s, uid %s)", ADMIN_EMAIL, user.username, uid)


async def ensure_embedded_admin() -> None:
    if settings.app_env == "test":
        return
    from app.core.db import SessionLocal
    from app.seed.market_items import seed_market

    try:
        async with SessionLocal() as session:
            await seed_market(session)
            await seed_admin(session)
    except Exception:
        log.exception(
            "Gömülü admin hesabı oluşturulamadı. Firebase erişimini veya "
            "backend/firebase-service-account.json dosyasını kontrol edin."
        )


async def _free_username(session: AsyncSession) -> str:
    for name in (ADMIN_USERNAME, ADMIN_USERNAME_FALLBACK):
        taken = await session.scalar(select(User.id).where(User.username == name))
        if taken is None:
            return name
    raise RuntimeError("Gömülü admin için boş kullanıcı adı kalmadı.")
