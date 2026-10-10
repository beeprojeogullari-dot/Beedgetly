import enum
import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, DateTime, Enum, ForeignKey, Integer, String, Text, func
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, CreatedAt, UUIDPk


class MarketItemType(str, enum.Enum):
    theme = "theme"
    frame = "frame"
    avatar = "avatar"
    badge = "badge"
    streak_icon = "streak_icon"


class EquipSlot(str, enum.Enum):
    theme = "theme"
    frame = "frame"
    avatar = "avatar"
    badge = "badge"
    streak_icon = "streak_icon"


def _item_type() -> Enum:
    return Enum(
        MarketItemType,
        name="market_item_type",
        values_callable=lambda obj: [item.value for item in obj],
        create_type=False,
    )


def _slot_type() -> Enum:
    return Enum(
        EquipSlot,
        name="equip_slot",
        values_callable=lambda obj: [item.value for item in obj],
        create_type=False,
    )


class MarketItem(UUIDPk, CreatedAt, Base):
    __tablename__ = "market_items"
    __table_args__ = (CheckConstraint("price >= 0", name="ck_market_items_price"),)

    code: Mapped[str] = mapped_column(String(64), unique=True, nullable=False)
    type: Mapped[MarketItemType] = mapped_column(_item_type(), nullable=False)
    name: Mapped[str] = mapped_column(String(80), nullable=False)
    description: Mapped[str] = mapped_column(Text, nullable=False, server_default="")
    price: Mapped[int] = mapped_column(Integer, nullable=False)
    asset_key: Mapped[str] = mapped_column(String(64), nullable=False)
    meta: Mapped[dict | None] = mapped_column(JSONB, nullable=True)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    is_active: Mapped[bool] = mapped_column(nullable=False, server_default="true")


class UserItem(Base):
    __tablename__ = "user_items"

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    item_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("market_items.id", ondelete="CASCADE"), primary_key=True
    )
    acquired_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class UserEquipped(Base):
    __tablename__ = "user_equipped"

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    slot: Mapped[EquipSlot] = mapped_column(_slot_type(), primary_key=True)
    item_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("market_items.id", ondelete="CASCADE"), nullable=False
    )


class UserBadge(Base):
    __tablename__ = "user_badges"

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    item_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("market_items.id", ondelete="CASCADE"), primary_key=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)
