"""Categories and transactions.

Revision ID: 0003_categories_transactions
Revises: 0002_users
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0003_categories_transactions"
down_revision = "0002_users"
branch_labels = None
depends_on = None

category_kind = postgresql.ENUM("income", "expense", name="category_kind", create_type=False)


def upgrade() -> None:
    category_kind.create(op.get_bind(), checkfirst=True)

    op.create_table(
        "categories",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=True),
        sa.Column("kind", category_kind, nullable=False),
        sa.Column("name", sa.String(40), nullable=False),
        sa.Column("icon", sa.String(40), nullable=False),
        sa.Column("color", sa.String(7), nullable=False),
        sa.Column("is_system", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint(
            "(is_system AND user_id IS NULL) OR (NOT is_system AND user_id IS NOT NULL)",
            name="ck_categories_owner",
        ),
    )
    op.execute(
        """
        CREATE UNIQUE INDEX uq_categories_system_kind_name
        ON categories (kind, lower(name))
        WHERE user_id IS NULL
        """
    )
    op.execute(
        """
        CREATE UNIQUE INDEX uq_categories_user_kind_name
        ON categories (user_id, kind, lower(name))
        WHERE user_id IS NOT NULL
        """
    )

    op.create_table(
        "transactions",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("kind", category_kind, nullable=False),
        sa.Column(
            "category_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("categories.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("amount", sa.Numeric(14, 2), nullable=False),
        sa.Column("occurred_on", sa.Date(), nullable=False),
        sa.Column("note", sa.String(280), nullable=True),
        sa.Column("fixed_expense_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("period", sa.String(7), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("amount > 0", name="ck_transactions_amount_positive"),
    )
    op.create_index("ix_transactions_user_occurred", "transactions", ["user_id", "occurred_on"])
    op.execute(
        """
        CREATE UNIQUE INDEX uq_transactions_fixed_period
        ON transactions (fixed_expense_id, period)
        WHERE fixed_expense_id IS NOT NULL
        """
    )


def downgrade() -> None:
    op.execute("DROP INDEX IF EXISTS uq_transactions_fixed_period")
    op.drop_index("ix_transactions_user_occurred", table_name="transactions")
    op.drop_table("transactions")
    op.execute("DROP INDEX IF EXISTS uq_categories_user_kind_name")
    op.execute("DROP INDEX IF EXISTS uq_categories_system_kind_name")
    op.drop_table("categories")
    category_kind.drop(op.get_bind(), checkfirst=True)
