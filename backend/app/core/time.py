from datetime import date, datetime
from zoneinfo import ZoneInfo

from app.core.config import settings


def today_local() -> date:
    """Calendar day used for streaks and transaction dates (Europe/Istanbul)."""
    return datetime.now(ZoneInfo(settings.tz)).date()
