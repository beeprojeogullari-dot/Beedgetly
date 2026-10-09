"""Idempotent seed entrypoint."""

import asyncio


async def _run() -> None:
    from app.core.db import SessionLocal, engine
    from app.seed.categories import seed_categories

    try:
        async with SessionLocal() as session:
            await seed_categories(session)
    finally:
        await engine.dispose()


def run() -> None:
    asyncio.run(_run())
