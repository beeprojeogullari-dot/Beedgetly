from uuid import UUID

from fastapi import APIRouter, status

from app.core.db import DbSession
from app.core.errors import AppError
from app.core.security import CurrentUser
from app.models.market import MarketItemType
from app.schemas.market import EquipIn, InventoryOut, MarketItemOut, PurchaseOut
from app.services import market

router = APIRouter(tags=["market"])


def _uuid(value: str) -> UUID:
    try:
        return UUID(value)
    except ValueError:
        raise AppError(404, "not_found", "Öğe bulunamadı.") from None


@router.get("/market/items", response_model=list[MarketItemOut])
async def list_items(
    user: CurrentUser,
    db: DbSession,
    type: MarketItemType | None = None,
) -> list[MarketItemOut]:
    return await market.list_items(db, user, type)


@router.post("/market/items/{item_id}/purchase", response_model=PurchaseOut, status_code=status.HTTP_201_CREATED)
async def purchase(item_id: str, user: CurrentUser, db: DbSession) -> PurchaseOut:
    item, coins = await market.purchase(db, user, _uuid(item_id))
    return PurchaseOut(item=item, coins=coins)


@router.get("/inventory", response_model=InventoryOut)
async def get_inventory(user: CurrentUser, db: DbSession) -> InventoryOut:
    return await market.inventory(db, user)


@router.put("/inventory/equip", response_model=InventoryOut)
async def equip(body: EquipIn, user: CurrentUser, db: DbSession) -> InventoryOut:
    return await market.equip(db, user, body.slot, body.item_id)
