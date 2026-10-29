"""Idempotent seed entrypoint."""

import asyncio


async def _run() -> None:
    from app.core.db import SessionLocal, engine
    from app.seed.categories import seed_categories

    try:
        from app.seed.admin import seed_admin
        from app.seed.habits import seed_habits
        from app.seed.market_items import seed_market
        from app.seed.progress import seed_progress

        async with SessionLocal() as session:
            await seed_categories(session)
            await seed_habits(session)
            await seed_market(session)
            await seed_progress(session)
            await seed_admin(session)
    finally:
        await engine.dispose()


def run() -> None:
    asyncio.run(_run())
