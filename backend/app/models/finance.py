import enum
import uuid
from datetime import date
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    Enum,
    ForeignKey,
    Numeric,
    SmallInteger,
    String,
    text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, CreatedAt, UUIDPk


class CategoryKind(str, enum.Enum):
    income = "income"
    expense = "expense"


def _kind_type() -> Enum:
    return Enum(
        CategoryKind,
        name="category_kind",
        values_callable=lambda obj: [item.value for item in obj],
        create_type=False,
    )


class Category(UUIDPk, CreatedAt, Base):
    __tablename__ = "categories"
    __table_args__ = (
        CheckConstraint(
            "(is_system AND user_id IS NULL) OR (NOT is_system AND user_id IS NOT NULL)",
            name="ck_categories_owner",
        ),
    )

    user_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=True
    )
    kind: Mapped[CategoryKind] = mapped_column(_kind_type(), nullable=False)
    name: Mapped[str] = mapped_column(String(40), nullable=False)
    icon: Mapped[str] = mapped_column(String(40), nullable=False)
    color: Mapped[str] = mapped_column(String(7), nullable=False)
    is_system: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=text("false"))

    transactions: Mapped[list["Transaction"]] = relationship(back_populates="category")


class Transaction(UUIDPk, CreatedAt, Base):
    __tablename__ = "transactions"
    __table_args__ = (CheckConstraint("amount > 0", name="ck_transactions_amount_positive"),)

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    kind: Mapped[CategoryKind] = mapped_column(_kind_type(), nullable=False)
    category_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("categories.id", ondelete="CASCADE"), nullable=False
    )
    amount: Mapped[Decimal] = mapped_column(Numeric(14, 2), nullable=False)
    occurred_on: Mapped[date] = mapped_column(Date, nullable=False)
    note: Mapped[str | None] = mapped_column(String(280), nullable=True)
    fixed_expense_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True), nullable=True)
    # YYYY-MM for monthly and yearly, YYYY-MM-DD for weekly.
    period: Mapped[str | None] = mapped_column(String(10), nullable=True)

    category: Mapped[Category] = relationship(back_populates="transactions")


class ExpenseFrequency(str, enum.Enum):
    weekly = "weekly"
    monthly = "monthly"
    yearly = "yearly"


def _frequency_type() -> Enum:
    return Enum(
        ExpenseFrequency,
        name="expense_frequency",
        values_callable=lambda obj: [item.value for item in obj],
        create_type=False,
    )


class FixedExpense(UUIDPk, CreatedAt, Base):
    __tablename__ = "fixed_expenses"
    __table_args__ = (
        CheckConstraint("amount > 0", name="ck_fixed_expenses_amount_positive"),
        CheckConstraint("due_day IS NULL OR due_day BETWEEN 1 AND 31", name="ck_fixed_expenses_due_day"),
        CheckConstraint(
            "(frequency = 'monthly' AND due_day IS NOT NULL AND due_month IS NULL AND due_weekday IS NULL) OR "
            "(frequency = 'yearly' AND due_day IS NOT NULL AND due_month BETWEEN 1 AND 12 AND due_weekday IS NULL) OR "
            "(frequency = 'weekly' AND due_weekday BETWEEN 1 AND 7 AND due_day IS NULL AND due_month IS NULL)",
            name="ck_fixed_expenses_schedule",
        ),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    name: Mapped[str] = mapped_column(String(80), nullable=False)
    amount: Mapped[Decimal] = mapped_column(Numeric(14, 2), nullable=False)
    kind: Mapped[CategoryKind] = mapped_column(_kind_type(), nullable=False, server_default=text("'expense'"))
    category_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("categories.id", ondelete="RESTRICT"), nullable=False
    )
    due_day: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    frequency: Mapped[ExpenseFrequency] = mapped_column(_frequency_type(), nullable=False)
    due_month: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    due_weekday: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=text("true"))
    auto_record: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=text("false"))
    last_recorded_on: Mapped[date | None] = mapped_column(Date, nullable=True)

    category: Mapped[Category] = relationship()


class HabitType(UUIDPk, CreatedAt, Base):
    __tablename__ = "habit_types"
    __table_args__ = (
        CheckConstraint(
            "(is_system AND user_id IS NULL) OR (NOT is_system AND user_id IS NOT NULL)",
            name="ck_habit_types_owner",
        ),
    )

    user_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=True
    )
    name: Mapped[str] = mapped_column(String(40), nullable=False)
    icon: Mapped[str] = mapped_column(String(40), nullable=False)
    unit_label: Mapped[str] = mapped_column(String(20), nullable=False)
    default_unit_cost: Mapped[Decimal | None] = mapped_column(Numeric(14, 2), nullable=True)
    is_system: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=text("false"))


class HabitLog(UUIDPk, CreatedAt, Base):
    __tablename__ = "habit_logs"
    __table_args__ = (
        CheckConstraint("quantity > 0", name="ck_habit_logs_quantity_positive"),
        CheckConstraint("unit_cost >= 0", name="ck_habit_logs_unit_cost"),
        CheckConstraint("total_cost >= 0", name="ck_habit_logs_total_cost"),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    habit_type_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("habit_types.id", ondelete="CASCADE"), nullable=False
    )
    occurred_on: Mapped[date] = mapped_column(Date, nullable=False)
    quantity: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    unit_cost: Mapped[Decimal] = mapped_column(Numeric(14, 2), nullable=False)
    total_cost: Mapped[Decimal] = mapped_column(Numeric(14, 2), nullable=False)

    habit_type: Mapped[HabitType] = relationship()
