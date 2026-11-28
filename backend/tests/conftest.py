import asyncio
import os
from collections.abc import AsyncIterator
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]


def _test_database_url() -> str:
    explicit = os.environ.get("TEST_DATABASE_URL")
    if explicit:
        return explicit
    configured = os.environ.get("DATABASE_URL", "")
    env_file = BACKEND_DIR / ".env"
    if not configured and env_file.exists():
        for line in env_file.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("DATABASE_URL="):
                configured = line.split("=", 1)[1].strip().strip('"').strip("'")
                break
    if not configured:
        configured = "postgresql+asyncpg://beedgetly:beedgetly@localhost:5432/beedgetly"
    base, sep, _name = configured.rpartition("/")
    return f"{base}/beedgetly_test" if sep else configured


os.environ["APP_ENV"] = "test"
os.environ["DATABASE_URL"] = _test_database_url()

import asyncpg  # noqa: E402
import httpx  # noqa: E402
import pytest  # noqa: E402
from alembic import command  # noqa: E402
from alembic.config import Config  # noqa: E402
from sqlalchemy import text  # noqa: E402

from app.core import firebase  # noqa: E402
from app.core.db import engine  # noqa: E402
from app.main import app  # noqa: E402


async def _ensure_database(url: str) -> None:
    dsn = url.replace("postgresql+asyncpg://", "postgresql://")
    base, _, name = dsn.rpartition("/")
    conn = await asyncpg.connect(f"{base}/postgres")
    try:
        exists = await conn.fetchval("SELECT 1 FROM pg_database WHERE datname = $1", name)
        if not exists:
            await conn.execute(f'CREATE DATABASE "{name}"')
    finally:
        await conn.close()


@pytest.fixture(scope="session", autouse=True)
def _database() -> None:
    asyncio.run(_ensure_database(os.environ["DATABASE_URL"]))
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.set_main_option("script_location", str(BACKEND_DIR / "alembic"))
    command.upgrade(cfg, "head")


@pytest.fixture(autouse=True)
async def _clean_tables() -> AsyncIterator[None]:
    from app.core.db import SessionLocal
    from app.seed.categories import seed_categories
    from app.seed.habits import seed_habits
    from app.seed.market_items import seed_market
    from app.seed.progress import seed_progress

    async with engine.begin() as conn:
        await conn.execute(text("TRUNCATE users CASCADE"))
    async with SessionLocal() as session:
        await seed_categories(session)
        await seed_habits(session)
        await seed_market(session)
        await seed_progress(session)
    yield
    async with engine.begin() as conn:
        await conn.execute(text("TRUNCATE users CASCADE"))


@pytest.fixture(autouse=True)
def fake_firebase(monkeypatch: pytest.MonkeyPatch) -> list[str]:
    """Tokens look like `uid|email`; deleted uids are collected in the returned list."""
    deleted: list[str] = []

    def verify(token: str) -> dict | None:
        if "|" not in token:
            return None
        uid, email = token.split("|", 1)
        return {"uid": uid, "email": email or None}

    monkeypatch.setattr(firebase, "verify_id_token", verify)
    monkeypatch.setattr(firebase, "delete_firebase_user", deleted.append)
    return deleted


@pytest.fixture
async def client() -> AsyncIterator[httpx.AsyncClient]:
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test/api/v1") as c:
        yield c


CONSENTS = {
    "accepted_privacy_notice": True,
    "accepted_explicit_consent": True,
    "accepted_terms": True,
}


def auth(uid: str, email: str | None = None) -> dict[str, str]:
    return {"Authorization": f"Bearer {uid}|{email or f'{uid}@example.com'}"}
