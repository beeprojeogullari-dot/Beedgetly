"""Market catalog. Prices live here so they can be changed in one place."""

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.market import MarketItem, MarketItemType

# code, type, name, description, price, asset_key
MARKET_ITEMS: tuple[tuple[str, MarketItemType, str, str, int, str], ...] = (
    ("theme_dark_gold", MarketItemType.theme, "Karanlık Altın", "Varsayılan koyu altın tema.", 0, "theme_dark_gold"),
    ("theme_midnight_blue", MarketItemType.theme, "Gece Mavisi", "Koyu lacivert tema.", 150, "theme_midnight_blue"),
    ("theme_emerald", MarketItemType.theme, "Zümrüt", "Koyu yeşil tema.", 150, "theme_emerald"),
    ("theme_amethyst", MarketItemType.theme, "Ametist", "Koyu mor tema.", 200, "theme_amethyst"),
    ("theme_copper", MarketItemType.theme, "Bakır", "Koyu bakır tema.", 200, "theme_copper"),
    ("frame_gold", MarketItemType.frame, "Altın", "Altın profil çerçevesi.", 100, "frame_gold"),
    ("frame_silver", MarketItemType.frame, "Gümüş", "Gümüş profil çerçevesi.", 80, "frame_silver"),
    ("frame_emerald", MarketItemType.frame, "Zümrüt", "Yeşil profil çerçevesi.", 120, "frame_emerald"),
    ("frame_neon", MarketItemType.frame, "Neon", "Parlak profil çerçevesi.", 200, "frame_neon"),
    ("avatar_sun", MarketItemType.avatar, "Güneş", "Sıcak bir profil simgesi.", 50, "avatar_sun"),
    ("avatar_moon", MarketItemType.avatar, "Ay", "Sakin bir profil simgesi.", 60, "avatar_moon"),
    ("avatar_leaf", MarketItemType.avatar, "Yaprak", "Yeşil bir profil simgesi.", 60, "avatar_leaf"),
    ("avatar_wave", MarketItemType.avatar, "Dalga", "Mavi bir profil simgesi.", 70, "avatar_wave"),
    ("avatar_star", MarketItemType.avatar, "Yıldız", "Parlak bir profil simgesi.", 70, "avatar_star"),
    ("avatar_fox", MarketItemType.avatar, "Tilki", "Sıcak bir profil simgesi.", 80, "avatar_fox"),
    ("badge_spark", MarketItemType.badge, "Kıvılcım", "Kozmetik rozet.", 60, "badge_spark"),
    ("badge_compass", MarketItemType.badge, "Pusula", "Kozmetik rozet.", 90, "badge_compass"),
    ("badge_shield", MarketItemType.badge, "Kalkan", "Kozmetik rozet.", 120, "badge_shield"),
    ("badge_crownlet", MarketItemType.badge, "Taççık", "Kozmetik rozet.", 150, "badge_crownlet"),
    ("streak_flame", MarketItemType.streak_icon, "Alev", "Varsayılan seri simgesi.", 0, "streak_flame"),
    ("streak_bolt", MarketItemType.streak_icon, "Yıldırım", "Seri simgesi.", 100, "streak_bolt"),
    ("streak_crystal", MarketItemType.streak_icon, "Kristal", "Seri simgesi.", 150, "streak_crystal"),
    ("streak_crown", MarketItemType.streak_icon, "Taç", "Seri simgesi.", 250, "streak_crown"),
)

STARTER_CODES = ("theme_dark_gold", "streak_flame")


async def seed_market(session: AsyncSession) -> None:
    existing = set(await session.scalars(select(MarketItem.code)))
    for order, row in enumerate(MARKET_ITEMS):
        code, kind, name, description, price, asset_key = row
        if code in existing:
            continue
        session.add(
            MarketItem(
                code=code,
                type=kind,
                name=name,
                description=description,
                price=price,
                asset_key=asset_key,
                sort_order=order,
                is_active=True,
            )
        )
    await session.commit()
