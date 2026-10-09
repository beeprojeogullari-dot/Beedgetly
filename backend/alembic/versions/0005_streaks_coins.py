"""Streaks and the coin ledger.

Revision ID: 0005_streaks_coins
Revises: 0004_fixed_expenses_habits
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0005_streaks_coins"
down_revision = "0004_fixed_expenses_habits"
branch_labels = None
depends_on = None

coin_reason = postgresql.ENUM(
    "streak_daily",
    "streak_bonus",
    "achievement",
    "market_purchase",
    "milestone_unlock",
    "admin",
    name="coin_reason",
    create_type=False,
)


def upgrade() -> None:
    coin_reason.create(op.get_bind(), checkfirst=True)

    op.create_table(
        "streaks",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("current_streak", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("longest_streak", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("completed_cycles", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("last_checkin_date", sa.Date(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("current_streak BETWEEN 0 AND 21", name="ck_streaks_current"),
        sa.CheckConstraint("longest_streak BETWEEN 0 AND 21", name="ck_streaks_longest"),
        sa.CheckConstraint("completed_cycles >= 0", name="ck_streaks_cycles"),
    )

    op.create_table(
        "streak_checkins",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("checkin_date", sa.Date(), nullable=False),
        sa.Column("day_in_cycle", sa.SmallInteger(), nullable=False),
        sa.Column("coins_awarded", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("day_in_cycle BETWEEN 1 AND 21", name="ck_streak_checkins_day"),
        sa.CheckConstraint("coins_awarded >= 0", name="ck_streak_checkins_coins"),
        sa.UniqueConstraint("user_id", "checkin_date", name="uq_streak_checkins_user_date"),
    )

    op.create_table(
        "coin_ledger",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("delta", sa.Integer(), nullable=False),
        sa.Column("reason", coin_reason, nullable=False),
        sa.Column("ref_type", sa.String(40), nullable=True),
        sa.Column("ref_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("balance_after", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("balance_after >= 0", name="ck_coin_ledger_balance"),
        sa.CheckConstraint("delta <> 0", name="ck_coin_ledger_delta_nonzero"),
    )
    op.create_index("ix_coin_ledger_user_created", "coin_ledger", ["user_id", "created_at"])


def downgrade() -> None:
    op.drop_index("ix_coin_ledger_user_created", table_name="coin_ledger")
    op.drop_table("coin_ledger")
    op.drop_table("streak_checkins")
    op.drop_table("streaks")
    coin_reason.drop(op.get_bind(), checkfirst=True)
