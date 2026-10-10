import uuid

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.time import today_local
from app.services.achievements import grant_pending
from app.models import User
from app.models.market import EquipSlot, MarketItem, MarketItemType, UserBadge, UserEquipped, UserItem
from app.models.rewards import CoinReason
from app.schemas.market import InventoryOut, MarketItemOut
from app.seed.market_items import STARTER_CODES
from app.services.coins import apply_delta

_SLOT_BY_CODE = {
    "theme_dark_gold": EquipSlot.theme,
    "streak_flame": EquipSlot.streak_icon,
}
_MAX_BADGES = 3


def _view(item: MarketItem, owned_ids: set[uuid.UUID], equipped_ids: set[uuid.UUID]) -> MarketItemOut:
    return MarketItemOut(
        id=item.id,
        code=item.code,
        type=item.type,
        name=item.name,
        description=item.description,
        price=item.price,
        asset_key=item.asset_key,
        owned=item.id in owned_ids,
        equipped=item.id in equipped_ids,
    )


async def grant_starter_items(db: AsyncSession, user_id: uuid.UUID) -> None:
    """Give and equip the free default theme and streak icon. Caller commits."""
    items = list(await db.scalars(select(MarketItem).where(MarketItem.code.in_(STARTER_CODES))))
    for item in items:
        if await db.get(UserItem, (user_id, item.id)) is None:
            db.add(UserItem(user_id=user_id, item_id=item.id))
        slot = _SLOT_BY_CODE[item.code]
        if await db.get(UserEquipped, (user_id, slot)) is None:
            db.add(UserEquipped(user_id=user_id, slot=slot, item_id=item.id))
    await db.flush()


async def _owned_ids(db: AsyncSession, user_id: uuid.UUID) -> set[uuid.UUID]:
    return set(await db.scalars(select(UserItem.item_id).where(UserItem.user_id == user_id)))


async def _equipped_ids(db: AsyncSession, user_id: uuid.UUID) -> set[uuid.UUID]:
    slots = set(await db.scalars(select(UserEquipped.item_id).where(UserEquipped.user_id == user_id)))
    badges = set(await db.scalars(select(UserBadge.item_id).where(UserBadge.user_id == user_id)))
    return slots | badges


async def list_items(
    db: AsyncSession,
    user: User,
    kind: MarketItemType | None,
) -> list[MarketItemOut]:
    await grant_starter_items(db, user.id)
    await db.commit()
    owned = await _owned_ids(db, user.id)
    equipped = await _equipped_ids(db, user.id)
    stmt = select(MarketItem).where(MarketItem.is_active.is_(True))
    if kind is not None:
        stmt = stmt.where(MarketItem.type == kind)
    stmt = stmt.order_by(MarketItem.sort_order, MarketItem.name)
    rows = list(await db.scalars(stmt))
    return [_view(item, owned, equipped) for item in rows]


async def inventory(db: AsyncSession, user: User) -> InventoryOut:
    await grant_starter_items(db, user.id)
    await db.commit()
    owned = await _owned_ids(db, user.id)
    equipped = await _equipped_ids(db, user.id)
    rows = list(
        await db.scalars(
            select(MarketItem)
            .where(MarketItem.id.in_(owned) if owned else MarketItem.id.is_(None))
            .order_by(MarketItem.sort_order)
        )
    )
    by_id = {item.id: _view(item, owned, equipped) for item in rows}

    slots = list(await db.scalars(select(UserEquipped).where(UserEquipped.user_id == user.id)))
    by_slot = {row.slot: by_id.get(row.item_id) for row in slots}
    badges = [
        by_id[item_id]
        for item_id in await db.scalars(select(UserBadge.item_id).where(UserBadge.user_id == user.id))
        if item_id in by_id
    ]
    fresh = await db.get(User, user.id)
    return InventoryOut(
        coins=fresh.coins if fresh is not None else user.coins,
        items=list(by_id.values()),
        theme=by_slot.get(EquipSlot.theme),
        frame=by_slot.get(EquipSlot.frame),
        avatar=by_slot.get(EquipSlot.avatar),
        streak_icon=by_slot.get(EquipSlot.streak_icon),
        badges=badges,
    )


async def purchase(db: AsyncSession, user: User, item_id: uuid.UUID) -> tuple[MarketItemOut, int]:
    locked = await db.scalar(
        select(User)
        .where(User.id == user.id)
        .with_for_update()
        .execution_options(populate_existing=True)
    )
    if locked is None:
        raise AppError(404, "user_not_registered", "Kullanıcı kaydı bulunamadı.")
    item = await db.get(MarketItem, item_id)
    if item is None or not item.is_active:
        raise AppError(404, "not_found", "Öğe bulunamadı.")
    if await db.get(UserItem, (locked.id, item.id)) is not None:
        raise AppError(409, "already_owned", "Bu öğe zaten sende.")

    balance = locked.coins
    if item.price > 0:
        balance = await apply_delta(
            db,
            locked.id,
            -item.price,
            CoinReason.market_purchase,
            ref_type="market_item",
            ref_id=item.id,
        )
    db.add(UserItem(user_id=locked.id, item_id=item.id))
    try:
        await grant_pending(db, locked, today_local())
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise AppError(409, "already_owned", "Bu öğe zaten sende.") from None
    fresh = await db.get(User, locked.id)
    return _view(item, {item.id}, await _equipped_ids(db, locked.id)), fresh.coins if fresh is not None else balance


async def equip(db: AsyncSession, user: User, slot: EquipSlot, item_id: uuid.UUID) -> InventoryOut:
    item = await db.get(MarketItem, item_id)
    owned = None if item is None else await db.get(UserItem, (user.id, item.id))
    if item is None or (not item.is_active and owned is None):
        raise AppError(404, "not_found", "Öğe bulunamadı.")
    if item.type.value != slot.value:
        raise AppError(422, "slot_mismatch", "Bu öğe seçilen yuvaya takılamaz.")
    if owned is None:
        raise AppError(403, "not_owned", "Önce bu öğeyi edinmelisin.")

    if slot == EquipSlot.badge:
        current = await db.get(UserBadge, (user.id, item.id))
        if current is not None:
            await db.delete(current)
        else:
            count = len(list(await db.scalars(select(UserBadge.item_id).where(UserBadge.user_id == user.id))))
            if count >= _MAX_BADGES:
                raise AppError(409, "badge_limit", "En fazla 3 rozet takabilirsin.")
            db.add(UserBadge(user_id=user.id, item_id=item.id))
    else:
        row = await db.get(UserEquipped, (user.id, slot))
        if row is None:
            db.add(UserEquipped(user_id=user.id, slot=slot, item_id=item.id))
        else:
            row.item_id = item.id
    await db.commit()
    return await inventory(db, user)
