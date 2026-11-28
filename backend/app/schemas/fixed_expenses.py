import uuid
from datetime import date
from decimal import ROUND_HALF_UP, Decimal
from enum import Enum

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.models.finance import CategoryKind, ExpenseFrequency
from app.schemas.finance import CategoryOut, validate_schedule

_CENT = Decimal("0.01")


class Attention(str, Enum):
    overdue = "overdue"
    upcoming = "upcoming"


class FixedExpenseIn(BaseModel):
    name: str = Field(min_length=1, max_length=80)
    amount: Decimal = Field(gt=0, max_digits=14, decimal_places=2)
    category_id: uuid.UUID
    kind: CategoryKind = CategoryKind.expense
    due_day: int | None = Field(default=None, ge=1, le=31)
    frequency: ExpenseFrequency
    due_month: int | None = Field(default=None, ge=1, le=12)
    due_weekday: int | None = Field(default=None, ge=1, le=7)
    is_active: bool = True
    auto_record: bool = False

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not value or len(value) > 80:
            raise ValueError("Ad 1-80 karakter olmalı.")
        return value

    @field_validator("amount")
    @classmethod
    def _amount(cls, value: Decimal) -> Decimal:
        return value.quantize(_CENT, rounding=ROUND_HALF_UP)

    @model_validator(mode="after")
    def _schedule(self) -> "FixedExpenseIn":
        validate_schedule(self.frequency, self.due_day, self.due_month, self.due_weekday)
        return self


class FixedExpenseItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    amount: Decimal
    kind: CategoryKind
    due_day: int | None
    frequency: ExpenseFrequency
    due_month: int | None
    due_weekday: int | None
    is_active: bool
    auto_record: bool
    category: CategoryOut
    due_this_month: bool
    paid: bool
    due_on: date | None
    attention: Attention | None
    payable_period: str | None


class FixedExpenseList(BaseModel):
    month: str
    due_total: Decimal
    income_share: Decimal | None
    items: list[FixedExpenseItem]
