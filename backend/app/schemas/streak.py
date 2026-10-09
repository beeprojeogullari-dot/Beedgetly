import uuid
from datetime import date, datetime

from pydantic import BaseModel, Field

from app.models.rewards import CoinReason


class StreakState(BaseModel):
    current_streak: int
    longest_streak: int
    completed_cycles: int
    last_checkin_date: date | None
    max_days: int
    checked_in_today: bool
    coins: int


class CheckInOut(StreakState):
    awarded: int
    bonus: int
    already_checked_in: bool


class StreakCalendar(BaseModel):
    month: str
    dates: list[date]


class LedgerItem(BaseModel):
    id: uuid.UUID
    delta: int
    reason: CoinReason
    balance_after: int
    created_at: datetime


class LedgerPage(BaseModel):
    items: list[LedgerItem]
    next_cursor: str | None = Field(default=None)
