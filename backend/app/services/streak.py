from app.core.config import get_settings


def daily_coins() -> int:
    return get_settings().streak_daily_coins
