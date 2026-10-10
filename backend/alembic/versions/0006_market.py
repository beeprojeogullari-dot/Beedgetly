"""Market catalog, ownership, and equipped slots.

Revision ID: 0006_market
Revises: 0005_streaks_coins
"""

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0006_market"
down_revision = "0005_streaks_coins"
branch_labels = None
depends_on = None

item_type = postgresql.ENUM(
    "theme",
    "frame",
    "avatar",
    "badge",
    "streak_icon",
    name="market_item_type",
    create_type=False,
)
equip_slot = postgresql.ENUM(
    "theme",
    "frame",
    "avatar",
    "badge",
    "streak_icon",
    name="equip_slot",
    create_type=False,
)


def upgrade() -> None:
    item_type.create(op.get_bind(), checkfirst=True)
    equip_slot.create(op.get_bind(), checkfirst=True)

    op.create_table(
        "market_items",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("code", sa.String(64), nullable=False, unique=True),
        sa.Column("type", item_type, nullable=False),
        sa.Column("name", sa.String(80), nullable=False),
        sa.Column("description", sa.Text(), nullable=False, server_default=""),
        sa.Column("price", sa.Integer(), nullable=False),
        sa.Column("asset_key", sa.String(64), nullable=False),
        sa.Column("meta", postgresql.JSONB(), nullable=True),
        sa.Column("sort_order", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.CheckConstraint("price >= 0", name="ck_market_items_price"),
    )

    op.create_table(
        "user_items",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
        sa.Column(
            "item_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("market_items.id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("acquired_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )

    op.create_table(
        "user_equipped",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("slot", equip_slot, primary_key=True),
        sa.Column("item_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("market_items.id", ondelete="CASCADE"), nullable=False),
    )

    op.create_table(
        "user_badges",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
        sa.Column(
            "item_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("market_items.id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )


def downgrade() -> None:
    op.drop_table("user_badges")
    op.drop_table("user_equipped")
    op.drop_table("user_items")
    op.drop_table("market_items")
    equip_slot.drop(op.get_bind(), checkfirst=True)
    item_type.drop(op.get_bind(), checkfirst=True)
