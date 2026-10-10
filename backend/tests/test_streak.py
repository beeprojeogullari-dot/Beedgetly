from datetime import date, timedelta

import httpx
import pytest
from sqlalchemy import func, select

from app.core.db import SessionLocal
from app.core.errors import AppError
from app.models import CoinLedger, User
from app.models.rewards import CoinReason
from app.services.coins import apply_delta
from app.services.streak import check_in, ledger_total, plan_checkin
from tests.conftest import auth
from tests.test_auth_profile import register


def test_plan_resets_after_a_gap_and_rolls_the_cycle() -> None:
    start = date(2026, 1, 1)
    current, completed, is_new = plan_checkin(None, 0, 0, start)
    assert (current, completed, is_new) == (1, 0, True)

    current, completed, is_new = plan_checkin(start, 1, 0, start + timedelta(days=1))
    assert (current, completed, is_new) == (2, 0, True)

    current, completed, same_day = plan_checkin(start, 1, 0, start)
    assert (current, completed, same_day) == (1, 0, False)

    missed = start + timedelta(days=3)
    current, completed, is_new = plan_checkin(start, 5, 0, missed)
    assert (current, completed, is_new) == (1, 0, True)

    day21 = start + timedelta(days=20)
    current, completed, is_new = plan_checkin(day21 - timedelta(days=1), 20, 0, day21)
    assert (current, completed, is_new) == (21, 0, True)

    current, completed, is_new = plan_checkin(day21, 21, 0, day21 + timedelta(days=1))
    assert (current, completed, is_new) == (1, 1, True)

    current, completed, is_new = plan_checkin(day21, 21, 0, day21 + timedelta(days=2))
    assert (current, completed, is_new) == (1, 0, True)


async def _user(name: str) -> User:
    async with SessionLocal() as db:
        user = User(firebase_uid=name, username=name, email=f"{name}@example.com")
        db.add(user)
        await db.commit()
        await db.refresh(user)
        return user


async def test_consecutive_days_award_daily_coins() -> None:
    user = await _user("streak_seq")
    start = date(2026, 3, 1)
    async with SessionLocal() as db:
        loaded = await db.get(User, user.id)
        assert loaded is not None
        first = await check_in(db, loaded, start)
        second = await check_in(db, loaded, start + timedelta(days=1))
        assert first.current_streak == 1
        assert first.awarded == 5
        assert second.current_streak == 2
        assert second.awarded == 5
        assert second.coins == 10
        assert await ledger_total(db, loaded.id) == loaded.coins


async def test_missed_day_restarts_at_one() -> None:
    user = await _user("streak_gap")
    start = date(2026, 4, 1)
    async with SessionLocal() as db:
        loaded = await db.get(User, user.id)
        assert loaded is not None
        await check_in(db, loaded, start)
        await check_in(db, loaded, start + timedelta(days=1))
        restarted = await check_in(db, loaded, start + timedelta(days=3))
        assert restarted.current_streak == 1
        assert restarted.longest_streak == 2
        assert restarted.completed_cycles == 0
        assert restarted.coins == 15


async def test_day_21_then_next_day_starts_a_new_cycle() -> None:
    user = await _user("streak_cycle")
    start = date(2026, 5, 1)
    async with SessionLocal() as db:
        loaded = await db.get(User, user.id)
        assert loaded is not None
        state = None
        for offset in range(21):
            state = await check_in(db, loaded, start + timedelta(days=offset))
        assert state is not None
        assert state.current_streak == 21
        assert state.completed_cycles == 0
        assert state.bonus == 50
        assert state.coins == 21 * 5 + 10 + 20 + 50 + 20 + 40

        nxt = await check_in(db, loaded, start + timedelta(days=21))
        assert nxt.current_streak == 1
        assert nxt.completed_cycles == 1
        assert nxt.longest_streak == 21
        assert nxt.awarded == 5
        assert await ledger_total(db, loaded.id) == loaded.coins


async def test_same_day_check_in_is_idempotent() -> None:
    user = await _user("streak_same")
    today = date(2026, 6, 2)
    async with SessionLocal() as db:
        loaded = await db.get(User, user.id)
        assert loaded is not None
        first = await check_in(db, loaded, today)
        second = await check_in(db, loaded, today)
        assert first.awarded == 5
        assert second.already_checked_in is True
        assert second.awarded == 0
        assert second.coins == 5
        count = await db.scalar(select(func.count()).select_from(CoinLedger).where(CoinLedger.user_id == loaded.id))
        assert count == 1


async def test_balance_cannot_go_negative() -> None:
    user = await _user("streak_poor")
    async with SessionLocal() as db:
        with pytest.raises(AppError) as exc:
            await apply_delta(db, user.id, -1, CoinReason.admin)
        assert exc.value.status_code == 409
        await db.rollback()
        loaded = await db.get(User, user.id)
        assert loaded is not None
        assert loaded.coins == 0
        count = await db.scalar(select(func.count()).select_from(CoinLedger).where(CoinLedger.user_id == user.id))
        assert count == 0


async def test_check_in_api_is_private_and_idempotent(client: httpx.AsyncClient) -> None:
    denied = await client.post("/streak/check-in")
    assert denied.status_code == 401

    await register(client, "streak-a", "streak.a")
    await register(client, "streak-b", "streak.b")
    headers = auth("streak-a")
    first = await client.post("/streak/check-in", headers=headers)
    second = await client.post("/streak/check-in", headers=headers)
    assert first.status_code == 200
    assert first.json()["awarded"] == 5
    assert first.json()["current_streak"] == 1
    assert second.json()["already_checked_in"] is True
    assert second.json()["awarded"] == 0
    assert second.json()["coins"] == 5

    me = await client.get("/me", headers=headers)
    assert me.json()["coins"] == 5

    ledger = await client.get("/coins/ledger", headers=headers)
    assert ledger.status_code == 200
    items = ledger.json()["items"]
    assert sum(item["delta"] for item in items) == 5
    assert items[0]["reason"] == "streak_daily"
    assert items[0]["balance_after"] == 5

    other = auth("streak-b")
    assert (await client.get("/streak", headers=other)).json()["current_streak"] == 0
    month = first.json()["last_checkin_date"][:7]
    calendar = await client.get("/streak/calendar", params={"month": month}, headers=other)
    assert calendar.json()["dates"] == []
    assert (await client.get("/coins/ledger", headers=other)).json()["items"] == []

    bad = await client.get("/streak/calendar", params={"month": "2026-13"}, headers=headers)
    assert bad.status_code == 422
