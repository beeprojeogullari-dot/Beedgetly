"""Fixed expenses and habit logs.

Revision ID: 0004_fixed_expenses_habits
Revises: 0003_categories_transactions
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0004_fixed_expenses_habits"
down_revision = "0003_categories_transactions"
branch_labels = None
depends_on = None

expense_frequency = postgresql.ENUM("monthly", "yearly", name="expense_frequency", create_type=False)


def upgrade() -> None:
    expense_frequency.create(op.get_bind(), checkfirst=True)

    op.create_table(
        "fixed_expenses",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("name", sa.String(80), nullable=False),
        sa.Column("amount", sa.Numeric(14, 2), nullable=False),
        sa.Column(
            "category_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("categories.id", ondelete="RESTRICT"),
            nullable=False,
        ),
        sa.Column("due_day", sa.SmallInteger(), nullable=False),
        sa.Column("frequency", expense_frequency, nullable=False),
        sa.Column("due_month", sa.SmallInteger(), nullable=True),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("amount > 0", name="ck_fixed_expenses_amount_positive"),
        sa.CheckConstraint("due_day BETWEEN 1 AND 31", name="ck_fixed_expenses_due_day"),
        sa.CheckConstraint(
            "(frequency = 'monthly' AND due_month IS NULL) OR (frequency = 'yearly' AND due_month BETWEEN 1 AND 12)",
            name="ck_fixed_expenses_schedule",
        ),
    )
    op.create_foreign_key(
        "fk_transactions_fixed_expense",
        "transactions",
        "fixed_expenses",
        ["fixed_expense_id"],
        ["id"],
        ondelete="SET NULL",
    )

    op.create_table(
        "habit_types",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
        sa.Column("name", sa.String(40), nullable=False),
        sa.Column("icon", sa.String(40), nullable=False),
        sa.Column("unit_label", sa.String(20), nullable=False),
        sa.Column("default_unit_cost", sa.Numeric(14, 2), nullable=True),
        sa.Column("is_system", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint(
            "(is_system AND user_id IS NULL) OR (NOT is_system AND user_id IS NOT NULL)",
            name="ck_habit_types_owner",
        ),
    )
    op.execute(
        """
        CREATE UNIQUE INDEX uq_habit_types_system_name
        ON habit_types (lower(name))
        WHERE user_id IS NULL
        """
    )
    op.execute(
        """
        CREATE UNIQUE INDEX uq_habit_types_user_name
        ON habit_types (user_id, lower(name))
        WHERE user_id IS NOT NULL
        """
    )

    op.create_table(
        "habit_logs",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column(
            "habit_type_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("habit_types.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("occurred_on", sa.Date(), nullable=False),
        sa.Column("quantity", sa.Numeric(10, 2), nullable=False),
        sa.Column("unit_cost", sa.Numeric(14, 2), nullable=False),
        sa.Column("total_cost", sa.Numeric(14, 2), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("quantity > 0", name="ck_habit_logs_quantity_positive"),
        sa.CheckConstraint("unit_cost >= 0", name="ck_habit_logs_unit_cost"),
        sa.CheckConstraint("total_cost >= 0", name="ck_habit_logs_total_cost"),
    )
    op.create_index("ix_habit_logs_user_occurred", "habit_logs", ["user_id", "occurred_on"])


def downgrade() -> None:
    op.drop_index("ix_habit_logs_user_occurred", table_name="habit_logs")
    op.drop_table("habit_logs")
    op.execute("DROP INDEX IF EXISTS uq_habit_types_user_name")
    op.execute("DROP INDEX IF EXISTS uq_habit_types_system_name")
    op.drop_table("habit_types")
    op.drop_constraint("fk_transactions_fixed_expense", "transactions", type_="foreignkey")
    op.drop_table("fixed_expenses")
    expense_frequency.drop(op.get_bind(), checkfirst=True)
