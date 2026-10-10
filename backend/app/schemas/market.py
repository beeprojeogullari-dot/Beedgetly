import uuid

from pydantic import BaseModel, ConfigDict, Field

from app.models.market import EquipSlot, MarketItemType


class MarketItemOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    code: str
    type: MarketItemType
    name: str
    description: str
    price: int
    asset_key: str
    owned: bool
    equipped: bool


class InventoryOut(BaseModel):
    coins: int
    items: list[MarketItemOut]
    theme: MarketItemOut | None = None
    frame: MarketItemOut | None = None
    avatar: MarketItemOut | None = None
    streak_icon: MarketItemOut | None = None
    badges: list[MarketItemOut] = Field(default_factory=list)


class PurchaseOut(BaseModel):
    item: MarketItemOut
    coins: int


class EquipIn(BaseModel):
    slot: EquipSlot
    item_id: uuid.UUID
