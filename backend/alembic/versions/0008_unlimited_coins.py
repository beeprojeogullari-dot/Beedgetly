"""Flag an account whose coin balance is not reduced by purchases.

Revision ID: 0008_unlimited_coins
Revises: 0007_progress
"""

import sqlalchemy as sa
from alembic import op

revision = "0008_unlimited_coins"
down_revision = "0007_progress"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("unlimited_coins", sa.Boolean(), nullable=False, server_default=sa.false()),
    )


def downgrade() -> None:
    op.drop_column("users", "unlimited_coins")
