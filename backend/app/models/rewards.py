import enum
import uuid
from datetime import date, datetime

from sqlalchemy import CheckConstraint, Date, DateTime, Enum, ForeignKey, Integer, SmallInteger, String, func
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, CreatedAt, UUIDPk


class CoinReason(str, enum.Enum):
    streak_daily = "streak_daily"
    streak_bonus = "streak_bonus"
    achievement = "achievement"
    market_purchase = "market_purchase"
    milestone_unlock = "milestone_unlock"
    admin = "admin"


def _reason_type() -> Enum:
    return Enum(
        CoinReason,
        name="coin_reason",
        values_callable=lambda obj: [item.value for item in obj],
        create_type=False,
    )


class Streak(CreatedAt, Base):
    __tablename__ = "streaks"
    __table_args__ = (
        CheckConstraint("current_streak BETWEEN 0 AND 21", name="ck_streaks_current"),
        CheckConstraint("longest_streak BETWEEN 0 AND 21", name="ck_streaks_longest"),
        CheckConstraint("completed_cycles >= 0", name="ck_streaks_cycles"),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    current_streak: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    longest_streak: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    completed_cycles: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    last_checkin_date: Mapped[date | None] = mapped_column(Date, nullable=True)


class StreakCheckin(UUIDPk, CreatedAt, Base):
    __tablename__ = "streak_checkins"
    __table_args__ = (
        CheckConstraint("day_in_cycle BETWEEN 1 AND 21", name="ck_streak_checkins_day"),
        CheckConstraint("coins_awarded >= 0", name="ck_streak_checkins_coins"),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    checkin_date: Mapped[date] = mapped_column(Date, nullable=False)
    day_in_cycle: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    coins_awarded: Mapped[int] = mapped_column(Integer, nullable=False)


class CoinLedger(UUIDPk, Base):
    __tablename__ = "coin_ledger"
    __table_args__ = (CheckConstraint("balance_after >= 0", name="ck_coin_ledger_balance"),)

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    delta: Mapped[int] = mapped_column(Integer, nullable=False)
    reason: Mapped[CoinReason] = mapped_column(_reason_type(), nullable=False)
    ref_type: Mapped[str | None] = mapped_column(String(40), nullable=True)
    ref_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True), nullable=True)
    balance_after: Mapped[int] = mapped_column(Integer, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)
