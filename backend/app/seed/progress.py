"""Achievement and milestone catalog. Reward amounts live in this file."""

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.market import MarketItem, MarketItemType
from app.models.progress import Achievement, Milestone

# code, name, description, reward, badge code, rule, sort
ACHIEVEMENTS: tuple[tuple[str, str, str, int, str, dict, int], ...] = (
    ("first_transaction", "İlk işlem", "İlk gelir veya gider kaydını ekle.", 10, "badge_ach_first", {"kind": "transaction_count", "min": 1}, 0),
    ("ten_transactions", "10 işlem", "On işlem kaydı oluştur.", 30, "badge_ach_ten", {"kind": "transaction_count", "min": 10}, 1),
    ("first_income", "İlk gelir", "İlk gelir kaydını ekle.", 10, "badge_ach_income", {"kind": "income_count", "min": 1}, 2),
    ("first_fixed_expense", "İlk sabit gider", "İlk sabit gider kalemini ekle.", 15, "badge_ach_fixed", {"kind": "fixed_expense_count", "min": 1}, 3),
    ("first_habit", "İlk alışkanlık kaydı", "İlk alışkanlık kaydını ekle.", 15, "badge_ach_habit", {"kind": "habit_log_count", "min": 1}, 4),
    ("streak_7", "7 günlük seri", "Seride 7. güne ulaş.", 20, "badge_ach_streak7", {"kind": "streak_day", "min": 7}, 5),
    ("streak_21", "21 günlük seri", "21 günlük bir döngüyü tamamla.", 40, "badge_ach_streak21", {"kind": "streak_cycle", "min": 1}, 6),
    ("first_purchase", "İlk pazar alışverişi", "Pazardan ilk öğeni al.", 15, "badge_ach_purchase", {"kind": "purchase_count", "min": 1}, 7),
    ("first_milestone", "İlk adım", "İlk aşamayı aç.", 20, "badge_ach_milestone", {"kind": "milestone_count", "min": 1}, 8),
    ("active_month", "Düzenli kayıt", "Bir ayda en az 20 gün işlem gir.", 25, "badge_ach_active", {"kind": "active_days", "min": 20}, 9),
    ("positive_month", "Pozitif ay", "Bitmiş bir ayda gelir giderden fazla olsun.", 25, "badge_ach_positive", {"kind": "positive_month"}, 10),
)

BADGE_NAMES = {
    "badge_ach_first": "İlk adım rozeti",
    "badge_ach_ten": "On kayıt rozeti",
    "badge_ach_income": "Gelir rozeti",
    "badge_ach_fixed": "Sabit gider rozeti",
    "badge_ach_habit": "Alışkanlık rozeti",
    "badge_ach_streak7": "Yedi gün rozeti",
    "badge_ach_streak21": "Döngü rozeti",
    "badge_ach_purchase": "Pazar rozeti",
    "badge_ach_milestone": "Yol rozeti",
    "badge_ach_active": "Düzen rozeti",
    "badge_ach_positive": "Denge rozeti",
}

MILESTONES: tuple[tuple[str, int, str, str, int], ...] = (
    ("budget_base", 1, "Bütçe Temeli", "Gelir-gider dengesi ve kategori payları.", 100),
    ("emergency_buffer", 2, "Acil Durum Fonu", "Birkaç aylık gider tamponu.", 250),
    ("fixed_and_debt", 3, "Sabit Gider ve Borç Yönetimi", "Sabit yük ve borç önceliği.", 500),
    ("savings_rate", 4, "Tasarruf Oranı Optimizasyonu", "Eğilim ve alışkanlık maliyeti.", 900),
    ("literacy", 5, "Yatırım Okuryazarlığı", "Risk, çeşitlendirme, vade ve enflasyon.", 1500),
)


async def seed_progress(session: AsyncSession) -> None:
    existing_badges = {
        row.code: row
        for row in await session.scalars(select(MarketItem).where(MarketItem.code.in_(BADGE_NAMES)))
    }
    for code, name in BADGE_NAMES.items():
        if code in existing_badges:
            continue
        session.add(
            MarketItem(
                code=code,
                type=MarketItemType.badge,
                name=name,
                description="Başarım rozeti. Pazardan alınmaz.",
                price=0,
                asset_key=code,
                sort_order=100,
                is_active=False,
            )
        )
    await session.flush()
    badges = {
        row.code: row.id
        for row in await session.scalars(select(MarketItem).where(MarketItem.code.in_(BADGE_NAMES)))
    }

    existing_achievements = {
        row.code: row for row in await session.scalars(select(Achievement))
    }
    for code, name, description, reward, badge_code, rule, order in ACHIEVEMENTS:
        current = existing_achievements.get(code)
        if current is not None:
            current.description = description
            continue
        session.add(
            Achievement(
                code=code,
                name=name,
                description=description,
                reward_coins=reward,
                badge_item_id=badges.get(badge_code),
                rule=rule,
                sort_order=order,
            )
        )

    existing_milestones = set(await session.scalars(select(Milestone.code)))
    for code, order, name, description, price in MILESTONES:
        if code in existing_milestones:
            continue
        session.add(
            Milestone(code=code, order_index=order, name=name, description=description, price_coins=price)
        )
    await session.commit()
