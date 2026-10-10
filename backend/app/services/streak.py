import base64
import uuid
from datetime import date, datetime, timedelta

from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.models import User
from app.services.achievements import grant_pending
from app.models.rewards import CoinLedger, CoinReason, Streak, StreakCheckin
from app.schemas.streak import CheckInOut, LedgerItem, LedgerPage, StreakCalendar, StreakState
from app.services.coins import apply_delta


def plan_checkin(
    last: date | None,
    current: int,
    completed: int,
    today: date,
    *,
    max_days: int = 21,
) -> tuple[int, int, bool]:
    """Return the next streak, completed cycles, and whether this day is new.

    Reaching day 21 finishes the visible cycle. The following day's check-in
    starts again at 1 and counts a completed cycle. A gap resets to day 1
    without counting a cycle.
    """
    if last == today:
        return current, completed, False
    yesterday = today - timedelta(days=1)
    if last == yesterday and current >= max_days:
        return 1, completed + 1, True
    if last == yesterday and current < max_days:
        return current + 1, completed, True
    return 1, completed, True


def _bonus_for(day: int) -> int:
    settings = get_settings()
    if day == 7:
        return settings.streak_bonus_day7
    if day == 14:
        return settings.streak_bonus_day14
    if day == 21:
        return settings.streak_bonus_day21
    return 0


def _state(user: User, streak: Streak | None, today: date, *, awarded: int = 0, bonus: int = 0, already: bool = False) -> CheckInOut:
    settings = get_settings()
    current = streak.current_streak if streak else 0
    longest = streak.longest_streak if streak else 0
    cycles = streak.completed_cycles if streak else 0
    last = streak.last_checkin_date if streak else None
    return CheckInOut(
        current_streak=current,
        longest_streak=longest,
        completed_cycles=cycles,
        last_checkin_date=last,
        max_days=settings.streak_max_days,
        checked_in_today=last == today,
        coins=user.coins,
        awarded=awarded,
        bonus=bonus,
        already_checked_in=already,
    )


async def _lock_streak(db: AsyncSession, user: User) -> Streak:
    streak = await db.scalar(select(Streak).where(Streak.user_id == user.id).with_for_update())
    if streak is not None:
        return streak
    streak = Streak(user_id=user.id, current_streak=0, longest_streak=0, completed_cycles=0)
    db.add(streak)
    await db.flush()
    return streak


async def get_streak(db: AsyncSession, user: User, today: date) -> StreakState:
    streak = await db.scalar(select(Streak).where(Streak.user_id == user.id))
    return _state(user, streak, today)


async def check_in(db: AsyncSession, user: User, today: date) -> CheckInOut:
    settings = get_settings()
    await db.scalar(select(User).where(User.id == user.id).with_for_update())
    streak = await _lock_streak(db, user)
    current, completed, is_new = plan_checkin(
        streak.last_checkin_date,
        streak.current_streak,
        streak.completed_cycles,
        today,
        max_days=settings.streak_max_days,
    )
    if not is_new:
        await db.commit()
        return _state(user, streak, today, already=True)

    daily = settings.streak_daily_coins
    bonus = _bonus_for(current)
    checkin = StreakCheckin(
        user_id=user.id,
        checkin_date=today,
        day_in_cycle=current,
        coins_awarded=daily + bonus,
    )
    db.add(checkin)
    try:
        await db.flush()
    except IntegrityError:
        await db.rollback()
        fresh_user = await db.get(User, user.id)
        fresh = await db.scalar(select(Streak).where(Streak.user_id == user.id))
        return _state(fresh_user or user, fresh, today, already=True)

    await apply_delta(
        db,
        user.id,
        daily,
        CoinReason.streak_daily,
        ref_type="streak_checkin",
        ref_id=checkin.id,
    )
    if bonus:
        await apply_delta(
            db,
            user.id,
            bonus,
            CoinReason.streak_bonus,
            ref_type="streak_checkin",
            ref_id=checkin.id,
        )

    streak.current_streak = current
    streak.completed_cycles = completed
    streak.longest_streak = max(streak.longest_streak, current)
    streak.last_checkin_date = today
    await grant_pending(db, user, today)
    await db.commit()
    await db.refresh(user)
    await db.refresh(streak)
    return _state(user, streak, today, awarded=daily + bonus, bonus=bonus)


async def calendar(db: AsyncSession, user: User, month: str) -> StreakCalendar:
    start, end = _month_bounds(month)
    rows = await db.scalars(
        select(StreakCheckin.checkin_date)
        .where(
            StreakCheckin.user_id == user.id,
            StreakCheckin.checkin_date >= start,
            StreakCheckin.checkin_date <= end,
        )
        .order_by(StreakCheckin.checkin_date)
    )
    return StreakCalendar(month=f"{start.year:04d}-{start.month:02d}", dates=list(rows))


def _month_bounds(month: str) -> tuple[date, date]:
    try:
        year_s, month_s = month.split("-")
        start = date(int(year_s), int(month_s), 1)
    except ValueError:
        raise AppError(422, "validation_error", "Ay YYYY-AA biçiminde olmalı.") from None
    if start.month == 12:
        end = date(start.year + 1, 1, 1) - timedelta(days=1)
    else:
        end = date(start.year, start.month + 1, 1) - timedelta(days=1)
    return start, end


def _encode_cursor(moment: datetime, row_id: uuid.UUID) -> str:
    raw = f"{moment.isoformat()}|{row_id}"
    return base64.urlsafe_b64encode(raw.encode()).decode().rstrip("=")


def _decode_cursor(value: str) -> tuple[datetime, uuid.UUID]:
    try:
        padded = value + "=" * (-len(value) % 4)
        moment_s, id_s = base64.urlsafe_b64decode(padded.encode()).decode().split("|", 1)
        moment = datetime.fromisoformat(moment_s)
        return moment, uuid.UUID(id_s)
    except (ValueError, UnicodeDecodeError):
        raise AppError(422, "validation_error", "Geçersiz sayfa imi.") from None


async def ledger(db: AsyncSession, user: User, *, limit: int, cursor: str | None) -> LedgerPage:
    clauses = [CoinLedger.user_id == user.id]
    if cursor:
        moment, row_id = _decode_cursor(cursor)
        clauses.append(
            or_(
                CoinLedger.created_at < moment,
                (CoinLedger.created_at == moment) & (CoinLedger.id < row_id),
            )
        )
    rows = list(
        await db.scalars(
            select(CoinLedger)
            .where(*clauses)
            .order_by(CoinLedger.created_at.desc(), CoinLedger.id.desc())
            .limit(limit + 1)
        )
    )
    page = rows[:limit]
    next_cursor = _encode_cursor(page[-1].created_at, page[-1].id) if len(rows) > limit and page else None
    return LedgerPage(
        items=[
            LedgerItem(
                id=row.id,
                delta=row.delta,
                reason=row.reason,
                balance_after=row.balance_after,
                created_at=row.created_at,
            )
            for row in page
        ],
        next_cursor=next_cursor,
    )


async def ledger_total(db: AsyncSession, user_id: uuid.UUID) -> int:
    total = await db.scalar(select(func.coalesce(func.sum(CoinLedger.delta), 0)).where(CoinLedger.user_id == user_id))
    return int(total or 0)
