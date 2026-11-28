"""Weekly recurrence, income items, and automatic recording.

Revision ID: 0011_recurring
Revises: 0010_user_consents
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0011_recurring"
down_revision = "0010_user_consents"
branch_labels = None
depends_on = None

category_kind = postgresql.ENUM("income", "expense", name="category_kind", create_type=False)

_SCHEDULE = (
    "(frequency = 'monthly' AND due_day IS NOT NULL AND due_month IS NULL AND due_weekday IS NULL) OR "
    "(frequency = 'yearly' AND due_day IS NOT NULL AND due_month BETWEEN 1 AND 12 AND due_weekday IS NULL) OR "
    "(frequency = 'weekly' AND due_weekday BETWEEN 1 AND 7 AND due_day IS NULL AND due_month IS NULL)"
)
_OLD_SCHEDULE = (
    "(frequency = 'monthly' AND due_month IS NULL) OR (frequency = 'yearly' AND due_month BETWEEN 1 AND 12)"
)


def upgrade() -> None:
    # A new enum value cannot be used until its own transaction commits.
    with op.get_context().autocommit_block():
        op.execute("ALTER TYPE expense_frequency ADD VALUE IF NOT EXISTS 'weekly'")

    op.add_column(
        "fixed_expenses",
        sa.Column("kind", category_kind, nullable=False, server_default="expense"),
    )
    op.add_column("fixed_expenses", sa.Column("due_weekday", sa.SmallInteger(), nullable=True))
    op.add_column(
        "fixed_expenses",
        sa.Column("auto_record", sa.Boolean(), nullable=False, server_default=sa.false()),
    )
    op.add_column("fixed_expenses", sa.Column("last_recorded_on", sa.Date(), nullable=True))
    op.alter_column("fixed_expenses", "due_day", existing_type=sa.SmallInteger(), nullable=True)
    op.drop_constraint("ck_fixed_expenses_due_day", "fixed_expenses", type_="check")
    op.drop_constraint("ck_fixed_expenses_schedule", "fixed_expenses", type_="check")
    op.create_check_constraint(
        "ck_fixed_expenses_due_day",
        "fixed_expenses",
        "due_day IS NULL OR due_day BETWEEN 1 AND 31",
    )
    op.create_check_constraint("ck_fixed_expenses_schedule", "fixed_expenses", _SCHEDULE)
    op.alter_column(
        "transactions",
        "period",
        existing_type=sa.String(length=7),
        type_=sa.String(length=10),
        existing_nullable=True,
    )


def downgrade() -> None:
    op.alter_column(
        "transactions",
        "period",
        existing_type=sa.String(length=10),
        type_=sa.String(length=7),
        existing_nullable=True,
    )
    op.drop_constraint("ck_fixed_expenses_schedule", "fixed_expenses", type_="check")
    op.drop_constraint("ck_fixed_expenses_due_day", "fixed_expenses", type_="check")
    op.create_check_constraint("ck_fixed_expenses_due_day", "fixed_expenses", "due_day BETWEEN 1 AND 31")
    op.create_check_constraint("ck_fixed_expenses_schedule", "fixed_expenses", _OLD_SCHEDULE)
    op.alter_column("fixed_expenses", "due_day", existing_type=sa.SmallInteger(), nullable=False)
    op.drop_column("fixed_expenses", "last_recorded_on")
    op.drop_column("fixed_expenses", "auto_record")
    op.drop_column("fixed_expenses", "due_weekday")
    op.drop_column("fixed_expenses", "kind")
