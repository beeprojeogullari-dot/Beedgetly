import re
import uuid
from datetime import date
from decimal import ROUND_HALF_UP, Decimal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.core.category_icons import ICON_KEYS
from app.core.time import today_local
from app.models.finance import CategoryKind, ExpenseFrequency

COLOR_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")
_CENT = Decimal("0.01")


def _clean_name(value: str) -> str:
    value = value.strip()
    if not value or len(value) > 40:
        raise ValueError("Kategori adı 1-40 karakter olmalı.")
    return value


def _clean_icon(value: str) -> str:
    if value not in ICON_KEYS:
        raise ValueError("Geçersiz ikon.")
    return value


def _clean_color(value: str) -> str:
    if not COLOR_RE.fullmatch(value):
        raise ValueError("Renk #RRGGBB biçiminde olmalı.")
    return value.upper()


class CategoryIn(BaseModel):
    kind: CategoryKind
    name: str = Field(min_length=1, max_length=40)
    icon: str
    color: str

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        return _clean_name(value)

    @field_validator("icon")
    @classmethod
    def _icon(cls, value: str) -> str:
        return _clean_icon(value)

    @field_validator("color")
    @classmethod
    def _color(cls, value: str) -> str:
        return _clean_color(value)


class CategoryUpdate(BaseModel):
    name: str = Field(min_length=1, max_length=40)
    icon: str
    color: str

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        return _clean_name(value)

    @field_validator("icon")
    @classmethod
    def _icon(cls, value: str) -> str:
        return _clean_icon(value)

    @field_validator("color")
    @classmethod
    def _color(cls, value: str) -> str:
        return _clean_color(value)


class CategoryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    kind: CategoryKind
    name: str
    icon: str
    color: str
    is_system: bool


def validate_schedule(
    frequency: ExpenseFrequency,
    due_day: int | None,
    due_month: int | None,
    due_weekday: int | None,
) -> None:
    if frequency == ExpenseFrequency.monthly:
        if due_day is None:
            raise ValueError("Aylık kalemde gün seçilmeli.")
        if due_month is not None:
            raise ValueError("Aylık kalemde ay seçilmez.")
        if due_weekday is not None:
            raise ValueError("Aylık kalemde haftanın günü seçilmez.")
    elif frequency == ExpenseFrequency.yearly:
        if due_month is None or due_day is None:
            raise ValueError("Yıllık kalemde ay seçilmeli.")
        if due_weekday is not None:
            raise ValueError("Yıllık kalemde haftanın günü seçilmez.")
    elif frequency == ExpenseFrequency.weekly:
        if due_weekday is None:
            raise ValueError("Haftalık kalemde gün seçilmeli.")
        if due_day is not None or due_month is not None:
            raise ValueError("Haftalık kalemde ayın günü seçilmez.")


class RecurrenceIn(BaseModel):
    frequency: ExpenseFrequency
    due_day: int | None = Field(default=None, ge=1, le=31)
    due_month: int | None = Field(default=None, ge=1, le=12)
    due_weekday: int | None = Field(default=None, ge=1, le=7)

    @model_validator(mode="after")
    def _schedule(self) -> "RecurrenceIn":
        validate_schedule(self.frequency, self.due_day, self.due_month, self.due_weekday)
        return self


class TransactionIn(BaseModel):
    kind: CategoryKind
    category_id: uuid.UUID
    amount: Decimal = Field(gt=0, max_digits=14, decimal_places=2)
    occurred_on: date
    note: str | None = Field(default=None, max_length=280)
    recurrence: RecurrenceIn | None = None

    @field_validator("amount")
    @classmethod
    def _amount(cls, value: Decimal) -> Decimal:
        return value.quantize(_CENT, rounding=ROUND_HALF_UP)

    @field_validator("occurred_on")
    @classmethod
    def _day(cls, value: date) -> date:
        if value > today_local():
            raise ValueError("İleri tarih seçilemez.")
        return value

    @field_validator("note")
    @classmethod
    def _note(cls, value: str | None) -> str | None:
        if value is None:
            return None
        value = value.strip()
        if len(value) > 280:
            raise ValueError("Not en fazla 280 karakter olabilir.")
        return value or None


class TransactionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    kind: CategoryKind
    amount: Decimal
    occurred_on: date
    note: str | None
    category: CategoryOut


class TransactionTotals(BaseModel):
    income: Decimal
    expense: Decimal


class TransactionPage(BaseModel):
    items: list[TransactionOut]
    next_cursor: str | None
    totals: TransactionTotals
