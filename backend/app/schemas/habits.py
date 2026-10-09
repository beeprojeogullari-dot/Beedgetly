import uuid
from datetime import date
from decimal import ROUND_HALF_UP, Decimal
from enum import Enum

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.category_icons import ICON_KEYS
from app.core.time import today_local

_CENT = Decimal("0.01")
_QTY = Decimal("0.01")


class HabitChartPeriod(str, Enum):
    day = "day"
    week = "week"
    month = "month"


def _money(value: Decimal) -> Decimal:
    return value.quantize(_CENT, rounding=ROUND_HALF_UP)


class HabitTypeIn(BaseModel):
    name: str = Field(min_length=1, max_length=40)
    icon: str
    unit_label: str = Field(min_length=1, max_length=20)
    default_unit_cost: Decimal | None = Field(default=None, ge=0, max_digits=14, decimal_places=2)

    @field_validator("name", "unit_label")
    @classmethod
    def _text(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Bu alan boş bırakılamaz.")
        return value

    @field_validator("icon")
    @classmethod
    def _icon(cls, value: str) -> str:
        if value not in ICON_KEYS:
            raise ValueError("Geçersiz ikon.")
        return value

    @field_validator("default_unit_cost")
    @classmethod
    def _cost(cls, value: Decimal | None) -> Decimal | None:
        if value is None:
            return None
        return _money(value)


class HabitTypeOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    icon: str
    unit_label: str
    default_unit_cost: Decimal | None
    is_system: bool


class HabitLogIn(BaseModel):
    habit_type_id: uuid.UUID
    occurred_on: date
    quantity: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    unit_cost: Decimal = Field(ge=0, max_digits=14, decimal_places=2)

    @field_validator("occurred_on")
    @classmethod
    def _day(cls, value: date) -> date:
        if value > today_local():
            raise ValueError("İleri tarih seçilemez.")
        return value

    @field_validator("quantity")
    @classmethod
    def _qty(cls, value: Decimal) -> Decimal:
        return value.quantize(_QTY, rounding=ROUND_HALF_UP)

    @field_validator("unit_cost")
    @classmethod
    def _cost(cls, value: Decimal) -> Decimal:
        return _money(value)


class HabitLogOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    occurred_on: date
    quantity: Decimal
    unit_cost: Decimal
    total_cost: Decimal
    habit_type: HabitTypeOut


class HabitLogPage(BaseModel):
    items: list[HabitLogOut]
    next_cursor: str | None


class HabitBucket(BaseModel):
    label: str
    start: date
    end: date
    cost: Decimal
    quantity: Decimal


class HabitSlice(BaseModel):
    habit_type_id: uuid.UUID
    name: str
    icon: str
    cost: Decimal
    quantity: Decimal
    share: Decimal


class HabitSummary(BaseModel):
    period: HabitChartPeriod
    anchor: date
    start: date
    end: date
    total_cost: Decimal
    income_share: Decimal | None
    annualized_cost: Decimal
    series: list[HabitBucket]
    by_type: list[HabitSlice]
